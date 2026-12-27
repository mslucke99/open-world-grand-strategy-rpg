class_name Ambience extends RefCounted
## What drifts, flies and glimmers. Nobody can touch any of it, and none of it touches anything: it only says what hour, season and country this is.
var f: Node3D
var _made := {}            # name -> GPUParticles3D
var _birds: Array = []     # {node, mid, r, h, pace, t}
var _wait := 0.0
var _smoke_mat: ParticleProcessMaterial
var _smoke_quad: QuadMesh

func _init(field: Node3D) -> void: f = field

## A box of drifting things kept round the player. look: {size, colours, glow}
func _cloud(nm: String, amount: int, life: float, box: Vector3, up: float, setup: Callable, mesh: Mesh) -> GPUParticles3D:
	if _made.has(nm): return _made[nm]
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.preprocess = life * 0.7
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(-box * 1.6 - Vector3.UP * 14.0, box * 3.2 + Vector3.UP * 28.0)
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = box
	setup.call(m)
	p.process_material = m
	p.draw_pass_1 = mesh
	p.set_meta("up", up)
	f.outdoors.add_child(p)
	_made[nm] = p
	return p

static func _fade(times: Array) -> CurveTexture: # [[when, how much], ...]
	var c := Curve.new()
	for q in times: c.add_point(Vector2(q[0], q[1]))
	var t := CurveTexture.new()
	t.curve = c
	return t

static func _soft(col: Color, glow := false) -> StandardMaterial3D: # a round soft spot that always faces you
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(0.5, 0.0)
	g.width = 64
	g.height = 64
	g.gradient = Gradient.new()
	g.gradient.set_color(0, Color.WHITE)
	g.gradient.set_color(1, Color(1, 1, 1, 0))
	var m := StandardMaterial3D.new()
	m.albedo_texture = g
	m.albedo_color = col
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if glow: m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m

static func _quad(size: float, mat: Material) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.material = mat
	return q

static func _flake(col: Color, w: float) -> Mesh: # a leaf or a petal, folded once
	var b := MB.new()
	b.tri(Vector3(-w, 0, 0), Vector3(0, w * 0.4, -w * 1.5), Vector3(0, w * 0.4, w * 1.5), Vector3(0, -9, 0), col)
	b.tri(Vector3(w, 0, 0), Vector3(0, w * 0.4, -w * 1.5), Vector3(0, w * 0.4, w * 1.5), Vector3(0, -9, 0), col.darkened(0.1))
	var m := b.mesh()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.surface_set_material(0, mat)
	return m

func _tumble(m: ParticleProcessMaterial, fall: float, drift: float, spin: float) -> void:
	m.direction = Vector3(0.8, -0.35, 0.45)
	m.spread = 24.0
	m.initial_velocity_min = drift * 0.5
	m.initial_velocity_max = drift
	m.gravity = Vector3(0, -fall, 0)
	m.damping_min = fall * 0.7
	m.damping_max = fall
	m.set_particle_flag(ParticleProcessMaterial.PARTICLE_FLAG_ROTATE_Y, true)
	m.angular_velocity_min = -spin
	m.angular_velocity_max = spin
	m.angle_max = 360.0
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 0.7
	m.turbulence_noise_scale = 3.0
	m.scale_min = 0.7
	m.scale_max = 1.3

