class_name Woodcut extends RefCounted
## Pictures cut in wood: black, paper, and no grey, except what lines can do. The captain's girl has twelve of her own. A broadside has fourteen, and uses whichever is on top.
## Everything is drawn in a space one tall and `wide` across, with the ground at 0.86.
const INK := Color(0.13, 0.10, 0.08)
const PAGE := Color(0.93, 0.88, 0.76)
const STOCK := ["miller", "sun", "bridge", "gate", "goat", "ship", "crown", "host", "horse", "fish", "loaf", "plough", "tower", "owl"]
var ci: CanvasItem
var o: Vector2
var k: float
var wide: float
var r := RandomNumberGenerator.new()

static func put(on: CanvasItem, box: Rect2, id: String) -> void:
	var c := Woodcut.new()
	c.ci = on
	c.o = box.position
	c.k = box.size.y
	c.wide = box.size.x / box.size.y
	c.r.seed = hash(id)
	on.draw_rect(box, INK)
	on.draw_rect(box.grow(-c.k * 0.012), PAGE)
	on.draw_set_transform(Vector2.ZERO)
	if c.has_method("_" + id): c.call("_" + id)
	# The edge of the block, where the knife slipped
	on.draw_rect(box, INK, false, c.k * 0.02)
	for i in 5:
		var x := box.position.x + box.size.x * c.r.randf()
		on.draw_line(Vector2(x, box.end.y - 1), Vector2(x + c.r.randf_range(-4, 4), box.end.y + c.k * 0.018), INK, 1.5)
static func has(id: String) -> bool: return Woodcut.new().has_method("_" + id)

# ---------------------------------------------------------------- the knife
func at(x: float, y: float) -> Vector2: return o + Vector2(x, y) * k
func fill(pts: Array, col := INK) -> void:
	var out := PackedVector2Array()
	for q in pts: out.append(at(q[0], q[1]))
	if out.size() >= 3 and not Geometry2D.triangulate_polygon(out).is_empty(): ci.draw_colored_polygon(out, col)
func cut(x0: float, y0: float, x1: float, y1: float, w := 0.012, col := INK) -> void: # a line that is thick in the middle and thin at both ends
	var a := at(x0, y0)
	var z := at(x1, y1)
	var n := (z - a).orthogonal().normalized() * w * k * 0.5
	if n.length() < 0.01: return
	var m := a.lerp(z, 0.45)
	ci.draw_colored_polygon(PackedVector2Array([a + n * 0.3, m + n, z + n * 0.2, z - n * 0.2, m - n, a - n * 0.3]), col)
func bend(pts: Array, w := 0.012, col := INK) -> void:
	var out := PackedVector2Array()
	for q in pts: out.append(at(q[0], q[1]))
	ci.draw_polyline(out, col, w * k, true)
func dot(x: float, y: float, rad: float, col := INK) -> void: ci.draw_circle(at(x, y), rad * k, col)
func ring(x: float, y: float, rad: float, w := 0.012, col := INK, from := 0.0, to := TAU) -> void: ci.draw_arc(at(x, y), rad * k, from, to, 40, col, w * k, true)
func oval(x: float, y: float, rx: float, ry: float, col := INK, turn := 0.0) -> void:
	var out := PackedVector2Array()
	for i in 28: out.append(at(x, y) + (Vector2(cos(i * TAU / 28) * rx, sin(i * TAU / 28) * ry) * k).rotated(turn))
	ci.draw_colored_polygon(out, col)
func rows(y0: float, y1: float, n: int, edge: Callable, w := 0.008, col := INK) -> void: # shade: many lines, side by side, none of them quite straight
	for i in n:
		var y := lerpf(y0, y1, (i + 0.5) / n)
		var e: Array = edge.call(y)
		if e[1] - e[0] > 0.01: cut(e[0] + r.randf_range(-0.006, 0.006), y, e[1] + r.randf_range(-0.012, 0.012), y + r.randf_range(-0.004, 0.004), w, col)
func night(y1 := 0.62, holes := []) -> void: # a sky full of lines, with gaps in it for whatever shines: holes = [[x, y, r]]
	for i in int(y1 / 0.027):
		var y := 0.03 + i * 0.027
		var gaps := []
		for q in holes: if absf(y - q[1]) < q[2]: gaps.append([q[0] - sqrt(q[2] * q[2] - pow(y - q[1], 2.0)), q[0] + sqrt(q[2] * q[2] - pow(y - q[1], 2.0))])
		gaps.sort_custom(func(a, b): return a[0] < b[0])
		var x := 0.02
		for g in gaps + [[wide - 0.02, wide]]:
			if g[0] - x > 0.02: cut(x, y, g[0], y, 0.013)
			x = maxf(x, g[1])
