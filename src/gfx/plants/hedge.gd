extends RefCounted
## The hedge and the heath: hawthorn, rowan, gorse, broom and juniper. See plants.gd. KINDS: how many forms, the colour of every slot
## (its alpha says what it is: see flora.gd), and the most triangles a form may have. Gorse is drawn in flora.gd mesh() already, so it
## has no plain drawing here.
const KINDS := {
	"hawthorn": {"forms": 2, "most": 6500, "paint": {
		"bark": Color(0.30, 0.24, 0.20), "leaf_low": Color(0.20, 0.30, 0.14, Flora.LEAF), "leaf": Color(0.31, 0.42, 0.19, Flora.LEAF),
		"leaf_high": Color(0.43, 0.53, 0.25, Flora.LEAF), "petal": Color(0.93, 0.90, 0.80, Flora.LEAF), "petal_low": Color(0.82, 0.80, 0.66, Flora.LEAF),
		"fruit": Color(0.72, 0.16, 0.12, Flora.NEEDLE), "seed": Color(0.30, 0.27, 0.18, Flora.NEEDLE)}},
	"rowan": {"forms": 1, "most": 5600, "paint": {
		"bark": Color(0.46, 0.44, 0.41), "leaf_low": Color(0.22, 0.33, 0.15, Flora.LEAF), "leaf": Color(0.33, 0.44, 0.20, Flora.LEAF),
		"leaf_high": Color(0.45, 0.55, 0.26, Flora.LEAF), "fruit": Color(0.86, 0.38, 0.14, Flora.NEEDLE), "seed": Color(0.40, 0.34, 0.24, Flora.NEEDLE)}},
	"gorse": {"forms": 2, "most": 3000, "paint": {
		"leaf_low": Color(0.14, 0.22, 0.12, Flora.NEEDLE), "leaf": Color(0.20, 0.30, 0.16, Flora.NEEDLE), "leaf_high": Color(0.28, 0.38, 0.19, Flora.NEEDLE),
		"petal": Color(0.88, 0.72, 0.14, Flora.NEEDLE), "petal_low": Color(0.56, 0.30, 0.46, Flora.NEEDLE)}},
	"broom": {"forms": 1, "most": 1870, "paint": {
		"stem": Color(0.38, 0.46, 0.22, Flora.NEEDLE), "leaf": Color(0.30, 0.40, 0.18, Flora.LEAF),
		"petal": Color(0.92, 0.74, 0.20, Flora.LEAF), "petal_low": Color(0.80, 0.58, 0.16, Flora.LEAF)}},
	"juniper": {"forms": 1, "most": 2800, "paint": {
		"leaf_low": Color(0.12, 0.20, 0.19, Flora.NEEDLE), "leaf": Color(0.18, 0.28, 0.25, Flora.NEEDLE),
		"leaf_high": Color(0.25, 0.36, 0.31, Flora.NEEDLE), "seed": Color(0.10, 0.11, 0.15, Flora.NEEDLE)}},
}

