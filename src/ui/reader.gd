class_name Reader extends Control
## Something held in the hand and read: a letter, a stone, a sheet, a picture book. A page at a time, in whoever's hand it is, and in plain large letters if you ask.
## pages = [{text, hand, kind, title, pic, head, sub, note}]. The words can have *leaning*, **heavy** and ~struck out~ ones in them.
const HANDS := { # what each hand is written with: [fonts, size, colour, lean, how far the lines may wander]
	"print": [["Book Antiqua", "Palatino Linotype", "Georgia", "serif"], 1.0, Color(0.13, 0.10, 0.08), 0.0, 0.0],
	"plain": [["Garamond", "Cambria", "Georgia", "serif"], 1.04, Color(0.20, 0.15, 0.10), 0.06, 0.6],
	"clerk": [["Gabriola", "Monotype Corsiva", "Palatino Linotype", "serif"], 1.32, Color(0.14, 0.16, 0.26), 0.0, 0.0],
	"officer": [["Constantia", "Cambria", "Georgia", "serif"], 0.98, Color(0.10, 0.10, 0.14), 0.20, 0.3],
	"berta": [["Segoe Print", "Comic Sans MS", "Georgia", "serif"], 1.04, Color(0.16, 0.12, 0.10), 0.0, 1.6],
	"sister": [["Segoe Script", "Lucida Handwriting", "Georgia", "serif"], 0.92, Color(0.24, 0.14, 0.14), 0.0, 1.2],
	"mother": [["Lucida Handwriting", "Segoe Script", "Georgia", "serif"], 0.84, Color(0.16, 0.18, 0.36), 0.0, 1.0],
	"teacher": [["Monotype Corsiva", "Gabriola", "Palatino Linotype", "serif"], 1.18, Color(0.66, 0.12, 0.10), 0.0, 0.0],
	"tole": [["Consolas", "Lucida Console", "Courier New", "monospace"], 0.84, Color(0.18, 0.18, 0.18), 0.0, 0.0],
	"undersigned": [["Edwardian Script ITC", "Gabriola", "Monotype Corsiva", "serif"], 1.42, Color(0.10, 0.10, 0.12), 0.0, 0.0],
	"pencil": [["Ink Free", "Segoe Print", "Georgia", "serif"], 1.10, Color(0.36, 0.34, 0.33), 0.0, 2.2],
	"wick": [["Ink Free", "Segoe Print", "Comic Sans MS", "sans-serif"], 1.45, Color(0.28, 0.26, 0.26), 0.0, 4.0],
	"stone": [["Perpetua Titling MT", "Castellar", "Palatino Linotype", "serif"], 1.10, Color(0.20, 0.19, 0.18), 0.0, 0.0],
	"paint": [["Palatino Linotype", "Georgia", "serif"], 1.15, Color(0.16, 0.10, 0.07), 0.0, 0.8]}
const PAPER := {"stone": Color(0.62, 0.61, 0.58), "wall": Color(0.55, 0.51, 0.46), "sign": Color(0.66, 0.50, 0.33), "sheet": Color(0.90, 0.86, 0.74), "picture": Color(0.95, 0.91, 0.80), "notice": Color(0.88, 0.81, 0.64)}
static var plain := false
static var _faces := {}
var pages := []
var at := 0
var _then := Callable()
var _t := 0.0
var _turn := 0.0
var _way := 1

static func face(hand: String) -> Font:
	if not _faces.has(hand):
		var f := SystemFont.new()
		f.font_names = PackedStringArray(HANDS[hand][0])
		f.allow_system_fallback = true
		var v := FontVariation.new()
		v.base_font = f
		if HANDS[hand][3] != 0.0: v.variation_transform = Transform2D(Vector2(1, 0), Vector2(HANDS[hand][3], 1), Vector2.ZERO)
		_faces[hand] = v
	return _faces[hand]

static func open(ui: Node, list: Array, then := Callable()) -> Reader:
	var c := Reader.new()
	c.pages = list
	c._then = then
	c.process_mode = Node.PROCESS_MODE_ALWAYS
	c.z_index = 55
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	ui.add_child(c)
	ui.get_tree().paused = true
	if ui.get("hud"): ui.hud.visible = false
	Sfx.play("step")
	return c
static func up(ui: Node) -> bool: return ui.get_children().any(func(c): return c is Reader and not c.is_queued_for_deletion())

func turn(by: int) -> void:
	var to := clampi(at + by, 0, pages.size() - 1)
	if to == at:
		if by > 0: shut()
		return
	at = to
	_way = by
	_turn = 1.0
	Sfx.play("step")
func shut() -> void:
	if is_queued_for_deletion(): return
	get_tree().paused = false
	var ui := get_parent()
	if ui.get("hud"): ui.hud.visible = true
	queue_free()
	if _then.is_valid(): _then.call()

