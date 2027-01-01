class_name Dressing extends RefCounted
## The small things that show somebody lives here. Every piece is drawn into the mesh it stands beside; none of them is in anybody's way.
static var _pane: StandardMaterial3D
static var _cloth: ShaderMaterial
const WOOD := Color(0.42, 0.30, 0.19)
const LINEN := [Color(0.88, 0.85, 0.76), Color(0.60, 0.68, 0.74), Color(0.74, 0.50, 0.42), Color(0.80, 0.72, 0.50), Color(0.55, 0.62, 0.48)]

static func pane() -> StandardMaterial3D: # window glass, lit from inside once it is dark
	if _pane == null:
		_pane = StandardMaterial3D.new()
		_pane.vertex_color_use_as_albedo = true
		_pane.vertex_color_is_srgb = true
		_pane.roughness = 0.25
		_pane.emission_enabled = true
		_pane.emission = Color(1.0, 0.63, 0.27)
		_pane.emission_energy_multiplier = 0.0
	return _pane

static func glow(k: float) -> void:
	pane().emission_energy_multiplier = k
	pool().albedo_color = Color(1.0, 0.62, 0.30) * clampf(k / 2.3, 0.0, 1.0) * 0.85

static var _pool: StandardMaterial3D
static func pool() -> StandardMaterial3D: # the light a lamp lays on the ground, without the cost of a light
	if _pool == null:
		var ramp := Gradient.new()
		ramp.set_color(0, Color.WHITE)
		ramp.set_color(1, Color.BLACK)
		ramp.add_point(0.35, Color(0.42, 0.42, 0.42))
		var tex := GradientTexture2D.new()
		tex.gradient = ramp
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(0.5, 0.0)
		tex.width = 64
		tex.height = 64
		_pool = StandardMaterial3D.new()
		_pool.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_pool.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_pool.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_pool.albedo_texture = tex
		_pool.texture_repeat = false
		_pool.albedo_color = Color.BLACK
	return _pool

static func shine(b: MB, p: Vector3, r: float) -> void:
	var m := b.surface(pool())
	var q := [Vector3(-r, 0, -r), Vector3(r, 0, -r), Vector3(-r, 0, r), Vector3(r, 0, r)]
	var uv := [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]
	for t in [[0, 1, 2], [1, 3, 2]]: m.tri(p + q[t[0]], p + q[t[1]], p + q[t[2]], p + Vector3.DOWN * 9.0, Color.WHITE, PackedVector2Array([uv[t[0]], uv[t[1]], uv[t[2]]]))

static func brazier(b: MB, p: Vector3, s := 1.0) -> void: # coals that are seen once it is dark
	if not Parts.add(b, "yard", Transform3D(Basis().scaled(Vector3.ONE * s), p), {"iron": Color("#352f2c")}, "brazier"):
		for i in 3: Models._rod(b, p + Vector3(cos(i * 2.1) * 0.34, 0, sin(i * 2.1) * 0.34) * s, p + Vector3(cos(i * 2.1) * 0.2, 1.0, sin(i * 2.1) * 0.2) * s, 0.026 * s, 0.026 * s, Color("#352f2c"), 4)
		b.cyl(p + Vector3.UP * 0.92 * s, 0.20 * s, 0.36 * s, 0.30 * s, Color("#352f2c"), 8)
	for i in 6: b.surface(pane()).ball(p + Vector3(cos(i * 2.4) * 0.17, 1.24 + 0.05 * (i % 2), sin(i * 2.4) * 0.17) * s, 0.12 * s, Color("#c8541c"), 0.8, 5)
	shine(b, p + Vector3.UP * 0.11, 5.0 * s)

