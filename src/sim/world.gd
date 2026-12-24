class_name World extends RefCounted
## The strategic layer: pure data in `s` (saved verbatim), no scene nodes. Runs headless.
signal event(kind: String, text: String, data: Dictionary)

const ARMIES := 4
const ARMY_MAX := 260.0
const SPEED := 45.0          # metres per game hour
const MUSTER_H := 12.0       # orders are given this long before an army sets out: time for rumours
const SIEGE_H := 14.0
const VALUE := [6.0, 11.0, 19.0]
const CAP := [55.0, 120.0, 230.0]
const WALL := [1.1, 1.3, 1.55]
const TYPE_NAMES := ["Village", "Town", "City"]

var s := {}
var land: Land
var rng := RandomNumberGenerator.new()
var links := {}              # sid -> neighbouring sids
var _acc := 0.0
var _boon_cache := {}

static func radius(t: Dictionary) -> float: return [34.0, 48.0, 68.0][t.type]
static func weight(t: Dictionary) -> int: return [1, 2, 4][t.type]

# ---------------------------------------------------------------- generation
static func create(world_seed: int, player_nation := 0, diff := 1, warmup := true) -> World:
	var w := World.new()
	w.rng.seed = world_seed
	w.land = Land.new(world_seed)
	w.s = {"seed": world_seed, "hour": 8.0, "version": 1, "player_nation": player_nation, "diff": diff, "nations": [], "provinces": [], "counties": [],
		"setts": [], "armies": [], "battles": [], "pois": [], "edges": [], "log": [], "petitions": [], "winner": -1, "next_id": 1}
	w._gen_politics()
	w._gen_settlements()
	w._gen_roads()
	w._gen_pois()
	w._gen_armies()
	if warmup:
		w.advance(24.0 * 8.0) # the war was already going when you arrived
		w.s.log.clear()
	return w

static func restore(data: Dictionary) -> World:
	var w := World.new()
	w.s = data
	w.rng.seed = data.seed
	w.rng.state = data.rng_state
	w.land = Land.new(data.seed)
	for c in data.counties: w.land.centers.append(c.pos)
	w._link()
	return w