func ground(y := 0.86) -> void:
	cut(0.02, y, wide - 0.02, y + 0.004, 0.018)
	for i in 26: _tuft(r.randf() * (wide - 0.1) + 0.05, y + 0.03 + r.randf() * 0.09)
func _tuft(x: float, y: float) -> void: for d in [-1, 0, 1]: cut(x, y, x + d * 0.012, y - 0.022, 0.005)
func waves(y0 := 0.62) -> void:
	for i in 9:
		var y := y0 + i * (0.97 - y0) / 9.0
		var x := 0.03 + r.randf() * 0.08
		while x < wide - 0.06:
			var w := 0.05 + r.randf() * 0.10
			bend([[x, y], [x + w * 0.3, y - 0.012], [x + w * 0.6, y + 0.004], [minf(x + w, wide - 0.03), y - 0.006]], 0.008)
			x += w + 0.03 + r.randf() * 0.05

# ---------------------------------------------------------------- things it knows how to cut
func moon(x: float, y: float, rad: float) -> void:
	dot(x, y, rad, PAGE)
	ring(x, y, rad, 0.012)
	dot(x - rad * 0.3, y - rad * 0.15, rad * 0.10)
	dot(x + rad * 0.25, y - rad * 0.15, rad * 0.10)
	ring(x, y + rad * 0.1, rad * 0.45, 0.010, INK, 0.4, PI - 0.4)
func person(x: float, y: float, h: float, coat := INK, way := 1, arm := 0.35) -> void: # y is where they stand
	var w := h * 0.17
	fill([[x - w * 0.55, y - h * 0.74], [x + w * 0.55, y - h * 0.74], [x + w, y - h * 0.10], [x - w, y - h * 0.10]], coat)
	bend([[x - w * 0.55, y - h * 0.74], [x + w * 0.55, y - h * 0.74], [x + w, y - h * 0.10], [x - w, y - h * 0.10], [x - w * 0.55, y - h * 0.74]], 0.010)
	for s in [-1, 1]: cut(x + s * w * 0.45, y - h * 0.10, x + s * w * 0.5 + way * h * 0.03, y, h * 0.07)
	cut(x + way * w * 0.4, y - h * 0.68, x + way * h * 0.30, y - h * (0.68 - 0.3 + arm), h * 0.06)
	dot(x + way * h * 0.01, y - h * 0.85, h * 0.105, PAGE)
	ring(x + way * h * 0.01, y - h * 0.85, h * 0.105, 0.010)
	dot(x + way * h * 0.05, y - h * 0.87, h * 0.016)
func girl(x: float, y: float, h: float, way := 1) -> void: # small, with a great deal of hair
	person(x, y, h, PAGE, way, 0.02)
	for i in 5: cut(x - h * 0.12 + i * h * 0.06, y - h * 0.62, x - h * 0.16 + i * h * 0.08, y - h * 0.14, 0.008)
	for i in 9: cut(x + cos(PI + i * PI / 8.0) * h * 0.10, y - h * 0.86 + sin(PI + i * PI / 8.0) * h * 0.10, x + cos(PI + i * PI / 8.0) * h * 0.19 - way * 0.01, y - h * 0.84 + sin(PI + i * PI / 8.0) * h * 0.15, 0.014)
func ship(x: float, y: float, s: float, lit := -1) -> void:
	fill([[x - s * 0.62, y - s * 0.20], [x + s * 0.70, y - s * 0.30], [x + s * 0.46, y + s * 0.06], [x - s * 0.44, y + s * 0.06]])
	for i in 6:
		var q := Vector2(x - s * 0.40 + i * s * 0.16, y - s * 0.12)
		fill([[q.x, q.y - s * 0.035], [q.x + s * 0.06, q.y - s * 0.04], [q.x + s * 0.06, q.y + s * 0.03], [q.x, q.y + s * 0.03]], PAGE if i == lit else Color(0.24, 0.20, 0.17))
	for m in [[-0.24, 0.72], [0.18, 0.92]]:
		cut(x + m[0] * s, y - s * 0.2, x + m[0] * s, y - s * m[1], 0.02)
		for j in 2:
			var ty: float = y - s * m[1] + s * (0.06 + j * 0.30)
			fill([[x + (m[0] - 0.20) * s, ty], [x + (m[0] + 0.20) * s, ty], [x + (m[0] + 0.24) * s, ty + s * 0.24], [x + (m[0] - 0.17) * s, ty + s * 0.24]], PAGE)
			bend([[x + (m[0] - 0.20) * s, ty], [x + (m[0] + 0.20) * s, ty], [x + (m[0] + 0.24) * s, ty + s * 0.24], [x + (m[0] - 0.17) * s, ty + s * 0.24], [x + (m[0] - 0.20) * s, ty]], 0.010)
			for l in 4: cut(x + (m[0] + 0.06 + l * 0.04) * s, ty + s * 0.02, x + (m[0] + 0.07 + l * 0.045) * s, ty + s * 0.22, 0.007)
