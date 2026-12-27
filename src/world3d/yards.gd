class_name Yards extends RefCounted
## What people keep round their houses, in towns and hamlets alike. All of it is dressing: none of it blocks the way, except the trees.
const FLOWERS := [Color(0.84, 0.30, 0.27), Color(0.93, 0.72, 0.28), Color(0.78, 0.52, 0.78), Color(0.94, 0.91, 0.84), Color(0.44, 0.52, 0.84)]

## One house: p its foot, s its size, rot the way its door faces. `free` answers whether a spot (in the mesh's space) has room for something so wide.
static func house(b: MB, p: Vector3, s: Vector3, rot: float, style: int, r: RandomNumberGenerator, free: Callable, rich := 0) -> void:
	var bs := Basis(Vector3.UP, rot)
	var luck := r.randf()
	var side := -1.0 if r.randf() < 0.5 else 1.0
	if style == RegionalArt.Style.LOWLAND and r.randf() < 0.55: chimney(b, p, s, rot)
	if r.randf() < 0.34 + rich * 0.12: # flowers under the windows
		for sx in [-1, 1]: Dressing.flowerbox(b, p + bs * Vector3(sx * s.x * 0.27, s.y * 0.62 - 0.58, s.z / 2 + 0.24), rot, 1.05, FLOWERS[r.randi() % FLOWERS.size()])
	if r.randf() < 0.22: Dressing.ivy(b, p + bs * Vector3(side * (s.x / 2 + 0.03), 0, r.randf_range(-0.2, 0.2) * s.z), rot + side * PI / 2, s.z * 0.55, s.y * r.randf_range(0.6, 0.95), r)
	var corner := p + bs * Vector3(side * (s.x / 2 - 0.35), 0, s.z / 2 + 0.5)
	if luck < 0.24: Dressing.barrel(b, corner, r.randf_range(0.85, 1.1), r.randf() < 0.6)
	elif luck < 0.40:
		Dressing.crate(b, corner, rot + 0.3, 0.6, [Color.TRANSPARENT, Color(0.76, 0.22, 0.15), Color(0.82, 0.60, 0.22)][r.randi() % 3])
		if luck < 0.32: Dressing.crate(b, corner + bs * Vector3(-side * 0.72, 0, 0.05), rot - 0.2, 0.5)
	elif luck < 0.50: Dressing.sacks(b, corner, rot)
	elif luck < 0.62: b.box(p + bs * Vector3(side * s.x * 0.27, 0.42, s.z / 2 + 0.55), Vector3(1.5, 0.09, 0.42), Dressing.WOOD.lightened(0.1), Vector3(0, rot, 0)).box(p + bs * Vector3(side * s.x * 0.27, 0.2, s.z / 2 + 0.55), Vector3(1.1, 0.4, 0.1), Dressing.WOOD, Vector3(0, rot, 0))
	if r.randf() < 0.42: Dressing.woodpile(b, p + bs * Vector3(-side * (s.x / 2 + 0.55), 0, -0.2), rot + PI / 2, minf(s.z * 0.55, 2.6))
	var back := p + bs * Vector3(0, 0, -s.z / 2 - 2.5)
	if free.call(back, 3.0):
		match r.randi() % 6:
			0, 1: Dressing.garden(b, back, rot + PI, minf(s.x + 0.6, 5.6), 3.6, r)
			2: Dressing.washing(b, back + bs * Vector3(-2.4, 0, 0), back + bs * Vector3(2.4, 0, 0.3), r)
			3: Dressing.hives(b, back + bs * Vector3(0, 0, 0.9), rot + PI)
			4: Dressing.cart(b, back, rot + PI / 2 + 0.3, r.randi() % 3)

static func chimney(b: MB, p: Vector3, s: Vector3, rot: float) -> Vector3: # returns its mouth
	var bs := Basis(Vector3.UP, rot)
	var at := p + bs * Vector3(s.x * 0.26, s.y + s.x * 0.24, -s.z * 0.24)
	var brick := b.surface(RegionalArt.material(RegionalArt.Surface.STONE))
	brick.box(at, Vector3(0.62, s.x * 0.34 + 0.3, 0.62), Color(0.56, 0.44, 0.37), Vector3(0, rot, 0))
	brick.box(at + Vector3.UP * (s.x * 0.17 + 0.16), Vector3(0.78, 0.14, 0.78), Color(0.45, 0.36, 0.31), Vector3(0, rot, 0))
	return mouth(p, s, rot)
