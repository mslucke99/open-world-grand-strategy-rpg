extends RefCounted
## What grows on moors, mountains and the shore. See plants.gd. KINDS: how many forms, the colour of every slot
## (its alpha says what it is: see flora.gd), and the most triangles a form may have. heather and dune are drawn in flora.gd
## mesh() already, so they have no plain drawing here.
const KINDS := {
	"heather": {"forms": 2, "most": 1900, "paint": {"scar": Color(0.30, 0.19, 0.29, Flora.NEEDLE),
		"leaf_low": Color(0.17, 0.25, 0.15, Flora.NEEDLE), "leaf": Color(0.27, 0.38, 0.20, Flora.NEEDLE), "leaf_high": Color(0.36, 0.46, 0.25, Flora.NEEDLE),
		"petal": Color(0.66, 0.36, 0.58, Flora.NEEDLE), "petal_low": Color(0.80, 0.56, 0.72, Flora.NEEDLE), "seed": Color(0.46, 0.34, 0.24, Flora.NEEDLE)}},
	"bilberry": {"forms": 1, "most": 900, "paint": {
		"leaf_low": Color(0.24, 0.34, 0.18, Flora.LEAF), "leaf": Color(0.34, 0.47, 0.24, Flora.LEAF), "leaf_high": Color(0.46, 0.58, 0.30, Flora.LEAF),
		"petal": Color(0.62, 0.22, 0.18, Flora.LEAF), "stem": Color(0.40, 0.46, 0.24), "fruit": Color(0.24, 0.26, 0.36, Flora.NEEDLE)}},
	"thrift": {"forms": 1, "most": 900, "paint": {
		"leaf": Color(0.36, 0.48, 0.30, Flora.BLADE), "stem": Color(0.40, 0.46, 0.30, Flora.BLADE),
		"petal": Color(0.86, 0.50, 0.62, Flora.PETAL), "petal_low": Color(0.74, 0.36, 0.52, Flora.PETAL)}},
	"dune": {"forms": 1, "most": 700, "paint": { # flora.gd mesh() has the plain one
		"leaf": Color(0.55, 0.55, 0.32, Flora.REED), "leaf_high": Color(0.80, 0.74, 0.47, Flora.REED), "stem": Color(0.46, 0.50, 0.32, Flora.REED), "seed": Color(0.78, 0.72, 0.50, Flora.REED)}},
	"seaholly": {"forms": 1, "most": 1000, "paint": {
		"leaf": Color(0.34, 0.44, 0.44, Flora.REED), "seed": Color(0.70, 0.78, 0.80, Flora.REED), "stem": Color(0.38, 0.48, 0.46, Flora.REED), "petal": Color(0.30, 0.46, 0.70, Flora.REED)}},
	"cushion": {"forms": 2, "most": 900, "paint": { # the limit is the moss one's; the edelweiss is kept under 700
		"leaf": Color(0.30, 0.50, 0.22, Flora.BLADE), "leaf_high": Color(0.44, 0.62, 0.30, Flora.BLADE), "seed": Color(0.58, 0.62, 0.58, Flora.BLADE), "stem": Color(0.46, 0.50, 0.38, Flora.BLADE),
		"petal": Color(0.90, 0.55, 0.68, Flora.PETAL), "petal_low": Color(0.93, 0.93, 0.88, Flora.PETAL), "heart": Color(0.95, 0.80, 0.30, Flora.PETAL)}},
}

static func draw(b: MB, kind: String, variant: int, _far: bool, r: RandomNumberGenerator) -> void:
	var paint: Dictionary = KINDS[kind].paint
	match kind:
		"bilberry": # two flat lumps of shrub, darker than the leaves of the part
			var low: Color = paint.leaf_low.darkened(0.1)
			Flora.clump(b, Vector3(0, 0.17, 0), Vector3(0.36, 0.19, 0.36), low, paint.leaf_high, r, false, 0.15)
			Flora.clump(b, Vector3(0.14, 0.15, -0.10), Vector3(0.28, 0.15, 0.28), low, paint.leaf_high, r, false, 0.15)
		"thrift": # a cushion of narrow leaves, and round heads on bare stalks
			for i in 8:
				var a := i * 2.4
				Flora.blade(b, Vector3(cos(a) * 0.05, 0, sin(a) * 0.05), Vector2.from_angle(a + 0.4), 0.13, 0.008, paint.leaf, paint.leaf)
			for i in 8:
				var a := i * TAU / 8.0
				var o := Vector2.from_angle(a) * 0.08
				var top := Vector3(o.x * 1.8, 0.20, o.y * 1.8)
				Flora.limb(b, Vector3(o.x, 0, o.y), top, 0.0035, 0.0025, paint.stem, 3)
				Flora.limb(b, top, top + Vector3.UP * 0.03, 0.02, 0.0, paint.petal_low, 4)
		"seaholly": # stiff stems, blue heads and leaves
			for i in 9:
				var a := i * 2.4
				Flora.blade(b, Vector3(cos(a) * 0.05, 0, sin(a) * 0.05), Vector2.from_angle(a), 0.18, 0.05, paint.leaf, paint.seed)
			for i in 5:
				var a := i * 2.4
				var top := Vector3(cos(a) * 0.08, 0.40, sin(a) * 0.08)
				Flora.limb(b, Vector3(cos(a) * 0.02, 0, sin(a) * 0.02), top, 0.006, 0.004, paint.stem, 3)
				Flora.limb(b, top, top + Vector3.UP * 0.05, 0.022, 0.0, paint.petal, 5)
		"cushion":
			if variant == 0: # moss campion: a dome of green with pink flowers on it
				Flora.clump(b, Vector3(0, 0.02, 0), Vector3(0.25, 0.09, 0.25), paint.leaf, paint.leaf_high, r, false, 0.15)
				for i in 12:
					var a := i * 2.4
					var at := Vector3(cos(a) * 0.14, 0.09, sin(a) * 0.14)
					b.tri(at, at + Vector3(cos(a + 0.5), 0.0, sin(a + 0.5)) * 0.02, at + Vector3(cos(a - 0.5), 0.0, sin(a - 0.5)) * 0.02, Vector3(0, 0.02, 0), paint.petal)
			else: # edelweiss: grey leaves, and woolly white stars round yellow buttons on stalks of different heights
				for i in 6:
					var a := i * 1.05
					Flora.blade(b, Vector3(cos(a) * 0.05, 0, sin(a) * 0.05), Vector2.from_angle(a), 0.10, 0.007, paint.seed, paint.seed)
				for i in 8:
					var a := i * 0.785 + 0.3
					var rr := 0.07
					var foot := Vector3(cos(a) * rr, 0, sin(a) * rr)
					var top := Vector3(cos(a) * rr * 1.5, 0.12 + 0.04 * (i % 3), sin(a) * rr * 1.5)
					Flora.limb(b, foot, top, 0.0035, 0.0025, paint.stem, 3)
					for j in 3:
						var s := j * 2.1 + 0.3
						b.tri(top, top + Vector3(cos(s), 0.01, sin(s)) * 0.04, top + Vector3(cos(s + 2.1), 0.01, sin(s + 2.1)) * 0.04, top + Vector3.DOWN * 0.01, paint.petal_low)
