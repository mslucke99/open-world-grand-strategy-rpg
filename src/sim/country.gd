class_name Country extends RefCounted
## The ground and what time does to it: seasons, rivers in flood, bridges lost, the ways people wear round them, hamlets, and who had to leave home.
## One record per road in world.s.ways = {edge: {cut: {why, h, work}, ford, round, worn, last, trail}}; caravans, hosts, the map and the traveller all read that one.
## world.s.water holds the height of each river, 0 as usual, 1 at the top of its banks. world.s.hamlets is the list of small places.
const YEAR := 96.0                                   # days
const SEASONS := ["Spring", "Summer", "Autumn", "Winter"]
const HARVEST := [0.45, 0.9, 2.1, 0.15]               # what the fields give
const SKIES := [[4, 7, 9], [6, 8, 9], [4, 6, 9], [5, 7, 8]] # of ten: clear below the first, then rain, fog, storm
const MOOD := [2.0, 1.0, 0.0, -7.0]                  # how ready councils are to attack
const MELT := [0.006, 0.0, 0.0, 0.0]
const BANKS := 1.0
const TRAILS := ["goat track", "footpath", "drove trail", "cart road"]
const TROD := [0.0, 0.18, 0.42, 0.72]

static func day(w: World) -> float: return fmod(w.s.hour / 24.0 + w.s.get("born", 0.0), YEAR) # a world begins with the spring unless told otherwise
static func season(w: World) -> int: return int(day(w) / (YEAR / 4.0)) % 4
static func depth(w: World) -> float: return fmod(day(w), YEAR / 4.0) / (YEAR / 4.0) # how far into it, 0 to 1
static func date(w: World) -> String: return "%s, day %d" % [SEASONS[season(w)], int(fmod(day(w), YEAR / 4.0)) + 1]
static func frozen(w: World) -> bool: return season(w) == 3 and depth(w) > 0.25

static func begin(w: World) -> void: # what a world lacks, old saves included
	w.s.get_or_add("ways", {})
	if not w.s.has("water"):
		w.s["water"] = []
		for r in w.land.rivers: w.s.water.append(0.0)
	while w.s.water.size() < w.land.rivers.size(): w.s.water.append(0.0)
	for t in w.s.setts: t.get_or_add("refugees", 0.0)
	if w.land.terrain_version >= 3: marvels(w)
	if not w.s.has("hamlets"): Hamlets.settle(w)
	Companies.begin(w)
	Rivals.begin(w)
	Fate.begin(w)
	Fair.begin(w)
	Sleep.begin(w)
	Relics.begin(w)
	Tale.begin(w)
	w.s.get_or_add("crowns", w.s.nations.size())
	w.s.get_or_add("warrant", 70.0)
	_mirror(w)

static func _mirror(w: World) -> void: # the ground is told which bridges stand, and how high the water is
	w.land.flood = PackedFloat32Array(w.s.water)
	for b in w.land.bridges: b["gone"] = not way(w, b.edge).get("cut", {}).is_empty() and way(w, b.edge).cut.get("at", b.pos) == b.pos

static func way(w: World, e: Vector2i) -> Dictionary: return w.s.ways.get(Vector2i(mini(e.x, e.y), maxi(e.x, e.y)), {})
static func _own(w: World, e: Vector2i) -> Dictionary:
	return w.s.ways.get_or_add(Vector2i(mini(e.x, e.y), maxi(e.x, e.y)), {"cut": {}, "ford": Vector2.INF, "worn": 0.0, "last": w.s.hour, "trail": false})

# ---------------------------------------------------------------- getting about
## Do people go round? They do when the bridge is gone, and by habit when the way round has become the better road.
static func detour(q: Dictionary) -> bool: return not q.is_empty() and q.ford != Vector2.INF and not q.cut.is_empty()

static func place(w: World, from: int, to: int, along: float) -> Vector2: # where on the road somebody stands
	var e := Vector2i(mini(from, to), maxi(from, to))
	var a: Vector2 = w.s.setts[e.x].pos
	var b: Vector2 = w.s.setts[e.y].pos
	var t := along if from == e.x else 1.0 - along
	var q := way(w, e)
	if not detour(q): return Land.road_point(a, b, t)
	return bend(a, q.ford, b, t)

static func bend(a: Vector2, ford: Vector2, b: Vector2, t: float) -> Vector2:
	var one := a.distance_to(ford)
	var two := ford.distance_to(b)
	var cut := one / maxf(one + two, 1.0)
	return Land.road_point(a, ford, t / cut) if t < cut else Land.road_point(ford, b, (t - cut) / (1.0 - cut))