func tick(dt: float) -> void:
	for nm in _made:
		var p: GPUParticles3D = _made[nm]
		if p.emitting: p.position = f.player.position + Vector3(0, p.get_meta("up"), 0)
	for q in _birds:
		q.t += dt * q.pace
		var at := Vector3(cos(q.t) * q.r, q.h + sin(q.t * 1.7) * 3.0, sin(q.t) * q.r)
		q.node.position = q.mid + at
		q.node.rotation.y = -q.t + (PI if q.pace > 0.0 else 0.0)
	_wait -= dt
	if _wait > 0.0: return
	_wait = 1.3
	var w: World = f.world
	var at: Vector2 = f.flat(f.player.position)
	var h: float = f.land.ground(at.x, at.y)
	var biome: int = f.land.biome(at.x, at.y, h)
	var hour := fmod(w.s.hour, 24.0)
	var year := Country.day(w) / Country.YEAR
	var s := Flora.season(year)
	var sky: int = w.logistics.weather()
	var inside: bool = f.in_room(f.player.position)
	if _smoke_quad: # it has no light of its own
		var c: Color = f.env.fog_light_color.lerp(Color(0.62, 0.61, 0.60), 0.35 * clampf(f.sun.light_energy, 0.0, 1.0))
		_smoke_quad.material.albedo_color = Color(c.r, c.g, c.b, 0.17)
	var leafy := biome in [Land.Biome.MEADOW, Land.Biome.WOODLAND]
	var warm := year > 0.06 and year < 0.62
	var by_day := hour > 7.0 and hour < 18.5
	_when("leaves", s.autumn > 0.35 and year < 0.80 and leafy and not inside, func(): return _cloud("leaves", 90, 7.0, Vector3(22, 3, 22), 7.0, func(m): _tumble(m, 0.9, 2.2, 160.0), _leaf_mesh()))
	_when("blossom", s.spring > 0.4 and leafy and not inside and sky != 3, func(): return _cloud("blossom", 46, 8.0, Vector3(20, 3, 20), 6.0, func(m): _tumble(m, 0.55, 1.5, 120.0), _flake(Color(0.96, 0.82, 0.85), 0.035)))
	_when("snowfall", (s.snow > 0.5 and sky in [1, 2, 3] or biome == Land.Biome.SNOW and sky in [1, 3]) and not inside, func(): return _cloud("snowfall", 1100, 6.0, Vector3(24, 5, 24), 9.0, func(m): _tumble(m, 1.3, 2.4, 0.0), _quad(0.075, _soft(Color(1, 1, 1, 0.95)))))
	_when("butterflies", warm and by_day and sky == 0 and biome in [Land.Biome.MEADOW, Land.Biome.MOOR] and not inside, func(): return _butterflies())
	_when("fireflies", warm and year > 0.18 and (hour > 19.0 or hour < 4.0) and sky != 3 and biome in [Land.Biome.MARSH, Land.Biome.WOODLAND, Land.Biome.MEADOW] and not inside, func(): return _fireflies())
	_when("motes", by_day and sky == 0 and biome == Land.Biome.WOODLAND and not inside, func(): return _cloud("motes", 70, 9.0, Vector3(14, 3, 14), 2.5, func(m):
		_tumble(m, 0.02, 0.3, 0.0)
		m.scale_curve = _fade([[0, 0], [0.4, 1], [1, 0]]), _quad(0.05, _soft(Color(1.0, 0.92, 0.66, 0.6), true))))
	_when("mist", (hour > 4.5 and hour < 8.6 or sky == 2) and h < 16.0 and biome != Land.Biome.COAST and not inside, func(): return _mist())
	_flock(biome, by_day and sky != 3, h, s.snow > 0.5)

func _when(nm: String, yes: bool, make: Callable) -> void:
	if not yes:
		if _made.has(nm): _made[nm].emitting = false
		return
	var p: GPUParticles3D = make.call()
	if not p.emitting:
		p.position = f.player.position + Vector3(0, p.get_meta("up"), 0)
		p.emitting = true
	if nm == "mist":
		var c: Color = f.env.fog_light_color
		p.draw_pass_1.material.albedo_color = Color(c.r, c.g, c.b, 0.17)

static func _leaf_mesh() -> Mesh:
	var m := _flake(Color(0.80, 0.45, 0.15), 0.055)
	return m

