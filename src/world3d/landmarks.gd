class_name Landmarks extends RefCounted
## What generations have left beside the roads: milestones, shrines, walls, ruins, old stones. Nobody keeps count of them. What can be done at them is in Strangers.
var f: Node3D
var marks: Array = []      # {pos, dir, side, luck, big, node, dead, to}
var quays: Array = []      # {pos, dir, sid, node}
var _cells := {}           # 32 m squares that a mark stands in
const REACH := 430.0
const OWNER := -700000
const STONE := Color(0.55, 0.54, 0.50)
const MOSS := Color(0.40, 0.46, 0.31)

func _init(field: Node3D) -> void: f = field

func lay() -> void: # only where they might be: what they are is settled when somebody comes near
	_quays()
	var w: World = f.world
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.s.seed, "landmarks"])
	for ei in w.s.edges.size():
		var e: Array = w.s.edges[ei]
		var a: Vector2 = w.s.setts[e[0]].pos
		var b: Vector2 = w.s.setts[e[1]].pos
		var long := a.distance_to(b)
		var n := int(long / 105.0)
		for i in range(1, n):
			var t := (i + r.randf_range(-0.2, 0.2)) / n
			var p := Land.road_point(a, b, t)
			var dir := (Land.road_point(a, b, minf(t + 0.01, 1.0)) - Land.road_point(a, b, maxf(t - 0.01, 0.0))).normalized()
			var side := -1.0 if r.randf() < 0.5 else 1.0
			var big := i % 3 == 1
			var off := r.randf_range(26.0, 52.0) if big and r.randf() < 0.62 else 6.2
			var at := p + dir.orthogonal() * side * off
			var near: Dictionary = w.s.setts[e[1]] if t > 0.5 else w.s.setts[e[0]]
			var m := {"pos": at, "dir": dir, "side": side, "luck": r.randf(), "off": off, "node": null, "dead": false, "to": near.name, "far": (1.0 - t if t > 0.5 else t) * long, "seed": r.randi(), "edge": ei, "t": t}
			marks.append(m)
			if off > 10.0: _cells[Vector2i((at / 32.0).floor())] = at

func _quays() -> void: # wherever ships put in
	for q in Shore.harbours(f.world):
		var t: Dictionary = f.world.s.setts[q.sid]
		quays.append({"pos": q.pos, "dir": t.pos.direction_to(q.pos), "node": null, "sid": q.sid, "i": quays.size()})

func _build_quay(q: Dictionary) -> void:
	var land: Land = f.land
	var p: Vector2 = q.pos
	for i in 90: # from where the road ends to where the water begins
		if land.ground(p.x, p.y) < 0.25: break
		p += q.dir
	for i in 60:
		if land.ground(p.x, p.y) >= 0.25: break
		p -= q.dir
	var r := RandomNumberGenerator.new()
	r.seed = hash([f.world.s.seed, q.sid, "quay"])
	var yaw := atan2(q.dir.x, q.dir.y)
	var bs := Basis(Vector3.UP, yaw)
	var long := 14.0
	while long < 44.0 and land.ground(p.x + q.dir.x * long, p.y + q.dir.y * long) > -2.4: long += 2.0
	long += 8.0
	var o: Vector3 = f.at(p)
	o.y = 0.0
	var b := MB.new()
	Sites.quay(b, Vector3.ZERO, yaw, long, r)
	var col: Color = f.world.nation(f.world.s.setts[q.sid].owner).color
	Sites.ship(b, bs * Vector3(6.0, 0.0, long - 5.0), yaw + PI, Color(0.40, 0.27, 0.17), Color(0.88, 0.83, 0.70), col)
	if q.i % 2 == 0: Sites.ship(b, bs * Vector3(-9.5, 0.0, long + 16.0), yaw + 1.2, Color(0.30, 0.24, 0.20), Color(0.72, 0.36, 0.26), Color(0.90, 0.84, 0.68))
	for i in 3: Dressing.rowboat(b, bs * Vector3(-3.0 - i * 0.3, 0.05, 3.0 + i * 5.0), yaw + r.randf_range(-0.2, 0.2), [Color(0.55, 0.26, 0.20), Color(0.28, 0.42, 0.48), Color(0.62, 0.56, 0.42)][i])
	Dressing.rowboat(b, bs * Vector3(6.4, land.ground(p.x - q.dir.x * 5.0 + q.dir.y * 6.4, p.y - q.dir.y * 5.0 - q.dir.x * 6.4) + 0.1, -5.0), yaw + 1.9, Color(0.45, 0.36, 0.26))
	var side := bs * Vector3(26.0, 0, -13.0)
	var g := land.ground(p.x + side.x, p.y + side.z)
	if g > 0.3:
		Sites.lighthouse(b, Vector3(side.x, g, side.z))
		f.add_obstacle([o.x + side.x, o.z + side.z, 2.9, OWNER - 50000 - q.i])
		var l := OmniLight3D.new()
		l.position = Vector3(side.x, g + 16.4, side.z)
		l.light_color = Color(1, 0.8, 0.5)
		l.omni_range = 42
		l.light_energy = 1.6
		q["lamp"] = l
	var node := b.node()
	if q.has("lamp"): node.add_child(q.lamp)
	node.visibility_range_end = 900.0
	node.position = o
	f.outdoors.add_child(node)
	q.node = node
	q["shore"] = p
	q["long"] = long

