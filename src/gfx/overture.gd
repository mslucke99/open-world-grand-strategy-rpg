class_name Overture extends Node3D
## What stands behind the title: a rider on a hill at the end of the day, looking at a town that somebody else holds.
var _eye: Camera3D
var _fire: OmniLight3D
var _horse: Node3D
var _sky: ShaderMaterial
var _t := 0.0

static func rise(x: float, z: float) -> float: # the shape of the ground
	var y := sin(x * 0.021 + 1.3) * 4.0 + sin(z * 0.027 - x * 0.012) * 3.5 + sin(x * 0.075 + z * 0.06) * 0.7
	y *= smoothstep(6.0, 60.0, Vector2(x, z).length())
	y -= smoothstep(12.0, 70.0, -z) * 13.0                                    # the valley
	y += exp(-Vector2(x - 26.0, z + 150.0).length_squared() / 1900.0) * 17.0  # the hill the town is on
	y += smoothstep(210.0, 420.0, -z) * (40.0 + sin(x * 0.014) * 34.0 + sin(x * 0.037 + 2.0) * 15.0) # mountains
	return y

func _ready() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 9
	_light()
	_ground(r)
	_town(r)
	var hill := func(x: float, z: float) -> Vector3: return Vector3(x, rise(x, z), z)
	for i in 230: # woods in the valley, and a few trees on this side of it
		var q := Vector2(r.randf_range(-190, 190), r.randf_range(-215, -28)) if i > 9 else Vector2(r.randf_range(-34, 34), r.randf_range(-24, -10))
		if Vector2(q.x - 26, q.y + 150).length() < 46.0 or absf(q.x - 5.0 - sin(q.y * 0.05) * 9.0) < 5.0 or i <= 9 and absf(q.x) < 11.0: continue
		var n := MeshInstance3D.new()
		n.mesh = Flora.mesh(["oak", "pine", "birch", "pine"][i % 4], i % 3, q.y < -90.0)
		n.position = hill.call(q.x, q.y) - Vector3.UP * 0.2
		n.rotation.y = r.randf() * TAU
		n.scale = Vector3.ONE * r.randf_range(0.75, 1.3)
		add_child(n)
	var turf := MB.new() # grass at your feet
	var tall := turf.surface(Flora.material())
	for i in 9000:
		var q := Vector2(r.randf_range(-17, 17), 5.0 - pow(r.randf(), 1.3) * 26.0)
		if absf(q.x - 5.6) < 1.2 and absf(q.y + 3.2) < 1.2: continue
		var c := Color(0.62, 0.68, 0.32).lerp(Color(0.92, 0.80, 0.44), r.randf())
		Flora.blade(tall, hill.call(q.x, q.y), Vector2.from_angle(r.randf() * TAU) * r.randf_range(0.05, 0.28), r.randf_range(0.16, 0.52), r.randf_range(0.03, 0.06), Flora.of(c.darkened(0.3), 0.7), Flora.of(c, 0.7))
	var turf_ := turf.node()
	turf_.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(turf_)
	var b := MB.new()
	var fire: Vector3 = hill.call(5.6, -3.2)
	var foot := func(v: Vector3) -> float: return rise(9.2 + v.x, -6.2 + v.z) - rise(9.2, -6.2)
	var inner := MB.new()
	Sites.tent(inner, Vector3.ZERO, -0.5, Vector3(3.0, 2.3, 3.8), Color(0.62, 0.55, 0.40), foot)
	var tent := inner.node()
	tent.position = hill.call(9.2, -6.2)
	add_child(tent)
	Sites.fire(b, fire, true)
	Furnish._chair(b, hill.call(4.1, -3.9) + Vector3.DOWN * 0.03, 2.35 + PI, Color(0.47, 0.31, 0.18)) # and nobody is in it
	Sites.spears(b, hill.call(7.4, -1.8), 0.3)
	Dressing.sacks(b, hill.call(7.9, -3.4), 0.4)
	b.cyl(hill.call(3.1, -5.4), 0.06, 0.045, 5.4, Dressing.WOOD, 6)
	Dressing.flag(b, hill.call(3.1, -5.4) + Vector3.UP * 5.2, Vector3(0.96, 0, 0.28), 2.6, 1.6, Color(0.62, 0.14, 0.14), Color(0.92, 0.80, 0.45), true)
	add_child(b.node())
	_fire = OmniLight3D.new()
	_fire.position = fire + Vector3.UP * 0.9
	_fire.light_color = Color(1.0, 0.58, 0.25)
	_fire.omni_range = 9.0
	add_child(_fire)
	var man := Models.person("knight", Color(0.42, 0.16, 0.15), Color(0.72, 0.20, 0.18), "plate", 1)
	_horse = Models.person("warhorse", Color(0.24, 0.17, 0.13), Color(0.62, 0.14, 0.14), "", 1)
	_horse.position = hill.call(1.5, -4.6)
	_horse.rotation.y = -0.45
	add_child(_horse)
	_horse.add_child(man)
	man.position.y = Actor.SEAT
	man.get_node("leg_l").rotation = Vector3(0.30, 0, -0.44)
	man.get_node("leg_r").rotation = Vector3(0.30, 0, 0.44)
	_eye = Camera3D.new()
	_eye.fov = 50
	_eye.far = 1400
	add_child(_eye)
	_eye.make_current()
	_process(0.0)

