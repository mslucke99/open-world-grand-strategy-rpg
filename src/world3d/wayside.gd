class_name Wayside extends RefCounted
## What stands and flows beside the roads: hamlets and their people, broken bridges, fords, worn trails, the height of the rivers.
var f: Node3D
var hamlets := {}          # id -> {node, people, burned}
var ways := {}             # edge -> {node, rank}
var bridges: Array = []    # the model of each bridge in land.bridges, with its obstacles
var flows: Array = []      # {node, river}
var _wade := 0.0

func _init(field: Node3D) -> void: f = field

func shift(d: Vector3) -> void: # hamlet people live by their doors; everything else is a child of outdoors
	for id in hamlets: for i in hamlets[id].doors.size(): hamlets[id].doors[i] += d

func update(p: Vector2) -> void:
	var w: World = f.world
	for h in w.s.hamlets: if not h.has("village"): _hamlet(h, h.pos.distance_to(p))
	for e in w.s.ways: _way(e, w.s.ways[e], p)
	for i in bridges.size():
		var b: Dictionary = w.land.bridges[i]
		if bridges[i].visible == b.gone:
			bridges[i].visible = not b.gone
			if b.gone: f.clear_obstacles(-500000 - i)
			else: for o in f.bridge_rails(b, -500000 - i): f.add_obstacle(o)
	for q in flows: q.node.position.y = w.s.water[q.river] * Land.RISE

func _hamlet(h: Dictionary, dist: float) -> void:
	if dist > 300.0: f.critters.drop(600000 + h.id)
	if hamlets.has(h.id) and (dist > 560.0 or hamlets[h.id].empty != (h.empty > 0.0) or hamlets[h.id].houses != h.houses and G.field == f and not f.live):
		for a in hamlets[h.id].people: if is_instance_valid(a) and not a.dead: f.remove(a)
		f.clear_obstacles(-600000 - h.id)
		hamlets[h.id].node.queue_free()
		hamlets.erase(h.id)
	if dist > 500.0: return
	if not hamlets.has(h.id): _build(h)
	var q: Dictionary = hamlets[h.id]
	if dist < 80.0 and not h.met:
		h.met = true
		G.hero.practice("trailcraft", 10)
		G.say("Found: %s" % Hamlets.title(h), Color.KHAKI)
		G.ui.map_dirty = true
	var about: bool = dist < 210.0 and h.empty <= 0.0 and World.daylight(f.world.s.hour)
	if about and q.people.is_empty() and f.live == null:
		for i in mini(q.doors.size() + 1, 5):
			var at: Vector3 = q.doors[i % q.doors.size()]
			var a: Actor = f.spawn("militia", -1, at + Vector3(i * 0.7, 0, 1.0))
			a.calm = true
			a.model.free()
			a.model = Models.person("civ", Color.from_hsv(fposmod(h.id * 0.17 + i * 0.21, 1.0), 0.3, 0.5), Color(0.55, 0.48, 0.36), "field", Models.anyone(posmod(h.id * 5 + i * 7, 960)))
			a.add_child(a.model)
			a.slot = 1
			a.stride = 1.8
			a.post = a.position
			q.people.append(a)
		for i in 5: f.critters.add(["hen", "hen", "goat", "hen", "dog"][i], h.pos + Vector2.from_angle(h.id + i * 1.9) * (6.0 + i), 600000 + h.id)
	elif not about and not q.people.is_empty():
		for a in q.people: if is_instance_valid(a) and not a.dead: f.remove(a)
		q.people = []
	for a in q.people: if is_instance_valid(a) and randf() < 0.03: a.post = q.doors.pick_random() + Vector3(randf_range(-5, 5), 0, randf_range(1, 6))