func deck(p: Vector2) -> float: # the boards of a pier, if you are on one
	for q in quays:
		if q.node == null: continue
		var d: Vector2 = p - q.shore
		if absf(d.x) > 70.0 or absf(d.y) > 70.0: continue
		var on: float = d.dot(q.dir)
		if on > -9.4 and on < q.long and absf(d.cross(q.dir)) < 1.85: return 1.33
	return -INF

func covers(p: Vector2) -> bool: # so that no tree grows through a ruin
	var c := Vector2i((p / 32.0).floor())
	for j in range(-1, 2): for i in range(-1, 2):
		var q: Variant = _cells.get(c + Vector2i(i, j))
		if q != null and p.distance_squared_to(q) < 130.0: return true
	return false

func update(p: Vector2) -> void:
	for q in quays:
		var d: float = q.pos.distance_to(p)
		if q.node == null and d < 700.0:
			_build_quay(q)
			break
		elif q.node and d > 900.0:
			f.clear_obstacles(OWNER - 50000 - q.i)
			q.node.queue_free()
			q.node = null
			q.erase("lamp")
	var made := false
	for i in marks.size():
		var m: Dictionary = marks[i]
		var d: float = m.pos.distance_squared_to(p)
		if m.node and d > (REACH + 90.0) ** 2:
			f.clear_obstacles(OWNER - i)
			m.node.queue_free()
			m.node = null
		elif m.node == null and not m.dead and not made and d < REACH * REACH:
			made = true
			_build(i, m)

## What stands there, or "" for nothing: worked out without building it, so that somebody can describe the way to it.
func kind_of(m: Dictionary) -> String:
	if m.has("kind"): return m.kind
	m["kind"] = _settle(m)
	return m.kind
