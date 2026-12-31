extends SceneTree
## A picture of the plain set beside the detailed one, in the game's own painter. usage (with a window):
##   godot --path . -s tools/blender/look.gd -- props|berta|face|turn|heads|swing
## inn, rooms and wares show the household set; add "old" to see the code drawings instead. usage: -- inn [old]
## turn and heads are the detailed one alone, from four sides; swing is the same with her arms out, to see what they pass through.
const PROPS := ["barrel", "crate", "sack", "stool", "pot"]
const PAINT := {"skin": Color(0.83, 0.61, 0.47), "hair": Color(0.26, 0.15, 0.11), "coat": Color(0.27, 0.31, 0.37), "cloak": Color(0.38, 0.42, 0.48),
	"trim": Color(0.65, 0.50, 0.25), "hose": Color(0.25, 0.25, 0.27), "iris": Color(0.30, 0.42, 0.34), "lip": Color(0.76, 0.48, 0.39), "blush": Color(0.83, 0.57, 0.44),
	"steel": Color(0.47, 0.50, 0.53), "leather": Color(0.29, 0.19, 0.13)}
const AT := {"head": Vector3(0, 1.47, 0), "body": Vector3.ZERO, "leg_l": Vector3(-0.135, 0.80, 0), "leg_r": Vector3(0.135, 0.80, 0), "arm_l": Vector3(-0.304, 1.403, 0),
	"arm_r": Vector3(0.304, 1.403, 0), "fore_l": Vector3(-0.304, 1.103, 0), "fore_r": Vector3(0.304, 1.103, 0), "brow_l": Vector3(-0.049, 1.675, -0.117), "brow_r": Vector3(0.049, 1.675, -0.117), "lids": Vector3(0, 1.6545, -0.1125)}
