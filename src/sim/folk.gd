class_name Folk extends RefCounted
## Named townsfolk. Every settlement has the same households whoever looks, made from its seed when somebody first needs them, and kept in world.s.folk[sid].
## Household: {id, name, trade, purse, week, log}. Person: {id, sid, name, age, trade, hh, state, regard, mem, rival, friend, want, saw, secret}.
## state: here, away, missing, taken, hurt, dead, gone, jailed. The truth of where they are is in `at` (sid or -1) and `pos`; what the family knows is in the want.
const TRADES := ["carter", "miller", "carter", "baker", "smith", "weaver", "healer", "watch", "brewer", "mason", "clerk", "fisher", "tanner", "widow", "chandler"]
const HOUSES := [6, 9, 14]
const NEED := 2.1                                    # what a household eats in a day, in gold, at usual prices
const FARE := 16.0                                   # a carter's pay for one load brought in
const LOOKS := ["Mild", "Sharp-tongued", "Cheerful", "Weary", "Proud", "Nervous", "Kind", "Stubborn"]
const SECRETS := ["waters the beer", "writes to a cousin on the other side of the war", "was a deserter once", "buried two hundred gold and forgot where", "cannot read, and signs things anyway", "is in love, and it is hopeless", "saw who opened the gate the last time the town fell", "steals bread for the family next door"]

static func town(w: World, sid: int) -> Dictionary:
	var all: Dictionary = w.s.get_or_add("folk", {})
	if all.has(sid): return all[sid]
	all[sid] = make(w.s.seed, sid, w.s.setts[sid].type, Shore.here(w)) if not Age.second(w) else Age.street(w, sid)
	return all[sid]

static func make(seed_: int, sid: int, type: int, far: bool) -> Dictionary: # the same people whoever asks
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed_, sid, "households"])
	var q := {"homes": [], "people": []}
	for i in HOUSES[type]:
		var hh := {"id": i, "name": World._LAST[(r.randi() + i) % World._LAST.size()] if not far else Shore.LAST[(r.randi() + i) % Shore.LAST.size()], "trade": TRADES[i], "purse": r.randf_range(20.0, 60.0), "week": 0.0, "log": []}
		q.homes.append(hh)
		for k in 1 + int(r.randf() < 0.75 or hh.trade == "carter") + int(r.randf() < 0.4): # somebody waits up for every carter
			var trade: String = hh.trade if k == 0 else ["spouse", "child", "parent"][mini(k - 1, 2)]
			q.people.append({"id": sid * 1000 + q.people.size(), "sid": sid, "name": (World._FIRST[r.randi() % World._FIRST.size()] if not far else Shore.FIRST[r.randi() % Shore.FIRST.size()]) + " " + hh.name, "age": [r.randi_range(24, 58), r.randi_range(22, 56), r.randi_range(9, 19)][mini(k, 2)], "trade": trade,
				"hh": i, "state": "here", "regard": 0.0, "mem": [], "want": {}, "saw": [], "look": LOOKS[r.randi() % LOOKS.size()], "secret": SECRETS[r.randi() % SECRETS.size()] if r.randf() < 0.4 else ""})
	for p in q.people: # one friend and one rival each, from other houses
		var others: Array = q.people.filter(func(o): return o.hh != p.hh and o.age > 16)
		p["friend"] = others[r.randi() % others.size()].id
		p["rival"] = others[r.randi() % others.size()].id
	return q

static func person(w: World, id: int) -> Dictionary:
	if id < 0: return {}
	for p in town(w, id / 1000).people: if p.id == id: return p
	return {}
static func house(w: World, p: Dictionary) -> Dictionary: return town(w, p.id / 1000).homes[p.hh]
static func family(w: World, p: Dictionary) -> Array: return town(w, p.id / 1000).people.filter(func(o): return o.hh == p.hh and o.id != p.id and not o.state in ["dead", "gone"])
static func about(w: World, sid: int) -> Array: # who can be met here today: residents at home, and those held or lying hurt here
	return town(w, sid).people.filter(func(p): return p.state == "here" and p.sid == sid) + visitors(w, sid)
static func visitors(w: World, sid: int) -> Array:
	var out := []
	for k in w.s.get("folk", {}): for p in w.s.folk[k].people: if p.state in ["taken", "hurt", "here"] and p.get("at", p.sid) == sid and k != sid: out.append(p)
	return out

static func remember(w: World, p: Dictionary, text: String, by := 0.0) -> void: # what they will say of you
	p.regard = clampf(p.regard + by, -100.0, 100.0)
	p.mem.push_front({"h": w.s.hour, "text": text})
	if p.mem.size() > 4: p.mem.pop_back()
