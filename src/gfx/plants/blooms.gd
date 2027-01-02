extends RefCounted
## The flowers of the meadows: poppy, oxeye daisy, cornflower, buttercup, cow parsley and thistle. See plants.gd. KINDS: how many forms,
## the colour of every slot (its alpha says what it is: see flora.gd), and the most triangles a form may have. All are over 25 cm tall, so all is REED.
const KINDS := {
	"poppy": {"forms": 2, "most": 1100, "paint": {
		"leaf": Color(0.36, 0.45, 0.30, Flora.REED), "leaf_high": Color(0.47, 0.55, 0.37, Flora.REED), "stem": Color(0.44, 0.48, 0.34, Flora.REED),
		"petal": Color(0.82, 0.18, 0.13, Flora.REED), "petal_low": Color(0.52, 0.10, 0.09, Flora.REED), "heart": Color(0.12, 0.09, 0.09, Flora.REED),
		"seed": Color(0.56, 0.60, 0.46, Flora.REED)}},
	"oxeye": {"forms": 2, "most": 900, "paint": {
		"leaf": Color(0.33, 0.44, 0.24, Flora.REED), "leaf_high": Color(0.45, 0.56, 0.30, Flora.REED), "stem": Color(0.42, 0.50, 0.28, Flora.REED),
		"petal": Color(0.94, 0.93, 0.87, Flora.REED), "petal_low": Color(0.80, 0.84, 0.72, Flora.REED), "heart": Color(0.95, 0.76, 0.22, Flora.REED)}},
	"cornflower": {"forms": 1, "most": 1150, "paint": {
		"leaf": Color(0.36, 0.44, 0.38, Flora.REED), "leaf_high": Color(0.46, 0.54, 0.46, Flora.REED), "stem": Color(0.40, 0.46, 0.36, Flora.REED),
		"petal": Color(0.22, 0.40, 0.80, Flora.REED), "petal_low": Color(0.30, 0.26, 0.60, Flora.REED), "heart": Color(0.44, 0.22, 0.50, Flora.REED),
		"seed": Color(0.30, 0.40, 0.28, Flora.REED)}},
	"buttercup": {"forms": 1, "most": 720, "paint": {
		"leaf": Color(0.30, 0.44, 0.20, Flora.REED), "leaf_high": Color(0.42, 0.54, 0.26, Flora.REED), "stem": Color(0.36, 0.46, 0.24, Flora.REED),
		"petal": Color(0.98, 0.82, 0.20, Flora.REED), "petal_low": Color(0.86, 0.62, 0.14, Flora.REED), "heart": Color(0.74, 0.55, 0.14, Flora.REED)}},
	"parsley": {"forms": 2, "most": 1600, "paint": {
		"leaf": Color(0.30, 0.45, 0.22, Flora.REED), "leaf_high": Color(0.42, 0.55, 0.28, Flora.REED), "stem": Color(0.43, 0.55, 0.28, Flora.REED),
		"petal": Color(0.93, 0.93, 0.85, Flora.REED), "petal_low": Color(0.76, 0.82, 0.68, Flora.REED)}},
	"thistle": {"forms": 1, "most": 1400, "paint": {
		"leaf": Color(0.30, 0.42, 0.22, Flora.REED), "leaf_high": Color(0.40, 0.52, 0.28, Flora.REED), "leaf_low": Color(0.22, 0.32, 0.17, Flora.REED),
		"stem": Color(0.36, 0.44, 0.24, Flora.REED), "seed": Color(0.38, 0.48, 0.26, Flora.REED), "petal": Color(0.56, 0.30, 0.58, Flora.REED),
		"petal_low": Color(0.40, 0.20, 0.44, Flora.REED)}},
}

static func draw(b: MB, kind: String, variant: int, _far: bool, _r: RandomNumberGenerator) -> void: # the plain drawing of each kind
	match kind:
		"poppy": _poppy(b, variant)
		"oxeye": _oxeye(b, variant)
		"cornflower": _cornflower(b)
		"buttercup": _buttercup(b, variant)
		"parsley": _parsley(b, variant)
		"thistle": _thistle(b)

# The stalks of a clump, the same rule as stalks() in tools/blender/blooms.py: [angle, distance of the foot, length, rise].
static func _stalks(form: int, n: int, tall: float) -> Array:
	var out := []
	for k in n:
		var a: float = form * 0.9 + k * 2.3999632
		var rr: float = 0.16 * sqrt((k + 0.5) / n)
		var lean: float = 0.15 * fposmod(k * 0.37 + form * 0.3, 1.0)
		var h: float = tall * (0.65 + 0.35 * fposmod(k * 0.61 + form * 0.5, 1.0))
		out.append([a, rr, h, PI / 2.0 - lean])
	return out

static func _way(a: float, rise: float) -> Vector3:
	return Vector3(cos(a) * cos(rise), sin(rise), sin(a) * cos(rise))

static func _foot(a: float, d: float) -> Vector3:
	return Vector3(cos(a) * d, 0.0, sin(a) * d)

