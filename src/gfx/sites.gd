class_name Sites extends RefCounted
## Bigger things made by hands or by time: camps, barrows, caves, ruins, quays and the ships that lie at them.
const CANVAS := Color(0.80, 0.75, 0.62)
const STONE := Color(0.54, 0.53, 0.49)
const TURF := Color(0.37, 0.45, 0.25)

static func _rock() -> StandardMaterial3D: return RegionalArt.material(RegionalArt.Surface.STONE)

const TENT_SIZE := Vector3(2.9, 2.2, 3.7) # the size the tent part is modelled at; others are stretched from it
const TENT_DARK := Color(0.10, 0.08, 0.07) # the door's dark inside

## A ridge tent on two poles, one flap tied back. `foot` gives the ground under a point in the mesh's space.
static func tent(b: MB, p: Vector3, yaw: float, size: Vector3, col: Color, foot: Callable) -> void:
	var bs := Basis(Vector3.UP, yaw)
	var hz := size.z * 0.5
	var hx := size.x * 0.5
	var put := func(q: Vector3) -> Vector3: # on the ground at the sides, above it along the ridge
		var w := p + bs * Vector3(q.x, 0, q.z)
		w.y = foot.call(w) + q.y
		return w
	var inside := p + Vector3.UP * size.y * 0.35
	var n := 4
	# the cloth is one part when the ground under its four corners is level enough for one height
	var ground := [put.call(Vector3(-hx, 0, -hz)), put.call(Vector3(hx, 0, -hz)), put.call(Vector3(-hx, 0, hz)), put.call(Vector3(hx, 0, hz))]
	var low := minf(minf(ground[0].y, ground[1].y), minf(ground[2].y, ground[3].y))
	var high := maxf(maxf(ground[0].y, ground[1].y), maxf(ground[2].y, ground[3].y))
	var cloth_done := high - low <= 0.2 and Parts.add(b, "tents", Transform3D(bs * Basis.from_scale(size / TENT_SIZE), Vector3(p.x, (low + high) * 0.5, p.z)), {"cloth": col, "tent_dark": TENT_DARK}, "tent")
	for i in n: # the cloth sags between its poles
		var z0 := -hz + size.z * i / n
		var z1 := -hz + size.z * (i + 1) / n
		var y0 := size.y - sin(PI * i / n) * 0.16
		var y1 := size.y - sin(PI * (i + 1) / n) * 0.16
		for s in [-1, 1]:
			var a: Vector3 = put.call(Vector3(0, y0, z0))
			var c: Vector3 = put.call(Vector3(0, y1, z1))
			var a1: Vector3 = put.call(Vector3(s * hx * 0.56, size.y * 0.40, z0))
			var c1: Vector3 = put.call(Vector3(s * hx * 0.56, size.y * 0.40, z1))
			var a2: Vector3 = put.call(Vector3(s * hx, 0.02, z0))
			var c2: Vector3 = put.call(Vector3(s * hx, 0.02, z1))
			var tint := col.darkened(0.045 * (i % 2))
			if not cloth_done:
				for t in [[a, c, a1], [c, c1, a1], [a1, c1, a2], [c1, c2, a2]]:
					b.tri(t[0], t[1], t[2], inside, tint)
					b.tri(t[0], t[1], t[2], (t[0] + t[1] + t[2]) / 3.0 + (((t[0] + t[1] + t[2]) / 3.0 - inside) * 2.0), tint.darkened(0.45))
	for s in [-1, 1]: # guy ropes, pegged out on the ground beside each end
		for z in [-hz, hz]:
			var rope_top: Vector3 = put.call(Vector3(s * hx * 0.56, size.y * 0.40, z))
			var peg: Vector3 = put.call(Vector3(s * (hx + 0.8), 0.05, z))
			Flora.limb(b, rope_top, peg, 0.012, 0.012, Color(0.62, 0.55, 0.42), 3)
			b.cyl(peg - Vector3.UP * 0.05, 0.03, 0.02, 0.22, Dressing.WOOD, 4)
	if not cloth_done:
		var back := [put.call(Vector3(-hx, 0.02, -hz)), put.call(Vector3(hx, 0.02, -hz)), put.call(Vector3(0, size.y, -hz))]
		b.tri(back[0], back[1], back[2], inside, col.darkened(0.08))
		var top: Vector3 = put.call(Vector3(0, size.y, hz))
		b.tri(put.call(Vector3(-hx, 0.02, hz)), put.call(Vector3(-hx * 0.28, 0.02, hz)), top, inside, col.darkened(0.03))
		b.tri(put.call(Vector3(hx, 0.02, hz)), put.call(Vector3(hx * 0.72, 0.02, hz + 0.45)), top, inside, col.darkened(0.03))
		b.tri(put.call(Vector3(-hx * 0.4, 0.03, hz - 0.12)), put.call(Vector3(hx * 0.8, 0.03, hz - 0.12)), top - bs * Vector3(0, 0.1, 0.12), inside, TENT_DARK)
	for z in [-hz, hz]: b.cyl(put.call(Vector3(0, -0.1, z)), 0.05, 0.04, size.y + 0.4, Dressing.WOOD, 5)

static func pavilion(b: MB, p: Vector3, col: Color, mark: Color) -> void: # the captain's own
	var n := 10
	var r := 2.7
	if not Parts.add(b, "tents", Transform3D(Basis.IDENTITY, p), {"cloth": col, "mark": mark, "canvas": CANVAS}, "pavilion"):
		for i in n:
			var a0 := TAU * i / n
			var a1 := TAU * (i + 1) / n
			var c := col if i % 2 == 0 else CANVAS
			var f0 := Vector3(cos(a0), 0, sin(a0))
			var f1 := Vector3(cos(a1), 0, sin(a1))
			var peak := p + Vector3.UP * 4.5
			b.tri(p + f0 * r * 1.12 + Vector3.UP * 2.15, p + f1 * r * 1.12 + Vector3.UP * 2.15, peak, p + Vector3.UP, c)
			b.tri(p + f0 * r * 1.12 + Vector3.UP * 2.15, p + f1 * r * 1.12 + Vector3.UP * 2.15, p + (f0 + f1) * 0.5 * r * 1.12 + Vector3.UP * 1.75, p + Vector3.UP, mark)
			if i == 2: continue # the way in
			for t in [[f0, f1, 0.0], [f1, f0, 1.0]]:
				var lo: float = -0.25 if t[2] == 0.0 else 2.15
				var hi: float = 2.15 if t[2] == 0.0 else -0.25
				b.tri(p + t[0] * r + Vector3.UP * lo, p + t[1] * r + Vector3.UP * lo, p + t[0] * r + Vector3.UP * hi, p + Vector3.UP, c.darkened(0.06))
	b.cyl(p, 0.08, 0.05, 5.6, Dressing.WOOD, 6)
	Dressing.flag(b, p + Vector3.UP * 5.6, Vector3(0.94, 0, 0.34), 1.3, 0.55, col, mark, true)