func barrel(x: float, y: float, h: float) -> void:
	fill([[x - h * 0.30, y], [x - h * 0.38, y - h * 0.5], [x - h * 0.30, y - h], [x + h * 0.30, y - h], [x + h * 0.38, y - h * 0.5], [x + h * 0.30, y]], PAGE)
	bend([[x - h * 0.30, y], [x - h * 0.38, y - h * 0.5], [x - h * 0.30, y - h], [x + h * 0.30, y - h], [x + h * 0.38, y - h * 0.5], [x + h * 0.30, y], [x - h * 0.30, y]], 0.013)
	for t in [0.22, 0.78]: cut(x - h * 0.36, y - h * t, x + h * 0.36, y - h * t, 0.022)
	for i in 5: cut(x + (i - 2) * h * 0.12 + h * 0.03, y - h * 0.95, x + (i - 2) * h * 0.14 + h * 0.03, y - h * 0.05, 0.006)
func boot(x: float, y: float, h: float, way := 1) -> void:
	fill([[x - h * 0.22, y - h], [x + h * 0.20, y - h], [x + h * 0.22, y - h * 0.36], [x + way * h * 0.62, y - h * 0.22], [x + way * h * 0.64, y], [x - way * h * 0.24, y]] if way > 0 else [[x - h * 0.20, y - h], [x + h * 0.22, y - h], [x + h * 0.24, y], [x - h * 0.64, y], [x - h * 0.62, y - h * 0.22], [x - h * 0.22, y - h * 0.36]])
	cut(x - h * 0.2, y - h * 0.84, x + h * 0.18, y - h * 0.84, 0.010, PAGE)
func stool(x: float, y: float, h: float) -> void:
	fill([[x - h * 0.5, y - h], [x + h * 0.5, y - h], [x + h * 0.46, y - h * 0.80], [x - h * 0.46, y - h * 0.80]])
	for s in [-0.36, 0.0, 0.36]: cut(x + s * h, y - h * 0.8, x + s * h * 1.3, y, h * 0.12)
func flame(x: float, y: float, h: float) -> void:
	fill([[x - h * 0.30, y], [x - h * 0.36, y - h * 0.36], [x - h * 0.10, y - h * 0.62], [x + h * 0.02, y - h], [x + h * 0.20, y - h * 0.55], [x + h * 0.36, y - h * 0.28], [x + h * 0.28, y]])
	fill([[x - h * 0.13, y - h * 0.02], [x - h * 0.14, y - h * 0.26], [x + h * 0.02, y - h * 0.56], [x + h * 0.15, y - h * 0.22], [x + h * 0.12, y - h * 0.02]], PAGE)
func bed(x: float, y: float, w: float) -> void:
	fill([[x, y - w * 0.34], [x + w * 0.05, y - w * 0.34], [x + w * 0.05, y], [x, y]], PAGE)
	oval(x + w * 0.16, y - w * 0.23, w * 0.09, w * 0.05, PAGE)
	bend([[x + w * 0.08, y - w * 0.18], [x + w * 0.30, y - w * 0.25], [x + w * 0.70, y - w * 0.22], [x + w * 0.96, y - w * 0.16], [x + w * 0.96, y - w * 0.08], [x + w * 0.08, y - w * 0.08], [x + w * 0.08, y - w * 0.18]], 0.012, PAGE)
	cut(x + w * 0.94, y - w * 0.10, x + w * 0.94, y, 0.016, PAGE)
func four_legs(x: float, y: float, s: float, neck: float, head: float) -> void: # whatever it is, it goes on four of these
	oval(x, y - s * 0.62, s * 0.52, s * 0.24)
	for l in [-0.40, -0.26, 0.24, 0.40]: cut(x + l * s, y - s * 0.52, x + l * s * 1.04, y, s * 0.10)
	fill([[x + s * 0.28, y - s * 0.74], [x + s * 0.46, y - s * 0.52], [x + s * (0.62 + head * 0.2), y - s * (0.62 + neck)], [x + s * 0.48, y - s * (0.72 + neck)]])
	fill([[x + s * 0.48, y - s * (0.74 + neck)], [x + s * 0.62, y - s * (0.74 + neck)], [x + s * (0.64 + head), y - s * (0.54 + neck)], [x + s * (0.60 + head), y - s * (0.46 + neck)], [x + s * 0.54, y - s * (0.54 + neck)]])
	dot(x + s * (0.58 + head * 0.12), y - s * (0.66 + neck), s * 0.022, PAGE)

