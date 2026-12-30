class_name Meres extends RefCounted
## What a drowned field looks like: shallow water that finds its own way between the bumps, reeds, and later on a hut on legs with a light in it.
const STEP := 2.0
var f: Node3D
var here := {}               # mere id -> {node, age}

func _init(field: Node3D) -> void: f = field
func update(p: Vector2) -> void:
	var w: World = f.world
	var ids := []
	for m in w.s.get("meres", []):
		ids.append(m.id)
		var far: bool = m.pos.distance_to(p) > 460.0
		var age := 0 if Mere.days(w, m) < 24.0 else 1
		if here.has(m.id) and (far or here[m.id].age != age): _drop(m.id)
		if not far and not here.has(m.id): here[m.id] = {"node": _build(m, age), "age": age}
	for id in here.keys(): if not id in ids: _drop(id)
func _drop(id: int) -> void:
	here[id].node.queue_free()
	here.erase(id)
	f.clear_obstacles(-700000 - id)

func level(m: Dictionary, p: Vector2) -> float: # where the top of the water is: the lie of the land with the small things left out, and gone at the edge
	var sum := 0.0
	for k in 8: sum += f.land.ground(p.x + cos(k * TAU / 8.0) * 9.0, p.y + sin(k * TAU / 8.0) * 9.0)
	return sum / 8.0 + 0.36 - 1.0 * smoothstep(0.66, 1.0, m.pos.distance_to(p) / Mere.ACROSS)
func wet(p: Vector2) -> bool:
	var m := Mere.at(f.world, p)
	return not m.is_empty() and not Country.frozen(f.world) and level(m, p) > f.land.ground(p.x, p.y) + 0.03

func _build(m: Dictionary, age: int) -> Node3D:
	var node := Node3D.new()
	f.outdoors.add_child(node)
	node.position = f.at(m.pos)
	var o: Vector2 = m.pos
	var base: float = f.land.ground(o.x, o.y)
	node.position.y = base
	var n := int(Mere.ACROSS * 2.0 / STEP)
	var tops := PackedFloat32Array()
	var lies := PackedFloat32Array()
	for j in n + 1: for i in n + 1:
		var q := Vector2(i * STEP - Mere.ACROSS, j * STEP - Mere.ACROSS)
		tops.append(level(m, o + q) - base)
		lies.append(f.land.ground(o.x + q.x, o.y + q.y) - base)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in n: for i in n:
		var c := [j * (n + 1) + i, j * (n + 1) + i + 1, (j + 1) * (n + 1) + i, (j + 1) * (n + 1) + i + 1]
		if not c.any(func(k): return tops[k] > lies[k]): continue
		for k in [0, 1, 2, 1, 3, 2]:
			var id: int = c[k]
			st.set_normal(Vector3.UP)
			st.set_color(Color(0.13, 0.27, 0.29))
			st.set_uv(Vector2(0.5 + ((id % (n + 1)) * STEP - Mere.ACROSS) * 0.0125, (id / (n + 1)) * STEP * 0.4))
			st.add_vertex(Vector3((id % (n + 1)) * STEP - Mere.ACROSS, tops[id], (id / (n + 1)) * STEP - Mere.ACROSS))
	var water := MeshInstance3D.new()
	water.mesh = st.commit()
	water.material_override = f._river_mat # the same water, after all
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(water)
	var b := MB.new()
	var r := RandomNumberGenerator.new()
	r.seed = hash([f.world.s.seed, m.id, "reeds"])
	for i in 60 if age == 0 else 130:
		var q := Vector2.from_angle(r.randf() * TAU) * Mere.ACROSS * sqrt(r.randf()) * 0.95
		var deep: float = level(m, o + q) - f.land.ground(o.x + q.x, o.y + q.y)
		if deep < -0.12 or deep > 0.34: continue
		var foot := Vector3(q.x, f.land.ground(o.x + q.x, o.y + q.y) - base, q.y)
		for k in 4:
			var lean := Vector3(r.randf_range(-0.16, 0.16), 0, r.randf_range(-0.16, 0.16))
			var tall := r.randf_range(0.8, 1.7)
			b.cyl(foot + Vector3(r.randf_range(-0.3, 0.3), 0, r.randf_range(-0.3, 0.3)), 0.022, 0.010, tall, Color(0.45, 0.50, 0.26).darkened(r.randf() * 0.25), 4, lean)
	if age > 0: _hut(m, b, base, r)
	node.add_child(b.node())
	return node
func _hut(m: Dictionary, b: MB, base: float, r: RandomNumberGenerator) -> void: # somebody has moved in. Nobody has asked them for rent yet
	var q := Vector2.from_angle(r.randf() * TAU) * 13.0
	var foot := Vector3(q.x, f.land.ground(m.pos.x + q.x, m.pos.y + q.y) - base, q.y)
	var yaw := atan2(-q.x, -q.y)
	var bs := Basis(Vector3.UP, yaw)
	var turn := Vector3(0, yaw, 0)
	for x in [-1.3, 1.3]: for z in [-1.1, 1.1]: b.cyl(foot + bs * Vector3(x, -0.4, z), 0.10, 0.09, 1.7, Dressing.WOOD.darkened(0.2), 6)
	b.box(foot + bs * Vector3(0, 1.3, 0.3), Vector3(3.3, 0.14, 3.6), Dressing.WOOD.lightened(0.05), turn)
	b.box(foot + bs * Vector3(0, 2.25, -0.2), Vector3(2.5, 1.8, 2.1), Color(0.62, 0.55, 0.42), turn)
	for k in [-1, 1]: b.box(foot + bs * Vector3(k * 0.78, 3.55, -0.2), Vector3(1.95, 0.16, 2.7), Color(0.56, 0.48, 0.27), Vector3(0, yaw, k * -0.72))
	b.box(foot + bs * Vector3(0.5, 2.05, 0.87), Vector3(0.8, 1.4, 0.06), Dressing.WOOD.darkened(0.1), turn)
	b.box(foot + bs * Vector3(-0.6, 2.4, 0.87), Vector3(0.5, 0.45, 0.06), Color(1.0, 0.80, 0.42), turn)
	for i in 5: b.box(foot + bs * Vector3(1.9, 0.1 + i * 0.28, 1.4), Vector3(0.6, 0.06, 0.09), Dressing.WOOD, turn)
	Dressing.rowboat(b, foot + bs * Vector3(-3.0, 0.32, 1.6), yaw + 0.5, Color(0.34, 0.42, 0.40))
	Dressing.washing(b, foot + bs * Vector3(1.6, 2.4, 1.9), foot + bs * Vector3(5.2, 2.1, 1.2), r)
	f.add_obstacle([f.at(m.pos).x + foot.x, f.at(m.pos).z + foot.z, 1.9, -700000 - m.id])