func _settle(m: Dictionary) -> String:
	var w: World = f.world
	var land: Land = f.land
	var at: Vector2 = m.pos
	var h := land.ground(at.x, at.y)
	var wide := 9.0 if m.off > 10.0 else 2.0
	if (h < 1.0 or not land.river_at(at, wide).is_empty()
		or w.s.setts.any(func(t): return t.pos.distance_to(at) < World.radius(t) + 48.0)
		or w.s.pois.any(func(q): return q.pos.distance_to(at) < 42.0) or w.s.posts.any(func(q): return q.pos.distance_to(at) < 26.0)
		or w.s.get("hamlets", []).any(func(q): return q.pos.distance_to(at) < 40.0)): return ""
	if maxf(absf(land.ground(at.x + 5, at.y) - h), absf(land.ground(at.x, at.y + 5) - h)) > (1.9 if m.off > 10.0 else 3.2): return ""
	var luck: float = m.luck
	var biome := land.biome(at.x, at.y, h)
	if m.off > 10.0:
		match biome:
			Land.Biome.MOOR: return "circle" if luck < 0.5 else "tower" if luck < 0.75 else "barrows"
			Land.Biome.HIGHLAND, Land.Biome.SNOW: return "tower" if luck < 0.4 else "bigcairn" if luck < 0.75 else "statue"
			Land.Biome.WOODLAND: return "stand" if luck < 0.34 else "cottage" if luck < 0.7 else "statue"
			Land.Biome.COAST: return "wreck"
			Land.Biome.MARSH: return "boardwalk" if luck < 0.6 else "circle"
		return "cottage" if luck < 0.22 else "wishtree" if luck < 0.42 else "tower" if luck < 0.60 else "statue" if luck < 0.76 else "fold"
	if luck < 0.34: return "milestone"
	if luck < 0.50: return "shrine"
	if luck < 0.68 and biome in [Land.Biome.MEADOW, Land.Biome.MOOR, Land.Biome.HIGHLAND]: return "fence" if biome == Land.Biome.MEADOW else "wall"
	if luck < 0.78: return "rest"
	if luck < 0.87: return "cart"
	return "cairn" if biome in [Land.Biome.HIGHLAND, Land.Biome.SNOW, Land.Biome.MOOR] else "milestone"

func _build(i: int, m: Dictionary) -> void:
	var land: Land = f.land
	var at: Vector2 = m.pos
	var h := land.ground(at.x, at.y)
	var kind := kind_of(m)
	if kind == "" or land.has_road(at.x, at.y):
		m.dead = true
		return
	var r := RandomNumberGenerator.new()
	r.seed = m.seed
	var b := MB.new()
	var o: Vector3 = f.at(at)
	var foot := func(q: Vector2) -> Vector3: return Vector3(q.x, land.ground(at.x + q.x, at.y + q.y) - h, q.y)
	var toward: Vector2 = -m.dir.orthogonal() * m.side # back to the road
	var yaw := atan2(toward.x, toward.y)
	var solid := func(q: Vector3, wide_: float) -> void: f.add_obstacle([o.x + q.x, o.z + q.z, wide_, OWNER - i])
	var node := Node3D.new()
	match kind:
		"circle": _circle(b, r, foot, solid)
		"tower": _tower(b, r, yaw, solid)
		"barrows": _barrows(b, r, foot)
		"bigcairn": _cairn(b, r, 1.7)
		"cairn": _cairn(b, r, 0.9)
		"statue": _statue(b, yaw, solid)
		"stand": _stand(b, r, yaw, solid)
		"cottage": _cottage(b, r, yaw, solid)
		"wreck": _wreck(b, r, yaw, solid)
		"boardwalk": _boardwalk(b, foot, toward)
		"wishtree": _wish_tree(node, b, r, solid)
		"fold": _fold(b, r, foot)
		"shrine": _shrine(b, yaw)
		"fence", "wall": _run(b, r, foot, m.dir, kind == "fence")
		"rest": _rest(b, r, yaw)
		"cart": _broken_cart(b, yaw)
		_: _milestone(node, b, yaw, m)
	if Strangers.boxed(m, kind): Strangers.box(b, Strangers.spot(m, kind), yaw, foot)
	var mesh := b.node()
	mesh.visibility_range_end = 420.0 if m.off > 10.0 else 170.0
	node.add_child(mesh)
	node.position = o
	f.outdoors.add_child(node)
	m.node = node

func _rock() -> StandardMaterial3D: return RegionalArt.material(RegionalArt.Surface.STONE)

func _milestone(node: Node3D, b: MB, yaw: float, m: Dictionary) -> void:
	var turn := Vector3(-0.05, yaw, 0.04)
	var bs := Basis(Vector3.UP, yaw)
	b.surface(_rock()).box(Vector3(0, 0.42, 0), Vector3(0.52, 1.1, 0.26), STONE.lightened(0.1), turn).cyl(bs * Vector3(0, 0.95, -0.12), 0.26, 0.26, 0.25, STONE.lightened(0.1), 10, Vector3(PI / 2, yaw, 0))
	var l := Label3D.new()
	l.text = "%s\n%d" % [m.to, maxi(roundi(m.far / 100.0), 1)]
	l.font_size = 34
	l.pixel_size = 0.0032
	l.outline_size = 0
	l.modulate = Color(0.17, 0.16, 0.14)
	l.double_sided = false
	l.position = bs * Vector3(0, 0.72, 0.15)
	l.rotation = Vector3(-0.05, yaw, 0)
	l.visibility_range_end = 22
	node.add_child(l)

