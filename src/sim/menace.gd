class_name Menace extends RefCounted
## The other side lays campaigns too. An enemy council picks one of your cities and a day, and gets ready for it. Everything it does to get ready is
## somewhere you can walk to, and each thing you undo leaves a host at home.
## w.s.menace = {nation, sid, set, day, state: "laying", "marching" or "over", next, hosts, want, undone: {what: how}, won}
const DAYS := 12.0
const EVERY := 24.0          # days between them, more or less
const FIRST := 10.0
const LONG := 18.0
const PULL := 18.0
const WORK := {
	"eyes": {"text": "Somebody is drawing the walls", "how": "Find the one with the sketchbook, by a gate of %s."},
	"inside": {"text": "Somebody inside has been bought", "how": "Find the traitor. Those who speak for the quarters have each seen something."},
	"road": {"text": "Their wagons need a road", "how": "Take any road post near %s, or hold one until the day."},
	"bread": {"text": "Their hosts are being fed up for it", "how": "Burn the stores of any host of theirs."},
	"people": {"text": "They are sure of themselves", "how": "Beat any host of theirs in a fight."}}

static func now(w: World) -> Dictionary:
	var q: Dictionary = w.s.get("menace", {})
	return q if not q.is_empty() and q.state != "over" else {}
static func want(w: World) -> int: # how many hosts will come: four, down to one
	var q := now(w)
	return 1 + ceili((WORK.size() - q.undone.size()) * 0.6) if not q.is_empty() else 0

static func lay(w: World, nat: int, sid: int) -> void:
	var t: Dictionary = w.s.setts[sid]
	w.s["menace"] = {"nation": nat, "sid": sid, "set": w.s.hour, "day": floorf(w.s.hour / 24.0) * 24.0 + DAYS * 24.0 + 6.0, "state": "laying", "next": sid, "hosts": [], "want": 0, "undone": {}, "won": false}
	if Intrigue.active(w).is_empty(): Intrigue.plant(w, t, nat)
	elif not t.has("mole"): w.s.menace.undone["inside"] = "They could find nobody to buy"
	w.log_event("menace", "The council of the %s has named a place and a day: %s, in twelve days. Four hosts, if nothing goes wrong for them." % [w.nation(nat).name, t.name], {"sid": sid, "to": t.owner, "set": true})

## You have spoiled something for them. Returns what to say, or "".
static func undo(w: World, what: String, how: String) -> String:
	var q := now(w)
	if q.is_empty() or q.state != "laying" or q.undone.has(what): return ""
	var was := want(w)
	q.undone[what] = how
	Seats.mark(w, "guard", q.sid, how)
	var n := want(w)
	return "%s. %s" % [how.left(1).to_upper() + how.substr(1), "%d hosts will come for %s now, not %d." % [n, w.s.setts[q.sid].name, was] if n < was and n > 1 else "One host will come for %s now." % w.s.setts[q.sid].name if n < was else "They will come for %s with less than they wanted." % w.s.setts[q.sid].name]

static func pull(w: World, host: int, sid: int) -> float:
	var q := now(w)
	return PULL if not q.is_empty() and q.state == "marching" and q.next == sid and host in q.hosts else 0.0

static func dawn(w: World) -> void:
	var me: int = w.s.player_nation
	var q := now(w)
	if q.is_empty():
		if w.s.hour < w.s.get("menace_rest", FIRST * 24.0): return
		var r := Chamber.roll(w, ["menace", int(w.s.hour / 24.0)])
		if r.randf() > 1.0 / 5.0: return
		var ours: Array = w.s.setts.filter(func(t): return t.type > 0 and t.seat and t.owner == me and t.battle < 0 and not t.has("siege"))
		var near := []
		for t in ours:
			for n in w.s.nations: if not n.has("fallen") and w.at_war(n.id, me):
				var way := Campaign.way(w, t.id, n.id)
				if way >= 0 and w.s.setts[way].pos.distance_to(t.pos) < w.far(900.0): near.append([t, n.id])
		if near.is_empty(): return
		var pick: Array = near[r.randi() % near.size()]
		return lay(w, pick[1], pick[0].id)
	if q.state == "laying" and w.s.posts.any(func(p): return p.owner == me and p.pos.distance_to(w.s.setts[q.sid].pos) < w.far(900.0)) and q.day - w.s.hour < 48.0:
		var said := undo(w, "road", "our people hold the road")
		if said != "": w.log_event("menace", said, {"sid": q.sid, "to": me})

static func tick(w: World) -> void: # hourly
	var q := now(w)
	if q.is_empty(): return
	var t: Dictionary = w.s.setts[q.sid]
	if q.state == "laying":
		if t.owner != w.s.player_nation or not w.at_war(q.nation, t.owner): return end(w, "")
		if w.s.hour < q.day: return
		q.want = want(w)
		if not q.undone.has("eyes") and not q.nation in Siege.fort(w, t).get_or_add("drawn", []): t.fort.drawn.append(q.nation)
		q.next = Campaign.way(w, q.sid, q.nation)
		if q.next < 0: return end(w, "The road to %s is closed to them. Nobody is coming" % t.name)
		_send(w, q)
		if q.hosts.is_empty(): return end(w, "The day came for %s, and no host of the %s was fit to march" % [t.name, w.nation(q.nation).adj])
		q.state = "marching"
		q.day = w.s.hour
		w.log_event("menace", "The day has come. %d host%s of the %s set out for %s." % [q.hosts.size(), "" if q.hosts.size() == 1 else "s", w.nation(q.nation).name, t.name], {"sid": q.sid, "to": t.owner})
		return
	if t.owner == q.nation:
		q.won = true
		return end(w, "They named %s and the day, and they have it" % t.name)
	if t.owner != w.s.player_nation or not w.at_war(q.nation, t.owner): return end(w, "")
	if w.s.setts[q.next].owner == q.nation and Campaign.way(w, q.sid, q.nation) >= 0: q.next = Campaign.way(w, q.sid, q.nation)
	if q.hosts.size() < q.want and w.s.hour < q.day + 24.0 * 8.0: _send(w, q)
	for a in w.s.armies: if a.id in q.hosts and a.nation == q.nation and a.state == "idle" and a.rest <= 0.0 and a.men > World.ARMY_MAX * 0.5 and a.supply > 48.0: w._order(a, "attack", q.next)
	if w.s.hour > q.day + LONG * 24.0 or not w.s.armies.any(func(a): return a.id in q.hosts and a.nation == q.nation and a.men > World.ARMY_MAX * 0.35): end(w, "They have given up on %s" % t.name)

static func _send(w: World, q: Dictionary) -> void:
	for a in Campaign.fit(w, q.next, q.nation):
		if q.hosts.size() >= q.want: return
		if a.id in q.hosts or not w._order(a, "attack", q.next): continue
		if not q.undone.has("bread"): a.supply = 100.0
		if q.get("lied", false) and q.hosts.is_empty(): Morale.lift(a, -0.2) # they went for the weak place you drew
		if not q.undone.has("people"): Morale.lift(a, 0.08)
		a.known = true
		q.hosts.append(a.id)

static func end(w: World, said: String) -> void:
	var q: Dictionary = w.s.menace
	q.state = "over"
	w.s["menace_rest"] = w.s.hour + 24.0 * EVERY
	if said != "": w.log_event("menace", said + ".", {"sid": q.sid, "to": w.s.player_nation, "over": true, "held": not q.won, "n": q.undone.size()})
