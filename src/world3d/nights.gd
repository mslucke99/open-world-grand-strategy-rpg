class_name Nights extends Dungeon
## The nights themselves. They are played where a dungeon would be, so nothing else in the country can walk in on them: a beach, a ship turned over for a roof, and
## a great deal of dark. Nobody draws a sword in any of them. One job each: see content/nights.json for the words and TenNights for how you get here.
const ROOF := 11.4            # half the length of her
const WIDE := 3.1
const SEA := -0.62
const OUT := Rect2(-34, -26, 68, 46)
var id := ""
var x := {}                   # what is written about it
var me := ""                  # whom you are
var crew := {}                # id -> Actor
var bounds := OUT
var stage := ""
var over := false
var t := 0.0
var n := 0
var held := false             # a test has its finger on [E]
var night := 1.0              # how dark it is. A long watch ends in the morning
var _lines: Array = []
var _then := Callable()
var _set := {}
var _moon: DirectionalLight3D
var _was := {}

# ---------------------------------------------------------------- getting there and back
static func begin(f: Node3D, id_: String) -> void:
	var b: Dictionary = Relics.words().books[id_]
	Curtain.over(G.ui, b.title, func() -> void:
		if f.live or f.dungeon: return
		if f.talk.on(): f.talk.stop("")
		var at_: Vector2 = f.flat(f.player.position)
		var back: float = f.player.yaw
		f._go_in()
		var d := Nights.new()
		d.id = id_
		f.dungeon = d
		f.add_child(d)
		d.build(f, {"kind": "night", "pos": at_, "back": back}))
func build(field: Node3D, poi: Dictionary) -> void:
	f = field
	q = poi
	high = 90.0
	x = TenNights.words().nights[id]
	me = TenNights.who(f.world, id)
	f.spots.clear()
	f.player.guise(look(me))
	_sky()
	call("_" + id)
	f.player.vel = Vector3.ZERO
	f.player.position = Vector3(entry.x, floor_at(entry.x, entry.z), entry.z)
	f.player.yaw = entry_yaw
	f.player.rotation.y = entry_yaw
	f.player.pitch = -0.06
	f.player._camera(1.0)
func leave(learned: bool, text := "") -> void:
	if over: return
	over = true
	f.spots.clear()
	if f.talk.on(): f.talk.stop("")
	var w: World = f.world
	Curtain.over(G.ui, "", func() -> void:
		if f.dungeon != self: return
		f.player.guise({})
		f.player.carried = false
		f.player.hands = ""
		f.leave_dungeon()
		f._sky_step = -1
		if learned:
			if fmod(w.s.hour, 24.0) < 6.4: G.pass_time(6.4 - fmod(w.s.hour, 24.0))
			var fresh := TenNights.learn(w, G.hero.h, id)
			G.hero.refresh(w)
			f.talk.aside(TenNights.words().read.home)
			G.say(x.learn + ("  [C]" if fresh else ""), DB.COLORS[TenNights.skill(id)])
			if fresh:
				G.did_tell("a_night")
				G.hero.gain(TenNights.skill(id), 120.0, w)
			G.save_soon()
		else: f.talk.aside(text if text != "" else TenNights.words().read.left))
func wrong(more := "") -> void: _say([more, x.get("wrong", TenNights.words().read.wrong)] if more != "" else [x.get("wrong", TenNights.words().read.wrong)], func(): leave(false, " "))
func done(lines: Array = []) -> void: _say(lines if not lines.is_empty() else x.close, func(): leave(true))

func _process(dt: float) -> void:
	super(dt)
	if over: return
	dt = minf(dt, 0.05)
	_reading(dt)
	if has_method("_tick_" + id): call("_tick_" + id, dt)
	if f.player.position.distance_to(entry) > 400.0: leave(false)

# ---------------------------------------------------------------- saying things, one after another
func _names(s: String) -> String: return s.format(Story.names(f.world))
func _say(lines: Array, then := Callable()) -> void: # each of them waits for the last
	_lines = lines.duplicate()
	_then = then
	f.talk.line = {}
	_next()
func _next() -> void:
	if _lines.is_empty():
		var go := _then
		_then = Callable()
		if go.is_valid(): go.call()
		return
	var s: Variant = _lines.pop_front()
	if s is Array: f.talk.remark(s[0], _names(s[1]))
	elif s != " ": f.talk.aside(_names(s))
func _reading(_dt: float) -> void: if (not _lines.is_empty() or _then.is_valid()) and f.talk.line.is_empty() and not f.talk.on(): _next()
func reading() -> bool: return not _lines.is_empty() or _then.is_valid()
func _aside(s: String) -> void: # said over whatever is there, and nothing waits for it
	f.talk.line = {}
	f.talk.aside(_names(s))
func _pressed() -> bool: return held or Input.is_action_pressed("interact")
func _spot(p: Vector3, label: String, what: Callable, r := 2.4) -> void: f.spots.append({"pos": Vector3(p.x, floor_at(p.x, p.z), p.z), "r": r, "label": label, "do": what})
func _here(label: String, what: Callable) -> void: f.spots.append({"pos": f.player.position, "r": 400.0, "label": label, "do": what})
func _note(hz: float, loud := 0.4) -> void: # the bell, at any height
	if not Tones.made.has("bell") or DisplayServer.get_name() == "headless": return
	var a := AudioStreamPlayer.new()
	a.stream = Tones.made["bell"]
	a.pitch_scale = hz
	a.volume_db = linear_to_db(maxf(loud * Sfx.volume, 0.001))
	a.finished.connect(a.queue_free)
	f.add_child(a)
	a.play()

# ---------------------------------------------------------------- the place
func floor_at(px: float, pz: float) -> float:
	if _set.has("up") and Vector2(px - _set.up.x, pz - _set.up.z).length() < 2.0: return _set.up.y
	if _set.has("ice") and pz > 21.0: return maxf(_land(px, pz), SEA + 0.05)
	return maxf(_land(px, pz), SEA - 0.35)
func _land(px: float, pz: float) -> float:
	var y := -smoothstep(12.0, 40.0, pz) * 2.4 + smoothstep(16.0, 120.0, -pz) * 21.0
	var side := maxf(absf(px) - 44.0, 0.0)
	y += side * side * 0.0045 * (1.0 - smoothstep(-6.0, 34.0, pz))
	var calm := smoothstep(9.0, 26.0, Vector2(px * 0.6, pz).length())
	return y + calm * (0.28 * sin(px * 0.21 + pz * 0.13) + 0.20 * sin(px * 0.37 - pz * 0.29))
func solid_at(_x: float, _z: float) -> bool: return false
func blocks(p: Vector3) -> bool: # the camera stays under the roof if you do
	if not _set.has("roof") or absf(p.x) > ROOF - 0.4: return false
	var inside := absf(f.player.position.x) < ROOF - 0.6 and absf(f.player.position.z) < WIDE
	var k := _shell(p.x / ROOF, clampf(p.z / (WIDE * _broad(p.x / ROOF)), -1.0, 1.0))
	return inside and (p.y > k - 0.25 or p.z < -WIDE * _broad(p.x / ROOF) + 0.3)
func sees(_a: Vector3, _b: Vector3) -> bool: return true
func waypoint(_a: Vector3, b: Vector3) -> Vector3: return b
func resolve(p: Vector3, r: float) -> Vector3:
	p.x = clampf(p.x, bounds.position.x, bounds.end.x)
	p.z = clampf(p.z, bounds.position.y, bounds.end.y)
	for o in props:
		var d := Vector2(p.x - o[0], p.z - o[1])
		var gap: float = o[2] + r
		if d.length_squared() < gap * gap and d.length_squared() > 0.0001:
			d = d.normalized() * gap
			p.x = o[0] + d.x
			p.z = o[1] + d.y
	return p
func on_death(_a: Actor) -> void: pass

func _sky() -> void:
	var e: Environment = f.env
	e.background_mode = Environment.BG_SKY
	e.fog_enabled = true
	e.fog_density = 0.0016
	e.fog_sky_affect = 0.0
	_moon = DirectionalLight3D.new()
	_moon.rotation = Vector3(-0.62, 0.7, 0)
	_moon.shadow_enabled = true
	add_child(_moon)
	var s: ShaderMaterial = f.sky
	s.set_shader_parameter("cloud_cover", 0.24)
	s.set_shader_parameter("low_sun", 0.0)
	s.set_shader_parameter("bow", 0.0)
	s.set_shader_parameter("flash", 0.0)
	s.set_shader_parameter("aurora", 1.0 if id == "mere" else 0.0)
	s.set_shader_parameter("moon_phase", 0.6)
	s.set_shader_parameter("toward_moon", _moon.basis.z)
	_dark(1.0)