static func cloth() -> ShaderMaterial: # how far a point is from what holds it is kept in the alpha of its colour
	if _cloth == null:
		_cloth = ShaderMaterial.new()
		_cloth.shader = Shader.new()
		_cloth.shader.code = """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform float wind = 0.55;
varying vec4 dye;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float a = COLOR.a;
	float t = TIME * (2.6 + wind * 2.4) + w.x * 0.31 + w.z * 0.23;
	float wave = sin(t - a * 5.5) * 0.17 + sin(t * 1.7 - a * 9.0 + VERTEX.y * 2.0) * 0.06;
	VERTEX += NORMAL * wave * a * (0.35 + wind * 0.8);
	VERTEX.y -= a * a * 0.16 * (1.2 - min(wind, 1.0));
	dye = COLOR;
}
void fragment() {
	ALBEDO = pow(dye.rgb, vec3(2.2)) * (FRONT_FACING ? 1.0 : 0.88);
	BACKLIGHT = ALBEDO * 0.35;
	ROUGHNESS = 1.0;
}
"""
	return _cloth

## A flag flying from a pole: `top` is where its upper corner is tied, `out` the way it streams. With `fork` it ends in two tails.
static func flag(b: MB, top: Vector3, out: Vector3, w: float, h: float, col: Color, mark: Color, fork := false) -> void:
	var m := b.surface(cloth())
	var across := 8
	var down := 6
	var n := out.cross(Vector3.UP).normalized()
	for i in across: for j in down:
		var c := col.darkened(0.12) if j == 0 or j == down - 1 else col
		if i in [2, 3, 4] and j in [2, 3] or i == 3 and j in [1, 4]: c = mark
		if fork and i >= across - 2 and j in [2, 3] and (i == across - 1 or false): continue
		var p := func(u: int, v: int) -> Vector3: return top + out * (w * u / across) - Vector3.UP * (h * v / down)
		var from: Vector3 = p.call(i, j) - n * 9.0
		var quad := [[i, j], [i + 1, j], [i, j + 1], [i + 1, j + 1]]
		for t in [[0, 1, 2], [1, 3, 2]]:
			var at: Array = t.map(func(k): return p.call(quad[k][0], quad[k][1]))
			var start := m.v.size()
			m.tri(at[0], at[1], at[2], from, c)
			for k in 3: # alpha by how far along it hangs
				var q: Vector3 = m.v[start + k]
				m.c[start + k] = Color(c.r, c.g, c.b, clampf((q - top).dot(out) / w, 0.0, 1.0))

## Cloth hung from a beam or a line, stirring at its foot.
static func hanging(b: MB, a: Vector3, z: Vector3, h: float, col: Color, mark := Color.TRANSPARENT) -> void:
	var m := b.surface(cloth())
	var side := z - a
	var n := side.cross(Vector3.UP).normalized()
	for i in 4: for j in 5:
		var c := mark if mark.a > 0.0 and i in [1, 2] and j in [1, 2] else col.darkened(0.05 * (i % 2))
		var p := func(u: int, v: int) -> Vector3: return a + side * (u / 4.0) - Vector3.UP * (h * v / 5.0)
		for t in [[[i, j], [i + 1, j], [i, j + 1]], [[i + 1, j], [i + 1, j + 1], [i, j + 1]]]:
			var at: Array = t.map(func(k): return p.call(k[0], k[1]))
			var start := m.v.size()
			m.tri(at[0], at[1], at[2], a - n * 9.0, c)
			for k in 3: m.c[start + k] = Color(c.r, c.g, c.b, clampf((a.y - m.v[start + k].y) / h, 0.0, 1.0) * 0.55)

# ---------------------------------------------------------------- by the wall and in the yard. p: its foot; yaw: the way it faces
static func barrel(b: MB, p: Vector3, s := 1.0, lid := true) -> void:
	if Parts.put(b, "barrel", p, fposmod(p.x * 7.3 + p.z * 3.1, TAU), s): # turned as it happened to be set down
		if not lid: b.cyl(p + Vector3.UP * 0.766 * s, 0.243 * s, 0.243 * s, 0.012 * s, Color(0.20, 0.33, 0.38), 12)
		return
	b.cyl(p, 0.27 * s, 0.33 * s, 0.42 * s, WOOD.lightened(0.05), 9).cyl(p + Vector3.UP * 0.42 * s, 0.33 * s, 0.27 * s, 0.40 * s, WOOD.lightened(0.08), 9)
	for y in [0.10, 0.70]: b.cyl(p + Vector3.UP * y * s, 0.305 * s, 0.305 * s, 0.05 * s, Color(0.23, 0.22, 0.22), 9)
	if not lid: b.cyl(p + Vector3.UP * 0.80 * s, 0.24 * s, 0.24 * s, 0.03 * s, Color(0.20, 0.33, 0.38), 9)

