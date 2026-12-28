class_name Warden extends RefCounted
## A province is three counties and the city they all look to. A Warden sits there and gives one order at a time, and all of the province that is still
## theirs keeps it. Counties have a voice in what it is, and a county whose war table you have worked for lends you its voice.
## province.capital = sid; province.edict = {kind, nation, since, until, by: "you" or "warden"}; province.voices = {county: hour it runs out};
## province.shaken = {nation, until}: their city has fallen, and they have not got over it.
const LASTS := 20.0          # days an order stands if you asked for it
const OWN := 12.0            # and if the Warden thought of it
const EDICTS := {
	"granary": {"name": "Open the granaries", "does": "every town and village is in better heart each day, and eats more", "cry": "The granaries are open. One measure a head, and nobody is to be asked why."},
	"carts": {"name": "Every cart to the front", "does": "hosts of ours in the province are fed out of its stores", "cry": "Every cart in the province goes to the front, and comes back empty."},
	"walls": {"name": "Walls before roofs", "does": "walls mend twice as fast, and besieged places hold out longer", "cry": "No mason is to mend a roof while there is a hole in a wall."},
	"levy": {"name": "One from every house", "does": "hosts at rest here fill up two fifths faster, and people like it less each day", "cry": "One from every house. The Warden's own house has sent two."},
	"bell": {"name": "Doors shut at the bell", "does": "traitors and fire-raisers find no work here, and hosts of theirs that come near are seen", "cry": "Doors are shut at the bell, and whoever is outside one will be asked about it."}}

static func capital(w: World, pid: int) -> Dictionary:
	var p: Dictionary = w.s.provinces[pid]
	if not p.has("capital"): # the city nearest the middle of it all
		var c := Vector2.ZERO
		for cid in p.counties: c += w.s.counties[cid].pos / p.counties.size()
		var seats: Array = p.counties.map(func(cid): return w.s.setts[w.s.counties[cid].seat])
		p["capital"] = seats.reduce(func(a, b): return b if b.type > a.type or b.type == a.type and b.pos.distance_squared_to(c) < a.pos.distance_squared_to(c) else a).id
	return w.s.setts[p.capital]
static func is_capital(w: World, t: Dictionary) -> bool: return capital(w, t.province).id == t.id
static func title(w: World, pid: int) -> String: # the Warden, by name. A new flag means a new Warden
	var r := Chamber.roll(w, ["warden", pid, capital(w, pid).owner])
	return "%s %s" % [World._FIRST[r.randi() % World._FIRST.size()], World._LAST[r.randi() % World._LAST.size()]]

static func order(w: World, pid: int) -> Dictionary: # what is being kept there now, or {}
	var e: Dictionary = w.s.provinces[pid].get("edict", {})
	return e if not e.is_empty() and e.until > w.s.hour and capital(w, pid).owner == e.nation else {}
static func has(w: World, t: Dictionary, kind: String) -> bool:
	var e := order(w, t.province)
	return not e.is_empty() and e.kind == kind and e.nation == t.owner
static func shaken(w: World, t: Dictionary) -> bool:
	var q: Dictionary = w.s.provinces[t.province].get("shaken", {})
	return not q.is_empty() and q.until > w.s.hour and q.nation == t.owner

# ---------------------------------------------------------------- who has a say
static func counties(w: World, pid: int, nat: int) -> Array: # those whose seat is still theirs
	return w.s.provinces[pid].counties.filter(func(cid): return w.s.setts[w.s.counties[cid].seat].owner == nat)
static func needed(w: World, pid: int, nat: int) -> int: return mini(counties(w, pid, nat).size(), 2)
static func voices(w: World, pid: int, nat: int) -> Array: # the counties that would speak up for you
	var v: Dictionary = w.s.provinces[pid].get("voices", {})
	return counties(w, pid, nat).filter(func(cid): return v.get(cid, -1.0) > w.s.hour)
## You did something for this county. Returns what to tell you about it.
static func lend(w: World, sid: int) -> String:
	var t: Dictionary = w.s.setts[sid]
	var nat: int = w.s.player_nation
	var top := capital(w, t.province)
	if t.owner != nat or top.owner != nat or not t.county in counties(w, t.province, nat): return ""
	w.s.provinces[t.province].get_or_add("voices", {})[t.county] = w.s.hour + 24.0 * 24.0
	var n := voices(w, t.province, nat).size()
	var need := needed(w, t.province, nat)
	return "%s will speak for you in %s (%d of %d). %s" % [w.s.counties[t.county].name, top.name, mini(n, need), need, "The Warden will hear you now." if n >= need else "One more county, and the Warden will have to listen."]