static func spears(b: MB, p: Vector3, yaw: float) -> void: # stacked, points together
	if Parts.add(b, "camp", Transform3D(Basis(Vector3.UP, -yaw), p), {"steel": Color(0.72, 0.74, 0.77)}, "spears"): return # the part turns the other way: its shafts are at yaw + i * TAU / 6 in the code
	for i in 6:
		var a := yaw + i * TAU / 6.0
		Flora.limb(b, p + Vector3(cos(a) * 0.55, 0, sin(a) * 0.55), p + Vector3(-cos(a) * 0.10, 2.3, -sin(a) * 0.10), 0.03, 0.022, Dressing.WOOD.lightened(0.1), 4)
		b.cyl(p + Vector3(-cos(a) * 0.10, 2.28, -sin(a) * 0.10), 0.05, 0.0, 0.26, Color(0.72, 0.74, 0.77), 4)

static func shields(b: MB, p: Vector3, yaw: float, col: Color, mark: Color) -> void: # on a rail
	var bs := Basis(Vector3.UP, yaw)
	if not Parts.add(b, "camp", Transform3D(bs, p), {}, "shield_rail"):
		for x in [-1.3, 1.3]: b.cyl(p + bs * Vector3(x, -0.1, 0), 0.05, 0.04, 1.2, Dressing.WOOD, 5)
		b.box(p + bs * Vector3(0, 1.0, 0), Vector3(2.8, 0.08, 0.08), Dressing.WOOD, Vector3(0, yaw, 0))
	for i in 4:
		var q := p + bs * Vector3(-0.98 + i * 0.65, 0.62, 0.12)
		var face := col if i % 2 == 0 else mark
		if not Parts.add(b, "camp", Transform3D(bs, q), {"cloth": face, "steel": Color(0.70, 0.71, 0.74)}, "shield"):
			b.cyl(q, 0.29, 0.27, 0.06, face, 9, Vector3(PI / 2 - 0.12, yaw, 0))
			b.ball(q + bs * Vector3(0, 0, 0.09), 0.07, Color(0.70, 0.71, 0.74), 1.0, 5)

static func fire(b: MB, p: Vector3, pot := false) -> void: # the hearth itself; Ambience gives it a flame
	if not Parts.add(b, "camp", Transform3D(Basis.IDENTITY, p), {"stone": STONE, "leather": Color(0.19, 0.13, 0.09)}, "fire"):
		for i in 9: b.ball(p + Vector3(cos(i * 0.7) * 0.62, 0.05, sin(i * 0.7) * 0.62), 0.15, STONE.darkened(0.1 * (i % 3)), 0.75, 5)
		b.cyl(p, 0.5, 0.42, 0.05, Color(0.11, 0.10, 0.09), 9)
		for i in 4: b.cyl(p + Vector3(cos(i * 1.6) * 0.36, 0.06, sin(i * 1.6) * 0.36), 0.065, 0.045, 0.62, Color(0.19, 0.13, 0.09), 5, Vector3(0.95, -i * 1.6 - PI / 2, 0))
	if not pot: return
	if not Parts.add(b, "camp", Transform3D(Basis.IDENTITY, p), {"iron": Color(0.17, 0.17, 0.18), "leather": Color(0.20, 0.12, 0.07)}, "fire_pot"):
		for i in 3: Flora.limb(b, p + Vector3(cos(i * 2.1), 0, sin(i * 2.1)) * 0.95, p + Vector3.UP * 1.75, 0.035, 0.025, Dressing.WOOD, 4)
		b.cyl(p + Vector3.UP * 0.95, 0.015, 0.015, 0.75, Color(0.2, 0.2, 0.2), 3)
		b.ball(p + Vector3.UP * 0.80, 0.29, Color(0.17, 0.17, 0.18), 0.85, 8)

## A whole camp. Returns the hearths, so that somebody can light them.
static func camp(b: MB, tents: int, col: Color, mark: Color, foot: Callable, seed_: int, rough := false) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	var on := func(q: Vector3) -> Vector3: return Vector3(q.x, foot.call(q), q.z)
	for i in tents:
		var a := i * TAU / tents
		var far := 12.0 if i % 2 or tents < 8 else 17.5
		var q: Vector3 = on.call(Vector3(cos(a), 0, sin(a)) * far)
		var c: Color = (Color(0.47, 0.38, 0.27) if rough else CANVAS).darkened(r.randf() * 0.14) if i % 3 != 0 or rough else col.lerp(CANVAS, 0.25)
		tent(b, q, atan2(-cos(a), -sin(a)) + r.randf_range(-0.2, 0.2), Vector3(2.9, 2.2, 3.7) * r.randf_range(0.92, 1.1), c, foot)
		if r.randf() < 0.45: Dressing.barrel(b, on.call(q + Vector3(cos(a + 0.9), 0, sin(a + 0.9)) * 2.9), 0.8)
		elif r.randf() < 0.4: spears(b, on.call(q + Vector3(cos(a + 1.0), 0, sin(a + 1.0)) * 3.0), a)
	if not rough:
		pavilion(b, on.call(Vector3(-4.6, 0, -5.2)), col, mark)
		shields(b, on.call(Vector3(5.8, 0, -4.4)), 2.4, col, mark)
		Dressing.cart(b, on.call(Vector3(8.2, 0, 5.4)), 1.1, 2)
		Dressing.sacks(b, on.call(Vector3(6.4, 0, 6.6)), 0.4)
	else:
		Dressing.crate(b, on.call(Vector3(3.6, 0, 3.2)), 0.6, 0.7)
		Dressing.crate(b, on.call(Vector3(4.4, 0, 2.6)), 0.1, 0.55, Color(0.75, 0.62, 0.24))
		Dressing.sacks(b, on.call(Vector3(-3.4, 0, 3.4)), 1.0)
	var hearths := [on.call(Vector3.ZERO)]
	if tents > 7: hearths.append_array([on.call(Vector3(9.0, 0, -1.5)), on.call(Vector3(-7.6, 0, 6.2))])
	for i in hearths.size():
		fire(b, hearths[i], i == 0)
		for k in 2: b.cyl(on.call(hearths[i] + Vector3(cos(k * 2.2 + 0.6), 0, sin(k * 2.2 + 0.6)) * 1.75) + Vector3.UP * 0.2, 0.21, 0.19, 1.6, Dressing.WOOD.darkened(0.1), 7, Vector3(0, -k * 2.2, PI / 2))
	return hearths

