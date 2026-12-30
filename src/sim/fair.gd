class_name Fair extends RefCounted
## One gathering in each world that brings two hostile courts into the same square once a year. A new game may begin at it, on the last day of peace.
## world.s.fair = {sid, host, foe, kind, next, held, stage, bell, start, cause, wagon, horse, purse, child, driver, smith, mother, kid, outside, lost, dead, won, acts}
## stage: yearly (nothing special about to happen), fair, battle, after (the morning after waits to be told), done. All of it resolves by itself; `acts` lists only what you did.
const KINDS := {
	"salt": {"name": "the salt auction", "why": "The first ships of the year unload salt here, and both courts need it.", "wagon": "salt", "omen": "at the back of the auction"},
	"horse": {"name": "the horse sale", "why": "The passes open this week, and both armies buy from the same herds.", "wagon": "oats", "omen": "behind the horse lines"},
	"weigh": {"name": "the weighing", "why": "The winter grain is weighed in public, because nobody here trusts anybody's scales.", "wagon": "seed grain", "omen": "beside the great scales"},
	"wool": {"name": "the wool fair", "why": "Two realms' weavers buy the same wool, and have done so through three wars.", "wagon": "fleeces", "omen": "under the wool hall stair"}}
const YEAR := 96.0 * 24.0
static var ESCORT := 1.9   # how many come through the smoke for each defender: left alone, the town holds three times in four

static func rec(w: World) -> Dictionary: return w.s.get("fair", {})
static func on(w: World) -> bool: return rec(w).get("stage", "") == "fair" or rec(w).has("today") and w.s.hour < w.s.fair.today
static func begin(w: World) -> void:
	if w.s.has("fair") or w.s.setts.is_empty(): return
	var towns: Array = w.s.setts.filter(func(t): return t.type == 1)
	if towns.is_empty(): towns = w.s.setts.duplicate()
	var t: Dictionary = towns.reduce(func(a, b): return a if _edge(w, a) < _edge(w, b) else b)
	_place(w, t)
static func _edge(w: World, t: Dictionary) -> float:
	var foe := w.nearest_sett(t.pos, func(x): return x.owner != t.owner)
	return foe.pos.distance_to(t.pos) if not foe.is_empty() else INF
static func _place(w: World, t: Dictionary) -> void:
	var sea := not Shore.harbour(w, t.id).is_empty()
	var r := Fate.rng(w, "fair")
	var foe := w.nearest_sett(t.pos, func(x): return x.owner != t.owner)
	w.s["fair"] = {"sid": t.id, "host": t.owner, "foe": foe.owner, "kind": "salt" if sea else ["horse", "weigh", "wool"][r.randi() % 3], "next": YEAR + 8.0, "held": 0, "stage": "yearly", "acts": []}

# ---------------------------------------------------------------- the last day of peace
static func peace(w: World, sid := -1) -> Dictionary: # a new world, before anybody has broken anything. sid: in this town, and nowhere else
	var me: int = w.s.player_nation
	var mine: Array = w.s.setts.filter(func(t): return t.owner == me and t.type == 1)
	if mine.is_empty(): mine = w.s.setts.filter(func(t): return t.owner == me)
	var t: Dictionary = mine.reduce(func(a, b): return a if _edge(w, a) < _edge(w, b) else b) if sid < 0 else w.s.setts[sid]
	_place(w, t)
	for a in Realms.living(w): for b in Realms.living(w): if a.id < b.id: w.s.truces[Realms.pair(a.id, b.id)] = INF
	var q := rec(w)
	var r := Fate.rng(w, "fairday")
	var folk: Array = Folk.town(w, t.id).people
	var grown: Array = folk.filter(func(p): return p.age > 17)
	var kids: Array = folk.filter(func(p): return p.age <= 17)
	var pick := func(trade: String) -> int:
		var list: Array = grown.filter(func(p): return p.trade == trade)
		return list[0].id if not list.is_empty() else grown[r.randi() % grown.size()].id
	var kid: Dictionary = kids[r.randi() % kids.size()] if not kids.is_empty() else grown.back()
	var kin: Array = Folk.family(w, kid).filter(func(p): return p.age > 17)
	q.merge({"stage": "fair", "start": w.s.hour, "bell": w.s.hour + 8.0, "wagon": {"work": 0.0, "pace": r.randf_range(0.08, 0.16), "state": "stuck"}, "horse": "loose", "purse": "lost", "child": "lost", "won": null, "lost": [], "dead": [],
		"driver": pick.call("carter"), "smith": pick.call("smith"), "watch": pick.call("watch"), "weaver": pick.call("weaver"), "kid": kid.id, "mother": kin[0].id if not kin.is_empty() else pick.call("widow"),
		"outside": grown.filter(func(p): return r.randf() < 0.4).map(func(p): return p.id), "cause": _cause(w, t, r)}, true)
	return t