static func declare(w: World, pid: int, kind: String, by: String) -> void:
	var top := capital(w, pid)
	w.s.provinces[pid]["edict"] = {"kind": kind, "nation": top.owner, "since": w.s.hour, "until": w.s.hour + 24.0 * (LASTS if by == "you" else OWN), "by": by}
	if by == "you":
		w.s.provinces[pid]["voices"] = {} # they have said their piece
		for cid in counties(w, pid, top.owner): Seats.mark(w, "edict", w.s.counties[cid].seat, "you had the Warden order: %s" % EDICTS[kind].name.to_lower())
	if top.owner == w.s.player_nation: w.log_event("edict", "By order of the Warden of %s: %s" % [w.s.provinces[pid].name, EDICTS[kind].cry], {"sid": top.id, "to": top.owner})

# ---------------------------------------------------------------- what comes of it
static func dawn(w: World) -> void:
	var day := int(w.s.hour / 24.0)
	for p in w.s.provinces:
		var top := capital(w, p.id)
		if order(w, p.id).is_empty() and top.battle < 0 and posmod(day + p.id, 4) == 0: declare(w, p.id, _own_mind(w, p, top.owner), "warden")
		var e := order(w, p.id)
		if e.is_empty(): continue
		var folk: Array = w.s.setts.filter(func(t): return t.province == p.id and t.owner == e.nation)
		match e.kind:
			"granary":
				for t in folk:
					t["mood"] = minf(t.get("mood", 0.5) + 0.015, 0.9)
					if not t.has("siege"): t.food = maxf(t.food - Logistics.STORAGE[t.type] * 0.012, minf(t.food, 10.0))
			"levy": for t in folk: t["mood"] = maxf(t.get("mood", 0.5) - 0.006, 0.2)
			"carts":
				for a in w.s.armies: if a.nation == e.nation and a.supply < 80.0 and a.state != "fight":
					var from := w.nearest_sett(a.pos, func(t): return t.owner == e.nation and t.battle < 0 and not t.has("siege") and t.food > Logistics.STORAGE[t.type] * 0.25)
					if from.is_empty() or from.province != p.id or from.pos.distance_to(a.pos) > w.far(1100.0): continue
					from.food -= 9.0
					a.supply = minf(a.supply + 9.0, 100.0)
			"bell": if e.nation == w.s.player_nation:
				for a in w.s.armies: if not a.known and w.at_war(a.nation, e.nation) and folk.any(func(t): return t.pos.distance_to(a.pos) < w.far(700.0)): a.known = true

static func _own_mind(w: World, p: Dictionary, nat: int) -> String: # what a sensible Warden would do
	var folk: Array = w.s.setts.filter(func(t): return t.province == p.id and t.owner == nat)
	if folk.any(func(t): return t.has("siege")): return "walls"
	var mood := 0.0
	var fed := 0.0
	for t in folk:
		mood += t.get("mood", 0.5) / folk.size()
		fed += t.food / Logistics.STORAGE[t.type] / folk.size()
	if mood < 0.42 and fed > 0.35: return "granary"
	if fed > 0.55 and w.s.armies.any(func(a): return a.nation == nat and a.supply < 45.0 and folk.any(func(t): return t.pos.distance_to(a.pos) < w.far(1100.0))): return "carts"
	if w.s.armies.any(func(a): return a.nation == nat and not a.get("patrol", false) and a.men < 300.0 and a.loc >= 0 and w.s.setts[a.loc].province == p.id): return "levy"
	return "bell" if Chamber.roll(w, ["warden", p.id, int(w.s.hour / 24.0)]).randf() < 0.5 else "walls"

## The city a province looks to has changed hands, and everybody in it who has not feels the floor move.
static func fallen(w: World, t: Dictionary, from: int) -> void:
	if from == t.owner or not is_capital(w, t): return
	var p: Dictionary = w.s.provinces[t.province]
	p.erase("edict")
	p.erase("voices")
	var left: Array = w.s.setts.filter(func(x): return x.province == p.id and x.owner == from)
	if left.is_empty(): return
	p["shaken"] = {"nation": from, "until": w.s.hour + 24.0 * 8.0}
	for x in left:
		x["mood"] = maxf(x.get("mood", 0.5) - 0.08, 0.0)
		if x.has("siege"): x.siege.will = maxf(x.siege.will - 0.12, 0.0)
	w.log_event("shaken", "%s was the city all of %s looked to. %d places still under the %s flag are wondering what it is for." % [t.name, p.name, left.size(), w.nation(from).adj], {"sid": t.id, "to": t.owner, "from": from})