## How many times as long this road takes as a good dry one of its length. `wheels` for wagons, which feel mud and goat tracks most.
static func toll(w: World, from: int, to: int, wheels: bool) -> float:
	var e := Vector2i(mini(from, to), maxi(from, to))
	var q := way(w, e)
	var k := 1.0
	var s := season(w)
	if s == 0: k = 1.18 if wheels else 1.05
	elif s == 1: k = 0.94
	elif s == 3: k = 1.2 if wheels else 1.14
	if q.is_empty(): return k
	if q.trail: return k * (2.4 - 1.2 * q.worn if wheels else 1.5 - 0.4 * q.worn)
	if not detour(q): return k
	if frozen(w) and not q.cut.get("ice", false): return k * 1.1 # straight across the ice
	var a: Vector2 = w.s.setts[e.x].pos
	var b: Vector2 = w.s.setts[e.y].pos
	return k * (a.distance_to(q.ford) + q.ford.distance_to(b)) / a.distance_to(b) * (2.3 - 1.2 * q.worn if wheels else 1.5 - 0.4 * q.worn)

static func shut(w: World, from: int, to: int) -> bool: # nobody gets across at all today
	var q := way(w, Vector2i(from, to))
	return not q.is_empty() and not q.cut.is_empty() and not frozen(w) and (q.ford == Vector2.INF or q.get("river", -1) >= 0 and not q.get("round", false) and w.s.water[q.river] > 0.85)

static func held(w: World, from: int, to: int, nat: int) -> bool: # somebody large is sitting on it for the other side
	var q: Dictionary = w.s.get("held_ways", {}).get(Vector2i(mini(from, to), maxi(from, to)), {})
	return not q.is_empty() and q.until > w.s.hour and w.at_war(q.nation, nat)

## Somebody has walked it. Feet and wheels are what make a road.
static func tread(w: World, from: int, to: int, much: float) -> void:
	var e := Vector2i(mini(from, to), maxi(from, to))
	var q := way(w, e)
	if q.is_empty(): return
	q.last = w.s.hour
	if not q.trail and not detour(q): return
	var was := rank(q.worn)
	q.worn = minf(q.worn + much, 1.0)
	if rank(q.worn) > was:
		w.log_event("trail", "So many have gone round %s between %s and %s that there is a %s there now." % ["by the ford" if not q.get("round", false) else "above the spring", w.s.setts[e.x].name, w.s.setts[e.y].name, TRAILS[rank(q.worn)]] if not q.trail
			else "Carters keeping clear of the war have worn a %s from %s to %s." % [TRAILS[rank(q.worn)], w.s.setts[e.x].name, w.s.setts[e.y].name], {"sid": e.x, "edge": e})

static func rank(worn: float) -> int:
	var r := 0
	for i in 4: if worn >= TROD[i]: r = i
	return r

## The nearest place to get over once a bridge is gone: a ford up or down the stream, or round the spring it rises from.
static func _find_ford(w: World, e: Vector2i, bridge: Dictionary) -> Dictionary:
	var r := river_of(w, bridge.pos)
	if r < 0: return {}
	var a: Vector2 = w.s.setts[e.x].pos
	var b: Vector2 = w.s.setts[e.y].pos
	var pts: PackedVector2Array = w.land.rivers[r].points
	var best := {}
	var bd := INF
	for i in pts.size():
		var head := i == 0
		var p := pts[i] + (pts[0] - pts[1]).normalized() * 26.0 if head else pts[i]
		if not head and (p.distance_to(bridge.pos) < 70.0 or w.land.bridges.any(func(o): return o.pos.distance_to(p) < 60.0)): continue
		if w.land.raw(p.x, p.y) < 1.5: continue
		var d := a.distance_to(p) + p.distance_to(b) + (0.0 if head else 60.0 + 9.0 * posmod(hash([w.s.seed, r, i]), 12)) # some reaches are shallower than others
		var crossings := 0
		for j in pts.size() - 1:
			if j in [i - 1, i]: continue
			for leg in [[a, p], [p, b]]: if Geometry2D.segment_intersects_segment(leg[0], leg[1], pts[j], pts[j + 1]) != null: crossings += 1
		d += crossings * 260.0
		if d < bd:
			bd = d
			best = {"pos": p, "round": head, "river": r}
	return best

