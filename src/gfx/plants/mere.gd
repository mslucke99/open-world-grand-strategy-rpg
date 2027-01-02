extends RefCounted
## The mere: what grows by rivers and in marshes. See plants.gd. KINDS: how many forms, the colour of every slot
## (its alpha says what it is: see flora.gd), and the most triangles a form may have. reeds, irises, cotton and willow are drawn in
## flora.gd mesh(); bulrush, kingcup and alder are drawn here, plainly, for the far side and for weak computers.
const KINDS := {
	"reeds": {"forms": 1, "most": 1350, "paint": {
		"leaf_low": Color(0.20, 0.27, 0.13, Flora.REED), "leaf": Color(0.34, 0.41, 0.20, Flora.REED), "leaf_high": Color(0.60, 0.61, 0.32, Flora.REED),
		"stem": Color(0.42, 0.45, 0.24, Flora.REED), "seed": Color(0.42, 0.30, 0.30, Flora.REED), "bark": Color(0.74, 0.64, 0.40, Flora.REED)}},
	"bulrush": {"forms": 1, "most": 1050, "paint": {
		"leaf": Color(0.30, 0.44, 0.38, Flora.REED), "leaf_high": Color(0.40, 0.55, 0.46, Flora.REED), "stem": Color(0.36, 0.44, 0.30, Flora.REED),
		"seed": Color(0.33, 0.22, 0.14, Flora.REED), "petal": Color(0.92, 0.88, 0.74, Flora.REED)}},
	"irises": {"forms": 1, "most": 1050, "paint": {
		"leaf": Color(0.30, 0.42, 0.18, Flora.REED), "leaf_high": Color(0.46, 0.55, 0.24, Flora.REED), "stem": Color(0.34, 0.44, 0.20, Flora.REED),
		"petal": Color(0.93, 0.75, 0.20, Flora.REED), "petal_low": Color(0.98, 0.90, 0.45, Flora.REED), "heart": Color(0.45, 0.28, 0.12, Flora.REED)}},
	"kingcup": {"forms": 1, "most": 750, "paint": {
		"leaf": Color(0.20, 0.33, 0.15, Flora.BLADE), "leaf_high": Color(0.30, 0.44, 0.20, Flora.BLADE), "leaf_low": Color(0.15, 0.25, 0.12, Flora.BLADE),
		"stem": Color(0.30, 0.40, 0.18, Flora.BLADE), "petal": Color(0.96, 0.76, 0.18, Flora.PETAL), "petal_low": Color(0.86, 0.60, 0.12, Flora.PETAL),
		"heart": Color(0.98, 0.88, 0.30, Flora.PETAL)}},
	"cotton": {"forms": 1, "most": 750, "paint": {
		"leaf": Color(0.36, 0.42, 0.22, Flora.REED), "leaf_high": Color(0.52, 0.52, 0.30, Flora.REED), "stem": Color(0.36, 0.42, 0.22, Flora.REED),
		"petal": Color(0.96, 0.96, 0.93, Flora.REED), "petal_low": Color(0.86, 0.86, 0.82, Flora.REED)}},
	"alder": {"forms": 1, "most": 3500, "paint": {
		"bark": Color(0.27, 0.22, 0.19), "leaf_low": Color(0.18, 0.28, 0.14, Flora.LEAF), "leaf": Color(0.25, 0.36, 0.17, Flora.LEAF),
		"leaf_high": Color(0.40, 0.50, 0.24, Flora.LEAF), "fruit": Color(0.20, 0.16, 0.12, Flora.NEEDLE), "petal": Color(0.45, 0.40, 0.20, Flora.LEAF)}},
	"willow": {"forms": 1, "most": 4000, "paint": { # flora.gd mesh() has the plain one
		"bark": Color(0.34, 0.28, 0.20), "leaf_low": Color(0.26, 0.36, 0.17, Flora.LEAF), "leaf": Color(0.40, 0.48, 0.24, Flora.LEAF),
		"leaf_high": Color(0.54, 0.60, 0.33, Flora.LEAF)}},
}