static func note(w: World, hh: Dictionary, text: String) -> void:
	hh.log.push_front({"h": w.s.hour, "text": text})
	if hh.log.size() > 8: hh.log.pop_back()
static func title(p: Dictionary) -> String: return "%s, %s" % [p.name, p.trade if not p.trade in ["spouse", "child", "parent"] else "of the household"]

# ---------------------------------------------------------------- carters
static func drivers(w: World, sid: int) -> Array:
	return town(w, sid).people.filter(func(p): return p.trade == "carter" and p.state == "here" and p.get("back", 0.0) <= w.s.hour)

static func hire(w: World, c: Dictionary) -> bool: # false when nobody in the place is left to drive
	var who := drivers(w, c.source)
	if who.is_empty(): return false
	var p: Dictionary = who[0]
	for q in who: if house(w, q).purse < house(w, p).purse: p = q # whoever needs it most asks first
	c["driver"] = p.id
	p.state = "away"
	return true

static func arrived(w: World, c: Dictionary) -> void:
	if c.has("share"): w.log_event("share", "Your share of the load to %s came home." % w.s.setts[c.dest].name, {"gold": c.share * 1.45})
	var p := person(w, c.get("driver", -1))
	if p.is_empty() or p.state != "away": return
	p.state = "here"
	p["back"] = w.s.hour + 14.0
	var hh := house(w, p)
	hh.purse += FARE
	hh.week += FARE
	c.erase("driver")

## The wagons are taken. What became of the driver is settled here and now, and somebody saw it.
static func lost(w: World, c: Dictionary, by: int, who: String) -> void:
	if c.has("share"): w.log_event("share", "The load you had a share in never reached %s." % w.s.setts[c.dest].name, {"gold": 0.0})
	var p := person(w, c.get("driver", -1))
	c.erase("driver")
	if p.is_empty() or p.state != "away": return
	var hamlets: Array = w.s.hamlets.filter(func(h): return h.empty <= 0.0)
	var h: Dictionary = hamlets.reduce(func(a, b): return a if a.pos.distance_squared_to(c.pos) < b.pos.distance_squared_to(c.pos) else b) if not hamlets.is_empty() else {}
	var roll := w.rng.randf()
	p["truth"] = "hurt" if roll < 0.4 else "taken" if roll < 0.75 else "dead"
	p.state = "missing"
	p["pos"] = c.pos
	p["since"] = w.s.hour
	p["by"] = by
	p["hamlet"] = h.get("id", -1)
	p["at"] = w.nearest_sett(c.pos, func(t): return t.owner == by).get("id", p.sid) if p.truth == "taken" else p.sid
	p["until"] = w.s.hour + 24.0 * w.rng.randf_range(12.0, 22.0)
	p["seen"] = false # whether anyone at home has been told
	p.erase("found_dead")
	for o in w.s.hamlets: if o.has("saw"): o.saw = o.saw.filter(func(s): return s.pid != p.id) # it is the last time that counts
	if h.is_empty(): return
	h.get_or_add("saw", []).push_front({"h": w.s.hour, "pid": p.id, "pos": c.pos, "food": c.food, "text": "%s stopped the wagons on the road below us. %s" % [who.capitalize() if not who.begins_with("the ") else "The" + who.substr(3), {"hurt": "The carter crawled up to our door with a broken leg. They are in the back room.",
		"taken": "They tied the carter's hands and took them along, towards %s." % w.s.setts[p.at].name, "dead": "The carter would not let go of the reins. We put a blanket over them. Somebody should do more."}[p.truth]]})
	if h.saw.size() > 4: h.saw.pop_back()

static func find(w: World, p: Dictionary) -> void: # the truth is out: they are where they are
	if p.state != "missing": return
	p.state = p.truth if p.truth != "dead" else "missing"
	p.seen = true
	News.add(w, "folk", "%s of %s has been found: %s." % [p.name, w.s.setts[p.sid].name, {"hurt": "hurt, and among friends", "taken": "held in " + w.s.setts[p.at].name, "dead": "dead beside the road"}[p.truth]], p.pos, {"pid": p.id})

static func home(w: World, p: Dictionary, how: String) -> void:
	p.state = "here"
	p["at"] = p.sid
	p["back"] = w.s.hour + 72.0
	note(w, house(w, p), "%s came home, %s." % [p.name, how])
	for o in family(w, p): if o.want.get("kind", "") == "find": o.want = {}

static func dead(w: World, p: Dictionary, how: String) -> void:
	p.state = "dead"
	note(w, house(w, p), "%s died, %s." % [p.name, how])
	for o in family(w, p): if o.want.get("kind", "") == "find": o.want = {}

