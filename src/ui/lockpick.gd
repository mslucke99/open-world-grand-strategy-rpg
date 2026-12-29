class_name LockPick extends Control
## The lock, seen from the side, with your pick under one pin. The world goes on behind it: somebody may be coming down the street.
const TALL := 118.0          # how far a pin can travel, in pixels
const WORDS := {"loose": "Loose. It is not that one's turn", "short": "Not far enough", "false": "It clicks, and nothing turns. That was not the real cut", "set": "It holds", "slip": "Too far", "broke": "The pick snaps", "wound": "The clockwork takes one back", "open": "Open"}
var lock := {}
var hold := false            # for the playtest, which has no fingers
var said := ""
var _title := ""
var _done := Callable()
var _quit := Callable()
var _t := 0.0
var _said_t := 0.0
var _out := -1.0
var _shake := 0.0

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

func begin(l: Dictionary, title: String, done: Callable, quit := Callable()) -> void:
	lock = l
	_title = title
	_done = done
	_quit = quit
	_out = -1.0
	said = ""
	hold = false
	visible = true
func end() -> void:
	if not visible: return
	visible = false
	hold = false
	if _out < 0.0 and _quit.is_valid(): _quit.call()

func input(e: InputEvent) -> bool: # true when it was meant for us
	if e is InputEventMouseMotion: return false
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP: _move(-1)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN: _move(1)
		elif e.button_index == MOUSE_BUTTON_RIGHT: end()
		return true
	if not e is InputEventKey or not e.pressed or e.echo: return true
	match e.physical_keycode:
		KEY_A, KEY_LEFT: _move(-1)
		KEY_D, KEY_RIGHT: _move(1)
		KEY_ESCAPE, KEY_E, KEY_S: end()
	return true
func _move(by: int) -> void:
	if _out >= 0.0: return
	Locks.move(lock, by)
	Sfx.play("pin")

func _process(dt: float) -> void:
	if not visible or G.field == null: return
	if G.ui.panel.visible: return # a panel is in front: the world has stopped
	if G.field.player.dead: return end()
	dt = minf(dt, 0.05)
	_t += dt
	_said_t -= dt
	_shake = maxf(_shake - dt * 3.0, 0.0)
	queue_redraw()
	if _out >= 0.0:
		_out += dt
		if _out > 0.45:
			visible = false
			_done.call()
		return
	var lift: bool = hold or Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_SPACE) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var was: bool = lock.lifting
	var what := Locks.tick(lock, dt, lift)
	if was and not lift and what == "": what = Locks.let_go(lock)
	if what != "": _tell(what)

func _tell(what: String) -> void:
	said = WORDS[what]
	_said_t = 2.4
	Sfx.play({"set": "set", "false": "set", "open": "unlock", "broke": "snap", "slip": "clang"}.get(what, "pin"))
	G.field.prowl.noise(G.field.player.position, Locks.NOISE.get(what, 0.05))
	if what in ["slip", "broke"]: _shake = 1.0
	if what == "open": _out = 0.0
	if what == "broke":
		var h: Dictionary = G.hero.h
		h["picks"] = Locks.carried(h) - 1
		if h.picks <= 0:
			G.say("That was your last pick", Color.SALMON)
			end()