static func mouth(p: Vector3, s: Vector3, rot: float) -> Vector3:
	if RegionalArt.abroad: return p + Vector3.UP * (s.y + 0.6)
	return p + Basis(Vector3.UP, rot) * Vector3(s.x * 0.27, s.y + s.x * 0.44, -s.z * 0.25)

## A post with an arm for every road out of here. to: [[name, direction in the mesh's space, distance in m], ...]
static func signpost(parent: Node3D, b: MB, p: Vector3, to: Array) -> void:
	b.cyl(p - Vector3.UP * 0.3, 0.09, 0.07, 3.3, Dressing.WOOD, 6)
	for i in 4: b.ball(p + Vector3(cos(i * 1.6) * 0.22, 0.05, sin(i * 1.6) * 0.22), 0.17, Color(0.52, 0.51, 0.47), 0.7, 5)
	for i in to.size():
		var d: Vector3 = to[i][1]
		var yaw := atan2(-d.z, d.x)
		var bs := Basis(Vector3.UP, yaw)
		var at := p + Vector3.UP * (2.72 - i * 0.36)
		var text := "%s  %d" % [to[i][0], maxi(roundi(to[i][2] / 100.0), 1)]
		var w := 0.36 + text.length() * 0.095
		b.box(at + bs * Vector3(w * 0.5, 0, 0), Vector3(w, 0.27, 0.05), Dressing.WOOD.lightened(0.18), Vector3(0, yaw, 0))
		b.box(at + bs * Vector3(w, 0, 0), Vector3(0.19, 0.19, 0.048), Dressing.WOOD.lightened(0.18), Vector3(0, yaw, PI / 4))
		for k in [0, PI]:
			var l := Label3D.new()
			l.text = text
			l.font_size = 40
			l.pixel_size = 0.0045
			l.outline_size = 0
			l.modulate = Color(0.16, 0.10, 0.06)
			l.double_sided = false
			l.position = at + bs * Vector3(w * 0.5, 0, 0.03 if k == 0 else -0.03)
			l.rotation.y = yaw + k
			l.visibility_range_end = 30
			parent.add_child(l)

static func tree(parent: Node3D, p: Vector3, kind: String, variant: int, size: float) -> void:
	var n := MeshInstance3D.new()
	n.mesh = Flora.mesh(kind, variant)
	n.position = p
	n.rotation.y = variant * 1.9
	n.scale = Vector3.ONE * size
	parent.add_child(n)

