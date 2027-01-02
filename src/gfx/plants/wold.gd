extends RefCounted
## The great trees of the woods and the fallen wood: the beech (a copper beech as its second form), the larch, the poplar, the dead tree,
## the log and the stump. See plants.gd. KINDS: how many forms, the colour of every slot (its alpha says what it is: see flora.gd), and
## the most triangles a form may have. The poplar, the dead tree, the log and the stump are drawn in flora.gd mesh(): only the beech and
## the larch are drawn here. A copper beech takes the petal slots for its leaves (its paint is one colour per kind).
const KINDS := {
	"beech": {"forms": 2, "most": 4600, "paint": {
		"bark": Color(0.56, 0.55, 0.52), "scar": Color(0.30, 0.29, 0.28),
		"leaf_low": Color(0.20, 0.34, 0.14, Flora.LEAF), "leaf": Color(0.33, 0.48, 0.20, Flora.LEAF), "leaf_high": Color(0.48, 0.61, 0.28, Flora.LEAF),
		"petal_low": Color(0.24, 0.08, 0.12, Flora.LEAF), "petal": Color(0.38, 0.14, 0.20, Flora.LEAF), "heart": Color(0.50, 0.26, 0.28, Flora.LEAF)}},
	"larch": {"forms": 1, "most": 4600, "paint": {
		"bark": Color(0.40, 0.28, 0.18), "leaf_low": Color(0.38, 0.50, 0.18, Flora.LEAF), "leaf": Color(0.56, 0.66, 0.24, Flora.LEAF),
		"leaf_high": Color(0.70, 0.76, 0.36, Flora.LEAF), "seed": Color(0.52, 0.38, 0.24)}},
	"poplar": {"forms": 1, "most": 4000, "paint": {
		"bark": Color(0.34, 0.26, 0.19), "leaf_low": Color(0.21, 0.32, 0.15, Flora.LEAF), "leaf": Color(0.33, 0.44, 0.20, Flora.LEAF),
		"leaf_high": Color(0.50, 0.60, 0.28, Flora.LEAF)}},
	"dead": {"forms": 1, "most": 2500, "paint": {
		"bark": Color(0.44, 0.40, 0.35), "scar": Color(0.22, 0.19, 0.17), "fruit": Color(0.66, 0.48, 0.26), "seed": Color(0.80, 0.72, 0.56)}},
	"log": {"forms": 1, "most": 1400, "paint": {
		"bark": Color(0.34, 0.26, 0.19), "scar": Color(0.17, 0.15, 0.14), "seed": Color(0.66, 0.52, 0.34), "heart": Color(0.86, 0.81, 0.70),
		"fruit": Color(0.75, 0.52, 0.32), "stem": Color(0.38, 0.45, 0.25, Flora.NEEDLE), "leaf_low": Color(0.25, 0.36, 0.14, Flora.NEEDLE),
		"leaf": Color(0.33, 0.44, 0.18, Flora.NEEDLE), "leaf_high": Color(0.42, 0.52, 0.22, Flora.NEEDLE)}},
	"stump": {"forms": 1, "most": 1000, "paint": {
		"bark": Color(0.34, 0.26, 0.19), "scar": Color(0.17, 0.15, 0.14), "seed": Color(0.70, 0.56, 0.38), "stem": Color(0.56, 0.42, 0.27),
		"leaf_low": Color(0.25, 0.36, 0.14, Flora.NEEDLE), "leaf": Color(0.33, 0.44, 0.18, Flora.NEEDLE), "leaf_high": Color(0.42, 0.52, 0.22, Flora.NEEDLE),
		"petal": Color(0.52, 0.62, 0.28, Flora.LEAF), "petal_low": Color(0.40, 0.52, 0.20, Flora.LEAF)}},
}

