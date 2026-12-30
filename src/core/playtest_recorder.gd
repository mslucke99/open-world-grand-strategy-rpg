extends Node
## Playtest-only recorder. Captures the game viewport and writes local session files.
## F8 marks a good moment. F9 marks a problem: it takes a picture, keeps a copy of the campaign beside it and asks for a line about what went wrong.
## In a release it is quiet: it takes no pictures by itself and writes nothing at all until F8 or F9 is pressed. Then the report begins with what happened lately.
## Such a copy can be opened again (Reopen.cmd, or BANNERS_PLAYTEST_OPEN). It then plays under a save of its own, so neither the copy nor your campaign changes.
const Trail := preload("res://src/core/playtest_trail.gd")
const MOMENT := "user://playtest_moment.dat"
const SAMPLE_SECONDS := 5.0
const CAPTURE_SECONDS := 60.0
const MAX_AUTO_CAPTURES := 60
const MAX_CAMPAIGN_EVENTS := 6000
const HELD := 400            # how many lines a quiet recorder remembers before anybody has asked for a report

var directory: String
var events: FileAccess
var quiet := false
var _held := []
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
var trail: Trail
var reopen := ""             # a kept moment to start from
var note: LineEdit           # open while you are writing
var _note_layer: CanvasLayer
var _note_id := 0
var _before := []            # how the game was before the note: [paused, mouse mode]

func _init(path: String, moment := "", quiet_ := false) -> void:
	directory = path
	reopen = moment
	quiet = quiet_
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	if not quiet and not _open_report():
		queue_free()
		return
	Prefs.notes = true
	G.toast.connect(_toast)
	if not quiet: print("Playtest reports: ", directory)
	_after_boot.call_deferred()

func _exit_tree() -> void:
	Prefs.notes = false
	if note != null: _write("note", {"mark": _note_id, "text": note.text.strip_edges()}) # the window was closed while you were writing
	if trail: trail.ended(false)
	_write("session_ended", trail.summary() if trail else {})

## Makes the folder and the event log, if they are not there yet. A game that sits where nothing may be written keeps its reports beside the saves.
func _open_report() -> bool:
	if events != null: return true
	for path: String in [directory, ProjectSettings.globalize_path("user://Reports").path_join(directory.get_file())]:
		if DirAccess.make_dir_recursive_absolute(path) != OK: continue
		events = FileAccess.open(path.path_join("events.jsonl"), FileAccess.WRITE)
		if events == null: continue
		directory = path
		var build := OS.get_environment("BANNERS_PLAYTEST_BUILD")
		_write("session_started", {"build": build if build != "" else str(ProjectSettings.get_setting("application/config/version", "")), "os": OS.get_name(),
			"godot": Engine.get_version_info().string, "gpu": RenderingServer.get_video_adapter_name(), "format": 1})
		for line in _held: events.store_line(line)
		_held.clear()
		events.flush()
		return true
	push_error("Could not write playtest reports to %s: %s" % [directory, error_string(FileAccess.get_open_error())])
	return false

func _after_boot() -> void: # the panels are there now
	if (events == null and not quiet) or G.ui == null: return
	trail = Trail.new(_write)
	if reopen != "": _open_moment()

func _where() -> String: # for the player
	return "the folder Reports beside the game" if directory.begins_with(OS.get_executable_path().get_base_dir()) else directory.get_base_dir()