# ---------------------------------------------------------------- the captain's girl
func _ship_night() -> void:
	night(0.60, [[wide * 0.80, 0.20, 0.10], [wide * 0.42, 0.40, 0.33]])
	moon(wide * 0.80, 0.20, 0.09)
	waves(0.66)
	ship(wide * 0.42, 0.66, 0.60, 4)
	barrel(wide * 0.42 - 0.10, 0.545, 0.13)
	boot(wide * 0.42 - 0.10, 0.425, 0.055) # somebody's foot
func _crumbs() -> void:
	ground()
	girl(wide * 0.42, 0.88, 0.52)
	for i in 34: dot(wide * 0.42 + r.randf_range(-0.13, 0.13), 0.30 + r.randf() * 0.62, 0.004 + r.randf() * 0.006)
	person(wide * 0.76, 0.88, 0.80, INK, -1, 0.0)
	fill([[wide * 0.76 - 0.13, 0.155], [wide * 0.76 + 0.12, 0.155], [wide * 0.76 + 0.07, 0.10], [wide * 0.76 - 0.09, 0.10]])
	oval(wide * 0.16, 0.84, 0.13, 0.055)
	for i in 3: cut(wide * 0.16 - 0.06 + i * 0.05, 0.81, wide * 0.16 - 0.04 + i * 0.05, 0.85, 0.012, PAGE)
func _nine_boots() -> void:
	var names := ["Hallow", "Dale", "Holt", "Burn", "Mere", "Fell", "Reach", "Haven", "Crest"]
	for i in 9:
		var x := wide * (0.17 + (i % 3) * 0.32)
		var y := 0.27 + (i / 3) * 0.31
		var h: float = [0.17, 0.14, 0.19, 0.15, 0.13, 0.16, 0.18, 0.15, 0.17][i]
		boot(x - 0.055, y, h)
		boot(x + 0.075, y, h * (0.62 if i == 3 else 1.0)) # Burn had one from somebody else
		ci.draw_string(Reader.face("wick"), at(x - 0.10, y + 0.065), names[i], HORIZONTAL_ALIGNMENT_CENTER, k * 0.26, int(k * 0.046), INK)
func _sleeping_coast() -> void:
	waves(0.70)
	# Hip, waist, shoulder, and a head on an arm
	fill([[0.02, 0.70], [0.10, 0.62], [0.26, 0.50], [0.40, 0.46], [0.52, 0.52], [0.62, 0.58], [0.74, 0.54], [0.88, 0.42], [1.00, 0.44], [1.06, 0.53], [1.12, 0.50], [1.18, 0.42], [1.27, 0.42], [1.33, 0.50], [1.32, 0.60], [1.38, 0.70]].map(func(q): return [q[0] * wide / 1.4, q[1]]), PAGE)
	bend([[0.02, 0.70], [0.10, 0.62], [0.26, 0.50], [0.40, 0.46], [0.52, 0.52], [0.62, 0.58], [0.74, 0.54], [0.88, 0.42], [1.00, 0.44], [1.06, 0.53], [1.12, 0.50], [1.18, 0.42], [1.27, 0.42], [1.33, 0.50], [1.32, 0.60], [1.38, 0.70]].map(func(q): return [q[0] * wide / 1.4, q[1]]), 0.014)
	for i in 30:
		var x := r.randf_range(0.10, 1.02)
		var y := 0.70 - r.randf() * 0.11
		cut(x * wide / 1.4, y, (x + 0.03) * wide / 1.4, y - 0.016, 0.007)
	for q in [[0.30, 0.49], [0.36, 0.47], [0.92, 0.43]]: # trees, where the hair on an arm would be
		cut(q[0] * wide / 1.4, q[1], q[0] * wide / 1.4, q[1] - 0.035, 0.007)
		dot(q[0] * wide / 1.4, q[1] - 0.045, 0.016)
	cut(1.20 * wide / 1.4, 0.505, 1.26 * wide / 1.4, 0.51, 0.012) # an eye, shut
	for i in 3: ring(1.36 * wide / 1.4, 0.40 - i * 0.07, 0.02 + i * 0.014, 0.007, INK, PI * 0.9, PI * 1.9)
