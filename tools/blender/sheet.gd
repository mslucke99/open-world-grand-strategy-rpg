extends SceneTree
## Close pictures of each thing on the list in src/tests/drawn.gd, for looking a part over beside the drawing it replaces.
##   godot --path . -s tools/blender/sheet.gd -- camp            a whole set, or the names of things: -- spears target
## Four pictures in a row for each: the code from in front, the part from in front, the code from behind, the part from behind.
## Front is +z, a little from the side and above. Five things to a page, as builds/blender/sheet-NAME-1.png and so on.
## The small beasts are the set "critters"; they face away from +z. Also: -- ship (the trader from her side, her bow and her stern).
const CELL := 400
const VIEWS := [Vector3(0.55, 0.42, 1.0), Vector3(-0.7, 0.30, -1.0)]
var _n := 0
var _cells := [] # [name, viewport]

func _initialize() -> void:
	Look.level = 2
	var drawn: GDScript = load("res://src/tests/drawn.gd")
	var asked := OS.get_cmdline_user_args()
	if "ship" in asked:
		for view: Vector3 in [Vector3(1.0, 0.25, 0.0), Vector3(0.5, 0.35, -1.0), Vector3(-0.5, 0.35, 1.0)]:
			for on in [false, true]:
				Parts.on = on
				var b := MB.new()
				Sites.ship(b, Vector3.ZERO, 0.0, Color(0.24, 0.43, 0.47), Color(0.88, 0.83, 0.70), CLOTH)
				var m := b.mesh()
				_cell("ship", m, AABB(Vector3(-4, -1, -9), Vector3(8, 7, 18)), view)
	else:
		for name: String in drawn.list():
			if name not in asked and drawn.list()[name][0] not in asked: continue
			var b: MB = drawn.draw(name, false)[0]
			var box: AABB = drawn.around(b)
			for view: Vector3 in VIEWS:
				_cell(name, drawn.look_of(name, b), box, view)
				_cell(name, drawn.look_of(name, drawn.draw(name, true)[0]), box, view)
	if _cells.is_empty():
		print("nothing on the list is called ", asked)
		quit(1)
	process_frame.connect(_shoot.bind(asked[0]))
const CLOTH := Color(0.55, 0.24, 0.20)

func _cell(name: String, mesh: Mesh, box: AABB, view: Vector3) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(CELL, CELL)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.61, 0.70, 0.78)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.65, 0.72)
	env.ssao_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	vp.add_child(sun)
	sun.look_at_from_position(view * Vector3(1.0, 0.0, 1.0) + Vector3(1.2, 2.2, 0.0), Vector3.ZERO)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = box.size.length() * 4.0
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	vp.add_child(mi)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * box.size.length() * 6.0
	ground.mesh = plane
	ground.position.y = box.position.y - 0.002
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.55, 0.49, 0.39)
	ground.material_override = paint
	vp.add_child(ground)
	var cam := Camera3D.new()
	cam.fov = 30.0
	cam.near = 0.02
	vp.add_child(cam)
	var mid := box.get_center()
	cam.look_at_from_position(mid + view.normalized() * box.size.length() * 0.5 / sin(deg_to_rad(15.0)) * 0.95, mid)
	_cells.append([name, vp])

func _shoot(what: String) -> void:
	_n += 1
	if _n != 10: return
	DirAccess.make_dir_recursive_absolute("res://builds/blender")
	var wide := 2 if what == "ship" else 4
	var page := 0
	while page * wide * 5 < _cells.size():
		var some := _cells.slice(page * wide * 5, (page + 1) * wide * 5)
		var sheet := Image.create(CELL * wide, CELL * ceili(some.size() / float(wide)), false, Image.FORMAT_RGBA8)
		var names := []
		for i in some.size():
			var im: Image = some[i][1].get_texture().get_image()
			im.convert(Image.FORMAT_RGBA8)
			sheet.blit_rect(im, Rect2i(0, 0, CELL, CELL), Vector2i(i % wide, i / wide) * CELL)
			if i % wide == 0: names.append(some[i][0])
		page += 1
		sheet.save_png("res://builds/blender/sheet-%s-%d.png" % [what, page])
		print("SHEET builds/blender/sheet-%s-%d.png, rows from the top: %s" % [what, page, ", ".join(names)])
	quit()