# ---------------------------------------------------------------- places with a door in them
static func barrow(b: MB, o: Vector3, foot: Callable, col: Color, r: RandomNumberGenerator) -> void: # its mouth faces +z
	var g := b.surface(Flora.material())
	var mid := o + Vector3(0, -1.6, -5.4)
	var rings := 7
	var n := 20
	var at := func(i: int, j: int) -> Vector3:
		var k := float(j) / rings
		var a := TAU * i / n
		return mid + Vector3(cos(a) * sin(k * PI / 2) * 8.4, cos(k * PI / 2) * 6.6 + sin((i % n) * 2.7 + j) * 0.10, sin(a) * sin(k * PI / 2) * 7.6)
	for j in rings: for i in n:
		var c := Flora.of(TURF.darkened(0.05 * ((i + j) % 3)).lerp(Color(0.46, 0.50, 0.27), 0.3 * (1.0 - float(j) / rings)), 1.0)
		var q := [at.call(i, j), at.call(i + 1, j), at.call(i, j + 1), at.call(i + 1, j + 1)]
		if j > 0: g.tri(q[0], q[1], q[2], mid - Vector3.UP * 4.0, c)
		g.tri(q[1], q[3], q[2], mid - Vector3.UP * 4.0, c)
	var rock := b.surface(_rock())
	for s in [-1, 1]:
		rock.box(o + Vector3(1.75 * s, 1.35, 2.3), Vector3(0.95, 3.5, 1.1), STONE, Vector3(0, 0, s * 0.04))
		for i in 3: rock.box(o + Vector3((2.9 + i * 1.25) * s, 1.0 - i * 0.3, 2.0 - i * 0.75), Vector3(1.35, 2.4 - i * 0.6, 0.7), STONE.darkened(0.06 * i), Vector3(0, s * 0.45, 0))
		b.box(o + Vector3(2.5 * s, 0.9, 4.6), Vector3(0.7, 2.6, 0.45), STONE.lightened(0.05), Vector3(0.05 * s, 0.3 * s, 0.09))
		b.box(o + Vector3(2.5 * s, 1.25, 4.85), Vector3(0.28, 0.55, 0.05), col, Vector3(0.05 * s, 0.3 * s, 0.09))
		b.surface(Dressing.pane()).box(o + Vector3(1.75 * s, 2.0, 2.9), Vector3(0.16, 0.26, 0.10), Color(0.90, 0.62, 0.30))
	rock.box(o + Vector3(0, 3.35, 2.3), Vector3(5.0, 0.85, 1.35), STONE.lightened(0.04), Vector3(0, 0, 0.025))
	b.box(o + Vector3(0, 1.4, 2.0), Vector3(2.7, 3.2, 0.3), Color(0.035, 0.035, 0.045))
	for i in 5: b.box(Vector3(o.x, foot.call(o + Vector3(0, 0, 3.4 + i * 1.3)) + 0.03, o.z + 3.4 + i * 1.3), Vector3(1.7, 0.14, 0.95), STONE.darkened(0.05 * (i % 2)), Vector3(0, r.randf_range(-0.15, 0.15), 0))
	b.box(mid + Vector3(0, 7.2, 0), Vector3(0.9, 3.0, 0.55), STONE, Vector3(0.05, 0.4, 0.07))

static func cave(b: MB, o: Vector3, foot: Callable, r: RandomNumberGenerator) -> void: # a mouth in a heap of crags, facing +z
	var g := b.surface(Flora.material())
	var rock := Flora.of(Color(0.36, 0.345, 0.32), 1.0)
	var lit := Flora.of(Color(0.56, 0.545, 0.50), 1.0)
	for q in [[-4.2, 0.9, -4.4, 4.6, 4.4], [4.4, 0.7, -4.6, 4.8, 3.9], [0.0, 2.6, -6.6, 5.6, 5.2], [-1.6, 4.4, -3.0, 3.6, 2.1], [2.2, 4.2, -3.2, 3.2, 1.9], [-6.8, -0.4, -1.2, 2.6, 2.0], [6.6, -0.4, -1.0, 2.4, 1.8], [0.4, 6.1, -5.8, 2.8, 2.4]]:
		Flora.clump(g, o + Vector3(q[0], q[1], q[2]), Vector3(q[3], q[4], q[3]) * r.randf_range(0.92, 1.08), rock, lit, r, true, 0.17)
	var n := 11 # the mouth
	for i in n:
		var a0 := PI * i / n
		var a1 := PI * (i + 1) / n
		var p0 := o + Vector3(cos(a0) * 2.2, sin(a0) * 3.4 - 0.2, 0.55)
		var p1 := o + Vector3(cos(a1) * 2.2, sin(a1) * 3.4 - 0.2, 0.55)
		b.tri(p0, p1, o + Vector3(0, 0.2, 0.45), o + Vector3(0, 1, -9), Color(0.03, 0.03, 0.04))
		Flora.clump(g, (p0 + p1) * 0.5 + Vector3(0, 0.1, 0.1), Vector3(0.72, 0.62, 0.95), rock, lit.darkened(0.05), r, false, 0.22)
	for i in 5: b.cyl(o + Vector3(-1.4 + i * 0.7, 2.75 - absf(i - 2) * 0.35, 0.75), 0.10, 0.0, 0.8 - 0.1 * (i % 2), Color(0.42, 0.40, 0.37), 5, Vector3(PI, 0, 0))
	for i in 9:
		var a := r.randf_range(0.2, PI - 0.2)
		var q := o + Vector3(cos(a) * r.randf_range(3.4, 8.0), 0, sin(a) * r.randf_range(2.4, 6.0) + 1.0)
		Flora.clump(g, Vector3(q.x, foot.call(q), q.z), Vector3.ONE * r.randf_range(0.25, 0.8), rock, lit, r, false, 0.2)
	b.box(o + Vector3(2.9, 1.0, 2.2), Vector3(0.12, 2.4, 0.12), Dressing.WOOD, Vector3(0, 0, 0.06))
	b.box(o + Vector3(2.85, 1.9, 2.28), Vector3(1.0, 0.5, 0.07), Dressing.WOOD.lightened(0.1), Vector3(0, -0.2, -0.08)) # somebody put up a warning
	b.box(o + Vector3(2.85, 1.9, 2.33), Vector3(0.62, 0.08, 0.03), Color(0.62, 0.15, 0.11), Vector3(0, -0.2, -0.08))

static func ruin(b: MB, o: Vector3, foot: Callable, r: RandomNumberGenerator) -> void: # a hall with its roof off, stairs going down in the middle
	var rock := b.surface(_rock())
	var n := 12
	var c := o + Vector3(0, 0, -3)
	for i in n:
		var a := i * TAU / n
		if i == 3: continue # the door, to +z
		var p := c + Vector3(cos(a), 0, sin(a)) * 9.0
		p.y = foot.call(p)
		var tall := r.randf_range(1.2, 7.0) if i % 3 else r.randf_range(4.5, 7.5)
		var turn := Vector3(0, -a + PI / 2, 0)
		rock.box(p + Vector3.UP * (tall * 0.5 - 0.5), Vector3(4.0, tall + 1.0, 0.95), Color("#96917f").darkened(r.randf() * 0.1), turn)
		var bs := Basis(Vector3.UP, turn.y)
		for k in 3: rock.box(p + bs * Vector3((k - 1) * 1.3, tall + 0.2, 0), Vector3(1.0, r.randf_range(0.3, 1.1), 0.85), STONE, turn)
		if i % 3 == 0: rock.cyl(p + Vector3(-cos(a), -0.4, -sin(a)) * 1.6, 0.55, 0.46, tall * 0.8 + 0.4, Color("#a49c87"), 9)
		if tall > 4.0: b.box(p + Vector3.UP * 2.6 - Vector3(cos(a), 0, sin(a)) * 0.02, Vector3(0.9, 1.9, 1.02), Color(0.13, 0.14, 0.15), turn)
		if r.randf() < 0.5: Dressing.ivy(b, p + Vector3(cos(a), 0, sin(a)) * 0.5, -a + PI / 2, 2.6, tall * 0.85, r)
	for i in 7:
		var a := r.randf() * TAU
		var q := c + Vector3(cos(a), 0, sin(a)) * r.randf_range(4.0, 7.4)
		q.y = foot.call(q)
		if i < 3: rock.cyl(q + Vector3.UP * 0.4, 0.46, 0.46, r.randf_range(1.2, 2.6), Color("#a49c87"), 9, Vector3(PI / 2, r.randf() * 3.0, 0))
		else: rock.box(q + Vector3.UP * 0.1, Vector3(1.0, 0.7, 0.8) * r.randf_range(0.5, 1.1), STONE, Vector3(r.randf(), r.randf() * 3.0, r.randf()))
	for s in [-1, 1]: rock.box(c + Vector3(s * 2.2, 0.3, 0), Vector3(0.5, 0.9, 4.8), STONE.lightened(0.05))
	rock.box(c + Vector3(0, 0.3, -2.4), Vector3(4.8, 0.9, 0.5), STONE.lightened(0.05))
	b.box(c + Vector3(0, 0.12, 0), Vector3(4.0, 0.14, 4.4), Color(0.03, 0.03, 0.04))
	for i in 3: b.box(c + Vector3(0, 0.22 - i * 0.02, 2.2 - i * 0.55), Vector3(3.9, 0.16, 0.5), STONE.darkened(0.14 * (i + 1)))