func _draw() -> void:
	if lock.is_empty(): return
	var n: int = lock.need.size()
	var wide := 120.0 + n * 74.0
	var c := Vector2(size.x * 0.5, size.y * 0.52) + Vector2(sin(_t * 70.0), 0) * _shake * 5.0
	var box := Rect2(c - Vector2(wide * 0.5, 175), Vector2(wide, 340))
	draw_rect(box.grow(16), Color(0.05, 0.04, 0.035, 0.86))
	Ornament.frame(self, box.grow(16))
	var brass: Color = [Color("#7a5b3a"), Color("#8b7a5c"), Color("#a08142"), Color("#8f98a3"), Color("#c2a14e")][lock.grade]
	draw_rect(box, brass.darkened(0.35))
	for k in 7: draw_rect(Rect2(box.position + Vector2(0, k * box.size.y / 7.0), Vector2(box.size.x, box.size.y / 14.0)), Color(1, 1, 1, 0.022))
	var line := c.y - 8.0                      # where every cut has to be
	var base := line + TALL + 16.0             # where the pins stand
	draw_rect(Rect2(box.position.x, line, box.size.x, box.end.y - line), brass.darkened(0.12)) # the plug, that wants to turn
	var turn: float = float(lock.turn) / n
	draw_rect(Rect2(box.position.x, base + 5, box.size.x, 34), Color(0.03, 0.025, 0.02)) # the keyway
	var band: float = lock.width * TALL
	draw_rect(Rect2(box.position.x, line - band, box.size.x, band * 2.0), Color(1.0, 0.86, 0.45, 0.20))
	draw_line(Vector2(box.position.x, line), Vector2(box.end.x, line), Color(1.0, 0.88, 0.5, 0.85), 1.5)
	var bind := Locks.binding(lock)
	for i in n:
		var x := c.x + (i - (n - 1) * 0.5) * 74.0
		var at: float = lock.at[i]
		var foot := base - at * TALL
		var cut: float = line + (lock.need[i] - at) * TALL
		var here: bool = i == lock.pin
		draw_rect(Rect2(x - 17, box.position.y + 14, 34, base - box.position.y - 9), Color(0.07, 0.06, 0.05)) # its shaft
		var jit := sin(_t * 90.0) * 1.2 if here and lock.lifting and i == bind else 0.0
		var steel := Color("#b9bec4") if not lock.done[i] else Color("#e3c46a")
		draw_rect(Rect2(x - 13 + jit, cut + 1.5, 26, foot - cut - 1.5), Color("#c99a4b") if not lock.done[i] else Color("#e3c46a")) # the part below the cut
		draw_colored_polygon(PackedVector2Array([Vector2(x - 13 + jit, foot), Vector2(x + 13 + jit, foot), Vector2(x + jit, foot + 7)]), Color("#a87c38"))
		var top := cut - 62.0
		draw_rect(Rect2(x - 13 + jit, top, 26, 60.5), steel)
		draw_rect(Rect2(x - 13 + jit, top, 6, 60.5), Color(1, 1, 1, 0.16))
		if lock.trap[i] >= 0.0: # a second cut, and only one of them is real
			var y2: float = line + (lock.trap[i] - at) * TALL
			draw_line(Vector2(x - 13 + jit, y2), Vector2(x + 13 + jit, y2), Color(0.07, 0.06, 0.05), 3.0)
		var last := Vector2(x, box.position.y + 16) # the spring
		var coils := 9
		for k in coils:
			var p := Vector2(x + (11 if k % 2 == 0 else -11), lerpf(box.position.y + 18, top, (k + 1.0) / coils))
			draw_line(last, p, Color(0.62, 0.64, 0.66), 2.0)
			last = p
		if lock.sees and i == bind and not lock.done[i]: draw_circle(Vector2(x, box.end.y - 12), 4.0 + sin(_t * 5.0), Color(1.0, 0.82, 0.35))
		if lock.done[i]: draw_circle(Vector2(x, box.end.y - 12), 3.0, Color("#9fce8a"))
	var tip := Vector2(c.x + (lock.pin - (n - 1) * 0.5) * 74.0, base - lock.at[lock.pin] * TALL + 9.0) # your pick
	var hand := Vector2(box.position.x - 46, base + 30)
	var col := Color("#d5d8dc").lerp(Color("#e0563c"), lock.strain)
	var mid := Vector2(tip.x - 20, base + 24)
	draw_polyline(PackedVector2Array([hand, mid, tip]), Color(0, 0, 0, 0.5), 8.0)
	draw_polyline(PackedVector2Array([hand, mid, tip]), col, 4.0)
	draw_line(hand - Vector2(38, -7), hand, Color("#5b3d25"), 12.0)
	draw_line(Vector2(box.end.x + 40, base + 24 + turn * 30.0), Vector2(box.end.x - 26, base + 24), Color("#9aa0a6"), 6.0) # and the one that turns
	var hud: Hud = G.ui.hud
	var f := hud.get_theme_default_font()
	var put := func(p: Vector2, s: String, k: int, col_: Color, w := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
		draw_string_outline(f, p, s, align, w, k, 5, Color(0, 0, 0, 0.8))
		draw_string(f, p, s, align, w, k, col_)
	var left := box.position.x - 16
	put.call(Vector2(left, box.position.y - 30), "%s: %s" % [_title, Locks.title(lock.grade)], 19, Color("#f1d489"))
	put.call(Vector2(left, box.position.y - 30), "%d picks" % Locks.carried(G.hero.h), 15, Color.WHEAT, wide + 32, HORIZONTAL_ALIGNMENT_RIGHT)
	put.call(Vector2(c.x - 450, box.end.y + 42), "[A] [D] choose a pin   ·   hold [W] or the left button to lift, let go when the cut is on the line   ·   [Esc] give up", 14, Color(0.85, 0.82, 0.74), 900, HORIZONTAL_ALIGNMENT_CENTER)
	if _said_t > 0.0: put.call(Vector2(c.x - 450, box.end.y + 66), said, 17, Color(1, 0.95, 0.8, clampf(_said_t, 0.0, 1.0)), 900, HORIZONTAL_ALIGNMENT_CENTER)
	if lock.wind > 0.0 and lock.turn > 0: draw_arc(Vector2(box.end.x - 22, box.position.y - 34), 9.0, -PI / 2, -PI / 2 + TAU * lock.left / lock.wind, 20, Color("#e3c46a"), 4.0)
