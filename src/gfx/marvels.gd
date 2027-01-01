class_name Marvels extends RefCounted
## The few things in the world that nobody can explain, and the smaller holy and unholy places.
const ROCK := Color(0.39, 0.38, 0.35)
const LIT := Color(0.62, 0.60, 0.54)

static func _moss(k := 0.0) -> Color: return Flora.of(Color(0.27, 0.36, 0.16).lightened(k), Flora.NEEDLE)

static func tree(b: MB, o: Vector3, foot: Callable, r: RandomNumberGenerator) -> void: # thirty metres to the lowest leaf
	var bark := Color(0.36, 0.28, 0.21)
	var g := b.surface(Flora.material())
	var at := o - Vector3.UP * 1.0
	var line := []
	for i in 7:
		var k := (i + 1) / 7.0
		var next := o + Vector3(sin(k * 4.0) * 1.3, 29.0 * k, cos(k * 3.0) * 1.1 - 1.1)
		Flora.limb(b, at.lerp(next, -0.07), next, lerpf(4.3, 1.9, sqrt(i / 7.0)), lerpf(4.3, 1.9, sqrt(k)), bark.darkened(0.03 * (i % 2)), 13)
		at = next
		line.append(next)
	for i in 11: # roots that have pushed up the ground
		var a := i * TAU / 11.0 + r.randf_range(-0.15, 0.15)
		var d := Vector3(cos(a), 0, sin(a))
		var far := r.randf_range(8.0, 13.0)
		var from := o + d * 2.6 + Vector3.UP * r.randf_range(2.2, 4.2)
		for k in 4:
			var u := (k + 1) / 4.0
			var q := o + d.rotated(Vector3.UP, sin(u * 3.0 + i) * 0.22) * lerpf(2.6, far, u)
			q.y = foot.call(q) + (0.9 - u * 1.5) + 0.3 * sin(u * 7.0)
			Flora.limb(b, from, q, 1.15 * (1.05 - k * 0.24), 1.15 * (1.05 - u * 0.96), bark.darkened(0.05 * (k % 2)), 7)
			from = q
		if i % 3 == 0: for m in 3: Flora.mushroom(b, o + d * (3.2 + m * 0.5) + Vector3.UP * 0.2 + d.cross(Vector3.UP) * 1.6, 0.6 + m * 0.25, Color(0.72, 0.34, 0.24))
	var low := Flora.of(Color(0.13, 0.25, 0.11), Flora.LEAF)
	var high := Flora.of(Color(0.42, 0.54, 0.22), Flora.LEAF)
	for i in 11: # boughs
		var a := i * 2.4
		var d := Vector3(cos(a), 0, sin(a))
		var from: Vector3 = line[3 + i % 4]
		var out := r.randf_range(10.0, 17.0) * (1.0 if i % 4 < 2 else 0.75)
		var to := from + d * out + Vector3.UP * r.randf_range(5.0, 12.0)
		var elbow := from.lerp(to, 0.5) + Vector3.UP * 1.5
		Flora.limb(b, from, elbow, 1.15, 0.75, bark, 7)
		Flora.limb(b, elbow, to, 0.75, 0.30, bark, 6)
		Flora.clump(g, to, Vector3(7.5, 4.6, 7.5) * r.randf_range(0.8, 1.15), low, high, r, true, 0.16)
		Flora.clump(g, elbow + d.cross(Vector3.UP) * 3.0 + Vector3.UP * 3.2, Vector3(5.0, 3.0, 5.0) * r.randf_range(0.8, 1.1), low, high, r, true, 0.18)
		for k in 5: Flora.clump(g, to + Vector3(r.randf_range(-7, 7), r.randf_range(-2.5, 3.5), r.randf_range(-7, 7)), Vector3(3.0, 1.9, 3.0) * r.randf_range(0.7, 1.2), low, high.lightened(0.04), r, true, 0.2)
		for k in 3: # what hangs from it
			var q := elbow.lerp(to, k / 3.0 + 0.1)
			var drop := r.randf_range(4.0, 11.0)
			Flora.limb(b, q, q - Vector3.UP * drop, 0.05, 0.03, Color(0.30, 0.38, 0.20), 3)
			if k == 1: b.surface(Dressing.pane()).ball(q - Vector3.UP * (drop + 0.35), 0.38, Color(0.92, 0.80, 0.46), 1.2, 7)
	for i in 5: Flora.clump(g, line[6] + Vector3(cos(i * 1.3) * 4.5, 5.0 + i * 1.3, sin(i * 1.3) * 4.5), Vector3(7.5, 5.0, 7.5), low, high.lightened(0.05), r, true, 0.15)
	for i in 26: # ribbons that people have tied on
		var a := i * 0.61
		var q := o + Vector3(cos(a), 0, sin(a)) * 3.95 + Vector3.UP * (1.7 + 0.5 * sin(i * 2.0))
		b.box(q, Vector3(0.12, r.randf_range(0.5, 1.1), 0.05), Color.from_hsv(fmod(i * 0.23, 1.0), 0.55, 0.80), Vector3(0, -a + PI / 2, 0))

