class_name Sparks extends RefCounted
## What a blow, a spell or a falling wall looks like. Nothing here decides anything.
const REACH := 75.0          # further off than this only the flash is drawn
const STUCK := 70            # arrows left standing in the ground
var f: Node3D
var _pool: Array = []        # bursts, used in turn
var _next := 0
var _stuck: Array = []
static var _rim: Shader
static var _rims := {}
static var _spark: QuadMesh
static var _puff: QuadMesh
static var _drop: QuadMesh

func _init(field: Node3D) -> void: f = field

static func _mats() -> void:
	if _spark: return
	_spark = Ambience._quad(0.20, Ambience._soft(Color(1.6, 1.6, 1.6, 1.0), true))
	_puff = Ambience._quad(1.5, Ambience._soft(Color(1, 1, 1, 0.42)))
	_drop = Ambience._quad(0.09, Ambience._soft(Color(1, 1, 1, 0.95)))
	_rim = Shader.new()
	_rim.code = "shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 tint : source_color;
instance uniform float fade = 1.0;
void fragment() {
	float edge = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = tint * 1.7;
	ALPHA = (0.10 + pow(edge, 2.0) * 0.9) * fade;
}"

static func _shell(col: Color) -> ShaderMaterial:
	var k := col.to_rgba32()
	if not _rims.has(k):
		var m := ShaderMaterial.new()
		m.shader = _rim
		m.set_shader_parameter("tint", col)
		_rims[k] = m
	return _rims[k]

func _near(p: Vector3) -> bool: return p.distance_squared_to(f.player.position) < REACH * REACH

## A puff of sparks (glow), dust, or drops, thrown outwards from p.
func burst(p: Vector3, col: Color, n: int, speed: float, kind := "spark", wide := 0.2) -> void:
	if not _near(p): return
	_mats()
	if _pool.size() < 28:
		var q := GPUParticles3D.new()
		q.one_shot = true
		q.explosiveness = 0.95
		q.emitting = false
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.visibility_aabb = AABB(Vector3.ONE * -9.0, Vector3.ONE * 18.0)
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		pm.direction = Vector3.UP
		q.process_material = pm
		f.add_child(q)
		_pool.append(q)
	var q: GPUParticles3D = _pool[_next % _pool.size()]
	_next += 1
	var m: ParticleProcessMaterial = q.process_material
	var dust := kind == "dust"
	q.amount = maxi(n, 1)
	q.lifetime = {"spark": 0.55, "dust": 1.6, "drop": 0.6}[kind]
	q.draw_pass_1 = {"spark": _spark, "dust": _puff, "drop": _drop}[kind]
	m.color = col
	m.spread = 180.0 if kind == "spark" else 85.0
	m.initial_velocity_min = speed * 0.4
	m.initial_velocity_max = speed
	m.gravity = Vector3(0, {"spark": -5.0, "dust": 0.25, "drop": -13.0}[kind], 0)
	m.damping_min = 2.5 if dust else 0.5
	m.damping_max = 3.5 if dust else 1.5
	m.emission_sphere_radius = wide
	m.scale_min = 0.6
	m.scale_max = 1.3
	m.scale_curve = _grow if dust else _shrink
	m.alpha_curve = _shrink if dust else null
	q.position = p
	q.restart()
var _shrink := Ambience._fade([[0, 1.0], [0.5, 0.7], [1, 0.0]])
var _grow := Ambience._fade([[0, 0.5], [1, 1.8]])

func _flash(m: Mesh, p: Vector3, col: Color, life: float) -> MeshInstance3D:
	_mats()
	var n := MeshInstance3D.new()
	n.mesh = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.material_override = _shell(col)
	f.add_child(n)
	n.position = p
	var tw := n.create_tween()
	tw.tween_method(func(k: float): n.set_instance_shader_parameter("fade", k), 1.0, 0.0, life)
	tw.tween_callback(n.queue_free)
	return n

static func earthy(col: Color) -> bool: return col.s < 0.25 and col.v < 0.75