func _shrine(b: MB, yaw: float) -> void: # a saint in a box, a light, and what people leave
	var bs := Basis(Vector3.UP, yaw)
	var turn := Vector3(0, yaw, 0)
	b.surface(_rock()).box(Vector3(0, 0.2, 0), Vector3(1.0, 0.7, 0.8), STONE, turn)
	b.box(Vector3(0, 1.0, 0), Vector3(0.18, 1.0, 0.18), Dressing.WOOD, turn)
	b.box(bs * Vector3(0, 1.85, -0.17), Vector3(0.72, 0.85, 0.06), Dressing.WOOD.darkened(0.1), turn)
	for x in [-1, 1]: b.box(bs * Vector3(x * 0.34, 1.85, 0), Vector3(0.06, 0.85, 0.40), Dressing.WOOD, turn)
	b.box(bs * Vector3(0, 1.45, 0), Vector3(0.78, 0.07, 0.46), Dressing.WOOD, turn)
	for x in [-1, 1]: b.box(bs * Vector3(x * 0.27, 2.42, 0), Vector3(0.72, 0.07, 0.66), Color(0.45, 0.25, 0.19), Vector3(0, yaw, -x * 0.62))
	b.cyl(bs * Vector3(0, 1.48, -0.03), 0.12, 0.07, 0.42, Color(0.80, 0.76, 0.66), 7).ball(bs * Vector3(0, 1.98, -0.03), 0.085, Color(0.82, 0.70, 0.56), 1.1, 6)
	for x in [-1, 1]:
		b.cyl(bs * Vector3(x * 0.22, 1.48, 0.08), 0.03, 0.03, 0.13, Color(0.90, 0.86, 0.74), 5)
		b.surface(Dressing.pane()).ball(bs * Vector3(x * 0.22, 1.66, 0.08), 0.035, Color(0.96, 0.70, 0.32), 1.5, 5)
	Dressing.flowerbox(b, bs * Vector3(0, 0.62, 0.28), yaw, 0.8, Yards.FLOWERS[0])

func _run(b: MB, r: RandomNumberGenerator, foot: Callable, dir: Vector2, wood: bool) -> void: # a length of fence, or of dry wall, along the road
	var last: Vector3 = foot.call(-dir * 15.0)
	for i in range(1, 11):
		var q: Vector3 = foot.call(dir * (i * 3.0 - 15.0))
		if wood:
			if r.randf() > 0.14: Dressing.fence(b, last, q)
		elif r.randf() > 0.12:
			var mid := (last + q) * 0.5
			var d := q - last
			var turn := Vector3(0, atan2(-d.z, d.x), atan2(d.y, Vector2(d.x, d.z).length()))
			b.surface(_rock()).box(mid + Vector3.UP * 0.32, Vector3(d.length() + 0.1, 1.0 + r.randf() * 0.16, 0.5), STONE, turn)
			for k in 4: b.box(last.lerp(q, k / 4.0 + 0.1) + Vector3.UP * 0.90, Vector3(0.30, 0.34, 0.46), STONE.darkened(r.randf() * 0.12), turn + Vector3(0, r.randf() * 0.3, 0.2))
		last = q

