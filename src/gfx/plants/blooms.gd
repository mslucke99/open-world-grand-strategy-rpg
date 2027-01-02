extends RefCounted
## The flowers of the meadows: poppy, oxeye daisy, cornflower, buttercup, cow parsley and thistle. See plants.gd. KINDS: how many forms,
## the colour of every slot (its alpha says what it is: see flora.gd), and the most triangles a form may have. All are over 25 cm tall, so all is REED.
const KINDS := {
	"poppy": {"forms": 2, "most": 720, "paint": {
		"leaf": Color(0.36, 0.45, 0.30, Flora.REED), "leaf_high": Color(0.47, 0.55, 0.37, Flora.REED), "stem": Color(0.44, 0.48, 0.34, Flora.REED),
		"petal": Color(0.82, 0.18, 0.13, Flora.REED), "petal_low": Color(0.52, 0.10, 0.09, Flora.REED), "heart": Color(0.12, 0.09, 0.09, Flora.REED),
		"seed": Color(0.56, 0.60, 0.46, Flora.REED)}},
	"oxeye": {"forms": 2, "most": 800, "paint": {
		"leaf": Color(0.33, 0.44, 0.24, Flora.REED), "leaf_high": Color(0.45, 0.56, 0.30, Flora.REED), "stem": Color(0.42, 0.50, 0.28, Flora.REED),
		"petal": Color(0.94, 0.93, 0.87, Flora.REED), "petal_low": Color(0.80, 0.84, 0.72, Flora.REED), "heart": Color(0.95, 0.76, 0.22, Flora.REED)}},
	"cornflower": {"forms": 1, "most": 720, "paint": {
		"leaf": Color(0.36, 0.44, 0.38, Flora.REED), "leaf_high": Color(0.46, 0.54, 0.46, Flora.REED), "stem": Color(0.40, 0.46, 0.36, Flora.REED),
		"petal": Color(0.22, 0.40, 0.80, Flora.REED), "petal_low": Color(0.30, 0.26, 0.60, Flora.REED), "heart": Color(0.44, 0.22, 0.50, Flora.REED),
		"seed": Color(0.30, 0.40, 0.28, Flora.REED)}},
	"buttercup": {"forms": 1, "most": 640, "paint": {
		"leaf": Color(0.30, 0.44, 0.20, Flora.REED), "leaf_high": Color(0.42, 0.54, 0.26, Flora.REED), "stem": Color(0.36, 0.46, 0.24, Flora.REED),
		"petal": Color(0.98, 0.82, 0.20, Flora.REED), "petal_low": Color(0.86, 0.62, 0.14, Flora.REED), "heart": Color(0.74, 0.55, 0.14, Flora.REED)}},
	"parsley": {"forms": 2, "most": 1280, "paint": {
		"leaf": Color(0.30, 0.45, 0.22, Flora.REED), "leaf_high": Color(0.42, 0.55, 0.28, Flora.REED), "stem": Color(0.43, 0.55, 0.28, Flora.REED),
		"petal": Color(0.93, 0.93, 0.85, Flora.REED), "petal_low": Color(0.76, 0.82, 0.68, Flora.REED)}},
	"thistle": {"forms": 1, "most": 1120, "paint": {
		"leaf": Color(0.30, 0.42, 0.22, Flora.REED), "leaf_high": Color(0.40, 0.52, 0.28, Flora.REED), "leaf_low": Color(0.22, 0.32, 0.17, Flora.REED),
		"stem": Color(0.36, 0.44, 0.24, Flora.REED), "seed": Color(0.38, 0.48, 0.26, Flora.REED), "heart": Color(0.56, 0.30, 0.58, Flora.REED)}},
}

static func draw(b: MB, kind: String, variant: int, _far: bool, r: RandomNumberGenerator) -> void: # the plain drawing of each kind
	match kind:
		"poppy": _poppy(b, variant)
		"oxeye": _oxeye(b, variant)
		"cornflower": _cornflower(b)
		"buttercup": _buttercup(b)
		"parsley": _parsley(b, variant)
		"thistle": _thistle(b)

# The stalks of a clump, the same rule as clump() in tools/blender/blooms.py: [angle, distance of the foot, length, rise, droop].
static func _clump(form: int, n: int, far0: float, spread: float, rise0: float) -> Array:
	var out := []
	for k in n:
		var a: float = form * 0.9 + k * 2.3999632
		var r: float = 0.02 + 0.05 * fposmod(k * 0.37 + form * 0.3, 1.0)
		var far: float = far0 + spread * fposmod(k * 0.61 + form * 0.5, 1.0)
		var rise: float = rise0 - 0.12 * fposmod(k * 0.53, 1.0)
		out.append([a, r, far, rise, 0.0])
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

static func _poppy(b: MB, variant: int) -> void:
	var paint: Dictionary = KINDS.poppy.paint
	for k in 4: # the leaves, low down
		Flora.blade(b, Vector3.ZERO, Vector2.from_angle(k * 1.6 + variant), 0.2, 0.07, paint.leaf, paint.leaf_high)
	for i in 8:
		var s: Array = _clump(variant, 8, 0.38, 0.14, 1.30)[i]
		var foot := _foot(s[0], s[1])
		var top: Vector3 = foot + _way(s[0], s[3]) * s[2]
		Flora.limb(b, foot, top, 0.0045, 0.003, paint.stem, 3)
		if i == 5: # a bud on a hook
			var head: Vector3 = top + Vector3(cos(s[0]) * 0.14, -0.10, sin(s[0]) * 0.14)
			Flora.limb(b, top, head, 0.003, 0.0025, paint.stem, 3)
			b.tri(head, head + Vector3(0.0, -0.03, 0.01), head + Vector3(0.008, -0.025, 0.0), head + Vector3.UP * 0.01, paint.leaf)
		elif i == 7: # a pod
			b.tri(top, top + Vector3(0.009, 0.026, 0.0), top + Vector3(-0.009, 0.026, 0.0), top + Vector3(0.0, 0.012, 0.01), paint.seed)
		else:
			_flower(b, top, 8, 0.055, paint.petal, s[0], 0.9)