func _dark(k: float) -> void: # one is the middle of the night, and nought is getting light
	night = k
	var e: Environment = f.env
	var low := Color("#6f7f92").lerp(Color("#0e1626"), k)
	e.ambient_light_color = Color("#93a4b8").lerp(Color("#5a6b92"), k)
	e.ambient_light_energy = lerpf(0.75, 0.50, k)
	e.fog_light_color = low
	_moon.light_color = Color("#8ea6d8")
	_moon.light_energy = lerpf(0.10, 0.34, k)
	var s: ShaderMaterial = f.sky
	s.set_shader_parameter("horizon", low.lerp(Color("#d7a385"), (1.0 - k) * 0.5))
	s.set_shader_parameter("zenith", Color("#33496a").lerp(Color("#090e1c"), k))
	s.set_shader_parameter("clouds", Color("#8d8f98").lerp(Color("#182238"), k))
	s.set_shader_parameter("daylight", 0.0)
	s.set_shader_parameter("night", k)

var _patch := FastNoiseLite.new()
func _tone(px: float, pz: float) -> Color: # nothing grew here thicker than a thumb
	var k := clampf(0.5 + _patch.get_noise_2d(px, pz) * 0.9, 0.0, 1.0)
	var c := Color("#4a4a3c").lerp(Color("#5c5848"), k)
	if pz > 11.0: c = c.lerp(Color("#77705e"), smoothstep(11.0, 17.0, pz))
	if pz > 24.0: c = c.darkened(0.35)
	if id in ["mere", "crest", "wick"]: c = c.lerp(Color("#aab5c2"), 0.80 * smoothstep(0.22, 0.62, k + (0.25 if id == "mere" else 0.08)) * (1.0 - smoothstep(19.0, 23.0, pz)))
	return c
func _ground(b: MB) -> void:
	_patch.seed = 1300
	_patch.frequency = 0.030
	var step := 2.7
	for i in range(-50, 50):
		for j in range(-56, 19):
			var a := Vector3(i * step, 0, j * step)
			var c := [a, a + Vector3(step, 0, 0), a + Vector3(0, 0, step), a + Vector3(step, 0, step)]
			for k in 4: c[k].y = _land(c[k].x, c[k].z)
			var under := a + Vector3(step * 0.5, -60.0, step * 0.5)
			b.tri(c[0], c[1], c[2], under, _tone(a.x + 0.9, a.z + 0.9))
			b.tri(c[1], c[3], c[2], under, _tone(a.x + 1.8, a.z + 1.8))
	var r := RandomNumberGenerator.new()
	r.seed = 1300
	for i in 170: # stones, and twigs that nobody had told about trees
		var p := Vector3(r.randf_range(-60, 60), 0, r.randf_range(-90, 19))
		if absf(p.x) < 15.0 and p.z > -7.0 and p.z < 12.0: continue
		p.y = _land(p.x, p.z)
		if i % 3 == 0: b.ball(p, r.randf_range(0.15, 0.65), Color("#5f5f5a").darkened(r.randf() * 0.3), 0.6, 6)
		else: for k in 4: Models._rod(b, p, p + Vector3(r.randf_range(-0.35, 0.35), r.randf_range(0.25, 0.6), r.randf_range(-0.35, 0.35)), 0.018, 0.006, Color("#544a3c"), 4)
	for i in 34: # the country, which nobody has seen by day yet
		var a := PI + PI * (i + 0.5) / 34.0 + r.randf_range(-0.03, 0.03)
		var d := r.randf_range(260.0, 520.0)
		var tall := r.randf_range(35.0, 120.0)
		b.cyl(Vector3(cos(a) * d, -8.0, sin(a) * d), tall * 1.5, tall * 0.1, tall, Color("#1c2434").lightened(r.randf() * 0.05), 7, Vector3(0, r.randf() * 3.0, 0))
	var sheet := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(1600, 800)
	sheet.mesh = plane
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#101c2b") if not _set.has("ice") else Color("#5d7484")
	m.roughness = 0.14 if not _set.has("ice") else 0.32
	m.metallic = 0.35 if not _set.has("ice") else 0.05
	sheet.material_override = m
	sheet.position = Vector3(0, SEA, 400.0 + 14.0)
	add_child(sheet)

# ---------------------------------------------------------------- a ship, one way up or the other
func _broad(u: float) -> float: return maxf(1.0 - pow(absf(u), 2.6), 0.02)
func _shell(u: float, k: float) -> float: # how high the roof is. k: -1 at the back edge, 1 at the front, which is propped up
	return lerpf(0.55, 1.95, k * 0.5 + 0.5) + sqrt(maxf(1.0 - k * k, 0.0)) * (1.0 + 1.35 * _broad(u))
func _roof(b: MB) -> void:
	_set["roof"] = true
	var wood := Color("#6d5338")
	var p := func(u: float, k: float) -> Vector3: return Vector3(u * ROOF, _shell(u, k), k * WIDE * _broad(u))
	for i in 18:
		var u0 := -1.0 + i / 9.0
		var u1 := u0 + 1.0 / 9.0
		for j in 9:
			var k0 := -cos(PI * j / 9.0)
			var k1 := -cos(PI * (j + 1) / 9.0)
			var tone := wood.darkened(0.07 * (j % 2) + 0.05 * (i % 2))
			var c := [p.call(u0, k0), p.call(u1, k0), p.call(u1, k1), p.call(u0, k1)]
			var in_ := Vector3(u0 * ROOF, 1.0, 0)
			for v: Array in [[0, 1, 2], [0, 2, 3]]:
				b.tri(c[v[0]], c[v[1]], c[v[2]], in_, tone)
				b.tri(c[v[0]] * Vector3(1, 0.985, 0.97), c[v[1]] * Vector3(1, 0.985, 0.97), c[v[2]] * Vector3(1, 0.985, 0.97), c[v[0]] + (c[v[0]] - in_) * 8.0, tone.darkened(0.18))
	for i in 11: # her ribs, from where you are lying
		var u := -0.84 + i * 0.168
		for j in 8:
			var a: Vector3 = p.call(u, -cos(PI * (j + 0.3) / 8.6)) * Vector3(1, 0.965, 0.93)
			var z: Vector3 = p.call(u, -cos(PI * (j + 1.3) / 8.6)) * Vector3(1, 0.965, 0.93)
			Models._rod(b, a, z, 0.06, 0.06, wood.darkened(0.28), 5)
	for i in 14: # her keel
		var a := Vector3(ROOF * (-0.98 + i * 0.14), _shell(-0.98 + i * 0.14, 0) + 0.06, 0)
		var z := Vector3(ROOF * (-0.84 + i * 0.14), _shell(-0.84 + i * 0.14, 0) + 0.06, 0)
		b.box((a + z) * 0.5, Vector3(a.distance_to(z) + 0.05, 0.26, 0.22), wood.darkened(0.2), Vector3(0, 0, atan2(z.y - a.y, z.x - a.x)))
	for u: float in [-0.78, -0.42, 0.42, 0.78]:
		var top: Vector3 = p.call(u, 0.98)
		b.cyl(Vector3(top.x, 0, top.z), 0.09, 0.08, top.y, wood.darkened(0.1), 6)
		props.append([top.x, top.z, 0.12])
	for i in 15:
		var px := -ROOF + 0.8 + i * (ROOF * 2.0 - 1.6) / 14.0
		var pz := -WIDE * _broad(px / ROOF)
		b.box(Vector3(px, 0.28, pz), Vector3(1.62, 0.62, 0.34), Color("#5f5b52").darkened(0.05 * (i % 3)), Vector3(0, 0.05 * (i % 3) - 0.05, 0))
		props.append([px, pz, 0.62])
	for s: float in [-1.0, 1.0]: # an eye, upside down
		b.ball(Vector3(8.8, 2.05, 1.72 * s), 0.30, Color("#d9d2bf"), 0.7)
		b.ball(Vector3(8.9, 2.05, 1.92 * s), 0.14, Color("#26303a"))
func _fire(b: MB, p := Vector3(0, 0, 0.6), pot := true) -> void:
	for k in 9: b.ball(p + Vector3(cos(k * 0.7), 0.06, sin(k * 0.7)) * 0.62, 0.15, Color("#6d675e").darkened(0.06 * (k % 3)), 0.8, 5)
	for k in 4: b.box(p + Vector3(0, 0.10, 0), Vector3(0.82, 0.10, 0.12), Color("#3a2c22"), Vector3(0, k * 0.8, 0))
	f.ambience.flame(self, p + Vector3.UP * 0.12, 0.8, false)
	lamp(p + Vector3.UP * 0.95, Color(1.0, 0.62, 0.32), 15.0, 2.3, true)
	props.append([p.x, p.z, 0.62])
	if not pot: return
	for k in 3: Models._rod(b, p + Vector3(cos(k * 2.1) * 0.75, 0, sin(k * 2.1) * 0.75), p + Vector3(0, 1.75, 0), 0.03, 0.03, Color("#5a452f"), 5)
	Models._rod(b, p + Vector3(0, 0.95, 0), p + Vector3(0, 1.72, 0), 0.012, 0.012, Color("#33363a"), 4)
	b.cyl(p + Vector3(0, 0.55, 0), 0.24, 0.34, 0.40, Color("#25272a"), 10)
	b.cyl(p + Vector3(0, 0.90, 0), 0.31, 0.31, 0.03, Color("#8a7a4a"), 10)