func _rest(b: MB, r: RandomNumberGenerator, yaw: float) -> void: # where carters stop for the night
	for i in 9: b.ball(Vector3(cos(i * 0.7), 0.05, sin(i * 0.7)) * 0.72, 0.17, STONE.darkened(r.randf() * 0.2), 0.7, 5)
	b.cyl(Vector3.ZERO, 0.6, 0.5, 0.05, Color(0.12, 0.11, 0.10), 9)
	for i in 3: b.cyl(Vector3(cos(i * 2.1) * 0.3, 0.06, sin(i * 2.1) * 0.3), 0.07, 0.05, 0.55, Color(0.16, 0.12, 0.09), 5, Vector3(0.9, -i * 2.1 - PI / 2, 0))
	for i in 2: b.cyl(Basis(Vector3.UP, yaw + i * 1.9) * Vector3(-0.9, 0.22, -1.5), 0.24, 0.22, 1.8, Dressing.WOOD.darkened(0.1), 7, Vector3(0, yaw + i * 1.9, -PI / 2))

func _broken_cart(b: MB, yaw: float) -> void:
	var bs := Basis(Vector3.UP, yaw + 0.7)
	b.box(Vector3(0, 0.42, 0), Vector3(1.3, 0.10, 2.1), Dressing.WOOD, Vector3(0.10, yaw + 0.7, 0.34))
	for k in [-1, 1]: b.box(bs * Vector3(k * 0.6, 0.62 - k * 0.2, 0), Vector3(0.07, 0.32, 2.1), Dressing.WOOD.darkened(0.12), Vector3(0.10, yaw + 0.7, 0.34))
	Dressing.wheel(b, bs * Vector3(-0.85, 0.5, 0), yaw + 0.7, 0.52)
	for i in 6: b.box(bs * Vector3(1.7 + sin(i * 1.05) * 0.4, 0.06, 0.6 + cos(i * 1.05) * 0.4), Vector3(0.10, 0.08, 0.5), Dressing.WOOD.darkened(0.2), Vector3(0, yaw + i * 1.05, 0))
	Dressing.barrel(b, bs * Vector3(0.6, 0, -1.9), 0.9)
	Dressing.sacks(b, bs * Vector3(-1.5, -0.08, 1.4), yaw)

func _cairn(b: MB, r: RandomNumberGenerator, s: float) -> void:
	for row in 6:
		var n := 6 - row
		for i in n: b.box(Vector3(cos(i * TAU / n + row) * (0.62 - row * 0.115), 0.14 + row * 0.26, sin(i * TAU / n + row) * (0.62 - row * 0.115)) * s, Vector3(0.62, 0.30, 0.50) * s * r.randf_range(0.8, 1.15), STONE.darkened(r.randf() * 0.16), Vector3(r.randf() * 0.2, r.randf() * TAU, r.randf() * 0.2))
	b.cyl(Vector3(0, 1.4 * s, 0), 0.04, 0.03, 1.5 * s, Dressing.WOOD, 4)
	Dressing.flag(b, Vector3(0, 2.8 * s, 0), Vector3(0.94, 0, 0.34), 0.9 * s, 0.42 * s, Color(0.74, 0.28, 0.20), Color(0.86, 0.80, 0.66), true)

func _circle(b: MB, r: RandomNumberGenerator, foot: Callable, solid: Callable) -> void:
	var n := r.randi_range(7, 11)
	var wide := r.randf_range(6.0, 8.5)
	var skip := r.randi() % n
	for i in n:
		var q: Vector3 = foot.call(Vector2.from_angle(i * TAU / n) * wide)
		var tall := r.randf_range(1.9, 3.3)
		var turn := Vector3(r.randf_range(-0.12, 0.12), -i * TAU / n + PI / 2, r.randf_range(-0.12, 0.12))
		if i == skip:
			b.box(q + Vector3.UP * 0.25, Vector3(1.0, 0.6, tall), STONE, turn)
			continue
		b.box(q + Vector3.UP * (tall * 0.5 - 0.25), Vector3(1.05, tall + 0.4, 0.6), STONE.darkened(r.randf() * 0.12), turn)
		for k in 3: b.ball(q + Basis(Vector3.UP, turn.y) * Vector3(r.randf_range(-0.4, 0.4), r.randf_range(0.1, tall * 0.5), 0.28 * (1 if k % 2 == 0 else -1)), r.randf_range(0.14, 0.30), MOSS, 0.8, 6)
		solid.call(q, 0.6)
	b.box(Vector3(0, 0.3, 0), Vector3(2.2, 0.7, 1.2), STONE, Vector3(0, r.randf() * PI, 0.03))
	solid.call(Vector3.ZERO, 0.9)

