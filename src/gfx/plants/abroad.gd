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
	"lavender": {"forms": 1, "most": 1400, "paint": {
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

static func draw(b: MB, kind: String, _variant: int, _far: bool, r: RandomNumberGenerator) -> void: # the three new kinds; the rest are in flora.gd
	match kind:
		"lavender":
			var paint: Dictionary = KINDS.lavender.paint
			Flora.clump(b, Vector3(0, 0.11, 0), Vector3(0.26, 0.14, 0.26), paint.leaf_low, paint.leaf, r, false)
			for i in 12: # twelve short spikes stand on it
				var a := i * 0.52
				var foot := Vector3(cos(a) * 0.2, 0.2, sin(a) * 0.2)
				var top := foot + Vector3(cos(a) * 0.2, 0.22, sin(a) * 0.2)
				b.tri(foot, top + Vector3(0.004, 0, 0), top + Vector3(-0.004, 0, 0), foot + Vector3.DOWN * 0.02, paint.stem)
				b.tri(top, top + Vector3(0.012, 0.05, 0), top + Vector3(-0.012, 0.05, 0), top + Vector3.DOWN * 0.02, paint.petal)
		"oleander":
			var paint: Dictionary = KINDS.oleander.paint
			Flora.clump(b, Vector3(0, 1.35, 0), Vector3(0.65, 0.60, 0.60), paint.leaf_low, paint.leaf_high, r, false, 0.2)
			Flora.clump(b, Vector3(0.35, 0.85, 0.2), Vector3(0.5, 0.5, 0.45), paint.leaf_low, paint.leaf_high, r, false, 0.2)
			Flora.clump(b, Vector3(-0.35, 0.80, -0.15), Vector3(0.5, 0.5, 0.45), paint.leaf_low, paint.leaf_high, r, false, 0.2)
			for i in 12: # pink flowers on the outside
				var a := i * 0.52
				var at := Vector3(cos(a) * 0.6, 0.9 + (i % 4) * 0.2, sin(a) * 0.6)
				b.tri(at, at + Vector3(0.04, 0, 0), at + Vector3(0, 0.04, 0), at + Vector3.UP * 0.05, paint.petal)
		"pricklypear":
			var paint: Dictionary = KINDS.pricklypear.paint
			var pads: Array = []
			for i in 3: # three standing on the ground, and two on each
				var phi := i * TAU / 3.0 + 0.4
				var o := Vector3(cos(phi), 0, sin(phi))
				var up := (o * sin(0.6) + Vector3.UP * cos(0.6)).normalized()
				pads.append(_pad(b, o * 0.25, up, Vector3(cos(i), 0, sin(i)), paint))
			for i in 3:
				var par: Array = pads[i]
				for sgn in [-0.5, 0.5]:
					var foot: Vector3 = par[0] + par[1] * 0.13 * cos(sgn) + par[3] * 0.09 * sin(sgn)
					var o2: Vector3 = (foot - par[0]).normalized()
					var up2: Vector3 = (par[1] * 0.6 + o2 * 0.7 + Vector3.UP * 0.3).normalized()
					pads.append(_pad(b, foot, up2, Vector3(cos(sgn), 0, sin(sgn) + 1.0), paint))

## One standing pad, as six flat triangles: foot at the bottom, long axis up, and its face towards level.
static func _pad(b: MB, foot: Vector3, up: Vector3, level: Vector3, paint: Dictionary) -> Array:
	var f := up.cross(level).normalized()
	var s := f.cross(up)
	var c := foot + up * 0.13
	var rim: Array = []
	for j in 6:
		var t := TAU * j / 6.0
		rim.append(c + up * 0.14 * cos(t) + s * 0.095 * sin(t))
	for j in 6:
		b.tri(c, rim[j], rim[(j + 1) % 6], c + f * 0.2, paint.leaf)
	return [c, up, f, s]
