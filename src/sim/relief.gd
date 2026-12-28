class_name Relief extends RefCounted
## Bread for one hungry place, because somebody asked for it by name. It is an ordinary supply train on an ordinary road, and it can be lost like any other.
## If you ride in beside it, people see who brought it. convoy.asked marks the load. settlement.fed = the hour you last came in with one.
const PRICE := 60
const LOW := 0.5             # of a full store: below this a place is worth asking for
const SPARE := 40.0          # what has to be left where it comes from
const HEART := 0.10

static func hungriest(w: World, among: Array) -> Dictionary: # of ours, with a road that is not shut by tents
	var list: Array = among.filter(func(t): return t.owner == w.s.player_nation and t.battle < 0 and not t.has("siege") and Warden.level(t, "bread") < LOW)
	return list.reduce(func(a, b): return b if Warden.level(b, "bread") < Warden.level(a, "bread") else a) if not list.is_empty() else {}
static func source(w: World, t: Dictionary) -> Dictionary: # the nearest storehouse that can spare it and reach it: {from, path}
	var list: Array = w.s.setts.filter(func(x): return x.id != t.id and x.owner == t.owner and x.battle < 0 and not x.has("siege") and x.food >= Logistics.CARGO.relief + SPARE and Warden.level(x, "bread") > Warden.level(t, "bread") + 0.2)
	list.sort_custom(func(a, b): return a.pos.distance_squared_to(t.pos) < b.pos.distance_squared_to(t.pos))
	for x in list.slice(0, 8):
		var path: Array = w.logistics.route(x.id, t.id, t.owner)
		if path.size() < 2: path = w.logistics.route(x.id, t.id, t.owner, false) # with an enemy post on it. Somebody will have to ride along
		if path.size() >= 2: return {"from": x, "path": path}
	return {}
static func coming(w: World, sid: int) -> Dictionary: # a load that is on its way there already
	var list: Array = w.s.caravans.filter(func(c): return c.dest == sid and c.nation == w.s.player_nation and c.kind == "relief")
	return list[0] if not list.is_empty() else {}

## Why it cannot be done, or "".
static func block(w: World, t: Dictionary, gold: float) -> String:
	if not coming(w, t.id).is_empty(): return "Wagons are on their way there already"
	if gold < PRICE: return "You have not got %d gold" % PRICE
	return "Nobody near enough has bread to spare" if source(w, t).is_empty() else ""
static func send(w: World, t: Dictionary) -> Dictionary:
	var q := source(w, t)
	if q.is_empty(): return {}
	var c: Dictionary = w.logistics._send(q.from, t.id, "relief", q.path)
	if not c.is_empty(): c["asked"] = true
	return c
## The load is in. Returns what to add to the news of it.
static func came(w: World, c: Dictionary, helped: bool) -> String:
	if not c.get("asked", false): return ""
	var t: Dictionary = w.s.setts[c.dest]
	if not helped: return ""
	t["mood"] = minf(t.get("mood", 0.5) + (HEART if w.s.hour > t.get("fed", -999.0) + 24.0 * 5.0 else HEART * 0.3), 1.0)
	t["fed"] = w.s.hour
	Seats.mark(w, "bread", t.id, "you rode in with the bread")
	return " They had been counting loaves in %s, and they saw who rode in with it." % t.name