func _build(h: Dictionary) -> void:
	var style := RegionalArt.style_at(f.land, h.pos)
	var r := RandomNumberGenerator.new()
	r.seed = hash([f.world.s.seed, h.id, "homes"])
	var b := MB.new()
	var o: Vector3 = f.at(h.pos)
	var doors := []
	var built := []
	var base: int = h.get("base", h.houses)
	for i in h.houses:
		if i == base: r.seed = hash([f.world.s.seed, h.id, "newcomers"]) # those who came first stay where they were
		var dir := Vector2.from_angle(i * TAU / base + r.randf() * 0.5) if i < base else Vector2.from_angle(0.75 + (i - base) * (TAU - 1.5) / 9.0 + r.randf() * 0.12)
		var at: Vector3 = f.at(h.pos + dir * (r.randf_range(11.0, 17.0) if i < base else r.randf_range(29.0, 32.0))) - o
		var rot := atan2(-dir.x, -dir.y)
		var s := Vector3(r.randf_range(5.0, 6.6), 2.7, r.randf_range(5.4, 7.4))
		var wall: Color = RegionalArt.WALLS[style].darkened(r.randf() * 0.12)
		b.surface(RegionalArt.material(RegionalArt.WALL_SURFACES[style])).box(at + Vector3(0, s.y / 2 - 0.6, 0), Vector3(s.x, s.y + 1.2, s.z), wall, Vector3(0, rot, 0))
		Town.Building.roof(b, at + Vector3.UP * s.y, s, rot, style, RegionalArt.ROOFS[style], wall)
		Town.Building.frontage(b, at, s, rot, style, wall)
		f.add_obstacle([o.x + at.x, o.z + at.z, s.x / 2 + 0.15, s.z / 2 + 0.15, cos(rot), sin(rot), s.y + 2.0, -600000 - h.id])
		doors.append(o + at + Basis(Vector3.UP, rot) * Vector3(0, 0, s.z / 2 + 1.2))
		built.append([at, s, rot])
	for q in built: Yards.house(b, q[0], q[1], q[2], style, r, func(_p, _w): return true)
	b.cyl(Vector3.ZERO, 1.1, 1.1, 0.8, Color(0.47, 0.45, 0.42), 10) # a well, and what they live by
	f.add_obstacle([o.x, o.z, 1.2, -600000 - h.id])
	match h.kind:
		"charcoal": for i in 3: b.ball(f.at(h.pos + Vector2(24 + i * 6, 5)) - o, 2.1, Color(0.16, 0.14, 0.13), 0.7, 7)
		"quarry": for i in 7: b.box(f.at(h.pos + Vector2(23 + i % 3 * 2.5, i / 3 * 2.4)) - o + Vector3(0, 0.5, 0), Vector3(1.8, 1.0, 1.2), Color(0.62, 0.61, 0.58))
		"weavers": for i in 4: b.box(f.at(h.pos + Vector2(-6 + i * 4, 6)) - o + Vector3(0, 1.7, 0), Vector3(1.8, 1.7, 0.06), DB.COLORS.values()[(h.id + i) % DB.COLORS.size()])
		"mourners": for i in 9: b.box(f.at(h.pos + Vector2(22 + i % 3 * 2.4, i / 3 * 3.2)) - o + Vector3(0, 0.4, 0), Vector3(0.7, 0.9, 0.2), Color(0.55, 0.55, 0.53))
		"camp": for i in 3: b.box(f.at(h.pos + Vector2(20, i * 6 - 6)) - o + Vector3(0, 1.0, 0), Vector3(2.0, 1.5, 3.4), Color.from_hsv(i * 0.28, 0.5, 0.5))
	if Hamlets.fenced(h): _fence(b, h, o)
	var n := b.node()
	n.position = o
	n.visibility_range_end = 620
	f.outdoors.add_child(n)
	if h.empty <= 0.0:
		for i in mini(built.size(), 3):
			if style == RegionalArt.Style.LOWLAND: Yards.chimney(b, built[i][0], built[i][1], built[i][2])
			f.ambience.smoke(n, Yards.mouth(built[i][0], built[i][1], built[i][2]))
		var l := OmniLight3D.new()
		l.position = Vector3(0, 3.0, 0)
		l.light_color = Color(1, 0.66, 0.36)
		l.omni_range = 16
		n.add_child(l)
	hamlets[h.id] = {"node": n, "people": [], "doors": doors, "empty": h.empty > 0.0, "houses": h.houses}

