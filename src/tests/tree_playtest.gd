extends RefCounted
## What the trees cost to draw, and what finer ones would. Run with a window and nothing else busy: --play=trees --look=1 (or 2).
## It stands still in a wood, a meadow and a city with the world stopped, and times the graphics chip with the same picture
## drawn several ways, each way is set against the plain picture just before and just after it, because a laptop's chip slows down as it warms.
## The finer trees are the real ones with every triangle cut in four, so they cover the same pixels: what changes is the triangles.
const SETTLE := 0.4
const SAMPLE := 1.2
const ROUNDS := 5
const CLOSE := 50.0 # metres: as far as the trees reach that "close" variants make finer
static var QUICK := "--quick" in OS.get_cmdline_user_args() # only the finer trees the game has
var pt: Node
var vp: RID
var eye: Camera3D
var _finer := {}
func _init(p: Node) -> void: pt = p

func run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	G.new_game(77, 0, 1, "knight", "Tester")
	pt.prepare("knight", 12, 0)
	vp = pt.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	print("graphics %s, %s, window %s, 3D drawn at %.2f" % [Look.NAMES[Look.level], RenderingServer.get_video_adapter_name(), DisplayServer.window_get_size(), pt.get_viewport().scaling_3d_scale])
	_shapes()
	eye = Camera3D.new()
	eye.far = 4000.0
	eye.fov = 70.0
	G.field.add_child(eye)
	await _place("wood", _thickest(Land.Biome.WOODLAND))
	await _place("meadow", _thickest(Land.Biome.MEADOW))
	if QUICK: return
	var cities: Array = G.world.s.setts.filter(func(t): return t.type == 2)
	cities.sort_custom(func(a, b): return World.radius(a) > World.radius(b))
	var c: Dictionary = cities[0]
	await _place("city", c.pos + Vector2(World.radius(c) + 60.0, 0), c.pos)

func _shapes() -> void:
	var line := []
	for kind: String in Flora.TREES:
		var v: int = {"palm": 1, "oak": 1, "birch": 1, "spruce": 1, "cypress": 1, "olive": 1}.get(kind, 0)
		for i in v + 1:
			var c := _parted(Flora.mesh(kind, i))
			line.append("%s/%d %d+%d" % [kind, i, c.x, c.y])
	print("triangles, wood + leaves: ", ", ".join(line))

func _parted(m: Mesh) -> Vector2i: # triangles of wood, and of leaves
	var wood := 0
	var all := 0
	for s in m.get_surface_count():
		var c: PackedColorArray = m.surface_get_arrays(s)[Mesh.ARRAY_COLOR]
		for i in range(0, c.size(), 3): if c[i].a > 0.9: wood += 1
		all += c.size() / 3
	return Vector2i(wood, all - wood)

func _thickest(biome: Land.Biome) -> Vector2: # where there is most of this country all round, away from houses
	var land: Land = G.field.land
	var best := Vector2.ZERO
	var most := -1.0
	var x := -land.hx + 700.0
	while x < land.hx - 700.0:
		var z := -land.hz + 700.0
		while z < land.hz - 700.0:
			var p := Vector2(x, z)
			z += 260.0
			if land.ground(p.x, p.y) < 1.0 or G.world.s.setts.any(func(t): return t.pos.distance_to(p) < World.radius(t) + 380.0): continue
			var n := 0.0
			for i in 40:
				var q := p + Vector2.from_angle(i * 2.4) * (i + 1) * 7.0
				var g := land.ground(q.x, q.y)
				if land.biome(q.x, q.y, g) == biome: n += 1.0 + (0.6 if land.n_hill.get_noise_2d(q.x * 2.6 + 400.0, q.y * 2.6) > 0.0 else 0.0)
			if n > most:
				most = n
				best = p
		x += 260.0
	return best

