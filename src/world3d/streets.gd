class_name Streets extends RefCounted
## Paints the ways a TownPlan has laid: paving, kerbs, trodden earth, the square, lamps and pennants. Nothing here stands in anybody's way,
## and it works on plain numbers only, so that it can be done on a thread.
var plan: TownPlan
var style := 0
var _r := RandomNumberGenerator.new()

func _init(p: TownPlan, style_: int, seed_: int) -> void:
	plan = p
	style = style_
	_r.seed = hash([seed_, "streets"])

func draw(b: MB, col: Color, mark: Color) -> void:
	for i in plan.ways.size():
		var w: Dictionary = plan.ways[i]
		_ribbon(b, w.pts, w.half, w.stone, 0.052 - w.rank * 0.008 + (i % 7) * 0.0009, w.rank < 2)
	_square(b)
	if plan.size == 2: for g in 4:
		b.surface(RegionalArt.material(RegionalArt.Surface.PAVER), 1.7).cyl(_v(plan.axis(g) * plan.rad * 0.52, 0.045), 8.6, 8.6, 0.02, Color(0.57, 0.53, 0.47), 22)
	if plan.size > 0: _lamps(b, col, mark)

func _v(q: Vector2, y := 0.0) -> Vector3: return Vector3(q.x, y + plan.rise(q), q.y)

func _square(b: MB) -> void:
	var line := plan.outline()
	var m := b.surface(RegionalArt.material(RegionalArt.Surface.PAVER if plan.size > 0 else RegionalArt.Surface.GRAVEL), 2.0)
	var kerb := b.surface(RegionalArt.material(RegionalArt.Surface.STONE), 1.6)
	var tone := Color(0.60, 0.56, 0.49)
	var village: bool = plan.kind == "green"
	for i in line.size():
		var a := line[i]
		var z := line[(i + 1) % line.size()]
		var inner := 0.66 if village else 0.0 # round a green the way goes about the grass
		if village: # only the rim is trodden
			m.tri(_v(a, 0.065), _v(z, 0.065), _v(a * inner, 0.065), Vector3.DOWN * 9.0, tone)
			m.tri(_v(z, 0.065), _v(z * inner, 0.065), _v(a * inner, 0.065), Vector3.DOWN * 9.0, tone)
		else: m.tri(_v(a, 0.065), _v(z, 0.065), Vector3(0, 0.065, 0), Vector3.DOWN * 9.0, tone.lightened(0.03 * (i % 2)))
		if plan.size > 0:
			var mid := (a + z) * 0.5
			if plan.ways.any(func(w): return w.rank <= 1 and Geometry2D.get_closest_point_to_segment(mid, w.pts[0], w.pts[1]).distance_to(mid) < w.half + 0.4): continue
			var d := z - a
			kerb.box(_v(mid, 0.07), Vector3(d.length() * 0.98, 0.17, 0.28), Color("#a49c87").darkened(_r.randf() * 0.1), Vector3(0, atan2(-d.y, d.x), 0))
	if plan.size > 0 and not village: # a ring of darker setts round the middle
		for i in 24:
			var a := TAU * i / 24.0
			m.box(Vector3(cos(a), 0.062, sin(a)) * Vector3(plan.sq * 0.5, 1, plan.sq * 0.5), Vector3(0.5, 0.03, plan.sq * 0.135), tone.darkened(0.22), Vector3(0, -a, 0))

