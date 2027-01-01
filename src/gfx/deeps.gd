class_name Deeps extends RefCounted
## What a dungeon looks like: a barrow of dressed stone, a cavern, or the cellars of a fallen keep. Dungeon decides where the rooms are.
const HIGH := 5.0
const BONE := Color(0.80, 0.76, 0.64)
const IRON := Color(0.17, 0.17, 0.19)

static var _glow := {}
static func glowing(col: Color, k := 1.6) -> StandardMaterial3D:
	var key := [col, k]
	if not _glow.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = k
		_glow[key] = m
	return _glow[key]

static var _beam: ShaderMaterial
static func beam() -> ShaderMaterial: # daylight falling through a hole; strongest at the top (kept in alpha)
	if _beam == null:
		var sh := Shader.new()
		sh.code = "shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
void fragment() {
	float edge = abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a * edge * edge;
}"
		_beam = ShaderMaterial.new()
		_beam.shader = sh
	return _beam

static func shaft(parent: Node3D, at: Vector3, r0: float, r1: float, h: float, col: Color) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 18
	for i in n:
		var a := [TAU * i / n, TAU * (i + 1) / n]
		var f := a.map(func(x): return Vector3(cos(x), 0, sin(x)))
		for q in [[0, 0], [1, 0], [0, 1], [1, 0], [1, 1], [0, 1]]:
			st.set_normal(f[q[0]])
			st.set_color(Color(col.r, col.g, col.b, 0.0 if q[1] == 0 else 0.22))
			st.add_vertex(f[q[0]] * (r0 if q[1] == 0 else r1) + Vector3.UP * h * q[1])
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = beam()
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position = at
	parent.add_child(m)

static func skull(b: MB, p: Vector3, yaw: float, s := 1.0) -> void:
	if Parts.add(b, "delve", Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), p), {"bone": BONE, "pupil": Color(0.05, 0.04, 0.04)}, "skull"): return
	var bs := Basis(Vector3.UP, yaw)
	b.ball(p + Vector3.UP * 0.13 * s, 0.13 * s, BONE, 0.95, 7)
	b.box(p + bs * Vector3(0, 0.05, 0.10) * s, Vector3(0.14, 0.09, 0.09) * s, BONE.darkened(0.08), Vector3(0, yaw, 0))
	for x in [-1, 1]: b.box(p + bs * Vector3(x * 0.052, 0.135, 0.112) * s, Vector3(0.05, 0.05, 0.03) * s, Color(0.05, 0.04, 0.04), Vector3(0, yaw, 0))

static func bones(b: MB, p: Vector3, r: RandomNumberGenerator, n := 5) -> void:
	for i in n:
		var q := p + Vector3(r.randf_range(-0.6, 0.6), 0.05, r.randf_range(-0.6, 0.6))
		var ang := r.randf() * TAU
		var d := Vector3.RIGHT.rotated(Vector3.UP, ang) * 0.27
		var col := BONE.darkened(r.randf() * 0.2)
		if Parts.add(b, "delve", Transform3D(Basis(Vector3.UP, ang), q), {"bone": col}, "bone"): continue
		Flora.limb(b, q - d, q + d, 0.030, 0.026, col, 4)
		for e in [-1, 1]: b.ball(q + d * e, 0.045, BONE, 0.9, 4)
	skull(b, p + Vector3(r.randf_range(-0.3, 0.3), 0, r.randf_range(-0.3, 0.3)), r.randf() * TAU)

static func candles(b: MB, p: Vector3, r: RandomNumberGenerator, n := 5) -> void:
	for i in n:
		var q := p + Vector3(r.randf_range(-0.3, 0.3), 0, r.randf_range(-0.22, 0.22))
		var h := r.randf_range(0.10, 0.34)
		b.cyl(q, 0.045, 0.038, h, Color(0.86, 0.80, 0.66), 6)
		b.surface(glowing(Color(1.0, 0.66, 0.24), 3.0)).cyl(q + Vector3.UP * h, 0.022, 0.0, 0.09, Color.WHITE, 5)