static func arch(b: MB, o: Vector3, r: RandomNumberGenerator) -> void: # a hill that fell away from under itself
	var g := b.surface(Flora.material())
	for i in 19:
		var a := PI * i / 18.0
		var thick := 3.5 + 1.7 * absf(cos(a)) + r.randf_range(-0.3, 0.5)
		var p := o + Vector3(cos(a) * 19.0, sin(a) * 24.0 - 0.8, sin(i * 1.7) * 0.8)
		Flora.clump(b, p, Vector3(thick, thick * 0.96, thick * 0.85), ROCK, LIT.darkened(0.04 * (i % 3)), r, true, 0.13)
		if sin(a) > 0.55: Flora.clump(g, p + Vector3.UP * thick * 0.74, Vector3(thick * 0.95, 0.9, thick * 0.72), _moss(), _moss(0.14), r, true, 0.18)
		if sin(a) > 0.5 and i % 2 == 0: for k in 3: # ivy that has nothing to climb down to
			var q := p + Vector3(r.randf_range(-2, 2), -thick * 0.7, r.randf_range(-2, 2))
			for m in 6: Flora.clump(g, q - Vector3.UP * m * 0.9, Vector3(0.34, 0.5, 0.34) * (1.1 - m * 0.13), _moss(), _moss(0.12), r, false, 0.25)
	for s in [-1, 1]: for i in 6:
		var q := o + Vector3(s * 19.0 + r.randf_range(-6, 6), 0.2, r.randf_range(-6, 6))
		Flora.clump(b, q, Vector3.ONE * r.randf_range(0.7, 2.0), ROCK, LIT, r, true, 0.18)

static func _chain(m: MB, pts: Array, r0: float, r1: float, col: Color, sides := 6) -> void:
	for i in pts.size() - 1: Flora.limb(m, pts[i], pts[i + 1], lerpf(r0, r1, float(i) / (pts.size() - 1)), lerpf(r0, r1, float(i + 1) / (pts.size() - 1)), col.darkened(0.03 * (i % 2)), sides)

static func vertebra(b: MB, p: Vector3, bone: Color) -> void: # one of the back's, and the spine that stands on it
	if Parts.add(b, "holy", Transform3D(Basis.IDENTITY, p), {"bone": bone}, "vertebra"): return
	b.ball(p, 1.05, bone, 0.85, 8)
	b.box(p + Vector3.UP * 1.25, Vector3(0.36, 1.9, 0.9), bone.darkened(0.05), Vector3(-0.35, 0, 0))

static func great_skull(b: MB, h: Vector3, bone: Color, r: RandomNumberGenerator) -> void: # its nose towards +z, its jaw on the ground at h
	if Parts.add(b, "holy", Transform3D(Basis.IDENTITY, h), {"bone": bone, "ink": Color(0.07, 0.06, 0.06)}, "great_skull"):
		b = MB.new() # still drawn, into nothing, so that the dice fall as they did
	Flora.clump(b, h + Vector3(0, 3.4, 0), Vector3(3.6, 3.1, 4.0), bone.darkened(0.12), bone, r, true, 0.05)
	Flora.clump(b, h + Vector3(0, 2.3, 5.0), Vector3(2.3, 1.7, 4.0), bone.darkened(0.12), bone, r, true, 0.05)
	for s in [-1, 1]:
		b.ball(h + Vector3(s * 2.75, 3.6, 2.2), 1.05, Color(0.07, 0.06, 0.06), 1.1, 9)
		b.ball(h + Vector3(s * 0.8, 3.1, 8.5), 0.42, Color(0.07, 0.06, 0.06), 1.0, 6)
		_chain(b, [h + Vector3(s * 2.9, 5.0, -1.6), h + Vector3(s * 5.4, 6.6, -3.4), h + Vector3(s * 7.0, 9.4, -3.6), h + Vector3(s * 6.7, 12.2, -1.8)], 0.85, 0.05, bone.darkened(0.2), 7)
		for i in 7: b.cyl(h + Vector3(s * (2.0 - i * 0.08), 1.5, 2.6 + i * 0.95), 0.24, 0.0, 1.1 + 0.8 * (1.0 if i == 5 else 0.0), bone.lightened(0.08), 5, Vector3(PI, 0, 0))
		_chain(b, [h + Vector3(s * 2.5, 1.5, -0.6), h + Vector3(s * 2.1, 0.2, 4.0), h + Vector3(s * 0.6, 0.1, 8.0)], 0.6, 0.35, bone.darkened(0.08))