func _place(name: String, p: Vector2, toward := Vector2.INF) -> void:
	var f: Node3D = G.field
	pt.get_tree().paused = false
	G.world.s.hour = floorf(G.world.s.hour / 24.0) * 24.0 + 11.0
	f.place_player(p)
	f.player.veil = 1000.0
	await pt.wait(1.5)
	while not f._todo.is_empty(): await pt.wait(0.25)
	await pt.wait(1.0)
	f.thicket.clear() # the trees as they stand further off; "the close trees" puts these back
	var near := [] # every stand of trees close enough to be drawn in full
	for m: MultiMeshInstance3D in f.find_children("*", "MultiMeshInstance3D", true, false):
		for key in Flora._meshes:
			if Flora._meshes[key] == m.multimesh.mesh and key[0] in Flora.TREES and not key[2]: near.append({"node": m, "mm": m.multimesh, "mesh": m.multimesh.mesh, "cast": m.cast_shadow, "size": m.multimesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size() / 3})
	var here: Vector3 = f.player.position + Vector3.UP * 2.3
	eye.global_position = here
	var way := 0.0 # towards the most trees, unless told otherwise
	var most := -1
	if toward != Vector2.INF: way = (toward - p).angle()
	else: for k in 12:
		var a := k * TAU / 12.0
		var n := 0
		for q in near: for i in q.mm.instance_count:
			var at: Vector3 = q.node.global_transform * q.mm.get_instance_transform(i).origin - here
			if at.length() < 290.0 and absf(angle_difference(Vector2(at.x, at.z).angle(), a)) < 0.6: n += 1
		if n > most:
			most = n
			way = a
	eye.look_at(here + Vector3(cos(way), 0.02, sin(way)))
	eye.make_current()
	var stand := 0
	var close := 0
	var tris := 0
	for q in near:
		q["near"] = []
		q["rest"] = []
		for i in q.mm.instance_count:
			var at: Vector3 = q.node.global_transform * q.mm.get_instance_transform(i).origin
			(q.near if at.distance_to(here) < CLOSE else q.rest).append([q.mm.get_instance_transform(i), q.mm.get_instance_color(i) if q.mm.use_colors else Color.WHITE])
			if at.distance_to(here) > 290.0: continue
			stand += 1
			tris += q.size
		close += q.near.size()
	f.player.hide()
	pt.get_tree().paused = true
	await pt.wait(1.0)
	await pt.shot("trees-%s-%d" % [name, Look.level])
	for season in [["summer", 0.0, 0.0], ["autumn", 1.0, 0.45], ["winter", 1.0, 1.0]]: # from a few steps off, both ways
		Flora.material().set_shader_parameter("autumn", season[1])
		Flora.material().set_shader_parameter("bare", season[2])
		for how in ["as it is", "the close trees"]:
			_dress(near, how)
			await pt.wait(0.3)
			await pt.shot("trees-%s-%d-%s-%s" % [name, Look.level, season[0], "close" if how == "the close trees" else "far"])
	Flora.material().set_shader_parameter("autumn", 0.0)
	Flora.material().set_shader_parameter("bare", 0.0)
	_dress(near, "as it is")
	print("\n%s at %s: about %d trees within 290 m, %dk triangles, %d of them within %d m" % [name, p.round(), stand, tris / 1000, close, int(CLOSE)])
	var ways := ["the close trees"] if QUICK else ["the close trees", "no near trees", "no tree shadows", "wood x4", "all x2", "all x4", "close x4", "close x16"]
	var got := {}
	for w in ways + ["as it is"]: got[w] = {"gpu": [], "frame": [], "slow": [], "cpu": [], "more": [], "more_frame": [], "k": 0, "draws": 0}
	var plain: Dictionary = got["as it is"]
	for w in 3: await _sample({"gpu": [], "frame": [], "slow": [], "cpu": []}) # get warm first
	await _sample(plain)
	for round in ROUNDS:
		for i in ways.size():
			var w: String = ways[(i + round * 3) % ways.size()]
			var extra := _dress(near, w)
			await pt.wait(SETTLE)
			await _sample(got[w])
			for e: Node in extra: e.queue_free()
			_dress(near, "as it is")
			await pt.wait(SETTLE)
			await _sample(plain)
			for q in [["more", "gpu"], ["more_frame", "frame"]]: got[w][q[0]].append(got[w][q[1]].back() - (plain[q[1]][-1] + plain[q[1]][-2]) * 0.5)
	print("  as it is         graphics chip %5.1f ms, from %.1f to %.1f | frame %5.1f ms, slowest hundredth %5.1f ms | processor %4.1f ms | %dk triangles, %d draws" % [_mid(plain.gpu), plain.gpu.min(), plain.gpu.max(), _mid(plain.frame), _mid(plain.slow), _mid(plain.cpu), plain.k, plain.draws])
	for w in ways:
		var g: Dictionary = got[w]
		print("  %-16s graphics chip %+5.1f ms (rounds %s) | frame %+5.1f ms, slowest hundredth %5.1f ms | %dk triangles, %d draws" % [w, _mid(g.more), " ".join(g.more.map(func(v): return "%+.1f" % v)), _mid(g.more_frame), _mid(g.slow), g.k, g.draws])
	f.player.show()
	f.player.cam.make_current()
	pt.get_tree().paused = false