static func web(b: MB, p: Vector3, u: Vector3, w: Vector3, r: RandomNumberGenerator) -> void: # across a corner, between two directions
	var line := Color(0.62, 0.63, 0.65)
	var arms := []
	for i in 6: arms.append(p + u.slerp(w, i / 5.0) * r.randf_range(1.3, 2.1))
	for a in arms: Flora.limb(b, p, a, 0.008, 0.005, line, 3)
	for k in [0.3, 0.55, 0.8]: for i in 5: Flora.limb(b, p.lerp(arms[i], k) , p.lerp(arms[i + 1], k) , 0.005, 0.005, line, 3)

static func crystals(b: MB, p: Vector3, col: Color, r: RandomNumberGenerator, s := 1.0, up := 1.0) -> void:
	var g := b.surface(glowing(col.lerp(Color.WHITE, 0.15), 0.9))
	for i in 6:
		var d := Vector3(r.randf_range(-0.7, 0.7), up, r.randf_range(-0.7, 0.7)).normalized()
		var h := r.randf_range(0.4, 1.3) * s
		var foot := p + Vector3(d.x, 0, d.z) * 0.24 * s
		Flora.limb(g, foot, foot + d * h, 0.13 * s, 0.09 * s, Color.WHITE, 5)
		Flora.limb(g, foot + d * h, foot + d * h * 1.25, 0.09 * s, 0.0, Color.WHITE, 5)

static func toadstools(b: MB, p: Vector3, col: Color, r: RandomNumberGenerator) -> void:
	for i in 7:
		var q := p + Vector3(r.randf_range(-0.8, 0.8), 0, r.randf_range(-0.6, 0.6))
		var h := r.randf_range(0.14, 0.62)
		b.cyl(q, h * 0.13, h * 0.09, h, Color(0.66, 0.68, 0.62), 5)
		b.surface(glowing(col, 1.0)).cyl(q + Vector3.UP * h * 0.86, h * 0.5, h * 0.09, h * 0.36, Color.WHITE, 8)

static func basket(b: MB, p: Vector3) -> void: # an iron fire basket on a chain; p is where the fire is
	var whole := p.y + 1.0 <= HIGH and Parts.add(b, "delve", Transform3D(Basis.IDENTITY, p), {"iron": IRON}, "fire_basket") # the bowl and the rods, if they end where the part does
	if not whole:
		for i in 4: Flora.limb(b, p + Vector3(cos(i * PI / 2), 0, sin(i * PI / 2)) * 0.42 + Vector3.UP * 0.1, Vector3(p.x, minf(p.y + 1.0, HIGH), p.z), 0.018, 0.018, IRON, 3)
		b.cyl(p - Vector3.UP * 0.24, 0.24, 0.44, 0.36, IRON.lightened(0.05), 8)
	b.cyl(Vector3(p.x, p.y + 0.9, p.z), 0.03, 0.03, maxf(HIGH - p.y - 0.9, 0.1), IRON, 4)
	b.surface(glowing(Color(1.0, 0.36, 0.08), 1.4)).cyl(p + Vector3.UP * 0.06, 0.38, 0.30, 0.08, Color.WHITE, 8)

static func sconce(b: MB, p: Vector3, out: Vector3) -> Vector3: # a torch on a wall. Returns where its flame is
	var top := p + out * 0.34 + Vector3.UP * 0.42
	var z := out.normalized() # the part faces +z, which is out from the wall
	var x := Vector3.UP.cross(z).normalized()
	if not Parts.add(b, "delve", Transform3D(Basis(x, z.cross(x), z), p), {"iron": IRON, "wood": Dressing.WOOD, "ink": Color(0.12, 0.09, 0.07)}, "sconce"):
		b.box(p + out * 0.05, Vector3(0.14, 0.4, 0.14), IRON)
		Flora.limb(b, p + out * 0.08 - Vector3.UP * 0.12, top, 0.04, 0.065, Dressing.WOOD, 6)
		b.cyl(top - Vector3.UP * 0.06, 0.09, 0.10, 0.12, Color(0.12, 0.09, 0.07), 6)
	return top + Vector3.UP * 0.05