static func _oxeye(b: MB, variant: int) -> void:
	var paint: Dictionary = KINDS.oxeye.paint
	for i in 2: # the spoon-shaped leaves at the foot
		Flora.blade(b, Vector3.ZERO, Vector2.from_angle(i * 2.4 + variant), 0.1, 0.04, paint.leaf, paint.leaf_high)
	for s: Array in _clump(variant, 8, 0.42, 0.18, 1.32):
		var foot := _foot(s[0], s[1])
		var top: Vector3 = foot + _way(s[0], s[3]) * s[2]
		Flora.limb(b, foot, top, 0.0035, 0.0024, paint.stem, 3)
		_flower(b, top + Vector3.UP * 0.01, 6, 0.045, paint.petal, s[0], 0.45)

static func _cornflower(b: MB) -> void:
	var paint: Dictionary = KINDS.cornflower.paint
	for i in 3: # the narrow leaves at the foot
		Flora.blade(b, Vector3.ZERO, Vector2.from_angle(i * 2.1), 0.14, 0.03, paint.leaf, paint.leaf_high)
	for s: Array in _clump(0, 7, 0.45, 0.12, 1.25):
		var foot := _foot(s[0], s[1])
		var top: Vector3 = foot + _way(s[0], s[3]) * s[2]
		Flora.limb(b, foot, top, 0.0035, 0.0025, paint.stem, 3)
		_flower(b, top + Vector3.UP * 0.01, 5, 0.034, paint.petal, 0.3, 0.7)
		b.tri(top, top + Vector3(0.005, -0.016, 0.0), top + Vector3(-0.005, -0.016, 0.0), top + Vector3.DOWN * 0.02, paint.leaf)

static func _buttercup(b: MB) -> void:
	var paint: Dictionary = KINDS.buttercup.paint
	for i in 1: # leaves cut in three, at the foot
		var a: float = i * 2.4
		for da: float in [-0.75, 0.0, 0.75]:
			Flora.blade(b, _foot(a, 0.03), Vector2.from_angle(a + da), 0.1 * (0.8 if da else 1.0), 0.024, paint.leaf, paint.leaf_high)
	for s: Array in _clump(0, 10, 0.34, 0.08, 1.25):
		var foot := _foot(s[0], s[1])
		var top: Vector3 = foot + _way(s[0], s[3]) * s[2]
		Flora.limb(b, foot, top, 0.0028, 0.0018, paint.stem, 3)
		_flower(b, top + Vector3.UP * 0.006, 5, 0.0225, paint.petal, s[0], 0.6)

static func _parsley(b: MB, variant: int) -> void:
	var paint: Dictionary = KINDS.parsley.paint
	for i in 2: # the big ferny leaves, low down
		Flora.blade(b, Vector3.ZERO, Vector2.from_angle(i * 2.4 + variant), 0.24, 0.12, paint.leaf, paint.leaf_high)
	for s: Array in _clump(variant, 4, 0.50, 0.08, 1.30):
		var foot := _foot(s[0], s[1])
		var top: Vector3 = foot + _way(s[0], s[3]) * s[2]
		Flora.limb(b, foot, top, 0.0065, 0.004, paint.stem, 3)
		for sg: float in [-1.0, 1.0]: # the fork, and a flat white head at the end of each arm
			var end: Vector3 = top + _way(s[0] + sg * 0.5, 1.0) * 0.28
			Flora.limb(b, top, end, 0.004, 0.0025, paint.stem, 3)
			_flower(b, end + Vector3.UP * 0.02, 5, 0.065, paint.petal, s[0], 0.25)

static func _thistle(b: MB) -> void:
	var paint: Dictionary = KINDS.thistle.paint
	for k in 3: # the long wavy leaves, low down
		Flora.blade(b, Vector3.ZERO, Vector2.from_angle(k * 2.4), 0.26, 0.07, paint.leaf, paint.leaf_high)
	for s: Array in _clump(0, 5, 0.50, 0.15, 1.35):
		var foot := _foot(s[0], s[1])
		var top: Vector3 = foot + _way(s[0], s[3]) * s[2]
		Flora.limb(b, foot, top, 0.009, 0.005, paint.stem, 3)
		# a round spiny knob: a ring of six and a point above and below
		var ring: Array = []
		for i in 6:
			var q := TAU * i / 6.0
			ring.append(top + Vector3(cos(q) * 0.03, 0.0, sin(q) * 0.03))
		for i in 6:
			b.tri(ring[i], ring[(i + 1) % 6], top + Vector3.UP * 0.04, top, paint.seed)
			b.tri(ring[i], ring[(i + 1) % 6], top + Vector3.DOWN * 0.02, top, paint.seed)
		b.tri(top + Vector3.UP * 0.04, top + Vector3(0.012, 0.09, 0.0), top + Vector3(-0.012, 0.09, 0.0), top + Vector3.DOWN * 0.01, paint.heart)