func _input(e: InputEvent) -> void:
	if _t < 0.15 or not e.is_pressed() or e.is_echo(): return
	var by := 0
	if e is InputEventMouseButton: by = {MOUSE_BUTTON_LEFT: 1, MOUSE_BUTTON_WHEEL_DOWN: 1, MOUSE_BUTTON_RIGHT: -1, MOUSE_BUTTON_WHEEL_UP: -1}.get(e.button_index, 0)
	elif e is InputEventJoypadButton: by = {JOY_BUTTON_A: 1, JOY_BUTTON_DPAD_RIGHT: 1, JOY_BUTTON_DPAD_LEFT: -1, JOY_BUTTON_B: 9}.get(e.button_index, 0)
	elif e is InputEventKey:
		match e.physical_keycode:
			KEY_ESCAPE, KEY_Q: by = 9
			KEY_T: plain = not plain
			KEY_A, KEY_LEFT, KEY_BACKSPACE: by = -1
			KEY_E, KEY_D, KEY_RIGHT, KEY_SPACE, KEY_ENTER: by = 1
			_: return
	else: return
	get_viewport().set_input_as_handled()
	if by == 9: shut()
	elif by != 0: turn(by)
	queue_redraw()

func _process(dt: float) -> void:
	_t += dt
	_turn = move_toward(_turn, 0.0, dt * 5.0)
	queue_redraw()

func _draw() -> void:
	var p: Dictionary = pages[at]
	var a := smoothstep(0.0, 0.18, _t)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.025, 0.02, 0.62 * a))
	var h := size.y * 0.80
	var w := minf(h * {"stone": 0.72, "sign": 1.5, "wall": 1.4, "picture": 1.02, "sheet": 0.74}.get(p.kind, 0.76), size.x * 0.9)
	if p.kind == "sign" or p.kind == "wall": h *= 0.56
	var box := Rect2((size - Vector2(w, h)) * 0.5 + Vector2(_way * _turn * 40.0, (1.0 - a) * 60.0), Vector2(w, h))
	_paper(box, p)
	var pad := w * 0.11
	var inside := box.grow_individual(-pad, -h * 0.09, -pad, -h * 0.07)
	var y := inside.position.y
	if p.has("head"):
		y += _words(p.head, "print", inside, y, h * 0.052, true, Color(0.13, 0.10, 0.08), "heavy") + h * 0.006
		y += _words(p.sub, "print", inside, y, h * 0.028, true, Color(0.13, 0.10, 0.08)) + h * 0.015
	if p.has("pic"):
		var tall := minf(h * (0.58 if p.kind == "picture" else 0.34), inside.size.x / 1.4 if p.kind != "picture" else box.size.x * 0.86 / 1.4)
		Woodcut.put(self, Rect2(Vector2(size.x * 0.5 - tall * 0.7 + _way * _turn * 40.0, y), Vector2(tall * 1.4, tall)), p.pic)
		y += tall + h * 0.045
	var big := h * ({"picture": 0.046, "sheet": 0.040, "stone": 0.052, "sign": 0.092, "wall": 0.092}.get(p.kind, 0.052) as float)
	var mid: bool = p.kind in ["stone", "sign", "wall", "picture", "song"]
	var ink: Color = HANDS[p.hand][2]
	if p.kind == "wall" and p.hand in ["wick", "pencil"]: ink = Color(0.93, 0.92, 0.88)
	while big > 9.0: # smaller, until it all goes on
		if _words(p.text, p.hand, inside, y, big, mid, ink, "", false) <= inside.end.y - y: break
		big *= 0.94
	if p.kind in ["stone", "sign", "wall"]: y += maxf((inside.end.y - y - _words(p.text, p.hand, inside, y, big, mid, ink, "", false)) * 0.42, 0.0)
	_words(p.text, p.hand, inside, y, big, mid, ink)
	var below := box.end.y + size.y * 0.018
	var f := Ornament.serif()
	var small := int(size.y * 0.019)
	if p.has("note"):
		Ornament.leaned(self, Vector2(size.x * 0.2, below), p.note, size.x * 0.6, int(size.y * 0.022), Color(0.92, 0.87, 0.74, a))
		below += size.y * 0.035
	var keys := "%s   [E] %s   [T] %s" % ["%d of %d" % [at + 1, pages.size()] if pages.size() > 1 else "", "turn over" if at < pages.size() - 1 else "put it down", "plain letters" if not plain else "as it was written"]
	draw_string_outline(f, Vector2(0, below + small), keys.strip_edges(), HORIZONTAL_ALIGNMENT_CENTER, size.x, small, 5, Color(0, 0, 0, 0.7 * a))
	draw_string(f, Vector2(0, below + small), keys.strip_edges(), HORIZONTAL_ALIGNMENT_CENTER, size.x, small, Color(0.80, 0.74, 0.62, a))