static func coffin(b: MB, stone: MB, p: Vector3, yaw: float, col: Color, r: RandomNumberGenerator) -> void: # along its wall
	var bs := Basis(Vector3.UP, yaw)
	var turn := Vector3(0, yaw, 0)
	stone.box(p + Vector3.UP * 0.12, Vector3(2.5, 0.24, 1.15), col.darkened(0.1), turn)
	stone.box(p + Vector3.UP * 0.5, Vector3(2.25, 0.62, 0.92), col, turn)
	var ajar := r.randf() < 0.4
	if ajar:
		b.box(p + Vector3.UP * 0.82, Vector3(1.95, 0.03, 0.64), Color(0.03, 0.03, 0.03), turn)
		bones(b, p + bs * Vector3(0.55, 0.80, 0), r, 2)
	stone.box(p + bs * Vector3(-0.5 if ajar else 0.0, 0.92, 0.22 if ajar else 0.0), Vector3(2.4, 0.2, 1.06), col.lightened(0.06), turn + Vector3(0.12 if ajar else 0.0, 0.3 if ajar else 0.0, 0))
	if not ajar: # whoever it is, asleep in stone
		b.box(p + bs * Vector3(0.1, 1.08, 0), Vector3(1.5, 0.2, 0.42), col.lightened(0.10), turn)
		b.ball(p + bs * Vector3(-0.86, 1.12, 0), 0.17, col.lightened(0.12), 0.9, 7)
		b.box(p + bs * Vector3(0.1, 1.20, 0), Vector3(1.1, 0.05, 0.09), Color(0.42, 0.44, 0.46), turn)

static func niche(b: MB, p: Vector3, yaw: float, col: Color, r: RandomNumberGenerator) -> void: # p on the face of the wall, at the floor
	var bs := Basis(Vector3.UP, yaw)
	var turn := Vector3(0, yaw, 0)
	for y in [0.75, 1.75]:
		b.box(p + bs * Vector3(0, y + 0.32, 0.01), Vector3(1.9, 0.74, 0.03), Color(0.03, 0.03, 0.035), turn)
		b.box(p + bs * Vector3(0, y - 0.08, 0.09), Vector3(2.1, 0.11, 0.24), col.lightened(0.05), turn)
		for i in 4: if r.randf() < 0.75: skull(b, p + bs * Vector3(-0.66 + i * 0.44, y - 0.02, 0.09), yaw + r.randf_range(-0.4, 0.4), 0.9)

static func urns(b: MB, p: Vector3, col: Color, r: RandomNumberGenerator) -> void:
	for i in 3:
		var q := p + Vector3(cos(i * 2.1), 0, sin(i * 2.1)) * 0.36
		var s := r.randf_range(0.7, 1.15)
		var c: Color = [Color(0.55, 0.32, 0.21), Color(0.42, 0.38, 0.33), col.lerp(Color(0.5, 0.42, 0.34), 0.6)][i]
		if Parts.add(b, "delve", Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * s), q), {"glaze": c, "ink": Color(0.08, 0.06, 0.05)}, "urn"): continue
		b.cyl(q, 0.13 * s, 0.25 * s, 0.30 * s, c, 9).cyl(q + Vector3.UP * 0.30 * s, 0.25 * s, 0.11 * s, 0.22 * s, c, 9).cyl(q + Vector3.UP * 0.52 * s, 0.11 * s, 0.15 * s, 0.09 * s, c.darkened(0.1), 9)

static func warden(b: MB, stone: MB, p: Vector3, yaw: float, col: Color, eyes: Color) -> void: # a hooded figure leaning on a sword
	var bs := Basis(Vector3.UP, yaw)
	var turn := Vector3(0, yaw, 0)
	stone.box(p + Vector3.UP * 0.2, Vector3(1.2, 0.4, 1.0), col.darkened(0.1), turn)
	if not Parts.add(b, "delve", Transform3D(bs, p), {"stone": col, "ink": Color(0.04, 0.04, 0.05)}, "warden"):
		b.cyl(p + Vector3.UP * 0.4, 0.46, 0.30, 1.5, col, 9).cyl(p + Vector3.UP * 1.9, 0.42, 0.20, 0.36, col, 9)
		b.ball(p + Vector3.UP * 2.42, 0.26, col.darkened(0.05), 1.2, 8)
		b.box(p + bs * Vector3(0, 2.42, 0.18), Vector3(0.26, 0.30, 0.14), Color(0.04, 0.04, 0.05), turn)
		for x in [-1, 1]: Flora.limb(b, p + bs * Vector3(x * 0.40, 2.0, 0), p + bs * Vector3(x * 0.05, 1.45, 0.45), 0.12, 0.09, col, 6)
		b.box(p + bs * Vector3(0, 0.95, 0.48), Vector3(0.14, 1.1, 0.05), col.lightened(0.12), turn)
		b.box(p + bs * Vector3(0, 1.50, 0.48), Vector3(0.46, 0.09, 0.08), col.lightened(0.12), turn)
	for x in [-1, 1]: # the eyes are light, and stay in code
		b.surface(glowing(eyes, 2.0)).box(p + bs * Vector3(x * 0.06, 2.46, 0.26), Vector3(0.045, 0.03, 0.02), Color.WHITE, turn)

