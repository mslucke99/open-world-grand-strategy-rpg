extends RefCounted
## The far shore: a date palm, an old olive, a cypress and an agave (drawn in flora.gd mesh() too), and a lavender, an oleander
## and a prickly pear (new). See plants.gd. KINDS: how many forms, the colour of every slot (its alpha says what it is: see flora.gd),
## and the most triangles a form may have.
const KINDS := {
	"palm": {"forms": 2, "most": 4900, "paint": {
		"bark": Color(0.446, 0.378, 0.320), "scar": Color(0.27, 0.21, 0.14),
		"leaf_low": Color(0.22, 0.31, 0.14, Flora.NEEDLE), "leaf": Color(0.32, 0.43, 0.19, Flora.NEEDLE), "leaf_high": Color(0.42, 0.52, 0.25, Flora.NEEDLE),
		"stem": Color(0.46, 0.37, 0.22, Flora.NEEDLE), "fruit": Color(0.62, 0.34, 0.14, Flora.NEEDLE)}},
	"olive": {"forms": 2, "most": 5600, "paint": {
		"bark": Color(0.406, 0.334, 0.271), "scar": Color(0.17, 0.14, 0.12),
		"leaf_low": Color(0.27, 0.32, 0.22, Flora.NEEDLE), "leaf": Color(0.44, 0.50, 0.35, Flora.NEEDLE), "leaf_high": Color(0.62, 0.66, 0.50, Flora.NEEDLE),
		"fruit": Color(0.28, 0.27, 0.17, Flora.NEEDLE)}},
	"cypress": {"forms": 2, "most": 4200, "paint": {
		"bark": Color(0.34, 0.26, 0.19), "leaf_low": Color(0.11, 0.21, 0.13, Flora.NEEDLE), "leaf": Color(0.19, 0.30, 0.17, Flora.NEEDLE),
		"leaf_high": Color(0.27, 0.38, 0.21, Flora.NEEDLE), "fruit": Color(0.42, 0.33, 0.20, Flora.NEEDLE)}},
	"agave": {"forms": 1, "most": 1260, "paint": {
		"leaf_low": Color(0.28, 0.38, 0.33, Flora.NEEDLE), "leaf": Color(0.38, 0.50, 0.42, Flora.NEEDLE), "leaf_high": Color(0.62, 0.68, 0.50, Flora.NEEDLE),
		"seed": Color(0.20, 0.16, 0.13, Flora.NEEDLE)}},
	"lavender": {"forms": 1, "most": 2400, "paint": {
		"leaf": Color(0.42, 0.50, 0.40, Flora.REED), "leaf_low": Color(0.34, 0.42, 0.34, Flora.REED), "leaf_high": Color(0.52, 0.60, 0.50, Flora.REED),
		"stem": Color(0.46, 0.50, 0.40, Flora.REED), "petal": Color(0.52, 0.36, 0.78, Flora.REED), "petal_low": Color(0.62, 0.46, 0.86, Flora.REED),
		"petal~3": Color(0.62, 0.46, 0.86, Flora.REED)}},
	"oleander": {"forms": 1, "most": 3600, "paint": {
		"bark": Color(0.34, 0.26, 0.19), "leaf_low": Color(0.16, 0.27, 0.16, Flora.NEEDLE), "leaf": Color(0.22, 0.34, 0.20, Flora.NEEDLE),
		"leaf_high": Color(0.30, 0.42, 0.24, Flora.NEEDLE), "petal": Color(0.93, 0.55, 0.66, Flora.LEAF), "petal_low": Color(0.97, 0.72, 0.78, Flora.LEAF),
		"heart": Color(0.86, 0.62, 0.30, Flora.LEAF)}},
	"pricklypear": {"forms": 1, "most": 1700, "paint": {
		"leaf": Color(0.36, 0.50, 0.30, Flora.NEEDLE), "leaf_low": Color(0.28, 0.40, 0.24, Flora.NEEDLE), "leaf_high": Color(0.48, 0.58, 0.36, Flora.NEEDLE),
		"seed": Color(0.88, 0.85, 0.70, Flora.NEEDLE), "petal": Color(0.96, 0.80, 0.24, Flora.NEEDLE), "heart": Color(0.80, 0.60, 0.20, Flora.NEEDLE),
		"fruit": Color(0.78, 0.24, 0.16, Flora.NEEDLE)}},
}