func ball(p: Vector3, r: float, col: Color) -> void:
	if earthy(col):
		burst(p, col, 14, r * 1.6, "dust", r * 0.4)
		return
	var s := SphereMesh.new()
	s.radial_segments = 20
	s.rings = 10
	s.radius = 1.0
	s.height = 2.0
	var n := _flash(s, p, col, 0.38)
	n.scale = Vector3.ONE * 0.3
	n.create_tween().tween_property(n, "scale", Vector3.ONE * r, 0.2)
	burst(p, col, int(clampf(10 + r * 6, 10, 40)), 3.0 + r * 2.5, "spark", r * 0.3)
	if r > 1.4: burst(p, Color(0.30, 0.28, 0.27), 7, r, "dust", r * 0.4)

static var _band: ArrayMesh
func ring(p: Vector3, r: float, col: Color) -> void: # a low wall of light that runs outwards along the ground
	if _band == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 28:
			var a := [TAU * i / 28.0, TAU * (i + 1) / 28.0]
			for q in [[0, 0], [1, 0], [0, 1], [1, 0], [1, 1], [0, 1]]:
				var d := Vector3(cos(a[q[0]]), 0, sin(a[q[0]]))
				st.set_normal((d * 0.25 + Vector3.UP).normalized())
				st.add_vertex(d * (1.0 if q[1] == 0 else 0.80) + Vector3.UP * (0.0 if q[1] == 0 else 0.10))
		_band = st.commit()
	var n := _flash(_band, p + Vector3(0, 0.12, 0), col, 0.5)
	n.scale = Vector3.ONE * r * 0.25
	n.create_tween().tween_property(n, "scale", Vector3(r, maxf(r * 0.6, 1.5), r), 0.28).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	burst(p + Vector3.UP * 0.4, col, int(clampf(r * 4.0, 8, 32)), r * 1.8, "spark", r * 0.45)

func beam(a: Vector3, b: Vector3, col: Color) -> void:
	var long := a.distance_to(b)
	if long < 0.1: return
	var jag: bool = col == DB.COLORS.storm
	var steps := clampi(int(long / 1.1), 3, 12) if jag else 1
	var pts := [a]
	for i in range(1, steps): pts.append(a.lerp(b, float(i) / steps) + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * (long * 0.055 if long > 60.0 else minf(long * 0.05, 0.42)))
	pts.append(b)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var line := func(p: Vector3, q: Vector3, w: float) -> void:
		var d := (q - p).normalized()
		var u := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
		var v := d.cross(u)
		for k in 3:
			var x := (u * cos(k * TAU / 3) + v * sin(k * TAU / 3)) * w
			var y := (u * cos((k + 1) * TAU / 3) + v * sin((k + 1) * TAU / 3)) * w
			for c in [p + x, q + x, p + y, q + x, q + y, p + y]:
				st.set_normal((x + y).normalized())
				st.add_vertex(c - a)
	for i in pts.size() - 1:
		line.call(pts[i], pts[i + 1], maxf(0.05, long * 0.0045 if long > 60.0 else 0.0))
		if jag and i % 3 == 1: line.call(pts[i], pts[i] + (pts[i + 1] - pts[i]).rotated(Vector3.UP, randf_range(-1.2, 1.2)) * 1.2, maxf(0.025, long * 0.002 if long > 60.0 else 0.0))
	var n := MeshInstance3D.new()
	n.mesh = st.commit()
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.material_override = f.glow(col.lerp(Color.WHITE, 0.8 if long > 60.0 else 0.35), 0.9)
	f.add_child(n)
	n.position = a
	var tw := n.create_tween()
	tw.tween_property(n, "transparency", 1.0, 0.24)
	tw.tween_callback(n.queue_free)
	burst(b, col, 7, 3.0)

func hurt(t: Node3D, skill: String, amount: float, crit: bool) -> void: # a blow that landed
	var p: Vector3 = t.chest()
	if p.distance_squared_to(f.player.position) > 1600.0: return
	if skill in DB.MAGIC: burst(p, DB.COLORS[skill], 12 if crit else 7, 4.0)
	elif t.d.look == "bones": burst(p, Color(0.82, 0.78, 0.66), 7, 3.0, "drop")
	elif t.title.begins_with("Straw"): burst(p, Color(0.82, 0.70, 0.36), 9, 3.0, "drop")
	else: burst(p, Color(0.42, 0.05, 0.04), 12 if crit else 6, 3.4, "drop")