func _ten_stools() -> void:
	night(0.40, [[wide * 0.68, 0.38, 0.20]])
	ground()
	for i in 10:
		var x := wide * (0.10 + 0.20 * (i % 5)) + (0.05 if i >= 5 else 0.0)
		stool(x, 0.62 if i < 5 else 0.84, 0.10 if i < 5 else 0.13)
	var c := wide * 0.70
	fill([[c - 0.012, 0.52], [c + 0.012, 0.52], [c + 0.012, 0.44], [c - 0.012, 0.44]], PAGE)
	bend([[c - 0.012, 0.52], [c - 0.012, 0.44], [c + 0.012, 0.44], [c + 0.012, 0.52]], 0.007)
	flame(c, 0.435, 0.055)
	for i in 12: cut(c + cos(i * TAU / 12) * 0.07, 0.40 + sin(i * TAU / 12) * 0.07, c + cos(i * TAU / 12) * 0.14, 0.40 + sin(i * TAU / 12) * 0.14, 0.007)
func _fire_shadows() -> void:
	ground()
	flame(wide * 0.5, 0.86, 0.26)
	for s in [-1, 1]: cut(wide * 0.5 - s * 0.10, 0.88, wide * 0.5 + s * 0.10, 0.84, 0.03)
	# A pan, a door, a cat, on the wall behind
	dot(wide * 0.17, 0.36, 0.105)
	cut(wide * 0.17 + 0.07, 0.42, wide * 0.17 + 0.23, 0.56, 0.035)
	fill([[wide * 0.44, 0.10], [wide * 0.60, 0.10], [wide * 0.60, 0.50], [wide * 0.44, 0.50]])
	dot(wide * 0.575, 0.32, 0.013, PAGE)
	oval(wide * 0.82, 0.42, 0.085, 0.115)
	dot(wide * 0.82, 0.265, 0.066)
	for s in [-1, 1]: fill([[wide * 0.82 + s * 0.060, 0.255], [wide * 0.82 + s * 0.052, 0.155], [wide * 0.82 + s * 0.008, 0.215]])
	bend([[wide * 0.82 + 0.07, 0.50], [wide * 0.82 + 0.16, 0.50], [wide * 0.82 + 0.17, 0.40], [wide * 0.82 + 0.13, 0.36]], 0.024)
	for x in [0.20, 0.80]:
		for i in 7: cut(wide * x + (i - 3) * 0.03, 0.60 + absf(i - 3) * 0.01, wide * x + (i - 3) * 0.035, 0.78, 0.006)
func _little_boat() -> void:
	waves(0.40)
	var x := wide * 0.80
	fill([[x - 0.10, 0.34], [x + 0.11, 0.34], [x + 0.07, 0.40], [x - 0.07, 0.40]])
	person(x, 0.36, 0.16, INK, 1, 0.3)
	bend([[x - 0.10, 0.37], [wide * 0.62, 0.44], [wide * 0.50, 0.42], [wide * 0.40, 0.55], [wide * 0.28, 0.60], [wide * 0.22, 0.78]], 0.012, PAGE)
	bend([[x - 0.10, 0.37], [wide * 0.62, 0.44], [wide * 0.50, 0.42], [wide * 0.40, 0.55], [wide * 0.28, 0.60], [wide * 0.22, 0.78]], 0.008)
	fill([[0.02, 0.97], [0.02, 0.80], [wide * 0.20, 0.76], [wide * 0.40, 0.84], [wide * 0.46, 0.97]], PAGE)
	bend([[0.02, 0.80], [wide * 0.20, 0.76], [wide * 0.40, 0.84], [wide * 0.46, 0.97]], 0.014)
	girl(wide * 0.20, 0.86, 0.26)
func _numbers() -> void:
	var f := Reader.face("wick")
	var n := 1
	for row in 11:
		var x := 0.05
		while x < wide - 0.11:
			var s := str(n)
			ci.draw_string(f, at(x + r.randf_range(-0.006, 0.006), 0.095 + row * 0.083 + r.randf_range(-0.012, 0.012)), s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(k * r.randf_range(0.050, 0.068)), INK)
			x += 0.040 + s.length() * 0.030
			n = n % 96 + 1
func _eyes_shut() -> void:
	night(0.28)
	for i in 9:
		var x := wide * (0.10 + 0.10 * i)
		var y := 0.52 + 0.05 * (i % 2)
		dot(x, y, 0.062, PAGE)
		ring(x, y, 0.062, 0.012)
		for s in [-1, 1]: ring(x + s * 0.024, y - 0.008, 0.014, 0.008, INK, 0.2, PI - 0.2)
		cut(x - 0.012, y + 0.028, x + 0.016, y + 0.03, 0.009)
		fill([[x - 0.075, 0.97], [x - 0.055, y + 0.07], [x + 0.055, y + 0.07], [x + 0.075, 0.97]], INK if i % 2 == 0 else PAGE)
		bend([[x - 0.075, 0.97], [x - 0.055, y + 0.07], [x + 0.055, y + 0.07], [x + 0.075, 0.97]], 0.010)
	girl(wide * 0.52, 0.965, 0.32)
