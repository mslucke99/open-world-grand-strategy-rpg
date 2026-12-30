class_name Cast extends RefCounted
## The people made by hand, where they are to be found. Each has a day of their own; you come up to them and talk, and what is said is in their file. See People.
const CUTS := {"short": Models.Cut.SHORT, "beard": Models.Cut.BEARD, "bald": Models.Cut.BALD, "long": Models.Cut.LONG, "braid": Models.Cut.BRAID, "scarf": Models.Cut.SCARF, "cap": Models.Cut.CAP}
var f: Node3D
var there := {}             # id -> Actor
var props := {}             # id -> what they have about them
var _t := 0.0

func _init(field: Node3D) -> void: f = field

## Makes this actor look like that. look: {as, skin, hair, cut, coat, trim, outfit, hat, age, tall, iris, wide, tool}
static func dress(a: Actor, look: Dictionary) -> void:
	var coat := Color(look.get("coat", "#6b5b48"))
	var trim := Color(look.get("trim", "#9a7b45"))
	var cut: int = CUTS.get(look.get("cut", "short"), Models.Cut.SHORT)
	var skin: int = int(look.get("skin", 0))
	var hair: int = int(look.get("hair", 0))
	if is_instance_valid(a.model): a.model.free()
	a.model = Models.person("civ", coat, trim, look.get("outfit", "plain"), Models.looks(skin, hair, cut))
	a.model.scale = Vector3.ONE * float(look.get("tall", 1.0))
	a.add_child(a.model)
	var spec := {"age": int(look.get("age", 30)), "trim": trim, "wide": look.get("wide", 1.0), "hat": look.get("hat", "")}
	if look.has("iris"): spec["iris"] = Color(look.iris)
	if look.has("grey"): spec["hair"] = Models.GREY.lerp(Models.HAIR[hair % 4], 1.0 - float(look.grey))
	Carved.on(a.model, spec)