## A band of paving or trodden earth along a line. Its edge wanders, as the edges of such things do.
func _ribbon(b: MB, pts: PackedVector2Array, half: float, stone: bool, y: float, kerbed: bool) -> void:
	var gravel: bool = style == RegionalArt.Style.HIGHLAND
	var m := b.surface(RegionalArt.material(RegionalArt.Surface.PAVER if stone else RegionalArt.Surface.GRAVEL if gravel else RegionalArt.Surface.DIRT), 1.7 if stone else 2.6)
	var kerb := b.surface(RegionalArt.material(RegionalArt.Surface.STONE), 1.6)
	var sway := 0.07 if stone else 0.22
	var tone := Color(0.55, 0.51, 0.45) if stone else Color(0.52, 0.49, 0.43) if gravel else Color(0.58, 0.46, 0.32)
	var was := PackedVector2Array()
	for i in pts.size():
		var d := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var side := d.orthogonal()
		var next := PackedVector2Array([pts[i] - side * (half + _r.randf_range(-sway, sway)), pts[i] + side * (half + _r.randf_range(-sway, sway))])
		if i > 0:
			var c := tone.lightened(_r.randf() * 0.06)
			var under := _v(pts[i], -9.0)
			var climb := plan.rise(pts[i]) - plan.rise(pts[i - 1])
			if plan.steep(pts[i]) > 0.0 or plan.steep(pts[i - 1]) > 0.0: # on a hill it follows the ground more closely
				var many := ceili(half / 0.9)
				for k in many:
					var a := [was[0].lerp(was[1], k / float(many)), was[0].lerp(was[1], (k + 1) / float(many)), next[0].lerp(next[1], k / float(many)), next[0].lerp(next[1], (k + 1) / float(many))]
					m.tri(_v(a[0], y + 0.05), _v(a[1], y + 0.05), _v(a[2], y + 0.05), under, c)
					m.tri(_v(a[1], y + 0.05), _v(a[3], y + 0.05), _v(a[2], y + 0.05), under, c)
				if stone and absf(climb) > 0.10: for k in 2: # long shallow steps, for horses and old people
					var on := pts[i - 1].lerp(pts[i], 0.25 + 0.5 * k)
					kerb.box(_v(on, 0.09), Vector3(half * 2.0 - 0.3, 0.16, 0.26), Color("#a49c87").darkened(_r.randf() * 0.08), Vector3(0, atan2(d.x, d.y), 0))
			else:
				m.tri(_v(was[0], y), _v(was[1], y), _v(next[0], y), under, c)
				m.tri(_v(was[1], y), _v(next[1], y), _v(next[0], y), under, c)
			if stone and kerbed: for k in 2: # kerbs, a few of them gone, none across a side street
				var mid := (was[k] + next[k]) * 0.5
				var out := mid + side * (0.9 if k else -0.9)
				if _r.randf() < 0.10 or plan.at(out) == TownPlan.WAY and plan.at(out + side * (1.2 if k else -1.2)) == TownPlan.WAY: continue
				var run := next[k] - was[k]
				kerb.box(_v(mid, 0.05), Vector3(run.length() * 0.97, 0.17, 0.26), Color("#a49c87").darkened(_r.randf() * 0.12), Vector3(0, atan2(-run.y, run.x), atan2(climb, run.length())))
		was = next

func _lamps(b: MB, col: Color, mark: Color) -> void:
	var hues := [col, mark, Color(0.93, 0.88, 0.74)]
	for w in plan.ways:
		if w.rank > 1: continue
		var k := 0
		for i in range(4, w.pts.size() - 3, 8 if w.rank == 0 else 11):
			var d: Vector2 = w.pts[i].direction_to(w.pts[i + 1])
			var side := d.orthogonal() * (1.0 if k % 2 else -1.0)
			k += 1
			var q: Vector2 = w.pts[i] + side * (w.half + 0.45)
			if q.length() > plan.rad - 7.0 or plan.at(q + side * 0.5) == TownPlan.WAY and plan.at(q + side * 1.6) == TownPlan.WAY: continue
			_lamp(b, _v(q), atan2(-d.y, d.x), -side)
			if k % 3 == 1: Dressing.barrel(b, _v(q + d * 0.75), 0.9)
	for g in 4:
		if plan.size < 2: break
		for w in plan.ways: # pennants across the street before the square
			if w.rank > 0 or w.pts[0].normalized().dot(plan.axis(g)) < 0.9: continue
			for i in [3, 7]:
				if i + 1 >= w.pts.size() or w.pts[i].length() > plan.rad * 0.5: continue
				var d: Vector2 = w.pts[i].direction_to(w.pts[i + 1])
				_pennants(b, w.pts[i], d, w.half + 1.0, hues)

func _lamp(b: MB, p: Vector3, turn: float, inward: Vector2) -> void:
	b.surface(RegionalArt.material(RegionalArt.Surface.STONE), 1.6).box(p + Vector3.UP * 0.14, Vector3(0.40, 0.34, 0.40), Color("#a49c87"), Vector3(0, turn, 0))
	b.cyl(p, 0.075, 0.06, 3.1, Dressing.WOOD, 6)
	b.box(p + Vector3(inward.x * 0.32, 2.95, inward.y * 0.32), Vector3(0.07, 0.07, 0.8), Dressing.WOOD, Vector3(0, turn, 0))
	Town.Building.lantern(b, p + Vector3(inward.x * 0.62, 2.68, inward.y * 0.62), turn)
	Dressing.shine(b, p + Vector3(inward.x * 0.8, 0.10, inward.y * 0.8), 5.2)

func _pennants(b: MB, c: Vector2, d: Vector2, half: float, hues: Array) -> void:
	var side := d.orthogonal()
	var ends := [c - side * half, c + side * half]
	for e in ends: b.cyl(_v(e), 0.07, 0.05, 5.2, Dressing.WOOD, 6)
	var old := _v(ends[0], 5.0)
	for j in range(1, 11): # the line sags, and the pennants hang from it
		var u := j / 10.0
		var p := _v(ends[0].lerp(ends[1], u), 5.0 - sin(u * PI) * 0.55)
		Models._rod(b, old, p, 0.014, 0.014, Color(0.55, 0.47, 0.34), 3)
		var m := (old + p) * 0.5
		var w := (p - old) * 0.40
		for face in [-1.0, 1.0]: b.tri(m - w, m + w, m + Vector3.DOWN * 0.52, m - _v(d) * face, hues[j % 3])
		old = p