func _bed(b: MB, p: Vector3, col := Color("#6a6258")) -> void:
	b.box(p + Vector3.UP * 0.06, Vector3(0.86, 0.12, 1.9), Color("#7c7258"))
	b.box(p + Vector3(0, 0.15, 0.25), Vector3(0.80, 0.08, 1.35), col)
	b.box(p + Vector3(0, 0.18, -0.74), Vector3(0.5, 0.12, 0.26), Color("#8d8570"))
func look(k: String) -> Dictionary: return TenNights.words().crew[k]
func _one(k: String, p: Vector3, face: Vector3, hands := "") -> Actor:
	var a: Actor = f.spawn("militia", -1, Vector3(p.x, floor_at(p.x, p.z), p.z))
	Cast.dress(a, look(k))
	a.calm = true
	a.slot = 1
	a.post = a.position
	a.hands = hands
	a.rotation.y = atan2(p.x - face.x, p.z - face.z)
	a.set_meta("cast", "night")
	crew[k] = a
	return a
func _abed(k: String, bed: Vector3) -> Actor: # on their side, with their head at the wall
	var a := _one(k, bed + Vector3(0.24, 0, 0.92), bed + Vector3(-3, 0, 0.92), "lie")
	a.lift = 0.10
	return a
func _put(b: MB) -> Node3D:
	var m := b.node()
	add_child(m)
	return m

# ---------------------------------------------------------------- Dale: Feet
func _dale() -> void:
	var b := MB.new()
	_ground(b)
	_roof(b)
	_fire(b, Vector3(-0.6, 0, 0.9))
	var i := 0
	for k in TenNights.ORDER:
		if k in [me, "reach", "wick"]: continue
		var p := Vector3([-8.2, -6.4, -4.6, 5.8, 7.6, -2.9, 9.0][i % 7], 0, -1.25 if i % 7 != 6 else -0.6)
		_bed(b, p, Color(look(k).coat).darkened(0.25))
		_abed(k, p)
		i += 1
	var at_ := Vector3(2.7, 0, -0.9)
	_bed(b, at_, Color("#5a6a5a"))
	_abed("reach", at_)
	_set["bed"] = at_
	_put(b)
	_set["boot"] = Node3D.new() # two halves, and what he has tied it with
	add_child(_set.boot)
	_set["halves"] = []
	for s: float in [-1.0, 1.0]:
		var half := MB.new()
		half.box(Vector3(0.05 * s, 0.0, -0.10), Vector3(0.095, 0.16, 0.44), Color("#4a3628")) # the leg of it, along the bed
		half.box(Vector3(0.05 * s, 0.07, 0.16), Vector3(0.095, 0.30, 0.13), Color("#3d2c20")) # and the foot, which points up
		half.box(Vector3(0.05 * s, -0.02, 0.24), Vector3(0.10, 0.17, 0.05), Color("#241a14"))
		var hinge := half.node()
		_set.boot.add_child(hinge)
		_set.halves.append(hinge)
	_set["ties"] = []
	for k in 7:
		var tie := MB.new()
		tie.box(Vector3(0, 0.095, 0.10 - k * 0.062), Vector3(0.12, 0.014, 0.016), Color("#cbb98a"), Vector3(0, 0.35 * (1.0 if k % 2 else -1.0), 0))
		var bit := tie.node()
		_set.boot.add_child(bit)
		_set.ties.append(bit)
	_set.boot.position = at_ + Vector3(0.02, 0.36, 1.02)
	entry = Vector3(-3.4, 0, 1.9)
	entry_yaw = atan2(entry.x - at_.x, entry.z - at_.z)
	bounds = Rect2(-10.5, -2.4, 21.0, 9.0)
	_say(x.open, func():
		stage = "walk"
		_spot(at_ + Vector3(0, 0, 1.7), x.kneel, _kneel))
func _kneel() -> void:
	f.spots.clear()
	stage = "cut"
	t = 0.0
	var a: Actor = crew.reach
	if is_instance_valid(a): # it is the foot on top
		var legs: Array = ["leg_l", "leg_r"].map(func(k): return a.model.get_node(k))
		var leg: Node3D = legs[0] if legs[0].global_position.y > legs[1].global_position.y else legs[1]
		var foot: Vector3 = leg.global_position + (leg.global_basis * Vector3.DOWN).normalized() * 0.70
		_set.boot.position = foot - global_position + Vector3(0, 0.02, 0.02)
		_set.boot.scale = Vector3.ONE * 0.86
		_set["shin"] = leg
	_set["cut"] = 0.0
	_set["stirs"] = 0
	_set["late"] = 0.0
	_hold_still(_set.bed + Vector3(-0.35, 0, 1.95), _set.bed + Vector3(0.05, 0.2, 0.9), -0.62)
	eye = f.player.position + Vector3(0, 1.10, 0)
	lens = 50.0
	lamp(_set.bed + Vector3(-0.7, 1.0, 1.5), Color(1.0, 0.70, 0.42), 4.0, 0.9, true)
	f.player.hands = "pull"
	_aside(x.how)
	_here("Cut", func(): pass)
func _hold_still(p: Vector3, to: Vector3, pitch: float) -> void: # you are where the job is
	f.player.carried = true
	f.player.vel = Vector3.ZERO
	f.player.position = Vector3(p.x, floor_at(p.x, p.z), p.z)
	f.player.yaw = atan2(p.x - to.x, p.z - to.z)
	f.player.rotation.y = f.player.yaw
	f.player.pitch = pitch
func breathing() -> float: # out is above nought
	return sin(t * TAU / 5.2 - 0.6)
func _tick_dale(dt: float) -> void:
	if stage != "cut": return
	t += dt
	var a: Actor = crew.reach
	if is_instance_valid(a): a.model.scale = Vector3(1, 1, 1) * Vector3(1.0 - 0.035 * breathing(), 1.0, 1.0 - 0.055 * breathing())
	if fmod(t + dt, 5.2) < fmod(t, 5.2): Sfx.play("breath_out")
	var out := breathing() > -0.12
	if not _pressed():
		_set.late = 0.0
		return
	if out:
		_set.late = 0.0
		var was := int(_set.cut)
		_set.cut += dt / 1.75
		for k in 2: _set.halves[k].rotation.z = 0.10 * _set.cut * (1.0 if k == 0 else -1.0)
		if int(_set.cut) > was:
			_set.ties[mini(was, 6)].visible = false
			Sfx.play("pin")
			_aside(x.cuts[mini(was, x.cuts.size() - 1)])
		if _set.cut >= x.cuts.size(): _boot_off()
		return
	_set.late += dt
	if _set.late < 0.55: return
	_set.late = -1.6
	_set.stirs += 1
	if _set.stirs >= 3:
		stage = "woken"
		f.spots.clear()
		if is_instance_valid(a):
			a.hands = "sit"
			a.model.rotation = Vector3.ZERO
			a.rotation.y = PI
		wrong(x.wakes)
	else: _aside(x.stirs[_set.stirs - 1])
func _boot_off() -> void:
	stage = "wash"
	f.spots.clear()
	var foot_at: Vector3 = _set.boot.position
	_set.boot.position = _set.bed + Vector3(0.75, 0.10, 1.25)
	_set.boot.rotation = Vector3(0, 0.6, 0)
	var foot := MB.new()
	foot.box(Vector3(0, 0, -0.06), Vector3(0.09, 0.10, 0.34), Color("#8d7f6c"))
	foot.box(Vector3(0, 0.09, 0.13), Vector3(0.09, 0.22, 0.08), Color("#b58a70"))
	for k in 5: foot.ball(Vector3(-0.036 + 0.018 * k, 0.21 - 0.006 * k, 0.13), 0.013, Color("#4d4250") if k > 2 else Color("#b58a70"))
	_put(foot).position = foot_at
	if _set.has("shin") and is_instance_valid(_set.shin): _set.shin.visible = false
	_here(x.wash, func():
		f.spots.clear()
		f.player.hands = "rub"
		done())