func _fence(b: MB, h: Dictionary, o: Vector3) -> void: # split logs, with a gap at each end of the lane
	for i in 72:
		if i % 36 in [0, 1, 35]: continue
		var way := Vector2.from_angle(i * TAU / 72.0)
		var p := h.pos + way * 41.0 as Vector2
		var at: Vector3 = f.at(p) - o
		if f.land.ground(p.x, p.y) < 0.6: continue
		var rot := atan2(-way.x, -way.y)
		f.add_obstacle([o.x + at.x + way.orthogonal().x * 1.8, o.z + at.z + way.orthogonal().y * 1.8, 1.9, 0.14, cos(rot), sin(rot), 1.3, -600000 - h.id])
		b.box(at + Vector3.UP * 0.6, Vector3(0.16, 1.7, 0.16), Dressing.WOOD, Vector3(0, rot, 0.04 * sin(i * 2.1)))
		for y in [0.55, 1.05]: b.box(at + Vector3(way.orthogonal().x * 1.8, y, way.orthogonal().y * 1.8), Vector3(3.6, 0.13, 0.09), Dressing.WOOD.lightened(0.06), Vector3(0, rot, 0.03 * cos(i * 1.3)))
	for s in [-1, 1]: # a lantern at either way in
		var q: Vector2 = h.pos + Vector2(41.0 * s, 5.2)
		Town.Building.lantern(b, f.at(q) - o + Vector3.UP * 1.9, 0.0)
		b.box(f.at(q) - o + Vector3.UP * 0.9, Vector3(0.14, 2.0, 0.14), Dressing.WOOD)

## A trail is drawn as wide as it is worn, over whatever ground it crosses.
func _way(e: Vector2i, q: Dictionary, p: Vector2) -> void:
	var rank := Country.rank(q.worn)
	var a: Vector2 = f.world.s.setts[e.x].pos
	var b: Vector2 = f.world.s.setts[e.y].pos
	var near: bool = rank > 0 and minf(Geometry2D.get_closest_point_to_segment(p, a, q.ford if q.ford != Vector2.INF else b).distance_to(p), Geometry2D.get_closest_point_to_segment(p, q.ford if q.ford != Vector2.INF else a, b).distance_to(p)) < 700.0
	var old: Dictionary = ways.get(e, {})
	if not old.is_empty() and (not near or old.rank != rank or old.from.distance_to(p) > 320.0):
		old.node.queue_free()
		ways.erase(e)
	if not near or ways.has(e): return
	var points := trail(f.world, e)
	var o: Vector3 = f.at(p)
	var m := MB.new()
	var dirt := m.surface(RegionalArt.material(RegionalArt.Surface.GRAVEL), 2.4)
	var wide: float = [0.0, 0.55, 1.1, 2.0][rank]
	var last := []
	for i in points.size():
		if points[i].distance_to(p) > 640.0:
			last = []
			continue
		var side := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized().orthogonal() * wide
		var row := []
		for k in [-1.0, 0.0, 1.0]: row.append(f.at(points[i] + side * k, 0.2 if k == 0.0 else 0.13) - o)
		if not last.is_empty() and not f.in_water(o + row[1]):
			for k in 2:
				var under: Vector3 = row[k] - Vector3.UP * 9.0
				dirt.tri(last[k], last[k + 1], row[k], under, Color(0.44, 0.36, 0.26))
				dirt.tri(last[k + 1], row[k + 1], row[k], under, Color(0.44, 0.36, 0.26))
		last = row
	var n := m.node()
	n.position = o
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f.outdoors.add_child(n)
	ways[e] = {"node": n, "rank": rank, "from": p}

