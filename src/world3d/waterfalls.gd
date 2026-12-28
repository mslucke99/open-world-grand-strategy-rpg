class_name Waterfalls extends RefCounted
## The river geometry registers its larger drops; only nearby ones make spray.
var f: Node3D
var drops: Array = []
var active := {}
var wait := 0.0
var mist_mesh: QuadMesh

func _init(field: Node3D) -> void: f = field

func add(river: int, pos: Vector2, height: float, width: float, fall: float, across: Vector2) -> void:
	drops.append({"river": river, "pos": pos, "height": height, "width": width, "fall": fall, "across": across})

func nearest(pos: Vector2, reach: float) -> Dictionary:
	var best := {}
	var distance := reach * reach
	for q in drops:
		var d: float = q.pos.distance_squared_to(pos)
		if d < distance:
			distance = d
			best = q
	return best

func tick(dt: float) -> void:
	if DisplayServer.get_name() == "headless": return
	wait -= dt
	if wait > 0.0: return
	wait = 0.75
	var me: Vector2 = f.flat(f.player.position)
	var close := []
	if f.dungeon == null and not Country.frozen(f.world):
		for i in drops.size():
			if drops[i].pos.distance_squared_to(me) < 165.0 ** 2: close.append(i)
		close.sort_custom(func(a, b): return drops[a].pos.distance_squared_to(me) < drops[b].pos.distance_squared_to(me))
		close = close.slice(0, 4)
	for i in active.keys():
		if i in close: continue
		active[i].queue_free()
		active.erase(i)
	for i in close:
		var q: Dictionary = drops[i]
		if not active.has(i): active[i] = _make(q)
		active[i].position = f.scene(q.pos, q.height + f.world.s.water[q.river] * Land.RISE + 0.4)

func _make(q: Dictionary) -> GPUParticles3D:
	if mist_mesh == null:
		var material := Ambience._soft(Color(0.78, 0.86, 0.88, 0.17))
		material.proximity_fade_enabled = true
		material.proximity_fade_distance = 1.5
		mist_mesh = Ambience._quad(3.5, material)
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(clampf(q.width * 0.65, 2.0, 8.0), 0.2, 1.0)
	process.direction = Vector3(0, 1, 0)
	process.spread = 55.0
	process.initial_velocity_min = 0.35
	process.initial_velocity_max = clampf(0.9 + q.fall * 0.12, 1.2, 2.2)
	process.gravity = Vector3(0, 0.12, 0)
	process.scale_min = 0.65
	process.scale_max = 1.45
	process.alpha_curve = Ambience._fade([[0, 0], [0.22, 1], [0.72, 0.65], [1, 0]])
	var particles := GPUParticles3D.new()
	particles.amount = 28
	particles.lifetime = 3.8
	particles.preprocess = 3.0
	particles.local_coords = true
	particles.process_material = process
	particles.draw_pass_1 = mist_mesh
	particles.rotation.y = atan2(-q.across.y, q.across.x)
	particles.visibility_aabb = AABB(Vector3(-12, -3, -8), Vector3(24, 16, 16))
	particles.visibility_range_end = 200.0
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f.outdoors.add_child(particles)
	return particles