## Why it broke: something this world already had in it.
static func _cause(w: World, t: Dictionary, r: RandomNumberGenerator) -> String:
	var foe: String = w.nation(rec(w).foe).name
	var past: Array = w.s.get("past", []).filter(func(p): return p.county == t.county)
	var out := ["The clause about %s was read aloud, and the two copies did not say the same thing." % w.s.setts[w.links[t.id][0]].name if not w.links[t.id].is_empty() else "The two copies of the treaty did not say the same thing."]
	if not past.is_empty(): out.append("The %s envoy began to read out an old claim: \"%s\" Somebody laughed." % [foe, past[r.randi() % past.size()].text])
	if not w.land.bridges.is_empty(): out.append("It was the bridge toll. Both sides had signed for all of it.")
	return out[r.randi() % out.size()]

static func act(w: World, k: String) -> bool: # something you did, once
	if k in rec(w).acts: return false
	w.s.fair.acts.append(k)
	return true
static func wagon(w: World) -> float: # how far along the wheel is: the queue mends it slowly, whoever is watching
	var q := rec(w)
	return clampf(q.wagon.work + (minf(w.s.hour, q.bell) - q.start) * q.wagon.pace, 0.0, 1.0)

# ---------------------------------------------------------------- the bell
## Two crowns sign, for one season, in a great hurry. It holds for eight days, and everybody gets home first.
static func sign(w: World) -> void:
	var q := rec(w)
	q["signed"] = true
	q["noon"] = "sign"
	q["broke"] = true
	q.bell = 20.0 + 24.0 * floorf(w.s.hour / 24.0)
	q.cause = "At noon, with the pens in the air, every lamp and ward and boon in the country went out for ten breaths. When it came back somebody said one word, and they signed."
	if Crowns.on(w): w.s["breaks"] = {"h": w.s.hour + 24.0 * 8.0, "of": Vector2i(q.host, q.foe)}
	else: for k in w.s.truces: w.s.truces[k] = w.s.hour + 24.0 * 8.0
static func _home(w: World) -> void: # the evening of a day on which nobody died
	var q := rec(w)
	q.stage = "after"
	q.won = true
	q.wagon.state = "mended"
	q.outside = []
	if q.horse == "loose": q.horse = "gone"
	if q.child == "lost": q.child = "home"
	w.log_event("fair", "The fair at %s is over, and everybody has gone home." % w.s.setts[q.sid].name, {"sid": q.sid})
