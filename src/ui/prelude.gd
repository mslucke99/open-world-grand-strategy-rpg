class_name Prelude extends Control
## Black, a fire, and somebody old settling into a chair. Any key sends her to sleep.
const SAYS := [[1.6, ""], [3.2, "You won't remember this. You were asleep."], [0.7, ""], [5.6, "It was the first morning of spring, and there was somebody coming down to the water on a horse."], [1.0, ""]]
var _t := 0.0
var _all := 0.0
var _off := -1.0
static func play(ui: Node) -> void:
	if DisplayServer.get_name() == "headless": return
	var o := Prelude.new()
	o.z_index = 49
	ui.add_child(o)
	o.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for q in SAYS: _all += q[0]
func _process(dt: float) -> void:
	_t += minf(dt, 0.05)
	if _off < 0.0 and _t > _all: _off = 0.0
	if _off >= 0.0:
		_off += dt
		modulate.a = 1.0 - _off / 2.6
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if _off > 2.6: queue_free()
	queue_redraw()
func _input(e: InputEvent) -> void:
	if (e is InputEventKey or e is InputEventMouseButton) and e.pressed and _off < 0.0 and _t > 0.4: _off = 0.0
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.012, 0.010, 0.010))
	var glow := 0.5 + 0.2 * sin(_t * 7.3) * sin(_t * 3.1) # what a fire does on the inside of your eyelids
	var mid := Vector2(size.x * 0.5, size.y * 1.12)
	var pts := PackedVector2Array([mid])
	var cols := PackedColorArray([Color(0.62, 0.24, 0.07, 0.34 * glow)])
	for i in 33:
		pts.append(mid + Vector2.from_angle(PI + PI * i / 32.0) * Vector2(size.x * 0.62, size.y * 0.55))
		cols.append(Color(0.35, 0.10, 0.03, 0.0))
	draw_polygon(pts, cols)
	var at_ := 0.0
	for q in SAYS:
		if _t >= at_ and _t < at_ + q[0] and q[1] != "":
			var a := minf(minf((_t - at_) * 2.2, (at_ + q[0] - _t) * 2.2), 1.0)
			var big := roundi(28 * Prefs.words)
			draw_multiline_string(Ornament.serif(), Vector2(size.x * 0.5 - 380, size.y * 0.47), q[1], HORIZONTAL_ALIGNMENT_CENTER, 760, big, -1, Color(0.93, 0.87, 0.76, a))
		at_ += q[0]
