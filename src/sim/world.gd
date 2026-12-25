class_name World extends RefCounted
## The strategic layer: pure data in `s` (saved verbatim), no scene nodes. Runs headless.
signal event(kind: String, text: String, data: Dictionary)

const ARMIES := 8            # field hosts per nation; they come first in s.armies, nation by nation
const PATROLS := 10          # small roaming warbands per nation, outside the council's plans
const HOST_NAMES := ["First", "Second", "Third", "Fourth", "Fifth", "Sixth", "Seventh", "Eighth"]
const ARMY_MAX := 780.0
const PATROL_MAX := 165.0
const SPEED := 80.0          # metres per hour of marching
const DAWN := 6.0
const DUSK := 20.0
const LOYALTY := 14.0        # how much better another plan must look at dawn before a host drops the one it has
const MUSTER_H := 36.0
const SIEGE_H := [30.0, 54.0, 78.0]
const ASSAULT_H := [48.0, 72.0, 96.0]
const OBJECTIVES := [
	["Village approach", "Village square"],
	["Outworks", "Town gate", "Town square"],
	["Siege lines", "City gate", "Market ward", "Citadel square"],
]
const RELIEF := [54, 105, 165]
const VALUE := [6.0, 11.0, 19.0]
const CAP := [165.0, 360.0, 690.0]
const WALL := [1.1, 1.3, 1.55]
const TYPE_NAMES := ["Village", "Town", "City"]

var s := {}
var land: Land
var logistics: Logistics
var rng := RandomNumberGenerator.new()
var links := {}              # sid -> neighbouring sids
var _acc := 0.0
var _boon_cache := {}

const RADII := [38.0, 64.0, 118.0]
static func radius(t: Dictionary) -> float: return t.r if t.has("r") else [34.0, 48.0, 68.0][t.type] # places in older saves keep their size
func far(d: float) -> float: return d * (1.45 if land.terrain_version >= 3 else 1.0) # "nearby" on a sparser map
static func weight(t: Dictionary) -> int: return [1, 2, 4][t.type]

# ---------------------------------------------------------------- generation
static func create(world_seed: int, player_nation := 0, diff := 1, warmup := true) -> World:
	var w := World.new()
	w.rng.seed = world_seed
	w.land = Land.new(world_seed)
	w.s = {"seed": world_seed, "terrain_version": w.land.terrain_version, "hour": 8.0, "version": 1, "player_nation": player_nation, "diff": diff, "nations": [], "provinces": [], "counties": [],
		"setts": [], "armies": [], "battles": [], "pois": [], "edges": [], "log": [], "petitions": [], "exiles": [], "winner": -1, "next_id": 1, "muster_scale": 3}
	w._gen_politics()
	w._gen_settlements()
	w._gen_roads()
	w._gen_pois()
	w._gen_armies()
	w.land.make_waterways(w)
	w.logistics = Logistics.new(w)
	if warmup:
		w.advance(24.0 * 8.0) # the war was already going when you arrived
		w.s.log.clear()
	return w

static func restore(data: Dictionary) -> World:
	var w := World.new()
	w.s = data
	w.rng.seed = data.seed
	w.rng.state = data.rng_state
	w.land = Land.new(data.seed, data.get("terrain_version", 0))
	for c in data.counties: w.land.centers.append(c.pos)
	w._link()
	w._modernise()
	w.land.make_waterways(w)
	w.logistics = Logistics.new(w)
	w._acc = data.get("hour_fraction", 0.0)
	return w

## Older saves: three times the men in every host and garrison, patrols on the roads, and captains with names of their own.
func _modernise() -> void:
	s.get_or_add("exiles", [])
	if s.get("muster_scale", 1) < 3:
		s["muster_scale"] = 3
		for t in s.setts:
			t.garrison *= 3.0
			if t.has("siege_plan") and t.siege_plan.has("relief"): t.siege_plan.relief = RELIEF[t.type]
		for a in s.armies: a.men *= 3.0
		for b in s.battles:
			for k in ["atk_men", "def_men", "atk0", "def0", "garrison0"]: b[k] *= 3.0
		_gen_patrols(3)
		for a in s.armies: a.get_or_add("supply", 84.0)
	for a in s.armies:
		if not a.has("captain"):
			var c := Captains.make(self, a.nation)
			c.name = a.commander
			a["captain"] = c

func to_save() -> Dictionary:
	s["rng_state"] = rng.state
	s["hour_fraction"] = _acc
	return s

func _pick(a: Array) -> Variant: return a[rng.randi() % a.size()]

func _shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t: Variant = a[i]
		a[i] = a[j]
		a[j] = t

const _PRE := ["Al", "Bran", "Cor", "Dun", "Eld", "Fen", "Gal", "Har", "Is", "Kel", "Lor", "Mar", "Nor", "Os", "Per", "Ro", "Sten", "Tor", "Ul", "Var", "Wen", "Yar", "Thal", "Bry", "Cael", "Ash", "Oak", "Hol", "Win", "Raven"]
const _SUF := ["wick", "ford", "ham", "stead", "bury", "mere", "dale", "holt", "gate", "burn", "fell", "moor", "ton", "haven", "crest", "watch", "reach", "bridge", "hollow", "mark"]
const _FIRST := ["Aldric", "Berta", "Corwin", "Dessa", "Edmund", "Freya", "Garrick", "Hilde", "Ivo", "Jorunn", "Kael", "Linnea", "Magnus", "Nessa", "Osric", "Petra", "Quill", "Rowena", "Sigurd", "Thea", "Ulric", "Vera", "Wystan", "Ysolde"]
const _LAST := ["Ashdown", "Blackwood", "Crane", "Dunmore", "Everhart", "Fairburn", "Grimsby", "Hawke", "Ironside", "Kestrel", "Locke", "Marsh", "Nightingale", "Oakes", "Pike", "Ravenscar", "Stone", "Thorne", "Vane", "Wolfe"]
var _used := {}

func place_name() -> String:
	for i in 60:
		var n: String = _pick(_PRE) + _pick(_SUF)
		if not _used.has(n):
			_used[n] = true
			return n
	return "New " + _pick(_PRE) + _pick(_SUF)

func person() -> String: return "%s %s" % [_pick(_FIRST), _pick(_LAST)]