static func river_of(w: World, p: Vector2) -> int:
	var best := -1
	var bd := 60.0
	for i in w.land.rivers.size():
		var pts: PackedVector2Array = w.land.rivers[i].points
		if pts[0].distance_to(p) > 1300.0: continue
		for j in pts.size() - 1:
			var d := Geometry2D.get_closest_point_to_segment(p, pts[j], pts[j + 1]).distance_to(p)
			if d < bd:
				bd = d
				best = i
	return best

static func cut(w: World, bridge: Dictionary, why: String) -> void:
	var q := _own(w, bridge.edge)
	if not q.cut.is_empty(): return
	q.cut = {"why": why, "h": w.s.hour, "work": 0.0, "at": bridge.pos}
	var f := _find_ford(w, bridge.edge, bridge)
	if not f.is_empty():
		q.ford = f.pos
		q["round"] = f.round
		q["river"] = f.river
	_mirror(w)
	var a: Dictionary = w.s.setts[bridge.edge.x]
	var b: Dictionary = w.s.setts[bridge.edge.y]
	w.log_event("bridge_lost", {"flood": "The river has carried off the bridge between %s and %s.", "burned": "The bridge between %s and %s has been burned.", "broken": "Somebody has broken the bridge between %s and %s.", "unmade": "There is no bridge between %s and %s. There is a road down to the water on both sides."}[why] % [a.name, b.name], {"sid": a.id, "edge": bridge.edge, "why": why})

static func mend(w: World, e: Vector2i, work: float) -> bool:
	var q := way(w, e)
	if q.is_empty() or q.cut.is_empty(): return false
	q.cut.work += work
	if q.cut.work < 1.0: return false
	q.cut = {}
	_mirror(w)
	w.log_event("bridge_built", "The bridge between %s and %s stands again." % [w.s.setts[e.x].name, w.s.setts[e.y].name], {"sid": e.x, "edge": e})
	return true

## Two of a realm's places with no safe road between them: carters find their own way over the hills.
static func hop(w: World, dest: int, nat: int, from: Array) -> Dictionary:
	var t: Dictionary = w.s.setts[dest]
	var best := {}
	var bd := w.far(900.0)
	for s in from:
		var d: float = s.pos.distance_to(t.pos)
		if d < bd and not dest in w.links[s.id]:
			bd = d
			best = s
	if best.is_empty(): return {}
	var q := _own(w, Vector2i(best.id, dest))
	q.trail = true
	return {"source": best, "path": [best.id, dest]}

static func trails(w: World, sid: int) -> Array: # places joined to this one by feet alone
	var out := []
	for e in w.s.ways: if w.s.ways[e].trail and (e.x == sid or e.y == sid): out.append(e.y if e.x == sid else e.x)
	return out

# ---------------------------------------------------------------- hour by hour
static func tick(w: World) -> void:
	var sky := w.logistics.weather()
	var s := season(w)
	var ice := frozen(w)
	var changed := false
	for i in w.s.water.size():
		var keen := 0.6 + 0.09 * posmod(hash([w.s.seed, i, "river"]), 10) # some valleys gather more
		var up: float = ([0.0, 0.021, 0.0, 0.043][sky] if not ice else 0.0) * keen + MELT[s] * keen
		var was: float = w.s.water[i]
		w.s.water[i] = clampf(was + up - 0.011 - 0.012 * was, 0.0, 1.6)
		changed = true
		if w.s.water[i] > BANKS:
			if was <= BANKS: w.log_event("flood", "The river by %s is over its banks." % w.nearest_sett(w.land.rivers[i].anchor).name, {"river": i, "pos": w.land.rivers[i].anchor})
			for b in w.land.bridges:
				if b.gone or river_of(w, b.pos) != i: continue
				if w.rng.randf() < 0.1 * (w.s.water[i] - BANKS):
					cut(w, b, "flood")
					w.s.water[i] = 0.8 # the wreck goes down with the crest, and the worst is over
					break
	if changed: w.land.flood = PackedFloat32Array(w.s.water)
	for e in w.s.ways:
		var q: Dictionary = w.s.ways[e]
		if not q.cut.is_empty() and (q.get("river", -1) < 0 or w.s.water[q.river] < 0.7) and s != 3:
			var a: Dictionary = w.s.setts[e.x]
			var b: Dictionary = w.s.setts[e.y]
			if w.s.hour - q.cut.h > 24.0 and not w.at_war(a.owner, b.owner) and a.battle < 0 and b.battle < 0: mend(w, e, 0.004 + 0.007 * (a.trade + b.trade))
		if w.s.hour - q.last > 72.0: q.worn = maxf(q.worn - 0.0007, 0.0) # grass comes back