# ---------------------------------------------------------------- each morning
static func dawn(w: World) -> void:
	for sid in w.s.get("folk", {}):
		var t: Dictionary = w.s.setts[sid]
		var q: Dictionary = w.s.folk[sid]
		var price := w.logistics.market(t)
		var shut: bool = t.has("siege") or t.battle >= 0
		var fed: float = t.food / Logistics.STORAGE[t.type]
		var worry := 0.0
		var under := {} # who lives under which roof, sorted once
		for p in q.people: under.get_or_add(p.hh, []).append(p)
		for hh in q.homes:
			if hh.get("gone", false): continue
			var hands := []
			var mouths := 0
			for p in under.get(hh.id, []):
				if p.state != "here": continue
				mouths += 1
				if p.age > 14: hands.append(p)
			var pay := 0.0
			var able: bool = hands.any(func(p): return p.trade == hh.trade)
			match hh.trade:
				"carter": pay = 0.7 if able and not shut else 0.0 # the rest comes by the load
				"miller", "baker": pay = 3.6 * smoothstep(0.05, 0.5, fed)
				"smith": pay = 3.1 + (1.5 if shut else 0.0)
				"mason": pay = 2.4 + 1.8 * (1.0 - (t.fort.walls.min() if t.get("fort", {}).get("walls", []) else 1.0))
				"fisher": pay = 2.9 * (0.5 if Country.frozen(w) else 1.0) * (0.3 if shut else 1.0)
				"healer": pay = 2.6 + (1.4 if Country.season(w) == 3 else 0.0)
				"widow": pay = 1.5
				_: pay = 2.9 * (0.55 if shut else 1.0) * (0.8 + 0.4 * t.trade)
			if not able: pay *= 0.35 # odd jobs, and neighbours
			hh.week = hh.week * 0.86 + pay
			hh.purse = minf(hh.purse + pay - NEED * price * (0.55 + 0.2 * mouths), 160.0)
			if hh.purse < 0.0: worry += 1.0
			if hh.purse < -45.0:
				if w.rng.randf() < 0.25: _leave(w, sid, hh)
				hh.purse = -45.0
		for p in q.people: _day(w, t, q, p, fed)
		t["mood"] = clampf(lerpf(t.get("mood", 0.5), clampf(0.75 * fed + 0.35 - worry / q.homes.size() * 0.6 - t.refugees * 0.004, 0.0, 1.0), 0.05), 0.0, 1.0)

static func _day(w: World, t: Dictionary, q: Dictionary, p: Dictionary, fed: float) -> void:
	if p.state in ["dead", "gone"]: return
	if p.state == "missing" and not p.get("seen", false) and w.s.hour > p.since + 40.0: # overdue
		p.seen = true
		var kin := family(w, p)
		note(w, q.homes[p.hh], "%s did not come home from the road." % p.name)
		if not kin.is_empty(): kin[0].want = {"kind": "find", "who": p.id, "h": w.s.hour}
		News.add(w, "folk", "%s, carter of %s, is overdue. The family is asking everyone who comes through the gate." % [p.name, t.name], t.pos, {"pid": p.id, "sid": t.id})
	if p.state in ["missing", "hurt", "taken"] and w.s.hour > p.get("until", INF): # time settles it if nobody else does
		if p.truth == "dead": dead(w, p, "on the road")
		else: home(w, p, "thin and quiet" if p.truth == "taken" else "on a crutch")
	if p.trade == "carter" and p.state in ["dead", "missing", "taken", "hurt"] and w.s.hour > p.since + 24.0 * 9.0: # somebody takes up the reins
		for o in q.people: if o.hh == p.hh and o.state == "here" and o.age > 14 and o.trade != "carter":
			o.trade = "carter"
			note(w, q.homes[p.hh], "%s has taken up the reins." % o.name)
			break
	if p.state != "here": return
	if not p.want.is_empty():
		if w.s.hour > p.want.h + 24.0 * 14.0 and not p.want.kind in ["find", "clause"]: p.want = {}
		return
	if p.age < 16 or w.rng.randf() > 0.045: return
	var hh: Dictionary = q.homes[p.hh]
	var kinds := []
	if hh.purse < 5.0: kinds += ["debt", "debt"]
	if p.trade in ["miller", "baker"] and fed < 0.45: kinds += ["grain", "grain"]
	if t.has("siege") or t.refugees > 20.0: kinds.append("fever")
	if q.people.any(func(o): return o.hh == p.hh and o.id != p.id and o.age in range(15, 30)) and w.besiegers(t.id).size() > 0: kinds.append("son")
	if q.homes.any(func(o): return o.purse < -10.0) and hh.purse > 30.0: kinds.append("thief")
	kinds += ["feud", "letter"]
	p.want = {"kind": kinds[w.rng.randi() % kinds.size()], "h": w.s.hour}
	if p.want.kind == "thief":
		var poor: Array = q.homes.filter(func(o): return o.purse < -10.0)
		var suspects: Array = q.people.filter(func(o): return o.hh == poor[0].id and o.state == "here" and o.age > 10)
		if suspects.is_empty(): p.want = {}
		else:
			p.want["who"] = suspects[0].id # they were hungry
			var n: Dictionary = q.people[w.rng.randi() % q.people.size()]
			n.saw.push_front({"h": w.s.hour, "text": "I saw %s come over the wall behind the %s's, late, with something under a coat." % [suspects[0].name, hh.trade], "who": suspects[0].id})
	elif p.want.kind == "letter":
		var near: Array = w.s.setts.filter(func(x): return x.id != t.id and x.pos.distance_to(t.pos) < w.far(1100.0))
		if near.is_empty(): p.want = {}
		else: p.want["sid"] = near[w.rng.randi() % near.size()].id