# ---------------------------------------------------------------- the waterside
static func ship(b: MB, p: Vector3, yaw: float, hull: Color, sail: Color, mark: Color) -> void: # a round-bellied trader, sail furled or drying
	var bs := Basis(Vector3.UP, yaw)
	if not Parts.add(b, "ships", Transform3D(bs, p), {"hull": hull}, "ship"): _ship_frame(b, p, yaw, hull)
	Dressing.hanging(b, p + bs * Vector3(-3.7, 9.5, -0.1), p + bs * Vector3(3.7, 9.5, -0.1), 4.4, sail, mark) # the sail is the house's own, so it stays in code
	Dressing.flag(b, p + bs * Vector3(0, 12.6, -0.4), Vector3(0.94, 0, 0.34), 1.6, 0.6, mark, sail, true)

static func _ship_frame(b: MB, p: Vector3, yaw: float, hull: Color) -> void: # the hull, deck, rails, mast and rigging, without the sail and flag
	var bs := Basis(Vector3.UP, yaw)
	var ribs := [[-7.6, 0.25, 3.6], [-6.2, 1.5, 2.8], [-3.6, 2.35, 2.15], [0.0, 2.6, 1.9], [3.4, 2.4, 2.1], [6.0, 1.9, 2.75], [7.2, 1.6, 3.4]]
	for i in ribs.size() - 1:
		var a: Array = ribs[i]
		var z: Array = ribs[i + 1]
		var mid := p + bs * Vector3(0, 1.0, (a[0] + z[0]) * 0.5)
		for s in [-1, 1]:
			var line := func(q: Array, k: int) -> Vector3: return p + bs * [Vector3(s * q[1], q[2], q[0]), Vector3(s * q[1] * 0.96, q[2] * 0.45, q[0] * 0.98), Vector3(s * q[1] * 0.35, -0.9, q[0] * 0.86)][k]
			for k in 2:
				var c := hull.lightened(0.08) if k == 0 else hull.darkened(0.12)
				b.tri(line.call(a, k), line.call(z, k), line.call(a, k + 1), mid, c)
				b.tri(line.call(z, k), line.call(z, k + 1), line.call(a, k + 1), mid, c)
			Flora.limb(b, line.call(a, 0), line.call(z, 0), 0.10, 0.10, hull.darkened(0.3), 4)
			b.tri(line.call(a, 0) - Vector3.UP * 0.7, line.call(z, 0) - Vector3.UP * 0.7, mid + Vector3.UP * 0.35, mid - Vector3.UP * 9.0, Dressing.WOOD.lightened(0.16))
			b.tri(line.call(a, 0), line.call(z, 0), line.call(a, 0) - Vector3.UP * 0.7, mid + bs * Vector3(s * 20.0, 0, 0), hull)
			b.tri(line.call(z, 0), line.call(z, 0) - Vector3.UP * 0.7, line.call(a, 0) - Vector3.UP * 0.7, mid + bs * Vector3(s * 20.0, 0, 0), hull)
	b.box(p + bs * Vector3(0, 3.0, 6.0), Vector3(3.3, 0.14, 2.6), Dressing.WOOD.lightened(0.14), Vector3(0, yaw, 0))
	b.box(p + bs * Vector3(0, 1.35, 0), Vector3(1.6, 0.16, 1.6), Color(0.20, 0.15, 0.11), Vector3(0, yaw, 0))
	b.cyl(p + bs * Vector3(0, 0.2, -0.4), 0.21, 0.12, 12.0, Dressing.WOOD.lightened(0.08), 7)
	b.cyl(p + bs * Vector3(0, 3.0, -7.0), 0.13, 0.07, 3.6, Dressing.WOOD, 6, Vector3(-1.05, yaw, 0))
	Flora.limb(b, p + bs * Vector3(-4.0, 9.6, -0.15), p + bs * Vector3(4.0, 9.6, -0.15), 0.10, 0.10, Dressing.WOOD, 5)
	b.cyl(p + bs * Vector3(0, 1.35, -0.4), 0.11, 0.05, 11.25, Dressing.WOOD, 6) # the mast, which the stays run to
	for s in [-1, 1]:
		for z in [-2.0, 1.4]: Flora.limb(b, p + bs * Vector3(s * 2.4, 2.1, z), p + bs * Vector3(0, 11.0, -0.4), 0.022, 0.018, Color(0.30, 0.25, 0.19), 3)
	Flora.limb(b, p + bs * Vector3(0, 3.9, -8.8), p + bs * Vector3(0, 12.0, -0.4), 0.022, 0.018, Color(0.30, 0.25, 0.19), 3)

