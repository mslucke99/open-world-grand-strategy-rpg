class_name Ornament extends RefCounted
## Lettering, frames and the small drawn signs of the interface. Everything is drawn; there are no pictures to load.
const GOLD := Color(0.80, 0.65, 0.36)
const INK := Color(0.16, 0.12, 0.08)
static var _serif: Font

static func serif() -> Font:
	if _serif == null:
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["Palatino Linotype", "Palatino", "Book Antiqua", "Georgia", "Noto Serif", "DejaVu Serif", "serif"])
		f.font_weight = 600
		_serif = f
	return _serif

static var _slope: FontVariation
static func italic() -> Font: # the same hand, leaning
	if _slope == null:
		_slope = FontVariation.new()
		_slope.base_font = serif()
		_slope.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.21, 1), Vector2.ZERO)
	return _slope

## Words with *some* of them leaned on, set in the middle of a line. Returns how tall they came out; a = 0 only measures.
static func leaned(on: CanvasItem, at: Vector2, s: String, w: float, size: int, col: Color, draw := true) -> float:
	var lean := false
	# a star in the middle of a word makes two pieces with nothing between them, so pieces remember whether a space came before
	var pieces := []
	var glue := true
	for bit in s.split("*"):
		var list := bit.split(" ", true)
		for i in list.size():
			if i > 0: glue = false
			if list[i] != "":
				pieces.append([list[i], lean, glue])
				glue = true
		lean = not lean
	var gap := serif().get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var lines := [[]]
	var x := 0.0
	for p in pieces:
		var f: Font = italic() if p[1] else serif()
		var wide := f.get_string_size(p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var lead: float = 0.0 if p[2] or lines[-1].is_empty() else gap
		if x + lead + wide > w and not lines[-1].is_empty() and not p[2]:
			lines.append([])
			x = 0.0
			lead = 0.0
		lines[-1].append([p[0], f, x + lead])
		x += lead + wide
		lines[-1].back().append(x)
	var step := serif().get_height(size) * 1.04
	if draw:
		for k in 2: # the dark round the letters first, or it lies over their neighbours
			for i in lines.size():
				if lines[i].is_empty(): continue
				var from: float = at.x + (w - lines[i].back()[3]) * 0.5
				for p in lines[i]:
					var q := Vector2(from + p[2], at.y + serif().get_ascent(size) + i * step)
					if k == 0: on.draw_string_outline(p[1], q, p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color(0.05, 0.04, 0.03, 0.8 * col.a))
					else: on.draw_string(p[1], q, p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
	return lines.size() * step

## A thin double line with a stud at every corner, laid just inside a panel.
static func frame(ci: CanvasItem, r: Rect2, col := GOLD) -> void:
	ci.draw_rect(r.grow(-5), Color(col, 0.55), false, 1.0)
	ci.draw_rect(r.grow(-8), Color(col, 0.20), false, 1.0)
	for k in 4:
		var c := r.position + Vector2(r.size.x if k % 2 else 0.0, r.size.y if k > 1 else 0.0)
		var d := Vector2(-1.0 if k % 2 else 1.0, -1.0 if k > 1 else 1.0)
		var m := c + d * 6.5
		ci.draw_colored_polygon(PackedVector2Array([m + Vector2(0, -6), m + Vector2(6, 0), m + Vector2(0, 6), m + Vector2(-6, 0)]), col)
		ci.draw_colored_polygon(PackedVector2Array([m + Vector2(0, -3), m + Vector2(3, 0), m + Vector2(0, 3), m + Vector2(-3, 0)]), INK)
		for q in [[Vector2(d.x * 10, 0), Vector2(d.x * 34, 0)], [Vector2(0, d.y * 10), Vector2(0, d.y * 34)]]:
			ci.draw_line(m + q[0], m + q[1], col, 1.5, true)

static func rule(ci: CanvasItem, a: Vector2, z: Vector2, col := GOLD) -> void: # a line that swells in the middle
	var m := a.lerp(z, 0.5)
	ci.draw_line(a, z, Color(col, 0.45), 1.0, true)
	ci.draw_colored_polygon(PackedVector2Array([m + Vector2(-9, 0), m + Vector2(0, -4), m + Vector2(9, 0), m + Vector2(0, 4)]), col)

static func bar(ci: CanvasItem, r: Rect2, share: float, col: Color, lost := 0.0) -> void:
	ci.draw_rect(r.grow(3), Color(0.05, 0.04, 0.03, 0.85))
	ci.draw_rect(r.grow(2), Color(GOLD, 0.65), false, 1.0)
	ci.draw_rect(r, col.darkened(0.78))
	var w := r.size.x * clampf(share, 0.0, 1.0)
	if lost > share: ci.draw_rect(Rect2(r.position + Vector2(w, 0), Vector2(r.size.x * clampf(lost, 0.0, 1.0) - w, r.size.y)), col.lightened(0.45))
	ci.draw_rect(Rect2(r.position, Vector2(w, r.size.y)), col)
	ci.draw_rect(Rect2(r.position, Vector2(w, r.size.y * 0.38)), Color(1, 1, 1, 0.16))
	ci.draw_rect(Rect2(r.position + Vector2(0, r.size.y * 0.78), Vector2(w, r.size.y * 0.22)), Color(0, 0, 0, 0.20))

static func _shape(ci: CanvasItem, c: Vector2, k: float, turn: float, pts: Array, col: Color) -> void:
	var out := PackedVector2Array()
	for p in pts: out.append(c + (Vector2(p[0], p[1]) * k).rotated(turn))
	ci.draw_colored_polygon(out, col)

static func _stroke(ci: CanvasItem, c: Vector2, k: float, turn: float, pts: Array, col: Color, w: float) -> void:
	var out := PackedVector2Array()
	for p in pts: out.append(c + (Vector2(p[0], p[1]) * k).rotated(turn))
	ci.draw_polyline(out, col, w * k, true)

## The sign of a skill, pointing up, k across from its middle to its edge.
static func sign_of(ci: CanvasItem, skill: String, c: Vector2, k: float, col: Color, turn := 0.0) -> void:
	var dark := col.darkened(0.45)
	match skill:
		"blade":
			_shape(ci, c, k, turn, [[0, -1], [0.17, -0.72], [0.13, 0.38], [-0.13, 0.38], [-0.17, -0.72]], col)
			_shape(ci, c, k, turn, [[0, -1], [0.17, -0.72], [0.13, 0.38], [0, 0.38]], col.darkened(0.22))
			_shape(ci, c, k, turn, [[-0.44, 0.36], [0.44, 0.36], [0.36, 0.53], [-0.36, 0.53]], GOLD)
			_shape(ci, c, k, turn, [[-0.09, 0.53], [0.09, 0.53], [0.09, 0.95], [-0.09, 0.95]], dark)
		"great":
			_shape(ci, c, k, turn, [[-0.08, -0.9], [0.08, -0.9], [0.08, 1], [-0.08, 1]], Color(0.55, 0.38, 0.24))
			_shape(ci, c, k, turn, [[0.06, -0.62], [0.50, -0.90], [0.74, -0.42], [0.50, 0.06], [0.06, -0.22]], col)
			_shape(ci, c, k, turn, [[-0.06, -0.62], [-0.50, -0.90], [-0.74, -0.42], [-0.50, 0.06], [-0.06, -0.22]], col.darkened(0.18))
		"archery":
			_shape(ci, c, k, turn, [[-0.05, -0.6], [0.05, -0.6], [0.05, 0.75], [-0.05, 0.75]], Color(0.70, 0.55, 0.36))
			_shape(ci, c, k, turn, [[0, -1], [0.24, -0.50], [0, -0.60], [-0.24, -0.50]], col)
			for s in [-1, 1]: _shape(ci, c, k, turn, [[0, 0.45], [s * 0.26, 0.68], [s * 0.26, 1.0], [0, 0.78]], col.lightened(0.2))
		"bulwark":
			_shape(ci, c, k, turn, [[-0.72, -0.78], [0, -0.95], [0.72, -0.78], [0.66, 0.1], [0.40, 0.62], [0, 0.96], [-0.40, 0.62], [-0.66, 0.1]], GOLD)
			_shape(ci, c, k * 0.82, turn, [[-0.72, -0.78], [0, -0.95], [0.72, -0.78], [0.66, 0.1], [0.40, 0.62], [0, 0.96], [-0.40, 0.62], [-0.66, 0.1]], col)
			_shape(ci, c, k * 0.82, turn, [[0, -0.95], [0.72, -0.78], [0.66, 0.1], [0.40, 0.62], [0, 0.96]], col.darkened(0.2))
		"fire":
			_shape(ci, c, k, turn, [[0.04, -1], [0.34, -0.42], [0.62, -0.10], [0.62, 0.44], [0.32, 0.88], [-0.32, 0.88], [-0.62, 0.46], [-0.56, -0.08], [-0.30, -0.34], [-0.12, -0.30]], col)
			_shape(ci, c, k, turn, [[0.02, -0.28], [0.32, 0.22], [0.30, 0.60], [0.0, 0.84], [-0.30, 0.60], [-0.24, 0.20]], Color(1.0, 0.84, 0.36))
		"frost":
			for i in 3:
				var a := turn + i * PI / 3.0
				_stroke(ci, c, k, a, [[0, -0.95], [0, 0.95]], col, 0.13)
				for e in [-1, 1]: _stroke(ci, c, k, a, [[-0.26, e * 0.82], [0, e * 0.52], [0.26, e * 0.82]], col, 0.11)
		"storm":
			_shape(ci, c, k, turn, [[0.22, -1], [-0.50, 0.10], [-0.06, 0.10], [0.06, 0.02]], col)
			_shape(ci, c, k, turn, [[-0.06, 0.12], [0.06, -0.12], [0.52, -0.12], [-0.24, 1]], col.lightened(0.25))
		"faith":
			for i in 8: _shape(ci, c, k, turn + i * PI / 4.0, [[-0.10, -0.52], [0.10, -0.52], [0, -1.0 if i % 2 == 0 else -0.80]], col)
			ci.draw_circle(c, k * 0.42, col)
			ci.draw_circle(c, k * 0.26, Color(1.0, 0.97, 0.82))
		"shadow":
			ci.draw_circle(c, k * 0.86, col.lightened(0.18))
			ci.draw_circle(c + Vector2(0.36, -0.18).rotated(turn) * k, k * 0.70, Color(0.08, 0.05, 0.11))
			ci.draw_circle(c + Vector2(0.38, 0.02).rotated(turn) * k, k * 0.10, col.lightened(0.6))
		_:
			_shape(ci, c, k, turn, [[-0.58, -1], [-0.46, -1], [-0.46, 1], [-0.58, 1]], Color(0.60, 0.44, 0.28))
			_shape(ci, c, k, turn, [[-0.46, -0.88], [0.72, -0.78], [0.46, -0.36], [0.72, 0.06], [-0.46, 0.02]], col)
			_shape(ci, c, k, turn, [[-0.18, -0.70], [0.02, -0.68], [0.02, -0.16], [-0.18, -0.18]], Color(1.0, 0.92, 0.66))

## A square with what an ability does: the sign of its skill, and how it reaches people.
static func icon(ci: CanvasItem, r: Rect2, a: Dictionary) -> void:
	var col: Color = DB.COLORS[a.skill]
	var c := r.get_center()
	var k := r.size.x * 0.5
	var lit := col.lightened(0.30)
	var faint := Color(col, 0.45)
	ci.draw_rect(r, col.darkened(0.80))
	for i in 4: ci.draw_circle(c, k * (0.98 - i * 0.2), Color(col, 0.075))
	match str(a.kind):
		"bolt":
			for i in 3: _stroke(ci, c, k, 0.0, [[-0.80 + i * 0.10, 0.36 + i * 0.22], [-0.42 + i * 0.16, -0.02 + i * 0.22]], faint, 0.07)
			sign_of(ci, a.skill, c + Vector2(0.10, -0.10) * k, k * 0.66, lit, PI / 4.0)
		"volley": for i in 3: sign_of(ci, a.skill, c + Vector2((i - 1) * 0.44, 0.06 + absf(i - 1) * 0.10) * k, k * 0.58, lit, (i - 1) * 0.42)
		"nova":
			for i in 12: _stroke(ci, c, k, i * TAU / 12.0, [[0, -0.68], [0, -0.90]], lit, 0.08)
			ci.draw_arc(c, k * 0.60, 0, TAU, 28, faint, k * 0.07, true)
			sign_of(ci, a.skill, c, k * 0.46, lit)
		"cone":
			for i in 3: ci.draw_arc(c + Vector2(0, 0.62) * k, k * (0.72 + i * 0.26), -PI * 0.80, -PI * 0.20, 16, Color(lit, 0.75 - i * 0.2), k * 0.07, true)
			sign_of(ci, a.skill, c + Vector2(0, 0.12) * k, k * 0.62, lit, 0.5)
		"rain":
			for i in 4: _stroke(ci, c, k, 0.0, [[-0.62 + i * 0.42, -0.90], [-0.74 + i * 0.42, -0.52 + 0.2 * (i % 2)]], faint, 0.06)
			for i in 3: sign_of(ci, a.skill, c + Vector2((i - 1) * 0.50, 0.05 + 0.26 * (i % 2)) * k, k * 0.42, lit, PI + 0.3 if a.skill in ["archery", "blade"] else 0.0)
			ci.draw_arc(c + Vector2(0, 0.30) * k, k * 0.56, PI * 0.08, PI * 0.92, 14, faint, k * 0.06, true)
		"dash":
			for i in 3: _stroke(ci, c, k, 0.0, [[-0.86 + i * 0.30, -0.34], [-0.60 + i * 0.30, 0], [-0.86 + i * 0.30, 0.34]], Color(lit, 0.30 + i * 0.2), 0.10)
			sign_of(ci, a.skill, c + Vector2(0.26, 0) * k, k * 0.62, lit, PI / 2.0)
		"buff":
			for s in [-1, 1]: _shape(ci, c + Vector2(s * 0.68, 0.10) * k, k * 0.24, 0.0, [[0, -1], [0.85, 0], [0.32, 0], [0.32, 1], [-0.32, 1], [-0.32, 0], [-0.85, 0]], lit)
			sign_of(ci, a.skill, c, k * 0.64, lit)
		"heal":
			sign_of(ci, a.skill, c, k * 0.80, Color(col, 0.45))
			_shape(ci, c, k * 0.50, 0.0, [[-0.28, -1], [0.28, -1], [0.28, 1], [-0.28, 1]], Color(1, 0.98, 0.88))
			_shape(ci, c, k * 0.50, 0.0, [[-1, -0.28], [1, -0.28], [1, 0.28], [-1, 0.28]], Color(1, 0.98, 0.88))
		"chain":
			_stroke(ci, c, k, 0.0, [[-0.72, 0.52], [-0.36, 0.10], [-0.30, 0.34], [0.06, -0.20], [0.14, 0.08], [0.70, -0.56]], lit, 0.11)
			for p in [[-0.72, 0.52], [-0.02, -0.06], [0.70, -0.56]]: ci.draw_circle(c + Vector2(p[0], p[1]) * k, k * 0.15, Color(1, 1, 1, 0.92))
		"old": # ten small marks in a ring, and one of them is an empty place
			for i in 10: ci.draw_circle(c + Vector2.from_angle(i * TAU / 10.0 - PI / 2.0) * k * 0.80, k * 0.075, Color(1, 0.95, 0.8, 0.9) if i else faint)
			sign_of(ci, a.skill, c, k * 0.62, lit)
		"blast":
			for i in 9: _shape(ci, c, k, i * TAU / 9.0, [[-0.15, -0.40], [0.15, -0.40], [0, -0.95 + 0.18 * (i % 2)]], Color(lit, 0.62))
			sign_of(ci, a.skill, c, k * 0.52, lit.lightened(0.15))
		_:
			for i in 3:
				var q := c + Vector2((i - 1) * 0.52, 0.28 + 0.12 * absf(i - 1)) * k
				ci.draw_circle(q + Vector2(0, -0.30) * k, k * 0.15, Color(lit, 0.85))
				_shape(ci, q, k * 0.34, 0.0, [[-0.60, -0.4], [0.60, -0.4], [0.78, 1], [-0.78, 1]], Color(lit, 0.70))
			sign_of(ci, a.skill, c + Vector2(0, -0.46) * k, k * 0.36, lit)

## Places on the map, drawn as a mapmaker would.
static func place(ci: CanvasItem, p: Vector2, type: int, col: Color, mark: Color, k := 1.0) -> void:
	var ink := INK
	var wall := col.lerp(Color(0.92, 0.86, 0.70), 0.30)
	var house := func(at: Vector2, w: float, h: float) -> void:
		ci.draw_rect(Rect2(at + Vector2(-w, -h), Vector2(w * 2, h)).grow(1), ink)
		ci.draw_colored_polygon(PackedVector2Array([at + Vector2(-w - 2.2, -h + 0.5), at + Vector2(0, -h - w * 1.15 - 1.5), at + Vector2(w + 2.2, -h + 0.5)]), ink)
		ci.draw_rect(Rect2(at + Vector2(-w, -h), Vector2(w * 2, h)), wall)
		ci.draw_colored_polygon(PackedVector2Array([at + Vector2(-w - 0.6, -h), at + Vector2(0, -h - w * 1.05), at + Vector2(w + 0.6, -h)]), col.darkened(0.15))
	var tower := func(at: Vector2, w: float, h: float) -> void:
		ci.draw_rect(Rect2(at + Vector2(-w, -h), Vector2(w * 2, h)).grow(1), ink)
		ci.draw_rect(Rect2(at + Vector2(-w, -h), Vector2(w * 2, h)), wall)
		for i in 3: ci.draw_rect(Rect2(at + Vector2(-w - 0.6 + i * (w * 2 + 1.2 - w * 0.55) / 2.0, -h - w * 0.6), Vector2(w * 0.55, w * 0.7)), wall)
	match type:
		0:
			house.call(p + Vector2(-3.6, 3) * k, 2.9 * k, 3.6 * k)
			house.call(p + Vector2(3.4, 4) * k, 3.2 * k, 4.2 * k)
		1:
			house.call(p + Vector2(0, 2) * k, 4.2 * k, 5.4 * k)
			ci.draw_rect(Rect2(p + Vector2(-9, 0) * k, Vector2(18, 5) * k).grow(1), ink)
			ci.draw_rect(Rect2(p + Vector2(-9, 0) * k, Vector2(18, 5) * k), wall)
			for s in [-1, 1]: tower.call(p + Vector2(s * 8.5, 5) * k, 2.3 * k, 8.5 * k)
			ci.draw_rect(Rect2(p + Vector2(-1.6, 1.6) * k, Vector2(3.2, 3.4) * k), ink)
		_:
			tower.call(p + Vector2(0, 2) * k, 4.4 * k, 14 * k)
			for s in [-1, 1]: tower.call(p + Vector2(s * 6.5, 3) * k, 2.4 * k, 11 * k)
			ci.draw_rect(Rect2(p + Vector2(-13, 0) * k, Vector2(26, 6.5) * k).grow(1), ink)
			ci.draw_rect(Rect2(p + Vector2(-13, 0) * k, Vector2(26, 6.5) * k), wall)
			for s in [-1, 1]: tower.call(p + Vector2(s * 12.5, 6.5) * k, 2.8 * k, 11 * k)
			ci.draw_rect(Rect2(p + Vector2(-2.2, 2) * k, Vector2(4.4, 4.5) * k), ink)
	var top := p + Vector2(0, [-5.0, -9.0, -14.0][type]) * k
	ci.draw_line(top, top + Vector2(0, -7) * k, ink, 1.4, true)
	ci.draw_colored_polygon(PackedVector2Array([top + Vector2(0, -7) * k, top + Vector2(7.5, -5) * k, top + Vector2(0, -2.6) * k]), mark)

static func terrain(ci: CanvasItem, p: Vector2, kind: int, k: float, n: int) -> void: # trees, hills and reeds in brown ink
	var ink := Color(0.20, 0.15, 0.09, 0.62)
	match kind:
		Land.Biome.WOODLAND:
			for i in 2:
				var q := p + Vector2(i * 5.5 - 2.5, (n + i) % 3 - 1.0) * k
				ci.draw_line(q, q + Vector2(0, 3.2) * k, ink, 1.0)
				ci.draw_circle(q - Vector2(0, 1.4) * k, 2.9 * k, Color(0.20, 0.15, 0.09, 0.5))
				ci.draw_circle(q - Vector2(0.3, 1.7) * k, 2.2 * k, Color(0.34, 0.46, 0.24, 0.85))
		Land.Biome.HIGHLAND, Land.Biome.SNOW:
			var h := (6.0 + n % 4) * k
			var w := h * 1.05
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-w, h * 0.5), p + Vector2(0, -h * 0.7), p + Vector2(w, h * 0.5)]), Color(0.60, 0.55, 0.46, 0.8))
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -h * 0.7), p + Vector2(w, h * 0.5), p + Vector2(w * 0.12, h * 0.5)]), Color(0.36, 0.31, 0.25, 0.7))
			if kind == Land.Biome.SNOW: ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-w * 0.34, -h * 0.29), p + Vector2(0, -h * 0.7), p + Vector2(w * 0.34, -h * 0.29), p + Vector2(0, -h * 0.12)]), Color(0.95, 0.96, 0.98, 0.95))
			ci.draw_polyline(PackedVector2Array([p + Vector2(-w, h * 0.5), p + Vector2(0, -h * 0.7), p + Vector2(w, h * 0.5)]), ink, 1.2, true)
		Land.Biome.MARSH: for i in 3: ci.draw_line(p + Vector2(i * 2.6 - 2.6, 2) * k, p + Vector2(i * 3.4 - 3.4, -2.6) * k, Color(0.22, 0.30, 0.18, 0.7), 1.0, true)
		Land.Biome.MOOR: for i in 2: ci.draw_arc(p + Vector2(i * 5.0 - 2.5, 0) * k, 2.3 * k, PI, TAU, 6, Color(0.42, 0.26, 0.36, 0.55), 1.1, true)

static func rose(ci: CanvasItem, c: Vector2, k: float) -> void:
	ci.draw_circle(c, k * 1.06, Color(0.10, 0.08, 0.06, 0.45))
	ci.draw_arc(c, k * 0.72, 0, TAU, 40, GOLD, 1.2, true)
	for i in 8:
		var long := 1.0 if i % 2 == 0 else 0.62
		_shape(ci, c, k, i * PI / 4.0, [[0, -long], [0.13, -0.13], [0, 0]], GOLD.lightened(0.25))
		_shape(ci, c, k, i * PI / 4.0, [[0, -long], [-0.13, -0.13], [0, 0]], GOLD.darkened(0.45))
	ci.draw_string_outline(serif(), c + Vector2(-20, -k * 1.12), "N", HORIZONTAL_ALIGNMENT_CENTER, 40, 17, 5, INK)
	ci.draw_string(serif(), c + Vector2(-20, -k * 1.12), "N", HORIZONTAL_ALIGNMENT_CENTER, 40, 17, GOLD.lightened(0.3))