func _process(dt: float) -> void:
	_t += dt
	var x := sin(_t * 0.045) * 1.3
	_eye.position = Vector3(-3.4 + x, rise(-3.4, 4.6) + 2.55 + sin(_t * 0.06) * 0.15, 4.6)
	_eye.look_at(Vector3(0.6 + x * 0.35, 0.2, -14.0))
	_fire.light_energy = 2.3 + sin(_t * 11.0) * 0.35 + sin(_t * 17.3) * 0.25
	_horse.get_node("tail").rotation.z = sin(_t * 1.1) * 0.16
	_sky.set_shader_parameter("drift", _t * 0.006)
	Flora.material().set_shader_parameter("wind", 0.7)

func _light() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.17, 2.55, 0)
	sun.light_color = Color("#ff9a4e")
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90
	add_child(sun)
	_sky = ShaderMaterial.new()
	_sky.shader = preload("res://src/gfx/chronicle_sky.gdshader")
	for q in [["zenith", Color("#4b5f8d")], ["horizon", Color("#d59a78")], ["clouds", Color("#d9a08a")], ["toward_sun", sun.basis.z], ["cloud_cover", 0.44], ["daylight", 0.8], ["low_sun", 1.0]]: _sky.set_shader_parameter(q[0], q[1])
	var env := Environment.new()
	env.sky = Sky.new()
	env.sky.sky_material = _sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#8d8fb0")
	env.ambient_light_energy = 0.62
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_hdr_threshold = 1.0
	env.fog_enabled = true
	env.fog_density = 0.0022
	env.fog_light_color = Color("#c98f7c")
	env.fog_sky_affect = 0.15
	env.ssao_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var year := Flora.season(0.36)
	for k in year: Flora.material().set_shader_parameter(k, year[k])
	Flora.material().set_shader_parameter("walker", Vector3(0, -99, 0))
	Dressing.glow(1.9)

func _ground(r: RandomNumberGenerator) -> void:
	var b := MB.new()
	var line := func(i: int, n: int, near_: float, far_: float) -> float: return lerpf(near_, far_, pow(float(i) / n, 1.8))
	for j in 74:
		var z0: float = line.call(j, 74, 12.0, -430.0)
		var z1: float = line.call(j + 1, 74, 12.0, -430.0)
		var w0 := 50.0 + absf(z0) * 1.6
		var w1 := 50.0 + absf(z1) * 1.6
		for i in 64:
			var p := [] # each row has its own width, so that neighbours meet
			for q in [[i, z0, w0], [i + 1, z0, w0], [i, z1, w1], [i + 1, z1, w1]]:
				var x: float = (q[0] / 32.0 - 1.0) * q[2]
				p.append(Vector3(x, rise(x, q[1]), q[1]))
			var mid: Vector3 = (p[0] + p[3]) * 0.5
			var c := Color(0.36, 0.44, 0.21).lerp(Color(0.52, 0.48, 0.26), 0.5 + 0.5 * sin(mid.x * 0.09 + mid.z * 0.05))
			c = c.lerp(Color(0.44, 0.41, 0.39), smoothstep(8.0, 34.0, mid.y) * smoothstep(200.0, 260.0, -mid.z))
			if absf(mid.x - 5.0 - sin(mid.z * 0.05) * 9.0) < 1.5 + absf(mid.z) * 0.012 and mid.z > -128.0: c = Color(0.56, 0.42, 0.27)
			c = c.lightened(r.randf() * 0.05)
			var under := mid - Vector3.UP * 40.0
			b.tri(p[0], p[1], p[2], under, c)
			b.tri(p[1], p[3], p[2], under, c)
	var n := b.node()
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)

