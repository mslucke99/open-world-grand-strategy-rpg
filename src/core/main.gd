extends Node
func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	for a in args: if a.begins_with("--realms="): World.usual = int(a.get_slice("=", 1))
	for a in args:
		if a.begins_with("--test"):
			var s: GDScript = load("res://src/tests/tests.gd")
			if s == null or not s.can_instantiate(): # nobody else would ever end it
				print("FAILED: the checks themselves do not compile")
				get_tree().quit(1)
				return
			var t: Node = s.new()
			t.mode = a.get_slice("=", 1)
			add_child(t)
			return
	if "--diagnostics" in args:
		var report := OS.get_environment("BANNERS_PLAYTEST_DIR")
		if report.is_empty():
			var stamp := Time.get_datetime_string_from_system().replace(":", "-")
			report = ProjectSettings.globalize_path("user://playtest-reports/%s-%d" % [stamp, OS.get_process_id()])
		add_child(preload("res://src/core/playtest_recorder.gd").new(report, OS.get_environment("BANNERS_PLAYTEST_OPEN")))
	elif ProjectSettings.get_setting("application/config/release", false): # tools/release sets this. F9 works, and nothing is written before it is pressed
		var stamp := Time.get_datetime_string_from_system().replace(":", "-")
		add_child(preload("res://src/core/playtest_recorder.gd").new(OS.get_executable_path().get_base_dir().path_join("Reports").path_join(stamp), "", true))
	G.boot(self)
	if G.get("ui") == null: _could_not_start()

## If the game's scripts do not load, say so. An empty window tells nobody anything.
func _could_not_start() -> void:
	var l := Label.new()
	l.text = "The game could not start: some of its scripts did not load.\n\nThis usually means the game was updated and Godot has not caught up.\nClose this window and start the game with play.bat, which puts that right.\n\nIf it still happens, the reason is in the newest file in:\n" + ProjectSettings.globalize_path("user://logs")
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 24)
	add_child(l)