# ---------------------------------------------------------------- Fell: The Haul
const SHORE := 27.0
func _fell() -> void:
	var b := MB.new()
	_ground(b)
	for i in 6: b.cyl(Vector3(-2.4, _land(0, 9.0 + i * 3.0) + 0.12, 9.0 + i * 3.0), 0.14, 0.14, 4.8, Color("#6a4f35"), 7, Vector3(0, 0, -PI / 2))
	_put(b)
	lamp(Vector3(5.0, 1.6, 7.0), Color(1.0, 0.70, 0.40), 14.0, 1.9, true)
	var l := MB.new()
	l.cyl(Vector3(5.0, 0, 7.0), 0.04, 0.04, 1.5, Color("#5a452f"), 5)
	l.surface(Dressing.pane()).box(Vector3(5.0, 1.6, 7.0), Vector3(0.18, 0.24, 0.18), Color("#ffca7a"))
	_put(l)
	Dressing.glow(2.3)
	var s := MB.new()
	Occasion._ship(s, Vector3.ZERO, PI / 2)
	_set["ship"] = _put(s)
	_set["at"] = 0.0
	_ship_to(0.0)
	var i := 0
	for k in TenNights.ORDER:
		if k == me: continue
		_one(k, Vector3(0.62 if i % 2 else -0.62, 0, 9.6 - i * 1.15), Vector3(0, 0, 40), "")
		i += 1
	_set["rope"] = _put(MB.new().box(Vector3(0, 0, 0), Vector3(0.07, 0.07, 1.0), Color("#b9a67a")))
	_pull_rope()
	entry = Vector3(3.4, 0, 9.4)
	entry_yaw = PI + 0.5
	bounds = Rect2(-7, -4, 14, 17)
	_say(x.open, func():
		stage = "walk"
		_spot(Vector3(0, 0, 11.0), x.take, _take_rope, 2.8))
func _ship_to(k: float) -> void: # from floating to the top of the beach
	var z := lerpf(SHORE + 7.0, 27.5, k)
	_set.ship.position = Vector3(0, lerpf(SEA - 2.3, _land(0, 20.0) - 1.15, k), z)
	_set.ship.rotation.x = -0.05 * (1.0 - k)
func _pull_rope() -> void:
	var a := Vector3(0, 1.0, -0.6)
	var z: Vector3 = _set.ship.position + Vector3(0, 3.4, -11.6)
	_set.rope.position = (a + z) * 0.5
	_set.rope.look_at_from_position((a + z) * 0.5, z, Vector3.UP)
	_set.rope.scale = Vector3(1, 1, a.distance_to(z))
func _take_rope() -> void:
	f.spots.clear()
	_hold_still(Vector3(0.55, 0, 11.2), Vector3(0, 0.6, 30), -0.02)
	f.player.hands = "both"
	for a in crew.values(): if is_instance_valid(a): a.hands = "both"
	stage = "count"
	t = -2.2
	_set["ups"] = 0
	_set["said"] = -1
	_set["down"] = true
	_aside(x.how)
	_here("Heave", func(): _set["hit"] = true)
func _lean(k: float) -> void:
	for a in crew.values() + [f.player]: if is_instance_valid(a): a.model.rotation.x = 0.30 * k
func _tick_fell(dt: float) -> void:
	_pull_rope()
	match stage:
		"count":
			t += dt
			var beat := floori(t / 0.85)
			if t > 0.0 and beat != _set.said and beat < 3:
				_set.said = beat
				f.talk.line = {}
				f.talk.remark("You", x.count[beat])
				f.talk.line.t = 0.8
				_note([0.6, 0.6, 0.9][beat], 0.10)
			if held and beat == 2 and fmod(t, 0.85) > 0.12: _set["hit"] = true
			if _set.get("hit", false):
				_set.hit = false
				if t > 0.85 * 2.0 - 0.22 and t < 0.85 * 2.0 + 0.75: _heave()
				elif t > 0.3: _slip()
			elif t > 0.85 * 2.0 + 0.80: _slip()
		"heave":
			t += dt
			_lean(sin(minf(t / 1.1, 1.0) * PI))
			_ship_to(lerpf(_set.from, _set.at, smoothstep(0.1, 1.0, t)))
			if t > 3.0:
				if _set.ups == 4: _change()
				elif _set.ups >= x.up.size(): _up()
				else: _again()
		"slip":
			t += dt
			_ship_to(lerpf(_set.from, _set.at, smoothstep(0.0, 1.4, t)))
			if t > 3.4: _again()
		"hold":
			t += dt
			f.player.shake = maxf(f.player.shake, 0.10 + 0.03 * t)
			_lean(0.5 + 0.35 * sin(t * 7.0) * 0.1 + t * 0.05)
			var i := int(t / 1.9)
			if i != _set.said and i < x.alone.size():
				_set.said = i
				_aside(x.alone[i])
				var off: Array = crew.values()
				for k in 2: if i * 2 + k < off.size() and is_instance_valid(off[i * 2 + k]):
					off[i * 2 + k].hands = "wring"
					off[i * 2 + k].model.rotation.x = 0.0
			if not _pressed():
				_set.gap = _set.get("gap", 0.0) + dt
				if _set.gap > (0.9 if t > 1.6 else 4.0):
					stage = "slip"
					t = 0.0
					_set["from"] = _set.at
					_set.at = maxf(_set.at - 0.30, 0.0)
					_set.ups = 2
					_aside(x.drop)
			else: _set["gap"] = 0.0
			if t > 1.9 * x.alone.size():
				for a in crew.values(): if is_instance_valid(a): a.hands = "both"
				_aside(x.got)
				stage = "got"
				t = 0.0
		"got":
			t += dt
			if t > 2.4: _again()
func _again() -> void:
	stage = "count"
	t = -0.7
	_set.said = -1
	_set["hit"] = false
	_lean(0.0)
func _heave() -> void:
	_set["from"] = _set.at
	_set.ups += 1
	_set.at = minf(_set.ups / float(x.up.size()), 1.0)
	stage = "heave"
	t = 0.0
	f.player.shake = 0.5
	Sfx.play("creak")
	_aside(x.up[_set.ups - 1])
func _slip() -> void:
	_set["from"] = _set.at
	_set.at = maxf(_set.at - 0.05, 0.0)
	stage = "slip"
	t = 0.0
	_set["misses"] = _set.get("misses", 0) + 1
	_aside(x.miss[_set.misses % x.miss.size()])
func _change() -> void:
	stage = "hold"
	t = -1.2
	_set.said = -1
	_set["gap"] = 0.0
	_aside(x.change)
func _up() -> void:
	stage = "end"
	f.spots.clear()
	_lean(0.0)
	for a in crew.values(): if is_instance_valid(a): a.hands = "sit"
	f.player.hands = "sit"
	done()

# ---------------------------------------------------------------- Reach: Nothing to Report
func _reach() -> void:
	var b := MB.new()
	_ground(b)
	_roof(b)
	_fire(b)
	var o := Vector3(4.0, 0, -34.0)
	o.y = _land(o.x, o.z)
	b.cyl(o, 0.26, 0.16, 13.2, Color("#8a7048"), 9)
	b.cyl(o + Vector3.UP * 12.0, 0.95, 1.15, 0.16, Color("#7a6040"), 10)
	for k in 10: b.cyl(o + Vector3(cos(k * TAU / 10) * 1.1, 12.1, sin(k * TAU / 10) * 1.1), 0.025, 0.025, 0.62, Color("#7a6040"), 4)
	for k in 10: Models._rod(b, o + Vector3(cos(k * TAU / 10) * 1.1, 12.7, sin(k * TAU / 10) * 1.1), o + Vector3(cos((k + 1) * TAU / 10) * 1.1, 12.7, sin((k + 1) * TAU / 10) * 1.1), 0.02, 0.02, Color("#a3916a"), 4)
	for k in 3: Models._rod(b, o + Vector3(cos(k * 2.1) * 5.0, 0.2, sin(k * 2.1) * 5.0), o + Vector3.UP * 11.8, 0.02, 0.02, Color("#a3916a"), 4)
	_put(b)
	_set["up"] = o + Vector3.UP * 12.2
	var s := MB.new()
	s.box(Vector3(0, 0.4, 0), Vector3(1.5, 0.8, 5.4), Color("#54402c"))
	s.cyl(Vector3(0, 0.6, 0.4), 0.08, 0.05, 6.4, Color("#8a7048"), 6)
	s.tri(Vector3(0, 6.6, 0.4), Vector3(0, 1.4, 0.4), Vector3(0, 1.6, -3.6), Vector3(9, 0, 0), Color("#efe6d0"))
	s.tri(Vector3(0, 6.6, 0.4), Vector3(0, 1.4, 0.4), Vector3(0, 1.6, -3.6), Vector3(-9, 0, 0), Color("#efe6d0"))
	s.box(Vector3(0, 3.0, -0.9), Vector3(0.10, 0.9, 0.8), Color("#a86a4a"))
	_set["sail"] = _put(s)
	eye = _set.up + Vector3(0, 1.62, 0)
	_set["lit"] = OmniLight3D.new()
	_set.lit.light_energy = 2.2
	_set.lit.omni_range = 16.0
	_set.lit.position = Vector3(3.4, 4.5, 0)
	_set.sail.add_child(_set.lit)
	_dark(0.42)
	entry = _set.up
	bounds = Rect2(o.x - 0.62, o.z - 0.62, 1.24, 1.24)
	t = 0.0
	_sail()
	entry_yaw = atan2(entry.x - _set.sail.position.x, entry.z - _set.sail.position.z)
	_say([x.open_other[0], x.open_other[1]] if me == "hallow" else x.open, func():
		stage = "watch"
		t = 0.0
		_set["said"] = -1
		_set["away"] = 0.0
		_set["blinks"] = 0
		_aside(x.how))