func trail(n: Node3D, col: Color, size: float) -> void: # behind something that flies
	if not _near(n.position): return
	_mats()
	var p := GPUParticles3D.new()
	p.amount = 18
	p.lifetime = 0.38
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3.ONE * -12.0, Vector3.ONE * 24.0)
	p.draw_pass_1 = _spark
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = size * 0.4
	m.gravity = Vector3(0, 0.6, 0)
	m.initial_velocity_max = 0.6
	m.spread = 180.0
	m.color = col
	m.scale_min = size * 4.0
	m.scale_max = size * 7.0
	m.scale_curve = _shrink
	p.process_material = m
	n.add_child(p)

func stick(n: Node3D, v: Vector3) -> void: # an arrow that hit nobody stays where it fell
	if not _near(n.position):
		n.queue_free()
		return
	if absf(v.normalized().y) < 0.98: n.look_at(n.position + v)
	_stuck.append(n)
	if _stuck.size() > STUCK:
		var old: Variant = _stuck.pop_front()
		if is_instance_valid(old): old.queue_free()

const LEFT := 90             # shields, helmets and blades lying where people fell
var _left: Array = []
static var _lost := {}

static func _relic(kind: String, col: Color) -> Mesh:
	var key := [kind, col.to_rgba32() if kind == "shield" or kind == "colours" else 0]
	if _lost.has(key): return _lost[key]
	var b := MB.new()
	var steel := Color(0.60, 0.62, 0.66)
	match kind:
		"shield":
			b.cyl(Vector3(0, 0.03, 0), 0.40, 0.36, 0.05, Dressing.WOOD.lightened(0.1), 10)
			b.cyl(Vector3(0, 0.075, 0), 0.36, 0.34, 0.012, col, 10).ball(Vector3(0, 0.09, 0), 0.10, steel, 0.6, 6)
			b.box(Vector3(0, 0.092, 0), Vector3(0.66, 0.012, 0.09), col.darkened(0.45))
		"helm":
			b.ball(Vector3(0, 0.12, 0), 0.17, steel, 0.9, 8)
			b.cyl(Vector3(0, 0.03, 0), 0.215, 0.18, 0.05, steel.darkened(0.25), 9)
		"sword":
			b.box(Vector3(0, 0.03, -0.40), Vector3(0.065, 0.02, 0.85), steel)
			b.box(Vector3(0, 0.03, 0.05), Vector3(0.24, 0.04, 0.05), Color(0.62, 0.50, 0.26)).box(Vector3(0, 0.03, 0.17), Vector3(0.045, 0.045, 0.2), Dressing.WOOD.darkened(0.3))
		"axe":
			b.box(Vector3(0, 0.04, 0), Vector3(0.05, 0.05, 1.2), Dressing.WOOD.lightened(0.12))
			b.box(Vector3(0.12, 0.04, -0.48), Vector3(0.24, 0.03, 0.30), steel)
		"spear":
			b.box(Vector3(0, 0.035, 0), Vector3(0.045, 0.045, 1.35), Dressing.WOOD.lightened(0.18))
			b.box(Vector3(0.10, 0.035, 0.98), Vector3(0.045, 0.045, 0.55), Dressing.WOOD.lightened(0.18), Vector3(0, 0.5, 0)) # snapped
			b.cyl(Vector3(0, 0.035, -0.66), 0.055, 0.0, 0.30, steel, 4, Vector3(-PI / 2, 0, 0))
		"bow":
			for i in 6:
				var a := -1.1 + i * 0.37
				Models._rod(b, Vector3(cos(a) * 0.62 - 0.4, 0.03, sin(a) * 0.72), Vector3(cos(a + 0.37) * 0.62 - 0.4, 0.03, sin(a + 0.37) * 0.72), 0.022, 0.020, Dressing.WOOD.lightened(0.05), 4)
		"colours":
			b.box(Vector3(0, 0.04, 0), Vector3(0.06, 0.06, 2.3), Dressing.WOOD)
			for i in 4: b.box(Vector3(0.18 + i * 0.27, 0.04 + 0.03 * (i % 2), -0.65), Vector3(0.28, 0.02, 0.85), col.darkened(0.08 * (i % 2)), Vector3(0, 0, 0.16 * (1 - 2 * (i % 2))))
	_lost[key] = b.mesh()
	return _lost[key]