static func crate(b: MB, p: Vector3, yaw: float, s := 0.62, full := Color.TRANSPARENT) -> void:
	var turn := Vector3(0, yaw, 0)
	var bs := Basis(Vector3.UP, yaw)
	if not Parts.put(b, "crate", p, yaw, s):
		b.box(p + Vector3.UP * s * 0.45, Vector3(s, s * 0.9, s), WOOD.lightened(0.14), turn)
		for k in [-1, 1]:
			b.box(p + bs * Vector3(k * s * 0.42, s * 0.45, 0), Vector3(s * 0.12, s * 0.94, s * 1.05), WOOD, turn)
	if full.a > 0.0: for i in 5: b.ball(p + bs * Vector3(cos(i * 2.4) * s * 0.24, s * 0.93, sin(i * 2.4) * s * 0.24), s * 0.17, full.lightened((i % 3) * 0.08), 0.9, 5)

static func sacks(b: MB, p: Vector3, yaw: float) -> void:
	var bs := Basis(Vector3.UP, yaw)
	for q in [Vector3(-0.32, 0.24, 0), Vector3(0.32, 0.24, 0.05), Vector3(0.0, 0.62, 0.03)]:
		if Parts.put(b, "sack", p + bs * (q - Vector3(0, 0.25, 0)), yaw + q.x * 7.0 + q.y * 3.0, 0.96, {"sack": Color(0.70, 0.61, 0.44).darkened(q.x * 0.12)}): continue
		b.ball(p + bs * q, 0.36, Color(0.70, 0.61, 0.44).darkened(q.x * 0.12), 0.72, 7)
		b.cyl(p + bs * (q + Vector3(0.0, 0.18, 0.0)), 0.10, 0.05, 0.17, Color(0.62, 0.52, 0.36), 5)

static func woodpile(b: MB, p: Vector3, yaw: float, wide := 2.0) -> void:
	if Parts.add(b, "outdoor", Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(wide / 2.0, 1.0, 1.0)), p), {}, "woodpile"): return
	var bs := Basis(Vector3.UP, yaw)
	for row in 4:
		var n := int(wide / 0.27) - row % 2
		for i in n:
			var x := (i - (n - 1) * 0.5) * 0.27
			var at := p + bs * Vector3(x, 0.13 + row * 0.235, -0.36)
			b.cyl(at, 0.13, 0.13, 0.72, WOOD.darkened(0.1 + 0.07 * ((i * 3 + row) % 3)), 6, Vector3(PI / 2, yaw, 0))
			b.cyl(at + bs * Vector3(0, 0, 0.72), 0.115, 0.115, 0.015, Color(0.72, 0.57, 0.38).darkened(0.06 * ((i + row) % 3)), 6, Vector3(PI / 2, yaw, 0))
	for k in [-1, 1]: b.box(p + bs * Vector3(k * (wide * 0.5 + 0.06), 0.55, 0), Vector3(0.09, 1.15, 0.6), WOOD, Vector3(0, yaw, 0))

static func hay(b: MB, p: Vector3, s := 1.0) -> void:
	if Parts.add(b, "outdoor", Transform3D(Basis.from_scale(Vector3.ONE * s), p), {}, "hay"): return
	var c := Color(0.78, 0.66, 0.34)
	b.cyl(p - Vector3.UP * 0.1, 1.25 * s, 1.45 * s, 0.9 * s, c.darkened(0.12), 10).cyl(p + Vector3.UP * 0.8 * s, 1.45 * s, 0.95 * s, 0.85 * s, c, 10).cyl(p + Vector3.UP * 1.65 * s, 0.95 * s, 0.12, 0.75 * s, c.lightened(0.08), 10)
	b.cyl(p + Vector3.UP * 2.2 * s, 0.05, 0.04, 0.6 * s, WOOD, 4)