static func draw(b: MB, kind: String, variant: int, far: bool, r: RandomNumberGenerator) -> void:
	match kind:
		"hawthorn":
			var paint: Dictionary = KINDS.hawthorn.paint
			var masses := [[Vector3(0.10, 2.35, 0.0), Vector3(1.19, 0.60, 1.00)], [Vector3(0.85, 2.75, 0.28), Vector3(1.06, 0.62, 0.88)],
				[Vector3(-0.80, 2.85, -0.38), Vector3(0.94, 0.56, 0.81)], [Vector3(0.33, 3.30, -0.38), Vector3(0.94, 0.62, 0.75)],
				[Vector3(-0.22, 3.35, 0.50), Vector3(0.88, 0.56, 0.69)]]
			var blossom: Color = paint.petal if variant == 0 else paint.leaf_high # the snow on the top masses, green under them
			Flora.limb(b, Vector3.ZERO, Vector3(0.0, 1.0, 0.0), 0.20, 0.13, paint.bark, 6)
			if far:
				for m: Array in masses.slice(3, 5): Flora.clump(b, m[0], m[1], paint.leaf_low, blossom, r, false, 0.2)
				return
			for m: Array in masses:
				Flora.limb(b, Vector3(0.0, 0.95, 0.0), m[0] - Vector3(0.0, m[1].y * 0.7, 0.0), 0.08, 0.04, paint.bark, 4)
				Flora.twigs(b, m[0], 4, 1.2, paint.bark, 0.5)
				var top: Color = blossom if m[0].y >= 3.0 else paint.leaf_high
				Flora.clump(b, m[0], m[1], paint.leaf_low, top, r, true, 0.2)
		"rowan":
			var paint: Dictionary = KINDS.rowan.paint
			Flora.limb(b, Vector3.ZERO, Vector3(0.0, 2.6, 0.0), 0.14, 0.10, paint.bark, 6)
			Flora.limb(b, Vector3(0.0, 2.5, 0.0), Vector3(0.05, 4.6, 0.0), 0.10, 0.03, paint.bark, 4)
			for i in 7: # one upright oval of clumps, narrower at the top
				var t := i / 6.0
				var c := Vector3(cos(i * 2.39996) * 0.22, 3.0 + i * 0.26, sin(i * 2.39996) * 0.22)
				var hw := 0.9 - 0.15 * t
				Flora.clump(b, c, Vector3(hw, 0.62, hw), paint.leaf_low, paint.leaf_high, r, not far, 0.2)
			for i in 3: # the berries, on the lower side, each at the end of a bough
				var at := Vector3(cos(i * 2.1) * 0.7, 2.9 + i * 0.5, sin(i * 2.1) * 0.7)
				Flora.limb(b, Vector3(0.0, at.y - 0.6, 0.0), at, 0.05, 0.02, paint.bark, 3)
				if not far: Flora.twigs(b, at, 3, 0.8, paint.bark, 0.5)
				Flora.clump(b, at, Vector3.ONE * 0.11, paint.fruit, paint.fruit, r, false, 0.2)
		"broom":
			var paint: Dictionary = KINDS.broom.paint
			for i in 10: # a fountain of whips, three-sided, arching out at the top, each with two yellow lumps
				var a := i * 2.4
				var foot := Vector3(cos(a) * 0.05, 0.0, sin(a) * 0.05)
				var top := foot + Vector3(cos(a) * 0.45, 1.25 - 0.3 * (i % 3), sin(a) * 0.45)
				Flora.limb(b, foot, top, 0.012, 0.004, paint.stem, 3)
				for s: float in [0.6, 0.85]:
					var at := foot.lerp(top, s)
					var w := 0.05 * (1.0 - s * 0.5)
					b.tri(at + Vector3(-w, 0, 0), at + Vector3(w, 0, 0), at + Vector3(0, w, 0), at, paint.petal)
					b.tri(at + Vector3(-w, 0, 0), at + Vector3(0, w, 0), at + Vector3(0, 0, w), at, paint.petal_low)
		"juniper":
			var paint: Dictionary = KINDS.juniper.paint
			for m: Array in [[Vector3(0.0, 0.98, 0.0), Vector3(0.22, 0.95, 0.22)], [Vector3(0.22, 0.68, 0.08), Vector3(0.15, 0.66, 0.15)],
					[Vector3(-0.18, 0.78, -0.12), Vector3(0.15, 0.76, 0.15)]]:
				Flora.clump(b, m[0], m[1], paint.leaf_low, paint.leaf_high, r, false, 0.25)
				for k in 4: # the shoots standing up out of it, pointed
					var a: float = k * 1.6 + m[0].x * 9.0
					var foot: Vector3 = m[0] + Vector3(cos(a) * m[1].x * 0.6, m[1].y * 0.6, sin(a) * m[1].z * 0.6)
					Flora.limb(b, foot, foot + Vector3(0.0, 0.30 + 0.1 * (k % 2), 0.0), 0.03, 0.0, paint.leaf_high, 3)