static func bell(w: World) -> void:
	var q := rec(w)
	if q.has("signed"): return _home(w)
	var t: Dictionary = w.s.setts[q.sid]
	q.bell = minf(q.bell, w.s.hour)
	q.wagon.state = "mended" if wagon(w) >= 1.0 else "broken"
	if q.horse == "loose": q.horse = "gone"
	if q.child == "lost":
		if w.rng.randf() < 0.6: q.child = "home"
		elif not q.kid in q.outside: q.outside.append(q.kid)
	if q.purse == "lost" and w.rng.randf() < 0.5: q.purse = "found"
	q.stage = "battle"
	if Crowns.on(w): Crowns.opening(w, Vector2i(q.host, q.foe))
	else: w.s.truces.clear()
	var gates: Array = Siege.fort(w, t).gates
	if not q.purse in ["returned", "found"]: for i in gates.size(): gates[i] = minf(gates[i], 0.75) # nobody pays them, and one bar is never dropped
	w.log_event("bell", "The treaty has failed at %s. %s The bell is ringing." % [t.name, q.cause], {"sid": t.id})
	var home := w.nearest_sett(t.pos, func(x): return x.owner == q.foe)
	var a := w._raise(q.foe, "Treaty Escort", home, clampf(w.muster_of(t.id) * ESCORT, 140.0, 1400.0), 0.0)
	a.pos = t.pos + (home.pos - t.pos).normalized() * (World.radius(t) + 60.0)
	a.state = "siege"
	a.order = "attack"
	a.target = t.id
	a.until = w.s.hour
	a.supply = 90.0
	var b := w.start_assault(a)
	if not b.is_empty() and q.wagon.state == "broken": b["cover"] = 0.92 # they have to climb over it
static func shelter(w: World, n: int, yours := true) -> int: # people still outside when the gates closed, let in
	var q := rec(w)
	var many := mini(n, q.outside.size())
	for i in many:
		var p := Folk.person(w, q.outside.pop_back())
		if yours: Folk.remember(w, p, "You held the gate for me. I counted.", 30.0)
	return many

static func tick(w: World) -> void:
	var q := rec(w)
	if q.is_empty(): return
	if q.stage == "fair" and w.s.hour >= q.bell: bell(w)
	elif q.stage == "battle":
		if w.s.setts[q.sid].battle < 0: _after(w)
		elif not q.outside.is_empty() and w.s.hour >= q.bell + 1.0: # the lucky ones find a way in, sooner if the road is clear
			shelter(w, 2 if q.wagon.state == "mended" else 1, false)
			if w.rng.randf() < 0.5 and not q.outside.is_empty(): q.lost.append(q.outside.pop_back())

static func _after(w: World) -> void:
	var q := rec(w)
	var t: Dictionary = w.s.setts[q.sid]
	q.won = t.owner == q.host
	for id in q.lost + q.outside: if w.rng.randf() < 0.5: _dies(w, q, Folk.person(w, id), "outside the gate, on the day of the fair")
	q.outside = []
	for p in Folk.town(w, t.id).people:
		if p.state == "here" and p.age > 17 and w.rng.randf() < (0.04 if q.won else 0.1) * (0.7 if q.wagon.state == "mended" else 1.0): _dies(w, q, p, "on the wall, on the day of the fair") # a mended wagon carries the wounded
	for p in Folk.town(w, t.id).people: if p.state == "dead" and not p.id in q.dead and p.sid == t.id: q.dead.append(p.id)
	q.stage = "after"
	w.log_event("fair", "%s %s. %d names will be read out in the morning." % [t.name, "still stands" if q.won else "has fallen", q.dead.size()], {"sid": t.id})
static func _dies(w: World, q: Dictionary, p: Dictionary, how: String) -> void:
	if p.is_empty() or p.state == "dead": return
	Folk.dead(w, p, how)
	q.dead.append(p.id)

static func skip(w: World) -> void: # let them settle it. Nothing here is put down to you
	var q := rec(w)
	if q.stage == "fair": w.advance(maxf(q.bell - w.s.hour, 0.0) + 1.0)
	for i in 120:
		if q.stage != "battle": break
		w.advance(1.0)
	morning(w)
static func morning(w: World) -> void: w.advance(fposmod(7.0 - w.s.hour, 24.0))

## Two people waiting to speak to you: whoever you stood beside, and somebody with a better offer.
static func offers(w: World) -> Array:
	var q := rec(w)
	var out := []
	var rest: Array = Realms.living(w).map(func(x): return x.id).filter(func(i): return i != q.host and i != q.foe)
	if Crowns.on(w): # whoever had the shortest way to come
		var far := {}
		for n in rest: far[n] = w.nearest_sett(w.s.setts[q.sid].pos, func(x): return x.owner == n).get("pos", Vector2.INF).distance_to(w.s.setts[q.sid].pos)
		rest.sort_custom(func(a, b): return far[a] < far[b])
	for n in [q.host] + rest + [q.foe]:
		if out.size() < 2 and not w.nation(n).has("fallen") and not n in out: out.append(n)
	return out