static func cart(b: MB, p: Vector3, yaw: float, load := 0) -> void:
	var bs := Basis(Vector3.UP, yaw)
	var turn := Vector3(0, yaw, 0)
	if not Parts.add(b, "outdoor", Transform3D(bs, p), {}, "cart"): # the bed, sides, shafts and both wheels
		b.box(p + bs * Vector3(0, 0.72, 0), Vector3(1.3, 0.10, 2.1), WOOD.lightened(0.08), turn)
		for k in [-1, 1]:
			b.box(p + bs * Vector3(k * 0.65, 0.93, 0), Vector3(0.08, 0.34, 2.1), WOOD, turn)
			b.box(p + bs * Vector3(k * 0.5, 0.62, 1.75), Vector3(0.08, 0.08, 1.7), WOOD, turn + Vector3(0.12, 0, 0))
			wheel(b, p + bs * Vector3(k * 0.80, 0.52, -0.1), yaw, 0.52)
	if load == 0: for i in 6: b.ball(p + bs * Vector3((i % 2) * 0.5 - 0.25, 0.95, (i / 2) * 0.6 - 0.6), 0.36, Color(0.77, 0.65, 0.34), 0.7, 6)
	elif load == 1: for i in 9: b.ball(p + bs * Vector3((i % 3) * 0.36 - 0.36, 0.90, (i / 3) * 0.55 - 0.55), 0.21, [Color(0.82, 0.46, 0.14), Color(0.43, 0.55, 0.25), Color(0.70, 0.24, 0.17)][i % 3], 0.85, 6)

static func wheel(b: MB, p: Vector3, yaw: float, r: float) -> void:
	if Parts.add(b, "outdoor", Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * (r / 0.52)), p), {}, "wheel"): return
	var bs := Basis(Vector3.UP, yaw)
	for i in 10:
		var a := TAU * i / 10.0
		b.box(p + bs * Vector3(0, sin(a) * r * 0.92, cos(a) * r * 0.92), Vector3(0.08, 0.11, r * 0.64), WOOD.darkened(0.15), Vector3(-a + PI / 2, yaw, 0))
		if i % 2 == 0: b.box(p + bs * Vector3(0, sin(a) * r * 0.46, cos(a) * r * 0.46), Vector3(0.05, 0.05, r * 0.9), WOOD, Vector3(-a, yaw, 0))
	b.cyl(p - bs * Vector3(0.09, 0, 0), 0.09, 0.09, 0.18, WOOD, 6, Vector3(0, yaw, -PI / 2))

static func flowerbox(b: MB, p: Vector3, yaw: float, w: float, col: Color) -> void:
	var bs := Basis(Vector3.UP, yaw)
	if not Parts.add(b, "outdoor", Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(w, 1.0, 1.0)), p), {}, "flowerbox"):
		b.box(p, Vector3(w, 0.17, 0.22), WOOD, Vector3(0, yaw, 0))
	var g := b.surface(Flora.material())
	for i in 7:
		var q := p + bs * Vector3((i - 3) * w * 0.135, 0.14 + (i % 2) * 0.05, 0.03 + (i % 3) * 0.03)
		g.ball(q, 0.10, Flora.of(Color(0.31, 0.44, 0.20), Flora.NEEDLE), 0.8, 5)
		g.ball(q + bs * Vector3(0, 0.07, 0.05), 0.055, Flora.of(col.lightened((i % 3) * 0.14), Flora.NEEDLE), 0.8, 5)

static func ivy(b: MB, p: Vector3, yaw: float, w: float, h: float, r: RandomNumberGenerator) -> void: # up a wall that faces yaw
	var bs := Basis(Vector3.UP, yaw)
	var g := b.surface(Flora.material())
	for i in int(w * h * 5.0):
		var y := pow(r.randf(), 1.4) * h
		var x := r.randf_range(-0.5, 0.5) * w * (1.0 - y / h * 0.6) + sin(y * 2.0) * 0.12
		g.box(p + bs * Vector3(x, y, 0.05 + r.randf() * 0.06), Vector3(0.24, 0.20, 0.05), Flora.of(Color(0.20, 0.33, 0.15).lightened(r.randf() * 0.16), Flora.LEAF), Vector3(r.randf_range(-0.4, 0.2), yaw + r.randf_range(-0.5, 0.5), r.randf() * 1.5))