func _ten_beds() -> void:
	fill([[0.0, 0.0], [wide, 0.0], [wide, 1.0], [0.0, 1.0]])
	for i in 10:
		var short := i == 9
		bed(wide * (0.05 + 0.19 * (i % 5)), 0.46 if i < 5 else 0.82, (0.13 if short else 0.22) * wide / 1.4)
func _two_eyes() -> void:
	fill([[0.0, 0.0], [wide, 0.0], [wide, 1.0], [0.0, 1.0]])
	for s in [-1, 1]:
		oval(wide * 0.5 + s * 0.11, 0.50, 0.058, 0.040, PAGE)
		dot(wide * 0.5 + s * 0.11 + 0.012, 0.50, 0.024)
		dot(wide * 0.5 + s * 0.11 + 0.020, 0.490, 0.007, PAGE)
func _an_ear() -> void:
	for i in 210:
		var x := r.randf_range(0.03, wide - 0.03)
		var y := 0.10 + pow(r.randf(), 0.7) * 0.86
		if Vector2((x - wide * 0.5) / 0.17, (y - 0.80) / 0.13).length() < 1.0: continue
		var h := 0.03 + y * 0.09
		cut(x, y, x + r.randf_range(-0.02, 0.03), y - h, 0.008)

# ---------------------------------------------------------------- what the printer happens to have
func _miller() -> void:
	ground()
	person(wide * 0.5, 0.88, 0.74, PAGE, 1, 0.45)
	for i in 6: cut(wide * 0.5 - 0.08 + i * 0.03, 0.42, wide * 0.5 - 0.09 + i * 0.034, 0.78, 0.007)
	fill([[wide * 0.5 - 0.12, 0.17], [wide * 0.5 + 0.13, 0.17], [wide * 0.5 + 0.06, 0.08], [wide * 0.5 - 0.05, 0.08]])
	for s in [0.18, 0.84]:
		fill([[wide * s - 0.09, 0.88], [wide * s - 0.07, 0.66], [wide * s + 0.07, 0.66], [wide * s + 0.09, 0.88]], PAGE)
		bend([[wide * s - 0.09, 0.88], [wide * s - 0.07, 0.66], [wide * s + 0.07, 0.66], [wide * s + 0.09, 0.88]], 0.012)
		cut(wide * s - 0.08, 0.69, wide * s + 0.08, 0.69, 0.016)
func _sun() -> void:
	dot(wide * 0.5, 0.42, 0.19, PAGE)
	ring(wide * 0.5, 0.42, 0.19, 0.016)
	for i in 24: cut(wide * 0.5 + cos(i * TAU / 24) * 0.22, 0.42 + sin(i * TAU / 24) * 0.22, wide * 0.5 + cos(i * TAU / 24) * (0.36 if i % 2 else 0.30), 0.42 + sin(i * TAU / 24) * (0.36 if i % 2 else 0.30), 0.018)
	for s in [-1, 1]: ring(wide * 0.5 + s * 0.07, 0.40, 0.028, 0.012, INK, PI, TAU)
	ring(wide * 0.5, 0.52, 0.055, 0.014, INK, PI + 0.4, TAU - 0.4) # it does not look pleased
	ground(0.88)
func _bridge() -> void:
	waves(0.74)
	fill([[0.03, 0.56], [wide * 0.5, 0.44], [wide - 0.03, 0.56], [wide - 0.03, 0.66], [wide * 0.5, 0.54], [0.03, 0.66]], PAGE)
	bend([[0.03, 0.56], [wide * 0.5, 0.44], [wide - 0.03, 0.56]], 0.018)
	bend([[0.03, 0.66], [wide * 0.5, 0.54], [wide - 0.03, 0.66]], 0.010)
	for s in [0.28, 0.72]:
		fill([[wide * s - 0.05, 0.60], [wide * s + 0.05, 0.60], [wide * s + 0.065, 0.86], [wide * s - 0.065, 0.86]])
	person(wide * 0.40, 0.475, 0.26, INK, 1)
	person(wide * 0.62, 0.475, 0.26, PAGE, -1)