static func account(w: World) -> Array: # what the clerk writes down
	var q := rec(w)
	var t: Dictionary = w.s.setts[q.sid]
	var out := ["%s %s." % [t.name, "stands" if q.won else "was taken by the %s" % w.nation(q.foe).name], q.cause]
	var held := {"sign": "You held out the pens and said one word. The treaty is good for a season. Nobody who was there believes that it will last one.",
		"both": "You told two Marshals that it was both of them. Nobody believed you. It is written down all the same, in a very neat hand.",
		"gates": "You shouted for the gates, and half the fair was inside when they closed.",
		"between": "You stepped between two bodyguards. A man named Wilf is alive, and is telling everybody.",
		"nothing": "You stood there with the pens. They are still in your pocket.",
		"missed": "The Freehand who was to hold the pens was not there. The pens were held by a boy who turns a spit."}
	if held.has(q.get("noon", "")): out.append(held[q.noon])
	if q.has("signed"): return out
	out.append("The wagon in the gateway had been mended in time, and carried the wounded." if q.wagon.state == "mended" else "The wagon was still in the gateway. It stopped a charge, and it stopped some families.")
	out.append({"returned": "The gatekeepers had their wages. You gave them back.", "found": "Somebody found the gatekeepers' wages and handed them in.", "kept": "The gatekeepers' wages were never found. One bar was not dropped."}.get(q.purse, "The gatekeepers' wages were never found. One bar was not dropped."))
	if "child" in q.acts: out.append("%s was at home when the bell rang, because you had taken them there." % Folk.person(w, q.kid).name)
	if "gate" in q.acts: out.append("%d people say they are alive because you stood in the gate." % q.get("saved", 0))
	if q.acts.is_empty(): out.append("Your name is in the register of visitors, and nowhere else in this account.")
	return out

# ---------------------------------------------------------------- every year after
static func dawn(w: World) -> void:
	var q := rec(w)
	if q.is_empty() or w.s.hour < q.next: return
	q.next += YEAR
	if q.stage in ["fair", "battle"]: return
	var t: Dictionary = w.s.setts[q.sid]
	var how := ""
	if t.owner != q.host:
		if w.nation(q.host).has("fallen"): how = "in a field, under the old street signs"
		else:
			var over := w.nearest_sett(t.pos, func(x): return x.owner == q.host)
			if not over.is_empty():
				how = "at %s, across the line, because %s is in other hands" % [over.name, t.name]
				t = over
	q["at"] = t.id
	q["today"] = w.s.hour + 14.0
	q.held += 1
	t.trade = minf(t.trade + 0.3, 1.0)
	t["mood"] = minf(t.get("mood", 0.5) + 0.08, 1.0)
	w.log_event("fairday", "%s is held again%s. %s" % [KINDS[q.kind].name.capitalize(), " " + how if how != "" else " at %s" % t.name, "Two courts share a square until dark." if q.get("won") == null else "The banner in the square has a gap in it where the bell rang."] if q.has("won") else "%s is held at %s. %s" % [KINDS[q.kind].name.capitalize(), t.name, KINDS[q.kind].why], {"sid": t.id})
static func welcome(w: World, h: Dictionary) -> String: # how you are met when you come back
	var q := rec(w)
	if w.s.get("warrant", 70.0) <= 0.0: return "Your face is on the board by the scales. Somebody has given it a moustache. Two people move to stand in front of it."
	if w.at_war(w.s.setts[q.get("at", q.sid)].owner, w.s.player_nation): return "They know what you are. It is a fair. You are served last, and correctly."
	if "wagon" in q.acts: return "%s sees you across the square and holds up a wheel." % Folk.person(w, q.driver).name
	if h.get("honour", 0.0) > 20.0: return "Somebody has kept a place for you at the long table."
	return "Nobody looks up. It is a good fair."