func _open_moment() -> void:
	var problem := ""
	if G._read(reopen).is_empty(): problem = "it could not be read, or belongs to another version"
	else:
		for k in Saves.KINDS: # or a broken copy would open the moment before this one
			for file in [Saves.slot(MOMENT, k), Saves.slot(MOMENT, k) + ".bak"]: if FileAccess.file_exists(file): DirAccess.remove_absolute(file)
		var error := DirAccess.copy_absolute(reopen, MOMENT)
		if error != OK: problem = error_string(error)
		else:
			G.SAVE = MOMENT
			if not G.load_game(): problem = "it could not be loaded"
	_write("moment_opened" if problem == "" else "moment_failed", {"file": reopen.get_file(), "problem": problem})
	G.say("Opened a kept moment. Your own campaign is not touched" if problem == "" else "The kept moment did not open: " + problem, Color.LIGHT_BLUE if problem == "" else Color.TOMATO)

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	if note != null:
		if event.physical_keycode == KEY_ESCAPE: _finish_note("")
		elif event.physical_keycode not in [KEY_F8, KEY_F9]: return # the rest is typing
		get_viewport().set_input_as_handled()
		return
	match event.physical_keycode:
		KEY_F8: _capture("good", true)
		KEY_F9: _issue()
		_: return
	get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if events == null and not quiet: return
	worst_frame = maxf(worst_frame, delta)
	if delta > 0.05: slow_frames += 1
	var field: Node3D = G.field
	var loaded := is_instance_valid(field) and is_instance_valid(field.player) and G.world != null
	var field_id := field.get_instance_id() if loaded else 0
	if field_id != last_field:
		last_field = field_id
		if trail: trail.ended(true)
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
		if trail and not get_tree().paused: trail.tick(field, field.flat(field.player.position), delta)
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

# ---------------------------------------------------------------- F9
func _issue() -> void:
	if _note_id > 0 or not _open_report(): return
	var id := capture_id + 1
	_note_id = id
	await _capture("issue", true)
	id = capture_id if DisplayServer.get_name() != "headless" else id
	_note_id = id
	var file := "%04d-issue.save.dat" % id
	if G.field != null and is_instance_valid(G.field.player):
		var exact: bool = G.can_save()
		var kept: bool = G.save_copy(directory.path_join(file))
		_write("moment_kept" if kept else "moment_lost", {"mark": id, "file": file, "as_it_was": exact, "opens": "here" if exact else "at the entrance" if G.field.dungeon else "on your feet" if G.field.player.dead else "beside the battle"})
	_ask_note()

func _ask_note() -> void:
	get_parent().move_child(self, -1) # last in the tree hears the keys first
	_before = [get_tree().paused, Input.mouse_mode]
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_note_layer = CanvasLayer.new()
	_note_layer.layer = 90
	var box := PanelContainer.new()
	box.theme = G.ui.panel.theme
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.offset_top = 90.0
	box.custom_minimum_size = Vector2(720, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	var title := Label.new()
	title.text = "What went wrong?" if G.field == null else "What went wrong? The picture and this moment are kept."
	title.add_theme_font_size_override("font_size", 20)
	note = LineEdit.new()
	note.placeholder_text = "One line is plenty"
	note.max_length = 500
	note.text_submitted.connect(_finish_note)
	var hint := Label.new()
	hint.text = "[Enter] keeps it.  [Esc] goes on without a note." + ("  It all stays on this computer, in %s." % _where() if quiet else "")
	hint.add_theme_font_size_override("font_size", 13)
	for c in [title, note, hint]: v.add_child(c)
	box.add_child(v)
	_note_layer.add_child(box)
	add_child(_note_layer)
	note.grab_focus()

func _finish_note(words: String) -> void:
	if note == null: return
	_write("note", {"mark": _note_id, "text": words.strip_edges()})
	note = null
	_note_id = 0
	_note_layer.queue_free()
	get_tree().paused = _before[0]
	Input.mouse_mode = _before[1]
	if is_instance_valid(G.field): G.say("Kept in %s. Please send the newest one to whoever gave you the game" % _where() if quiet else "Playtest note saved" if words.strip_edges() != "" else "Playtest marker saved without a note", Color.LIGHT_BLUE)

# ---------------------------------------------------------------- pictures
func _capture(reason: String, manual: bool) -> void:
	if not manual and quiet: return
	if not _open_report(): return
	if manual:
		while pending: await get_tree().process_frame # an automatic picture is being written; yours comes after it
		_write("bookmark", {"reason": reason, "mark": capture_id + 1, "context": _context()})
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
		if manual and reason != "issue" and is_instance_valid(G.field): G.say("A picture is in %s" % _where() if quiet else "Playtest marker saved: " + reason, Color.LIGHT_BLUE)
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
	if events == null and not quiet: return
	var row := {"kind": kind, "elapsed_ms": Time.get_ticks_msec() - boot_ms}
	row.merge(data)
	if events == null: # nobody has asked for a report yet
		_held.append(JSON.stringify(row))
		if _held.size() > HELD: _held.pop_front()
		return
	events.store_line(JSON.stringify(row))
	events.flush()