func _gen_politics() -> void:
	s.nations = [
		{"id": 0, "name": "Kingdom of Valmere", "adj": "Valmeran", "color": Color(0.25, 0.45, 0.85), "think": 0.0, "marshal": person()},
		{"id": 1, "name": "Drakhan Dominion", "adj": "Drakhan", "color": Color(0.82, 0.24, 0.2), "think": 0.0, "marshal": person()}]
	# Pick 8 archetypes covering every theme, so no build is orphaned by the map.
	var pick: Array = []
	while true:
		pick = range(DB.PROVINCES.size())
		_shuffle(pick)
		pick.resize(8)
		var seen := {}
		for i in pick:
			seen[DB.PROVINCES[i].a] = 1
			seen[DB.PROVINCES[i].b] = 1
		if seen.size() == DB.SKILLS.size(): break
	# 6x4 county cells in four 3x2 blocks; each block splits into two three-county provinces.
	const SPLITS := [[[0, 1, 2], [3, 4, 5]], [[0, 1, 3], [2, 4, 5]], [[0, 3, 4], [1, 2, 5]]]
	var k := 0
	for block in 4:
		var bx := (block % 2) * 3
		var bz := (block / 2) * 2
		var split: Array = _pick(SPLITS)
		for half in 2:
			var arch: Dictionary = DB.PROVINCES[pick[k]]
			var pid: int = s.provinces.size()
			var prov := {"id": pid, "name": arch.land, "arch": pick[k], "counties": []}
			k += 1
			var themes: Array = [arch.a, arch.b]
			# The third county is the odd one out; often a rival tradition that feuds with its neighbours.
			var odd: String = _pick(DB.SKILLS)
			if rng.randf() < 0.45 and DB.OPPOSED.has(arch.b): odd = DB.OPPOSED[arch.b]
			while odd in themes: odd = _pick(DB.SKILLS)
			themes.append(odd)
			_shuffle(themes)
			for q in 3:
				var cell: int = split[half][q]
				var pos := Vector2((bx + cell % 3 + 0.5) / 6.0 - 0.5, (bz + cell / 3 + 0.5) / 4.0 - 0.5) * Vector2(land.hx * 1.71, land.hz * 1.61)
				pos += Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * land.hx * 0.046
				var cid: int = s.counties.size()
				s.counties.append({"id": cid, "name": place_name().trim_suffix("ton") + "shire", "pos": pos, "province": pid, "theme": themes[q],
					"doctrine": rng.randi() % 2, "setts": [], "seat": -1, "home": 0 if bx == 0 else 1})
				prov.counties.append(cid)
				land.centers.append(pos)
			s.provinces.append(prov)

func _gen_settlements() -> void:
	for c in s.counties:
		var prov: Dictionary = s.provinces[c.province]
		var arch: Dictionary = DB.PROVINCES[prov.arch]
		var n := rng.randi_range(6, 8)
		for i in n:
			var type := 0
			if i == 0: type = 2 if c.theme in [arch.a, arch.b] else 1
			elif i <= 2 and rng.randf() < 0.45: type = 1
			var pos: Vector2 = c.pos
			for attempt in 300:
				var r := 180.0 if i == 0 else 760.0
				var p: Vector2 = c.pos + Vector2(rng.randf_range(-r, r), rng.randf_range(-r, r)) * (1.0 + attempt / 300.0)
				if absf(p.x) > land.hx * 0.865 or absf(p.y) > land.hz * 0.835: continue
				var hgt := land.raw(p.x, p.y)
				if (hgt < 2.0 or hgt > 30.0) and attempt < 200: continue
				if i > 0 and land.nearest_county(p.x, p.y) != c.id and attempt < 260: continue
				var ok := true
				for t in s.setts:
					if t.pos.distance_to(p) < (RADII[type] + RADII[t.type] + 235.0) * (1.0 if attempt < 200 else 0.8): ok = false
				if ok:
					pos = p
					break
			var theme: String = c.theme
			if i > 0:
				var r := rng.randf()
				if r > 0.75: theme = _pick(DB.SKILLS)
				elif r > 0.5: theme = arch.b if c.theme == arch.a else arch.a
			var site := 0 if i == 0 else rng.randi_range(0, 2)
			var sid: int = s.setts.size()
			s.setts.append({"id": sid, "name": place_name(), "type": type, "r": RADII[type], "pos": pos, "county": c.id, "province": c.province, "owner": c.home, "home": c.home,
				"theme": theme, "site": site, "seat": i == 0, "garrison": CAP[type] * 0.8, "battle": -1, "visited": false,
				"trainer": {"name": person(), "skill": theme if rng.randf() < 0.65 else _pick(DB.SKILLS), "cap": [30, 50, 100][type]},
				"merchant": person(), "keeper": person(), "reeve": person()})
			c.setts.append(sid)
		c.seat = c.setts[0]
	# Capitals: the city furthest from the front.
	for nat in s.nations:
		var best := -1
		for t in s.setts:
			if t.owner == nat.id and t.type == 2 and (best < 0 or absf(t.pos.x) > absf(s.setts[best].pos.x)): best = t.id
		nat["capital"] = best
		s.setts[best].garrison = CAP[2] * 1.4

func _gen_roads() -> void: # Gabriel graph: always connected, never crossing
	for a in s.setts:
		var by_dist: Array = s.setts.filter(func(t): return t.id != a.id) # the places nearest to a are the ones in the way
		by_dist.sort_custom(func(x, y): return x.pos.distance_squared_to(a.pos) < y.pos.distance_squared_to(a.pos))
		for b in by_dist:
			if b.id <= a.id: continue
			var mid: Vector2 = (a.pos + b.pos) / 2.0
			var r2: float = a.pos.distance_squared_to(b.pos) / 4.0
			var ok := true
			for c in by_dist:
				if c.id != b.id and c.pos.distance_squared_to(mid) < r2:
					ok = false
					break
			if ok: s.edges.append([a.id, b.id])
	_link()

func _link() -> void:
	links.clear()
	for t in s.setts: links[t.id] = []
	for e in s.edges:
		links[e[0]].append(e[1])
		links[e[1]].append(e[0])

func _gen_pois() -> void:
	var kinds := ["barrow", "cave", "ruin", "barrow", "cave", "ruin", "camp", "camp", "lair", "shrine", "shrine"]
	for i in 3200:
		if s.pois.size() >= 110: break
		var p := Vector2(rng.randf_range(-1, 1) * land.hx * 0.855, rng.randf_range(-1, 1) * land.hz * 0.82)
		var hgt := land.raw(p.x, p.y)
		if hgt < 2.5 or hgt > 60.0: continue
		var ok := true
		for t in s.setts:
			if t.pos.distance_to(p) < radius(t) + 105.0: ok = false
		for q in s.pois:
			if q.pos.distance_to(p) < 250.0: ok = false
		if not ok: continue
		var kind: String = kinds[s.pois.size() % kinds.size()]
		var c: Dictionary = s.counties[land.nearest_county(p.x, p.y)]
		s.pois.append({"id": s.pois.size(), "kind": kind, "pos": p, "county": c.id, "theme": c.theme if rng.randf() < 0.7 else _pick(DB.SKILLS), "tier": rng.randi_range(0, 3),
			"name": "%s %s" % [_pick(_PRE) + _pick(["'s", "en", "ric's", "a's"]), DB.POIS[kind].name], "found": false, "cleared": -1.0, "seed": rng.randi()})