## A pier running from the shore along +z, with all that stands about on one. long: how far out it goes.
static func quay(b: MB, o: Vector3, yaw: float, long: float, r: RandomNumberGenerator) -> void: # o: the shoreline, at sea level
	var bs := Basis(Vector3.UP, yaw)
	var turn := Vector3(0, yaw, 0)
	for i in int((long + 9.0) / 0.62):
		var z := -9.0 + i * 0.62
		b.box(o + bs * Vector3(r.randf_range(-0.05, 0.05), 1.25, z), Vector3(3.5, 0.13, 0.56), Dressing.WOOD.lightened(0.10 + r.randf() * 0.10), turn)
	for i in int((long + 6.0) / 3.4):
		for s in [-1, 1]: b.cyl(o + bs * Vector3(s * 1.65, -4.0, -5.0 + i * 3.4), 0.17, 0.15, 5.9 if i % 2 == 0 else 5.2, Dressing.WOOD.darkened(0.18), 6)
	for s in [-1, 1]: b.box(o + bs * Vector3(s * 1.5, 1.10, (long - 9.0) * 0.5), Vector3(0.18, 0.2, long + 9.0), Dressing.WOOD, turn)
	Dressing.barrel(b, o + bs * Vector3(1.15, 1.31, 3.0), 0.9)
	Dressing.barrel(b, o + bs * Vector3(1.10, 1.31, 3.8), 0.8)
	Dressing.crate(b, o + bs * Vector3(-1.05, 1.31, 9.5), yaw + 0.2, 0.7)
	Dressing.crate(b, o + bs * Vector3(-1.0, 1.31, 10.5), yaw - 0.1, 0.6, Color(0.60, 0.66, 0.70))
	Dressing.sacks(b, o + bs * Vector3(1.0, 1.27, 14.0), yaw)
	for z in [-3.0, long - 1.0]:
		b.cyl(o + bs * Vector3(-1.6, 1.2, z), 0.07, 0.06, 2.4, Dressing.WOOD, 5)
		preload("res://src/gfx/regional_building.gd").lantern(b, o + bs * Vector3(-1.6, 3.7, z), yaw)
	var c := o + bs * Vector3(1.2, 1.3, long - 5.0) # a crane
	if not Parts.add(b, "quay", Transform3D(bs, c), {}, "crane"): # the post, jib and hoist line; the same size whatever the pier
		b.cyl(c, 0.17, 0.14, 3.6, Dressing.WOOD, 6)
		Flora.limb(b, c + Vector3.UP * 1.6, c + bs * Vector3(2.9, 4.6, 0), 0.12, 0.08, Dressing.WOOD.lightened(0.08), 5)
		b.cyl(c + bs * Vector3(2.8, 1.7, 0), 0.015, 0.015, 2.8, Color(0.6, 0.55, 0.42), 3)
	Dressing.sacks(b, c + bs * Vector3(2.8, 1.0, 0), yaw) # the sacks differ by cargo, so they stay in code
	for i in 2: # nets drying on the shore
		var q := o + bs * Vector3(-5.5 - i * 3.4, 0, -7.0 - i)
		for s in [0.0, 2.8]: b.cyl(q + bs * Vector3(s, -0.8, 0), 0.05, 0.04, 3.0, Dressing.WOOD, 5)
		Dressing.hanging(b, q + bs * Vector3(0, 2.1, 0), q + bs * Vector3(2.8, 2.1, 0), 1.5, Color(0.42, 0.42, 0.36))

static func lighthouse(b: MB, p: Vector3, tall := 15.0) -> void:
	var rock := b.surface(_rock())
	rock.cyl(p - Vector3.UP * 3.0, 3.1, 1.9, tall + 3.0, Color("#b7b09c"), 12)
	b.cyl(p + Vector3.UP * tall * 0.44, 2.44 - 0.03, 2.27, tall * 0.13, Color(0.62, 0.24, 0.18), 12)
	rock.cyl(p + Vector3.UP * tall, 2.6, 2.6, 0.35, Color("#8d8575"), 12)
	for i in 10: b.box(p + Vector3(cos(i * TAU / 10) * 2.4, tall + 0.75, sin(i * TAU / 10) * 2.4), Vector3(0.08, 0.9, 0.08), Color(0.2, 0.18, 0.17))
	b.surface(Dressing.pane()).cyl(p + Vector3.UP * (tall + 0.35), 1.2, 1.2, 1.7, Color(0.94, 0.74, 0.40), 8)
	for i in 8: b.box(p + Vector3(cos(i * TAU / 8 + 0.4) * 1.26, tall + 1.2, sin(i * TAU / 8 + 0.4) * 1.26), Vector3(0.09, 1.7, 0.09), Color(0.2, 0.18, 0.17))
	b.cyl(p + Vector3.UP * (tall + 2.05), 1.8, 0.1, 1.5, Color(0.42, 0.20, 0.16), 10)
	b.box(p + Vector3(0, 1.1, 2.9), Vector3(1.2, 2.4, 0.3), Color(0.36, 0.24, 0.16), Vector3(-0.07, 0, 0))
	for y in [4.4, 9.4]: b.surface(Dressing.pane()).box(p + Vector3(0, y, 3.1 - y * 0.085), Vector3(0.5, 0.8, 0.2), Color("#585044"))

# ---------------------------------------------------------------- the fair
static func awning(b: MB, p: Vector3, yaw: float, w: float, d: float, col: Color) -> void: # striped, sloping to the front, with a scalloped edge
	if Parts.add(b, "siege", Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(w / 3.8, 1.0, d / 2.6)), p), {"cloth": col}, "awning"): return
	var bs := Basis(Vector3.UP, yaw)
	var n := 8
	for i in n:
		var c := col if i % 2 == 0 else Color(0.90, 0.86, 0.76)
		var x := (i - (n - 1) * 0.5) * w / n
		b.box(p + bs * Vector3(x, 2.62, 0), Vector3(w / n + 0.005, 0.045, d * 1.03), c, Vector3(0.20, yaw, 0))
		for k in 2: b.cyl(p + bs * Vector3(x + (k - 0.5) * w / n * 0.5, 2.40, d * 0.505), w / n * 0.27, w / n * 0.27, 0.03, c, 8, Vector3(PI / 2, yaw, 0))
	for sx in [-1, 1]:
		b.cyl(p + bs * Vector3(sx * w * 0.47, -0.4, d * 0.44), 0.05, 0.045, 2.95, Dressing.WOOD, 6)
		b.cyl(p + bs * Vector3(sx * w * 0.47, -0.4, -d * 0.44), 0.05, 0.045, 3.32, Dressing.WOOD, 6)