func to_save() -> Dictionary:
	s["rng_state"] = rng.state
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
				var pos := Vector2((bx + cell % 3 + 0.5) / 6.0 * 4100.0 - 2050.0, (bz + cell / 3 + 0.5) / 4.0 * 2900.0 - 1450.0)
				pos += Vector2(rng.randf_range(-110, 110), rng.randf_range(-110, 110))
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
		var n := rng.randi_range(3, 4)
		for i in n:
			var type := 0
			if i == 0: type = 2 if c.theme == arch.a else 1
			elif i == 1 and rng.randf() < 0.45: type = 1
			var pos: Vector2 = c.pos
			for attempt in 300:
				var r := 90.0 if i == 0 else 380.0
				var p: Vector2 = c.pos + Vector2(rng.randf_range(-r, r), rng.randf_range(-r, r)) * (1.0 + attempt / 300.0)
				if absf(p.x) > 2080.0 or absf(p.y) > 1500.0: continue
				var hgt := land.raw(p.x, p.y)
				if (hgt < 2.0 or hgt > 30.0) and attempt < 200: continue
				if i > 0 and land.nearest_county(p.x, p.y) != c.id and attempt < 260: continue
				var ok := true
				for t in s.setts:
					if t.pos.distance_to(p) < 235.0: ok = false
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
			s.setts.append({"id": sid, "name": place_name(), "type": type, "pos": pos, "county": c.id, "province": c.province, "owner": c.home, "home": c.home,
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
		for b in s.setts:
			if b.id <= a.id: continue
			var mid: Vector2 = (a.pos + b.pos) / 2.0
			var r2: float = a.pos.distance_squared_to(b.pos) / 4.0
			var ok := true
			for c in s.setts:
				if c.id != a.id and c.id != b.id and c.pos.distance_squared_to(mid) < r2:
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
	for i in 1600:
		if s.pois.size() >= 54: break
		var p := Vector2(rng.randf_range(-2050, 2050), rng.randf_range(-1480, 1480))
		var hgt := land.raw(p.x, p.y)
		if hgt < 2.5 or hgt > 60.0: continue
		var ok := true
		for t in s.setts:
			if t.pos.distance_to(p) < 125.0: ok = false
		for q in s.pois:
			if q.pos.distance_to(p) < 190.0: ok = false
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
			s.armies.append({"id": _id(), "nation": nat.id, "name": "%s Host" % ["First", "Second", "Third", "Fourth"][i], "commander": person(), "pos": t.pos + camp_offset(t),
				"men": 190.0, "state": "idle", "loc": t.id, "target": -1, "order": "", "until": 0.0, "path": [], "rest": rng.randf_range(0, 20), "known": nat.id == s.player_nation})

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
	return m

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
func advance(hours: float) -> void:
	if s.winner >= 0 and not s.get("epilogue", false): return
	while hours > 0.0:
		var step := minf(hours, 1.0 - _acc)
		_move_armies(step)
		_acc += step
		s.hour += step
		hours -= step
		if _acc >= 0.9999:
			_acc = 0.0
			_hour()

func _move_armies(dt: float) -> void:
	for a in s.armies:
		if a.state != "march" and a.state != "retreat": continue
		var left := SPEED * dt * (1.4 if a.state == "retreat" else 1.0)
		while left > 0.0 and not a.path.is_empty():
			var goal: Vector2 = s.setts[a.path[0]].pos
			if a.path.size() == 1: goal += camp_offset(s.setts[a.path[0]])
			var d: float = a.pos.distance_to(goal)
			if d <= left:
				a.pos = goal
				a.loc = a.path.pop_front()
				left -= d
			else:
				a.pos = a.pos.move_toward(goal, left)
				left = 0.0
		if a.path.is_empty(): _arrive(a)

func _arrive(a: Dictionary) -> void:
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
	a.until = s.hour + SIEGE_H
	for b in s.battles: # reinforce a friendly assault already under way
		if b.sid == t.id and b.atk == a.nation and not b.live:
			b.atk_men += a.men
			b.atk0 += a.men
			b.armies.append(a.id)
			a.state = "fight"
			return
	log_event("siege", "%s's %s has camped before %s. The assault comes within the day." % [nation(a.nation).adj, a.name, t.name], {"sid": t.id, "nation": a.nation})

func _idle(a: Dictionary, rest: float) -> void:
	a.state = "idle"
	a.order = ""
	a.target = -1
	a.path = []
	a.rest = rest
	a.known = a.nation == s.player_nation

func _retreat(a: Dictionary) -> void:
	var home := nearest_sett(a.pos, func(t): return t.owner == a.nation)
	if home.is_empty(): return
	a.state = "retreat"
	a.target = -1
	a.order = ""
	a.path = [home.id]

func _hour() -> void:
	for n in s.nations: _levy(n.id)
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
			n.think = s.hour + 5.0
			_think(n.id)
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

## Besiegers wait for friends on the road, and go home rather than throw themselves at walls they cannot take.
func _siege_ready(a: Dictionary) -> void:
	var here := 0.0
	var coming := false
	for o in s.armies:
		if o.nation != a.nation or o.target != a.target or o.order != "attack": continue
		if o.state == "siege": here += o.men
		elif o.state in ["muster", "march"]: coming = true
	var ratio := here / maxf(defence(a.target), 1.0)
	if ratio < 1.15 and coming and s.hour < a.until + 24.0 and a.get("waited", 0.0) < 24.0:
		a["waited"] = a.get("waited", 0.0) + 2.0
		a.until = s.hour + 2.0
	elif ratio < 0.62:
		log_event("held", "%s's %s lifts the siege of %s." % [nation(a.nation).adj, a.name, s.setts[a.target].name], {"sid": a.target})
		_retreat(a)
	else: start_assault(a)

func _levy(nat: int) -> void:
	var sh := share(nat)
	var pool := (3.6 + 5.0 * sh) * clampf(1.4 - 0.8 * sh, 0.5, 1.4) # the losing side digs deep
	if nat != s.player_nation: pool *= diff().enemy_levy
	var cap := army_cap(nat)
	var need: Array = s.armies.filter(func(a): return a.nation == nat and a.state in ["idle", "muster"] and a.men < cap)
	for a in need: a.men = minf(a.men + pool * 0.62 / need.size(), cap)
	var weak: Array = s.setts.filter(func(t): return t.owner == nat and t.battle < 0 and t.garrison < CAP[t.type] * (1.4 if t.id == nation(nat).capital else 1.0))
	for t in weak: t.garrison += minf(pool * 0.5 / weak.size() * weight(t), 2.5)

# ---------------------------------------------------------------- nation AI
## Land feeds armies: a nation reduced to a corner cannot keep four full hosts in the field.
func army_cap(nat: int) -> float: return ARMY_MAX * clampf(0.25 + share(nat) * 2.0, 0.3, 1.0)

func defenders(sid: int, nat: int) -> Array:
	return s.armies.filter(func(a): return a.nation == nat and a.loc == sid and a.state in ["idle", "muster"])

func defence(sid: int) -> float:
	var t: Dictionary = s.setts[sid]
	var men: float = t.garrison
	for a in defenders(sid, t.owner): men += a.men
	return men * WALL[t.type]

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
func options(nat: int, a: Dictionary = {}, noise := 0.0) -> Array:
	var out := []
	var men := 0.0
	var lead := -1
	if not a.is_empty():
		men = a.men
		lead = a.id
	else: # the council as a whole reasons from its strongest free host
		for o in s.armies:
			if o.nation == nat and o.state == "idle" and o.men > men:
				men = o.men
				lead = o.id
		if lead < 0: men = ARMY_MAX * 0.6
	var grand := share(nat) > 0.62
	for t in s.setts:
		var dist: float = a.pos.distance_to(t.pos) if not a.is_empty() else 500.0
		if t.owner == nat:
			var threat := 0.0
			for e in s.armies:
				if e.nation != nat and e.target == t.id and e.state in ["muster", "march", "siege"]: threat += e.men * (1.0 if e.state != "muster" else 0.5)
			var plea := petition_weight(nat, "defend", t.id)
			if threat <= 0.0 and plea <= 0.0: continue
			var covered: float = defence(t.id)
			for o in s.armies:
				if o.nation == nat and o.target == t.id and o.order == "defend": covered += o.men
			var sc: float = VALUE[t.type] * 1.25 + clampf((threat - covered) * 0.12, -22.0, 16.0) - dist * 0.012 + plea + (25.0 if t.id == nation(nat).capital else 0.0)
			out.append({"kind": "defend", "sid": t.id, "score": sc + rng.randf() * noise, "ratio": covered / maxf(threat, 1.0)})
		else:
			var near := false
			for n in links[t.id]:
				if s.setts[n].owner == nat: near = true
			if not near or t.battle >= 0: continue
			var force := men
			var joining := false
			for o in s.armies:
				if o.nation == nat and o.target == t.id and o.order == "attack" and o.id != lead:
					force += o.men
					joining = true
			var plea := petition_weight(nat, "attack", t.id)
			if t.type > 0: # walls call for several hosts: count on those free to follow, more so when pressed to
				var trust := 0.75 if grand or plea > 0.0 else 0.5
				for o in s.armies:
					if o.nation == nat and o.id != lead and o.state == "idle" and o.men > ARMY_MAX * 0.58 and o.pos.distance_to(t.pos) < 1500.0: force += o.men * trust
			var ratio := force / maxf(defence(t.id), 1.0)
			if ratio < (0.75 if plea > 0.0 else 0.95) or ratio > 4.0 and joining: continue
			var sc: float = VALUE[t.type] + clampf((ratio - 1.0) * 16.0, -10.0, 14.0) - dist * 0.012 + plea
			for sid in s.counties[t.county].setts: # finish what we started
				if s.setts[sid].owner == nat: sc += 1.5
			if t.home == nat: sc += 3.0
			if joining: sc += 9.0 if ratio < 1.9 else -8.0
			out.append({"kind": "attack", "sid": t.id, "score": sc + rng.randf() * noise, "ratio": ratio})
	out.sort_custom(func(x, y): return x.score > y.score)
	return out

func _think(nat: int) -> void:
	for a in s.armies:
		if a.nation != nat or a.state != "idle" or a.rest > 0.0 or a.men < ARMY_MAX * 0.58: continue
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
	a.state = "muster"
	a["waited"] = 0.0
	a.until = s.hour + (MUSTER_H if kind == "attack" else 3.0)
	a.known = a.nation == s.player_nation
	for p in s.petitions:
		if p.nation == a.nation and p.sid == sid and p.kind == kind and not p.get("heeded", false):
			p["heeded"] = true
			if a.nation == s.player_nation:
				log_event("council", "The council heeds you: the %s will %s %s." % [a.name, kind, s.setts[sid].name], {"sid": sid, "good": true})
	return true

func petition(nat: int, kind: String, sid: int, sway: float) -> void:
	s.petitions.append({"nation": nat, "kind": kind, "sid": sid, "weight": sway, "until": s.hour + 60.0})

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
	var crew: Array = s.armies.filter(func(o): return o.nation == a.nation and o.target == t.id and o.state == "siege")
	if not a in crew: crew.append(a)
	var defs := defenders(t.id, t.owner)
	var b := _make_battle(t.pos, t.id, a.nation, t.owner, crew, defs, t.garrison)
	b["from"] = (a.pos - t.pos).normalized()
	t.battle = b.id
	log_event("battle", "Battle for %s! %d %s against %d %s." % [t.name, b.atk_men, nation(b.atk).adj, b.def_men, nation(b.def).adj], {"sid": t.id, "battle": b.id})
	return b

func field_battle(pos: Vector2, atk: int, atk_armies: Array, target: Dictionary) -> Dictionary:
	var b := _make_battle(pos, -1, atk, target.nation, atk_armies, [target], 0.0)
	b["from"] = Vector2.from_angle(rng.randf() * TAU)
	return b

## The player's own band falls on a village or town with no army behind it. Attackers have no strategic
## strength of their own, so the fight lasts exactly as long as the player does. Cities are beyond this.
func raid(sid: int, nat: int, surprise: float) -> Dictionary:
	var t: Dictionary = s.setts[sid]
	if t.owner == nat or t.type >= 2 or t.battle >= 0: return {}
	var b := _make_battle(t.pos, sid, nat, t.owner, [], defenders(sid, t.owner), t.garrison)
	b.def_men = maxf(b.def_men * (1.0 - surprise), 4.0) # the rest never reach their weapons in time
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

func _auto_battle(b: Dictionary) -> void:
	var wall: float = WALL[s.setts[b.sid].type] if b.sid >= 0 else 1.0
	var luck: float = b.get_or_add("luck", rng.randf_range(0.82, 1.2))
	var a: float = b.atk_men * quality(b.atk) * luck
	var d: float = b.def_men * quality(b.def) * wall / luck
	b.atk_men = maxf(b.atk_men - d * 0.075 * rng.randf_range(0.7, 1.3), 0.0)
	b.def_men = maxf(b.def_men - a * 0.075 * rng.randf_range(0.7, 1.3), 0.0)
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
		a.men *= (a_ratio if attacker else d_ratio) * (1.0 if attacker == atk_won else 0.8)
		if attacker == atk_won:
			if attacker and b.sid >= 0:
				var stay := minf(a.men * 0.3, CAP[t.type] * 0.6 / b.armies.size())
				a.men -= stay
				a["_stay"] = stay
				a.loc = t.id
				_idle(a, 26.0)
			elif attacker or b.sid >= 0: _idle(a, 6.0)
			else: # field victory: carry on with the march
				a.state = a.resume[0]
				a.order = a.resume[1]
				a.target = a.resume[2]
				a.path = a.resume[3]
				a.until = maxf(a.resume[4], s.hour + 2.0)
			if a.state == "idle" and s.setts[a.loc].owner != a.nation and not (atk_won and a.loc == b.sid): _retreat(a)
		elif a.men < 30.0:
			a.men = 30.0
			var cap: Dictionary = nearest_sett(s.setts[nation(a.nation).capital].pos, func(x): return x.owner == a.nation and x.id != b.sid)
			if not cap.is_empty():
				a.pos = cap.pos + camp_offset(cap)
				a.loc = cap.id
			a.commander = person()
			_idle(a, 30.0)
	if b.sid >= 0:
		if atk_won:
			var old: int = t.owner
			t.garrison = 5.0 + b.get("hold", 0.0)
			for id in b.armies: t.garrison += army(id).get("_stay", 0.0)
			set_owner(t.id, win_n)
			log_event("capture", "%s has fallen to the %s!" % [t.name, nation(win_n).name], {"sid": t.id, "from": old, "to": win_n})
		else:
			t.garrison = maxf(b.garrison0 * d_ratio, 5.0)
			log_event("held", "%s holds against the %s." % [t.name, nation(b.atk).adj], {"sid": t.id, "to": b.def})
	else: log_event("field", "%s won a battle in the field." % nation(win_n).name, {"to": win_n})
	# Losers fall back only once ownership has changed, so they never flee into the town they just lost.
	for id in (b.defenders if atk_won else b.armies):
		var a := army(id)
		if a.state == "fight": _retreat(a)

func set_owner(sid: int, nat: int) -> void:
	s.setts[sid].owner = nat
	s.version += 1