static func fence(b: MB, a: Vector3, z: Vector3, col := WOOD) -> void:
	var d := z - a
	var n := maxi(int(Vector2(d.x, d.z).length() / 1.5), 1)
	var yaw := atan2(-d.z, d.x)
	if Parts.file("outdoor").has("fence"): # a panel to each stretch, stretched to fit it
		var span := Vector2(d.x, d.z).length()
		for i in n: Parts.add(b, "outdoor", Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(span / n / 1.5, 1.0, 1.0)), a.lerp(z, (i + 0.5) / n)), {"wood": col}, "fence")
		return
	for i in n + 1: b.box(a.lerp(z, float(i) / n) + Vector3.UP * 0.42, Vector3(0.11, 1.05, 0.11), col, Vector3(0, yaw + i * 0.3, 0.03 * (i % 3 - 1)))
	for y in [0.40, 0.76]:
		for i in n:
			var p := a.lerp(z, (i + 0.5) / n)
			var step := d / n
			b.box(p + Vector3.UP * (y + 0.02 * (i % 2)), Vector3(step.length() + 0.12, 0.09, 0.05), col.lightened(0.07 * (i % 2)), Vector3(0, yaw, atan2(step.y, Vector2(step.x, step.z).length())))

static func garden(b: MB, p: Vector3, yaw: float, w: float, d: float, r: RandomNumberGenerator) -> void: # beds behind a low fence
	var bs := Basis(Vector3.UP, yaw)
	var c := [Vector3(-w, 0, -d) * 0.5, Vector3(w, 0, -d) * 0.5, Vector3(w, 0, d) * 0.5, Vector3(-w, 0, d) * 0.5].map(func(q): return p + bs * q)
	for i in 3: fence(b, c[i], c[i + 1])
	var g := b.surface(Flora.material())
	for row in int(d / 0.95):
		var z := -d * 0.5 + 0.65 + row * 0.95
		b.box(p + bs * Vector3(0, 0.05, z), Vector3(w - 0.7, 0.16, 0.5), Color(0.29, 0.20, 0.13), Vector3(0, yaw, 0))
		var kind := r.randi() % 4
		for k in int((w - 0.9) / 0.5):
			var q := p + bs * Vector3(-w * 0.5 + 0.6 + k * 0.5, 0.13, z)
			match kind:
				0: # cabbages
					g.ball(q + Vector3.UP * 0.07, 0.18, Flora.of(Color(0.42, 0.56, 0.34), Flora.NEEDLE), 0.75, 6)
				1: # beans on canes
					b.cyl(q, 0.018, 0.014, 1.15, WOOD.lightened(0.2), 3)
					for y in 3: g.ball(q + Vector3(0.03, 0.28 + y * 0.3, 0.02), 0.13, Flora.of(Color(0.27, 0.42, 0.19), Flora.LEAF), 1.1, 5)
				2: # leeks and onions
					for y in 3: Flora.blade(g, q + Vector3(y * 0.06 - 0.06, 0, 0), Vector2.from_angle(y * 2.1), 0.36, 0.028, Flora.of(Color(0.66, 0.74, 0.52), Flora.REED), Flora.of(Color(0.30, 0.48, 0.28), Flora.REED))
				3: # pumpkins
					if k % 2 == 0: b.ball(q + Vector3.UP * 0.10, 0.20, Color(0.80, 0.44, 0.13), 0.78, 7)
					g.ball(q + bs * Vector3(0.2, 0.03, 0.05), 0.16, Flora.of(Color(0.25, 0.40, 0.17), Flora.LEAF), 0.5, 5)

static func washing(b: MB, a: Vector3, z: Vector3, r: RandomNumberGenerator) -> void:
	for q in [a, z]: b.cyl(q, 0.05, 0.04, 2.1, WOOD, 5)
	var top := Vector3.UP * 2.0
	Flora.limb(b, a + top, z + top - Vector3.UP * 0.02, 0.012, 0.012, Color(0.75, 0.70, 0.58), 3)
	var n := int(a.distance_to(z) / 0.85)
	for i in n:
		if r.randf() < 0.2: continue
		var from := a.lerp(z, (i + 0.14) / n) + top
		hanging(b, from, a.lerp(z, (i + 0.86) / n) + top, r.randf_range(0.55, 1.0), LINEN[r.randi() % LINEN.size()])