func _gen_armies() -> void:
	for nat in s.nations:
		var homes: Array = s.setts.filter(func(t): return t.owner == nat.id and t.type > 0)
		homes.sort_custom(func(a, b): return absf(a.pos.x) < absf(b.pos.x))
		for i in ARMIES:
			var t: Dictionary = homes[i % homes.size()]
			_raise(nat.id, "%s Host" % HOST_NAMES[i], t, 570.0, rng.randf_range(0, 20))
	_gen_patrols(PATROLS)

func _raise(nat: int, title: String, t: Dictionary, men: float, rest: float) -> Dictionary:
	var a := {"id": _id(), "nation": nat, "name": title, "pos": t.pos + camp_offset(t), "men": men, "state": "idle", "loc": t.id, "target": -1, "order": "", "until": 0.0, "path": [], "rest": rest, "known": nat == s.player_nation}
	Captains.give(self, a, Captains.make(self, nat))
	s.armies.append(a)
	return a

func _gen_patrols(n: int) -> void:
	for nat in s.nations:
		var homes: Array = s.setts.filter(func(t): return t.owner == nat.id)
		if homes.is_empty(): continue
		homes.sort_custom(func(a, b): return absf(a.pos.x) < absf(b.pos.x))
		for i in n:
			var a := _raise(nat.id, "%s %s" % [["Red", "Grey", "Black", "White", "Green", "Iron", "Raven", "Hawk", "Wolf", "Amber"][i], ["Riders", "Wardens"][nat.id]], homes[(i * 3) % homes.size()], rng.randf_range(100, 150), rng.randf_range(0, 12))
			a["patrol"] = true

func _id() -> int:
	s.next_id += 1
	return s.next_id

static func camp_offset(t: Dictionary) -> Vector2: return Vector2.from_angle(t.id * 1.7) * (radius(t) + 62.0)

# ---------------------------------------------------------------- queries
func army(id: int) -> Dictionary:
	for a in s.armies:
		if a.id == id: return a
	return {}
func battle(id: int) -> Dictionary:
	for b in s.battles:
		if b.id == id: return b
	return {}
func nation(id: int) -> Dictionary: return s.nations[id]
func diff() -> Dictionary: return DB.DIFFS[s.diff]

## 0 = not controlled, 1 = seat and most of the weight, 2 = every settlement
func county_control(cid: int, nat: int) -> int:
	var c: Dictionary = s.counties[cid]
	var own := 0
	var tot := 0
	for sid in c.setts:
		var t: Dictionary = s.setts[sid]
		tot += weight(t)
		if t.owner == nat: own += weight(t)
	if own == tot: return 2
	return 1 if s.setts[c.seat].owner == nat and own * 2 > tot else 0

func county_holder(cid: int) -> int:
	for n in s.nations:
		if county_control(cid, n.id) > 0: return n.id
	return -1

func province_control(pid: int, nat: int) -> int: # counties held
	var n := 0
	for cid in s.provinces[pid].counties:
		if county_control(cid, nat) > 0: n += 1
	return n

func share(nat: int) -> float:
	var own := 0.0
	var tot := 0.0
	for t in s.setts:
		tot += weight(t)
		if t.owner == nat: own += weight(t)
	return own / tot

func price_mult(sid: int, nat: int) -> float:
	var t: Dictionary = s.setts[sid]
	var m: float = diff().price
	m *= 0.92 if t.owner == nat else 1.35
	var ch := county_holder(t.county)
	m *= 0.92 if ch == nat else (1.0 if ch < 0 else 1.12)
	var p := province_control(t.province, nat)
	m *= 0.88 if p == 3 else (1.0 if p > 0 else 1.12)
	return m * logistics.market(t)

func nearest_sett(pos: Vector2, filter := Callable()) -> Dictionary:
	var best := {}
	var bd := INF
	for t in s.setts:
		var d: float = t.pos.distance_squared_to(pos)
		if d < bd and (filter.is_null() or filter.call(t)):
			bd = d
			best = t
	return best

func log_event(kind: String, text: String, data := {}) -> void:
	s.log.push_front({"h": s.hour, "kind": kind, "text": text})
	if s.log.size() > 80: s.log.pop_back()
	event.emit(kind, text, data)

func boons(nat: int) -> Dictionary:
	if _boon_cache.get("v", -1) != s.version: _boon_cache = {"v": s.version}
	if not _boon_cache.has(nat): _boon_cache[nat] = Boons.compute(self, nat)
	return _boon_cache[nat]

# ---------------------------------------------------------------- clock
func advance(hours: float, escort_position := Vector2.INF) -> void:
	if s.winner >= 0 and not s.get("epilogue", false): return
	while hours > 0.0:
		var step := minf(hours, 1.0 - _acc)
		_move_armies(step)
		logistics.move(step, escort_position)
		_acc += step
		s.hour += step
		hours -= step
		if _acc >= 0.9999:
			_acc = 0.0
			_hour()

func road_position(from: int, to: int, along: float) -> Vector2:
	var first: Vector2 = s.setts[mini(from, to)].pos
	var last: Vector2 = s.setts[maxi(from, to)].pos
	return Land.road_point(first, last, along if from < to else 1.0 - along)

static func daylight(hour: float) -> bool:
	var h := fmod(hour, 24.0)
	return h >= DAWN and h < DUSK

## Hosts march by day and pitch camp at dusk, once clear of any settlement. A beaten host does not stop to sleep.
func marching(a: Dictionary) -> bool:
	if a.state == "retreat": return true
	if a.state != "march": return false
	if daylight(s.hour): return true
	for sid in [a.loc, a.path[0] if not a.path.is_empty() else a.loc]:
		var t: Dictionary = s.setts[sid]
		if a.pos.distance_squared_to(t.pos) < (radius(t) + 40.0) ** 2: return true
	return false

func camped(a: Dictionary) -> bool: return a.state == "march" and not marching(a)

## Hours until a column has covered this distance, nights included.
static func march_hours(dist: float, rate: float, hour: float) -> float:
	var left := dist / rate
	var h := fmod(hour, 24.0)
	var total := 0.0
	if h < DAWN:
		total = DAWN - h
		h = DAWN
	elif h >= DUSK:
		total = 24.0 + DAWN - h
		h = DAWN
	while left > DUSK - h:
		left -= DUSK - h
		total += DUSK - h + 24.0 - DUSK + DAWN
		h = DAWN
	return total + left

