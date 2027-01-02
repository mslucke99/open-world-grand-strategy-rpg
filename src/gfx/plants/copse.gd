extends RefCounted
## What grows on the floor of a wood: the pattern is glade.gd. See plants.gd. KINDS: how many forms, the colour of every slot
## (its alpha says what it is: see flora.gd), and the most triangles. fern, bluebells and mushrooms have their plain drawing in
## flora.gd mesh(); the rest are drawn here.
const KINDS := {
	"fern": {"forms": 1, "most": 2000, "paint": {
		"leaf_low": Color(0.16, 0.32, 0.13, Flora.REED), "leaf": Color(0.25, 0.43, 0.19, Flora.REED), "leaf_high": Color(0.37, 0.53, 0.25, Flora.REED),
		"stem": Color(0.34, 0.40, 0.20, Flora.REED)}},
	"bracken": {"forms": 1, "most": 2000, "paint": {
		"leaf_low": Color(0.30, 0.40, 0.16, Flora.REED), "leaf": Color(0.42, 0.50, 0.20, Flora.REED), "leaf_high": Color(0.55, 0.58, 0.25, Flora.REED),
		"stem": Color(0.42, 0.40, 0.20, Flora.REED), "scar": Color(0.50, 0.36, 0.18, Flora.REED)}},
	"bluebells": {"forms": 1, "most": 1200, "paint": {
		"stem": Color(0.30, 0.42, 0.18, Flora.BLADE), "leaf": Color(0.36, 0.50, 0.24, Flora.BLADE), "leaf_low": Color(0.26, 0.38, 0.17, Flora.BLADE),
		"petal": Color(0.38, 0.40, 0.80, Flora.PETAL), "petal_low": Color(0.76, 0.78, 0.96, Flora.PETAL)}},
	"anemone": {"forms": 1, "most": 720, "paint": {
		"stem": Color(0.36, 0.42, 0.22, Flora.BLADE), "leaf": Color(0.30, 0.44, 0.20, Flora.BLADE), "leaf_high": Color(0.42, 0.54, 0.26, Flora.BLADE),
		"leaf_low": Color(0.22, 0.36, 0.16, Flora.BLADE), "petal": Color(0.95, 0.94, 0.90, Flora.PETAL), "heart": Color(0.95, 0.80, 0.28, Flora.PETAL)}},
	"bramble": {"forms": 1, "most": 2600, "paint": {
		"bark": Color(0.40, 0.24, 0.18), "leaf_low": Color(0.18, 0.30, 0.14, Flora.LEAF), "leaf": Color(0.26, 0.38, 0.17, Flora.LEAF),
		"leaf_high": Color(0.36, 0.48, 0.22, Flora.LEAF), "petal": Color(0.95, 0.93, 0.90, Flora.LEAF),
		"fruit": Color(0.62, 0.10, 0.18, Flora.NEEDLE), "seed": Color(0.16, 0.10, 0.18, Flora.NEEDLE)}},
	"holly": {"forms": 1, "most": 2600, "paint": {
		"bark": Color(0.24, 0.18, 0.13), "leaf_low": Color(0.10, 0.20, 0.12, Flora.NEEDLE), "leaf": Color(0.15, 0.28, 0.15, Flora.NEEDLE),
		"leaf_high": Color(0.24, 0.38, 0.20, Flora.NEEDLE), "fruit": Color(0.78, 0.12, 0.12, Flora.NEEDLE)}},
	"mushrooms": {"forms": 2, "most": 1400, "paint": {
		"petal": Color(0.74, 0.17, 0.11), "seed": Color(0.42, 0.26, 0.15), "petal_low": Color(0.92, 0.88, 0.80),
		"stem": Color(0.90, 0.87, 0.80), "leaf": Color(0.30, 0.42, 0.18, Flora.NEEDLE)}},
}