static func dawn(w: World) -> void:
	watch(w)
	var at := int(day(w))
	if at % int(YEAR / 4.0) == 0: w.log_event("season", ["The thaw. Roads turn to mud, and councils unroll their maps.", "Summer. The roads are dry and the campaigns begin in earnest.", "Harvest. The barns fill, and everyone knows what they are worth.",
		"The first hard frost. Hosts go looking for roofs."][season(w)], {"season": season(w)})
	Hamlets.dawn(w)
	Quarters.dawn(w)
	for t in w.s.setts:
		if t.refugees > 0.0:
			t.food = maxf(t.food - t.refugees * 0.02, 0.0)
			if t.battle < 0 and not t.has("siege"): t.refugees = maxf(t.refugees - 1.0 - t.refugees * 0.03, 0.0) # some go home, some find work

# ---------------------------------------------------------------- why is this here?
static func why(w: World, t: Dictionary) -> String:
	if t.has("why"): return t.why
	var hgt := w.land.raw(t.pos.x, t.pos.y)
	var near := INF
	for r in w.land.rivers: for p in r.points: near = minf(near, p.distance_to(t.pos))
	var roads: int = w.links[t.id].size()
	var hearth: String = DB.SKILL_NAMES[t.theme].to_lower()
	var out := ""
	if t.type == 2: out = "Grew around the hearthstone of %s on which its keep stands." % hearth
	elif near < World.radius(t) + 170.0: out = "Founded at the last good crossing below the falls. It still takes a toll."
	elif w.land.rough_biome(t.pos.x + 260.0, t.pos.y) <= 1 or w.land.rough_biome(t.pos.x - 260.0, t.pos.y) <= 1: out = "Built above the only shingle where a boat can be pulled up in a gale."
	elif hgt > 21.0: out = "A mining place. The old levels run further than anyone admits."
	elif roads >= 5: out = "Five roads meet here, so somebody opened an inn, and somebody else a gallows."
	else: out = ["Settled by veterans of a war nobody won, on land nobody wanted.", "Settled for its black soil. The fields came first and the walls much later.", "Founded by a family that quarrelled with the next town over.",
		"A monastery stood here first. The monks brewed well, and the town came for the beer."][posmod(hash([w.s.seed, t.id, "why"]), 4)]
	t["why"] = out
	return out

## The past, told quickly: old realms that rose, split and died, and what they left lying about. Kept as facts others can use.
static func remember(w: World) -> void:
	if w.s.has("past"): return
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.s.seed, "past"])
	var past := []
	var realms := []
	var names := ["Arvain", "the Ninefold Crown", "Old Marrow", "the Salt Kings", "Ysmere", "the Ember Court", "Tolland", "the Long Table", "Cawl", "the Drowned March"]
	for i in 5: realms.append(names.pop_at(r.randi() % names.size()))
	for i in 9:
		var ago := 400 - i * 42 + r.randi_range(-12, 12)
		var a: String = realms[r.randi() % 5]
		var b: String = realms[r.randi() % 5]
		var c: Dictionary = w.s.counties[r.randi() % w.s.counties.size()]
		past.append({"ago": ago, "county": c.id, "who": a, "text": ["%s took %s from %s in a single night, and nobody has agreed since how it was done." % [a, c.name, b] if a != b else "%s tore itself in two over %s." % [a, c.name],
			"%s was emptied by a fever. %s never recovered it." % [c.name, a], "The last queen of %s was crowned and buried in %s in the same month." % [a, c.name], "%s built its watch forts across %s, and went bankrupt doing it." % [a, c.name]][r.randi() % 4]})
	w.s["past"] = past
	for p in w.s.pois:
		var f: Dictionary = past[r.randi() % past.size()]
		for q in past: if q.county == p.county: f = q
		p["why"] = {"barrow": "The dead of %s, laid here some %d years ago." % [f.who, f.ago], "cave": "%s mined here until the roof came down, %d years ago." % [f.who.capitalize() if not f.who.begins_with("the ") else "The" + f.who.substr(3), f.ago],
			"ruin": "A watch fort of %s, abandoned %d years ago." % [f.who, maxi(f.ago - 30, 20)], "camp": "The road bends here, and carters slow down. That is all bandits need.", "lair": "Something large has always lived here. The drovers' songs go round it.",
			"shrine": "Raised in the time of %s, to thank somebody whose name has worn off." % f.who, "marvel": "It was here before anyone."}.get(p.kind, "")