static func stall(b: MB, p: Vector3, yaw: float, col: Color, trade: String, r: RandomNumberGenerator) -> void: # customers come to +z
	var bs := Basis(Vector3.UP, yaw)
	var turn := Vector3(0, yaw, 0)
	awning(b, p, yaw, 3.8, 2.6, col)
	if not Parts.add(b, "stalls", Transform3D(bs, p), {"cloth": col}, "stall"): # the counter, the fringe and the posts
		b.box(p + bs * Vector3(0, 0.92, 0.35), Vector3(3.3, 0.08, 1.1), Dressing.WOOD.lightened(0.16), turn)
		for i in 11: b.box(p + bs * Vector3((i - 5) * 0.29, 0.44, 0.88 + 0.02 * (i % 2)), Vector3(0.30, 0.92, 0.03), col.darkened(0.16 + 0.06 * (i % 2)), turn)
		for s in [-1, 1]: b.box(p + bs * Vector3(s * 1.5, 0.44, 0.0), Vector3(0.09, 0.95, 0.09), Dressing.WOOD, turn)
	var top := func(x: float, z := 0.35) -> Vector3: return p + bs * Vector3(x, 0.96, z)
	match trade:
		"food":
			for i in 5:
				var c: Color = [Color(0.74, 0.18, 0.13), Color(0.86, 0.60, 0.20), Color(0.42, 0.58, 0.22), Color(0.80, 0.76, 0.62), Color(0.52, 0.22, 0.34)][i]
				var q: Vector3 = top.call(-1.3 + i * 0.65, 0.45)
				b.box(q + Vector3.UP * 0.08, Vector3(0.58, 0.16, 0.72), Dressing.WOOD.lightened(0.28), turn + Vector3(0.14, 0, 0))
				for k in 12: b.ball(q + bs * Vector3((k % 3 - 1) * 0.17, 0.20 - (k / 3 - 1.5) * 0.02, (k / 3 - 1.5) * 0.165), 0.092 + 0.012 * (k * 7 % 3), c.lightened(0.07 * (k * 5 % 3)), 0.9, 6)
			Wares.larder(b, p + bs * Vector3(-1.5, 2.25, -0.75), p + bs * Vector3(1.5, 2.25, -0.75), r)
			Dressing.sacks(b, p + bs * Vector3(2.3, 0, 0.2), yaw)
			Dressing.barrel(b, p + bs * Vector3(-2.3, 0, 0.1), 0.9, false)
		"pots":
			for i in 9: Wares.pot(b, top.call(-1.35 + (i % 5) * 0.62, 0.15 + (i / 5) * 0.5), [Color(0.66, 0.36, 0.22), Color(0.40, 0.46, 0.50), Color(0.76, 0.66, 0.46)][i % 3], 0.9 + 0.25 * (i * 5 % 3))
			for i in 4: Wares.pot(b, p + bs * Vector3(2.2 + 0.35 * (i % 2), 0, -0.4 + i * 0.42), Color(0.62, 0.34, 0.22).lightened(0.06 * i), 2.2)
			Dressing.crate(b, p + bs * Vector3(-2.3, 0, 0.0), yaw + 0.2, 0.7, Color(0.80, 0.72, 0.48))
		"smith":
			for i in 4: b.box(top.call(-1.2 + i * 0.42) + Vector3.UP * 0.02, Vector3(0.07, 0.025, 0.85), Color(0.74, 0.76, 0.79), turn + Vector3(0, 0.08 * (i - 1.5), 0)).box(top.call(-1.2 + i * 0.42, -0.02) + Vector3.UP * 0.02, Vector3(0.24, 0.04, 0.05), Color(0.70, 0.54, 0.27), turn)
			for i in 3: b.ball(top.call(0.55 + i * 0.4) + Vector3.UP * 0.12, 0.16, Color(0.62, 0.64, 0.68).darkened(0.08 * i), 0.95, 8)
			for i in 2: Wares.shield(b, p + bs * Vector3(-0.8 + i * 1.6, 1.75, -1.02), yaw, Wares.DYES[i], Wares.DYES[2])
			b.box(p + bs * Vector3(2.5, 0.3, 0.3), Vector3(0.5, 0.6, 0.5), Dressing.WOOD, turn).box(p + bs * Vector3(2.5, 0.72, 0.3), Vector3(0.72, 0.24, 0.28), Color(0.24, 0.24, 0.26), turn)
		"bows":
			for i in 3: # bows on a rack at the back
				var q := p + bs * Vector3(-0.9 + i * 0.9, 1.5, -1.0)
				for k in 4: Flora.limb(b, q + Vector3.UP * (k * 0.32 - 0.64) + bs * Vector3(0, 0, 0.16 * sin(k / 4.0 * PI)), q + Vector3.UP * ((k + 1) * 0.32 - 0.64) + bs * Vector3(0, 0, 0.16 * sin((k + 1) / 4.0 * PI)), 0.025, 0.025, Dressing.WOOD.lightened(0.1), 4)
			for j in 2:
				var q: Vector3 = top.call(-0.9 + j * 1.8)
				b.cyl(q, 0.14, 0.17, 0.4, Color(0.42, 0.28, 0.18), 8)
				for i in 7: b.cyl(q + Vector3(cos(i * 0.9) * 0.09, 0.2, sin(i * 0.9) * 0.09), 0.01, 0.01, 0.6, Dressing.WOOD.lightened(0.3), 3).box(q + Vector3(cos(i * 0.9) * 0.09, 0.74, sin(i * 0.9) * 0.09), Vector3(0.05, 0.14, 0.012), Wares.DYES[i % 5], Vector3(0, i, 0))
			target(b, p + bs * Vector3(3.2, 0, -0.4), yaw + 0.3)
		"clerk":
			for i in 3: Wares.books(b, top.call(-1.2 + i * 0.5, 0.1), yaw, r)
			for x in [-1, 1]: b.box(top.call(0.55 + x * 0.17, 0.4) + Vector3.UP * 0.03, Vector3(0.34, 0.05, 0.46), Color(0.90, 0.86, 0.74), turn + Vector3(0, 0, x * 0.1))
			for i in 4: b.cyl(top.call(1.2, 0.1 + i * 0.11), 0.03, 0.03, 0.34, Color(0.86, 0.80, 0.64), 6, Vector3(0, yaw, PI / 2))
			Wares.candle(b, top.call(0.1, 0.1))
			Dressing.hanging(b, p + bs * Vector3(-0.7, 2.3, -1.05), p + bs * Vector3(0.7, 2.3, -1.05), 1.2, col, Color(0.88, 0.76, 0.42))
		"weaver":
			Wares.rolls(b, top.call(-1.0, 0.75), yaw, 0.8, r)
			for i in 3: Wares.folded(b, top.call(0.0 + i * 0.5), yaw, r)
			for i in 4: Dressing.hanging(b, p + bs * Vector3(-1.6 + i * 0.8, 2.35, -1.05), p + bs * Vector3(-0.9 + i * 0.8, 2.35, -1.05), 1.3, Wares.DYES[i], Wares.DYES[(i + 2) % 5])
			var q := p + bs * Vector3(3.3, 0, 0.1) # the loom, with the banner on it
			for x in [-1, 1]: b.box(q + bs * Vector3(x * 0.85, 0.95, 0), Vector3(0.10, 1.95, 0.10), Dressing.WOOD, turn)
			for y in [0.5, 1.85]: b.cyl(q + bs * Vector3(-0.9, y, 0), 0.06, 0.06, 1.8, Dressing.WOOD.lightened(0.1), 7, Vector3(0, yaw, -PI / 2))
			b.box(q + Vector3.UP * 0.85, Vector3(1.45, 0.72, 0.03), col, turn).box(q + Vector3.UP * 0.85, Vector3(0.32, 0.72, 0.04), Color(0.88, 0.76, 0.42), turn)
			for i in 16: b.box(q + bs * Vector3((i - 7.5) * 0.093, 1.5, 0), Vector3(0.012, 0.7, 0.012), Color(0.88, 0.84, 0.74), turn)
		_:
			for i in 5: Wares.mug(b, top.call(-1.2 + i * 0.32))
			for i in 3: Wares.meal(b, top.call(0.5 + i * 0.4), i)
			for i in 2: Wares.keg(b, p + bs * Vector3(-0.8 + i * 1.0, 0, -0.75), yaw)
			Wares.table(b, p + bs * Vector3(3.6, 0, 0.8), r)