static func bones(b: MB, o: Vector3, foot: Callable, r: RandomNumberGenerator) -> void: # it lay down here before there were roads
	var bone := Color(0.80, 0.76, 0.66)
	var g := b.surface(Flora.material())
	for i in 21: # the back, high in the middle, down into the ground behind
		var z := -34.0 + i * 2.8
		var y := 11.8 * sin(clampf((z + 38.0) / 66.0, 0.0, 1.0) * PI) + 0.4
		var p := o + Vector3(sin(i * 0.22) * 1.2, y, z)
		vertebra(b, p, bone)
		if i < 5 or i > 17: continue
		var size := sin((i - 4) / 14.0 * PI) * 0.45 + 0.6
		for s in [-1, 1]:
			if (i * 5 + s) % 11 == 0: continue # one has fallen
			var pts := []
			for k in 8:
				var a := k / 7.0 * 2.75
				pts.append(p + Vector3(s * sin(a) * 7.6 * size, -(1.0 - cos(a)) * y * 0.52, -k * 0.16))
			_chain(b, pts, 0.52, 0.16, bone.darkened(r.randf() * 0.07))
	var h := o + Vector3(1.0, 0, 27.5) # the skull, jaw on the ground
	h.y = foot.call(h)
	great_skull(b, h, bone, r)
	for i in 16:
		var q := o + Vector3(r.randf_range(-9, 9), 0, r.randf_range(-26, 20))
		q.y = foot.call(q)
		Flora.clump(g, q, Vector3(1.3, 0.35, 1.0) * r.randf_range(0.5, 1.2), _moss(), _moss(0.16), r, false, 0.25)

static func stones(b: MB, o: Vector3, foot: Callable, col: Color, r: RandomNumberGenerator) -> void: # taller than anybody could have raised
	var g := b.surface(Flora.material())
	var lit := b.surface(Dressing.pane())
	for i in 9:
		var a := i * TAU / 9.0
		var p := o + Vector3(cos(a), 0, sin(a)) * 15.0
		p.y = foot.call(p)
		var h := 9.0 + float((i * 4) % 9) * 1.5
		var yaw := -a + PI / 2
		if i == 4: # this one lies where it fell
			var d := Vector3(cos(a), 0, sin(a))
			for k in 4: Flora.clump(b, p + d * k * 3.4 + Vector3.UP * 0.7, Vector3(2.5, 1.3, 1.8), ROCK, LIT, r, true, 0.12)
			continue
		var lean := Vector3(r.randf_range(-0.05, 0.05), 0, r.randf_range(-0.05, 0.05)) * h
		var pts := []
		for k in 6: pts.append([p + lean * (k / 5.0) + Vector3.UP * (h * k / 5.0 - 0.8), 1.95 - k * 0.13 - (0.45 if k == 5 else 0.0)])
		var bs := Basis(Vector3.UP, yaw)
		for k in 5: # flat-sided, a little rough
			var lo: Array = pts[k]
			var hi: Array = pts[k + 1]
			var ring := func(q: Array) -> Array: return [Vector3(-1, 0, -0.62), Vector3(1, 0, -0.62), Vector3(1.06, 0, 0.5), Vector3(-0.94, 0, 0.62)].map(func(v): return q[0] + bs * (v * q[1]))
			var l: Array = ring.call(lo)
			var u: Array = ring.call(hi)
			for m in 4:
				var c := ROCK.lerp(LIT, 0.35 + 0.12 * k + 0.07 * (m % 2))
				b.tri(l[m], l[(m + 1) % 4], u[m], lo[0], c)
				b.tri(l[(m + 1) % 4], u[(m + 1) % 4], u[m], lo[0], c.darkened(0.04))
			if k == 4:
				b.tri(u[0], u[1], u[2], lo[0], LIT)
				b.tri(u[0], u[2], u[3], lo[0], LIT)
		for k in 5: # and written on, on the side that faces in
			var q := p + lean * (0.18 + k * 0.1) + Vector3.UP * (2.0 + k * 1.25) - Vector3(cos(a), 0, sin(a)) * 1.24
			var turn := Vector3(0, yaw, (k * 1.3 + i) * 0.8)
			lit.box(q, Vector3(0.95, 0.10, 0.34), col.lerp(Color.WHITE, 0.3), turn)
			if k % 2: lit.box(q, Vector3(0.10, 0.80, 0.34), col.lerp(Color.WHITE, 0.3), turn)
		Flora.clump(g, p + Vector3.UP * 0.1, Vector3(2.5, 0.7, 2.0), _moss(), _moss(0.12), r, true, 0.2)
	Flora.clump(b, o + Vector3.UP * 0.4, Vector3(2.6, 0.75, 1.5), ROCK, LIT, r, true, 0.07)
	for i in 8: Deeps.candles(b, o + Vector3(cos(i) * 1.5, 1.0, sin(i) * 0.7), r, 1)

