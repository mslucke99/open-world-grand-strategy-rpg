class_name Prefs extends RefCounted
## What this player likes, on this machine: how fast the mouse turns, which way is up, and whether the game fills the screen.
const FILE := "user://prefs.cfg"
const SLOWEST := 0.2
const FASTEST := 3.0
static var mouse := 1.0      # times the usual speed
static var invert := false   # pull the mouse towards you to look up
static var full := false
static var quiet := true     # nothing on the screen unless it has just changed
static var words := 1.0      # how large what people say is written: 0.8 to 1.8
static var unhurried := false # the three years go by, or wait
static var remind := true    # the journal says where you were going, under each question. Never an arrow
static var notes := false    # F9 is listening (main.gd says so)
static var _keep := true

static func setup() -> void:
	for a in OS.get_cmdline_args() + OS.get_cmdline_user_args():
		if a.begins_with("--play") or a.begins_with("--test"): _keep = false # a scripted run is the same everywhere, and leaves nothing behind
	if not _keep: return
	take(FILE)
	if DisplayServer.get_name() == "headless": return
	if full: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else: _fit()

static func take(path: String) -> void:
	var c := ConfigFile.new()
	if c.load(path) != OK: return
	mouse = clampf(float(c.get_value("mouse", "speed", mouse)), SLOWEST, FASTEST)
	invert = bool(c.get_value("mouse", "invert", invert))
	full = bool(c.get_value("screen", "full", full))
	quiet = bool(c.get_value("screen", "quiet", quiet))
	words = clampf(float(c.get_value("screen", "words", words)), 0.8, 1.8)
	remind = bool(c.get_value("screen", "remind", remind))
	unhurried = bool(c.get_value("story", "unhurried", unhurried))

static func save(path := FILE) -> void:
	if not _keep and path == FILE: return
	var c := ConfigFile.new()
	c.set_value("mouse", "speed", mouse)
	c.set_value("mouse", "invert", invert)
	c.set_value("screen", "full", full)
	c.set_value("screen", "quiet", quiet)
	c.set_value("screen", "words", words)
	c.set_value("screen", "remind", remind)
	c.set_value("story", "unhurried", unhurried)
	c.save(path)

## How far to turn for a movement of the mouse: x to the side, y up and down.
static func turn(rel: Vector2) -> Vector2: return Vector2(rel.x * 0.0026, rel.y * (-0.0022 if invert else 0.0022)) * mouse

static func fill(on: bool) -> void:
	full = on
	save()
	if DisplayServer.get_name() == "headless": return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)
	if not on: _fit()

static func _fit() -> void: # the usual window is bigger than some laptops
	var room := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen()).size
	var size := DisplayServer.window_get_size_with_decorations()
	if size.x > room.x or size.y > room.y: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED)