func _butterflies() -> GPUParticles3D:
	var b := MB.new()
	for s in [-1, 1]:
		b.tri(Vector3(0, 0, -0.03), Vector3(s * 0.11, 0.0, -0.10), Vector3(s * 0.09, 0.0, 0.05), Vector3(0, -9, 0), Color.WHITE)
		b.tri(Vector3(0, 0, 0.0), Vector3(s * 0.09, 0.0, 0.05), Vector3(s * 0.05, 0.0, 0.11), Vector3(0, -9, 0), Color(0.86, 0.86, 0.86))
	var mesh := b.mesh()
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
varying vec3 tint;
void vertex() {
	float beat = sin(TIME * 17.0 + float(INSTANCE_ID) * 2.1);
	VERTEX.y += abs(VERTEX.x) * beat * 1.15;
	VERTEX.x *= 0.55 + 0.45 * (1.0 - abs(beat));
	tint = COLOR.rgb;
}
void fragment() { ALBEDO = pow(tint, vec3(2.2)); BACKLIGHT = ALBEDO * 0.4; }
"""
	mesh.surface_set_material(0, mat)
	return _cloud("butterflies", 16, 11.0, Vector3(13, 0.5, 13), 1.1, func(m):
		_tumble(m, 0.0, 0.9, 60.0)
		m.turbulence_noise_strength = 2.4
		m.scale_curve = _fade([[0, 0], [0.08, 1], [0.92, 1], [1, 0]])
		var g := Gradient.new()
		g.set_color(0, Color(0.95, 0.86, 0.42))
		g.set_color(1, Color(0.55, 0.68, 0.95))
		g.add_point(0.5, Color(0.96, 0.95, 0.90))
		var t := GradientTexture1D.new()
		t.gradient = g
		m.color_initial_ramp = t, mesh)

func _fireflies() -> GPUParticles3D:
	return _cloud("fireflies", 64, 6.0, Vector3(18, 1.1, 18), 1.4, func(m):
		_tumble(m, 0.0, 0.5, 0.0)
		m.turbulence_noise_strength = 1.3
		m.scale_curve = _fade([[0, 0], [0.12, 1], [0.24, 0.1], [0.45, 0.2], [0.55, 1], [0.7, 0.1], [0.85, 0.8], [1, 0]]), _quad(0.13, _soft(Color(1.9, 2.1, 0.75, 1.0), true)))

func _mist() -> GPUParticles3D:
	return _cloud("mist", 26, 16.0, Vector3(46, 0.7, 46), 0.6, func(m):
		m.direction = Vector3(1, 0, 0.4)
		m.initial_velocity_min = 0.3
		m.initial_velocity_max = 0.8
		m.gravity = Vector3.ZERO
		m.scale_min = 0.7
		m.scale_max = 1.5
		m.alpha_curve = _fade([[0, 0], [0.3, 1], [0.7, 1], [1, 0]]), _mist_quad())
static func _mist_quad() -> QuadMesh:
	var mat := _soft(Color(1, 1, 1, 0.17))
	mat.proximity_fade_enabled = true
	mat.proximity_fade_distance = 3.0
	mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	mat.distance_fade_min_distance = 5.0
	mat.distance_fade_max_distance = 17.0
	var q := QuadMesh.new()
	q.size = Vector2(26, 6.5)
	q.material = mat
	return q

# ---------------------------------------------------------------- birds
static var _bird_mesh := {}
static func _bird(kind: String) -> Mesh:
	if _bird_mesh.has(kind): return _bird_mesh[kind]
	var col: Color = {"gull": Color(0.92, 0.93, 0.93), "crow": Color(0.12, 0.12, 0.14), "hawk": Color(0.42, 0.30, 0.20), "swift": Color(0.20, 0.19, 0.22)}[kind]
	var b := MB.new()
	b.tri(Vector3(0, 0, -0.42), Vector3(0.09, 0.02, 0.1), Vector3(-0.09, 0.02, 0.1), Vector3(0, -9, 0), col)
	b.tri(Vector3(0, 0, 0.45), Vector3(0.09, 0.02, 0.1), Vector3(-0.09, 0.02, 0.1), Vector3(0, -9, 0), col.darkened(0.15))
	for s in [-1, 1]:
		b.tri(Vector3(0, 0.02, -0.2), Vector3(0, 0.02, 0.16), Vector3(s * 0.52, 0.02, -0.12), Vector3(0, -9, 0), col)
		b.tri(Vector3(s * 0.52, 0.02, -0.12), Vector3(0, 0.02, 0.16), Vector3(s * 1.06, 0.02, 0.13), Vector3(0, -9, 0), col.darkened(0.12) if kind != "gull" else Color(0.34, 0.36, 0.38))
	var m := b.mesh()
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform float beat = 6.0;
varying vec3 tint;
void vertex() {
	float luck = fract(float(INSTANCE_ID) * 0.618);
	float glide = smoothstep(-0.2, 0.5, sin(TIME * (0.45 + luck * 0.3) + luck * 20.0));
	float flap = sin(TIME * beat * (0.9 + luck * 0.2) + luck * 6.28) * mix(0.12, 1.0, glide);
	VERTEX.y += abs(VERTEX.x) * (flap * 0.75 + 0.12);
	tint = COLOR.rgb;
}
void fragment() { ALBEDO = pow(tint, vec3(2.2)); }
"""
	mat.set_shader_parameter("beat", {"gull": 6.0, "crow": 8.0, "hawk": 1.6, "swift": 17.0}[kind])
	m.surface_set_material(0, mat)
	_bird_mesh[kind] = m
	return m

