class_name Speech extends Control
## What people say, and what you may say back: written along the foot of the picture in the hand the maps are written in. It comes and goes with Talk.
const WIDE := 860.0
var _a := 0.0
var _was := {}
var _opts: Array = []
var _oa := 0.0
var hint := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(dt: float) -> void:
	var talk: Talk = G.field.talk if G.field else null
	var line: Dictionary = talk.line if talk and talk.on() and not G.ui.panel.visible else {}
	if not line.is_empty() and line != _was:
		if _was.is_empty() or line.text != _was.text: _a = minf(_a, 0.25)
		_was = line
	_a = move_toward(_a, 1.0 if not line.is_empty() else 0.0, dt * (6.0 if not line.is_empty() else 2.4))
	var opts: Array = talk.options if talk and talk.on() and line.is_empty() and not G.ui.panel.visible else []
	if not opts.is_empty(): _opts = opts.duplicate()
	_oa = move_toward(_oa, 1.0 if not opts.is_empty() else 0.0, dt * 5.0)
	visible = _a > 0.01 or _oa > 0.01
	if visible: queue_redraw()

func _draw() -> void:
	var font := Ornament.serif()
	var big := roundi(25 * Prefs.words)
	var mid := roundi(22 * Prefs.words)
	var foot := size.y - 92.0
	var w := minf(WIDE, size.x - 80.0)
	var x := (size.x - w) * 0.5
	if _a > 0.01 and not _was.is_empty():
		var plain: bool = _was.name == ""
		var tall := font.get_multiline_string_size(_was.text, HORIZONTAL_ALIGNMENT_CENTER, w, big).y
		var y := foot - tall
		_shade(Rect2(0, y - 62.0, size.x, size.y - y + 62.0), _a * 0.52)
		if not plain: _say(font, Vector2(x, y - 14.0), _was.name, w, 17, Color(_was.col, _a))
		_say(font, Vector2(x, y + font.get_ascent(big)), _was.text, w, big, Color(Color("#cfc6b2") if plain else Color("#f6efdf"), _a))
	elif _oa > 0.01:
		var step := 12.0 + mid
		var y := foot - step * _opts.size() + 8.0
		_shade(Rect2(0, y - 56.0, size.x, size.y - y + 56.0), _oa * 0.46)
		var wide := 0.0
		for o in _opts: wide = maxf(wide, font.get_string_size(_words(o), HORIZONTAL_ALIGNMENT_LEFT, -1, mid).x)
		var left := (size.x - wide) * 0.5
		for i in _opts.size():
			var p := Vector2(left, y + i * step)
			var c := Color("#e6c56a") if i < 9 else Color.WHITE
			draw_string_outline(font, p - Vector2(34, 0), "%d" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, 30, 20, 6, Color(0.05, 0.04, 0.03, 0.8 * _oa))
			draw_string(font, p - Vector2(34, 0), "%d" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, 30, 20, Color(c, _oa))
			draw_string_outline(font, p, _words(_opts[i]), HORIZONTAL_ALIGNMENT_LEFT, -1, mid, 6, Color(0.05, 0.04, 0.03, 0.8 * _oa))
			draw_string(font, p, _words(_opts[i]), HORIZONTAL_ALIGNMENT_LEFT, -1, mid, Color(Color("#f3ead6") if _opts[i].get("aloud", true) else Color("#cfc6b2"), _oa))

func _words(o: Dictionary) -> String:
	var s := String(o.say).format(G.field.talk.names if G.field else {})
	return "\"%s\"" % s if o.get("aloud", true) else s

func _shade(r: Rect2, a: float) -> void: # so that it can be read over snow
	var clear := Color(0.04, 0.035, 0.03, 0.0)
	var dark := Color(clear, a)
	draw_polygon([r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y)], [clear, clear, dark, dark])

func _say(font: Font, p: Vector2, s: String, w: float, sz: int, col: Color) -> void:
	draw_multiline_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_CENTER, w, sz, -1, 6, Color(0.05, 0.04, 0.03, 0.8 * col.a))
	draw_multiline_string(font, p, s, HORIZONTAL_ALIGNMENT_CENTER, w, sz, -1, col)
