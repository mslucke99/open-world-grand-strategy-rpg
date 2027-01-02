extends RefCounted
## Pictures of what grows, at eye height, one kind of country after another: --play=plants --look=1 [--year=0.2] [--far-shore] [--time]
## With --time it also says what the detailed plants near you cost: the same picture with them and without, in turns.
var pt: Node
var eye: Camera3D
func _init(p: Node) -> void: pt = p

func _arg(name: String, otherwise: float) -> float:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--%s=" % name): return a.get_slice("=", 1).to_float()
	return otherwise

func run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	G.new_game(77, 0, 1, "knight", "Tester")
	pt.prepare("knight", 12, 0)
	var f: Node3D = G.field
	RegionalArt.abroad = "--far-shore" in OS.get_cmdline_user_args()
	RenderingServer.viewport_set_measure_render_time(pt.get_viewport().get_viewport_rid(), true)
	eye = Camera3D.new()
	eye.far = 4000.0
	eye.fov = 65.0
	f.add_child(eye)
	var find = preload("res://src/tests/tree_playtest.gd").new(pt)
	for biome: int in ([3, 4, 1, 5] if RegionalArt.abroad else [3, 4, 2, 5, 6, 7, 1]):
		var p: Vector2 = find._thickest(biome)
		pt.get_tree().paused = false
		G.world.s.hour = floorf(Country.YEAR * _arg("year", 0.2)) * 24.0 + 10.5
		f.place_player(p)
		f.player.veil = 1000.0
		await pt.wait(1.5)
		while not f._todo.is_empty(): await pt.wait(0.25)
		await pt.wait(1.5)
		f.thicket.update(true)
		f.player.hide()
		pt.get_tree().paused = true
		var name: String = Land.BIOME_NAMES[biome].to_lower().replace(" ", "-") + ("-far" if RegionalArt.abroad else "")
		for k in 3: # out, and down at what grows by your feet
			var from: Vector3 = f.player.position + Vector3.UP * 1.65
			eye.global_position = from
			eye.look_at(from + Vector3(cos(k * 2.1), [-0.12, -0.16, -0.45][k], sin(k * 2.1)))
			eye.make_current()
			await pt.wait(0.35)
			await pt.shot("plants-%s-%d" % [name, k])
		if "--time" in OS.get_cmdline_user_args(): await _time(name)
		f.player.show()
		f.player.cam.make_current()
	pt.get_tree().paused = false

func _time(name: String) -> void:
	var t = G.field.thicket
	var more := []
	var plain := []
	var tris := []
	for round in 9:
		for with in [false, true]:
			if with:
				t._low_known = 0
				t.update(true)
			else:
				for g in t._low: t._back(t._low[g])
				t._low.clear()
			await pt.wait(0.35)
			var list := []
			for i in 90:
				await pt.get_tree().process_frame
				list.append(RenderingServer.viewport_get_measured_render_time_gpu(pt.get_viewport().get_viewport_rid()))
			list.sort()
			(more if with else plain).append(list[45])
			if round == 0: tris.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0))
	var gain := []
	for i in more.size(): gain.append(more[i] - plain[i])
	gain.sort()
	plain.sort()
	var us := Time.get_ticks_usec()
	for i in 20:
		t._low_known = 0
		t.update(true)
	print("%s: graphics chip %.1f ms, the detailed small plants %+.2f ms, %dk and %dk triangles, working them out again %.2f ms" % [name, plain[4], gain[4], tris[0], tris[1], (Time.get_ticks_usec() - us) / 20000.0])