func _flock(biome: int, up: bool, h: float, winter: bool) -> void:
	for q in _birds.duplicate():
		if not up or q.mid.distance_to(f.player.position) > 260.0:
			q.node.queue_free()
			_birds.erase(q)
	var field_: Vector3 = f.sparks.fallen(f.player.position) if up and f.live == null else Vector3.INF
	var carrion: bool = field_ != Vector3.INF and not _birds.any(func(q): return q.get("carrion", false)) # crows come when the fighting is over
	if not up or not carrion and _birds.size() >= 3 or f.player.moving < 0.5 and _birds.size() >= 2 and not carrion: return
	var kind: String = "crow" if carrion else "gull" if biome == Land.Biome.COAST or h < 5.0 else "crow" if winter or biome == Land.Biome.MOOR else "hawk" if biome in [Land.Biome.HIGHLAND, Land.Biome.SNOW] else ["swift", "crow", "swift"].pick_random()
	var many: int = {"gull": 9, "crow": 13, "hawk": 2, "swift": 17}[kind]
	var spread: float = {"gull": 9.0, "crow": 7.0, "hawk": 16.0, "swift": 6.0}[kind]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _bird(kind)
	mm.instance_count = many
	for i in many: mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, randf_range(-0.25, 0.25)).scaled(Vector3.ONE * randf_range(0.8, 1.15) * (1.7 if kind == "hawk" else 0.6 if kind == "swift" else 1.0)), Vector3(randf_range(-1, 1), randf_range(-0.4, 0.4), randf_range(-1, 1)) * spread))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = 420.0
	var mid: Vector3 = f.player.position + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * randf_range(35.0, 120.0)
	if carrion: mid = field_
	mid.y = maxf(f.ground(mid.x, mid.z), 0.0)
	f.outdoors.add_child(node)
	_birds.append({"node": node, "carrion": carrion, "mid": mid, "r": randf_range(16.0, 44.0), "h": {"gull": 13.0, "crow": 17.0, "hawk": 46.0, "swift": 15.0}[kind] + randf() * 9.0, "pace": (0.16 if kind == "hawk" else 0.26 if kind != "swift" else 0.5) * (1 if randf() < 0.5 else -1), "t": randf() * TAU})

func shift(d: Vector3) -> void:
	for q in _birds: q.mid += d