static func _flower(b: MB, c: Vector3, n: int, R: float, col: Color, turn: float, lift: float = 0.2) -> void: # a fan of n petals about c, their rims lifted by lift
	for k in n:
		var a0 := turn + TAU * k / n
		var a1 := turn + TAU * (k + 1) / n
		b.tri(c, c + Vector3(cos(a0) * R, lift * R, sin(a0) * R), c + Vector3(cos(a1) * R, lift * R, sin(a1) * R), c + Vector3.DOWN * R * 0.3, col)

# the plain foliage: a clump of broad blades, half of them upright to 0.45 of the height and half leaning out
static func _blades(b: MB, paint: Dictionary, form: int, tall: float) -> void:
	for k in 9:
		var a: float = form * 0.7 + k * 2.4
		var out := k % 2 == 1
		Flora.blade(b, _foot(a, 0.05), Vector2.from_angle(a) * (1.6 / tall if out else 0.45), tall * (0.26 if out else 0.45), 0.038, paint.leaf, paint.leaf_high)

static func _poppy(b: MB, variant: int) -> void:
	var paint: Dictionary = KINDS.poppy.paint
	_blades(b, paint, variant, 0.5)
	for i in 8:
		var s: Array = _stalks(variant, 8, 0.5)[i]
		var foot := _foot(s[0], s[1])
		var top: Vector3 = foot + _way(s[0], s[3]) * s[2]
		Flora.limb(b, foot, top, 0.0045, 0.003, paint.stem, 3)
		if i == 5: # a bud on a hook
			b.tri(top, top + Vector3(0.0, -0.03, 0.01), top + Vector3(0.008, -0.025, 0.0), top + Vector3.UP * 0.01, paint.leaf)
		elif i == 7: # a pod
			b.tri(top, top + Vector3(0.009, 0.026, 0.0), top + Vector3(-0.009, 0.026, 0.0), top + Vector3(0.0, 0.012, 0.01), paint.seed)
		else:
			_flower(b, top, 8, 0.055, paint.petal, s[0], 0.9)

static func _oxeye(b: MB, variant: int) -> void:
	var paint: Dictionary = KINDS.oxeye.paint
	_blades(b, paint, variant, 0.6)
	for s: Array in _stalks(variant, 8, 0.6):
		var foot := _foot(s[0], s[1])
		var top: Vector3 = foot + _way(s[0], s[3]) * s[2]
		Flora.limb(b, foot, top, 0.0035, 0.0024, paint.stem, 3)
		_flower(b, top + Vector3.UP * 0.01, 6, 0.045, paint.petal, s[0], 0.45)

static func _cornflower(b: MB) -> void:
	var paint: Dictionary = KINDS.cornflower.paint
	_blades(b, paint, 0, 0.62)
	for s: Array in _stalks(0, 9, 0.62):
		var foot := _foot(s[0], s[1])
		var top: Vector3 = foot + _way(s[0], s[3]) * s[2]
		Flora.limb(b, foot, top, 0.0035, 0.0025, paint.stem, 3)
		_flower(b, top + Vector3.UP * 0.01, 5, 0.051, paint.petal, 0.3, 0.3)

static func _buttercup(b: MB, variant: int) -> void:
	var paint: Dictionary = KINDS.buttercup.paint
	_blades(b, paint, variant, 0.42)
	for s: Array in _stalks(0, 10, 0.42):
		var foot := _foot(s[0], s[1])
		var top: Vector3 = foot + _way(s[0], s[3]) * s[2]
		Flora.limb(b, foot, top, 0.0028, 0.0018, paint.stem, 3)
		_flower(b, top + Vector3.UP * 0.006, 4, 0.029, paint.petal, s[0], 0.6)

static func _parsley(b: MB, variant: int) -> void:
	var paint: Dictionary = KINDS.parsley.paint
	_blades(b, paint, variant, 0.9)
	for s: Array in _stalks(variant, 9, 0.9):
		var foot := _foot(s[0], s[1])
		var top: Vector3 = foot + _way(s[0], s[3]) * s[2]
		Flora.limb(b, foot, top, 0.005, 0.0035, paint.stem, 3)
		_flower(b, top + Vector3.UP * 0.02, 4, 0.085, paint.petal, s[0], 0.25)

static func _thistle(b: MB) -> void:
	var paint: Dictionary = KINDS.thistle.paint
	_blades(b, paint, 0, 0.62)
	for s: Array in _stalks(0, 5, 0.62):
		var foot := _foot(s[0], s[1])
		var top: Vector3 = foot + _way(s[0], s[3]) * s[2]
		Flora.limb(b, foot, top, 0.009, 0.005, paint.stem, 4)
		# a knob: a ring of six and a point above and below
		var ring: Array = []
		for i in 6:
			var q := TAU * i / 6.0
			ring.append(top + Vector3(cos(q) * 0.0225, 0.0, sin(q) * 0.0225))
		for i in 6:
			b.tri(ring[i], ring[(i + 1) % 6], top + Vector3.UP * 0.045, top, paint.seed)
			b.tri(ring[i], ring[(i + 1) % 6], top + Vector3.DOWN * 0.035, top, paint.seed)
		_flower(b, top + Vector3.UP * 0.035, 6, 0.045, paint.petal, 0.2, 0.9) # the purple brush