static func trail(w: World, e: Vector2i) -> PackedVector2Array:
	var q: Dictionary = w.s.ways[e]
	var a: Vector2 = w.s.setts[e.x].pos
	var b: Vector2 = w.s.setts[e.y].pos
	var out := PackedVector2Array()
	var steps := ceili(a.distance_to(b) / 6.0)
	for i in steps + 1: out.append(Country.bend(a, q.ford, b, float(i) / steps) if q.ford != Vector2.INF else Land.road_point(a, b, float(i) / steps))
	return out

func on_trail(p: Vector2) -> int: # how well worn the ground is under your feet
	for e in ways:
		var q: Dictionary = f.world.s.ways[e]
		var a: Vector2 = f.world.s.setts[e.x].pos
		var b: Vector2 = f.world.s.setts[e.y].pos
		var legs := [[a, q.ford], [q.ford, b]] if q.ford != Vector2.INF else [[a, b]]
		for l in legs:
			var long: Vector2 = l[1] - l[0]
			var t: float = clampf((p - l[0]).dot(long) / long.length_squared(), 0.0, 1.0)
			if Land.road_point(l[0], l[1], t).distance_to(p) < 5.0: return ways[e].rank
	return 0

## A river in flood takes your legs away, except at a ford.
func current(dt: float) -> void:
	var p: Player = f.player
	if f.dungeon != null or p.dead or not f.in_water(p.position): return
	var here: Vector2 = f.flat(p.position)
	var s: Dictionary = f.land.water_at(here)
	if s.is_empty() or s.high < 0.45 or Country.frozen(f.world): return
	for e in f.world.s.ways: if f.world.s.ways[e].ford.distance_to(here) < 26.0 and s.high < 0.85: return
	var way: Vector2 = f.land.stream_dir(here)
	var push: float = (s.high - 0.35) * 6.5
	p.position = f.resolve(p.position + Vector3(way.x, 0, way.y) * push * dt, 0.5)
	p.hero.sp = maxf(p.hero.sp - 16.0 * dt, 0.0)
	_wade -= dt
	if _wade <= 0.0:
		_wade = 9.0
		G.say("The river has you. Get to the bank!", Color.SALMON)
	if p.hero.sp <= 0.0: p.hero.hp = maxf(p.hero.hp - 5.0 * dt, 1.0)

func spots() -> Array:
	var out := []
	var here: Vector2 = f.flat(f.player.position)
	var w: World = f.world
	for id in hamlets:
		var h: Dictionary = w.s.hamlets[id]
		if h.pos.distance_to(here) < 24.0: out.append({"pos": f.at(h.pos), "r": 20.0, "label": "Speak with %s of %s" % [h.face, h.name] if h.empty <= 0.0 else "%s stands empty" % h.name, "do": G.ui.open_hamlet.bind(h)})
	for c in G.hero.h.contracts: if c.type == "find":
		var p := Folk.person(w, c.pid)
		if p.state == "missing" and p.get("seen", false) and p.truth == "dead" and not p.has("found_dead") and p.pos.distance_to(here) < 16.0 and G.search_spot(c).name.begins_with("where"):
			out.append({"pos": f.player.position, "label": "Bury %s, carter (2 hours)" % p.name, "do": G.bury_carter.bind(p)})
	for b in w.land.bridges:
		var d: float = b.pos.distance_to(here)
		if d > b.half + 14.0: continue
		if b.gone: out.append({"pos": f.player.position, "label": "Work on the bridge (4 hours, %d%% done)" % (Country.way(w, b.edge).cut.work * 100), "do": G.mend_bridge.bind(b)})
		elif w.s.setts[b.edge.x].owner != w.s.setts[b.edge.y].owner or w.at_war(w.s.setts[b.edge.x].owner, G.nation()): if d < 7.0: out.append({"pos": f.player.position, "r": 1.2, "label": "Break the bridge (3 hours)", "do": G.break_bridge.bind(b)})
	return out
