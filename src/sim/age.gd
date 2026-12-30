class_name Age extends RefCounted
## Sixty years later. The same ground, places and borders, with what people did in the first age grown into it. world.s.first_age keeps what the second age is
## made from, and every change can say which part of it was the cause.
const YEARS := 60

static func second(w: World) -> bool: return w.s.has("first_age")
static func ready(w: World) -> bool: return not Shore.here(w) and w.s.winner >= 0 and not second(w)

## The next age of a world whose war is over. The old one is not touched.
static func turn(w: World, h: Dictionary, nat: int, diff: int) -> World:
	var old: Dictionary = bytes_to_var(var_to_bytes(w.to_save()))
	old.erase("far")
	var n := World.create(old.seed, 0, diff, false, old.nations.filter(func(q): return q.has("kind")).size() if old.has("many") else mini(old.nations.size(), [3, 2, 3][old.size]), old.size)
	var s := n.s
	n.rng.seed = hash([old.seed, "second age"])
	s["age"] = 2
	s["born"] = 24.0 if int(old.seed) % 2 else 48.0 # it is somebody else's summer
	s["first_age"] = {"setts": old.setts, "folk": old.get("folk", {}), "clauses": old.get("clauses", []), "peace": old.get("peace", {}), "dead": roundi(Graves.total(w)), "hour": old.hour, "pupils": old.get("pupils", []), "fates": old.get("fates", []),
		"hero": {"name": h.name, "honour": h.get("honour", 0.0), "level": h.level, "kills": h.kills, "weapon": h.gear.get("weapon"), "arts": h.get("arts", []), "retinue": h.retinue, "lessons": h.get("lessons", []), "saw_blood": h.get("dread", 0.0)}}
	# the borders are the ones you made
	s.nations = old.nations
	for q in s.nations:
		q["marshal"] = "%s %s" % [World._FIRST[n.rng.randi() % 24], q.marshal.split(" ")[-1]] if n.rng.randf() < 0.5 else n.person()
		q.think = s.hour + 24.0
		q.erase("own")
	for t in s.setts:
		var o: Dictionary = old.setts[t.id]
		t.owner = o.owner
		t.home = o.owner
		t.food = Logistics.STORAGE[t.type] * 0.7
		if o.has("art"): t["art"] = o.art
	for c in s.counties: c.home = s.setts[c.seat].owner
	for q in s.nations: if not q.has("fallen"):
		var mine: Array = s.setts.filter(func(t): return t.owner == q.id)
		if mine.is_empty(): q["fallen"] = 0.0
		else: q.capital = mine.reduce(func(a, b): return b if World.weight(b) > World.weight(a) else a).id
	s.player_nation = nat
	s.crowns = Realms.living(n).size()
	s.armies.clear()
	for q in Realms.living(n):
		var towns: Array = s.setts.filter(func(t): return t.owner == q.id and t.type > 0)
		if towns.is_empty(): towns = s.setts.filter(func(t): return t.owner == q.id)
		var many := clampi(roundi(World.HOSTS * n.share(q.id) * (0.5 if s.size == 1 else 1.0)), 1, 8)
		for i in many: n._raise(q.id, "%s Host" % World.HOST_NAMES[i], towns[i % towns.size()], 570.0, n.rng.randf_range(0, 20))
	n._gen_patrols(roundi(float(World.PATROLS) / Realms.living(n).size() * 0.5))
	s.truces = {}
	if Crowns.on(n): Crowns.opening(n)
	for p in s.posts: p.owner = n.nearest_sett(p.pos).owner
	for e in old.get("ways", {}): if old.ways[e].get("worn", 0.0) > 0.0 and s.ways.has(e): s.ways[e].worn = old.ways[e].worn # feet remember
	s["graves"] = []
	for g in old.get("graves", []): if g.has("place"):
		g.left = 0.0
		s.graves.append(g)
	for q in s.rivals: if n.nation(q.nation).has("fallen"): q.nation = Realms.living(n)[0].id
	# what slept, and what was never told
	var was: Array = old.get("fates", []).map(func(f): return f.id)
	s.erase("fates")
	Fate.begin(n, was)
	for f in old.get("fates", []): if f.stage != "resolved" and Fate.ALL[f.id].kind in ["great", "lesser"]:
		s.fates[0] = {"id": f.id, "stage": "buried", "h": 0.0, "omens": s.fates[0].omens, "clues": [], "rival": s.fates[0].rival, "ending": "", "acts": 0, "slept": true}
		break
	if old.get("toll", {}).get("state", "") == "dead": s["toll"] = {"i": old.toll.i, "paid": 0, "state": "dead", "until": 0.0, "proof": false, "known": false}
	s.erase("relics")
	Relics.begin(n)
	Relics.pass_on(n, old.get("relics", []))
	_statue(n, old)
	Marks.pass_on(n, old)
	s["annals"] = _annals(n, old)
	n.logistics = Logistics.new(n)
	n.advance(24.0 * 6.0)
	s.log.clear()
	return n