func _tower(b: MB, r: RandomNumberGenerator, yaw: float, solid: Callable) -> void: # a watchtower nobody has watched from for a long time
	var stone := b.surface(_rock())
	var n := 12
	for i in n:
		var a := i * TAU / n + yaw
		if i == 0: continue # the way in
		var tall := 2.0 + 4.6 * pow(absf(sin((i + r.randf() * 0.7) * PI / n)), 1.3) + r.randf() * 0.7
		var p := Vector3(sin(a), 0, cos(a)) * 3.3
		stone.box(p + Vector3.UP * (tall * 0.5 - 0.4), Vector3(1.86, tall + 0.8, 0.75), Color("#929181").darkened(r.randf() * 0.08), Vector3(0, a, 0))
		b.box(p + Vector3.UP * (tall + 0.05), Vector3(0.7, 0.45, 0.6), STONE, Vector3(0.1, a + 0.2, 0.1))
		solid.call(p, 0.85)
		if i % 3 == 0: Dressing.ivy(b, p * 1.12, a, 1.6, tall * 0.8, r)
	for i in 9:
		var a := r.randf() * TAU
		b.box(Vector3(cos(a), 0, sin(a)) * r.randf_range(4.4, 8.0) + Vector3.UP * 0.12, Vector3(0.8, 0.55, 0.6) * r.randf_range(0.5, 1.1), STONE.darkened(r.randf() * 0.15), Vector3(r.randf(), r.randf() * 3.0, r.randf()))

func _cottage(b: MB, r: RandomNumberGenerator, yaw: float, solid: Callable) -> void: # four walls and a hearth, and the wood coming in
	var bs := Basis(Vector3.UP, yaw)
	var stone := b.surface(_rock())
	for q in [[-2.4, 2.6, 1.9, 0.0], [2.2, 2.6, 2.2, 0.0], [0.0, -2.6, 6.6, 0.0], [-3.2, 0.0, 5.2, PI / 2], [3.2, 0.3, 4.4, PI / 2]]:
		var tall := r.randf_range(1.0, 2.5)
		var c := bs * Vector3(q[0], 0, q[1])
		stone.box(c + Vector3.UP * (tall * 0.5 - 0.3), Vector3(q[2], tall + 0.6, 0.5), Color("#a49c87"), Vector3(0, yaw + q[3], 0))
		for k in 3: b.box(c + Basis(Vector3.UP, yaw + q[3]) * Vector3((k - 1) * q[2] * 0.32, tall + 0.12, 0), Vector3(q[2] * 0.22, 0.4 * r.randf_range(0.5, 1.3), 0.46), STONE.lightened(0.05), Vector3(0, yaw + q[3], 0.1))
		for k in 3: solid.call(c + Basis(Vector3.UP, yaw + q[3]) * Vector3((k - 1) * q[2] * 0.33, 0, 0), minf(q[2] * 0.2, 0.7))
	stone.box(bs * Vector3(0, 1.6, -2.3), Vector3(1.6, 4.0, 0.9), Color("#8d8575"), Vector3(0, yaw, 0)).box(bs * Vector3(0, 0.55, -1.83), Vector3(0.9, 1.0, 0.05), Color(0.10, 0.09, 0.08), Vector3(0, yaw, 0))
	for i in 3: b.box(bs * Vector3(-1.2 + i * 1.1, 0.75, 0.2), Vector3(0.16, 0.16, 4.2), Color(0.25, 0.19, 0.14), Vector3(0.32, yaw + 0.2 * (i - 1), 0))
	Dressing.ivy(b, bs * Vector3(-3.46, 0, 0), yaw - PI / 2, 3.0, 2.0, r)