const WATCH := 46.0
func _sail() -> void:
	var k := clampf(t / WATCH, 0.0, 1.0)
	_set.sail.position = Vector3(-26.0 - 330.0 * k * k, SEA, 52.0 + 640.0 * pow(k, 1.6))
	_set.sail.rotation = Vector3(0.03 * sin(t * 1.3), -0.5, 0.05 * sin(t * 0.9))
	_set.sail.scale = Vector3.ONE * (1.0 if k < 0.93 else lerpf(1.0, 0.05, (k - 0.93) / 0.07))
	_set.lit.light_energy = 2.2 * (1.0 - k)
	lens = lerpf(56.0, 15.0, sqrt(k)) if stage == "watch" else move_toward(lens, 56.0, 0.6) # it is not that it gets nearer
func off() -> float: # how far from it you are looking
	var to: Vector3 = (_set.sail.position + Vector3.UP * 3.0 - f.player.cam.position).normalized()
	return to.angle_to(-f.player.cam.basis.z)
func _tick_reach(dt: float) -> void:
	if stage != "watch":
		if stage == "": t += dt * 0.12
		_sail()
		return
	var away := off() > maxf(deg_to_rad(lens) * 0.42, 0.13)
	_set.away = _set.away + dt if away else 0.0
	if _set.away > 5.0:
		stage = "lost"
		return wrong(x.lost)
	if away:
		if _set.away > 1.0 and not _set.get("told", false):
			_set["told"] = true
			_aside(x.away)
		return
	_set["told"] = false
	t += dt
	_sail()
	_dark(lerpf(0.42, 1.0, t / WATCH))
	var i := int(t / WATCH * x.far.size() * 0.999)
	if i != _set.said and i < x.far.size() and f.talk.line.is_empty():
		_set.said = i
		_aside(x.far[i])
	if t < WATCH: return
	stage = "gone"
	_set.sail.visible = false
	_say([x.gone], func():
		stage = "down"
		_here(x.down, _soup))
func _soup() -> void:
	f.spots.clear()
	stage = "soup"
	Curtain.over(G.ui, "", func() -> void:
		if f.dungeon != self: return
		_set.erase("up")
		eye = Vector3.INF
		bounds = Rect2(-10.5, -2.4, 21.0, 9.0)
		_table(["wick", "burn"])
		var p := Vector3(0.4, 0, 3.6)
		f.player.position = p
		f.player.vel = Vector3.ZERO
		f.player.yaw = 0.05
		f.player.rotation.y = 0.05
		f.player.pitch = -0.08
		_telling(x.soup, {"told": func(): done(), "truth": func(): wrong()}, "wick"))
func _telling(scene: Dictionary, acts_: Dictionary, first: String) -> void:
	var who_ := {}
	for k in scene.who: if crew.has(k): who_[k] = crew[k]
	f.talk.begin("a_night", scene, who_, crew[first].position, {}.merged(_after(acts_)), Callable(), {"names": Story.names(f.world), "facts": {}})
func _after(acts_: Dictionary) -> Dictionary: # an act that ends the scene waits until the talk has let go
	var out := {}
	for k in acts_: out[k] = func():
		f.talk.stop("")
		acts_[k].call()
	return out
func _table(first: Array) -> void: # everybody who is left, round the fire
	var list: Array = first + TenNights.about(f.world).filter(func(k): return not k in first and k != me)
	list = list.filter(func(k): return k != me)
	for i in list.size():
		var a := deg_to_rad([-62, -28, -96, 4, -128, 34, 62, -150, 88, 110][i])
		var p := Vector3(cos(a - PI / 2 + deg_to_rad(28)) * 2.35, 0, 0.6 + sin(a - PI / 2 + deg_to_rad(28)) * 1.75)
		_one(list[i], p, Vector3(0, 0, 0.6), "sit")

# ---------------------------------------------------------------- Holt: Ten Beds
const POST := Vector3(9.9, 0, 0.0)
func _holt() -> void:
	var b := MB.new()
	_ground(b)
	_roof(b)
	_fire(b, Vector3(0, 0, 0.6))
	Dressing.woodpile(b, Vector3(12.6, 0, 8.2), 0.4, 2.4)
	for i in 9: b.box(Vector3(10.4 + 0.02 * (i % 3), 0.10 + 0.07 * i, 7.0), Vector3(2.6, 0.06, 0.30), Color("#a08458").darkened(0.05 * (i % 3)), Vector3(0, 0.1 * sin(i * 2.0), 0))
	for s: float in [-0.8, 0.8]: b.box(Vector3(8.0 + s, 0.42, 9.6), Vector3(0.10, 0.84, 0.7), Color("#7a5c3e"))
	_put(b)
	var l := MB.new()
	l.cyl(Vector3(11.8, 0, 5.4), 0.04, 0.04, 1.9, Color("#5a452f"), 5)
	l.surface(Dressing.pane()).box(Vector3(11.8, 2.0, 5.4), Vector3(0.18, 0.24, 0.18), Color("#ffca7a"))
	_put(l)
	Dressing.glow(2.3)
	lamp(Vector3(11.8, 2.1, 5.4), Color(1.0, 0.70, 0.40), 15.0, 2.0, true)
	props.append([10.4, 7.0, 1.2])
	for k in ["fell", "haven", "crest", "mere"]: if k in TenNights.about(f.world): _one(k, Vector3({"fell": -6.4, "haven": -2.6, "crest": 3.0, "mere": 5.6}[k], 0, -1.1), Vector3(0, 0, 0.6), "sit" if k != "crest" else "lie")
	entry = Vector3(7.2, 0, 7.4)
	entry_yaw = atan2(entry.x - 10.4, entry.z - 5.0)
	bounds = Rect2(-16, -3, 32, 21)
	_say(x.open, func():
		stage = "door"
		_boards())
func _boards() -> void: # there and back, with something on your shoulder
	f.spots.clear()
	_spot(Vector3(9.0, 0, 7.0), x.take, _lift, 2.6)
func _lift() -> void:
	f.spots.clear()
	f.player.hands = "both"
	Sfx.play("knock")
	var m := MB.new()
	for i in 1 if stage != "beds" else 3: m.box(Vector3(0.25, 1.30 + i * 0.07, -0.2), Vector3(0.28, 0.06, 2.4), Color("#a08458").darkened(0.05 * i))
	_set["plank"] = m.node()
	f.player.model.add_child(_set.plank)
	if stage == "beds":
		var a := _bed_at(n * 2)
		_spot(Vector3(a.x, 0, a.z) * 0.72 + Vector3(0, 0, 0.17), x.lay, _lay, 3.0)
	else: _spot(POST + Vector3(0.6, 0, 1.6), x.put, _hang, 3.0)
func _down() -> void:
	f.player.hands = ""
	if _set.has("plank") and is_instance_valid(_set.plank): _set.plank.queue_free()
	_set.erase("plank")
	f.spots.clear()
	for i in 3: f.get_tree().create_timer(0.1 + i * 0.32).timeout.connect(func(): if is_instance_valid(f): Sfx.play("knock"))
