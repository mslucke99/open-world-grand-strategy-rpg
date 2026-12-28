class_name Campaign extends RefCounted
## A campaign you lay yourself: an enemy town, a day, and the work done beforehand. The more of it is done, the more hosts march, and they march together.
## w.s.campaign = {nation, sid, from, set, day, state: "laying", "marching" or "over", hosts: [army ids], bread, won, said}. One at a time.
const DAYS := 10.0           # to prepare in
const LONG := 24.0           # and how long the hosts keep at it
const PRICE := 25.0          # influence
const BREAD := 120
const HELD := 5.0            # days before the day that hosts stop taking other orders
const PULL := 24.0           # what the campaign weighs with a council, beside everything else it could do
const WORK := { # what can be done, how it is done, and what it means on the day
	"eyes": {"text": "Know its walls", "how": "Draw its walls. The order is at any war table.", "does": "the engineers know where to push"},
	"inside": {"text": "Have somebody inside", "how": "Help a quarter of %s until it promises you something, or pay whoever runs its lanes, after dark.", "does": "not everybody in there wants to hold it"},
	"people": {"text": "Raise a county", "how": "Raise any county of ours from its war table.", "does": "nobody marches with half a company"},
	"road": {"text": "Hold a road post near it", "how": "Take a road post within a day of %s.", "does": "the wagons have a road to come by"},
	"bread": {"text": "Pay for the bread", "how": "120 gold, here.", "does": "every host sets out with full wagons"}}

static func now(w: World) -> Dictionary: # the one being laid or fought, or {}
	var q: Dictionary = w.s.get("campaign", {})
	return q if not q.is_empty() and q.state != "over" else {}
static func laying(w: World) -> bool: return now(w).get("state", "") == "laying"

static func targets(w: World, nat: int, from: int) -> Array: # enemy towns that a road leads to from something of ours, nearest first
	var here: Dictionary = w.s.setts[from]
	var out: Array = w.s.setts.filter(func(t): return t.type > 0 and w.at_war(t.owner, nat) and w.links[t.id].any(func(n): return w.s.setts[n].owner == nat))
	out.sort_custom(func(a, b): return a.pos.distance_squared_to(here.pos) < b.pos.distance_squared_to(here.pos))
	return out.slice(0, 4)

static func lay(w: World, sid: int, from: int) -> void:
	w.s["campaign"] = {"nation": w.s.player_nation, "sid": sid, "from": from, "set": w.s.hour, "day": floorf(w.s.hour / 24.0) * 24.0 + DAYS * 24.0 + 6.0, "state": "laying", "next": sid, "hosts": [], "bread": false, "won": false, "said": ""}

static func done(w: World, k: String) -> bool:
	var q := now(w)
	if q.is_empty(): return false
	var t: Dictionary = w.s.setts[q.sid]
	match k:
		"eyes": return q.nation in t.get("fort", {}).get("drawn", [])
		"inside": return not Seats.with_us(t).is_empty() or Lanes.open_door(w, t)
		"people": return w.s.counties.any(func(c): return c.get("raised", -1.0) >= q.set)
		"road": return w.s.posts.any(func(p): return p.owner == q.nation and p.pos.distance_to(t.pos) < w.far(900.0))
		"bread": return q.bread
	return false
static func ready(w: World) -> int: return WORK.keys().filter(func(k): return done(w, k)).size()
static func want(w: World) -> int: return 1 + ceili(ready(w) / 2.0) + friends(w) + int(not Accord.now(w).is_empty()) # how many hosts the council will risk on it: one, up to four, friends besides, and one more that need not watch a sworn border
static func friends(w: World) -> int: return mini(Comrades.ours(w).filter(func(a): return Comrades.friend(a)).size(), 2)

## Where the hosts have to go first: the town itself, or whatever of the enemy's stands between it and us.
static func way(w: World, sid: int, nat: int) -> int:
	var seen := {sid: true}
	var line := [sid]
	while not line.is_empty():
		var cur: int = line.pop_front()
		if w.links[cur].any(func(n): return w.s.setts[n].owner == nat): return cur
		for n in w.links[cur]: if not seen.has(n) and w.at_war(w.s.setts[n].owner, nat):
			seen[n] = true
			line.append(n)
	return -1

static func fit(w: World, sid: int, nat: int) -> Array: # who could go, nearest first
	var t: Dictionary = w.s.setts[sid]
	var out: Array = w.s.armies.filter(func(a): return a.nation == nat and not a.get("patrol", false) and not a.has("letter") and a.state == "idle" and a.men >= World.ARMY_MAX * 0.5 and not w.path_to(a.loc, sid, nat).is_empty() and a.pos.distance_to(t.pos) < w.far(3600.0))
	out.sort_custom(func(a, b): return a.pos.distance_squared_to(t.pos) < b.pos.distance_squared_to(t.pos) if Comrades.friend(a) == Comrades.friend(b) else Comrades.friend(a))
	return out

static func held(w: World, a: Dictionary) -> bool: # kept back for the day: it will defend, and take no other errand
	var q := now(w)
	return not q.is_empty() and q.state == "laying" and a.id in q.hosts
static func awaits(w: World, nat: int, sid: int) -> bool: # a day has been named for this place, and nobody goes before it
	for q in [now(w), Menace.now(w)]: if q.get("state", "") == "laying" and q.nation == nat and q.sid == sid: return true
	return false