func _statue(b: MB, yaw: float, solid: Callable) -> void: # somebody who mattered
	var bs := Basis(Vector3.UP, yaw)
	var turn := Vector3(0, yaw, 0)
	var c := Color(0.62, 0.62, 0.58)
	b.surface(_rock()).box(Vector3(0, 0.3, 0), Vector3(2.6, 1.0, 2.6), STONE, turn).box(Vector3(0, 1.35, 0), Vector3(1.6, 1.3, 1.6), STONE.lightened(0.06), turn)
	b.box(Vector3(0, 2.05, 0), Vector3(1.85, 0.16, 1.85), STONE.lightened(0.1), turn)
	b.cyl(Vector3(0, 2.1, 0), 0.62, 0.34, 1.7, c.darkened(0.06), 9)
	b.box(Vector3(0, 4.05, 0), Vector3(0.92, 0.85, 0.5), c, turn).ball(Vector3(0, 4.82, 0), 0.27, c, 1.15, 7)
	b.cyl(Vector3(0, 4.92, 0), 0.30, 0.16, 0.22, c.darkened(0.1), 7)
	for x in [-1, 1]: b.box(bs * Vector3(x * 0.42, 3.72, 0.24), Vector3(0.22, 0.95, 0.24), c, Vector3(-0.55, yaw, x * 0.32))
	b.box(bs * Vector3(0, 3.0, 0.52), Vector3(0.13, 2.0, 0.07), c.darkened(0.12), turn).box(bs * Vector3(0, 3.75, 0.52), Vector3(0.62, 0.11, 0.10), c.darkened(0.12), turn)
	for q in [Vector3(0.5, 2.14, 0.4), Vector3(-0.6, 0.82, 0.9), Vector3(0.9, 0.82, -0.7)]: b.ball(bs * q, 0.3, MOSS, 0.3, 6)
	solid.call(Vector3.ZERO, 1.5)

func _barrows(b: MB, r: RandomNumberGenerator, foot: Callable) -> void:
	for i in 3:
		var q: Vector3 = foot.call(Vector2.from_angle(i * 2.3) * 5.5)
		b.ball(q - Vector3.UP * 0.4, 2.4 + r.randf() * 0.8, Color(0.36, 0.42, 0.25), 0.55, 9)
		b.box(q + Vector3(0, 0.6, 2.3), Vector3(0.8, 1.7, 0.3), STONE, Vector3(0.1, 0, 0.06))

func _stand(b: MB, r: RandomNumberGenerator, yaw: float, solid: Callable) -> void: # where a hunter sits
	var bs := Basis(Vector3.UP, yaw)
	for x in [-1, 1]: for z in [-1, 1]:
		b.cyl(bs * Vector3(x * 1.1, -0.2, z * 1.1), 0.12, 0.09, 5.6, Dressing.WOOD, 6)
		solid.call(bs * Vector3(x * 1.1, 0, z * 1.1), 0.18)
	b.box(Vector3(0, 3.5, 0), Vector3(2.5, 0.12, 2.5), Dressing.WOOD.lightened(0.05), Vector3(0, yaw, 0))
	for q in [[0.0, 1.2, 2.5, 0.0], [1.2, 0.0, 2.5, PI / 2], [-1.2, 0.0, 2.5, PI / 2]]: b.box(bs * Vector3(q[0], 4.1, q[1]), Vector3(q[2], 0.7, 0.06), Dressing.WOOD.lightened(0.12), Vector3(0, yaw + q[3], 0))
	for x in [-1, 1]: b.box(bs * Vector3(x * 0.75, 5.75, 0), Vector3(1.8, 0.10, 3.0), Color(0.44, 0.38, 0.25), Vector3(0, yaw, -x * 0.5))
	for i in 9: b.box(bs * Vector3(0, 0.3 + i * 0.4, -1.32 - (9 - i) * 0.05), Vector3(0.6, 0.06, 0.06), Dressing.WOOD.lightened(0.15), Vector3(0, yaw, 0))
	Dressing.woodpile(b, bs * Vector3(2.8, 0, 0.6), yaw + r.randf(), 1.8)