func _move_armies(dt: float) -> void:
	for a in s.armies:
		if not marching(a): continue
		var left := SPEED * dt * logistics.road_factor(a.state == "march") * (1.4 if a.state == "retreat" else 1.0)
		if a.has("chase"):
			var prey := army(a.chase)
			if a.state == "march" and not prey.is_empty() and prey.state == "march" and prey.pos.distance_squared_to(a.pos) < far(850.0) ** 2:
				a.pos = a.pos.move_toward(prey.pos, left * 1.15)
				continue
			a.erase("chase")
			a.erase("road_leg")
			if a.state == "march": a.path = [nearest_sett(a.pos, func(t): return t.owner == a.nation).id]
		while left > 0.0 and not a.path.is_empty():
			var next: int = a.path[0]
			var goal: Vector2 = s.setts[next].pos
			var offset := camp_offset(s.setts[next]) if a.path.size() == 1 else Vector2.ZERO
			var edge := Vector2i(a.loc, next)
			if a.state == "march" and next in links[a.loc]:
				if a.get("road_leg", Vector2i(-1, -1)) != edge:
					a["road_leg"] = edge
					var source: Vector2 = s.setts[a.loc].pos
					var line: Vector2 = goal - source
					a["road_progress"] = clampf((a.pos - source).dot(line) / line.length_squared(), 0.0, 0.96) if line.length_squared() > 1.0 else 0.0
				var length: float = s.setts[a.loc].pos.distance_to(goal) + offset.length() * 0.5
				var step := minf(1.0 - a.road_progress, left / maxf(length, 1.0))
				a.road_progress = minf(a.road_progress + step, 1.0)
				var p := road_position(a.loc, next, a.road_progress) + offset * smoothstep(0.81, 1.0, a.road_progress)
				if a.order == "patrol" and a.get("probe", false) and a.road_progress > 0.55: # far enough into their land: turn about
					a["probe"] = false
					a.path = [a.loc]
					a.loc = next
					a["road_leg"] = Vector2i(next, a.path[0])
					a.road_progress = 1.0 - a.road_progress
					break
				if a.road_progress < 0.9999:
					a.pos = a.pos.move_toward(p, left * 1.4)
					break
				a.pos = goal + offset
				left -= step * length
			else:
				var distance: float = a.pos.distance_to(goal + offset)
				if distance > left:
					a.pos = a.pos.move_toward(goal + offset, left)
					break
				a.pos = goal + offset
				left -= distance
			a.loc = a.path.pop_front()
			a.erase("road_leg")
		if a.path.is_empty(): _arrive(a)

func _arrive(a: Dictionary) -> void:
	if a.order == "patrol" and a.state == "march":
		if s.setts[a.loc].owner == a.nation: _idle(a, rng.randf_range(1.0, 6.0))
		else: _retreat(a)
		return
	if a.order == "defend":
		var b := battle(s.setts[a.loc].battle)
		if not b.is_empty() and b.def == a.nation and not b.get("raid", false):
			_reinforce(b, a, false)
			return
	if a.state == "retreat" or a.order == "defend":
		if s.setts[a.loc].owner == a.nation: _idle(a, 24.0 if a.state == "retreat" else 6.0)
		else: _retreat(a)
		return
	var t: Dictionary = s.setts[a.target]
	if t.owner == a.nation:
		_idle(a, 3.0)
		return
	a.state = "siege"
	a.known = true
	a.until = s.hour + SIEGE_H[t.type]
	for b in s.battles: # reinforce a friendly assault already under way
		if b.sid == t.id and b.atk == a.nation and not b.get("raid", false):
			_reinforce(b, a, true)
			return
	log_event("siege", "%s's %s has camped before %s. The assault is planned in about %d hours." % [nation(a.nation).adj, a.name, t.name, SIEGE_H[t.type]], {"sid": t.id, "nation": a.nation})

func _idle(a: Dictionary, rest: float) -> void:
	a.erase("chase")
	a.state = "idle"
	a.order = ""
	a.target = -1
	a.path = []
	a.rest = rest
	a.known = a.nation == s.player_nation

func _retreat(a: Dictionary) -> void:
	a.erase("chase")
	a.erase("road_leg")
	var home := nearest_sett(a.pos, func(t): return t.owner == a.nation)
	if home.is_empty(): return
	a.state = "retreat"
	a.target = -1
	a.order = ""
	a.path = [home.id]

func _hour() -> void:
	var blockaded := {}
	for a in s.armies:
		if a.state == "siege": blockaded[a.target] = true
	logistics.tick(blockaded)
	_field_clashes()
	Captains.tick(self)
	if fmod(s.hour, 24.0) < 1.0: s["day_started"] = false
	if fmod(s.hour, 24.0) >= DAWN and not s.get("day_started", false):
		s["day_started"] = true
		_dawn()
	_patrol_orders()
	for n in s.nations: _levy(n.id, blockaded)
	for b in s.battles.duplicate():
		if not b.live: _auto_battle(b)
	for a in s.armies:
		if a.state == "idle": a.rest -= 1.0
		elif a.state == "muster" and s.hour >= a.until:
			a.state = "march"
			if a.path.is_empty(): _arrive(a)
		elif a.state == "siege" and s.hour >= a.until: _siege_ready(a)
		if a.state in ["muster", "march"] and a.order == "attack" and s.setts[a.target].owner == a.nation: _idle(a, 2.0)
	for n in s.nations:
		if s.hour >= n.think:
			n.think = s.hour + 12.0
			_think(n.id)
	for t in s.setts:
		if t.has("siege_plan") and not s.armies.any(func(a):
			return a.target == t.id and (a.state == "siege" or (a.state == "fight" and a.get("resume", [""])[0] == "siege"))):
			t.erase("siege_plan")
	for p in s.petitions.duplicate():
		if s.hour > p.until:
			s.petitions.erase(p)
			if p.nation == s.player_nation and not p.get("heeded", false):
				log_event("council", "The council has let your petition over %s lapse." % s.setts[p.sid].name, {"sid": p.sid})
	if s.winner < 0:
		for n in s.nations:
			if share(n.id) < 0.12 or not s.setts.any(func(t): return t.owner == n.id and t.type == 2):
				s.winner = 1 - n.id if s.nations.size() == 2 else s.setts[0].owner
				log_event("end", "%s can fight no longer and sues for peace. %s has won the war." % [n.name, nation(s.winner).name], {})