static func pull(w: World, host: int, sid: int) -> float: # only the hosts that were promised feel it
	var q := now(w)
	return PULL if not q.is_empty() and q.state == "marching" and q.next == sid and host in q.hosts else 0.0

static func tick(w: World) -> void: # hourly
	var q := now(w)
	if q.is_empty(): return
	var t: Dictionary = w.s.setts[q.sid]
	if q.nation != w.s.player_nation: return end(w, false, "The campaign goes on without you")
	if t.owner == q.nation and q.state == "laying": return end(w, false, "%s is ours already, before the day. The Warden owes you a favour" % t.name, "", true)
	if t.owner == q.nation: return end(w, true, "%s is ours" % t.name)
	if not w.at_war(t.owner, q.nation): return end(w, false, "There is no war with %s any more" % w.nation(t.owner).name)
	if q.state == "laying":
		Dissent.begin(w)
		if q.day - w.s.hour < HELD * 24.0: q.next = way(w, q.sid, q.nation)
		if q.next < 0: return end(w, false, "Nothing of ours is near enough to %s any more" % t.name)
		if q.day - w.s.hour < HELD * 24.0: q.hosts = fit(w, q.next, q.nation).slice(0, want(w)).map(func(a): return a.id)
		if w.s.hour >= q.day: march(w)
		return
	if marching(w).is_empty() or w.s.setts[q.next].owner == q.nation:
		var to := way(w, q.sid, q.nation)
		if to >= 0 and to != q.next:
			q.next = to
			w.log_event("campaign", "The road to %s goes by %s now. The hosts will take that first." % [t.name, w.s.setts[to].name] if to != q.sid else "The road to %s is open. The hosts go on." % t.name, {"sid": to, "to": q.nation, "good": true})
	if q.next >= 0 and q.hosts.size() < q.want and w.s.hour < q.day + 24.0 * 12.0: # the rest of what you were promised, as they come free
		for a in fit(w, q.next, q.nation):
			if q.hosts.size() >= q.want: break
			if a.id in q.hosts or a.supply < 48.0 and not q.bread or not w._order(a, "attack", q.next): continue
			_outfit(w, a)
			q.hosts.append(a.id)
			w.log_event("campaign", "The %s has set out for %s as well, with %d." % [a.name, w.s.setts[q.next].name, a.men], {"sid": q.next, "to": q.nation, "good": true})
	if q.next >= 0: for a in w.s.armies: # those who took the last place, or were thrown back and have got their breath again
		if a.id in q.hosts and a.nation == q.nation and a.state == "idle" and a.rest <= 0.0 and a.men > World.ARMY_MAX * 0.45 and a.supply > 48.0: w._order(a, "attack", q.next)
	if w.s.hour < q.day + LONG * 24.0 and w.s.armies.any(func(a): return a.id in q.hosts and a.nation == q.nation and a.men > World.ARMY_MAX * 0.3): return
	var short: Array = WORK.keys().filter(func(k): return not done(w, k))
	end(w, false, "The hosts have come home from %s without it" % t.name, "" if short.is_empty() else "It wanted this as well: %s." % ", ".join(short.map(func(k): return WORK[k].text.to_lower())))

static func marching(w: World) -> Array:
	var q := now(w)
	return w.s.armies.filter(func(a): return a.id in q.hosts and a.nation == q.nation and a.target == q.next and a.order == "attack") if not q.is_empty() else []

static func march(w: World) -> void:
	var q := now(w)
	var t: Dictionary = w.s.setts[q.sid]
	var went := []
	q.next = way(w, q.sid, q.nation)
	for a in fit(w, q.next, q.nation) if q.next >= 0 else []:
		if went.size() >= want(w): break
		if not w._order(a, "attack", q.next): continue
		_outfit(w, a)
		went.append(a)
	if went.is_empty(): # nobody is fit to go. Give them two more days, and then give it up
		if w.s.hour > q.day + 120.0: end(w, false, "No host was fit to march on %s" % t.name)
		return
	q.hosts = went.map(func(a): return a.id)
	q["want"] = want(w)
	q.state = "marching"
	q.day = w.s.hour
	Seats.mark(w, "campaign", q.sid, "you laid the campaign against it")
	Accord.march(w)
	w.log_event("campaign", "The day has come. %s set out for %s, %d people in all.%s" % [_list(went.map(func(a): return "The " + a.name if a == went[0] else "the " + a.name)), t.name, went.reduce(func(n, a): return n + a.men, 0.0), "" if q.next == q.sid else " %s is in the way, and comes first." % w.s.setts[q.next].name], {"sid": q.sid, "to": q.nation, "good": true})

static func _outfit(w: World, a: Dictionary) -> void: # what the work beforehand means to one host
	if w.s.campaign.bread: a.supply = 100.0
	else: a.supply = maxf(a.supply, 60.0)
	if done(w, "people"): a.men = minf(a.men + 40.0, World.ARMY_MAX)
	if done(w, "road"): Morale.lift(a, 0.08)

static func end(w: World, won: bool, said: String, more := "", early := false) -> void:
	var q: Dictionary = w.s.campaign
	q.state = "over"
	q.won = won
	q.said = said
	w.log_event("campaign", said + ("." if more == "" else ". " + more), {"sid": q.sid, "to": q.nation, "good": won or early, "won": won, "early": early, "over": true})

static func _list(names: Array) -> String: return names[0] if names.size() == 1 else ", ".join(names.slice(0, -1)) + " and " + names[-1]
