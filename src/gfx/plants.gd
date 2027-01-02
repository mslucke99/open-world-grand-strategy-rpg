class_name Plants extends RefCounted
## The plants that come in sets, one script here in plants/ and one in tools/blender/ for each. A set's KINDS say how many forms a
## kind has, how it is painted and the most triangles a form may have; its draw() is the plain drawing, for Light graphics and
## for what is further off. Close to you Flora.close() uses the part from Blender instead.
const SETS := {
	"glade": preload("res://src/gfx/plants/glade.gd"),
	"blooms": preload("res://src/gfx/plants/blooms.gd"),
	"copse": preload("res://src/gfx/plants/copse.gd"),
	"hedge": preload("res://src/gfx/plants/hedge.gd"),
	"mere": preload("res://src/gfx/plants/mere.gd"),
	"heath": preload("res://src/gfx/plants/heath.gd"),
	"wold": preload("res://src/gfx/plants/wold.gd"),
	"abroad": preload("res://src/gfx/plants/abroad.gd"),
}
static var _of := {} # kind -> [set, what its KINDS say]

static func known(kind: String) -> Array: # [] where no set has it
	if _of.is_empty():
		for name: String in SETS:
			for k: String in SETS[name].KINDS: _of[k] = [name, SETS[name].KINDS[k]]
	return _of.get(kind, [])

static func draw(b: MB, kind: String, variant: int, far: bool, r: RandomNumberGenerator) -> void:
	var q := known(kind)
	if not q.is_empty(): SETS[q[0]].draw(b, kind, variant, far, r)

static func close(b: MB, kind: String, variant: int) -> bool:
	var q := known(kind)
	return not q.is_empty() and Parts.add(b, q[0], Transform3D.IDENTITY, q[1].paint, kind + str(variant))