func _gate() -> void:
	ground()
	for s in [0.24, 0.76]:
		fill([[wide * s - 0.12, 0.87], [wide * s - 0.12, 0.24], [wide * s + 0.12, 0.24], [wide * s + 0.12, 0.87]], PAGE)
		bend([[wide * s - 0.12, 0.87], [wide * s - 0.12, 0.24], [wide * s + 0.12, 0.24], [wide * s + 0.12, 0.87]], 0.016)
		for i in 3: fill([[wide * s - 0.13 + i * 0.095, 0.24], [wide * s - 0.13 + i * 0.095, 0.17], [wide * s - 0.07 + i * 0.095, 0.17], [wide * s - 0.07 + i * 0.095, 0.24]])
		for i in 16: cut(wide * s - 0.10 + (i % 3) * 0.07, 0.30 + (i / 3) * 0.10, wide * s - 0.05 + (i % 3) * 0.07, 0.30 + (i / 3) * 0.10, 0.009)
	fill([[wide * 0.33, 0.87], [wide * 0.33, 0.46], [wide * 0.5, 0.36], [wide * 0.67, 0.46], [wide * 0.67, 0.87]])
	for i in 5: cut(wide * (0.38 + i * 0.06), 0.46, wide * (0.38 + i * 0.06), 0.87, 0.008, PAGE)
func _goat() -> void:
	ground()
	four_legs(wide * 0.45, 0.88, 0.56, 0.16, 0.18)
	for s in [0.50, 0.56]: bend([[wide * 0.45 + s * 0.56, 0.38], [wide * 0.45 + s * 0.56 - 0.05, 0.27], [wide * 0.45 + s * 0.56 - 0.13, 0.25]], 0.022)
	cut(wide * 0.45 + 0.39, 0.56, wide * 0.45 + 0.37, 0.68, 0.03)
func _ship() -> void:
	waves(0.70)
	ship(wide * 0.5, 0.72, 0.66)
func _crown() -> void:
	fill([[wide * 0.5 - 0.30, 0.68], [wide * 0.5 - 0.36, 0.30], [wide * 0.5 - 0.17, 0.48], [wide * 0.5, 0.20], [wide * 0.5 + 0.17, 0.48], [wide * 0.5 + 0.36, 0.30], [wide * 0.5 + 0.30, 0.68]])
	for q in [[-0.36, 0.28], [0.0, 0.18], [0.36, 0.28]]: dot(wide * 0.5 + q[0], q[1], 0.034)
	cut(wide * 0.5 - 0.27, 0.60, wide * 0.5 + 0.27, 0.60, 0.026, PAGE)
	for i in 5: dot(wide * 0.5 - 0.2 + i * 0.1, 0.60, 0.014)
	fill([[wide * 0.5 - 0.40, 0.72], [wide * 0.5 + 0.40, 0.72], [wide * 0.5 + 0.34, 0.86], [wide * 0.5 - 0.34, 0.86]], PAGE)
	bend([[wide * 0.5 - 0.40, 0.72], [wide * 0.5 + 0.40, 0.72], [wide * 0.5 + 0.34, 0.86], [wide * 0.5 - 0.34, 0.86], [wide * 0.5 - 0.40, 0.72]], 0.013)
	rows(0.74, 0.85, 5, func(_y): return [wide * 0.5 + 0.05, wide * 0.5 + 0.33])
func _host() -> void:
	ground()
	for row in 2: for i in 9:
		var x := wide * (0.08 + 0.105 * i) + row * 0.05
		var y := 0.74 + row * 0.13
		cut(x + 0.055, y, x + 0.075, y - 0.52, 0.013)
		person(x, y, 0.32, INK if (i + row) % 2 else PAGE, 1, 0.3)
	fill([[wide * 0.52, 0.06], [wide * 0.52 + 0.24, 0.10], [wide * 0.52 + 0.15, 0.17], [wide * 0.52 + 0.24, 0.23], [wide * 0.52, 0.22]])
func _horse() -> void:
	ground()
	four_legs(wide * 0.42, 0.88, 0.68, 0.26, 0.24)
	for i in 6: cut(wide * 0.42 + 0.20 + i * 0.026, 0.42 - i * 0.045, wide * 0.42 + 0.13 + i * 0.026, 0.46 - i * 0.03, 0.018)
	bend([[wide * 0.42 - 0.34, 0.44], [wide * 0.42 - 0.43, 0.54], [wide * 0.42 - 0.41, 0.70]], 0.035)