## Every morning each commander looks at the map again. They lean strongly toward finishing what they started.
func _dawn() -> void:
	for a in s.armies:
		if a.get("patrol", false) or not a.order in ["attack", "defend"] or not a.state in ["muster", "march", "siege"]: continue
		if a.state == "siege" and (s.setts[a.target].battle >= 0 or a.until - s.hour < 12.0): continue
		var opts := options(a.nation, a, 0.0, a.target)
		var old: int = a.target
		var now: Dictionary = {}
		for o in opts: if o.sid == old and o.kind == a.order: now = o
		if not opts.is_empty() and opts[0].sid == old: continue
		if now.is_empty():
			if a.state == "siege" or a.order == "defend" and s.setts[old].owner == a.nation: continue # see it through; the siege has its own reckoning
			if a.order == "attack" and s.setts[old].battle >= 0 and battle(s.setts[old].battle).atk == a.nation: continue
		if opts.is_empty() or opts[0].score < 6.0:
			if not now.is_empty(): continue
			log_event("dawn", "%s gives up on %s and turns for home." % [a.name, s.setts[old].name], {"nation": a.nation, "sid": old})
			if a.state == "muster": _idle(a, 6.0)
			else: _retreat(a)
			continue
		if _redirect(a, opts[0].kind, opts[0].sid):
			log_event("dawn", "At dawn %s of the %s changes the plan: %s %s, not %s." % [a.commander, a.name, opts[0].kind, s.setts[a.target].name, s.setts[old].name], {"nation": a.nation, "sid": a.target})

func _redirect(a: Dictionary, kind: String, sid: int) -> bool: # new orders on the move: no fresh muster
	var path := path_to(a.loc, sid, a.nation)
	if path.is_empty():
		if a.loc != sid and kind == "attack": return false
		path = [sid]
	if a.state != "muster": a.state = "march"
	a.order = kind
	a.target = sid
	a.path = path
	a.erase("road_leg")
	a["waited"] = 0.0
	a.known = a.nation == s.player_nation
	return true

var _depth := []
var _depth_at := -99.0
func _depths() -> Array: # roads between each settlement and the nearest one that touches enemy land
	if s.hour < _depth_at + 12.0 and s.hour >= _depth_at: return _depth
	_depth_at = s.hour
	_depth = []
	_depth.resize(s.setts.size())
	_depth.fill(99)
	var edge := []
	for t in s.setts:
		if links[t.id].any(func(n): return s.setts[n].owner != t.owner):
			_depth[t.id] = 0
			edge.append(t.id)
	while not edge.is_empty():
		var at: int = edge.pop_front()
		for n in links[at]:
			if _depth[n] <= _depth[at] + 1: continue
			_depth[n] = _depth[at] + 1
			edge.append(n)
	return _depth

## Patrols wander between their own settlements, and now and then look some way down the road into the enemy's.
func _patrol_orders() -> void:
	if not daylight(s.hour): return
	for a in s.armies:
		if not a.get("patrol", false) or not a.state in ["idle", "march"] or a.rest > 0.0 and a.state == "idle" or a.men < 60.0 or a.supply < 35.0 or a.has("chase"): continue
		if a.get("clash_after", 0.0) <= s.hour: # scouts bring word of enemies nearby, and riders go to meet them
			var trail := far(600.0) ** 2
			for e in s.armies:
				if e.nation == a.nation or e.state != "march" or e.men > a.men * 1.4 or e.get("clash_after", 0.0) > s.hour: continue
				var dd: float = e.pos.distance_squared_to(a.pos)
				if dd < trail:
					trail = dd
					a["chase"] = e.id
			if a.has("chase"):
				a.state = "march"
				a.order = "patrol"
				a.target = -1
				a.path = [a.loc]
				a["probe"] = false
				continue
		if a.state == "march": continue
		var own: Array = links[a.loc].filter(func(n): return s.setts[n].owner == a.nation)
		var theirs: Array = links[a.loc].filter(func(n): return s.setts[n].owner != a.nation)
		var probe: bool = not theirs.is_empty() and (own.is_empty() or rng.randf() < 0.6)
		if own.is_empty() and theirs.is_empty(): continue
		var next: int = _pick(theirs if probe else own)
		if not probe: # work along the front, or back toward it
			var depth := _depths()
			var least: int = own.map(func(n): return depth[n]).min()
			if least > 0: next = _pick(own.filter(func(n): return depth[n] == least))
		a.state = "march"
		a.order = "patrol"
		a.target = -1
		a.path = [next]
		a["probe"] = probe
		a.erase("road_leg")

func _field_clashes() -> void:
	if not daylight(s.hour): return # both sides sleep, with sentries out
	var candidates: Array = s.armies.filter(func(a): return a.state in ["march", "siege", "idle"] and a.get("clash_after", 0.0) <= s.hour)
	for a in candidates:
		if a.state != "march": continue
		for d in candidates:
			if d.nation == a.nation or not d.state in ["march", "siege", "idle"]: continue
			if absf(d.pos.x - a.pos.x) > 260.0: continue
			if d.state == "march" and d.id <= a.id: continue
			if minf(a.men, d.men) < maxf(a.men, d.men) * 0.45 and (a.get("patrol", false) or d.get("patrol", false)): continue # riders keep clear of a full host
			var relieving: bool = d.state == "siege" and a.order == "defend" and d.target == a.target
			if d.state == "siege" and not relieving: continue
			# A rested host can ride out from its camp when an invasion passes close.
			var patrol: bool = d.state == "idle" and (d.rest <= 0.0 or d.get("patrol", false)) and d.men > maxf(a.men * 0.75, 90.0) and d.supply >= 49.0
			if d.state == "idle" and (not patrol or a.order == "defend"): continue
			var wooded := land.n_moisture.get_noise_2d(a.pos.x, a.pos.y) > 0.12
			var sight := (72.0 if wooded else 118.0) * (0.66 if logistics.weather() == 2 else 1.0)
			if patrol: sight += 52.0
			if a.get("patrol", false) or d.get("patrol", false): sight += 90.0 # riders range ahead
			if a.pos.distance_squared_to(d.pos) > sight * sight: continue
			var center: Vector2 = a.pos.lerp(d.pos, 0.5)
			var settlement := nearest_sett(center)
			if center.distance_to(settlement.pos) < radius(settlement) + 27.0 or not land.river_at(center).is_empty(): continue
			var battle_ := _make_battle(center, -1, a.nation, d.nation, [a], [d], 0.0)
			battle_["from"] = (a.pos - d.pos).normalized()
			battle_["clash"] = true
			battle_["cover"] = 1.20 if logistics.covered(center, a.nation) else 1.0
			a.known = true
			d.known = true
			log_event("field", "%s and %s clash on the road near %s." % [a.name, d.name, settlement.name], {"battle": battle_.id})
			break