func leave(a: Node3D) -> void: # what somebody was holding when they went down
	if f.dungeon or a.d.get("beast", false) or a.d.look in ["wolf", "spider", "troll", "wraith", "bones"] or not _near(a.position): return
	var skill: String = a.d.get("skill", "blade")
	var col: Color = G.world.nation(a.side).color if a.side >= 0 and a.side < G.world.s.nations.size() else Color(0.42, 0.36, 0.28)
	var arm: String = {"great": "axe", "archery": "bow", "bulwark": "spear", "command": "spear"}.get(skill, "sword")
	var what := [arm]
	if skill in ["bulwark", "command", "blade"] and randf() < 0.7: what.append("shield")
	if a.d.get("armor", 0) > 10 and randf() < 0.45: what.append("helm")
	if a.d.get("name", "") == "Banner Knight": what.append("colours")
	for kind in what:
		var p: Vector3 = a.position + Vector3(randf_range(-0.9, 0.9), 0, randf_range(-0.9, 0.9))
		var g: Vector3 = f.at(f.flat(p))
		if absf(g.y - a.position.y) > 0.8: g.y = a.position.y # on a wall or a floor
		var n := MeshInstance3D.new()
		n.mesh = _relic(kind, col)
		n.visibility_range_end = 90.0
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		f.outdoors.add_child(n)
		n.position = g + Vector3.UP * 0.02
		n.rotation = Vector3(randf_range(-0.09, 0.09), randf() * TAU, randf_range(-0.09, 0.09))
		if kind == "sword" and randf() < 0.35: # some stand where they were dropped
			n.rotation = Vector3(-PI / 2 + randf_range(-0.35, 0.35), randf() * TAU, 0)
			n.position.y += 0.55
		_left.append(n)
	while _left.size() > LEFT:
		var old: Variant = _left.pop_front()
		if is_instance_valid(old): old.queue_free()

## The middle of a field where people fell, if there is one near enough to matter; INF if not.
func fallen(near: Vector3) -> Vector3:
	var sum := Vector3.ZERO
	var many := 0
	for n in _left:
		if is_instance_valid(n) and n.global_position.distance_squared_to(near) < 22500.0:
			sum += n.global_position
			many += 1
	return sum / many if many >= 8 else Vector3.INF

func clear() -> void:
	for n in _left: if is_instance_valid(n): n.queue_free()
	_left = []
	for n in _stuck: if is_instance_valid(n): n.queue_free()
	_stuck = []

## Something that comes down out of the sky and lands at q.
func fall(q: Vector3, skill: String, col: Color) -> void:
	if skill == "storm":
		beam(q + Vector3(randf_range(-3, 3), 18, randf_range(-3, 3)), q, col)
		return
	if not _near(q): return
	var n := MeshInstance3D.new()
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var from := q + Vector3(randf_range(1.5, 4.0), 15.0, randf_range(1.5, 4.0))
	if skill == "archery": n.mesh = Models.arrow(Models.LINEN)
	elif skill == "frost":
		var c := CylinderMesh.new()
		c.top_radius = 0.16
		c.bottom_radius = 0.0
		c.height = 1.1
		c.radial_segments = 5
		c.rings = 1
		n.mesh = c
		n.material_override = f.glow(col.lerp(Color.WHITE, 0.4), 0.9)
	else:
		var s := SphereMesh.new()
		s.radius = 0.24
		s.height = 0.48
		s.radial_segments = 8
		s.rings = 4
		n.mesh = s
		n.material_override = f.glow(col.lerp(Color.WHITE, 0.25))
	f.add_child(n)
	n.position = from
	if skill == "archery": n.look_at(q)
	elif skill != "frost": trail(n, col, 0.26)
	var tw := n.create_tween()
	tw.tween_property(n, "position", q, randf_range(0.16, 0.30))
	if skill == "archery": tw.tween_callback(func(): stick(n, q - from))
	else:
		tw.tween_callback(func(): burst(q + Vector3.UP * 0.2, col, 10, 4.5))
		tw.tween_callback(n.queue_free)