static func draw(b: MB, kind: String, variant: int, far: bool, r: RandomNumberGenerator) -> void:
	match kind:
		"bulrush": # a fan of straps, and stalks with a cigar on each
			var paint: Dictionary = KINDS.bulrush.paint
			for i in 8:
				var o := Vector2.from_angle(i * 2.4) * (0.02 + i * 0.012)
				var h := 1.3 + (i % 4) * 0.12
				Flora.blade(b, Vector3(o.x, -0.02, o.y), Vector2.from_angle(i * 2.4 + 0.4), h, 0.012, paint.leaf, paint.leaf_high)
			for i in 5:
				var o := Vector2.from_angle(i * 2.3) * (0.02 + i * 0.012)
				var top := Vector3(o.x * 1.1, 1.3 + (i % 3) * 0.12, o.y * 1.1)
				Flora.limb(b, Vector3(o.x, 0, o.y), top, 0.010, 0.009, paint.stem, 3)
				Flora.limb(b, top, top + Vector3.UP * 0.18, 0.019, 0.019, paint.seed, 5)
		"kingcup": # a low mound of kidney leaves, and golden cups on top
			var paint: Dictionary = KINDS.kingcup.paint
			for i in 6:
				var c := Vector3(cos(i * 2.4) * 0.14, 0.05, sin(i * 2.4) * 0.14)
				var ring: Array = []
				for j in 5:
					var a := TAU * j / 5.0 + i
					ring.append(c + Vector3(cos(a) * 0.11, 0.0, sin(a) * 0.09))
				for j in 5:
					b.tri(c, ring[j], ring[(j + 1) % 5], c - Vector3.UP * 0.05, paint.leaf)
			for i in 6:
				var a := i * 2.4
				var foot := Vector3(cos(a) * 0.09, 0.02, sin(a) * 0.09)
				var top := foot + Vector3(cos(a) * 0.04, 0.27 + (i % 3) * 0.03, sin(a) * 0.04)
				Flora.limb(b, foot, top, 0.0065, 0.0045, paint.stem, 3)
				var radial := Vector3(cos(a), 0.0, sin(a))
				var face := (Vector3.UP * 0.9 + radial * 0.35).normalized()
				var side := face.cross(radial).normalized() * 0.045
				for k in 5:
					var out := Vector3(cos(TAU * k / 5.0 + i), 0.0, sin(TAU * k / 5.0 + i)) * 0.035 + face * 0.01
					b.tri(top, top + out + side * 0.5, top + out - side * 0.5, top - face * 0.05, paint.petal)
		"alder": # two or three trunks out of one foot, and a narrow crown of clumps
			var low := Flora.of(Color(0.20, 0.30, 0.15), Flora.LEAF)
			var high := Flora.of(Color(0.42, 0.52, 0.25), Flora.LEAF)
			var bark := Color(0.27, 0.22, 0.19)
			if far:
				Flora.limb(b, Vector3.ZERO, Vector3(0, 3.0, 0), 0.24, 0.18, bark, 3)
				Flora.clump(b, Vector3(0.1, 4.6, 0), Vector3(1.9, 1.5, 1.8), low, high, r, false, 0.14)
				Flora.clump(b, Vector3(-0.2, 5.4, 0.1), Vector3(1.4, 1.1, 1.3), low, high, r, false, 0.14)
			else:
				var top := Flora.trunk(b, 3.0, 0.24, 0.12, Vector2(r.randf_range(-0.3, 0.3), r.randf_range(-0.3, 0.3)), bark, r, 4)
				for i in 5:
					var o := Vector2.from_angle(i * TAU / 5.0 + r.randf()) * r.randf_range(0.6, 1.2)
					var c := Vector3(o.x, r.randf_range(3.8, 5.3), o.y)
					Flora.limb(b, top - Vector3.UP * r.randf_range(0.2, 0.8), c, 0.12, 0.05, bark, 4)
					Flora.twigs(b, c, 2, 0.9, bark, 0.8)
					Flora.clump(b, c, Vector3(0.75, 0.6, 0.75) * r.randf_range(0.9, 1.15), low, high, r)
				Flora.limb(b, top, Vector3(0, 5.6, 0), 0.09, 0.03, bark, 5)