static func hives(b: MB, p: Vector3, yaw: float) -> void:
	if Parts.add(b, "outdoor", Transform3D(Basis(Vector3.UP, yaw), p), {}, "hives"): return
	var bs := Basis(Vector3.UP, yaw)
	b.box(p + Vector3.UP * 0.35, Vector3(1.9, 0.08, 0.6), WOOD, Vector3(0, yaw, 0))
	for k in [-1, 0, 1]:
		var q := p + bs * Vector3(k * 0.6, 0.39, 0)
		for i in 4: b.cyl(q + Vector3.UP * i * 0.12, 0.25 - i * 0.045, 0.23 - i * 0.06, 0.13, Color(0.78, 0.63, 0.33).darkened(0.05 * (i % 2)), 9)
		b.box(q + bs * Vector3(0, 0.07, 0.235), Vector3(0.10, 0.06, 0.04), Color(0.14, 0.10, 0.07), Vector3(0, yaw, 0))

static func trough(b: MB, p: Vector3, yaw: float) -> void:
	if Parts.add(b, "outdoor", Transform3D(Basis(Vector3.UP, yaw), p), {}, "trough"): return
	b.box(p + Vector3.UP * 0.26, Vector3(1.7, 0.5, 0.6), Color(0.50, 0.48, 0.44), Vector3(0, yaw, 0))
	b.box(p + Vector3.UP * 0.50, Vector3(1.45, 0.03, 0.38), Color(0.22, 0.36, 0.42), Vector3(0, yaw, 0))

static func scarecrow(b: MB, p: Vector3, yaw: float) -> void:
	var bs := Basis(Vector3.UP, yaw)
	if not Parts.add(b, "outdoor", Transform3D(bs, p), {}, "scarecrow"): # the post, bar, sack head and hat
		b.cyl(p, 0.05, 0.04, 1.9, WOOD, 5)
		b.box(p + Vector3.UP * 1.38, Vector3(1.5, 0.07, 0.07), WOOD, Vector3(0, yaw, 0.04))
		b.cyl(p + Vector3.UP * 0.75, 0.32, 0.20, 0.72, Color(0.46, 0.36, 0.27), 7)
		b.ball(p + Vector3.UP * 1.72, 0.19, Color(0.80, 0.69, 0.45), 1.1, 7)
		b.cyl(p + Vector3.UP * 1.80, 0.36, 0.33, 0.04, Color(0.55, 0.42, 0.22), 9).cyl(p + Vector3.UP * 1.84, 0.19, 0.12, 0.22, Color(0.55, 0.42, 0.22), 8)
	# the arms are cloth, and stay cloth
	for k in [-1, 1]: hanging(b, p + bs * Vector3(k * 0.28, 1.40, 0), p + bs * Vector3(k * 0.72, 1.42, 0), 0.42, Color(0.50, 0.40, 0.30))

## A windmill. Its sails are another node, so that they can turn. Returns that node, not yet in the tree.
static func mill(b: MB, p: Vector3, yaw: float, stone: Color) -> Node3D:
	var bs := Basis(Vector3.UP, yaw)
	var wall := b.surface(RegionalArt.material(RegionalArt.Surface.PLASTER))
	wall.cyl(p - Vector3.UP * 0.4, 2.7, 1.75, 8.2, stone, 10)
	b.surface(RegionalArt.material(RegionalArt.Surface.STONE)).cyl(p - Vector3.UP * 0.4, 2.85, 2.68, 1.5, Color("#a49c87"), 10)
	b.surface(RegionalArt.material(RegionalArt.Surface.TIMBER), 1.9).cyl(p + Vector3.UP * 7.7, 2.05, 0.15, 2.3, Color("#7a4a35"), 10)
	b.box(p + bs * Vector3(0, 1.0, 2.56), Vector3(1.1, 2.1, 0.16), Color("#624431"), Vector3(-0.06, yaw, 0))
	for y in [3.4, 5.6]: b.surface(pane()).box(p + bs * Vector3(0, y, 2.66 - y * 0.108), Vector3(0.55, 0.7, 0.10), Color("#585044"), Vector3(-0.1, yaw, 0))
	b.cyl(p + bs * Vector3(0, 7.95, 1.0), 0.17, 0.14, 1.75, WOOD, 7, Vector3(PI / 2, yaw, 0))
	var turning := MB.new()
	sails(turning)
	var node := turning.node()
	node.transform = Transform3D(bs, p + bs * Vector3(0, 7.95, 2.85))
	return node