func _hang() -> void:
	_down()
	var m := MB.new()
	var wood := Color("#a08458")
	if stage == "small":
		m.box(Vector3(6.6, 0.32, 3.05), Vector3(0.42, 0.62, 0.06), wood.lightened(0.06))
		m.box(Vector3(6.6, 0.66, 3.05), Vector3(0.56, 0.08, 0.10), wood.darkened(0.2))
		for s: float in [-0.25, 0.25]: m.box(Vector3(6.6 + s, 0.33, 3.05), Vector3(0.07, 0.66, 0.10), wood.darkened(0.2))
		m.ball(Vector3(6.74, 0.34, 3.10), 0.03, Color("#33363a"))
		_put(m)
		if crew.has("wick") and is_instance_valid(crew.wick): crew.wick.post = Vector3(6.6, 0, 3.9)
		_say([x.small, x.paper], func():
			stage = "beds"
			n = 0
			_boards())
		return
	match n:
		0: m.box(POST + Vector3(0, 0.95, 1.25), Vector3(0.16, 1.9, 0.16), wood.darkened(0.1))
		1: m.box(POST + Vector3(0, 0.95, 0.05), Vector3(0.18, 1.96, 0.14), wood.darkened(0.25))
		2:
			for i in 4: m.box(POST + Vector3(0.02, 0.92, 0.22 + i * 0.28), Vector3(0.07, 1.74, 0.26), wood.darkened(0.05 * (i % 2)))
			for y: float in [0.45, 1.45]: m.box(POST + Vector3(0.08, y, 0.65), Vector3(0.06, 0.12, 1.1), wood.darkened(0.2))
	_put(m)
	if n == 2: Sfx.play("creak")
	n += 1
	if n < 3:
		_aside(x.door[n - 1])
		_boards()
		return
	_one("wick", Vector3(7.4, 0, 4.4), Vector3(9.0, 0, 6.0), "hide")
	_say([x.door[2]] + x.asks, func():
		stage = "small"
		_boards())
func _bed_at(i: int) -> Vector3: # {x, turn in y, z}: a ring of them, feet to the fire. The fire is in the yard, for now
	var a := TAU * i / 10.0 + 0.3
	return Vector3(-9.0 + cos(a) * 3.6, a, 9.0 + sin(a) * 3.6)
func _lay() -> void:
	_down()
	var m := MB.new()
	for j in 2:
		var i := n * 2 + j
		var q_ := _bed_at(i)
		var long := 2.0 if i != 9 else 1.35
		var o := Vector3(-9.0, 0, 9.0)
		var out := Vector3(cos(q_.y), 0, sin(q_.y))
		var c := o + out * (2.5 + long * 0.5)
		c.y = _land(c.x, c.z)
		m.box(c + Vector3.UP * 0.20, Vector3(0.72, 0.36, long), Color("#a08458").darkened(0.06 * (i % 2)), Vector3(0, PI / 2 - q_.y, 0))
		m.box(c + Vector3.UP * 0.40, Vector3(0.80, 0.06, long + 0.08), Color("#b39a68"), Vector3(0, PI / 2 - q_.y, 0))
	_put(m)
	n += 1
	if n < 5:
		_aside(x.beds[n - 1])
		_boards()
		return
	stage = "end"
	_say([x.beds[4]], func(): _spot(POST + Vector3(0.6, 0, 1.6), "Stand in the door", func():
		f.spots.clear()
		var fire := MB.new()
		_fire(fire, Vector3(-9.0, _land(-9.0, 9.0), 9.0), false)
		_put(fire)
		_hold_still(POST + Vector3(0.9, 0, 0.65), Vector3(-9.0, 0.8, 9.0), -0.10)
		done(), 3.0))

# ---------------------------------------------------------------- Burn: The Pot
func _burn() -> void:
	var b := MB.new()
	_ground(b)
	_roof(b)
	_fire(b)
	_put(b)
	_table([])
	_set["left"] = 12
	_set["had"] = {}
	_set["bowl"] = 0
	entry = Vector3(0.5, 0, 3.4)
	entry_yaw = 0.0
	bounds = Rect2(-10.5, -2.4, 21.0, 9.0)
	for k in crew: crew[k].hands = "sit"
	_say(x.open, func():
		stage = "serve"
		_ladle())
func _ladle() -> void:
	f.spots.clear()
	var pot := Vector3(0, 0, 1.35)
	var without: Array = crew.keys().filter(func(k): return not _set.had.has(k))
	if _set.bowl == 0 and (_set.left == 0 or without.is_empty()):
		_spot(pot, x.own, _own, 3.4)
		if _set.left > 0: _spot(Vector3(0, 0, -0.3), x.eat, _eat, 2.0)
		return
	if _set.bowl == 0: _spot(pot, x.half, _dip, 2.4)
	elif _set.bowl == 1 and _set.left > 0: _spot(pot, x.more, _dip, 2.0)
	if _set.bowl > 0: for k in without:
		var a: Actor = crew[k]
		if is_instance_valid(a): _spot(a.position, x.give.format({"name": Tale.crew(k)[0]}), _give.bind(k), 2.3)
func _dip() -> void:
	_set.bowl += 1
	_set.left -= 1
	f.player.hands = "hold"
	Sfx.play("coin")
	if _set.left == 0: _aside(x.empty)
	_ladle()
func _give(k: String) -> void:
	_set.had[k] = _set.bowl
	_aside(x[("full_" if _set.bowl > 1 else "half_")][k])
	var a: Actor = crew[k]
	a.mien = "glad" if _set.bowl > 1 else "wry"
	var m := MB.new()
	m.cyl(Vector3.ZERO, 0.07, 0.13, 0.09, Color("#8a6a48"), 9)
	m.cyl(Vector3(0, 0.06 + 0.02 * _set.bowl, 0), 0.10, 0.10, 0.015, Color("#c0a860"), 9)
	_put(m).position = a.position + Basis(Vector3.UP, a.rotation.y) * Vector3(0.0, 0.42, -0.42)
	_set.bowl = 0
	f.player.hands = ""
	_ladle()
func _own() -> void:
	f.spots.clear()
	stage = "end"
	f.player.hands = "hold"
	if crew.keys().any(func(k): return not _set.had.has(k)): return wrong(x.without)
	done()
func _eat() -> void:
	f.spots.clear()
	stage = "end"
	f.player.hands = "feed"
	wrong(x.ate)

# ---------------------------------------------------------------- Mere: Soundings
const ROWS := 9
const CELL := 4.4
func _mere() -> void:
	_set["ice"] = true
	var b := MB.new()
	_ground(b)
	_roof(b)
	_fire(b)
	var r := RandomNumberGenerator.new()
	r.seed = 1301
	for i in 90: # old cracks, and new snow
		var p := Vector3(r.randf_range(-60, 60), SEA + 0.03, r.randf_range(24, 120))
		if i % 3: b.box(p, Vector3(r.randf_range(2.0, 9.0), 0.02, 0.05), Color("#8fa6b4"), Vector3(0, r.randf() * PI, 0))
		else: b.cyl(p, r.randf_range(0.8, 3.0), r.randf_range(0.5, 2.0), 0.05, Color("#a9b8c6"), 9)
	b.cyl(Vector3(0, SEA, _row(ROWS) + 3.0), 0.05, 0.04, 2.6, Color("#5a452f"), 5)
	b.box(Vector3(0.4, SEA + 2.3, _row(ROWS) + 3.0), Vector3(0.8, 0.5, 0.03), Color("#a8402f"))
	_put(b)
	r.seed = hash([f.world.s.seed, f.world.s.hour, "ice"])
	_set["safe"] = []
	var lane := 1
	for i in ROWS:
		lane = clampi(lane + r.randi_range(-1, 1), 0, 2)
		_set.safe.append(lane)
	for i in 3:
		var k: String = ["haven", "holt", "dale"][i]
		if k in TenNights.about(f.world): _one(k, Vector3(-0.9 + i * 0.9, 0, 17.0 - i * 1.4), Vector3(0, 0, 60), "tuck" if i < 2 else "both")
	entry = Vector3(0.4, 0, 19.0)
	entry_yaw = PI
	bounds = Rect2(-7.0, 14.0, 14.0, _row(ROWS) + 6.0 - 14.0)
	_set["row"] = -1
	_set["cracks"] = 0
	_set["path"] = [Vector3(0, 0, 21.0)]
	_say(x.open, func():
		stage = "walk"
		lamp(Vector3(0, 1.2, 21), Color(1.0, 0.72, 0.42), 12.0, 1.6, true)
		_set["glim"] = _lamps[-1][0]
		_aside(x.how)
		_here(x.tap, _tap))
func _row(i: int) -> float: return 25.0 + i * CELL
func _cell(p: Vector3) -> Vector2i: return Vector2i(clampi(floori((p.x + CELL * 1.5) / CELL), -1, 3), floori((p.z - _row(0) + CELL * 0.5) / CELL)) # lane, row
func good(c: Vector2i) -> bool: # what will bear you
	if c.y < 0 or c.y >= ROWS: return true
	return c.x == _set.safe[c.y] or c.y + 1 < ROWS and c.x == _set.safe[c.y + 1] # and you can always get from one to the next
func _tap() -> void:
	var at_: Vector3 = f.player.position + Vector3(-sin(f.player.yaw), 0, -cos(f.player.yaw)) * 3.2
	var c := _cell(at_)
	f.player.swing(0.3)
	if c.y < 0: return Sfx.play("knock")
	var ok_ := good(c)
	_note([2.1, 2.3, 1.9][c.y % 3] if ok_ else 0.42, 0.42 if ok_ else 0.5)
	f.fx_ring(at_ * Vector3(1, 0, 1) + Vector3.UP * (SEA + 0.1), 1.6, Color("#a9d4e8") if ok_ else Color("#3b5568"))
	if randf() < 0.45 and f.talk.line.is_empty(): _aside(x.good[c.y % x.good.size()] if ok_ else x.thin[(c.y + c.x + 1) % x.thin.size()])