static func target(b: MB, p: Vector3, yaw: float) -> void:
	var bs := Basis(Vector3.UP, yaw)
	if not Parts.add(b, "camp", Transform3D(bs, p), {"straw": Color(0.78, 0.66, 0.36), "white": Color(0.90, 0.86, 0.76), "dye": Color(0.70, 0.22, 0.18), "brass": Color(0.90, 0.76, 0.30)}, "target"):
		for x in [-1, 1]: Flora.limb(b, p + bs * Vector3(x * 0.5, 0, 0.1), p + bs * Vector3(x * 0.12, 1.9, -0.08), 0.05, 0.04, Dressing.WOOD, 5)
		Flora.limb(b, p + bs * Vector3(0, 0, -0.9), p + bs * Vector3(0, 1.8, -0.1), 0.05, 0.04, Dressing.WOOD, 5)
		for i in 4: b.cyl(p + bs * Vector3(0, 1.15, 0.04 + i * 0.02), 0.62 - i * 0.16, 0.62 - i * 0.16, 0.14, [Color(0.78, 0.66, 0.36), Color(0.90, 0.86, 0.76), Color(0.70, 0.22, 0.18), Color(0.90, 0.76, 0.30)][i], 16, Vector3(PI / 2 - 0.12, yaw, 0))

static func bunting(b: MB, a: Vector3, z: Vector3, seed_ := 0) -> void:
	var n := maxi(int(a.distance_to(z) / 0.75), 4)
	var last := a
	for i in n:
		var k := (i + 1.0) / n
		var next := a.lerp(z, k) - Vector3.UP * sin(k * PI) * a.distance_to(z) * 0.07
		Flora.limb(b, last, next, 0.012, 0.012, Color(0.6, 0.53, 0.4), 3)
		var u := (next - last).normalized()
		var m := (last + next) * 0.5
		var c: Color = Wares.DYES[(i + seed_) % 5].lightened(0.08)
		var side := u.cross(Vector3.UP)
		for s in [-1, 1]: b.tri(m - u * 0.2, m + u * 0.2, m - Vector3.UP * 0.46, m + side * s, c)
		last = next

# ---------------------------------------------------------------- the war
static func palisade(b: MB, p: Vector3, yaw: float, wide: float, h: float, col: Color) -> void: # sharpened logs, side by side
	var bs := Basis(Vector3.UP, yaw)
	var n := int(wide / 0.62)
	for i in n:
		var x := (i - (n - 1) * 0.5) * wide / n
		var top := h + 0.13 * sin(i * 4.7 + p.x) - 0.1
		var c := col.darkened(0.07 * float((i * 5) % 4) / 2.0)
		var foot := p + bs * Vector3(x, -0.6, 0.02 * (i % 2))
		Flora.limb(b, foot, p + bs * Vector3(x, top, 0), 0.36, 0.33, c, 6)
		Flora.limb(b, p + bs * Vector3(x, top, 0), p + bs * Vector3(x, top + 0.62, 0), 0.33, 0.0, c.lightened(0.18), 6)
	for y in [0.3, 0.75]: for s in [-1, 1]: b.box(p + bs * Vector3(0, h * y, s * 0.34), Vector3(wide, 0.16, 0.12), col.darkened(0.25), Vector3(0, yaw, 0))

static func wheels(b: MB, p: Vector3, yaw: float, half: float, span: float, r := 0.55) -> void:
	var bs := Basis(Vector3.UP, yaw)
	for x in [-1, 1]: for z in [-1, 1]: Dressing.wheel(b, p + bs * Vector3(x * half, r, z * span), yaw, r)
	for z in [-1, 1]: b.cyl(p + bs * Vector3(-half, r, z * span), 0.08, 0.08, half * 2.0, Dressing.WOOD.darkened(0.2), 6, Vector3(0, yaw, -PI / 2))

static func belfry(b: MB, p: Vector3, yaw: float, h: float, col: Color) -> void: # a siege tower: hides over a frame, a bridge at the top
	var bs := Basis(Vector3.UP, yaw)
	var turn := Vector3(0, yaw, 0)
	wheels(b, p, yaw, 1.95, 1.3, 0.7)
	# the frame is parts: posts, hides and side hides stretch to the tower's height, the rest sit at their own height
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			if not Parts.add(b, "belfry", Transform3D(bs * Basis.from_scale(Vector3(1, h * 1.3, 1)), p + bs * Vector3(sx * 1.7, 0, sz * 1.5)), {"wood": Dressing.WOOD}, "post"):
				b.box(p + bs * Vector3(sx * 1.7, h * 0.62, sz * 1.5), Vector3(0.28, h * 1.3, 0.28), Dressing.WOOD.darkened(0.12), turn)
	for y in 4:
		var fy := Vector3.UP * (0.8 + y * (h - 0.6) / 3.0)
		if not Parts.add(b, "belfry", Transform3D(bs, p + fy), {"wood": Dressing.WOOD}, "floor"):
			b.box(p + fy, Vector3(3.5, 0.16, 3.1), Dressing.WOOD.lightened(0.08), turn)
	for row in 4:
		for i in 4: # wet hides, overlapping, against fire
			var y := 1.2 + row * h * 0.27
			var at := p + bs * Vector3((i - 1.5) * 0.92, y, 1.68 + 0.05 * ((i + row) % 2))
			var tilt := turn + Vector3(-0.05, 0, 0.04 * ((i + row) % 3 - 1))
			var shade := Color(0.42, 0.31, 0.22).darkened(0.08 * ((i * 3 + row) % 4))
			if not Parts.add(b, "belfry", Transform3D(Basis.from_euler(tilt) * Basis.from_scale(Vector3(1, h * 0.33, 1)), at), {"hide": shade}, "hide"):
				b.box(at, Vector3(1.0, h * 0.33, 0.06), shade, tilt)
			if i < 3:
				for s in [-1, 1]:
					var side := p + bs * Vector3(s * 1.86, y, (i - 1) * 1.02)
					var side_shade := Color(0.44, 0.33, 0.23).darkened(0.08 * ((i + row * 2) % 4))
					if not Parts.add(b, "belfry", Transform3D(bs * Basis.from_scale(Vector3(1, h * 0.33, 1)), side), {"hide": side_shade}, "hide_side"):
						b.box(side, Vector3(0.06, h * 0.33, 1.1), side_shade, turn)
	var roof := p + bs * Vector3(0, h + 0.55, -2.3)
	var roof_turn := turn + Vector3(0.12, 0, 0)
	if not Parts.add(b, "belfry", Transform3D(Basis.from_euler(roof_turn), roof), {"wood": Dressing.WOOD}, "roof"):
		b.box(roof, Vector3(2.2, 0.12, 1.9), Dressing.WOOD.lightened(0.1), roof_turn)
	for i in 9:
		var rung := p + bs * Vector3(0.9, 0.9 + i * h * 0.105, 1.35)
		if not Parts.add(b, "belfry", Transform3D(Basis.from_euler(turn), rung), {"wood": Dressing.WOOD}, "rung"):
			b.box(rung, Vector3(0.8, 0.07, 0.08), Dressing.WOOD.lightened(0.15), turn)
	b.cyl(p + bs * Vector3(1.6, h * 1.2, 1.4), 0.05, 0.04, 2.6, Dressing.WOOD, 5)
	Dressing.flag(b, p + bs * Vector3(1.6, h * 1.2 + 2.5, 1.4), Vector3(0.94, 0, 0.34), 1.7, 0.8, col, Color(0.90, 0.85, 0.70), true)