static func sails(b: MB) -> void: # a mill's, about the middle of their axle, facing +z
	if not Parts.add(b, "yard", Transform3D.IDENTITY, {"wood": WOOD, "canvas": Color(0.86, 0.82, 0.72)}, "sails"):
		b.cyl(Vector3(0, 0, -0.15), 0.3, 0.24, 0.42, WOOD, 7, Vector3(PI / 2, 0, 0))
		for i in 4:
			var t := Basis(Vector3.BACK, i * PI / 2)
			var turn := Vector3(0, 0, i * PI / 2)
			b.box(t * Vector3(0, 2.75, 0), Vector3(0.14, 5.3, 0.12), WOOD, turn)
			for k in 8: b.box(t * Vector3(0.45, 1.0 + k * 0.6, 0.02), Vector3(0.95, 0.06, 0.05), WOOD, turn)
			b.box(t * Vector3(0.48, 3.1, -0.03), Vector3(0.86, 4.3, 0.03), Color(0.86, 0.82, 0.72), turn)

static func rowboat(b: MB, p: Vector3, yaw: float, col: Color) -> void:
	if Parts.add(b, "outdoor", Transform3D(Basis(Vector3.UP, yaw), p), {"hull": col}, "rowboat"): return
	var bs := Basis(Vector3.UP, yaw)
	var ribs := [[-1.75, 0.10, 0.62], [-1.2, 0.52, 0.42], [0.0, 0.66, 0.36], [1.1, 0.55, 0.42], [1.7, 0.42, 0.5]]
	for i in ribs.size() - 1:
		var a: Array = ribs[i]
		var z: Array = ribs[i + 1]
		for s in [-1, 1]:
			var q := [Vector3(s * a[1], a[2], a[0]), Vector3(s * z[1], z[2], z[0]), Vector3(s * a[1] * 0.5, 0.0, a[0] * 0.9), Vector3(s * z[1] * 0.5, 0.0, z[0] * 0.9)].map(func(v): return p + bs * v)
			var mid := p + bs * Vector3(0, 0.5, (a[0] + z[0]) * 0.5)
			for t in [[0, 1, 2], [1, 3, 2]]:
				b.tri(q[t[0]], q[t[1]], q[t[2]], mid, col)
				b.tri(q[t[0]], q[t[1]], q[t[2]], p + bs * Vector3(s * 9.0, 0.3, 0), WOOD.lightened(0.1))
		b.box(p + bs * Vector3(0, 0.05, (a[0] + z[0]) * 0.45), Vector3(0.6, 0.05, 1.1), WOOD, Vector3(0, yaw, 0))
	for z in [-0.6, 0.55]: b.box(p + bs * Vector3(0, 0.34, z), Vector3(1.15, 0.05, 0.26), WOOD.lightened(0.15), Vector3(0, yaw, 0))
	b.cyl(p + bs * Vector3(0.35, 0.42, -0.9), 0.03, 0.03, 2.1, WOOD.lightened(0.2), 4, Vector3(PI / 2, yaw + 0.12, 0))