static func draw(b: MB, kind: String, variant: int, far: bool, r: RandomNumberGenerator) -> void:
	match kind:
		"bracken":
			var paint: Dictionary = KINDS.bracken.paint
			for i in 4: # stalks, each with three fronds lying nearly level
				var o := Vector2.from_angle(i * 2.4) * (0.09 + i * 0.01)
				var top := Vector3(o.x * 1.2, 0.95, o.y * 1.2)
				Flora.limb(b, Vector3(o.x, 0, o.y), top, 0.011, 0.006, paint.stem, 3)
				for j in 3:
					var d := Vector2.from_angle(i * 2.4 + (j - 1) * 1.05)
					var ln := 0.42 if j == 1 else 0.33
					var tip := top + Vector3(d.x * ln, 0.02, d.y * ln)
					var side := Vector3(-d.y, 0, d.x) * 0.07
					var mid := top + Vector3(d.x * ln * 0.5, 0.0, d.y * ln * 0.5)
					var under := top + Vector3.DOWN * 9.0
					b.tri(top, mid + side, tip, under, paint.leaf)
					b.tri(top, tip, mid - side, under, paint.leaf_high)
				for f: float in [0.45, 0.7]: # two more tiers of fronds, lower and wider down the stalk
					var at := Vector3(o.x, 0, o.y).lerp(top, f)
					for j in 2:
						var d := Vector2.from_angle(i * 2.4 + (j * 2 - 1) * 1.2 + f)
						var ln := 0.3 - f * 0.1
						var tip := at + Vector3(d.x * ln, 0.0, d.y * ln)
						var side := Vector3(-d.y, 0, d.x) * 0.06
						var mid := at + Vector3(d.x * ln * 0.5, 0.0, d.y * ln * 0.5)
						var under := at + Vector3.DOWN * 9.0
						b.tri(at, mid + side, tip, under, paint.leaf)
						b.tri(at, tip, mid - side, under, paint.leaf_high)
		"anemone":
			var paint: Dictionary = KINDS.anemone.paint
			for i in 8: # stalks of wood anemone, each with one star
				var o := Vector2.from_angle(i * 2.4) * (0.05 + i * 0.022)
				var foot := Vector3(o.x, 0, o.y)
				var top := foot + Vector3(0, 0.15, 0)
				Flora.limb(b, foot, top, 0.003, 0.002, paint.stem, 3)
				for k in 6:
					var a := TAU * k / 6.0 + i
					var out := Vector3(cos(a), 0.55, sin(a)) * 0.022
					var side := Vector3(-sin(a), 0, cos(a)) * 0.012
					b.tri(top, top + out + side, top + out - side, top + Vector3.DOWN * 9.0, paint.petal)
		"bramble":
			var paint: Dictionary = KINDS.bramble.paint
			var low: Color = paint.leaf_low
			var high: Color = paint.leaf
			for i in 3: # three flat, wide lumps that overlap
				var o := Vector2.from_angle(i * 2.1) * 0.3
				Flora.clump(b, Vector3(o.x, 0.22, o.y), Vector3(0.62, 0.22, 0.56), low, high, r, false, 0.15)
			for i in 4: # four canes, arching out to the ground
				var o := Vector2.from_angle(i * 1.6) * 0.1
				var d := Vector2.from_angle(i * 1.6 + 0.3)
				var mid := Vector3(o.x + d.x * 0.6, 0.45, o.y + d.y * 0.6)
				var end := Vector3(o.x + d.x * 1.1, 0.0, o.y + d.y * 1.1)
				Flora.limb(b, Vector3(o.x, 0, o.y), mid, 0.014, 0.012, paint.bark, 3)
				Flora.limb(b, mid, end, 0.012, 0.004, paint.bark, 3)
		"holly":
			var paint: Dictionary = KINDS.holly.paint
			var low: Color = paint.leaf_low
			var high: Color = paint.leaf_high
			Flora.clump(b, Vector3(0, 0.30, 0), Vector3(0.55, 0.42, 0.55), low, high, r, false, 0.12)
			Flora.clump(b, Vector3(0, 0.72, 0), Vector3(0.48, 0.40, 0.48), low, high, r, false, 0.12)
			Flora.clump(b, Vector3(0, 1.12, 0), Vector3(0.36, 0.36, 0.36), low, high, r, false, 0.12)
			Flora.clump(b, Vector3(0, 1.48, 0), Vector3(0.24, 0.30, 0.24), low, high, r, false, 0.12)
			Flora.clump(b, Vector3(0.30, 0.85, 0.15), Vector3(0.05, 0.05, 0.05), paint.fruit, paint.fruit, r, false, 0.1)