func _tick_mere(dt: float) -> void:
	if stage != "walk": return
	var p: Vector3 = f.player.position
	_set.glim.position = p + Vector3.UP * 1.3
	if not f.spots.is_empty(): f.spots[0].pos = p
	var c := _cell(p)
	t -= dt
	if c.y >= 0 and not good(c) and t <= 0.0:
		_set.cracks += 1
		t = 1.0
		Sfx.play("snap")
		f.player.shake = 0.6
		var m := MB.new()
		for k in 9: m.box(Vector3(p.x, SEA + 0.07, p.z) + Vector3(sin(k * 0.7 * 2.0), 0, cos(k * 0.7 * 2.0)) * 1.1, Vector3(0.05, 0.02, 2.2), Color("#dfeaf2"), Vector3(0, k * 0.7 * 2.0, 0))
		_put(m)
		var back: Vector3 = _set.path[-1]
		f.player.position = Vector3(back.x, floor_at(back.x, back.z), back.z)
		f.player.vel = Vector3.ZERO
		if _set.cracks >= 3:
			stage = "end"
			f.spots.clear()
			return wrong(x.back)
		return _aside(x.crack[_set.cracks - 1])
	if c.y > _set.row and c.y < ROWS:
		_set.row = c.y
		_set.path.append(Vector3((c.x - 1) * CELL, 0, _row(c.y)))
		var i := 0
		for k in crew: # and they step where you stepped
			var j: int = _set.path.size() - 2 - i
			if j >= 0 and is_instance_valid(crew[k]): crew[k].post = _set.path[j] + Vector3(0.4 * (i - 1), SEA + 0.05, 0)
			i += 1
	if c.y >= ROWS:
		stage = "far"
		f.spots.clear()
		_here(x.ear, func():
			f.spots.clear()
			stage = "end"
			f.player.hands = "sit"
			_note(1.9, 0.35)
			for i in 4: f.get_tree().create_timer(5.0 + i * 4.6).timeout.connect(func(): if is_instance_valid(self): _note(0.20 if i % 2 == 0 else 0.17, 0.8))
			done())

# ---------------------------------------------------------------- Crest: Four Bells
const BELL := Vector3(6.2, 0, 7.6)
func _crest() -> void:
	var b := MB.new()
	_ground(b)
	_roof(b)
	_fire(b, Vector3(-0.6, 0, 0.9))
	for s: float in [-0.5, 0.5]: b.box(BELL + Vector3(s, 1.05, 0), Vector3(0.12, 2.1, 0.12), Color("#6a4f35"))
	b.box(BELL + Vector3(0, 2.1, 0), Vector3(1.3, 0.12, 0.14), Color("#6a4f35"))
	b.cyl(BELL + Vector3(0, 1.50, 0), 0.26, 0.12, 0.42, Color("#a3854a"), 10)
	b.box(BELL + Vector3(-1.1, 0.4, 0.1), Vector3(0.4, 0.8, 0.4), Color("#7a5c3e"))
	var i := 0
	for k in TenNights.about(f.world):
		if k == me or k == "mere": continue
		var p := Vector3([-8.2, -6.4, -4.6, -2.9, 7.4, 9.0, 0.9][i % 7], 0, -1.25 if i % 7 != 5 else -0.6)
		_bed(b, p, Color(look(k).coat).darkened(0.25))
		_abed(k, p)
		i += 1
	var at_ := Vector3(4.6, 0, -0.7)
	_bed(b, at_, Color("#48606e"))
	_abed("mere", at_)
	_set["mere"] = at_
	_put(b)
	var g := MB.new()
	g.cyl(Vector3.ZERO, 0.10, 0.02, 0.17, Color("#c9d8d0"), 8)
	g.cyl(Vector3(0, 0.17, 0), 0.02, 0.10, 0.17, Color("#c9d8d0"), 8)
	_set["glass"] = _put(g)
	_set.glass.position = BELL + Vector3(-1.1, 0.82, 0.1)
	lamp(BELL + Vector3(-0.9, 1.5, 0.6), Color(1.0, 0.72, 0.42), 8.0, 1.3, true)
	props.append([BELL.x - 1.1, BELL.z, 0.4])
	entry = BELL + Vector3(1.0, 0, 2.3)
	entry_yaw = atan2(entry.x - BELL.x, entry.z - BELL.z)
	bounds = Rect2(-10.5, -2.4, 24.0, 16.0)
	_say(x.open, func(): _sand())
func _sand() -> void: # half an hour of it
	stage = "sand"
	t = 0.0
	f.spots.clear()
	_set.glass.rotation.z = 0.0 if n % 2 else PI
func _tick_crest(dt: float) -> void:
	if stage == "stand" and not reading() and f.player.position.distance_to(_set.mere) > 4.4:
		stage = "let"
		_let()
	if stage == "sand":
		t += dt
		_set.glass.scale.y = 1.0 + 0.02 * sin(t * 20.0)
		if n >= 4: _dark(lerpf(night, 1.0 - (n - 3) * 0.24, dt * 0.8))
		if t < (6.5 if n < 4 else 4.6): return
		stage = "ring"
		_set["left"] = n + 1
		_spot(BELL + Vector3(0, 0, 0.9), x.ring.format({"n": x.numbers[n]}), _bell, 2.6)
func _bell() -> void:
	_note(1.0, 0.5)
	f.player.swing(0.3)
	_set.left -= 1
	if _set.left > 0: return
	f.spots.clear()
	n += 1
	if n < 4:
		_aside(x.waits[n - 1])
		_sand()
	elif n == 4: _say([x.waits[3]], func():
		stage = "lamp"
		_spot(BELL + Vector3(-1.1, 0, 0.5), x.lamp, _carry_lamp, 2.8))
	elif n < 8:
		_aside(x.on[n - 5])
		_sand()
	else:
		stage = "end"
		_say([x.on[3]], func(): done())
func _carry_lamp() -> void:
	f.spots.clear()
	f.player.hands = "hold"
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.72, 0.42)
	l.omni_range = 7.0
	l.light_energy = 1.4
	l.position = Vector3(-0.4, 1.5, -0.5)
	f.player.model.add_child(l)
	_set["lamp"] = l
	_spot(_set.mere + Vector3(0, 0, 1.6), "Stand over her", func():
		f.spots.clear()
		stage = "stand"
		_say(x.stand, func(): _spot(_set.mere + Vector3(0.0, 0, 0.4), x.wake, _wake, 2.6)), 2.6)
func _let() -> void:
	f.spots.clear()
	f.player.hands = ""
	if _set.has("lamp"): _set.lamp.queue_free()
	_say([x.pencil], func(): _sand())
func _wake() -> void:
	f.spots.clear()
	stage = "end"
	if is_instance_valid(crew.mere):
		crew.mere.hands = "sit"
		crew.mere.model.rotation = Vector3.ZERO
	_say(x.woken + [x.wrong], func(): leave(false, " "))

# ---------------------------------------------------------------- Haven: The Errand
const PATH := [-84.0, -66.0, -48.0, -31.0]
func _haven() -> void:
	var d := TenNights.errand(f.world)
	_set["d"] = d
	var b := MB.new()
	_ground(b)
	_roof(b)
	_fire(b)
	for i in 5: # behind you, on the hill, there are lights
		var p := Vector3(-14.0 + i * 7.0, 0, -122.0 - 5.0 * (i % 2))
		p.y = _land(p.x, p.z)
		f.ambience.flame(self, p + Vector3.UP * 0.1, 0.6, false)
	for i in 70: b.cyl(Vector3(1.2 * sin(i * 0.19) + 0.3 * sin(i * 2.3), _land(1.2 * sin(i * 0.19), -104.0 + i * 1.4) - 0.02, -104.0 + i * 1.4), 0.42, 0.34, 0.06, Color("#8a8168").darkened(0.05 * (i % 3)), 7, Vector3(0.12, i, 0))
	_put(b)
	lamp(Vector3(-4.0, _land(-4, -120) + 3.0, -119.0), Color(1.0, 0.62, 0.32), 30.0, 2.4, true)
	for k in ["holt", "reach"]: if k in TenNights.about(f.world) and k != me: _one(k, Vector3(-1.4 if k == "holt" else 1.8, 0, -4.4), Vector3(0, 0, -30), "tuck")
	if not crew.has("holt"): _one("holt", Vector3(-1.4, 0, -4.4), Vector3(0, 0, -30), "tuck")
	entry = Vector3(0, 0, -100.0)
	entry_yaw = PI
	bounds = Rect2(-5.0, -103.0, 10.0, 97.0)
	n = 0
	_say(([x.other] if me != "haven" else []) + d.open, func(): stage = "walk")
