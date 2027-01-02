extends RefCounted
## The foxglove and the bush: the pattern for the other sets. See plants.gd. KINDS: how many forms, the colour of every slot
## (its alpha says what it is: see flora.gd), and the most triangles a form may have.
const KINDS := {
	"foxglove": {"forms": 2, "most": 1500, "paint": {
		"leaf": Color(0.33, 0.44, 0.24, Flora.REED), "leaf_high": Color(0.45, 0.54, 0.31, Flora.REED), "stem": Color(0.38, 0.45, 0.25, Flora.REED),
		"petal": Color(0.66, 0.30, 0.55, Flora.REED), "petal_low": Color(0.86, 0.64, 0.79, Flora.REED)}},
	"bush": {"forms": 2, "most": 3200, "paint": { # flora.gd mesh() has the plain one
		"bark": Color(0.30, 0.23, 0.17), "leaf_low": Color(0.18, 0.28, 0.13, Flora.LEAF), "leaf": Color(0.30, 0.41, 0.18, Flora.LEAF), "leaf_high": Color(0.42, 0.53, 0.24, Flora.LEAF),
		"petal": Color(0.88, 0.56, 0.62, Flora.LEAF), "heart": Color(0.90, 0.74, 0.34, Flora.LEAF)}},
}

static func draw(b: MB, _kind: String, variant: int, _far: bool, r: RandomNumberGenerator) -> void: # the foxglove
	var paint: Dictionary = KINDS.foxglove.paint
	for i in 7: # the rosette
		var d := Vector2.from_angle(i * 2.4)
		Flora.blade(b, Vector3.ZERO, d * 1.5, 0.22, 0.10, paint.leaf, paint.leaf_high)
	for q: Vector3 in [Vector3(0, 1.15, 0), Vector3(0.22, 0.85, 0.15), Vector3(-0.15, 0.70, 0.22)] if variant == 0 else [Vector3(0, 0.95, 0)]:
		var top := Vector3(q.x * 1.3, q.y, q.z * 1.3)
		var foot := Vector3(q.x * 0.3, 0, q.z * 0.3)
		Flora.limb(b, foot, top, 0.014, 0.005, paint.stem, 3)
		for k in 9: # the bells
			var at := foot.lerp(top, 0.44 + k * 0.055)
			var a := k * 2.4
			b.tri(at, at + Vector3(cos(a), -0.5, sin(a)) * (0.10 - k * 0.006), at + Vector3(cos(a + 0.9), -0.5, sin(a + 0.9)) * (0.10 - k * 0.006), at + Vector3.UP, paint.petal)