func _town(r: RandomNumberGenerator) -> void:
	var b := MB.new()
	var stone := b.surface(RegionalArt.material(RegionalArt.Surface.STONE), 2.4)
	var o := Vector3(26, 0, -150)
	var at := func(a: float, d: float) -> Vector3: return Vector3(o.x + cos(a) * d, rise(o.x + cos(a) * d, o.z + sin(a) * d), o.z + sin(a) * d)
	var blue := Color(0.20, 0.33, 0.58)
	var n := 12
	for i in n:
		var p: Vector3 = at.call(i * TAU / n + 0.13, 36.0)
		var q: Vector3 = at.call((i + 1) * TAU / n + 0.13, 36.0)
		var turn := atan2(-(q - p).z, (q - p).x)
		stone.box((p + q) * 0.5 + Vector3.UP * 1.5, Vector3(p.distance_to(q), 11.0, 1.8), Color("#a49c87"), Vector3(0, turn, 0))
		for k in 7: stone.box(p.lerp(q, (k + 0.5) / 7.0) + Vector3.UP * 7.5, Vector3(1.3, 1.2, 1.9), Color("#b0a38d"), Vector3(0, turn, 0))
		stone.cyl(p - Vector3.UP * 4.0, 2.7, 2.5, 14.5, Color("#a49c87"), 10)
		b.cyl(p + Vector3.UP * 10.4, 3.3, 0.05, 4.6, Color(0.56, 0.25, 0.18), 10)
		if i % 2 == 0:
			b.cyl(p + Vector3.UP * 14.6, 0.09, 0.07, 3.4, Dressing.WOOD, 4)
			Dressing.flag(b, p + Vector3.UP * 17.8, Vector3(0.96, 0, 0.28), 3.6, 1.9, blue, Color(0.90, 0.86, 0.72), true)
	for i in 46:
		var a := r.randf() * TAU
		var p: Vector3 = at.call(a, r.randf_range(12.0, 31.0))
		var s := Vector3(r.randf_range(4.5, 6.5), r.randf_range(4.0, 7.0), r.randf_range(5.0, 7.0))
		var turn := r.randf() * TAU
		b.box(p + Vector3.UP * (s.y * 0.5 - 0.6), s, Color(0.80, 0.72, 0.58).darkened(r.randf() * 0.12), Vector3(0, turn, 0))
		b.roof(p + Vector3.UP * (s.y - 0.7), Vector3(s.x + 0.8, 3.2, s.z + 0.8), Color(0.55, 0.25, 0.18).lightened(r.randf() * 0.08), turn)
		for k in 2: b.surface(Dressing.pane()).box(p + Basis(Vector3.UP, turn) * Vector3((k - 0.5) * 2.0, s.y * 0.55 - 0.4, s.z * 0.5 + 0.03), Vector3(0.7, 0.9, 0.05), Color("#585044"), Vector3(0, turn, 0))
	var c: Vector3 = at.call(0.0, 0.0) # the keep
	stone.box(c + Vector3.UP * 8.0, Vector3(14, 22, 13), Color("#a49c87"))
	for k in 4:
		var q := c + Vector3((k % 2 * 2 - 1) * 7.0, 0, (k / 2 * 2 - 1) * 6.5)
		stone.cyl(q - Vector3.UP * 3.0, 2.5, 2.4, 29.0, Color("#b0a38d"), 10)
		b.cyl(q + Vector3.UP * 25.8, 3.1, 0.05, 5.6, Color(0.24, 0.30, 0.42), 10)
		for y in [9.0, 15.0]: b.surface(Dressing.pane()).box(q + Vector3(0, y, 2.42), Vector3(0.7, 1.5, 0.2), Color("#585044"))
	b.cyl(c + Vector3.UP * 19.0, 0.14, 0.1, 16.0, Dressing.WOOD, 5)
	Dressing.flag(b, c + Vector3.UP * 34.5, Vector3(0.96, 0, 0.28), 8.0, 4.6, blue, Color(0.90, 0.86, 0.72))
	add_child(b.node())