func _tick_haven(_dt: float) -> void:
	if stage != "walk" or f.talk.on() or reading(): return
	if n < PATH.size() and f.player.position.z > PATH[n]:
		stage = "try"
		_choose(_set.d.tries[n])
	elif n >= PATH.size() and f.player.position.z > -9.5:
		stage = "door"
		var ask: Array = _set.d.asks
		_say([[ask[0], ask[1]]], func(): _choose([_set.d.last]))
func _choose(list: Array) -> void:
	var beats := {"in": [{"wait": 0.3}, {"choose": list.map(func(s): return {"say": s, "to": "out", "id": s}), "secs": 60, "silent": "out"}], "out": [{"act": "said"}]}
	f.talk.begin("a_night", {"who": {}, "start": "in", "stays": true, "reach": 400, "busy": true, "beats": beats}, {}, f.player.position, _after({"said": _tried}), Callable(), {"names": Story.names(f.world), "facts": {}})
func _tried() -> void:
	if stage == "door":
		stage = "end"
		return done(_set.d.close)
	n += 1
	stage = "walk"
	_aside(_set.d.after[n - 1] if n < 3 else _set.d.get("near", x.near) if n == 3 else x.hear)

# ---------------------------------------------------------------- Wick: Ninety-Six
const HOLES := [Vector3(-7.4, 0, 5.6), Vector3(13.8, 0, 4.6), Vector3(4.6, 0, 12.4), Vector3(-13.6, 0, -1.6), Vector3(12.4, 0, -6.4)]
func _wick() -> void:
	var b := MB.new()
	_ground(b)
	_roof(b)
	_fire(b)
	for i in 3: Dressing.sacks(b, HOLES[0] + Vector3(-0.9 + i * 0.9, 0, 0.9), i * 0.7)
	Dressing.barrel(b, HOLES[0] + Vector3(-1.6, 0, 0.2))
	b.box(HOLES[1] + Vector3(0, 0.75, 0.9), Vector3(3.4, 0.12, 1.5), Color("#6d5338"), Vector3(-0.6, 0, 0)) # the small boat, on its side

	Dressing.woodpile(b, HOLES[2] + Vector3(0, 0, 0.9), 0.0, 3.0)
	for k in 5: b.cyl(HOLES[3] + Vector3(0, 0.05 + k * 0.16, 0.8), 0.75 - 0.03 * k, 0.75 - 0.03 * k, 0.15, Color("#b9a67a").darkened(0.06 * (k % 2)), 12)
	for k in 3: b.box(HOLES[4] + Vector3(-0.9 + k * 0.9, 0.5, 0.9), Vector3(0.8, 1.0 - 0.2 * (k % 2), 0.5), Color("#5f5b52"), Vector3(0, 0.2 * k, 0))
	var post := Vector3(1.6, 0, 6.2)
	b.cyl(post, 0.12, 0.10, 2.4, Color("#6a4f35"), 7)
	_put(b)
	_one("holt", post + Vector3(0.0, 0, 0.42), post, "hide")
	entry = Vector3(0.2, 0, 7.6)
	entry_yaw = 0.0
	bounds = Rect2(-17, -9, 34, 24)
	for h_ in HOLES: props.append([h_.x, h_.z + 0.95, 0.75])
	_say(x.open, func(): _count())
func _count() -> void:
	eye = Vector3.INF
	if _set.has("slit") and is_instance_valid(_set.slit): _set.slit.queue_free()
	stage = "count"
	t = 0.0
	_set["said"] = -1
	f.spots.clear()
	_aside(x.how)
	for i in HOLES.size(): _spot(HOLES[i], x.places[i], _in.bind(i), 2.4)
func _tick_wick(dt: float) -> void:
	if eye != Vector3.INF: # you can only see out one way
		var mid: float = PI if _set.hole.z < 10.0 else 0.0
		f.player.yaw = mid + clampf(wrapf(f.player.yaw - mid, -PI, PI), -0.55, 0.55)
		f.player.pitch = clampf(f.player.pitch, -0.35, 0.12)
	if stage != "count": return
	t += dt
	var i := int((t - 3.0) / 6.4)
	if t > 3.0 and i != _set.said and i < x.count.size():
		_set.said = i
		f.talk.line = {}
		f.talk.remark("Holt", x.count[i])
	if t > 3.0 + 6.4 * x.count.size() + 2.5:
		stage = "seen"
		f.spots.clear()
		_say([x.seen], func():
			f.player.position = entry
			_count())
func _in(i: int) -> void:
	f.spots.clear()
	stage = "hid"
	_set["hole"] = HOLES[i]
	var way := 1.0 if HOLES[i].z < 10.0 else -1.0
	_hold_still(HOLES[i], HOLES[i] + Vector3(0, 0.3, 6.0 * way), -0.02)
	eye = HOLES[i] + Vector3(0, floor_at(HOLES[i].x, HOLES[i].z + 1.5 * way) + 0.34, 1.5 * way)
	lens = 58.0
	lamp(HOLES[i] + Vector3(-2.6, 1.8, 3.0 * way), Color(1.0, 0.70, 0.42), 9.0, 1.1, true) # somebody has brought a light to look with
	var m := MB.new() # what you are behind, from behind
	var tone: Color = [Color("#8d7f63"), Color("#4a3724"), Color("#4c3a28"), Color("#7c6c48"), Color("#4d4a42")][i]
	m.box(eye + Vector3(0, 1.10, 0.62 * way), Vector3(7.0, 2.0, 0.08), tone.darkened(0.45))
	for s: float in [-1.0, 1.0]: m.box(eye + Vector3(1.55 * s, 0, 0.60 * way), Vector3(1.6, 2.0, 0.08), tone.darkened(0.5), Vector3(0, 0, 0.10 * s))
	_set["slit"] = _put(m)
	f.player.hands = "sit"
	var some: Array = x.feet.keys().filter(func(k): return k in TenNights.about(f.world) and k != "holt")
	some.shuffle()
	_set["parade"] = some.slice(0, 3)
	n = 0
	_say([x["in"], x.who], func(): _boots())
func _boots() -> void: # somebody goes by, from the knee down
	if n >= 3:
		stage = "bread"
		_say([x.bread], func():
			var m := MB.new()
			m.box(Vector3(0, 0.02, 0), Vector3(0.5, 0.03, 0.4), Color("#d8d0bc"))
			m.ball(Vector3(0, 0.10, 0), 0.15, Color("#b08048"), 0.6, 8)
			var loaf := _put(m)
			var way := 1.0 if _set.hole.z < 10.0 else -1.0
			loaf.position = _set.hole + Vector3(0.12, 0, 2.7 * way)
			loaf.position.y = floor_at(loaf.position.x, loaf.position.z)
			_here(x.out, func():
				f.spots.clear()
				f.player.hands = "feed"
				stage = "end"
				done()))
		return
	stage = "feet"
	var k: String = _set.parade[n]
	var z: Vector3 = _set.hole
	var way := 1.0 if z.z < 10.0 else -1.0
	var a := _one(k, z + Vector3(-5.0, 0, 4.0 * way), z + Vector3(7.0, 0, 4.0 * way), "")
	a.stride = 1.1
	a.post = z + Vector3(0.3, 0, 4.0 * way)
	_set["walker"] = a
	_say([x.feet[k]], func():
		var three: Array = x.feet.keys().filter(func(j): return j != k and j in TenNights.about(f.world))
		three.shuffle()
		three = three.slice(0, 2) + [k]
		three.shuffle()
		var beats := {"in": [{"choose": three.map(func(j): return {"say": Tale.crew(j)[0], "to": "is" if j == k else "isnt", "aloud": false, "id": j}), "secs": 40, "silent": "isnt"}], "is": [{"act": "is"}], "isnt": [{"act": "isnt"}]}
		f.talk.begin("a_night", {"who": {}, "start": "in", "stays": true, "reach": 400, "busy": true, "beats": beats}, {}, f.player.position, _after({"is": _feet.bind(true, k), "isnt": _feet.bind(false, k)}), Callable(), {"names": {}, "facts": {}}))
func _feet(right: bool, k: String) -> void:
	var a: Actor = _set.walker
	var called := {"name": Tale.crew(k)[0]}
	if right:
		if is_instance_valid(a): a.post = a.position + Vector3(9.0, 0, 0)
		_say([x.right.format(called)], func():
			if is_instance_valid(a): f.remove(a)
			n += 1
			_boots())
		return
	_say([x.found.format(called)], func():
		if is_instance_valid(a): f.remove(a)
		f.player.carried = false
		f.player.hands = ""
		f.player.position = entry
		f.player.yaw = 0.0
		_count())