## A carrier's wagon, its shafts towards -z. Wheels are left off, for whoever wants them to turn: they belong at WHEELS.
const WHEELS := [Vector3(-1.22, 0.62, -1.15), Vector3(1.22, 0.62, -1.15), Vector3(-1.22, 0.62, 1.15), Vector3(1.22, 0.62, 1.15)]
static func wagon(b: MB, p: Vector3, turn: Vector3, col: Color, load: String, cover := true) -> void:
	var bs := Basis.from_euler(turn)
	var oak := WOOD.lightened(0.10)
	if not Parts.add(b, "outdoor", Transform3D(bs, p), {}, "wagon"): _wagon_body(b, p, bs, turn, oak) # the wheels are drawn by the caller
	if cover and not Parts.add(b, "outdoor", Transform3D(bs, p), {"dye": col}, "canvas"): _canvas(b, p, bs, col)
	match load:
		"food", "grain": for i in 6: b.ball(p + bs * Vector3((i % 2) * 0.8 - 0.4, 1.32, (i / 2) * 0.75 - 0.35), 0.44, Color(0.74, 0.63, 0.44).darkened(0.05 * (i % 3)), 0.72, 7)
		"arms", "materiel", "materials": # crates, and spears that did not fit in them
			for i in 4: crate(b, p + bs * Vector3((i % 2) * 0.8 - 0.4, 1.04, (i / 2) * 0.95 - 0.1), turn.y, 0.72)
			for i in 5: b.cyl(p + bs * Vector3(-0.7 + i * 0.1, 1.85, -0.6), 0.025, 0.02, 2.9, WOOD.lightened(0.2), 4, turn + Vector3(PI / 2, 0, 0))
		_:
			for i in 4: barrel(b, p + bs * Vector3((i % 2) * 0.8 - 0.4, 1.04, (i / 2) * 0.9 - 0.1), 0.85)
			sacks(b, p + bs * Vector3(0, 1.0, 1.45), turn.y)

## The body of a wagon, drawn in code, for when the detailed set is not there.
static func _wagon_body(b: MB, p: Vector3, bs: Basis, turn: Vector3, oak: Color) -> void:
	b.box(p + bs * Vector3(0, 0.98, 0), Vector3(2.0, 0.12, 3.7), oak, turn)
	for z in [-1.15, 1.15]: b.box(p + bs * Vector3(0, 0.66, z), Vector3(2.3, 0.14, 0.14), WOOD.darkened(0.2), turn)
	for s in [-1, 1]:
		for k in 2: b.box(p + bs * Vector3(s * (1.03 + k * 0.05), 1.18 + k * 0.28, 0), Vector3(0.07, 0.24, 3.7), oak.lightened(0.05 * k), turn + Vector3(0, 0, 0))
		for z in [-1.7, -0.6, 0.6, 1.7]: b.box(p + bs * Vector3(s * 1.12, 1.30, z), Vector3(0.08, 0.72, 0.10), WOOD, turn)
		b.box(p + bs * Vector3(0, 1.28, s * 1.82), Vector3(2.0, 0.50, 0.08), oak, turn)
		b.box(p + bs * Vector3(s * 0.46, 0.94, -2.95), Vector3(0.08, 0.08, 2.5), WOOD, turn)
	b.box(p + bs * Vector3(0, 1.62, -1.45), Vector3(1.9, 0.09, 0.5), oak, turn)

## The canvas over a wagon, drawn in code, for when the detailed set is not there.
static func _canvas(b: MB, p: Vector3, bs: Basis, col: Color) -> void:
	var n := 9
	var at := func(i: int, j: int) -> Vector3:
		var a := PI * j / n
		var sag := 0.0 if i % 2 == 0 else 0.07
		return p + bs * Vector3(cos(a) * (1.12 - sag), 1.42 + sin(a) * (1.35 - sag), -0.95 + i * 0.45)
	var mid := p + bs * Vector3(0, 1.4, 0.5)
	for i in 6: for j in n:
		var c := Color(0.84, 0.79, 0.66).darkened(0.05 * (i % 2)) if j != 4 else col
		for t in [[at.call(i, j), at.call(i + 1, j), at.call(i, j + 1)], [at.call(i + 1, j), at.call(i + 1, j + 1), at.call(i, j + 1)]]:
			b.tri(t[0], t[1], t[2], mid, c)
			b.tri(t[0], t[1], t[2], (t[0] + t[1] + t[2]) / 3.0 * 2.0 - mid, c.darkened(0.45))