static func _leave(w: World, sid: int, hh: Dictionary) -> void: # nothing left to stay for
	hh["gone"] = true
	var t: Dictionary = w.s.setts[sid]
	var to := w.nearest_sett(t.pos, func(x): return x.id != sid and not x.has("siege") and x.food > Logistics.STORAGE[x.type] * 0.5)
	for p in w.s.folk[sid].people: if p.hh == hh.id and p.state == "here":
		p.state = "gone" if to.is_empty() else "here"
		if not to.is_empty(): p["at"] = to.id
		p["sid"] = p.sid if to.is_empty() else to.id
	note(w, hh, "The %ss sold the door off its hinges and left for %s." % [hh.name, to.get("name", "nobody knows where")])
	if not to.is_empty(): to.refugees += 4.0
	News.add(w, "folk", "The %s family have left %s. The %s's shop is dark." % [hh.name, t.name, hh.trade], t.pos, {"sid": sid})

## War passes through: some are killed, some run.
static func stormed(w: World, t: Dictionary, cruel: bool) -> void:
	Quarters.stormed(w, t)
	Seats.stormed(w, t)
	if not w.s.get("folk", {}).has(t.id): return
	for p in w.s.folk[t.id].people:
		if p.state != "here" or p.sid != t.id: continue
		if w.rng.randf() < (0.14 if cruel else 0.03): dead(w, p, "the day %s fell" % t.name)

# ---------------------------------------------------------------- what they say
static func greeting(w: World, p: Dictionary) -> String:
	if p.state == "taken": return "\"Keep your voice down. They count us twice a day.\""
	if p.state == "hurt": return "\"I would get up, but the leg has other ideas.\""
	if not p.mem.is_empty():
		var days := int((w.s.hour - p.mem[0].h) / 24.0)
		return "\"%s %s\"" % [p.mem[0].text, "I have not stopped thinking about it." if days < 2 else "That was %d days ago. I still tell people." % days if p.regard >= 0.0 else "Do not think I have forgotten."]
	return {"Mild": "\"Good day to you.\"", "Sharp-tongued": "\"If you are selling, no. If you are buying, louder.\"", "Cheerful": "\"A new face! We were running out.\"", "Weary": "\"Mind the step. Everyone else has not.\"", "Proud": "\"You may speak.\"", "Nervous": "\"You are not from the reeve, are you?\"", "Kind": "\"You look like you slept in a ditch. Have you eaten?\"", "Stubborn": "\"I was standing here first.\""}[p.look]

static func plea(w: World, p: Dictionary) -> String:
	var t: Dictionary = w.s.setts[p.sid]
	match p.want.get("kind", ""):
		"find": return "\"%s took a load out %d days ago and never came back. Somebody on that road must have seen something.\"" % [person(w, p.want.who).name, int((w.s.hour - person(w, p.want.who).since) / 24.0)]
		"clause": return "\"They have forgotten the paper already. You wrote it. Come to the hall with me.\""
		"debt": return "\"We are behind. Forty gold would carry us to the end of the month. I will pay it back, and I will hate every day until I do.\""
		"grain": return "\"The stones are turning on nothing. Bring me 20 grain and %s eats tomorrow.\"" % t.name
		"fever": return "\"The little one is burning up. The healer has no herbs left. Two bundles, that is all.\""
		"son": return "\"They have put my boy on the wall. He is sixteen, whatever he told them. A word from you to the captain and he is home.\""
		"thief": return "\"Somebody has been in my store. Twice. I want to know who, and then I want to decide whether I am angry.\""
		"feud": return "\"%s and I have not spoken since the business with the fence. It is a small town. Tell me I am right, or tell me to stop.\"" % person(w, p.rival).name
		"letter": return "\"I have a letter for somebody in %s. The riders read them. You do not look like you would bother.\"" % w.s.setts[p.want.sid].name
	return ""