## Everything about a town that is not a building. Called last, when all else has its place.
static func town(t: Town, size: int, rad: float, ring: float, col: Color, mark: Color) -> void:
	var b: MB = t._b
	var r := RandomNumberGenerator.new()
	r.seed = hash([G.world.s.seed, t.t.id, "yards"])
	var spots := []        # what is taken, as [x, z, how wide]
	for h in t.houses: spots.append([h[0].x, h[0].z, maxf(h[1].x, h[1].z) * 0.62])
	for s in t.services: spots.append([s.pos.x - t._org.x, s.pos.z - t._org.z, 6.0])
	for w in t.held: spots.append([w.x, w.y, 3.2])
	var free := func(p: Vector3, wide: float) -> bool:
		var q := Vector2(p.x, p.z)
		if q.length() > rad - 3.5 - wide * 0.5 or q.length() < ring - 1.0: return false
		for g in 4:
			var gd := Vector2.from_angle(g * PI / 2 + t.t.id)
			if q.dot(gd) > 0.0 and absf(q.cross(gd)) < 3.6 + wide * 0.5: return false
		if t.f.land.has_road(t.t.pos.x + q.x, t.t.pos.y + q.y): return false
		for k in 5: if t.worn.has(Vector2i((q + (Vector2.from_angle(k * PI / 2) * wide * 0.7 if k < 4 else Vector2.ZERO)).floor())): return false
		return not spots.any(func(o): return Vector2(o[0], o[1]).distance_to(q) < o[2] + wide)
	for h in t.houses:
		house(b, h[0], h[1], h[2], t.style, r, free, size)
		spots.append([h[0].x, h[0].z, maxf(h[1].x, h[1].z) * 0.62])
	var hearths := 0
	for i in t.houses.size():
		if hearths >= [5, 8, 12][size]: break
		if i % 3 != 0: continue
		var h: Array = t.houses[i]
		if t.style == RegionalArt.Style.LOWLAND: chimney(b, h[0], h[1], h[2])
		t.f.ambience.smoke(t, mouth(h[0], h[1], h[2]) + Vector3.UP * 0.3)
		hearths += 1
	var highland: bool = t.style == RegionalArt.Style.HIGHLAND
	var placed := 0
	for i in 160: # trees where there is room for one
		if placed >= [7, 14, 26][size]: break
		var q := Vector2.from_angle(r.randf() * TAU) * r.randf_range(ring, rad - 5.0)
		var p := Vector3(q.x, 0, q.y)
		if not free.call(p, 2.4): continue
		tree(t, p, ["cypress", "palm", "olive"][r.randi() % 3] if RegionalArt.abroad else ["birch", "pine", "birch"][r.randi() % 3] if highland else ["oak", "birch", "oak"][r.randi() % 3], r.randi() % 3, r.randf_range(0.55, 0.85))
		t.f.add_obstacle([t._org.x + p.x, t._org.z + p.z, 0.35, t.t.id])
		spots.append([p.x, p.z, 1.6])
		placed += 1
	for i in [2, 4, 6][size]: # and what stands about in the lanes
		var q := Vector2.from_angle(r.randf() * TAU) * r.randf_range(ring, rad - 6.0)
		var p := Vector3(q.x, 0, q.y)
		if not free.call(p, 1.8): continue
		match i % 4:
			0: Dressing.cart(b, p, r.randf() * TAU, i % 3)
			1: Dressing.hay(b, p, 0.62)
			2: Dressing.trough(b, p, r.randf() * TAU)
			3: for k in 3: Dressing.barrel(b, p + Vector3(cos(k * 2.1), 0, sin(k * 2.1)) * 0.42, 1.0, k > 0)
		spots.append([p.x, p.z, 1.8])
	for h in range(0, t.gates.size()): # flags over the gates, and a post that says where the road goes
		var g: Vector3 = t.gates[h] - t._org
		var out := Vector3(g.x, 0, g.z).normalized()
		var across := out.cross(Vector3.UP)
		var top: float = (3.4 if size == 1 else 6.5) + 4.4
		for k in [-1, 1]:
			var at: Vector3 = Vector3(g.x, 0, g.z) + across * k * (TAU * rad / t.wall_n * 0.5 + 0.6)
			b.cyl(at + Vector3.UP * (top - 0.6), 0.05, 0.04, 2.6, Dressing.WOOD, 5)
			Dressing.flag(b, at + Vector3.UP * (top + 1.9), Vector3(0.94, 0, 0.34), 1.9, 1.0, col, mark, true)
	_signs(t, b, rad)
	_beyond(t, b, r, rad, size)

static func _signs(t: Town, b: MB, rad: float) -> void:
	var land: Land = t.f.land
	var w: World = G.world
	var ways := []
	for e in w.s.edges: if t.t.id in e:
		var o: Dictionary = w.s.setts[e[1] if e[0] == t.t.id else e[0]]
		ways.append([o.name, t.t.pos.direction_to(o.pos), t.t.pos.distance_to(o.pos)])
	if ways.is_empty(): return
	var d: Vector2 = ways[0][1]
	if t.t.type > 0: # by the gate the road goes to
		var best := d
		for g in 4:
			var gd := Vector2.from_angle(g * PI / 2 + t.t.id)
			if g == 0 or gd.dot(d) > best.dot(d): best = gd
		d = best
	var q := d * (rad + 9.0) + d.orthogonal() * 4.6
	for i in 6: # beside the road, not on it
		if not land.has_road(t.t.pos.x + q.x, t.t.pos.y + q.y, 1): break
		q += d.orthogonal() * 1.6
	var p := Vector3(q.x, land.ground(t.t.pos.x + q.x, t.t.pos.y + q.y) - t._org.y, q.y)
	signpost(t, b, p, ways.slice(0, 5).map(func(x): return [x[0], Vector3(x[1].x, 0, x[1].y), x[2]]))