static func mantlet(b: MB, p: Vector3, yaw: float) -> void: # a screen of planks to shoot from behind; +z is where the arrows come from
	if Parts.add(b, "siege", Transform3D(Basis(Vector3.UP, yaw), p), {}, "mantlet"): return
	var bs := Basis(Vector3.UP, yaw)
	for i in 5: b.box(p + bs * Vector3((i - 2) * 0.42, 0.95, 0), Vector3(0.40, 1.9 + 0.12 * (i % 2), 0.10), Dressing.WOOD.darkened(0.07 * (i % 3)), Vector3(-0.22, yaw, 0))
	for y in [0.5, 1.4]: b.box(p + bs * Vector3(0, y, -0.1), Vector3(2.1, 0.13, 0.09), Dressing.WOOD.darkened(0.25), Vector3(-0.22, yaw, 0))
	for s in [-1, 1]: Models._rod(b, p + bs * Vector3(s * 0.8, 1.5, -0.2), p + bs * Vector3(s * 0.8, 0, -1.15), 0.05, 0.05, Dressing.WOOD.darkened(0.2), 4)
	for q in [[-0.5, 1.2, 0.5], [0.3, 0.8, 0.45], [0.7, 1.5, 0.4]]: Models._rod(b, p + bs * Vector3(q[0], q[1], 0.0), p + bs * Vector3(q[0] + 0.05, q[1] + 0.16, q[2]), 0.014, 0.014, Color(0.80, 0.74, 0.60), 3) # what has been sent back

static func gabion(b: MB, p: Vector3, s := 1.0) -> void: # a basket of earth
	if Parts.add(b, "camp", Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * s), p), {"cord": Color("#7d6442"), "bark": Color("#594632")}, "gabion"): return
	b.cyl(p, 0.42 * s, 0.50 * s, 1.0 * s, Color("#7d6442"), 8)
	for y in [0.15, 0.5, 0.85]: b.cyl(p + Vector3.UP * y * s, 0.47 * s, 0.49 * s, 0.10 * s, Color("#96794f"), 8)
	b.ball(p + Vector3.UP * 0.98 * s, 0.44 * s, Color("#594632"), 0.5, 6)

static func stakes(b: MB, a: Vector3, z: Vector3, lean: Vector3) -> void:
	var many := maxi(int(a.distance_to(z) / 0.7), 2)
	for i in many:
		var p := a.lerp(z, float(i) / (many - 1))
		Models._rod(b, p + Vector3.DOWN * 0.2, p + lean * 0.95 + Vector3.UP * (1.15 + 0.15 * (i % 3)), 0.07, 0.015, Dressing.WOOD.darkened(0.06 * (i % 3)), 5)

static func ram(b: MB, p: Vector3, yaw: float) -> void: # its head towards -z
	if Parts.add(b, "siege", Transform3D(Basis(Vector3.UP, yaw), p), {}, "ram"): return
	var bs := Basis(Vector3.UP, yaw)
	var turn := Vector3(0, yaw, 0)
	wheels(b, p, yaw, 1.55, 2.1, 0.55)
	for x in [-1, 1]:
		b.box(p + bs * Vector3(x * 1.35, 0.7, 0), Vector3(0.24, 0.24, 6.2), Dressing.WOOD.darkened(0.1), turn)
		for z in [-2.6, 0.0, 2.6]: Flora.limb(b, p + bs * Vector3(x * 1.35, 0.7, z), p + bs * Vector3(0, 3.0, z), 0.11, 0.09, Dressing.WOOD, 5)
		for i in 7: for k in 2: b.box(p + bs * Vector3(x * (0.42 + k * 0.72), 2.62 - k * 1.02, (i - 3) * 0.92), Vector3(0.07, 1.32, 1.02), Color(0.43, 0.32, 0.22).darkened(0.07 * ((i * 2 + k) % 4)), Basis(Vector3.UP, yaw).rotated(bs * Vector3.BACK, x * 0.61).get_euler())
	b.cyl(p + bs * Vector3(0, 1.25, 3.2), 0.36, 0.40, 6.6, Color(0.38, 0.27, 0.18), 10, Vector3(-PI / 2, yaw, 0))
	b.cyl(p + bs * Vector3(0, 1.25, -3.3), 0.44, 0.30, 0.7, Color(0.36, 0.36, 0.39), 10, Vector3(-PI / 2, yaw, 0))
	for z in [-2.0, 0.0, 2.0]: b.cyl(p + bs * Vector3(0, 1.6, z), 0.025, 0.025, 1.35, Color(0.63, 0.55, 0.40), 4)

static func thrower(b: MB, p: Vector3, yaw: float) -> void: # a counterweight engine; it throws towards -z
	if Parts.add(b, "siege", Transform3D(Basis(Vector3.UP, yaw), p), {}, "thrower"): return
	var bs := Basis(Vector3.UP, yaw)
	var turn := Vector3(0, yaw, 0)
	for x in [-1, 1]:
		b.box(p + bs * Vector3(x * 1.2, 0.22, 0), Vector3(0.36, 0.36, 6.4), Dressing.WOOD.darkened(0.08), turn)
		for z in [-1.7, 1.7]: Flora.limb(b, p + bs * Vector3(x * 1.2, 0.3, z), p + bs * Vector3(x * 1.0, 4.3, 0), 0.17, 0.13, Dressing.WOOD, 6)
		b.box(p + bs * Vector3(x * 1.2, 1.5, 0), Vector3(0.14, 0.14, 2.5), Dressing.WOOD.lightened(0.06), turn)
	for z in [-2.9, 0.0, 2.9]: b.box(p + bs * Vector3(0, 0.26, z), Vector3(2.8, 0.26, 0.32), Dressing.WOOD, turn)
	b.cyl(p + bs * Vector3(-1.2, 4.25, 0), 0.13, 0.13, 2.4, Color(0.30, 0.30, 0.32), 8, Vector3(0, yaw, -PI / 2))
	var tip := p + bs * Vector3(0, 0.9, 5.6)
	var heel := p + bs * Vector3(0, 5.6, -1.9)
	Flora.limb(b, heel, tip, 0.22, 0.10, Dressing.WOOD.lightened(0.08), 7)
	b.box(heel - Vector3.UP * 1.0, Vector3(1.5, 1.3, 1.2), Color(0.40, 0.29, 0.19), turn)
	for i in 6: b.ball(heel + bs * Vector3((i % 3 - 1) * 0.42, -0.30, (i / 3) * 0.5 - 0.25), 0.27, STONE.darkened(0.05 * i), 0.8, 6)
	for x in [-1, 1]: Flora.limb(b, heel, heel + bs * Vector3(x * 0.65, -0.45, 0), 0.05, 0.05, Color(0.3, 0.3, 0.32), 4)
	Flora.limb(b, tip, p + bs * Vector3(0, 0.35, 2.6), 0.03, 0.03, Color(0.63, 0.55, 0.40), 4)
	b.ball(p + bs * Vector3(0, 0.45, 2.4), 0.36, STONE, 0.95, 7)
	for i in 6: b.ball(p + bs * Vector3(2.6 + (i % 3) * 0.6, 0.26 + (0.45 if i > 4 else 0.0), 1.6 + (i / 3) * 0.6), 0.34, STONE.darkened(0.07 * (i % 3)), 0.9, 7)