const PEAR_PADS := [ # the sixteen pads of the detailed plant: [foot, long axis, face]; see tools/blender/abroad.py pear_pieces()
	[Vector3(0.0368, 0.0, 0.0156), Vector3(0.3607, 0.9201, 0.1525), Vector3(0.2792, -0.2625, 0.9237)],
	[Vector3(-0.0319, 0.0, 0.0241), Vector3(-0.4156, 0.8536, 0.3141), Vector3(-0.444, -0.4918, 0.749)],
	[Vector3(-0.0049, 0.0, -0.0397), Vector3(-0.0258, 0.9779, -0.2075), Vector3(-0.9988, -0.0166, 0.0459)],
	[Vector3(0.1673, 0.2044, 0.0342), Vector3(0.4636, 0.8843, 0.0554), Vector3(0.4223, -0.1655, -0.8912)],
	[Vector3(0.1677, 0.2035, 0.0339), Vector3(0.4664, 0.8829, 0.0541), Vector3(0.6322, -0.3754, 0.6778)],
	[Vector3(0.155, 0.2233, 0.0433), Vector3(0.3924, 0.9157, 0.087), Vector3(0.767, -0.2736, -0.5803)],
	[Vector3(-0.1569, 0.2139, 0.0905), Vector3(-0.4113, 0.8866, 0.2115), Vector3(0.5714, 0.07, 0.8177)],
	[Vector3(-0.1452, 0.2205, 0.1017), Vector3(-0.3641, 0.8978, 0.2476), Vector3(-0.8518, -0.2135, -0.4784)],
	[Vector3(-0.0133, 0.2095, -0.1454), Vector3(-0.0303, 0.9161, -0.3997), Vector3(-0.1171, 0.3939, 0.9117)],
	[Vector3(-0.0115, 0.2548, -0.091), Vector3(-0.0206, 0.9869, -0.1601), Vector3(-0.0001, 0.1601, 0.9871)],
	[Vector3(-0.0121, 0.2506, -0.1052), Vector3(-0.0227, 0.9776, -0.2094), Vector3(0.9971, 0.0375, 0.0667)],
	[Vector3(0.3141, 0.4012, 0.0672), Vector3(0.5082, 0.853, 0.1189), Vector3(0.7614, -0.3805, -0.5249)],
	[Vector3(0.2734, 0.4296, 0.1026), Vector3(0.4099, 0.8861, 0.2163), Vector3(0.7557, -0.4627, 0.4635)],
	[Vector3(-0.2478, 0.4382, 0.1873), Vector3(-0.3366, 0.8975, 0.2848), Vector3(0.6518, 0.4404, -0.6174)],
	[Vector3(-0.0326, 0.4458, -0.25), Vector3(-0.0644, 0.9409, -0.3326), Vector3(0.7577, 0.263, 0.5972)],
	[Vector3(-0.0129, 0.4601, -0.2112), Vector3(-0.0002, 0.9162, -0.4008), Vector3(-0.8562, -0.2072, -0.4732)],
]