## Besiegers wait for friends on the road, and go home rather than throw themselves at walls they cannot take.
func _siege_ready(a: Dictionary) -> void:
	var t: Dictionary = s.setts[a.target]
	if t.owner == a.nation:
		_idle(a, 12.0)
		return
	if t.battle >= 0:
		a.until = s.hour + 6.0
		return
	var here := 0.0
	var coming := false
	for o in s.armies:
		if o.nation != a.nation or o.target != a.target or o.order != "attack": continue
		if o.state == "siege": here += o.men * Logistics.army_strength(o)
		elif o.state in ["muster", "march"]: coming = true
	var ratio := here / maxf(defence(a.target), 1.0)
	if ratio < 1.15 and coming and a.get("waited", 0.0) < 48.0:
		a["waited"] = a.get("waited", 0.0) + 6.0
		a.until = s.hour + 6.0
	elif ratio < 0.62 or a.supply < 12.0:
		log_event("held", "%s's %s lifts the siege of %s." % [nation(a.nation).adj, a.name, s.setts[a.target].name], {"sid": a.target})
		_retreat(a)
	else: start_assault(a)

func _levy(nat: int, blockaded: Dictionary) -> void:
	var sh := share(nat)
	var pool := (3.6 + 5.0 * sh) * clampf(1.4 - 0.8 * sh, 0.5, 1.4) * 0.45 # the losing side digs deep
	pool *= 3.0 * s.setts.size() / 84.0
	if nat != s.player_nation: pool *= diff().enemy_levy
	var cap := army_cap(nat)
	for a in s.armies:
		if a.nation == nat and a.get("patrol", false) and a.state == "idle" and s.setts[a.loc].owner == nat: a.men = minf(a.men + 2.0, PATROL_MAX)
	var need: Array = s.armies.filter(func(a): return a.nation == nat and a.state in ["idle", "muster"] and a.men < cap and not a.get("patrol", false))
	for a in need:
		var local: Dictionary = s.setts[a.loc]
		if local.owner != nat or blockaded.has(local.id): continue
		a.men = minf(a.men + pool * 0.62 / need.size() * logistics.settlement_strength(local), cap)
	var weak: Array = s.setts.filter(func(t): return t.owner == nat and t.battle < 0 and not blockaded.has(t.id) and t.garrison < CAP[t.type] * (1.4 if t.id == nation(nat).capital else 1.0))
	for t in weak:
		t.garrison += pool * 0.5 / weak.size() * weight(t) * logistics.settlement_strength(t)

# ---------------------------------------------------------------- nation AI
## Land feeds armies: a nation reduced to a corner cannot keep four full hosts in the field.
func army_cap(nat: int) -> float: return ARMY_MAX * clampf(0.25 + share(nat) * 2.0, 0.3, 1.0)

func defenders(sid: int, nat: int) -> Array:
	return s.armies.filter(func(a): return a.nation == nat and a.loc == sid and a.state in ["idle", "muster"])

func defence(sid: int) -> float:
	var t: Dictionary = s.setts[sid]
	var men: float = t.garrison * logistics.settlement_strength(t) + t.get("siege_plan", {}).get("relief", 0)
	for a in defenders(sid, t.owner): men += a.men * Logistics.army_strength(a)
	return men * WALL[t.type]

func besiegers(sid: int) -> Array:
	return s.armies.filter(func(a): return a.target == sid and a.state == "siege" and a.nation != s.setts[sid].owner)

func prepare_siege(sid: int, nat: int) -> bool:
	var t: Dictionary = s.setts[sid]
	if t.battle >= 0 or besiegers(sid).is_empty(): return false
	var plan: Dictionary = t.get_or_add("siege_plan", {})
	var key := "relief" if t.owner == nat else "scouted"
	if plan.has(key): return false
	plan[key] = RELIEF[t.type] if t.owner == nat else true
	return true

func path_to(from: int, to: int, nat: int) -> Array: # through own land; the last step may be hostile
	var prev := {from: -1}
	var q := [from]
	while not q.is_empty():
		var cur: int = q.pop_front()
		if cur == to: break
		for n in links[cur]:
			if not prev.has(n) and (n == to or s.setts[n].owner == nat):
				prev[n] = cur
				q.append(n)
	if not prev.has(to): return []
	var out := []
	var c := to
	while c != from:
		out.push_front(c)
		c = prev[c]
	return out

func petition_weight(nat: int, kind: String, sid: int) -> float:
	var w := 0.0
	for p in s.petitions:
		if p.nation == nat and p.sid == sid and p.kind == kind: w += p.weight
	return w

## Every order the council could give, with how much it likes it. Shown to the player as "the mood of the council".
## `keep` is the objective a host already has: easier to stick with than to take up.
func options(nat: int, a: Dictionary = {}, noise := 0.0, keep := -1) -> Array:
	var out := []
	var men := 0.0
	var lead := -1
	if not a.is_empty():
		men = a.men
		lead = a.id
	else: # the council as a whole reasons from its strongest free host
		for o in s.armies:
			if o.nation == nat and o.state == "idle" and o.men > men and not o.get("patrol", false):
				men = o.men
				lead = o.id
		if lead < 0: men = ARMY_MAX * 0.6
	var grand := share(nat) > 0.62
	# One pass over the armies, so that weighing every settlement stays cheap.
	var threats := {}
	var covers := {}
	var joiners := {}
	var free := []
	for o in s.armies:
		if o.nation != nat:
			if o.target >= 0 and o.state in ["muster", "march", "siege"]: threats[o.target] = threats.get(o.target, 0.0) + o.men * (1.0 if o.state != "muster" else 0.5)
			continue
		if o.target >= 0 and o.order == "defend" and o.state != "fight": covers[o.target] = covers.get(o.target, 0.0) + o.men
		if o.id == lead or o.get("patrol", false): continue
		if o.target >= 0 and o.order == "attack": joiners[o.target] = joiners.get(o.target, 0.0) + o.men
		if o.state == "idle" and o.men > ARMY_MAX * 0.58: free.append(o)
	for t in s.setts:
		var dist: float = a.pos.distance_to(t.pos) if not a.is_empty() else 500.0
		var variation := rng.randf() * noise if noise > 0.0 else 0.0
		if t.owner == nat:
			var threat: float = threats.get(t.id, 0.0)
			var b := battle(t.battle)
			if not b.is_empty() and not b.get("raid", false): threat += b.atk_men
			var plea := petition_weight(nat, "defend", t.id)
			if threat <= 0.0 and plea <= 0.0: continue
			var covered: float = defence(t.id) if b.is_empty() else b.def_men * fortification(b)
			covered += covers.get(t.id, 0.0)
			var sc: float = VALUE[t.type] * 1.25 + clampf((threat - covered) * 0.04, -22.0, 16.0) - dist * 0.012 / far(1.0) + plea + (25.0 if t.id == nation(nat).capital else 0.0) + (LOYALTY if t.id == keep else 0.0)
			out.append({"kind": "defend", "sid": t.id, "score": sc + variation, "ratio": covered / maxf(threat, 1.0)})
		else:
			var near := false
			for n in links[t.id]:
				if s.setts[n].owner == nat: near = true
			if not near or t.battle >= 0: continue
			var joining: bool = joiners.has(t.id)
			var force: float = men + joiners.get(t.id, 0.0)
			var plea := petition_weight(nat, "attack", t.id)
			if t.type > 0: # walls call for several hosts: count on those free to follow, more so when pressed to
				var trust := 0.75 if grand or plea > 0.0 else 0.5
				var called := 0.0
				for o in free:
					if o.pos.distance_to(t.pos) < far(1500.0): called += o.men * trust
				force += minf(called, ARMY_MAX * 2.4) # nobody strips the whole front for one town
			var ratio := force / maxf(defence(t.id), 1.0)
			if ratio < (0.6 if t.id == keep else 0.75 if plea > 0.0 else 0.95) or ratio > 4.0 and joining and t.id != keep: continue
			var sc: float = VALUE[t.type] + (1.8 * links[t.id].size()) + clampf((ratio - 1.0) * 16.0, -10.0, 14.0) - dist * 0.012 / far(1.0) + plea + (LOYALTY if t.id == keep else 0.0)
			for sid in s.counties[t.county].setts: # finish what we started
				if s.setts[sid].owner == nat: sc += 1.5
			if t.home == nat: sc += 3.0
			if joining: sc += 9.0 if ratio < 1.9 else -8.0
			out.append({"kind": "attack", "sid": t.id, "score": sc + variation, "ratio": ratio})
	out.sort_custom(func(x, y): return x.score > y.score)
	return out