## A windmill on the rise, ricks and a scarecrow by the fields, a boat on the pond.
static func _beyond(t: Town, b: MB, r: RandomNumberGenerator, rad: float, size: int) -> void:
	var land: Land = t.f.land
	for i in t.fields.size():
		var c: Vector3 = t.fields[i].c - t._org
		var d := Vector3(c.x, 0, c.z).normalized()
		if i % 2 == 0: Dressing.scarecrow(b, c + d * 0.3, atan2(-d.x, -d.z))
		else:
			var h := c + d.cross(Vector3.UP) * 10.6
			h.y = land.ground(t._org.x + t.f.origin.x + h.x, t._org.z + t.f.origin.y + h.z) - t._org.y
			Dressing.hay(b, h, 0.9)
	for q in t.ponds:
		var c: Vector3 = q.c - t._org
		Dressing.rowboat(b, c + Vector3(1.6, 0.03, 1.2), r.randf() * TAU, Color(0.36, 0.42, 0.40))
	if t.style == RegionalArt.Style.HIGHLAND and size == 0: return
	for i in 14: # high ground within sight, clear of roads, water and fields
		var d := Vector2.from_angle(t.t.id * 1.3 + i * 2.4)
		var q := d * (rad + 27.0 + (i % 3) * 5.0)
		var at: Vector2 = t.t.pos + q
		var h := land.ground(at.x, at.y)
		if h < 1.5 or not land.river_at(at, 9.0).is_empty(): continue
		var low := h
		var clear := true
		for k in 8:
			var e := at + Vector2.from_angle(k * TAU / 8) * 6.0
			if land.has_road(e.x, e.y, 1): clear = false
			low = minf(low, land.ground(e.x, e.y))
		if not clear or h - low > 1.6 or t.fields.any(func(x): return Vector2(x.c.x - t._org.x, x.c.z - t._org.z).distance_to(q) < 17.0): continue
		var sails := Dressing.mill(b, Vector3(q.x, low - t._org.y, q.y), r.randf() * TAU, RegionalArt.WALLS[t.style])
		t.add_child(sails)
		t.sails = sails
		t.f.add_obstacle([t._org.x + q.x, t._org.z + q.y, 2.9, t.t.id])
		return

## The beasts of the place, while there are people about.
static func beasts(t: Town) -> void:
	var c: Critters = t.f.critters
	c.drop(t.t.id)
	var size: int = t.t.type
	var r := RandomNumberGenerator.new()
	r.seed = hash([G.world.s.seed, t.t.id, "beasts"])
	for i in mini([2, 3, 4][size], t.homes.size()):
		var home: Vector2 = t.f.flat(t.homes[r.randi() % t.homes.size()])
		for k in 4: c.add("hen", home + Vector2.from_angle(k * 1.7) * 1.4, t.t.id)
	for i in [1, 3, 5][size]: if not t.homes.is_empty(): c.add("cat" if i % 2 == 0 else "dog", t.f.flat(t.homes[r.randi() % t.homes.size()]), t.t.id)
	var turn := r.randf() * TAU
	var flocks := 0
	for i in 12: # what grazes outside
		if flocks >= [1, 2, 3][size]: break
		var at: Vector2 = t.t.pos + Vector2.from_angle(turn + i * 2.4) * (World.radius(t.t) + 30.0)
		var h: float = t.f.land.ground(at.x, at.y)
		if h < 1.5 or t.f.land.has_road(at.x, at.y, 1) or t.paved(at - t.f.origin) or not t.f.land.river_at(at, 8.0).is_empty(): continue
		var kind: String = ["sheep", "cow", "goat"][(t.t.id + flocks) % 3]
		for k in [7, 4, 5][(t.t.id + flocks) % 3]: c.add(kind, at + Vector2.from_angle(k * 2.4) * (1.5 + k * 1.1), t.t.id)
		flocks += 1