func _fish() -> void:
	waves(0.76)
	oval(wide * 0.47, 0.42, 0.34, 0.16, PAGE)
	var pts := []
	for i in 29: pts.append([wide * 0.47 + cos(i * TAU / 28) * 0.34, 0.42 + sin(i * TAU / 28) * 0.16])
	bend(pts, 0.016)
	fill([[wide * 0.47 + 0.31, 0.42], [wide * 0.47 + 0.50, 0.27], [wide * 0.47 + 0.45, 0.42], [wide * 0.47 + 0.50, 0.57]])
	dot(wide * 0.47 - 0.22, 0.38, 0.022)
	for c in 5: for q in 3: ring(wide * 0.47 - 0.10 + c * 0.075, 0.34 + q * 0.08, 0.03, 0.009, INK, -1.2, 1.2)
func _loaf() -> void:
	cut(0.10, 0.80, wide - 0.10, 0.80, 0.02)
	oval(wide * 0.5, 0.62, 0.36, 0.20)
	fill([[wide * 0.5 - 0.37, 0.64], [wide * 0.5 + 0.37, 0.64], [wide * 0.5 + 0.34, 0.80], [wide * 0.5 - 0.34, 0.80]])
	for i in 3: bend([[wide * 0.5 - 0.20 + i * 0.16, 0.58], [wide * 0.5 - 0.15 + i * 0.16, 0.50], [wide * 0.5 - 0.08 + i * 0.16, 0.47]], 0.028, PAGE)
	for i in 3: bend([[wide * 0.5 - 0.14 + i * 0.14, 0.36], [wide * 0.5 - 0.17 + i * 0.14, 0.27], [wide * 0.5 - 0.11 + i * 0.14, 0.20], [wide * 0.5 - 0.14 + i * 0.14, 0.11]], 0.012)
func _plough() -> void:
	ground()
	cut(0.10, 0.60, wide * 0.72, 0.72, 0.045)
	cut(0.10, 0.60, 0.05, 0.40, 0.03)
	cut(0.24, 0.63, 0.14, 0.38, 0.03)
	fill([[wide * 0.46, 0.66], [wide * 0.60, 0.70], [wide * 0.66, 0.94], [wide * 0.50, 0.86]])
	ring(wide * 0.80, 0.78, 0.11, 0.022)
	for i in 6: cut(wide * 0.80, 0.78, wide * 0.80 + cos(i * TAU / 6) * 0.11, 0.78 + sin(i * TAU / 6) * 0.11, 0.012)
	for i in 4: bend([[wide * (0.10 + i * 0.22), 0.20], [wide * (0.13 + i * 0.22), 0.17], [wide * (0.16 + i * 0.22), 0.20]], 0.012)
func _tower() -> void:
	night(0.80, [[wide * 0.5, 0.40, 0.44]])
	ground()
	fill([[wide * 0.5 - 0.15, 0.87], [wide * 0.5 - 0.12, 0.24], [wide * 0.5 + 0.12, 0.24], [wide * 0.5 + 0.15, 0.87]], PAGE)
	bend([[wide * 0.5 - 0.15, 0.87], [wide * 0.5 - 0.12, 0.24], [wide * 0.5 + 0.12, 0.24], [wide * 0.5 + 0.15, 0.87]], 0.016)
	rows(0.28, 0.86, 18, func(y): return [wide * 0.5 + 0.02, wide * 0.5 + 0.10 + (y - 0.24) * 0.05])
	for i in 4: fill([[wide * 0.5 - 0.14 + i * 0.08, 0.24], [wide * 0.5 - 0.14 + i * 0.08, 0.17], [wide * 0.5 - 0.10 + i * 0.08, 0.17], [wide * 0.5 - 0.10 + i * 0.08, 0.24]])
	fill([[wide * 0.5 - 0.06, 0.48], [wide * 0.5 - 0.06, 0.38], [wide * 0.5 - 0.02, 0.38], [wide * 0.5 - 0.02, 0.48]])
func _owl() -> void:
	night(0.90, [[wide * 0.5, 0.46, 0.34]])
	cut(0.05, 0.80, wide - 0.05, 0.76, 0.04)
	oval(wide * 0.5, 0.50, 0.17, 0.27)
	for s in [-1, 1]:
		dot(wide * 0.5 + s * 0.068, 0.36, 0.060, PAGE)
		dot(wide * 0.5 + s * 0.068, 0.36, 0.024)
		fill([[wide * 0.5 + s * 0.15, 0.32], [wide * 0.5 + s * 0.15, 0.18], [wide * 0.5 + s * 0.06, 0.26]])
	fill([[wide * 0.5 - 0.02, 0.41], [wide * 0.5 + 0.02, 0.41], [wide * 0.5, 0.47]], PAGE)
	for row in 4: for i in 4: ring(wide * 0.5 - 0.075 + i * 0.05, 0.53 + row * 0.055, 0.018, 0.008, PAGE, 0.2, PI - 0.2)