# ---------------------------------------------------------------- stone and paper
static func _statue(n: World, old: Dictionary) -> void:
	var h: Dictionary = n.s.first_age.hero
	var best := -1
	var most := -INF
	for sid in old.get("folk", {}): # where most people had a reason to remember you
		var v := 0.0
		for p in old.folk[sid].people: v += p.regard
		if v > most:
			most = v
			best = sid
	if best < 0: best = n.s.nations[n.s.player_nation].capital
	var t: Dictionary = n.s.setts[best]
	var truth: String = "helped people whose names are in the parish book"
	var wrong: String = "Who conquered this town with fire and mercy"
	if not old.get("clauses", []).is_empty():
		var c: Dictionary = old.clauses[0]
		truth = "made a crown write down a promise at %s, and %s" % [old.setts[c.sid].name, "made them keep it" if c.state != "broken" else "could not make them keep it"]
		wrong = "Who never signed anything"
	elif h.honour < -20.0:
		truth = "was feared, and with reason"
		wrong = "Beloved of all"
	n.s["statue"] = {"sid": best, "text": wrong, "truth": truth, "right": false, "holds": "a sword in the wrong hand"}
	if h.weapon is Dictionary: # your weapon is in a tomb, with somebody else's idea of you painted on the door
		var from: Vector2 = t.pos
		var list: Array = n.s.pois.filter(func(q): return DB.POIS[q.kind].get("dungeon", false))
		var q: Dictionary = list.reduce(func(a, b): return a if a.pos.distance_to(from) < b.pos.distance_to(from) else b)
		q["tomb"] = h.weapon
		q.name = "Tomb of %s" % h.name
		q.tier = 3

## What came between, each with the thing that caused it.
static func _annals(n: World, old: Dictionary) -> Array:
	var out := []
	var put := func(year: int, text: String, why: String) -> void: out.append({"year": year, "text": text, "why": why})
	var pc: Dictionary = old.get("peace", {})
	if not pc.is_empty(): put.call(1, "The peace was read aloud in every market.", "The congress chose %s." % Congress.PEACES[pc.kind].name)
	for c in old.get("clauses", []).slice(0, 3):
		var where: String = old.setts[c.sid].name
		put.call(9, "%s still has its %s. Other towns have begun to ask for one." % [where, c.kind] if c.state == "kept" else "%s stopped asking about its %s." % [where, c.kind], "The clause you wrote there was %s." % c.state)
	for q in old.get("pupils", []).slice(0, 2):
		put.call(22, "A drill hall opened with %s's name over the door. Three armies send people to it." % q.get("name", "somebody"), "You taught them, once.")
	for f in old.get("fates", []): if f.stage == "resolved": put.call(14, "Children play a game about %s. The end is wrong." % Fate.ALL[f.id].name, f.tale)
	var fell: Array = old.nations.filter(func(q): return q.has("fallen"))
	for q in fell.slice(0, 2): put.call(31, "Somebody was arrested for singing the anthem of the %s." % q.name, "It fell in your war.")
	var fair: Dictionary = old.get("fair", {})
	if fair.get("won") != null:
		var kid: Dictionary = {}
		for p in old.get("folk", {}).get(fair.sid, {"people": []}).people: if p.id == fair.kid: kid = p
		if not kid.is_empty() and kid.state != "dead": put.call(52, "%s, who was at the fair as a child, tells a crowd that the wagon was full of gold and the horse could talk. Somebody has the bill for the wheel." % kid.name, "%s The wheel was %s." % [fair.cause, fair.wagon.state])
	if n.s.first_age.dead > 0: put.call(40, "A bishop counted the names on the war stones and stopped at %d." % n.s.first_age.dead, "That is how many died in it.")
	put.call(YEARS, "The peace ended. It was about a bridge, or a wedding, or grain. By then nobody was alive who had signed it.", "Peace is a promise between people, and people end.")
	out.sort_custom(func(a, b): return a.year < b.year)
	return out

