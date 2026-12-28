extends Node
## Playtest-only recorder. Captures the game viewport and writes local session files.
const SAMPLE_SECONDS := 5.0
const CAPTURE_SECONDS := 60.0
const MAX_AUTO_CAPTURES := 60
const MAX_CAMPAIGN_EVENTS := 6000

var directory: String
var events: FileAccess
var boot_ms := Time.get_ticks_msec()
var sample_left := SAMPLE_SECONDS
var capture_left := CAPTURE_SECONDS
var auto_count := 0
var capture_id := 0
var campaign_events := 0
var pending := false
var last_field := 0
var was_dead := false
var worst_frame := 0.0
var slow_frames := 0

func _init(path: String) -> void:
	directory = path
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	var error := DirAccess.make_dir_recursive_absolute(directory)
	if error != OK:
		push_error("Could not create playtest report directory: %s" % error_string(error))
		queue_free()
		return
	events = FileAccess.open(directory.path_join("events.jsonl"), FileAccess.WRITE)
	if events == null:
		push_error("Could not open playtest event log: %s" % error_string(FileAccess.get_open_error()))
		queue_free()
		return
	_write("session_started", {"build": OS.get_environment("BANNERS_PLAYTEST_BUILD"), "os": OS.get_name(), "godot": Engine.get_version_info().string,
		"gpu": RenderingServer.get_video_adapter_name(), "format": 1})
	G.toast.connect(_toast)
	print("Playtest reports: ", directory)

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	match event.physical_keycode:
		KEY_F8: _capture("good", true)
		KEY_F9: _capture("issue", true)
		_: return
	get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if events == null: return
	worst_frame = maxf(worst_frame, delta)
	if delta > 0.05: slow_frames += 1
	var field: Node3D = G.field
	var loaded := is_instance_valid(field) and is_instance_valid(field.player) and G.world != null
	var field_id := field.get_instance_id() if loaded else 0
	if field_id != last_field:
		last_field = field_id
		was_dead = false
		if loaded:
			if not G.world.event.is_connected(_world_event): G.world.event.connect(_world_event)
			_write("field_entered", _context())
			capture_left = 12.0
		else:
			_write("returned_to_menu")
	if loaded:
		if field.player.dead and not was_dead: _capture("defeat", false)
		was_dead = field.player.dead
		if not get_tree().paused:
			capture_left -= delta
			if capture_left <= 0.0:
				capture_left = CAPTURE_SECONDS
				_capture("interval", false)
	sample_left -= delta
	if sample_left > 0.0: return
	sample_left = SAMPLE_SECONDS
	var sample := _context()
	sample.merge({"fps": Engine.get_frames_per_second(), "worst_frame_ms": snappedf(worst_frame * 1000.0, 0.1),
		"frames_over_50_ms": slow_frames, "draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"video_memory_mib": roundi(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0),
		"paused": get_tree().paused, "graphics": Look.level})
	_write("sample", sample)
	worst_frame = 0.0
	slow_frames = 0

func _context() -> Dictionary:
	var field: Node3D = G.field
	if not is_instance_valid(field) or not is_instance_valid(field.player) or G.world == null: return {"scene": "menu"}
	var world: World = G.world
	var player: Player = field.player
	var at: Vector2 = field.flat(player.position)
	var place := world.nearest_sett(at)
	return {"scene": "dungeon" if field.dungeon else "campaign", "seed": world.s.seed,
		"hour": snappedf(world.s.hour, 0.01), "difficulty": world.s.diff, "realm": world.s.player_nation,
		"weather": Logistics.WEATHER[world.logistics.weather()], "season": Country.SEASONS[Country.season(world)],
		"location": [roundi(at.x), roundi(player.position.y), roundi(at.y)], "facing": roundi(rad_to_deg(player.yaw)),
		"nearest_settlement": place.get("name", ""), "settlement_distance_m": roundi(at.distance_to(place.get("pos", at))),
		"hp": roundi(G.hero.hp), "mounted": player.mounted, "danger": field.in_danger,
		"battle": field.live != null, "nearby_actors": field.actors.size(), "ambience": field.soundscape.level.duplicate()}

func _capture(reason: String, manual: bool) -> void:
	if events == null: return
	if manual: _write("bookmark", {"reason": reason, "context": _context()})
	if pending or DisplayServer.get_name() == "headless" or (not manual and auto_count >= MAX_AUTO_CAPTURES): return
	pending = true
	if not manual: auto_count += 1
	capture_id += 1
	var name := "%04d-%s.jpg" % [capture_id, reason]
	var context := _context()
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if image == null or image.is_empty():
		_write("capture_failed", {"reason": reason})
		pending = false
		return
	if image.get_width() > 1440:
		var height := roundi(image.get_height() * 1440.0 / image.get_width())
		image.resize(1440, height, Image.INTERPOLATE_BILINEAR)
	var result := image.save_jpg(directory.path_join(name), 0.88)
	if result == OK:
		context.merge({"file": name, "reason": reason})
		_write("screenshot", context)
		if manual and is_instance_valid(G.field): G.say("Playtest marker saved: " + reason, Color.LIGHT_BLUE)
	else:
		_write("capture_failed", {"reason": reason, "error": error_string(result)})
	pending = false

func _toast(message: String, _color: Color) -> void:
	_record_campaign("message", {"text": message})

func _world_event(kind: String, message: String, _data: Dictionary) -> void:
	_record_campaign("campaign_event", {"event": kind, "text": message})

func _record_campaign(kind: String, data: Dictionary) -> void:
	if campaign_events >= MAX_CAMPAIGN_EVENTS: return
	campaign_events += 1
	if G.world: data["hour"] = snappedf(G.world.s.hour, 0.01)
	_write(kind, data)

func _write(kind: String, data := {}) -> void:
	if events == null: return
	var row := {"kind": kind, "elapsed_ms": Time.get_ticks_msec() - boot_ms}
	row.merge(data)
	events.store_line(JSON.stringify(row))
	events.flush()

func _exit_tree() -> void:
	_write("session_ended")