# ---------------------------------------------------------------- smoke, for whoever has a hearth
func smoke(parent: Node3D, at: Vector3, size := 1.0, dark := 0.0) -> GPUParticles3D:
	if _smoke_mat == null:
		_smoke_mat = ParticleProcessMaterial.new()
		_smoke_mat.direction = Vector3(0.12, 1, 0.05)
		_smoke_mat.spread = 7.0
		_smoke_mat.initial_velocity_min = 0.7
		_smoke_mat.initial_velocity_max = 1.15
		_smoke_mat.gravity = Vector3(0.16, 0.05, 0.09)
		_smoke_mat.scale_curve = _fade([[0, 0.30], [0.5, 1.5], [1, 2.6]])
		_smoke_mat.alpha_curve = _fade([[0, 0], [0.08, 1], [0.4, 0.5], [1, 0]])
		_smoke_mat.angle_max = 360.0
		_smoke_quad = _quad(1.25, _soft(Color(0.70, 0.69, 0.68, 0.16)))
	var p := GPUParticles3D.new()
	p.amount = 26
	p.lifetime = 7.5
	p.preprocess = 7.0
	p.process_material = _smoke_mat
	p.draw_pass_1 = _smoke_quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-4, -1, -4), Vector3(12, 14, 12))
	p.visibility_range_end = 260.0
	p.position = at
	p.scale = Vector3.ONE * size
	if dark > 0.0: p.transparency = 0.0
	parent.add_child(p)
	return p

# ---------------------------------------------------------------- open fires
var _flame_mat: ParticleProcessMaterial
var _flame_quad: QuadMesh
func flame(parent: Node3D, at: Vector3, size := 1.0, smoky := true) -> void:
	if _flame_mat == null:
		_flame_mat = ParticleProcessMaterial.new()
		_flame_mat.direction = Vector3.UP
		_flame_mat.spread = 9.0
		_flame_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		_flame_mat.emission_sphere_radius = 0.24
		_flame_mat.initial_velocity_min = 0.9
		_flame_mat.initial_velocity_max = 1.7
		_flame_mat.gravity = Vector3(0.12, 0.7, 0.07)
		_flame_mat.scale_curve = _fade([[0, 0.6], [0.25, 1.0], [1, 0.1]])
		var g := Gradient.new()
		g.set_color(0, Color(1.7, 1.15, 0.45, 0.9))
		g.set_color(1, Color(0.7, 0.10, 0.02, 0.0))
		g.add_point(0.45, Color(1.5, 0.55, 0.12, 0.7))
		var t := GradientTexture1D.new()
		t.gradient = g
		t.use_hdr = true
		_flame_mat.color_ramp = t
		_flame_quad = _quad(0.62, _soft(Color.WHITE, true))
	var p := GPUParticles3D.new()
	p.amount = 22
	p.lifetime = 0.85
	p.preprocess = 0.8
	p.process_material = _flame_mat
	p.draw_pass_1 = _flame_quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_range_end = 220.0
	p.position = at + Vector3.UP * 0.18 * size
	p.scale = Vector3.ONE * size
	p.add_to_group("fires") # so that they can be heard
	parent.add_child(p)
	if smoky: smoke(parent, at + Vector3.UP * 1.4 * size, size * 0.8)

# ---------------------------------------------------------------- what a siege does to a town
var _black_mat: ParticleProcessMaterial
var _black_quad: QuadMesh
func blaze(parent: Node3D, at: Vector3, size := 1.0) -> Array: # a roof on fire: its flame, and a column you can see from the next county
	var before := parent.get_child_count()
	flame(parent, at, size * 2.6, false)
	if _black_mat == null:
		smoke(parent, at)
		var last := parent.get_child(parent.get_child_count() - 1)
		_black_mat = _smoke_mat.duplicate()
		_black_mat.initial_velocity_min = 2.4
		_black_mat.initial_velocity_max = 3.8
		_black_mat.gravity = Vector3(0.55, 0.1, 0.35)
		_black_quad = _quad(2.6, _soft(Color(0.11, 0.10, 0.10, 0.62)))
		last.free()
	var p := GPUParticles3D.new()
	p.amount = 54
	p.lifetime = 12.0
	p.preprocess = 10.0
	p.process_material = _black_mat
	p.draw_pass_1 = _black_quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-12, -2, -12), Vector3(70, 60, 60))
	p.visibility_range_end = 1500.0
	p.position = at + Vector3.UP
	p.scale = Vector3.ONE * size
	parent.add_child(p)
	return parent.get_children().slice(before)