static func rubble(stone: MB, p: Vector3, col: Color, r: RandomNumberGenerator, n := 6) -> void:
	for i in n:
		var s := r.randf_range(0.18, 0.55)
		stone.box(p + Vector3(r.randf_range(-0.8, 0.8), s * 0.3, r.randf_range(-0.6, 0.6)), Vector3(s * 1.4, s, s), col.darkened(r.randf() * 0.15), Vector3(r.randf_range(-0.4, 0.4), r.randf() * 3.0, r.randf_range(-0.4, 0.4)))

static func bed(b: MB, p: Vector3, yaw: float, col: Color) -> void: # a bandit's
	if Parts.add(b, "delve", Transform3D(Basis(Vector3.UP, yaw), p), {"cord": Color(0.47, 0.38, 0.26), "linen": Color(0.72, 0.66, 0.54), "dye": col}, "bandit_bed"): return
	var bs := Basis(Vector3.UP, yaw)
	b.box(p + Vector3.UP * 0.07, Vector3(1.9, 0.12, 0.8), Color(0.47, 0.38, 0.26), Vector3(0, yaw, 0))
	b.box(p + bs * Vector3(0.2, 0.15, 0), Vector3(1.4, 0.08, 0.84), col, Vector3(0, yaw, 0.02))
	b.box(p + bs * Vector3(-0.76, 0.18, 0), Vector3(0.34, 0.14, 0.6), Color(0.72, 0.66, 0.54), Vector3(0, yaw, 0))