# ---------------------------------------------------------------- places worth the trouble
const MARVELS := {"tree": ["The Listening Tree", "The first treaty was signed under it. The tree has outlived every name on the paper."], "arch": ["The Gate of Nobody", "Every army that marched through it lost. Every army that marched round it lost too, but slower."],
	"bones": ["The Long Sleeper", "Shepherds shelter their lambs between the ribs, and never whistle there."], "stones": ["The Quarrelling Stones", "Count them twice and the number is different. The county pays a clerk to stop people trying."]}

static func marvels(w: World) -> void: # one to a province, found once
	if w.s.pois.any(func(p): return p.kind == "marvel"): return
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.s.seed, "marvels"])
	var forms := MARVELS.keys()
	for v in w.s.provinces:
		for attempt in 200:
			var c: Dictionary = w.s.counties[v.counties[r.randi() % v.counties.size()]]
			var p: Vector2 = c.pos + Vector2.from_angle(r.randf() * TAU) * r.randf_range(200.0, 1000.0) * w.land.scale
			var hgt := w.land.raw(p.x, p.y)
			if hgt < 3.0 or hgt > 50.0 or not w.land.river_at(p, 50.0).is_empty() or absf(p.x) > w.land.hx * 0.88 or absf(p.y) > w.land.hz * 0.86: continue
			if w.s.setts.any(func(t): return t.pos.distance_to(p) < World.radius(t) + 170.0) or w.s.pois.any(func(q): return q.pos.distance_to(p) < 120.0): continue
			var form: String = forms[(v.id + int(w.s.seed)) % forms.size()]
			w.s.pois.append({"id": w.s.pois.size(), "kind": "marvel", "form": form, "pos": p, "county": c.id, "theme": c.theme, "tier": 0, "name": MARVELS[form][0] + " of " + v.name, "found": false, "cleared": -1.0, "seed": r.randi(), "why": MARVELS[form][1]})
			break

## Clearing a place changes something outside it. Returns what people will say about it.
static func cleared(w: World, q: Dictionary, nat: int) -> String:
	var t := w.nearest_sett(q.pos, func(x): return x.owner == nat)
	if t.is_empty(): t = w.nearest_sett(q.pos)
	var near: Array = w.s.hamlets.filter(func(h): return h.county == q.county)
	match q.kind:
		"ruin":
			q["held"] = nat
			return "The old fort is yours now. From its wall your side will see every host that comes this way."
		"camp":
			t.trade = minf(t.trade + 0.5, 1.0)
			for h in near: Hamlets.like(w, h, 8.0)
			return "Carters will take the road past here again. %s will feel it in the market." % t.name
		"lair":
			for h in near:
				Hamlets.like(w, h, 12.0)
				if h.trouble == "wolves": h.trouble = ""
			return "The hamlets of %s sleep better tonight, and they know whom to thank." % w.s.counties[q.county].name
		"cave":
			t.garrison = minf(t.garrison + 25.0, World.CAP[t.type])
			t.food = minf(t.food + 20.0, Logistics.STORAGE[t.type])
			for i in Siege.fort(w, t).walls.size(): t.fort.walls[i] = minf(t.fort.walls[i] + 0.25, 1.0)
			return "The miners are back at work. %s has stone for its walls and ore for its smiths." % t.name
		"barrow":
			for a in w.s.armies: if a.nation == nat and a.pos.distance_to(q.pos) < w.far(1600.0): Morale.lift(a, 0.1)
			return "The dead are quiet. The hosts camped nearby will hear of it, and stop looking over their shoulders."
	return ""

static func watch(w: World) -> void: # held forts see, and are lost to whoever camps on them
	for q in w.s.pois:
		if not q.has("held"): continue
		for a in w.s.armies:
			if not w.at_war(a.nation, q.held): continue
			var d: float = a.pos.distance_to(q.pos)
			if d < w.far(900.0) and q.held == w.s.player_nation: a.known = true
			if d < w.far(110.0) and a.state != "retreat":
				w.log_event("fort_lost", "%s has fallen to the %s." % [q.name, w.nation(a.nation).name], {"pos": q.pos, "poi": q.id})
				q.held = a.nation
				break