static func lair(b: MB, o: Vector3, foot: Callable, r: RandomNumberGenerator) -> void: # a troll's idea of a house
	for i in 11:
		if i in [2, 3]: continue # the way in, to +z
		var a := i * TAU / 11.0
		var p := o + Vector3(cos(a), 0, sin(a)) * 11.5
		p.y = foot.call(p)
		var s := r.randf_range(1.3, 2.9)
		Flora.clump(b, p + Vector3.UP * s * 0.4, Vector3(s * 1.1, s * 1.15, s), ROCK.darkened(0.12), LIT.darkened(0.08), r, true, 0.17)
	for s in [-1, 1]: # two boulders and a lintel at the back, hides hung across
		Flora.clump(b, o + Vector3(s * 3.6, 1.9, -9.0), Vector3(1.7, 3.0, 1.7), ROCK.darkened(0.12), LIT.darkened(0.08), r, true, 0.13)
		var t := o + Vector3(s * 2.9, 0, 9.6) # skulls on poles, for the neighbours
		t.y = foot.call(t)
		b.cyl(t - Vector3.UP * 0.2, 0.07, 0.05, 2.9, Dressing.WOOD, 5)
		Deeps.skull(b, t + Vector3.UP * 2.6, 0.2 * s, 1.7)
		b.box(t + Vector3.UP * 2.1, Vector3(0.9, 0.06, 0.06), Dressing.WOOD, Vector3(0, 0, 0.2 * s))
	Flora.clump(b, o + Vector3(0, 5.0, -9.2), Vector3(5.2, 0.9, 2.3), ROCK.darkened(0.05), LIT, r, true, 0.12)
	b.box(o + Vector3(0, 2.2, -9.4), Vector3(4.6, 4.6, 0.2), Color(0.04, 0.035, 0.03))
	Dressing.hanging(b, o + Vector3(-2.0, 4.3, -8.6), o + Vector3(-0.2, 4.3, -8.6), 2.6, Color(0.42, 0.30, 0.20))
	Dressing.hanging(b, o + Vector3(0.6, 4.3, -8.7), o + Vector3(2.2, 4.3, -8.7), 1.9, Color(0.33, 0.27, 0.21))
	Sites.fire(b, o + Vector3(-1.5, 0, 0.5), true)
	for i in 7:
		var q := o + Vector3(r.randf_range(-7, 7), 0, r.randf_range(-6, 7))
		q.y = foot.call(q)
		Deeps.bones(b, q, r, 4)
	for i in 5: # what is left of a cow
		var q := o + Vector3(5.0, 0, 3.0 + i * 0.45)
		q.y = foot.call(q)
		for s in [-1, 1]: Flora.limb(b, q + Vector3(0, 1.0, 0), q + Vector3(s * 0.6, 0.5, 0), 0.05, 0.04, Deeps.BONE, 4)
		for s in [-1, 1]: Flora.limb(b, q + Vector3(s * 0.6, 0.5, 0), q + Vector3(s * 0.35, 0, 0), 0.04, 0.02, Deeps.BONE, 4)
	b.cyl(o + Vector3(-5.0, 0.0, -4.0), 1.7, 1.7, 0.10, Color(0.40, 0.33, 0.20), 9) # its bed

