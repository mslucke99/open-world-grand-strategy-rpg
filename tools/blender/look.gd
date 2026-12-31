extends SceneTree
## A picture of the plain set beside the detailed one, in the game's own painter. usage (with a window):
##   godot --path . -s tools/blender/look.gd -- props|berta|face
const PROPS := ["barrel", "crate", "sack", "stool", "pot"]
const PAINT := {"skin": Color(0.83, 0.61, 0.47), "hair": Color(0.26, 0.15, 0.11), "coat": Color(0.27, 0.31, 0.37), "cloak": Color(0.38, 0.42, 0.48),
	"trim": Color(0.65, 0.50, 0.25), "hose": Color(0.25, 0.25, 0.27), "iris": Color(0.30, 0.42, 0.34), "lip": Color(0.76, 0.48, 0.39), "blush": Color(0.83, 0.57, 0.44),
	"steel": Color(0.47, 0.50, 0.53), "leather": Color(0.29, 0.19, 0.13)}
const AT := {"head": Vector3(0, 1.47, 0), "body": Vector3.ZERO, "leg_l": Vector3(-0.135, 0.80, 0), "leg_r": Vector3(0.135, 0.80, 0), "arm_l": Vector3(-0.304, 1.403, 0),
	"arm_r": Vector3(0.304, 1.403, 0), "fore_l": Vector3(-0.304, 1.103, 0), "fore_r": Vector3(0.304, 1.103, 0), "brow_l": Vector3(-0.049, 1.675, -0.117), "brow_r": Vector3(0.049, 1.675, -0.117)}
var _n := 0

func _initialize() -> void:
	var what: String = (OS.get_cmdline_user_args() + PackedStringArray(["props"]))[0]
	root.size = Vector2i(1600, 900)
	root.msaa_3d = Viewport.MSAA_4X
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.61, 0.70, 0.78)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.65, 0.72)
	env.ssao_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.75, 2.55, 0)
	sun.shadow_enabled = true
	sun.light_energy = 1.1
	root.add_child(sun)
	var b := MB.new()
	b.box(Vector3(0, -0.05, 0), Vector3(30, 0.1, 30), Color(0.55, 0.49, 0.39))
	for fine in [false, true]: # plain on the left of the picture, detailed on the right
		Look.level = 1 if fine else 0
		if what == "props":
			for i in PROPS.size():
				var at := Vector3((-1.0 if fine else 1.0) * (0.55 + (i % 3) * 0.78), 0, (i / 3) * 0.95)
				Parts.put(b, PROPS[i], at, 0.5, 1.0 if PROPS[i] != "crate" else 0.7, {"glaze": Color(0.35, 0.50, 0.65)})
		else:
			var x := -0.55 if fine else 0.55
			for name: String in AT:
				var object := name.replace("leg_l", "leg").replace("leg_r", "leg")
				Parts.add(b, "berta", Transform3D(Basis.IDENTITY, AT[name] + Vector3(x, 0, 0)), PAINT, object)
	var mi := MeshInstance3D.new()
	mi.mesh = b.mesh()
	root.add_child(mi)
	var cam := Camera3D.new()
	cam.fov = 34
	root.add_child(cam)
	var views := {"props": [Vector3(0, 3.3, -3.9), Vector3(0, 0.15, 0.45)], "berta": [Vector3(0, 1.45, -3.9), Vector3(0, 0.95, 0)], "face": [Vector3(0, 1.66, -1.75), Vector3(0, 1.60, 0)]}
	cam.look_at_from_position(views[what][0], views[what][1])
	DirAccess.make_dir_recursive_absolute("res://builds/blender")
	process_frame.connect(func():
		_n += 1
		if _n == 8:
			root.get_texture().get_image().save_png("res://builds/blender/sets-%s.png" % what)
			quit())