func _paper(box: Rect2, p: Dictionary) -> void:
	var col: Color = PAPER.get(p.kind, Color(0.91, 0.86, 0.73))
	var r := RandomNumberGenerator.new()
	r.seed = hash(p.text)
	draw_rect(Rect2(box.position + Vector2(9, 12), box.size), Color(0, 0, 0, 0.35))
	if p.kind == "stone":
		var out := PackedVector2Array([Vector2(box.position.x, box.end.y), Vector2(box.position.x, box.position.y + box.size.x * 0.42)])
		for i in 15: out.append(Vector2(box.get_center().x, box.position.y + box.size.x * 0.42) + Vector2(-cos(i * PI / 14.0) * box.size.x * 0.5, -sin(i * PI / 14.0) * box.size.x * 0.42))
		out.append(box.end)
		draw_colored_polygon(out, col)
		draw_polyline(out, col.darkened(0.35), 4.0, true)
	else:
		draw_rect(box, col)
		draw_rect(box.grow(-2), col.darkened(0.18), false, 2.0)
	for i in 46: # what has happened to it
		var q := box.position + Vector2(r.randf(), r.randf_range(0.2, 1.0)) * box.size
		draw_circle(q, r.randf_range(1.0, 3.2), Color(col.darkened(0.3), 0.20))
	match p.kind:
		"sign": for i in 3: draw_line(box.position + Vector2(8, box.size.y * (i + 1) / 4.0), box.position + Vector2(box.size.x - 8, box.size.y * (i + 1) / 4.0 + r.randf_range(-4, 4)), Color(col.darkened(0.35), 0.45), 2.0)
		"wall": for i in 5: for j in 7: draw_rect(Rect2(box.position + Vector2((j - 0.5 * (i % 2)) * box.size.x / 6.0, i * box.size.y / 5.0), Vector2(box.size.x / 6.0, box.size.y / 5.0)).intersection(box), Color(col.darkened(0.3), 0.6), false, 2.0)
		"notice": for s in [0.08, 0.92]: draw_circle(box.position + Vector2(box.size.x * s, box.size.y * 0.035), 5.0, Color(0.24, 0.22, 0.20))
		"letter": for i in 2: draw_line(box.position + Vector2(0, box.size.y * (i + 1) / 3.0), box.position + Vector2(box.size.x, box.size.y * (i + 1) / 3.0), Color(col.darkened(0.25), 0.5), 1.5) # where it was folded

## Sets words with marks in them, and says how tall they came out.
func _words(s: String, hand: String, box: Rect2, y: float, big: float, mid: bool, ink: Color, all_ := "", draw := true) -> float:
	var k: Array = HANDS[hand if not plain else "print"]
	var f: Font = face(hand if not plain else "print")
	if plain:
		big *= 1.12
		if ink.get_luminance() < 0.5: ink = Color(0.10, 0.08, 0.06)
	var px := int(big * k[1])
	var step := maxf(f.get_height(px) * (1.0 if k[1] < 1.2 else 0.86), px * 1.2)
	var gap := f.get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var top := y
	var state := {"*": false, "**": false, "~": false}
	var n := 0
	for para in s.split("\n"):
		if para.strip_edges() == "":
			y += step * 0.45
			continue
		var line := []
		var x := 0.0
		var glue := true
		var i := 0
		var lines := [[]]
		var word := ""
		var bits := [] # [text, lean, heavy, struck, glued to the one before]
		while i <= para.length():
			var c := para.substr(i, 1)
			var mark := "**" if para.substr(i, 2) == "**" else c if c in ["*", "~"] else ""
			if i == para.length() or c == " " or mark != "":
				if word != "":
					bits.append([word, state["*"], state["**"] or all_ == "heavy", state["~"], glue])
					glue = true
				word = ""
				if c == " ": glue = false
				if mark == "*" and (para.substr(i + 1, 1) == " " or para.length() == 1) and not state["*"]: bits.append(["*", false, false, false, glue]) # a star that is only a star
				elif mark != "": state[mark] = not state[mark]
				i += maxi(mark.length(), 1)
				continue
			word += c
			i += 1
		for b in bits:
			var wide := f.get_string_size(b[0], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			var lead: float = 0.0 if b[4] or lines[-1].is_empty() else gap
			if x + lead + wide > box.size.x and not lines[-1].is_empty():
				lines.append([])
				x = 0.0
				lead = 0.0
			lines[-1].append([b, x + lead, wide])
			x += lead + wide
		for l in lines:
			if l.is_empty(): continue
			n += 1
			if draw:
				var from: float = box.position.x + ((box.size.x - l.back()[1] - l.back()[2]) * 0.5 if mid else 0.0)
				var wander: float = 0.0 if plain else sin(n * 2.4) * k[4]
				for q in l:
					var b: Array = q[0]
					var pos := Vector2(from + q[1], y + f.get_ascent(px) + wander + q[1] * 0.004 * (0.0 if plain else k[4]))
					if b[1]: draw_set_transform_matrix(Transform2D(Vector2(1, 0), Vector2(-0.20, 1), Vector2(pos.y * 0.20, 0)))
					draw_string(f, pos, b[0], HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
					if b[2]: draw_string(f, pos + Vector2(maxf(px * 0.035, 0.8), 0), b[0], HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
					draw_set_transform_matrix(Transform2D.IDENTITY)
					if b[3]: draw_line(pos + Vector2(-2, -px * 0.30), pos + Vector2(q[2] + 3, -px * 0.26), ink, maxf(px * 0.06, 1.5), true)
			y += step
	return y - top
