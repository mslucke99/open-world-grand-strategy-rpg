class_name Flora extends RefCounted
## Everything that grows, and the stones between. Shapes are made once and drawn many times over; the season is one material's business.
## The alpha of a colour says what it is made of (see foliage.gdshader): 1 wood and stone, 0.7 needles, 0.5 leaves that fall, 0.3 grass, 0.15 petals.
const NEEDLE := 0.7
const LEAF := 0.5
const BLADE := 0.3
const PETAL := 0.15
const REED := 0.36 # grass that is seen from afar
const BARK := Color(0.34, 0.26, 0.19)

static var _mat: ShaderMaterial
static var _meshes := {}
static var _ico: Array = []

static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = preload("res://src/gfx/foliage.gdshader")
	return _mat

## The turning of the year as five numbers. y runs from 0 (first day of spring) to 1.
static func season(y: float) -> Dictionary:
	return {
		"spring": smoothstep(-0.03, 0.04, y) * (1.0 - smoothstep(0.17, 0.27, y)) + 0.39 * smoothstep(0.96, 1.0, y),
		"autumn": smoothstep(0.47, 0.62, y) * (1.0 - smoothstep(0.90, 1.0, y)) + (1.0 - smoothstep(0.0, 0.05, y)) * 0.0,
		"bare": smoothstep(0.66, 0.77, y) * (1.0 - smoothstep(0.94, 1.0, y)),
		"snow": smoothstep(0.775, 0.825, y) * (1.0 - smoothstep(0.955, 0.995, y)), # gone by the first day of spring, but for the high ground
	}

static func of(c: Color, kind: float) -> Color: return Color(c.r, c.g, c.b, kind)