## Everything you see. d: the Dungeon. Returns nothing; adds itself, its fires and its lights to d.
static func draw(d: Node3D, rooms: Array, air: Object) -> void:
	var T: float = d.T
	var N: int = d.N
	var kind: String = d.q.kind
	var cave := kind == "cave"
	var r := RandomNumberGenerator.new()
	r.seed = hash([d.q.seed, "looks"])
	var theme: Color = DB.COLORS[d.q.theme]
	var noise := FastNoiseLite.new()
	noise.seed = d.q.seed
	noise.frequency = 0.23
	var b := MB.new()
	var plants := b.surface(Flora.material())
	var stone := b.surface(RegionalArt.material(RegionalArt.Surface.STONE, false), 2.4)
	var wall := b.surface(RegionalArt.material(RegionalArt.Surface.ROCK if cave else RegionalArt.Surface.STONE, false), 3.0)
	var ground := b.surface(RegionalArt.material(RegionalArt.Surface.DIRT if cave else RegionalArt.Surface.PAVER, false), 2.4)
	var tint: Color = {"barrow": Color(0.60, 0.62, 0.68), "cave": Color(0.62, 0.55, 0.48), "ruin": Color(0.70, 0.66, 0.56)}[kind]
	var room_of := {}
	for i in rooms.size():
		for z in range(rooms[i].position.y, rooms[i].end.y): for x in range(rooms[i].position.x, rooms[i].end.x): room_of[Vector2i(x, z)] = i
	var skin := func(p: Vector3) -> Vector3: # the same for every face that shares the point, so nothing gapes
		if not cave: return p
		var k := 0.62 * clampf(p.y / 0.8, 0.25, 1.0)
		var q := p + Vector3(noise.get_noise_3dv(p * 4.0), 0, noise.get_noise_3dv(p * 4.0 + Vector3(90, 0, 40))) * k
		if p.y > HIGH - 0.1: q.y += noise.get_noise_2d(p.x * 2.0, p.z * 2.0) * 1.7
		return q
	var quad := func(m: MB, a: Vector3, c: Vector3, e: Vector3, g: Vector3, behind: Vector3, col: Color) -> void:
		m.tri(a, c, e, behind, col)
		m.tri(c, g, e, behind, col)
	var fires := []
	var holes := {}
	if kind == "ruin": for i in range(1, rooms.size()): if r.randf() < 0.6: holes[rooms[i].get_center() + Vector2i(r.randi_range(-1, 0), r.randi_range(-1, 0))] = i
	var fine := 4 if cave else 1
	for z in N: for x in N:
		if not d.is_open(x, z): continue
		var here := Vector2i(x, z)
		var c: Vector3 = d._c(x, z)
		var dim := 0.09 * noise.get_noise_2d(x * 9.0, z * 9.0)
		var o := c - Vector3(T, 0, T) * 0.5
		quad.call(ground, o, o + Vector3(T, 0, 0), o + Vector3(0, 0, T), o + Vector3(T, 0, T), c - Vector3.UP * 5.0, tint.darkened(0.12 + dim))
		var up := HIGH * Vector3.UP
		if holes.has(here): # the roof has fallen in, and it is day up there
			b.surface(glowing(Color(0.70, 0.83, 0.96), 1.0)).box(c + up + Vector3.UP * 1.3, Vector3(T, 0.1, T), Color.WHITE)
			for s in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]: stone.box(c + up + s * (T * 0.5 + 0.2) + Vector3.UP * 0.6, Vector3(0.4 if s.x else T + 0.8, 1.5, 0.4 if s.z else T + 0.8), tint)
			shaft(d, c, 2.5, 1.5, HIGH + 1.0, Color(0.62, 0.72, 0.80))
			rubble(stone, c + Vector3(-1.1, 0, 0.9), tint, r, 7)
			for i in 9: Flora.blade(plants, c + Vector3(r.randf_range(-1.6, 1.6), 0, r.randf_range(-1.6, 1.6)), Vector2.from_angle(r.randf() * TAU), r.randf_range(0.25, 0.6), 0.05, Flora.of(Color(0.24, 0.36, 0.16), Flora.NEEDLE), Flora.of(Color(0.50, 0.62, 0.28), Flora.NEEDLE))
			d.lamp(c + Vector3(0, 3.0, 0), Color(0.74, 0.86, 1.0), 9.0, 2.0, false)
		else:
			for i in fine: for j in fine:
				var st := T / fine
				var a := o + up + Vector3(i, 0, j) * st
				quad.call(wall, skin.call(a), skin.call(a + Vector3(st, 0, 0)), skin.call(a + Vector3(0, 0, st)), skin.call(a + Vector3(st, 0, st)), a + Vector3.UP * 9.0, tint.darkened(0.45 + dim))
		var shut := 0
		for dir in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if d.is_open(x + dir.x, z + dir.y): continue
			shut += 1
			var out := Vector3(dir.x, 0, dir.y) # into the rock
			var along := Vector3(-dir.y, 0, dir.x)
			var mid: Vector3 = c + out * T * 0.5
			for i in fine: for j in (5 if cave else 1):
				var st := T / fine
				var sh := HIGH / (5 if cave else 1)
				var a: Vector3 = mid + along * (i * st - T * 0.5) + Vector3.UP * j * sh
				quad.call(wall, skin.call(a), skin.call(a + along * st), skin.call(a + Vector3.UP * sh), skin.call(a + along * st + Vector3.UP * sh), mid + out * 30.0 + Vector3.UP * 2.0, tint.lightened(0.06).darkened(maxf(0.0, dim) + (0.05 * (j % 2) if cave else 0.0)))
			if not cave: # a plinth and a string course
				stone.box(mid - out * 0.08 + Vector3.UP * 0.22, Vector3(0.22 if dir.x else T, 0.44, 0.22 if dir.y else T), tint.darkened(0.2))
				stone.box(mid - out * 0.06 + Vector3.UP * 3.55, Vector3(0.18 if dir.x else T, 0.22, 0.18 if dir.y else T), tint.lightened(0.05))
			_furnish(d, b, stone, plants, kind, room_of.get(here, -1), rooms, here, mid, out, along, tint, theme, r, fires)
		if room_of.has(here): continue
		if shut >= 2 and not cave and (x + z) % 2 == 0: # ribs that carry a passage
			var ns: bool = d.is_open(x, z - 1) or d.is_open(x, z + 1)
			var across := Vector3.RIGHT if ns else Vector3.BACK
			for s in [-1, 1]: stone.box(c + across * s * 1.82 + Vector3.UP * HIGH * 0.5, Vector3(0.36 if ns else 0.6, HIGH, 0.6 if ns else 0.36), tint.lightened(0.04))
			stone.box(c + Vector3.UP * (HIGH - 0.35), Vector3(T if ns else 0.6, 0.7, 0.6 if ns else T), tint.lightened(0.02))
			for s in [-1, 1]: stone.box(c + across * s * 1.35 + Vector3.UP * (HIGH - 0.95), Vector3(0.9 if ns else 0.55, 0.45, 0.55 if ns else 0.9), tint, Vector3(0 if ns else -s * 0.7, 0, s * 0.7 if ns else 0))
	for i in rooms.size():
		var rc: Rect2i = rooms[i]
		var c: Vector3 = d._c(rc.get_center().x, rc.get_center().y)
		var last := i == rooms.size() - 1
		_room_feature(d, b, stone, c, d.plan.roles[i])
		var glow: Color = theme if last else Color(1, 0.62, 0.32)
		if cave and not last and i % 2 == 1: glow = Color(0.35, 0.85, 0.72)
		d.lamp(c + Vector3(0, 3.3, 0), glow, 17.0, 3.8 if last else 3.4, true)
		if i == 0 or holes.has(rc.get_center()): pass
		elif last or cave and i % 2 == 1: crystals(b, c + Vector3.UP * (HIGH + 0.35), glow, r, 1.5, -1.0)
		else:
			basket(b, c + Vector3(0, 3.4, 0))
			fires.append([c + Vector3(0, 3.45, 0), 0.8])
		if not cave: for px in [rc.position.x, rc.end.x - 1]: for pz in [rc.position.y, rc.end.y - 1]: # a column in each corner
			var p: Vector3 = d._c(px, pz) + Vector3(-1.55 if px == rc.position.x else 1.55, 0, -1.55 if pz == rc.position.y else 1.55)
			if d.is_open(px + (-1 if px == rc.position.x else 1), pz) or d.is_open(px, pz + (-1 if pz == rc.position.y else 1)): continue
			var tall := HIGH if kind == "barrow" or r.randf() < 0.7 else r.randf_range(1.0, 2.6)
			stone.cyl(p, 0.36, 0.31, tall, tint.lightened(0.06), 10)
			stone.box(p + Vector3.UP * 0.16, Vector3(0.88, 0.32, 0.88), tint)
			if tall == HIGH: stone.box(p + Vector3.UP * (HIGH - 0.2), Vector3(0.92, 0.4, 0.92), tint)
			d.props.append([p.x, p.z, 0.4])
		if last: # something to stand before
			for k in 8: b.surface(glowing(theme, 0.8)).box(c + Vector3(cos(k * TAU / 8) * 2.5, 0.015, sin(k * TAU / 8) * 2.5), Vector3(0.10, 0.02, 0.55), Color.WHITE, Vector3(0, -k * TAU / 8 + 0.5, 0))
			ground.cyl(c - Vector3.UP * 0.04, 3.1, 3.1, 0.05, tint.lightened(0.05), 20)
	# the way out: a rope, a hole and the day
	var e: Vector3 = d.entry
	ground.cyl(e - Vector3.UP * 0.02, 1.7, 1.6, 0.06, tint.lightened(0.15), 14)
	for i in 9: stone.box(e + Vector3(cos(i * TAU / 9), 0.04, sin(i * TAU / 9)) * 1.75, Vector3(0.36, 0.14, 0.9), tint.lightened(0.05), Vector3(0, -i * TAU / 9, 0))
	shaft(d, e, 1.8, 1.0, HIGH, Color(0.75, 0.84, 0.92))
	b.surface(glowing(Color(0.78, 0.88, 0.97), 1.2)).cyl(e + Vector3.UP * (HIGH - 0.12), 0.95, 0.95, 0.06, Color.WHITE, 14)
	b.cyl(e + Vector3(0.45, 0, 0), 0.022, 0.022, HIGH, Color(0.66, 0.56, 0.38), 5)
	for i in 6: b.ball(e + Vector3(0.45, 0.5 + i * 0.75, 0), 0.05, Color(0.60, 0.50, 0.33), 1.0, 5)
	d.lamp(e + Vector3(0, 2.6, 0), Color(0.80, 0.90, 1.0), 7.0, 1.5, false)
	d.add_child(b.node())
	for q in fires: air.flame(d, q[0], q[1], false)