func _think(nat: int) -> void:
	for a in s.armies:
		if a.nation != nat or a.get("patrol", false) or a.state != "idle" or a.rest > 0.0 or a.men < ARMY_MAX * 0.58 or a.supply < 49.0: continue
		var opts := options(nat, a, 9.0)
		if opts.is_empty() or opts[0].score < 6.0: continue
		_order(a, opts[0].kind, opts[0].sid)

func _order(a: Dictionary, kind: String, sid: int) -> bool:
	var path := path_to(a.loc, sid, a.nation)
	if path.is_empty() and a.loc != sid:
		if kind == "attack": return false
		path = [sid]
	a.order = kind
	a.target = sid
	a.path = path
	a.erase("road_leg")
	a.state = "muster"
	a["waited"] = 0.0
	a.until = s.hour + (MUSTER_H if kind == "attack" else 10.0)
	a.known = a.nation == s.player_nation
	for p in s.petitions:
		if p.nation == a.nation and p.sid == sid and p.kind == kind and not p.get("heeded", false):
			p["heeded"] = true
			if a.nation == s.player_nation:
				log_event("council", "The council heeds you: the %s will %s %s." % [a.name, kind, s.setts[sid].name], {"sid": sid, "good": true})
	return true

func petition(nat: int, kind: String, sid: int, sway: float) -> void:
	s.petitions.append({"nation": nat, "kind": kind, "sid": sid, "weight": sway, "until": s.hour + 144.0})

## Chance the council will act on a petition, for display. Compares it with the best rival plan.
func petition_odds(nat: int, kind: String, sid: int, sway: float) -> float:
	petition(nat, kind, sid, sway)
	var mine := -99.0
	var rival := 6.0
	for o in options(nat):
		if o.sid == sid and o.kind == kind: mine = o.score
		else: rival = maxf(rival, o.score)
	s.petitions.pop_back()
	if mine < -90.0: return 0.0
	return clampf(0.5 + (mine - rival) / 18.0, 0.02, 0.97)

# ---------------------------------------------------------------- battles
func start_assault(a: Dictionary) -> Dictionary:
	var t: Dictionary = s.setts[a.target]
	if t.owner == a.nation:
		_idle(a, 4.0)
		return {}
	if t.battle >= 0: return {}
	var crew: Array = s.armies.filter(func(o): return o.nation == a.nation and o.target == t.id and o.state == "siege")
	if not a in crew: crew.append(a)
	var defs := defenders(t.id, t.owner)
	var plan: Dictionary = t.get("siege_plan", {})
	var b := _make_battle(t.pos, t.id, a.nation, t.owner, crew, defs, t.garrison + plan.get("relief", 0))
	b["phase"] = 0
	b["pressure"] = 0.5 if plan.get("scouted", false) else 0.0
	t.erase("siege_plan")
	b["from"] = (a.pos - t.pos).normalized()
	t.battle = b.id
	log_event("battle", "Battle for %s! %d %s against %d %s." % [t.name, b.atk_men, nation(b.atk).adj, b.def_men, nation(b.def).adj], {"sid": t.id, "battle": b.id})
	return b

func _reinforce(b: Dictionary, a: Dictionary, attacker: bool) -> void:
	var roster: Array = b.armies if attacker else b.defenders
	if a.id in roster: return
	roster.append(a.id)
	if attacker:
		b.atk0 += a.men
		b.atk_men += a.men
	else:
		b.def0 += a.men
		b.def_men += a.men
	a.state = "fight"
	log_event("reinforce", "%s reinforces %s with %d soldiers." % [a.name, s.setts[b.sid].name, a.men], {"sid": b.sid})

func field_battle(pos: Vector2, atk: int, atk_armies: Array, target: Dictionary) -> Dictionary:
	var asleep := camped(target)
	var b := _make_battle(pos, -1, atk, target.nation, atk_armies, [target], 0.0)
	if asleep: # half of them are out of their boots
		b.def_men *= 0.72
		b.def0 = b.def_men
		b["night"] = true
	b["from"] = Vector2.from_angle(rng.randf() * TAU)
	return b

## The player's own band falls on a village or town with no army behind it. Attackers have no strategic
## strength of their own, so the fight lasts exactly as long as the player does. Cities are beyond this.
func raid(sid: int, nat: int, surprise: float) -> Dictionary:
	var t: Dictionary = s.setts[sid]
	if t.owner == nat or t.battle >= 0: return {}
	var b := _make_battle(t.pos, sid, nat, t.owner, [], defenders(sid, t.owner), t.garrison)
	b.def_men = maxf(b.def_men * (1.0 - surprise), 12.0) # the rest never reach their weapons in time
	b.def0 = b.def_men
	b["raid"] = true
	b["from"] = Vector2.from_angle(sid)
	b.live = true
	t.battle = b.id
	t["alert"] = s.hour + 48.0
	log_event("battle", "%s is attacked from within!" % t.name, {"sid": sid, "battle": b.id})
	return b

func _make_battle(pos: Vector2, sid: int, atk: int, def: int, atks: Array, defs: Array, garrison: float) -> Dictionary:
	var am := 0.0
	var dm := garrison
	for a in atks: am += a.men
	for a in defs: dm += a.men
	var b := {"id": _id(), "pos": pos, "sid": sid, "atk": atk, "def": def, "atk_men": am, "def_men": dm, "atk0": am, "def0": dm, "garrison0": garrison,
		"armies": atks.map(func(a): return a.id), "defenders": defs.map(func(a): return a.id), "start": s.hour, "live": false}
	for a in atks + defs:
		a["resume"] = [a.state, a.order, a.target, a.path, a.until]
		a.state = "fight"
	s.battles.append(b)
	return b