static func figure(b: MB, o: Vector3, pale: Color) -> void: # o is the ground under the shrine: it stands on the steps, 0.46 above
	if Parts.add(b, "holy", Transform3D(Basis.IDENTITY, o), {"stone": pale, "ink": Color(0.10, 0.09, 0.09)}, "figure"): return
	b.cyl(o + Vector3.UP * 0.46, 0.62, 0.40, 1.5, pale, 10).cyl(o + Vector3.UP * 1.96, 0.50, 0.22, 0.34, pale, 10) # somebody robed, arms raised
	b.ball(o + Vector3.UP * 2.42, 0.24, pale.darkened(0.05), 1.2, 8)
	b.box(o + Vector3(0, 2.40, 0.17), Vector3(0.24, 0.26, 0.12), Color(0.10, 0.09, 0.09))
	for s in [-1, 1]: Flora.limb(b, o + Vector3(s * 0.40, 2.12, 0), o + Vector3(s * 0.30, 3.05, 0.1), 0.13, 0.08, pale, 6)

static func offering(b: MB, q: Vector3) -> void: # a bowl of something, or flowers
	if Parts.add(b, "holy", Transform3D(Basis.IDENTITY, q), {"glaze": Color(0.60, 0.34, 0.22), "dye": Color(0.80, 0.28, 0.22), "straw": Color(0.88, 0.72, 0.30)}, "offering"): return
	b.cyl(q, 0.12, 0.24, 0.14, Color(0.60, 0.34, 0.22), 9)
	for k in 4: b.ball(q + Vector3(cos(k * 1.6) * 0.10, 0.17, sin(k * 1.6) * 0.10), 0.08, [Color(0.80, 0.28, 0.22), Color(0.88, 0.72, 0.30)][k % 2], 0.9, 5)

static func shrine(b: MB, o: Vector3, foot: Callable, col: Color, r: RandomNumberGenerator) -> void:
	var rock := b.surface(RegionalArt.material(RegionalArt.Surface.STONE))
	var pale := Color(0.66, 0.64, 0.58)
	rock.cyl(o - Vector3.UP * 0.5, 3.5, 3.3, 0.72, pale.darkened(0.1), 12).cyl(o + Vector3.UP * 0.2, 2.4, 2.25, 0.26, pale, 12)
	figure(b, o, pale)
	b.surface(Deeps.glowing(col, 1.3)).ball(o + Vector3(0, 3.3, 0.1), 0.34, Color.WHITE, 1.0, 12)
	var g := b.surface(Flora.material())
	for i in 6:
		var a := i * TAU / 6.0 + 0.5
		var p := o + Vector3(cos(a), 0, sin(a)) * 5.2
		p.y = foot.call(p)
		var h := 2.6 + (i * 3 % 4) * 0.4
		Flora.clump(b, p + Vector3.UP * h * 0.45, Vector3(0.62, h * 0.62, 0.42), ROCK, LIT, r, true, 0.09)
		b.surface(Dressing.pane()).box(p - Vector3(cos(a), 0, sin(a)) * 0.46 + Vector3.UP * h * 0.6, Vector3(0.08, 0.6, 0.10), col.lerp(Color.WHITE, 0.3), Vector3(0, -a + PI / 2, 0.3 * (i % 3 - 1)))
		Flora.clump(g, p + Vector3.UP * 0.05, Vector3(0.9, 0.24, 0.75), _moss(), _moss(0.14), r, false, 0.2)
		if i % 2 == 0: Deeps.candles(b, o + Vector3(cos(a), 0, sin(a)) * 1.9 + Vector3.UP * 0.46, r, 4)
		else: # a bowl of something, or flowers
			var q := o + Vector3(cos(a), 0, sin(a)) * 1.75 + Vector3.UP * 0.46
			offering(b, q)
	for i in 4: rock.box(Vector3(o.x, foot.call(o + Vector3(0, 0, 4.4 + i * 1.2)) + 0.03, o.z + 4.4 + i * 1.2), Vector3(1.3, 0.14, 0.85), pale.darkened(0.05 * (i % 2)), Vector3(0, r.randf_range(-0.2, 0.2), 0))