func _wish_tree(node: Node3D, b: MB, r: RandomNumberGenerator, solid: Callable) -> void: # tie a ribbon, ask for something
	Yards.tree(node, Vector3.ZERO, "oak", r.randi() % 3, 1.5)
	solid.call(Vector3.ZERO, 0.9)
	for i in 14:
		var a := i * 2.4
		var p := Vector3(cos(a) * (1.7 + i % 3 * 0.8), 4.5 + (i % 4) * 0.32, sin(a) * (1.7 + i % 3 * 0.8))
		Dressing.hanging(b, p, p + Vector3(0.13, 0, 0.05), r.randf_range(0.6, 1.1), Yards.FLOWERS[i % 5])
	for i in 12: b.ball(Vector3(cos(i * 0.52), 0.05, sin(i * 0.52)) * 2.9, 0.26, STONE.lightened(0.12), 0.7, 5)
	b.box(Vector3(0, 0.42, 3.6), Vector3(1.9, 0.10, 0.45), Dressing.WOOD.lightened(0.1)).box(Vector3(-0.7, 0.18, 3.6), Vector3(0.12, 0.46, 0.4), Dressing.WOOD).box(Vector3(0.7, 0.18, 3.6), Vector3(0.12, 0.46, 0.4), Dressing.WOOD)

func _fold(b: MB, r: RandomNumberGenerator, foot: Callable) -> void: # a shepherd's pen
	var n := 14
	for i in n:
		if i == 3: continue
		Dressing.fence(b, foot.call(Vector2.from_angle(i * TAU / n) * 7.0), foot.call(Vector2.from_angle((i + 1) * TAU / n) * 7.0))
	Dressing.hay(b, foot.call(Vector2(2.5, 2.0)), 0.8)
	Dressing.trough(b, foot.call(Vector2(-2.5, 1.0)), r.randf() * 3.0)

func _wreck(b: MB, r: RandomNumberGenerator, yaw: float, solid: Callable) -> void: # ribs of a ship that did not get home
	var bs := Basis(Vector3.UP, yaw)
	b.box(Vector3(0, 0.1, 0), Vector3(0.4, 0.5, 13.0), Color(0.33, 0.28, 0.23), Vector3(0.03, yaw, 0.2))
	for i in 9:
		var z := (i - 4) * 1.35
		var tall := (1.0 - pow(absf(i - 4) / 5.2, 2.0)) * 3.0 * r.randf_range(0.55, 1.05)
		for x in [-1, 1]:
			if r.randf() < 0.16: continue
			var a := bs * Vector3(x * 0.3, 0.15, z)
			var m := bs * Vector3(x * 1.7, 0.55, z)
			Flora.limb(b, a, m, 0.15, 0.13, Color(0.38, 0.33, 0.27), 5)
			Flora.limb(b, m, bs * Vector3(x * 2.1, 0.55 + tall, z), 0.13, 0.07, Color(0.42, 0.37, 0.31), 5)
	for i in 3: b.box(bs * Vector3(1.95, 0.8 + i * 0.36, -1.0 + i * 0.4), Vector3(0.08, 0.30, 5.6 - i), Color(0.40, 0.34, 0.27), Vector3(0, yaw, 0.08))
	for k in [-1, 0, 1]: solid.call(bs * Vector3(0, 0, k * 3.4), 1.3)

func _boardwalk(b: MB, foot: Callable, toward: Vector2) -> void: # planks out to a heron-catcher's hide
	for i in 26:
		var q: Vector3 = foot.call(toward * (i * 0.75 - 2.0))
		b.box(q + Vector3.UP * 0.34, Vector3(1.4, 0.08, 0.62), Dressing.WOOD.lightened(0.06 * (i % 3)), Vector3(0, atan2(toward.x, toward.y), 0.02 * (i % 3 - 1)))
		if i % 5 == 0: for x in [-1, 1]: b.cyl(q + Vector3(toward.y, 0, -toward.x) * x * 0.7 - Vector3.UP * 0.4, 0.07, 0.06, 1.2, Dressing.WOOD, 5)
	b.cyl(Vector3(-toward.x, 0, -toward.y) * 3.2, 1.5, 0.25, 2.4, Color(0.60, 0.53, 0.33), 8)