static func draw(b: MB, kind: String, variant: int, far: bool, r: RandomNumberGenerator) -> void:
	var paint: Dictionary = KINDS[kind].paint
	var wood: Color = paint.bark
	match kind:
		"beech":
			var low: Color = paint.leaf_low if variant == 0 else paint.petal_low
			var mid: Color = paint.leaf if variant == 0 else paint.petal
			var high: Color = paint.leaf_high if variant == 0 else paint.heart
			if far:
				Flora.limb(b, Vector3.ZERO, Vector3(0, 4.6, 0), 0.42, 0.30, wood, 3)
				Flora.clump(b, Vector3(0.1, 6.6, 0), Vector3(3.0, 2.0, 3.0), low, high, r, false, 0.14)
			else:
				var top := Vector3(0, 3.0, 0)
				Flora.limb(b, Vector3(0, -0.25, 0), top, 0.44, 0.31, wood, 7)
				for i in 5: # the roots, lying over the ground
					var a := i * TAU / 5.0 + r.randf_range(-0.2, 0.2)
					var o := Vector3(cos(a), 0, sin(a))
					Flora.limb(b, o * 1.2 + Vector3(0, -0.2, 0), o * 0.25 + Vector3(0, 0.45, 0), 0.20, 0.12, wood, 5)
				for i in 5: # the boughs, steep, from the fork
					var a := i * TAU / 5.0 + r.randf_range(-0.3, 0.3)
					var end := Vector3(cos(a) * 2.2, 6.0 + r.randf_range(-0.3, 0.3), sin(a) * 2.2)
					Flora.limb(b, top - Vector3(0, 0.3, 0), end, 0.24, 0.07, wood, 5)
					Flora.twigs(b, end * 0.85 + Vector3(0, 0.4, 0), 3, 1.1, wood, 0.9)
				var crown := [[Vector3(0, 7.3, 0), Vector3(0.85, 0.65, 0.85), false]] # the same twelve masses as the part
				for i in 3: crown.append([Vector3(cos(i * TAU / 3.0) * 0.8, 6.3, sin(i * TAU / 3.0) * 0.8), Vector3(1.2, 0.9, 1.2), false])
				for i in 4: crown.append([Vector3(cos(i * TAU / 4.0) * 1.35, 5.4, sin(i * TAU / 4.0) * 1.35), Vector3(1.5, 0.95, 1.5), true])
				for i in 4: crown.append([Vector3(cos(i * TAU / 4.0 + 0.4) * 1.75, 4.4, sin(i * TAU / 4.0 + 0.4) * 1.75), Vector3(1.6, 0.95, 1.6), true])
				for c: Array in crown:
					Flora.clump(b, c[0], c[1], low, high, r, c[2])
		"larch":
			var low: Color = paint.leaf_low
			var high: Color = paint.leaf_high
			if far:
				Flora.limb(b, Vector3.ZERO, Vector3(0, 9.2, 0), 0.28, 0.06, wood, 4)
				Flora.clump(b, Vector3(0, 4.5, 0), Vector3(1.5, 4.0, 1.5), low, high, r, false)
			else:
				Flora.limb(b, Vector3(0, -0.25, 0), Vector3(0, 4.5, 0), 0.28, 0.17, wood, 5)
				Flora.limb(b, Vector3(0, 4.5, 0), Vector3(0, 9.3, 0), 0.17, 0.05, wood, 5)
				for w in 7: # whorls of boughs, the longest low down, each one dipping at the end
					var h := 1.8 + w * 1.1
					var L := 2.6 - w * 0.25
					for k in 4:
						var a := (k + 0.5 * (w % 2)) * TAU / 4.0 + r.randf_range(-0.25, 0.25)
						var o := Vector3(cos(a), 0, sin(a))
						var base := Vector3(0, h, 0)
						var mid := base + o * L * 0.5 + Vector3(0, 0.15 * L / 2.6, 0)
						var end := base + o * L - Vector3(0, 0.25 * L / 2.6, 0)
						Flora.limb(b, base, mid, 0.024, 0.014, wood, 3)
						Flora.limb(b, mid, end, 0.014, 0.005, wood, 3)
						for f: float in [0.2, 0.38, 0.56, 0.74, 0.9]: # the fringe of soft needles, as in the part: a tuft each side
							var tuft := base.lerp(end, f)
							Flora.blade(b, tuft, Vector2(o.x, o.z) + Vector2(o.z, -o.x) * 0.6, 0.22, 0.05, high, low)
							Flora.blade(b, tuft, Vector2(o.x, o.z) - Vector2(o.z, -o.x) * 0.6, 0.22, 0.05, high, low)
		_:
			pass