func _mid(list: Array) -> float:
	var l := list.duplicate()
	l.sort()
	return l[l.size() / 2]

func _sample(into: Dictionary) -> void:
	var ms := []
	var gpu := []
	var cpu := 0.0
	var t0 := Time.get_ticks_usec()
	var last := t0
	while last - t0 < SAMPLE * 1e6:
		await pt.get_tree().process_frame
		var now := Time.get_ticks_usec()
		ms.append((now - last) / 1000.0)
		last = now
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
	ms.sort()
	into.gpu.append(_mid(gpu))
	into.frame.append(_mid(ms))
	into.slow.append(ms[int(ms.size() * 0.99)])
	into.cpu.append(cpu / ms.size())
	into.k = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0)
	into.draws = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))

func _dress(near: Array, how: String) -> Array: # returns what was added for it
	G.field.thicket.clear()
	var extra := []
	for q in near:
		q.node.visible = how != "no near trees"
		q.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if how == "no tree shadows" else q.cast
		q.node.multimesh = q.mm
		q.mm.mesh = _cut(q.mesh, 1, true) if how == "wood x4" else _half(q.mesh) if how == "all x2" else _cut(q.mesh, 1, false) if how == "all x4" else q.mesh
		if how.begins_with("close") and not q.near.is_empty():
			q.node.multimesh = _stand(q.mesh, q.rest)
			var m := MultiMeshInstance3D.new()
			m.multimesh = _stand(_cut(q.mesh, 1 if how == "close x4" else 2, false), q.near)
			m.cast_shadow = q.cast
			q.node.get_parent().add_child(m)
			m.global_transform = q.node.global_transform
			extra.append(m)
	if how == "the close trees":
		G.field.thicket._at = Vector2.INF
		G.field.thicket.update()
	return extra

func _stand(mesh: Mesh, list: Array) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, list[i][0])
		mm.set_instance_color(i, list[i][1])
	return mm

func _half(m: Mesh) -> Mesh: return _made([m, "half"], m, func(_a: float) -> int: return 2)
func _cut(m: Mesh, times: int, wood_only: bool) -> Mesh:
	return _made([m, times, wood_only], m, func(a: float) -> int: return 1 if wood_only and a < 0.9 else 4 if times == 1 else 16)

func _made(key: Array, m: Mesh, into: Callable) -> Mesh: # the same tree in more triangles
	if _finer.has(key): return _finer[key]
	var a := m.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	var ov := PackedVector3Array()
	var on := PackedVector3Array()
	var oc := PackedColorArray()
	for i in range(0, v.size(), 3):
		var list := [[v[i], v[i + 1], v[i + 2]]]
		var k: int = into.call(c[i].a)
		if k == 2: list = [[v[i], v[i + 1], (v[i + 1] + v[i + 2]) * 0.5], [v[i], (v[i + 1] + v[i + 2]) * 0.5, v[i + 2]]]
		else: while list.size() < k:
			var next := []
			for t in list:
				var ab: Vector3 = (t[0] + t[1]) * 0.5
				var bc: Vector3 = (t[1] + t[2]) * 0.5
				var ca: Vector3 = (t[2] + t[0]) * 0.5
				next.append_array([[t[0], ab, ca], [ab, t[1], bc], [ca, bc, t[2]], [ab, bc, ca]])
			list = next
		for t in list: for p in t:
			ov.append(p)
			on.append(n[i])
			oc.append(c[i])
	out[Mesh.ARRAY_VERTEX] = ov
	out[Mesh.ARRAY_NORMAL] = on
	out[Mesh.ARRAY_COLOR] = oc
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	made.surface_set_material(0, m.surface_get_material(0))
	_finer[key] = made
	return made
