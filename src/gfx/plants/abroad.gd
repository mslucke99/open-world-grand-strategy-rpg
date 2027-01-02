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
		"leaf_low": Color(0.30, 0.35, 0.24, Flora.NEEDLE), "leaf": Color(0.44, 0.485, 0.35, Flora.NEEDLE), "leaf_high": Color(0.58, 0.62, 0.46, Flora.NEEDLE),
		"fruit": Color(0.28, 0.27, 0.17, Flora.NEEDLE)}},
	"cypress": {"forms": 2, "most": 4200, "paint": {
		"bark": Color(0.34, 0.26, 0.19), "leaf_low": Color(0.11, 0.21, 0.13, Flora.NEEDLE), "leaf": Color(0.19, 0.30, 0.17, Flora.NEEDLE),
		"leaf_high": Color(0.27, 0.38, 0.21, Flora.NEEDLE), "fruit": Color(0.42, 0.33, 0.20, Flora.NEEDLE)}},
	"agave": {"forms": 1, "most": 1260, "paint": {
		"leaf_low": Color(0.28, 0.38, 0.33, Flora.NEEDLE), "leaf": Color(0.38, 0.50, 0.42, Flora.NEEDLE), "leaf_high": Color(0.62, 0.68, 0.50, Flora.NEEDLE),
		"seed": Color(0.20, 0.16, 0.13, Flora.NEEDLE)}},
	"lavender": {"forms": 1, "most": 1120, "paint": {
		"leaf": Color(0.42, 0.50, 0.40, Flora.REED), "leaf_low": Color(0.34, 0.42, 0.34, Flora.REED), "stem": Color(0.46, 0.50, 0.40, Flora.REED),
		"petal": Color(0.52, 0.36, 0.78, Flora.REED), "petal_low": Color(0.62, 0.46, 0.86, Flora.REED)}},
	"oleander": {"forms": 1, "most": 3080, "paint": {
		"bark": Color(0.34, 0.26, 0.19), "leaf_low": Color(0.16, 0.27, 0.16, Flora.NEEDLE), "leaf": Color(0.22, 0.34, 0.20, Flora.NEEDLE),
		"leaf_high": Color(0.30, 0.42, 0.24, Flora.NEEDLE), "petal": Color(0.93, 0.55, 0.66, Flora.LEAF), "petal_low": Color(0.97, 0.72, 0.78, Flora.LEAF),
		"heart": Color(0.86, 0.62, 0.30, Flora.LEAF)}},
	"pricklypear": {"forms": 1, "most": 1540, "paint": {
		"leaf": Color(0.36, 0.50, 0.30, Flora.NEEDLE), "leaf_low": Color(0.28, 0.40, 0.24, Flora.NEEDLE), "leaf_high": Color(0.48, 0.58, 0.36, Flora.NEEDLE),
		"seed": Color(0.88, 0.85, 0.70, Flora.NEEDLE), "petal": Color(0.96, 0.80, 0.24, Flora.NEEDLE), "heart": Color(0.80, 0.60, 0.20, Flora.NEEDLE),
		"fruit": Color(0.78, 0.24, 0.16, Flora.NEEDLE)}},
}

static func draw(b: MB, kind: String, _variant: int, _far: bool, _r: RandomNumberGenerator) -> void: # the three new kinds; the rest are in flora.gd
	match kind:
		"lavender":
			var paint: Dictionary = KINDS.lavender.paint
			for i in 10: # the mound of narrow leaves
				var a := i * 0.63
				Flora.blade(b, Vector3(cos(a), 0, sin(a)) * 0.12, Vector2(cos(a), sin(a)), 0.2, 0.05, paint.leaf, paint.leaf)
			for i in 10: # the stalks, each with a spike
				var a := i * 2.4
				var foot := Vector3(cos(a), 0, sin(a)) * 0.2
				var top := foot + Vector3(cos(a) * 0.03, 0.6, sin(a) * 0.03)
				Flora.limb(b, foot, top, 0.004, 0.003, paint.stem, 3)
				b.tri(top, top + Vector3(-0.02, 0.0, 0.0), top + Vector3(0, 0.06, 0), top + Vector3.UP * 0.2, paint.petal)
		"oleander":
			var paint: Dictionary = KINDS.oleander.paint
			for i in 8: # the stems
				var a := i * 2.4
				var foot := Vector3(cos(a), 0, sin(a)) * 0.2
				var top := foot + Vector3(cos(a) * 0.1, 2.1, sin(a) * 0.1)
				Flora.limb(b, foot, top, 0.024, 0.01, paint.bark, 3)
				for k in 4: # a flower at the top
					var f := a + k * 1.6
					var at := top + Vector3(cos(f) * 0.05, 0.0, sin(f) * 0.05)
					b.tri(at, at + Vector3(cos(f), 0.3, sin(f)) * 0.08, at + Vector3(cos(f + 1.0), 0.3, sin(f + 1.0)) * 0.08, at + Vector3.UP, paint.petal)
			for i in 6: # the leaves
				var a := i * 1.05
				Flora.blade(b, Vector3(cos(a), 0, sin(a)) * 0.3 + Vector3.UP * 1.2, Vector2(cos(a), sin(a)), 0.2, 0.04, paint.leaf_high, paint.leaf)
		"pricklypear":
			var paint: Dictionary = KINDS.pricklypear.paint
			for k in 12: # the pads, one above another, at odd angles
				var n := Vector3(sin(k * 1.3) * 0.5, 1.0, cos(k * 1.3) * 0.5).normalized()
				var u := n.cross(Vector3.RIGHT if absf(n.x) < 0.8 else Vector3.UP).normalized()
				var v := n.cross(u)
				var c := Vector3(sin(k * 2.1) * 0.12, 0.08 + k * 0.11, cos(k * 2.1) * 0.12)
				var rim := []
				for j in 6:
					var t := TAU * j / 6.0
					rim.append(c + u * cos(t) * 0.15 + v * sin(t) * 0.11)
				for j in 6:
					b.tri(c, rim[j], rim[(j + 1) % 6], c + n * 0.2, paint.leaf)
			for k in 3: # the yellow flowers
				var at := Vector3(0.15 * k - 0.15, 0.9 + k * 0.2, 0.1)
				b.tri(at, at + Vector3(0.05, 0.0, 0.0), at + Vector3(0.0, 0.05, 0.0), at + Vector3.UP, paint.petal)