static func draw(b: MB, kind: String, _variant: int, _far: bool, r: RandomNumberGenerator) -> void: # the three new kinds; the rest are in flora.gd
	match kind:
		"lavender":
			var paint: Dictionary = KINDS.lavender.paint
			var dome: Array = [] # a flat dome, eight sides, 0.22 high
			var top := Vector3(0, 0.22, 0)
			for k in 8:
				var ang := TAU * k / 8.0
				dome.append([Vector3(cos(ang) * 0.27, 0.0, sin(ang) * 0.27), Vector3(cos(ang) * 0.16, 0.14, sin(ang) * 0.16)])
			for k in 8:
				var k1 := (k + 1) % 8
				var lo: Vector3 = dome[k][0]
				var lo1: Vector3 = dome[k1][0]
				var hi: Vector3 = dome[k][1]
				var hi1: Vector3 = dome[k1][1]
				b.tri(lo, lo1, hi1, Vector3(0, 0.05, 0), paint.leaf)
				b.tri(lo, hi1, hi, Vector3(0, 0.05, 0), paint.leaf)
				b.tri(hi, hi1, top, Vector3(0, 0.05, 0), paint.leaf_high)
			for i in 24: # over it a slightly larger open dome of violet spikes, close together
				var az := i * 2.4
				var el := 0.1 + (i + 0.5) / 24.0 * 1.2
				var dir := Vector3(cos(az) * cos(el), sin(el), sin(az) * cos(el))
				var at := dir * 0.2 + Vector3(0, 0.08, 0)
				var side := dir.cross(Vector3.UP).normalized() * 0.014
				b.tri(at + side, at - side, at + dir * 0.14, Vector3(0, 0.08, 0), paint.petal)
		"oleander":
			var paint: Dictionary = KINDS.oleander.paint
			var masses := [[Vector3(0, 1.3, 0), Vector3(0.6, 0.55, 0.55)], [Vector3(0.3, 0.8, 0.15), Vector3(0.45, 0.45, 0.42)],
				[Vector3(-0.3, 0.75, -0.1), Vector3(0.45, 0.45, 0.42)], [Vector3(0.0, 0.45, -0.3), Vector3(0.45, 0.45, 0.42)],
				[Vector3(-0.15, 0.95, 0.3), Vector3(0.45, 0.45, 0.42)]]
			for m: Array in masses:
				Flora.clump(b, m[0], m[1], paint.leaf_low, paint.leaf_high, r, false, 0.2)
			for i in 12: # twelve pink patches on the surface of the masses, facing outwards
				var m: Array = masses[i % 5]
				var az := i * 2.4
				var dir := Vector3(cos(az) * 0.8, 0.3 + 0.2 * sin(i), sin(az) * 0.8).normalized()
				var at: Vector3 = m[0] + dir * (m[1] as Vector3).x
				var t1 := dir.cross(Vector3.UP).normalized()
				var t2 := dir.cross(t1)
				var ring: Array = []
				for k in 5:
					var q := TAU * k / 5.0
					ring.append(at + dir * 0.01 + (t1 * cos(q) + t2 * sin(q)) * 0.07)
				for k in 5:
					b.tri(at + dir * 0.01, ring[k], ring[(k + 1) % 5], at - dir * 0.05, paint.petal)
		"pricklypear":
			var paint: Dictionary = KINDS.pricklypear.paint
			for pad: Array in PEAR_PADS: # the detailed plant's sixteen pads: six-sided plates, 0.05 thick
				_plate(b, pad[0], pad[1], pad[2], paint)
		"cypress": # a spindle, 8 sides, following the detailed outline; flora.gd's own branch draws the cypress until it is taken out
			var paint: Dictionary = KINDS.cypress.paint
			var rings := [[0.86, 0.42], [2.15, 0.676], [4.3, 0.732], [6.45, 0.54], [7.9, 0.41]]
			var ring_pts: Array = []
			for rg: Array in rings:
				var ring: Array = []
				for k in 8:
					var ang := TAU * k / 8.0
					ring.append(Vector3(cos(ang) * rg[1], rg[0], sin(ang) * rg[1]))
				ring_pts.append(ring)
			var bottom := Vector3(0, 0.3, 0)
			var tip := Vector3(0, 8.6, 0)
			for k in 8:
				var k1 := (k + 1) % 8
				b.tri(bottom, ring_pts[0][k1], ring_pts[0][k], Vector3(0, 4.0, 0), paint.leaf)
				b.tri(tip, ring_pts[-1][k], ring_pts[-1][k1], Vector3(0, 4.0, 0), paint.leaf_high)
				for j in range(ring_pts.size() - 1):
					var a0: Vector3 = ring_pts[j][k]
					var a1: Vector3 = ring_pts[j][k1]
					var c0: Vector3 = ring_pts[j + 1][k]
					var c1: Vector3 = ring_pts[j + 1][k1]
					b.tri(a0, a1, c1, Vector3(0, 4.0, 0), paint.leaf_low)
					b.tri(a0, c1, c0, Vector3(0, 4.0, 0), paint.leaf_low)

## One pad of the plain drawing: a six-sided plate 0.05 thick, two fans back to back, joined at its foot.
static func _plate(b: MB, foot: Vector3, up: Vector3, f: Vector3, paint: Dictionary) -> void:
	var s := f.cross(up)
	var c := foot + up * 0.13
	var front: Array = []
	var back: Array = []
	for j in 6:
		var q := c + up * 0.14 * cos(TAU * j / 6.0) + s * 0.095 * sin(TAU * j / 6.0)
		front.append(q + f * 0.025)
		back.append(q - f * 0.025)
	for j in 6:
		var j1 := (j + 1) % 6
		b.tri(c + f * 0.025, front[j], front[j1], c, paint.leaf)
		b.tri(c - f * 0.025, back[j1], back[j], c, paint.leaf_low)
