class_name Law extends RefCounted
## Crimes and what is known of them. world.s.cases: {id, sid, nation, kind, worth, h, look, face, witness, state}. state: open, answered, cold.
## Law belongs to whoever holds the town. A case needs a witness or a trace, and it travels on the road like any other news.
const KINDS := {"theft": {"text": "stealing", "grade": 1}, "burglary": {"text": "breaking into a shop", "grade": 1}, "brawl": {"text": "drawing steel in the street", "grade": 1}, "murder": {"text": "killing one of the townsfolk", "grade": 3}, "escape": {"text": "breaking out of the cells", "grade": 2}}
const CLOAKS := ["blue", "red", "grey", "green", "brown", "black", "ochre"]
const SENTENCE := ["a warning", "a fine or a day's labour", "a trial", "a trial for your life"]

static func commit(w: World, sid: int, kind: String, worth: float, cloak: int, face: bool, witness: int) -> Dictionary:
	if witness < 0 and not face: # only the empty shelf in the morning
		var t: Dictionary = w.s.setts[sid]
		News.add(w, "crime", "Somebody has been %s in %s. Nobody saw who." % [KINDS[kind].text, t.name], t.pos, {"sid": sid})
	var c := {"id": w._id(), "sid": sid, "nation": w.s.setts[sid].owner, "kind": kind, "worth": worth, "h": w.s.hour, "look": cloak, "face": face, "witness": witness, "state": "open" if witness >= 0 or face else "cold"}
	w.s.get_or_add("cases", []).append(c)
	if w.s.cases.size() > 40: w.s.cases.pop_front()
	return c

static func wanted(w: World, sid: int) -> Array: # open cases this town has heard of, under the same crown
	var t: Dictionary = w.s.setts[sid]
	return w.s.get("cases", []).filter(func(c): return c.state == "open" and c.nation == t.owner and w.s.hour >= News.due(w, w.s.setts[c.sid].pos, t.pos, c.h) + 2.0)

static func match_(c: Dictionary, cloak: int) -> float: # how well you fit what the witness described
	return (0.8 if c.face else 0.15) + (0.25 if c.look == cloak else -0.3)

static func grade(list: Array) -> int:
	var g := 0
	for c in list: g = maxi(g, KINDS[c.kind].grade + int(c.worth > 160.0))
	return mini(g + int(list.size() > 2), 3)
static func fine(list: Array) -> int:
	var n := 0.0
	for c in list: n += 30.0 + c.worth * 1.5
	return int(n)
static func close(w: World, list: Array, how := "answered") -> void: for c in list: c.state = how

static func dawn(w: World) -> void: # a description fades, unless it was murder
	for c in w.s.get("cases", []): if c.state == "open" and w.s.hour > c.h + 24.0 * (30.0 if c.kind != "murder" else 200.0): c.state = "cold"