static func _room_feature(d: Node3D, b: MB, stone: MB, c: Vector3, role: String) -> void:
	var beam_color := Color("#715747")
	match role:
		"cart_bay":
			var cart := c + Vector3(2.8, 0, -2.6)
			Dressing.cart(b, cart, -PI / 2, 0)
			Dressing.wheel(b, cart + Vector3(1.2, 0.56, 1.5), -0.24, 0.56)
			d.props.append([cart.x, cart.z, 1.05])
		"workings":
			var axis: Vector2i = d.plan.rooms[2].get_center() - d.plan.rooms[1].get_center()
			var turn := atan2(axis.x, axis.y)
			var frame := Basis(Vector3.UP, turn)
			var rot := Vector3(0, turn, 0)
			var timber := b.surface(RegionalArt.material(RegionalArt.Surface.TIMBER, false))
			for i in [-3, 0, 3]:
				var p := c + frame * Vector3(0, 0, i)
				timber.box(p + Vector3.UP * 4.2, Vector3(5.3, 0.32, 0.32), beam_color, rot)
				for sign_ in [-1, 1]:
					var foot := p + frame * Vector3(sign_ * 2.6, 0, 0)
					timber.box(foot + Vector3.UP * 2.1, Vector3(0.32, 4.2, 0.32), beam_color, rot)
					d.props.append([foot.x, foot.z, 0.22])
			for i in range(-5, 6):
				timber.box(c + frame * Vector3(0, 0.035, i), Vector3(2.25, 0.07, 0.26), beam_color, rot)
			for sign_ in [-1, 1]:
				b.box(c + frame * Vector3(sign_ * 0.7, 0.07, 0), Vector3(0.08, 0.09, 11.0), IRON, rot)
		"pool":
			var pool := c + Vector3(2.8, 0, -2.4)
			stone.cyl(pool - Vector3.UP * 0.07, 2.55, 2.50, 0.11, Color("#3d4e49"), 13)
			var water := b.surface(glowing(Color("#336b70"), 0.54))
			water.cyl(pool, 2.24, 2.20, 0.025, Color("#98b3b0"), 13)
			for i in 5:
				water.box(pool + Vector3(0.42 * i - 1.0, 0.032, sin(i * 2.3)), Vector3(0.58, 0.003, 0.017), Color("#9ac8c6"))
			d.lamp(pool + Vector3.UP * 2.0, Color("#508d9a"), 7.8, 2.3, false)

