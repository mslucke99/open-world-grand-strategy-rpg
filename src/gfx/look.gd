class_name Look extends RefCounted
## How much of the machine the picture may use. Chosen once by what card there is, and changed in the pause menu.
const NAMES := ["Light", "Balanced", "Rich"]
const FILE := "user://look.cfg"
const GRASS := [0.45, 1.0, 1.5]
static var level := -1
static var _keep := true

static func ready() -> void:
	if level >= 0: return
	level = 2 if RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU else 1
	for a in OS.get_cmdline_args() + OS.get_cmdline_user_args():
		if a.begins_with("--play") or a.begins_with("--test"): # a scripted run looks the same everywhere, and leaves nothing behind
			level = 1
			_keep = false
	for a in OS.get_cmdline_args() + OS.get_cmdline_user_args(): if a.begins_with("--look="): level = clampi(int(a.substr(7)), 0, 2)
	if not _keep: return
	var c := ConfigFile.new()
	if c.load(FILE) == OK: level = clampi(int(c.get_value("look", "level", level)), 0, 2)

static func choose(n: int, f: Node3D) -> void:
	level = clampi(n, 0, 2)
	if _keep:
		var c := ConfigFile.new()
		c.set_value("look", "level", level)
		c.save(FILE)
	if f: apply(f)

static func apply(f: Node3D) -> void:
	ready()
	f.env.ssao_enabled = level > 0
	f.env.glow_enabled = level > 0
	f.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if level == 0 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	f.sun.directional_shadow_max_distance = [80, 145, 210][level]
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096][level], true)
	if f.meadow: f.meadow.clear()
	fit(f)

static func fit(f: Node3D) -> void: # a big screen is drawn a little smaller and sharpened, unless the card is up to it
	var v := f.get_viewport()
	if v == null: return
	var size := v.get_visible_rect().size
	if v is Window: size = Vector2(v.size)
	var most: float = [1.0e6, 1.75e6, 9.0e6][level]
	var k := clampf(sqrt(most / maxf(size.x * size.y, 1.0)), 0.5, 1.0)
	v.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if k < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR
	v.scaling_3d_scale = k
	v.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][level]
	v.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if level == 0 else Viewport.SCREEN_SPACE_AA_DISABLED