# what, across, back, width and depth, as the house plans give them
const ROOMS := {
	"inn": [["~table", -3.6, 0.0, 2.0, 1.5], ["longtable", 0.6, 0.0, 4.0, 1.5], ["chest", 4.2, -0.3, 1.5, 1.0], ["hearth", -3.4, 3.2, 2.5, 1.0], ["wine", -0.2, 3.2, 2.5, 0.5], ["kitchen", 2.9, 3.0, 2.0, 1.0], ["counter", 0.6, -2.4, 3.5, 1.0]],
	"rooms": [["bed", -4.6, 0.0, 1.5, 2.5], ["bunk", -2.7, 0.2, 1.5, 2.5], ["pallet", -0.9, -0.2, 1.0, 2.0], ["desk", 1.3, -0.3, 2.0, 1.0], ["bench", 4.2, 0.0, 3.0, 1.0],
		["books", -4.3, 3.6, 2.0, 0.5], ["shelves", -1.8, 3.6, 2.5, 0.5], ["dresser", 0.7, 3.6, 2.0, 0.5], ["wardrobe", 2.7, 3.6, 1.5, 0.5], ["clock", 3.9, 3.6, 0.5, 0.5], ["strongbox", 4.9, 3.4, 1.0, 1.0],
		["washstand", -4.6, -2.6, 1.0, 0.5], ["rack", -2.4, -2.6, 2.0, 0.5], ["coats", 0.0, -2.6, 1.5, 0.5]]}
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
	sun.directional_shadow_max_distance = 12.0 # everything here is near: sharp shadows, and no stripes on skin
	sun.shadow_normal_bias = 2.0
	root.add_child(sun)
	var b := MB.new()
	b.box(Vector3(0, -0.05, 0), Vector3(30, 0.1, 30), Color(0.55, 0.49, 0.39))
	if ROOMS.has(what) or what == "wares":
		Look.level = 1
		Parts.on = "old" not in OS.get_cmdline_user_args()
		var r := RandomNumberGenerator.new()
		r.seed = 4
		for q: Array in ROOMS.get(what, []):
			Furnish.draw(q[0], b, Vector3(-q[1], 0, q[2]), PI, q[3], q[4], r, {})
		if what == "wares":
			b.box(Vector3(0, 0.45, 0), Vector3(2.4, 0.1, 1.0), Color(0.55, 0.38, 0.22))
			Wares.mug(b, Vector3(0.95, 0.5, -0.2))
			Wares.bottle(b, Vector3(0.72, 0.5, -0.15), Wares.DYES[3])
			Wares.candle(b, Vector3(0.48, 0.5, -0.2))
			for k in 3: Wares.meal(b, Vector3(0.15 - k * 0.38, 0.5, -0.2), k)
			Wares.pot(b, Vector3(-0.98, 0.5, -0.15), Wares.DYES[1])
			Wares.lantern(b, Vector3(0.95, 0.5, 0.25), 0.3)
			Parts.piece(b, "scales", Vector3(0.25, 0.5, 0.22), PI)
			Parts.piece(b, "plate", Vector3(-0.35, 0.51, 0.22), 0.0, {"glaze": Color(0.85, 0.80, 0.70), "dye": Color(0.36, 0.48, 0.60)})
			Parts.piece(b, "irons", Vector3(-0.85, 0.5, 0.25), PI)
	if what in ["turn", "heads", "swing"]:
		Look.level = 1
		var yaws := [0.0, 0.7, PI / 2.0, PI]
		for i in 4:
			var turned := Transform3D(Basis(Vector3.UP, yaws[i]), Vector3((1.5 - i) * (0.46 if what == "heads" else 1.1), 0, 0))
			for name: String in AT:
				var open := Basis.from_scale(Vector3(1, 0.05, 1)) if name == "lids" else Basis.IDENTITY
				var place := Transform3D(open, AT[name])
				if what == "swing" and (name.begins_with("arm_") or name.begins_with("fore_")): # turned about the shoulder
					var shoulder: Vector3 = AT["arm_l" if name.ends_with("_l") else "arm_r"]
					var lift := Basis(Vector3.RIGHT, [0.4, 0.8, 1.5, -0.6][i])
					place = Transform3D(lift, shoulder + lift * (AT[name] - shoulder))
				Parts.add(b, "berta", turned * place, PAINT, name.replace("leg_l", "leg").replace("leg_r", "leg"))
	for fine in ([] if what in ["turn", "heads", "swing", "wares"] or ROOMS.has(what) else [false, true]): # plain on the left of the picture, detailed on the right
		Look.level = 1 if fine else 0
		if what == "props":
			for i in PROPS.size():
				var at := Vector3((-1.0 if fine else 1.0) * (0.55 + (i % 3) * 0.78), 0, (i / 3) * 0.95)
				Parts.put(b, PROPS[i], at, 0.5, 1.0 if PROPS[i] != "crate" else 0.7, {"glaze": Color(0.35, 0.50, 0.65)})
		else:
			var x := -0.55 if fine else 0.55
			for name: String in AT:
				var object := name.replace("leg_l", "leg").replace("leg_r", "leg")
				var open := Basis.from_scale(Vector3(1, 0.05, 1)) if name == "lids" else Basis.IDENTITY
				Parts.add(b, "berta", Transform3D(open, AT[name] + Vector3(x, 0, 0)), PAINT, object)
	root.add_child(b.node())
	var cam := Camera3D.new()
	cam.fov = 34
	root.add_child(cam)
	var views := {"props": [Vector3(0, 3.3, -3.9), Vector3(0, 0.15, 0.45)], "berta": [Vector3(0, 1.45, -3.9), Vector3(0, 0.95, 0)], "face": [Vector3(0, 1.66, -1.75), Vector3(0, 1.60, 0)],
		"turn": [Vector3(0, 1.35, -6.3), Vector3(0, 0.95, 0)], "heads": [Vector3(0, 1.68, -2.75), Vector3(0, 1.56, 0)],
		"swing": [Vector3(0, 1.45, -6.3), Vector3(0, 1.05, 0)],
		"inn": [Vector3(0, 6.2, -9.0), Vector3(0, 0.3, 0.8)], "rooms": [Vector3(0, 7.4, -10.4), Vector3(0, 0.3, 0.7)], "wares": [Vector3(0, 1.55, -1.85), Vector3(0, 0.5, 0.05)]}
	cam.look_at_from_position(views[what][0], views[what][1])
	DirAccess.make_dir_recursive_absolute("res://builds/blender")
	process_frame.connect(func():
		_n += 1
		if _n == 8:
			root.get_texture().get_image().save_png("res://builds/blender/sets-%s%s.png" % [what, "" if Parts.on else "-old"])
			quit())