static func _furnish(d: Node3D, b: MB, stone: MB, plants: MB, kind: String, room: int, rooms: Array, here: Vector2i, mid: Vector3, out: Vector3, along: Vector3, tint: Color, theme: Color, r: RandomNumberGenerator, fires: Array) -> void:
	var yaw := atan2(-out.x, -out.z) # facing into the room
	var p := mid - out * 0.75
	if room < 0: # a passage: only what you can squeeze by
		if r.randf() < 0.14: fires.append([sconce(b, mid + Vector3.UP * 1.9, -out), 0.42])
		elif kind == "cave" and r.randf() < 0.3: toadstools(b, mid - out * 0.6, theme.lerp(Color(0.35, 0.85, 0.72), 0.6), r)
		elif r.randf() < 0.2: bones(b, mid - out * 0.8, r, 3)
		return
	var rc: Rect2i = rooms[room]
	if here == rc.position: # there has always been a torch here
		fires.append([sconce(b, mid + Vector3.UP * 1.9, -out), 0.42])
		return
	if here == rc.end - Vector2i.ONE or room == 0 and r.randf() < 0.2: return # a chest may stand here
	var corner := here.x in [rc.position.x, rc.end.x - 1] and here.y in [rc.position.y, rc.end.y - 1]
	var roll := r.randf()
	match kind:
		"barrow":
			if corner: urns(b, p + along * 0.3 - out * 0.4, theme, r)
			elif roll < 0.28:
				coffin(b, stone, mid - out * 0.85, yaw, tint, r)
				for s in [-0.7, 0.7]: d.props.append([(p + along * s).x, (p + along * s).z, 0.62])
			elif roll < 0.60: niche(b, mid, yaw, tint, r)
			elif roll < 0.74:
				warden(b, stone, p, yaw, tint.darkened(0.12), theme)
				d.props.append([p.x, p.z, 0.6])
			elif roll < 0.88: candles(b, p, r, 7)
			else: Dressing.hanging(b, mid - out * 0.12 - along * 0.7 + Vector3.UP * 3.4, mid - out * 0.12 + along * 0.7 + Vector3.UP * 3.4, 2.2, theme.darkened(0.35), tint.lightened(0.1))
		"cave":
			if corner: web(b, mid - along * 1.7 - out * 0.15 + Vector3.UP * 3.5, (-out + Vector3.DOWN * 0.4).normalized(), (along + Vector3.DOWN * 0.3).normalized(), r)
			if roll < 0.40:
				for i in r.randi_range(2, 5):
					var q := p + along * r.randf_range(-1.4, 1.4) + out * r.randf_range(-0.1, 0.4)
					var h := r.randf_range(0.5, 2.4)
					Flora.limb(b, q - Vector3.UP * 0.1, q + Vector3(r.randf_range(-0.1, 0.1), h, r.randf_range(-0.1, 0.1)), 0.13 + h * 0.10, 0.0, tint.darkened(0.28), 7)
					Flora.limb(b, Vector3(q.x, HIGH + 0.7, q.z), Vector3(q.x, HIGH - h * 0.6, q.z), 0.10 + h * 0.09, 0.0, tint.darkened(0.36), 7)
			elif roll < 0.62: toadstools(b, p, theme.lerp(Color(0.35, 0.85, 0.72), 0.6), r)
			elif roll < 0.76: crystals(b, mid - out * 0.35, theme, r, 0.9)
			elif roll < 0.92: for i in 3: Flora.clump(b, p + along * (i - 1) * 0.9 + out * 0.2, Vector3.ONE * r.randf_range(0.3, 0.7), tint.darkened(0.45), tint.darkened(0.15), r, false, 0.2)
			else: # somebody the spiders had
				Flora.clump(b, p + Vector3.UP * 0.5, Vector3(0.36, 0.95, 0.34), Color(0.62, 0.62, 0.60), Color(0.80, 0.80, 0.77), r, true, 0.08)
				bones(b, p - out * 0.6, r, 3)
		"ruin":
			if corner: rubble(stone, p - out * 0.2, tint, r)
			elif roll < 0.16: bed(b, mid - out * 0.6, yaw, Color(0.40, 0.17, 0.14) if r.randf() < 0.5 else Color(0.24, 0.30, 0.36))
			elif roll < 0.34:
				Dressing.crate(b, p, yaw + 0.2, 0.75)
				Dressing.barrel(b, p + along * 0.95, 0.9)
				d.props.append([p.x, p.z, 0.5])
			elif roll < 0.48: Sites.spears(b, p, yaw)
			elif roll < 0.66:
				Dressing.hanging(b, mid - out * 0.12 - along * 0.8 + Vector3.UP * 3.4, mid - out * 0.12 + along * 0.8 + Vector3.UP * 3.4, r.randf_range(1.4, 2.4), theme.darkened(0.3), Color(0.70, 0.62, 0.45))
			elif roll < 0.82: Dressing.ivy(b, mid - out * 0.04, yaw, 3.0, 3.6, r)
			elif roll < 0.92: Dressing.sacks(b, p, yaw)
			else: candles(b, p, r, 5)
