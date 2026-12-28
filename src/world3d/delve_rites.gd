class_name DelveRites extends RefCounted
## A barrow's oath can be put to rest by visiting the chambers where it was first sworn.
const LORE := {
	"forecourt": ["Read the roll of the buried", "The forecourt names the folk buried here. The last name is marked with an empty bowl."],
	"offerings": ["Read the keeper's offering", "Fill the bowl for whoever has no one left to speak their name. Then return to the memorial."],
	"memorial": ["Say the names at the memorial", "The empty bowl and the names belong together. Look for the roll in the forecourt and the keeper's offering in the side gallery."],
}

static func furnish(dungeon: Node3D, role: String, center: Vector3) -> void:
	if not LORE.has(role): return
	var b := MB.new()
	var stone := b.surface(RegionalArt.material(RegionalArt.Surface.STONE, false))
	var theme: Color = DB.COLORS[dungeon.q.theme]
	var at := center + Vector3(1.8, 0, -1.7)
	stone.box(at + Vector3.UP * 0.51, Vector3(1.3, 1.02, 0.78), Color("#827e70"))
	stone.box(at + Vector3.UP * 1.06, Vector3(1.46, 0.16, 0.92), Color("#bcb5a0"))
	if role == "offerings":
		b.cyl(at + Vector3.UP * 1.14, 0.32, 0.20, 0.11, theme.darkened(0.40), 12)
		b.cyl(at + Vector3.UP * 1.25, 0.24, 0.24, 0.016, Color("#332c29"), 12)
	else:
		b.box(at + Vector3(0, 1.17, -0.12), Vector3(1.08, 0.12, 0.53), Color("#574f42"))
		for i in range(4):
			b.box(at + Vector3(0, 1.24, -0.28 + 0.10 * i), Vector3(0.78 - i * 0.12, 0.02, 0.025), Color("#d9c995"))
	var r := RandomNumberGenerator.new()
	r.seed = hash([dungeon.q.seed, role])
	Deeps.candles(b, at + Vector3(0.43, 1.14, 0.19), r, 4)
	dungeon.add_child(b.node())
	dungeon.props.append([at.x, at.z, 0.72])
	dungeon.lamp(at + Vector3.UP * 1.9, Color("#ffb66a"), 6.4, 1.4, true)
	var spot := {"pos": at + Vector3(0, 0, 1.3), "r": 2.5, "label": LORE[role][0], "rite": true}
	spot["do"] = _observe.bind(dungeon, role)
	dungeon.f.spots.append(spot)

static func _observe(dungeon: Node3D, role: String) -> void:
	var q: Dictionary = dungeon.q
	if q.cleared >= 0.0: return
	var read: Array = q.get_or_add("rites_read", [])
	if role != "memorial":
		if not read.has(role): read.append(role)
		G.say(LORE[role][1], Color.KHAKI)
		return
	if not ("forecourt" in read and "offerings" in read):
		G.say(LORE.memorial[1], Color.KHAKI)
		return
	q["quieted"] = true
	dungeon.f.clear_poi(q)
	for actor in dungeon.f.actors.duplicate():
		if actor.side == Actor.MONSTER: dungeon.f.remove(actor)
	for spot in dungeon.f.spots.duplicate():
		if spot.get("rite", false): dungeon.f.spots.erase(spot)
	G.say("When you speak the last name, the dead return to their graves.", Color.KHAKI)
	Sfx.play("faith")