# ---------------------------------------------------------------- shapes
static func _ball(fine: bool) -> Array: # corners and faces of a rounded lump
	if _ico.is_empty():
		var g := (1.0 + sqrt(5.0)) / 2.0
		var v: Array = [Vector3(-1, g, 0), Vector3(1, g, 0), Vector3(-1, -g, 0), Vector3(1, -g, 0), Vector3(0, -1, g), Vector3(0, 1, g),
			Vector3(0, -1, -g), Vector3(0, 1, -g), Vector3(g, 0, -1), Vector3(g, 0, 1), Vector3(-g, 0, -1), Vector3(-g, 0, 1)].map(func(q): return q.normalized())
		var f := [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
			[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
		var v2 := v.duplicate()
		var f2 := []
		var mid := {}
		var half := func(a: int, b: int) -> int:
			var k := Vector2i(mini(a, b), maxi(a, b))
			if not mid.has(k):
				mid[k] = v2.size()
				v2.append(((v2[a] + v2[b]) * 0.5).normalized())
			return mid[k]
		for t in f:
			var ab: int = half.call(t[0], t[1])
			var bc: int = half.call(t[1], t[2])
			var ca: int = half.call(t[2], t[0])
			f2.append_array([[t[0], ab, ca], [t[1], bc, ab], [t[2], ca, bc], [ab, bc, ca]])
		_ico = [[v, f], [v2, f2]]
	return _ico[1 if fine else 0]

## A clump of leaves or a boulder: a lump with an uneven skin, darker below than above.
static func clump(b: MB, p: Vector3, size: Vector3, low: Color, high: Color, r: RandomNumberGenerator, fine := true, rough := 0.2) -> void:
	var ball := _ball(fine)
	var turn := Basis.from_euler(Vector3(r.randf(), r.randf() * TAU, r.randf()))
	var pts: Array = ball[0].map(func(q: Vector3): return p + (turn * q) * size * r.randf_range(1.0 - rough, 1.0 + rough))
	for f in ball[1]:
		var m: Vector3 = (pts[f[0]] + pts[f[1]] + pts[f[2]]) / 3.0
		var k := clampf((m.y - p.y) / maxf(size.y, 0.01) * 0.5 + 0.5, 0.0, 1.0)
		var c := low.lerp(high, k * k * (3.0 - 2.0 * k))
		var tint := r.randf_range(-0.045, 0.045)
		b.tri(pts[f[0]], pts[f[1]], pts[f[2]], p, Color(c.r + tint, c.g + tint, c.b + tint * 0.6, low.a))

static func limb(b: MB, a: Vector3, z: Vector3, r0: float, r1: float, col: Color, sides := 5) -> void:
	var d := (z - a).normalized()
	var u := d.cross(Vector3.RIGHT if absf(d.x) < 0.8 else Vector3.UP).normalized()
	var v := d.cross(u)
	for i in sides:
		var p := u * cos(TAU * i / sides) + v * sin(TAU * i / sides)
		var q := u * cos(TAU * (i + 1) / sides) + v * sin(TAU * (i + 1) / sides)
		b.tri(a + p * r0, a + q * r0, z + p * r1, (a + z) * 0.5, col)
		if r1 > 0.0: b.tri(a + q * r0, z + q * r1, z + p * r1, (a + z) * 0.5, col)

## What is left when the leaves are down: thin boughs that fork once, spreading out and up from p.
static func twigs(b: MB, p: Vector3, many: int, far: float, col: Color, up := 0.5) -> void:
	var out := Vector3(p.x, 0, p.z).normalized()
	for i in many:
		var a := i * 2.4 + p.x * 3.1 + p.z * 1.7
		var d := (Vector3(cos(a), up + 0.25 * sin(a * 2.0), sin(a)) + out * 0.55).normalized()
		var m := p + d * far * (0.5 + 0.12 * sin(a * 5.0))
		limb(b, p, m, 0.045, 0.026, col, 3)
		for k: float in [-1.0, 1.0]:
			var e := (d + d.cross(Vector3.UP).normalized() * k * 0.55 + Vector3.UP * 0.22).normalized()
			limb(b, m, m + e * far * 0.55, 0.026, 0.0, col, 3)

## A trunk that wanders, with roots at its foot. Returns its top.
static func trunk(b: MB, h: float, r0: float, r1: float, lean: Vector2, col: Color, r: RandomNumberGenerator, parts := 4) -> Vector3:
	var at := Vector3(0, -0.25, 0)
	for i in parts:
		var k := float(i + 1) / parts
		var next := Vector3(lean.x * k * k + r.randf_range(-0.09, 0.09), h * k, lean.y * k * k + r.randf_range(-0.09, 0.09))
		limb(b, at, next, lerpf(r0, r1, float(i) / parts), lerpf(r0, r1, k), col.lightened(r.randf() * 0.05), 7)
		at = next
	for i in 5:
		var o := Vector2.from_angle(i * TAU / 5.0 + r.randf()) * r0 * 2.1
		limb(b, Vector3(o.x, -0.18, o.y), Vector3(o.x * 0.25, r0 * 2.1, o.y * 0.25), r0 * 0.40, r0 * 0.30, col.darkened(0.06), 4)
	return at

static func blade(b: MB, foot: Vector3, dir: Vector2, h: float, w: float, col: Color, tip: Color) -> void: # one bent leaf of grass
	var side := Vector3(-dir.y, 0, dir.x) * w
	var lean := Vector3(dir.x, 0, dir.y) * h
	var mid := foot + Vector3.UP * h * 0.62 + lean * 0.16
	var top := foot + Vector3.UP * h + lean * 0.52
	var from := foot - Vector3.UP * 9.0
	b.tri(foot - side, foot + side, mid + side * 0.62, from, col)
	b.tri(foot - side, mid + side * 0.62, mid - side * 0.62, from, col)
	b.tri(mid - side * 0.62, mid + side * 0.62, top, from, tip)

# ---------------------------------------------------------------- kinds
const TREES := ["oak", "birch", "apple", "spruce", "pine", "willow", "dead", "poplar", "cypress", "palm", "olive", "beech", "larch", "alder", "hawthorn", "rowan"]
static func mesh(kind: String, variant := 0, far := false) -> Mesh:
	var key := [kind, variant, far]
	if _meshes.has(key): return _meshes[key]
	var made := MB.new()
	var b := made.surface(material())
	var r := RandomNumberGenerator.new()
	r.seed = hash([kind, variant])
	match kind:
		"oak":
			var low := of(Color(0.20, 0.30, 0.14), LEAF)
			var high := of(Color(0.47, 0.57, 0.25), LEAF)
			if far:
				limb(b, Vector3.ZERO, Vector3(0, 3.0, 0), 0.34, 0.25, BARK, 3)
				for i in 6: limb(b, Vector3(0, 2.8, 0), Vector3(cos(i * 1.05) * 1.7, 4.6 + (i % 2) * 0.9, sin(i * 1.05) * 1.7), 0.12, 0.0, BARK, 3)
				clump(b, Vector3(0.1, 4.6, 0), Vector3(2.7, 1.9, 2.6), low, high, r, false, 0.14)
			else:
				var top := trunk(b, 2.9, 0.38, 0.24, Vector2(r.randf_range(-0.4, 0.4), r.randf_range(-0.4, 0.4)), BARK, r)
				for i in 6:
					var o := Vector2.from_angle(i * TAU / 6.0 + r.randf() * 0.7) * r.randf_range(1.25, 2.0)
					var c := Vector3(o.x, r.randf_range(3.6, 4.7), o.y)
					limb(b, top - Vector3.UP * r.randf_range(0.1, 0.9), c, 0.15, 0.06, BARK, 4)
					twigs(b, c, 4, 1.35, BARK)
					clump(b, c, Vector3(1.25, 0.95, 1.25) * r.randf_range(0.86, 1.18), low, high, r)
				limb(b, top, Vector3(0, 4.9, 0), 0.2, 0.08, BARK, 5)
				twigs(b, Vector3(0, 4.85, 0), 6, 1.6, BARK, 0.9)
				clump(b, Vector3(r.randf_range(-0.4, 0.4), 5.5, r.randf_range(-0.4, 0.4)), Vector3(1.75, 1.25, 1.75), low.lightened(0.04), high.lightened(0.05), r)
				clump(b, Vector3(0, 4.5, 0), Vector3(1.6, 1.0, 1.6), low.darkened(0.1), high.darkened(0.12), r, false)
		"apple":
			var low := of(Color(0.24, 0.34, 0.16), LEAF)
			var high := of(Color(0.52, 0.60, 0.30), LEAF)
			if far: clump(b, Vector3(0, 2.5, 0), Vector3(1.6, 1.2, 1.6), low, high, r, false)
			else:
				var top := trunk(b, 1.5, 0.2, 0.14, Vector2(0.25, -0.1), BARK.lightened(0.05), r, 3)
				for i in 4:
					var o := Vector2.from_angle(i * TAU / 4.0 + r.randf()) * 0.95
					var c := Vector3(o.x, r.randf_range(2.2, 2.8), o.y)
					limb(b, top, c, 0.10, 0.04, BARK, 4)
					twigs(b, c, 4, 0.95, BARK)
					clump(b, c, Vector3(0.95, 0.72, 0.95), low, high, r)
					for k in 3:
						var q := c + Vector3(r.randf_range(-0.8, 0.8), r.randf_range(-0.6, 0.2), r.randf_range(-0.8, 0.8))
						clump(b, q, Vector3.ONE * 0.10, of(Color(0.70, 0.20, 0.13), NEEDLE), of(Color(0.86, 0.42, 0.20), NEEDLE), r, false, 0.0)
		"birch":
			var pale := Color(0.80, 0.78, 0.72)
			var low := of(Color(0.34, 0.44, 0.17), LEAF)
			var high := of(Color(0.62, 0.69, 0.33), LEAF)
			if far:
				limb(b, Vector3.ZERO, Vector3(0, 4.0, 0), 0.17, 0.1, pale, 3)
				clump(b, Vector3(0, 5.2, 0), Vector3(1.35, 2.3, 1.35), low, high, r, false)
			else:
				var top := trunk(b, 5.6, 0.19, 0.07, Vector2(r.randf_range(-0.6, 0.6), 0.3), pale, r, 6)
				for i in 7: # black scars round the bark
					var y := 0.5 + i * 0.62
					limb(b, Vector3(top.x * pow(y / 5.6, 2.0), y, top.z * pow(y / 5.6, 2.0)), Vector3(top.x * pow(y / 5.6, 2.0), y + 0.07, top.z * pow(y / 5.6, 2.0)), 0.205 - y * 0.018, 0.2 - y * 0.018, Color(0.17, 0.15, 0.14), 5)
				for i in 7:
					var o := Vector2.from_angle(i * 2.4) * (1.05 - i * 0.10)
					var c := Vector3(o.x + top.x * 0.6, 3.3 + i * 0.55, o.y + top.z * 0.6)
					limb(b, c * Vector3(0.2, 1, 0.2) - Vector3.UP * 0.5, c, 0.05, 0.02, pale.darkened(0.3), 3)
					twigs(b, c, 2, 0.8, pale.darkened(0.45), 0.3)
					clump(b, c, Vector3(0.78, 0.66, 0.78) * r.randf_range(0.85, 1.15), low, high, r)
		"cypress":
			var low := of(Color(0.11, 0.21, 0.13), NEEDLE)
			var high := of(Color(0.27, 0.38, 0.21), NEEDLE)
			if far: clump(b, Vector3(0, 4.6, 0), Vector3(0.75, 4.3, 0.75), low, high, r, false, 0.08)
			else:
				limb(b, Vector3(0, -0.2, 0), Vector3(0, 1.2, 0), 0.2, 0.17, BARK, 6)
				for i in 7: clump(b, Vector3(r.randf_range(-0.07, 0.07), 1.3 + i * 1.12, r.randf_range(-0.07, 0.07)), Vector3(0.80, 1.05, 0.80) * (1.0 - absf(i - 2.0) * 0.125), low, high, r, true, 0.12)
		"palm":
			var top := Vector3(0.9, 6.2, 0.2)
			if far: limb(b, Vector3.ZERO, top, 0.2, 0.14, BARK.lightened(0.15), 3)
			else: top = trunk(b, 6.2, 0.24, 0.15, Vector2(r.randf_range(-1.2, 1.2), r.randf_range(-0.6, 0.6)), BARK.lightened(0.16), r, 7)
			var green := of(Color(0.32, 0.43, 0.19), NEEDLE)
			for i in (6 if far else 13): # fronds that rise, and then remember their weight
				var a := i * 2.4
				var d := Vector3(cos(a), 0, sin(a))
				var lift := 0.9 - (i % 4) * 0.42
				var last := top
				for k in 4:
					var u := (k + 1) / 4.0
					var next := top + d * u * 2.9 + Vector3.UP * (lift * u * 2.0 - u * u * 2.3)
					var side := d.cross(Vector3.UP) * 0.42 * (1.0 - absf(u - 0.5) * 1.3)
					for s in [-1, 1]:
						b.tri(last, next, (last + next) * 0.5 + side * s - Vector3.UP * 0.22, top - Vector3.UP * 6.0, green.darkened(0.12 * (1.0 - u) + 0.05 * (s + 1)))
						b.tri(last, next, (last + next) * 0.5 + side * s - Vector3.UP * 0.22, top + Vector3.UP * 9.0, green.darkened(0.28))
					last = next
			if not far: for i in 5: b.ball(top + Vector3(cos(i * 1.3) * 0.26, -0.28, sin(i * 1.3) * 0.26), 0.13, of(Color(0.62, 0.34, 0.14), NEEDLE), 1.0, 5)
		"olive":
			var low := of(Color(0.30, 0.35, 0.24), NEEDLE)
			var high := of(Color(0.58, 0.62, 0.46), NEEDLE)
			if far: clump(b, Vector3(0, 2.7, 0), Vector3(1.8, 1.2, 1.8), low, high, r, false)
			else:
				for q in [Vector2(0.5, 0.2), Vector2(-0.4, 0.4)]:
					var top := trunk(b, 1.7, 0.27, 0.13, q, BARK.lightened(0.10), r, 4)
					for i in 3:
						var o := Vector2.from_angle(i * 2.1 + q.x * 3.0) * 0.95
						var c := top + Vector3(o.x, r.randf_range(0.6, 1.3), o.y)
						limb(b, top, c, 0.09, 0.04, BARK.lightened(0.08), 4)
						clump(b, c, Vector3(0.98, 0.68, 0.98) * r.randf_range(0.8, 1.15), low, high, r)
		"agave":
			for i in 14:
				var d := Vector2.from_angle(i * 2.4)
				var h := 0.75 - (i % 3) * 0.12
				blade(b, Vector3(d.x, 0, d.y) * 0.08, d * 1.3, h, 0.075, of(Color(0.38, 0.50, 0.42), NEEDLE), of(Color(0.62, 0.68, 0.50), NEEDLE))
		"poplar":
			var low := of(Color(0.21, 0.32, 0.15), LEAF)
			var high := of(Color(0.45, 0.55, 0.26), LEAF)
			if far: clump(b, Vector3(0, 5.0, 0), Vector3(1.1, 4.3, 1.1), low, high, r, false)
			else:
				trunk(b, 2.0, 0.27, 0.2, Vector2.ZERO, BARK, r, 3)
				limb(b, Vector3(0, 1.9, 0), Vector3(0, 9.0, 0), 0.2, 0.03, BARK, 5)
				for i in 6: twigs(b, Vector3(0, 2.2 + i * 1.05, 0), 3, 1.35, BARK, 1.9)
				for i in 6: clump(b, Vector3(r.randf_range(-0.2, 0.2), 2.2 + i * 1.25, r.randf_range(-0.2, 0.2)), Vector3(1.05 - absf(i - 1.6) * 0.17, 1.05, 1.05 - absf(i - 1.6) * 0.17), low, high, r)
		"spruce":
			var low := of(Color(0.10, 0.20, 0.15), NEEDLE)
			var high := of(Color(0.24, 0.40, 0.25), NEEDLE)
			var tall := 8.2 + variant * 0.9
			if far:
				b.cyl(Vector3(0, 0.9, 0), 1.75, 0.0, tall - 0.9, low.lerp(high, 0.45), 5)
			else:
				limb(b, Vector3(0, -0.2, 0), Vector3(0, tall * 0.8, 0), 0.27, 0.07, BARK.darkened(0.1), 6)
				var tiers := 7 + variant
				for i in tiers:
					var k := float(i) / tiers
					var y := 1.15 + k * (tall - 1.7)
					var wide := lerpf(2.05, 0.42, pow(k, 0.86)) * r.randf_range(0.92, 1.08)
					var deep := 1.65 - k * 0.6
					var n := 9
					var spin := r.randf() * TAU
					var tip := Vector3(r.randf_range(-0.05, 0.05), y + deep, r.randf_range(-0.05, 0.05))
					for q in n: # boughs droop at their ends and leave gaps between
						var a := spin + TAU * q / n
						var m := spin + TAU * (q + 0.5) / n
						var z := spin + TAU * (q + 1) / n
						var pa := Vector3(cos(a) * wide, y - 0.24 + sin(q * 3.7) * 0.10, sin(a) * wide)
						var pz := Vector3(cos(z) * wide, y - 0.24 + sin((q + 1) % n * 3.7) * 0.10, sin(z) * wide)
						var pm := Vector3(cos(m) * wide * 0.66, y + 0.15, sin(m) * wide * 0.66)
						var c := low.lerp(high, 0.25 + k * 0.55 + r.randf() * 0.2)
						b.tri(tip, pa, pm, Vector3(0, y, 0), c)
						b.tri(tip, pm, pz, Vector3(0, y, 0), c.darkened(0.06))
						b.tri(pa, pm, Vector3(0, y + 0.25, 0), Vector3(0, y + 9.0, 0), low.darkened(0.2))
		"pine":
			var low := of(Color(0.15, 0.25, 0.16), NEEDLE)
			var high := of(Color(0.34, 0.46, 0.27), NEEDLE)
			var red := Color(0.47, 0.30, 0.20)
			if far:
				limb(b, Vector3.ZERO, Vector3(0.3, 4.9, 0), 0.24, 0.15, red, 3)
				clump(b, Vector3(0.4, 6.0, 0), Vector3(2.0, 0.95, 1.9), low, high, r, false)
			else:
				var top := trunk(b, 5.6, 0.30, 0.13, Vector2(0.7, r.randf_range(-0.5, 0.5)), red, r, 5)
				for i in 5:
					var o := Vector2.from_angle(i * TAU / 5.0 + r.randf()) * r.randf_range(0.9, 1.7)
					var c := top + Vector3(o.x, r.randf_range(-0.9, 0.7), o.y)
					limb(b, top - Vector3.UP * r.randf_range(0.3, 1.4), c, 0.09, 0.04, red, 4)
					clump(b, c, Vector3(1.15, 0.48, 1.15) * r.randf_range(0.85, 1.2), low, high, r)
				limb(b, Vector3(0.12, 2.9, 0), Vector3(-0.9, 3.4, 0.5), 0.07, 0.02, red.darkened(0.2), 4)
		"willow":
			var low := of(Color(0.26, 0.36, 0.17), LEAF)
			var high := of(Color(0.54, 0.60, 0.33), LEAF)
			if far:
				limb(b, Vector3.ZERO, Vector3(0, 2.4, 0), 0.36, 0.3, BARK, 3)
				clump(b, Vector3(0, 3.1, 0), Vector3(2.5, 2.0, 2.5), low, high, r, false)
			else:
				trunk(b, 2.5, 0.46, 0.34, Vector2(0.5, 0.1), BARK, r, 3)
				clump(b, Vector3(0.4, 4.0, 0), Vector3(1.9, 0.95, 1.9), low, high, r)
				for i in 34:
					var a := i * 2.4
					var rad := r.randf_range(1.2, 2.35)
					var from := Vector3(cos(a) * rad + 0.4, r.randf_range(3.6, 4.3), sin(a) * rad)
					var to := from * Vector3(1.12, 0, 1.12) + Vector3.UP * r.randf_range(0.5, 1.7)
					var side := Vector3(-sin(a), 0, cos(a)) * 0.16
					var c := low.lerp(high, r.randf())
					b.tri(from - side, from + side, to, Vector3(0.4, 3, 0), c)
					b.tri(from + Vector3.UP * 0.2 - side * 2.0, from + side * 2.0, from.lerp(to, 0.55) - side, Vector3(0.4, 3, 0), c.lightened(0.05))
		"dead":
			var grey := Color(0.44, 0.40, 0.35)
			var top := trunk(b, 3.8, 0.29, 0.10, Vector2(0.6, 0.3), grey, r, 5)
			if not far:
				for i in 6:
					var o := Vector2.from_angle(i * 2.4) * r.randf_range(0.8, 1.7)
					var from := Vector3(top.x * 0.4, 1.7 + i * 0.36, top.z * 0.4)
					var to := from + Vector3(o.x, r.randf_range(0.4, 1.3), o.y)
					limb(b, from, to, 0.09, 0.03, grey, 4)
					limb(b, from.lerp(to, 0.6), to + Vector3(o.y * 0.4, 0.5, -o.x * 0.4), 0.04, 0.0, grey, 3)
		"bush":
			var low := of(Color(0.18, 0.28, 0.13), LEAF)
			var high := of(Color(0.42, 0.52, 0.24), LEAF)
			for i in 4:
				var o := Vector2.from_angle(i * 2.4) * i * 0.26
				clump(b, Vector3(o.x, 0.42, o.y), Vector3(0.62, 0.55, 0.62) * r.randf_range(0.8, 1.15), low, high, r, not far)
			if variant == 1 and not far: # brambles in fruit, or a rose
				for i in 14:
					var a := i * 2.4
					clump(b, Vector3(cos(a) * 0.72, 0.4 + (i % 4) * 0.16, sin(a) * 0.72), Vector3.ONE * 0.07, of(Color(0.62, 0.16, 0.24), PETAL + 0.55), of(Color(0.86, 0.40, 0.46), NEEDLE), r, false, 0.0)
		"gorse":
			for i in 5:
				var o := Vector2.from_angle(i * 2.4) * i * 0.22
				clump(b, Vector3(o.x, 0.35, o.y), Vector3(0.55, 0.48, 0.55), of(Color(0.20, 0.27, 0.13), NEEDLE), of([Color(0.80, 0.66, 0.16), Color(0.56, 0.30, 0.46)][variant % 2], NEEDLE), r, not far, 0.28)
		"fern":
			var green := of(Color(0.24, 0.42, 0.18), REED)
			for i in 8:
				var a := TAU * i / 8.0 + r.randf() * 0.4
				var d := Vector2.from_angle(a)
				var side := Vector3(-d.y, 0, d.x)
				var last := Vector3(0, 0.05, 0)
				for k in 4: # a frond, narrowing as it bends over
					var t := (k + 1) / 4.0
					var next := Vector3(d.x * t * 0.92, 0.62 * sin(t * 2.3), d.y * t * 0.92)
					var w := 0.17 * (1.15 - t)
					b.tri(last, next + side * w, next - side * w, Vector3(0, -9, 0), green.lightened(t * 0.16))
					b.tri(last + side * w * 0.9, next, last - side * w * 0.9, Vector3(0, -9, 0), green.darkened(0.06))
					last = next
		"reeds":
			for i in 16:
				var o := Vector2.from_angle(i * 2.4) * (0.08 + i * 0.062)
				var h := 1.15 + (i % 5) * 0.23
				var foot := Vector3(o.x, -0.1, o.y)
				blade(b, foot, Vector2.from_angle(i * 1.7), h, 0.035, of(Color(0.34, 0.41, 0.20), REED), of(Color(0.60, 0.61, 0.32), REED))
				if i % 3 == 0:
					limb(b, foot, foot + Vector3(0.03, h * 1.12, 0), 0.016, 0.012, of(Color(0.45, 0.46, 0.25), REED), 3)
					limb(b, foot + Vector3(0.03, h * 1.12, 0), foot + Vector3(0.04, h * 1.12 + 0.24, 0), 0.05, 0.042, of(Color(0.36, 0.23, 0.13), REED), 5)
		"dune":
			for i in 18:
				var o := Vector2.from_angle(i * 2.4) * (0.05 + i * 0.034)
				blade(b, Vector3(o.x, -0.05, o.y), Vector2.from_angle(i * 2.4 + 0.5), 0.62 + (i % 4) * 0.16, 0.026, of(Color(0.55, 0.55, 0.32), REED), of(Color(0.80, 0.74, 0.47), REED))
		"rock":
			var low := Color(0.36, 0.34, 0.31)
			var high := Color(0.60, 0.58, 0.52)
			for i in (1 if far else 3):
				var o := Vector2.from_angle(i * 2.4 + variant) * i * 0.72
				var s := (1.05 - i * 0.28)
				clump(b, Vector3(o.x, s * 0.34, o.y), Vector3(s * 1.1, s * (0.78 + variant * 0.22), s * 0.92), low, high, r, not far, 0.17)
			if not far and variant == 0: # moss on the shoulder of it
				clump(b, Vector3(0.08, 0.92, 0), Vector3(0.62, 0.22, 0.5), of(Color(0.27, 0.36, 0.16), NEEDLE), of(Color(0.42, 0.50, 0.22), NEEDLE), r, true, 0.12)
		"heather": # low cushions, in flower or gone brown
			for i in 4:
				var o := Vector2.from_angle(i * 2.4 + variant) * i * 0.30
				clump(b, Vector3(o.x, 0.12, o.y), Vector3(0.50, 0.25 + (i % 2) * 0.07, 0.46), of(Color(0.25, 0.25, 0.17), NEEDLE), of([Color(0.56, 0.36, 0.50), Color(0.46, 0.34, 0.26)][variant % 2], NEEDLE), r, false, 0.30)
		"cotton": # bog cotton: white tufts on thin stalks
			for i in 9:
				var o := Vector2.from_angle(i * 2.4) * (0.05 + i * 0.07)
				var h := 0.42 + (i % 3) * 0.12
				blade(b, Vector3(o.x, -0.05, o.y), Vector2.from_angle(i * 1.9) * 0.3, h, 0.016, of(Color(0.36, 0.42, 0.22), REED), of(Color(0.52, 0.52, 0.30), REED))
				clump(b, Vector3(o.x, h, o.y) + Vector3(cos(i * 1.9), 0, sin(i * 1.9)) * h * 0.16, Vector3(0.05, 0.07, 0.05), of(Color(0.84, 0.84, 0.80), REED), of(Color(0.97, 0.97, 0.94), REED), r, false, 0.1)
		"wrack": # what the tide left: weed, and on some of it a bleached limb
			for i in 6: clump(b, Vector3((i - 2.5) * 0.42, 0.09, sin(i * 1.9) * 0.16), Vector3(0.34, 0.07, 0.17), Color(0.17, 0.16, 0.08), Color(0.32, 0.28, 0.12), r, false, 0.3)
			if variant == 1:
				var pale := Color(0.70, 0.65, 0.56)
				limb(b, Vector3(-1.1, 0.16, 0.3), Vector3(0.9, 0.30, 0.1), 0.13, 0.09, pale, 6)
				limb(b, Vector3(0.9, 0.30, 0.1), Vector3(1.7, 0.72, -0.1), 0.09, 0.03, pale, 5)
				limb(b, Vector3(0.3, 0.26, 0.15), Vector3(0.7, 0.75, 0.6), 0.06, 0.02, pale, 4)
		"shells":
			for i in 7:
				var o := Vector2.from_angle(i * 2.4) * (0.1 + i * 0.13)
				clump(b, Vector3(o.x, 0.12, o.y), Vector3(0.07, 0.04, 0.09) * (1.0 + (i % 3) * 0.35), Color(0.74, 0.60, 0.52), [Color(0.93, 0.88, 0.80), Color(0.88, 0.68, 0.60), Color(0.58, 0.56, 0.58)][i % 3], r, false, 0.1)
		"scree": # broken stone at the foot of things
			for i in 9:
				var o := Vector2.from_angle(i * 2.4 + variant) * (0.15 + i * 0.17)
				var s := 0.11 + ((i * 7 + variant * 3) % 5) * 0.055
				clump(b, Vector3(o.x, 0.11 + s * 0.3, o.y), Vector3(s * 1.2, s * 0.75, s), Color(0.36, 0.34, 0.31), Color(0.58, 0.56, 0.50), r, false, 0.22)
		"stack": # a tor: slabs that have weathered in a pile
			var y := -0.2
			for i in 4:
				var s := 1.35 - i * 0.24
				var h := 0.72 - i * 0.07
				b.box(Vector3(r.randf_range(-0.16, 0.16), y + h * 0.5, r.randf_range(-0.16, 0.16)), Vector3(s * 2.0, h, s * 1.6), Color(0.45, 0.43, 0.39).lightened(i * 0.05 + r.randf() * 0.04), Vector3(r.randf_range(-0.07, 0.07), r.randf_range(-0.5, 0.5), r.randf_range(-0.07, 0.07)))
				y += h * 0.93
		"log":
			limb(b, Vector3(-1.6, 0.22, 0), Vector3(1.5, 0.27, 0.35), 0.27, 0.21, BARK, 7)
			b.cyl(Vector3(-1.62, 0.22, -0.02), 0.22, 0.22, 0.05, Color(0.66, 0.52, 0.34), 7, Vector3(0, 0, PI / 2))
			limb(b, Vector3(0.3, 0.35, 0.1), Vector3(0.6, 1.0, 0.5), 0.07, 0.02, BARK, 4)
			clump(b, Vector3(-0.3, 0.42, 0.06), Vector3(0.75, 0.14, 0.22), of(Color(0.25, 0.36, 0.14), NEEDLE), of(Color(0.42, 0.52, 0.22), NEEDLE), r, false)
			for i in 5: mushroom(b, Vector3(-0.9 + i * 0.42, 0.02, 0.38 + (i % 2) * 0.13), 0.13 + (i % 3) * 0.05, Color(0.75, 0.52, 0.32))
		"stump":
			b.cyl(Vector3(0, -0.1, 0), 0.40, 0.31, 0.62, BARK, 8)
			b.cyl(Vector3(0, 0.51, 0), 0.29, 0.29, 0.03, Color(0.70, 0.56, 0.38), 8)
			b.cyl(Vector3(0, 0.535, 0), 0.15, 0.15, 0.012, Color(0.56, 0.42, 0.27), 7)
			for i in 4: limb(b, Vector3(cos(i * 1.6) * 0.75, -0.1, sin(i * 1.6) * 0.75), Vector3(cos(i * 1.6) * 0.2, 0.3, sin(i * 1.6) * 0.2), 0.10, 0.13, BARK, 4)
		"mushrooms":
			for i in 7:
				var o := Vector2.from_angle(i * 2.4) * (0.1 + i * 0.07)
				mushroom(b, Vector3(o.x, 0, o.y), 0.13 + (i % 3) * 0.06, [Color(0.74, 0.17, 0.11), Color(0.70, 0.55, 0.36)][variant % 2])
		"grass": # what lies thick over the meadows: drawn white, coloured by the ground it grows from
			for i in 18:
				var o := Vector2.from_angle(i * 2.4) * (0.05 + i * 0.041)
				var g := 0.72 + (i % 3) * 0.07
				blade(b, Vector3(o.x, -0.03, o.y), Vector2.from_angle(i * 2.4 + 1.0 + variant), 0.27 + (i % 4) * 0.09, 0.025, of(Color(g, g, g), BLADE), of(Color(1.0, 1.0, 0.93), BLADE))
		"sedge":
			for i in 14:
				var o := Vector2.from_angle(i * 2.4) * (0.03 + i * 0.019)
				blade(b, Vector3(o.x, -0.03, o.y), Vector2.from_angle(i * 2.4), 0.44 + (i % 3) * 0.15, 0.018, of(Color(0.70, 0.70, 0.64), BLADE), of(Color(1.0, 0.97, 0.80), BLADE))
		"bluebells":
			for i in 7:
				var o := Vector2.from_angle(i * 2.4) * (0.05 + i * 0.065)
				var foot := Vector3(o.x, 0, o.y)
				var h := 0.34 + (i % 3) * 0.08
				var stem := of(Color(0.28, 0.42, 0.18), BLADE)
				blade(b, foot, Vector2.from_angle(i * 1.8), h * 0.8, 0.027, stem, of(Color(0.46, 0.57, 0.27), BLADE))
				limb(b, foot, foot + Vector3(0, h, 0), 0.012, 0.008, stem, 3)
				for j in 3:
					var side := Vector2.from_angle(i * 1.7 + j * 2.2) * 0.045
					var bell := foot + Vector3(side.x, h - j * 0.075, side.y)
					b.cyl(bell, 0.043, 0.022, 0.085, of(Color(0.35, 0.39, 0.76).lightened(j * 0.04), PETAL), 5)
		"irises":
			for i in 5:
				var o := Vector2.from_angle(i * 2.4) * (0.04 + i * 0.09)
				var foot := Vector3(o.x, 0, o.y)
				var h := 0.54 + (i % 3) * 0.12
				var stem := of(Color(0.30, 0.42, 0.16), REED)
				blade(b, foot, Vector2.from_angle(i * 1.6), h * 0.9, 0.045, stem, of(Color(0.50, 0.56, 0.24), REED))
				limb(b, foot, foot + Vector3(0, h, 0), 0.016, 0.01, stem, 4)
				for j in 3:
					var d := Vector2.from_angle(j * TAU / 3.0 + i) * 0.10
					var side := Vector2(-d.y, d.x) * 0.5
					b.tri(foot + Vector3(0, h, 0), foot + Vector3(d.x + side.x, h + 0.06, d.y + side.y), foot + Vector3(d.x - side.x, h + 0.06, d.y - side.y), foot, of(Color(0.93, 0.75, 0.20), PETAL))
		_: Plants.draw(b, kind, variant, far, r)
	_meshes[key] = made.mesh()
	return _meshes[key]

## The same tree for somebody standing next to it, from a part: the boughs and leaves are where mesh() has them. null where there is none.
const CLOSE := {"oak": "leafy", "birch": "leafy", "apple": "leafy", "spruce": "needled", "pine": "needled"}
const LEAVES := {"oak": [Color(0.20, 0.30, 0.14), Color(0.47, 0.57, 0.25)], "apple": [Color(0.24, 0.34, 0.16), Color(0.52, 0.60, 0.30)], "birch": [Color(0.34, 0.44, 0.17), Color(0.62, 0.69, 0.33)],
	"spruce": [Color(0.10, 0.20, 0.15), Color(0.24, 0.40, 0.25)], "pine": [Color(0.15, 0.25, 0.16), Color(0.34, 0.46, 0.27)]}
static func close(kind: String, variant := 0) -> Mesh:
	var key := [kind, variant, "close"]
	if _meshes.has(key): return _meshes[key]
	var b := MB.new()
	if not close_into(b, kind, variant): return null
	var m := b.mesh()
	m.surface_set_material(0, material())
	_meshes[key] = m
	return m

static func close_into(b: MB, kind: String, variant: int) -> bool:
	if not CLOSE.has(kind): return Plants.close(b, kind, variant)
	var sort := NEEDLE if CLOSE[kind] == "needled" else LEAF # the shader knows by this what falls in autumn and what does not
	var c: Array = LEAVES[kind]
	var bark: Color = {"birch": Color(0.80, 0.78, 0.72), "pine": Color(0.47, 0.30, 0.20), "spruce": BARK.darkened(0.1)}.get(kind, BARK)
	return Parts.add(b, CLOSE[kind], Transform3D.IDENTITY, {"bark": bark, "scar": Color(0.17, 0.15, 0.14), "leaf_low": of(c[0], sort), "leaf": of(c[0].lerp(c[1], 0.5), sort), "leaf_high": of(c[1], sort),
		"fruit": of(Color(0.78, 0.31, 0.16), NEEDLE)}, kind + str(variant))

static func mushroom(b: MB, p: Vector3, h: float, cap: Color) -> void:
	b.cyl(p, h * 0.16, h * 0.12, h, Color(0.86, 0.81, 0.70), 5)
	b.cyl(p + Vector3.UP * h * 0.86, h * 0.56, h * 0.10, h * 0.42, cap, 7)

# ---------------------------------------------------------------- what grows where
## The main growth of a kind of country: [mesh, variant, share, size, stops you]. Taken by luck, one roll a plant.
const GROWS := {
	Land.Biome.COAST: [["dune", 0, 0.88, 1.0], ["rock", 1, 0.12, 0.8]],
	Land.Biome.MARSH: [["reeds", 0, 0.64, 1.0], ["bulrush", 0, 0.12, 1.1], ["willow", 0, 0.08, 1.0], ["alder", 0, 0.11, 1.0], ["dead", 0, 0.05, 1.0]],
	Land.Biome.MEADOW: [["oak", 0, 0.25, 1.0], ["oak", 1, 0.20, 1.05], ["birch", 0, 0.10, 1.0], ["apple", 0, 0.09, 1.1], ["poplar", 0, 0.07, 1.0], ["hawthorn", 0, 0.11, 1.1], ["hawthorn", 1, 0.08, 1.1], ["beech", 0, 0.07, 1.0], ["rowan", 0, 0.03, 1.1]],
	Land.Biome.WOODLAND: [["spruce", 0, 0.19, 0.95], ["spruce", 1, 0.13, 0.95], ["beech", 0, 0.17, 1.05], ["beech", 1, 0.02, 1.0], ["oak", 0, 0.12, 1.15], ["oak", 1, 0.09, 1.2], ["birch", 0, 0.09, 1.05], ["birch", 1, 0.05, 1.1], ["larch", 0, 0.07, 1.0], ["rowan", 0, 0.04, 1.1], ["dead", 0, 0.03, 1.1]],
	Land.Biome.MOOR: [["gorse", 0, 0.28, 1.0], ["gorse", 1, 0.30, 1.0], ["broom", 0, 0.08, 1.0], ["juniper", 0, 0.09, 1.0], ["hawthorn", 1, 0.04, 0.9], ["rowan", 0, 0.03, 0.9], ["rock", 0, 0.13, 0.7], ["stack", 0, 0.05, 0.8]],
	Land.Biome.HIGHLAND: [["rock", 0, 0.26, 1.2], ["rock", 1, 0.26, 1.4], ["stack", 0, 0.18, 1.1], ["pine", 0, 0.13, 0.9], ["larch", 0, 0.09, 0.9], ["rowan", 0, 0.03, 0.9], ["dead", 0, 0.05, 0.8]],
	Land.Biome.SNOW: [["spruce", 0, 0.54, 0.8], ["larch", 0, 0.12, 0.8], ["rock", 1, 0.24, 1.2], ["pine", 0, 0.10, 0.8]],
}
## Smaller things between: [mesh, variant, how many to a piece of land 200 m square]. Nobody bumps into these.
const TRIES := 400 # a piece of land is asked this often: no country may have more than that in its list
const BETWEEN := {
	Land.Biome.COAST: [["dune", 0, 60], ["rock", 0, 6], ["wrack", 0, 13], ["wrack", 1, 6], ["shells", 0, 24]],
	Land.Biome.MARSH: [["reeds", 0, 84], ["bulrush", 0, 30], ["bush", 0, 8], ["cotton", 0, 40], ["log", 0, 4]],
	Land.Biome.MEADOW: [["bush", 0, 12], ["bush", 1, 8], ["bramble", 0, 10], ["broom", 0, 4], ["parsley", 0, 14], ["rock", 0, 5]],
	Land.Biome.WOODLAND: [["fern", 0, 110], ["bracken", 0, 44], ["bramble", 0, 44], ["holly", 0, 18], ["bush", 0, 24], ["log", 0, 10], ["stump", 0, 9], ["mushrooms", 0, 14], ["mushrooms", 1, 14], ["foxglove", 0, 12], ["foxglove", 1, 12]],
	Land.Biome.MOOR: [["gorse", 0, 22], ["gorse", 1, 18], ["juniper", 0, 6], ["broom", 0, 5], ["bracken", 0, 26], ["bilberry", 0, 24], ["heather", 0, 120], ["heather", 1, 44], ["cotton", 0, 10], ["rock", 0, 8]],
	Land.Biome.HIGHLAND: [["rock", 1, 26], ["scree", 0, 34], ["scree", 1, 34], ["heather", 0, 22], ["heather", 1, 18], ["juniper", 0, 12], ["bilberry", 0, 20], ["bush", 0, 6]],
	Land.Biome.SNOW: [["rock", 1, 16], ["scree", 0, 26], ["rock", 0, 8]],
}

## What the far shore plants on its terraces, where it differs.
const GROWS_FAR := {
	Land.Biome.COAST: [["palm", 0, 0.46, 1.0], ["palm", 1, 0.30, 1.1], ["dune", 0, 0.16, 1.0], ["rock", 1, 0.08, 0.8]],
	Land.Biome.MEADOW: [["olive", 0, 0.40, 1.0], ["olive", 1, 0.24, 1.1], ["cypress", 0, 0.20, 1.0], ["palm", 0, 0.10, 1.0], ["oleander", 0, 0.06, 1.1]],
	Land.Biome.WOODLAND: [["cypress", 0, 0.34, 1.1], ["cypress", 1, 0.22, 1.2], ["pine", 0, 0.24, 1.0], ["olive", 0, 0.20, 1.2]],
	Land.Biome.MOOR: [["agave", 0, 0.34, 1.5], ["pricklypear", 0, 0.18, 1.2], ["rock", 0, 0.22, 0.8], ["stack", 0, 0.12, 0.9], ["olive", 1, 0.14, 0.8]],
}
const BETWEEN_FAR := {
	Land.Biome.COAST: [["dune", 0, 40], ["agave", 0, 12], ["oleander", 0, 4], ["pricklypear", 0, 6], ["wrack", 0, 10], ["shells", 0, 22]],
	Land.Biome.MEADOW: [["agave", 0, 8], ["oleander", 0, 12], ["pricklypear", 0, 6], ["lavender", 0, 26], ["bush", 0, 8], ["rock", 0, 9]],
	Land.Biome.WOODLAND: [["fern", 0, 40], ["oleander", 0, 14], ["lavender", 0, 20], ["bush", 0, 20], ["rock", 0, 10]],
	Land.Biome.MOOR: [["agave", 0, 36], ["pricklypear", 0, 24], ["lavender", 0, 26], ["rock", 0, 20]],
}

static func between(biome: Land.Biome) -> Array:
	return BETWEEN_FAR[biome] if RegionalArt.abroad and BETWEEN_FAR.has(biome) else BETWEEN.get(biome, [])

static func pick(biome: Land.Biome, luck: float) -> Array:
	var list: Array = GROWS_FAR[biome] if RegionalArt.abroad and GROWS_FAR.has(biome) else GROWS[biome]
	for q in list:
		luck -= q[2]
		if luck <= 0.0: return q
	return list[0]

## How wide a trunk or stone is at a size of 1. 0 for what you walk through.
static func girth(kind: String) -> float:
	return {"oak": 0.36, "birch": 0.2, "apple": 0.22, "poplar": 0.28, "spruce": 0.28, "pine": 0.30, "willow": 0.46, "cypress": 0.24, "palm": 0.24, "olive": 0.40, "dead": 0.28, "beech": 0.44, "larch": 0.28, "alder": 0.24, "hawthorn": 0.20, "rowan": 0.16, "rock": 1.0, "stack": 1.4}.get(kind, 0.0)