func quality(nat: int) -> float: # how much holdings help the nation's soldiers when nobody is watching
	return 1.0 + 0.12 * share(nat) + minf(boons(nat).troops.size() * 0.005, 0.08)

func staged(b: Dictionary) -> bool:
	return b.get("sid", -1) >= 0 and not b.get("raid", false)

func objective(b: Dictionary) -> String:
	return OBJECTIVES[s.setts[b.sid].type][b.get("phase", 0)]

func fortification(b: Dictionary) -> float:
	var type: int = s.setts[b.sid].type
	var phase: int = b.get("phase", 0)
	if phase >= OBJECTIVES[type].size() - 1: return 1.0
	if phase > 1: return 1.0 + (WALL[type] - 1.0) * 0.4 # inside the walls
	return WALL[type] + (0.28 if phase == 1 else 0.0)

## Returns true when the final position falls. The same objective survives entering and leaving live play.
func push_front(b: Dictionary, amount: float) -> bool:
	b["pressure"] = clampf(b.get("pressure", 0.0) + amount, 0.0, 1.0)
	if b.pressure < 1.0: return false
	var t: Dictionary = s.setts[b.sid]
	if b.get("phase", 0) == OBJECTIVES[t.type].size() - 1: return true
	var taken := objective(b)
	b["phase"] = b.get("phase", 0) + 1
	b.pressure = 0.0
	log_event("front", "%s at %s falls. The defenders regroup at the %s." % [taken, t.name, objective(b).to_lower()], {"sid": t.id})
	return false

func assault_outcome(b: Dictionary) -> int:
	if b.atk_men < b.atk0 * 0.30: return 0
	if b.def_men < maxf(b.def0 * 0.25, 1.0): return 1
	if s.hour - b.start >= ASSAULT_H[s.setts[b.sid].type]: return 0
	return -1

func _auto_battle(b: Dictionary) -> void:
	var siege := staged(b)
	var wall := fortification(b) if siege else 1.0
	var luck: float = b.get_or_add("luck", rng.randf_range(0.82, 1.2))
	var a: float = b.atk_men * quality(b.atk) * Captains.worth(self, b.armies) * luck * logistics.battle_strength(b, true) * b.get("cover", 1.0)
	var d: float = b.def_men * quality(b.def) * Captains.worth(self, b.defenders) * wall / luck * logistics.battle_strength(b, false)
	var losses := 0.011 if siege else 0.075
	b.atk_men = maxf(b.atk_men - d * losses * rng.randf_range(0.7, 1.3), 0.0)
	b.def_men = maxf(b.def_men - a * losses * rng.randf_range(0.7, 1.3), 0.0)
	if siege:
		var outcome := assault_outcome(b)
		if outcome >= 0: end_battle(b, outcome == 1)
		elif push_front(b, clampf(0.035 + (a / maxf(d, 1.0) - 1.0) * 0.095, -0.025, 0.13)):
			end_battle(b, true)
		return
	var ar: float = b.atk_men / maxf(b.atk0, 1.0)
	var dr: float = b.def_men / maxf(b.def0, 1.0)
	if ar < 0.35 or dr < 0.25 or s.hour - b.start > 40.0: end_battle(b, ar / 0.35 > dr / 0.25)

func end_battle(b: Dictionary, atk_won: bool) -> void:
	if not b in s.battles: return
	s.battles.erase(b)
	var win_n: int = b.atk if atk_won else b.def
	var a_ratio: float = b.atk_men / maxf(b.atk0, 1.0)
	var d_ratio: float = b.def_men / maxf(b.def0, 1.0)
	var t: Dictionary = s.setts[b.sid] if b.sid >= 0 else {}
	if not t.is_empty(): t.battle = -1
	for id in b.armies + b.defenders:
		var a := army(id)
		var attacker: bool = id in b.armies
		if b.get("clash", false): a["clash_after"] = s.hour + 30.0
		a.men *= (a_ratio if attacker else d_ratio) * (1.0 if attacker == atk_won else 0.8)
		if attacker == atk_won:
			if not b.get("raid", false): Captains.won(self, a, t, attacker)
			if attacker and b.sid >= 0:
				var stay := minf(a.men * 0.3, CAP[t.type] * 0.6 / b.armies.size())
				a.men -= stay
				a["_stay"] = stay
				a.loc = t.id
				_idle(a, 64.0 + t.type * 20.0)
			elif b.sid >= 0 or not b.get("clash", false) and attacker: _idle(a, 36.0 if b.sid >= 0 else 18.0)
			else: # field victory: carry on with the march
				a.state = a.resume[0]
				a.order = a.resume[1]
				a.target = a.resume[2]
				a.path = a.resume[3]
				a.until = maxf(a.resume[4], s.hour + 2.0)
			if a.state == "idle" and s.setts[a.loc].owner != a.nation and not (atk_won and a.loc == b.sid): _retreat(a)
		elif a.men < (45.0 if a.get("patrol", false) else 90.0):
			a.men = 45.0 if a.get("patrol", false) else 90.0
			var cap: Dictionary = nearest_sett(s.setts[nation(a.nation).capital].pos, func(x): return x.owner == a.nation and x.id != b.sid)
			if not cap.is_empty():
				a.pos = cap.pos + camp_offset(cap)
				a.loc = cap.id
			_idle(a, 72.0)
	if b.sid >= 0:
		if atk_won:
			var old: int = t.owner
			t.garrison = 15.0 + b.get("hold", 0.0)
			for id in b.armies: t.garrison += army(id).get("_stay", 0.0)
			set_owner(t.id, win_n)
			log_event("capture", "%s has fallen to the %s!" % [t.name, nation(win_n).name], {"sid": t.id, "from": old, "to": win_n})
		else:
			t.garrison = maxf(b.garrison0 * d_ratio, 15.0)
			log_event("held", "%s holds against the %s." % [t.name, nation(b.atk).adj], {"sid": t.id, "to": b.def})
	else: log_event("field", "%s won a battle in the field." % nation(win_n).name, {"to": win_n})
	# Losers fall back only once ownership has changed, so they never flee into the town they just lost.
	for id in (b.defenders if atk_won else b.armies):
		var a := army(id)
		if a.state == "fight": _retreat(a)

func set_owner(sid: int, nat: int) -> void:
	s.setts[sid].owner = nat
	s.setts[sid].erase("siege_plan")
	s.setts[sid].food *= 0.62
	s.setts[sid].trade *= 0.3
	s.version += 1