# ---------------------------------------------------------------- one street
## The households of a place, sixty years on. Each home keeps `grew`: [{text, why}], and `why` is always something in the first age's own record.
static func street(w: World, sid: int) -> Dictionary:
	var past: Dictionary = w.s.first_age
	var o: Dictionary = past.setts[sid]
	var was: Dictionary = past.folk[sid] if past.folk.has(sid) else Folk.make(w.s.seed, sid, o.type, false)
	var q := Folk.make(hash([w.s.seed, "second age"]), sid, w.s.setts[sid].type, false)
	for hh in q.homes:
		if hh.id >= was.homes.size(): continue
		var old: Dictionary = was.homes[hh.id]
		var kin: Array = was.people.filter(func(p): return p.hh == hh.id)
		var mine: Array = q.people.filter(func(p): return p.hh == hh.id)
		var grew := []
		var dead: Array = kin.filter(func(p): return p.state == "dead")
		var lost: Array = kin.filter(func(p): return p.state in ["missing", "taken"])
		var gone: bool = kin.all(func(p): return p.state in ["dead", "gone", "missing"])
		var loved: Dictionary = kin.reduce(func(a, b): return a if a.regard >= b.regard else b)
		var line: String = old.name
		if gone:
			line = hh.name
			grew.append({"text": "Nobody called %s has lived here in living memory. The %s family bought it from the crown." % [old.name, hh.name], "why": old.log[0].text if not old.log.is_empty() else "The last of the %s family left in the war." % old.name, "from": "gone"})
		elif old.purse > 85.0: grew.append({"text": "The %s's is three houses now, with one door bricked up." % old.trade, "why": "The %s family came out of the war with money. %s" % [old.name, _paid(old)], "from": "purse"})
		elif old.purse < 0.0:
			hh.trade = "tanner" if old.trade != "tanner" else "chandler"
			for p in mine: if p.trade == old.trade: p.trade = hh.trade
			grew.append({"text": "It was a %s's. Now it smells of a %s's." % [old.trade, hh.trade], "why": "The %s family owed more than the tools were worth." % old.name, "from": "purse"})
		if not dead.is_empty() and not gone: grew.append({"text": "There is a chair nobody sits in, and nobody remembers why.", "why": "%s died in the war." % dead[0].name, "from": "dead"})
		elif not lost.is_empty() and not gone: grew.append({"text": "They leave a lamp in the window on market nights. It is just what they do.", "why": "%s never came home." % lost[0].name, "from": "missing"})
		if loved.regard >= 25.0 and not gone:
			var name_: String = past.hero.name.split(" ")[0]
			mine[0].name = "%s %s" % [name_, line]
			grew.append({"text": "There has been a %s in this family ever since." % name_, "why": "%s used to say of you: \"%s\"" % [loved.name, loved.mem[0].text if not loved.mem.is_empty() else "They were kind to us."], "from": "regard"})
		elif loved.regard <= -20.0: grew.append({"text": "They spit when they pass the statue.", "why": "%s said: \"%s\"" % [loved.name, loved.mem[0].text if not loved.mem.is_empty() else "They know what they did."], "from": "regard"})
		hh.name = line
		for p in mine:
			p.name = "%s %s" % [p.name.split(" ")[0], line]
			p["of"] = loved.name if not gone else ""
		hh["grew"] = grew
	var all := []
	if o.has("art"): all.append({"text": "They do things here with %s that people travel to see." % Shore.ARTS[o.art].name.to_lower(), "why": "You brought it back over the sea and stayed two days to teach it.", "from": "art"})
	if o.has("imports"): all.append({"text": "There is a shop with a thumbprint for a sign.", "why": "A crate of %s from %s was opened here." % [o.imports.goods, o.imports.from], "from": "imports"})
	if o.get("retaken", 0) > 0 or o.owner != o.home: all.append({"text": "The street signs have been painted over at least twice.", "why": "%s changed hands in the war." % o.name, "from": "owner"})
	if o.has("fort") and o.fort.walls.any(func(x): return x < 0.7): all.append({"text": "Half the houses on the east side are built of very good, very large stones.", "why": "The wall came down in the war, and nobody wastes stone.", "from": "walls"})
	all.append_array(Marks.echoes(w, sid))
	for c in past.clauses: if c.sid == sid: all.append({"text": "Market day begins with a clerk reading one sentence nobody listens to.", "why": "It is the clause you left here about the %s. It was %s." % [c.kind, c.state], "from": "clause"})
	q["grew"] = all
	return q
static func _paid(old: Dictionary) -> String:
	for l in old.log: if "Paid" in l.text or "Bought" in l.text or "came home" in l.text: return l.text
	return "Work, mostly."
static func changes(w: World, sid: int) -> Array: # everything in this place that has a cause, homes first
	var q := Folk.town(w, sid)
	var out: Array = []
	for hh in q.homes: out.append_array(hh.get("grew", []))
	return out + q.get("grew", [])

## Somebody in a tavern whose grandparent ate at your fire.
static func grandchild(w: World, sid: int) -> Dictionary:
	if not second(w) or w.s.statue.sid != sid or w.s.first_age.hero.retinue.is_empty() or w.s.has("kin_hired"): return {}
	var m: Dictionary = w.s.first_age.hero.retinue[0]
	return {"type": m.type, "name": "%s %s" % [World._FIRST[int(w.s.seed) % 24], m.name.split(" ")[-1]], "of": m.name}
