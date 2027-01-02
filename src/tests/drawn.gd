extends RefCounted
## Things that are drawn in code and have, or are to have, a part from Blender in their place: one list, used twice.
## --test=alike checks that the part takes the room of the drawing it replaces. tools/blender/sheet.gd takes pictures of both.
## A line: "name": [set (the .glb under assets/parts/fine), objects it must have, most triangles of one object, how it is drawn].
const CLOTH := Color(0.55, 0.24, 0.20)
const MARK := Color(0.75, 0.62, 0.24)

static func list() -> Dictionary:
	var o := Vector3.ZERO
	var flat := func(_q: Vector3) -> float: return 0.0
	return {
		"spears": ["camp", ["spears"], 1500, func(b: MB, _r): Sites.spears(b, o, 0.0)],
		"shields": ["camp", ["shield_rail", "shield"], 1500, func(b: MB, _r): Sites.shields(b, o, 0.0, CLOTH, MARK)],
		"fire": ["camp", ["fire"], 2000, func(b: MB, _r): Sites.fire(b, o, false)],
		"pot": ["camp", ["fire_pot"], 1500, func(b: MB, _r): Sites.fire(b, o, true)],
		"target": ["camp", ["target"], 1500, func(b: MB, _r): Sites.target(b, o, 0.0)],
		"gabion": ["camp", ["gabion"], 1200, func(b: MB, _r): Sites.gabion(b, o, 1.0)],
		"skull": ["delve", ["skull"], 900, func(b: MB, _r): Deeps.skull(b, o, 0.0, 1.0)],
		"bones": ["delve", ["bone"], 200, func(b: MB, r): Deeps.bones(b, o, r, 3)],
		"urns": ["delve", ["urn"], 700, func(b: MB, r): Deeps.urns(b, o, Color(0.5, 0.42, 0.34), r)],
		"bed": ["delve", ["bandit_bed"], 1500, func(b: MB, _r): Deeps.bed(b, o, 0.0, Color(0.40, 0.17, 0.14))],
		"warden": ["delve", ["warden"], 2500, func(b: MB, _r): Deeps.warden(b, b, o, 0.0, Color(0.45, 0.44, 0.42), Color(0.4, 0.8, 1.0))],
		"basket": ["delve", ["fire_basket"], 900, func(b: MB, _r): Deeps.basket(b, Vector3(0, 3.4, 0))],
		"sconce": ["delve", ["sconce"], 500, func(b: MB, _r): Deeps.sconce(b, Vector3(0, 1.9, 0), Vector3.BACK)],
		"figure": ["holy", ["figure"], 3000, func(b: MB, _r): Marvels.figure(b, o, Color(0.66, 0.64, 0.58))],
		"offering": ["holy", ["offering"], 900, func(b: MB, _r): Marvels.offering(b, o)],
		"vertebra": ["holy", ["vertebra"], 700, func(b: MB, _r): Marvels.vertebra(b, o, Color(0.80, 0.76, 0.66))],
		"great_skull": ["holy", ["great_skull"], 7000, func(b: MB, r): Marvels.great_skull(b, o, Color(0.80, 0.76, 0.66), r)],
		"armchairs": ["home", ["armchair", "side_table"], 1500, func(b: MB, r): Furnish.draw("armchairs", b, o, 0.0, 2.0, 1.5, r, {})],
		"lectern": ["home", ["lectern"], 1500, func(b: MB, r): Furnish.draw("lectern", b, o, 0.0, 1.0, 1.0, r, {})],
		"poorbox": ["home", ["poorbox"], 900, func(b: MB, r): Furnish.draw("poorbox", b, o, 0.0, 0.5, 0.5, r, {})],
		"forge": ["home", ["anvil"], 1500, func(b: MB, r): Furnish.draw("forge", b, o, 0.0, 2.0, 1.5, r, {})],
		"vault": ["home", ["vault_door"], 2500, func(b: MB, r): Furnish.draw("vault", b, o, 0.0, 2.0, 1.0, r, {})],
		"bales": ["home", ["bale"], 900, func(b: MB, r): Furnish.draw("bales", b, o, 0.0, 2.0, 2.0, r, {})],
		"brazier": ["yard", ["brazier"], 1200, func(b: MB, _r): Dressing.brazier(b, o, 1.0)],
		"sails": ["yard", ["sails"], 2500, func(b: MB, _r): Dressing.sails(b)],
		"lantern": ["yard", ["lantern"], 500, func(b: MB, _r): preload("res://src/gfx/regional_building.gd").lantern(b, o, 0.0)],
		"oak0": ["leafy", ["oak0"], 4000, func(b: MB, _r): _tree(b, "oak", 0)],
		"oak1": ["leafy", ["oak1"], 4000, func(b: MB, _r): _tree(b, "oak", 1)],
		"birch0": ["leafy", ["birch0"], 4000, func(b: MB, _r): _tree(b, "birch", 0)],
		"birch1": ["leafy", ["birch1"], 4000, func(b: MB, _r): _tree(b, "birch", 1)],
		"apple0": ["leafy", ["apple0"], 4000, func(b: MB, _r): _tree(b, "apple", 0)],
		"spruce0": ["needled", ["spruce0"], 4000, func(b: MB, _r): _tree(b, "spruce", 0)],
		"spruce1": ["needled", ["spruce1"], 4000, func(b: MB, _r): _tree(b, "spruce", 1)],
		"pine0": ["needled", ["pine0"], 4000, func(b: MB, _r): _tree(b, "pine", 0)],
	}.merged(_beasts()).merged(_plants())

static func _beasts() -> Dictionary: # the small beasts of critters.gd, which face -z
	var all := {}
	for kind: String in ["hen", "cat", "dog", "sheep", "goat", "cow", "deer", "rabbit"]:
		all[kind] = ["critters", [kind + "_body", kind + "_head"] + ([] if kind == "rabbit" else [kind + "_legs"]), 1400, func(b: MB, _r):
			Critters._meshes.clear() # one is kept, whichever way it was drawn
			var a := Critters.mesh(kind, 0).surface_get_arrays(0)
			Critters._meshes.clear()
			b.v.append_array(a[Mesh.ARRAY_VERTEX])
			b.n.append_array(a[Mesh.ARRAY_NORMAL])
			b.c.append_array(a[Mesh.ARRAY_COLOR])]
	return all

static func _plants() -> Dictionary: # every form of every plant that comes in a set
	var all := {}
	for set_name: String in Plants.SETS:
		var kinds: Dictionary = Plants.SETS[set_name].KINDS
		for kind: String in kinds: for i: int in kinds[kind].forms:
			all[kind + str(i)] = [set_name, [kind + str(i)], kinds[kind].most, func(b: MB, _r): _tree(b, kind, i)]
	return all

static func _tree(b: MB, kind: String, variant: int) -> void: # the one close to you, or the one further off
	if Parts.on and Flora.close_into(b, kind, variant): return
	var a := Flora.mesh(kind, variant).surface_get_arrays(0)
	b.v.append_array(a[Mesh.ARRAY_VERTEX])
	b.n.append_array(a[Mesh.ARRAY_NORMAL])
	b.c.append_array(a[Mesh.ARRAY_COLOR])

static func look_of(name: String, b: MB) -> Mesh: # for a picture of it
	var m := b.mesh()
	if list()[name][0] in ["leafy", "needled"] or Plants.SETS.has(list()[name][0]): m.surface_set_material(0, Flora.material())
	return m

static func draw(name: String, with_parts: bool) -> Array: # [what was drawn, where the dice stand afterwards]
	var was := Parts.on
	Parts.on = with_parts
	var b := MB.new()
	var r := RandomNumberGenerator.new()
	r.seed = 4
	(list()[name][3] as Callable).call(b, r)
	Parts.on = was
	return [b, r.state]

static func corners(b: MB) -> PackedVector3Array: # everything drawn, whatever it is made of
	var all := b.v.duplicate()
	for k in b._tiles: if k[0] != Dressing.pool(): all.append_array(b._tiles[k].v) # but for the light that lies on the ground
	return all

static func around(b: MB) -> AABB:
	var all := corners(b)
	var box := AABB(all[0], Vector3.ZERO)
	for p in all: box = box.expand(p)
	return box

static func _turned() -> Dictionary: # drawn a quarter turn round, and far from as wide as they are deep
	var o := Vector3.ZERO
	return {
		"awning": ["siege", func(b: MB, _r): Sites.awning(b, o, PI / 2, 6.0, 1.6, CLOTH)],
		"woodpile": ["outdoor", func(b: MB, _r): Dressing.woodpile(b, o, PI / 2, 4.0)],
		"flowerbox": ["outdoor", func(b: MB, _r): Dressing.flowerbox(b, o, PI / 2, 2.4, CLOTH)],
		"fence": ["outdoor", func(b: MB, _r): Dressing.fence(b, o, Vector3(0, 0, 2.9))],
		"bales": ["home", func(b: MB, r): Furnish.draw("bales", b, o, PI / 2, 3.0, 1.2, r, {})]}

static func check() -> void:
	var was := Look.level
	Look.level = 2
	var bad := 0
	for name: String in list():
		var line: Array = list()[name]
		var made := Parts.file(line[0])
		if made.is_empty():
			print("alike %s: no %s.glb yet" % [name, line[0]])
			continue
		var wrong := []
		for object: String in line[1]:
			if not made.has(object):
				wrong.append("%s.glb has no object %s" % [line[0], object])
				continue
			var n := 0
			for s: Dictionary in made[object]:
				n += s.v.size() / 3
				if not Parts.PAINT.has(s.slot): wrong.append("nobody paints the slot %s" % s.slot)
			if n > line[2]: wrong.append("%s has %d triangles, more than %d" % [object, n, line[2]])
		var code := draw(name, false)
		var part := draw(name, true)
		if code[1] != part[1]: wrong.append("the dice stand elsewhere afterwards: every r. call must still be made, in the same order")
		if corners(code[0]) == corners(part[0]): wrong.append("the part is not used: both ways draw the same")
		var a := around(code[0])
		var b := around(part[0])
		var slack := maxf(0.04, a.get_longest_axis_size() * (0.3 if Plants.SETS.has(line[0]) else 0.05)) # a plant may spread a little
		if not a.grow(slack).encloses(b) or not b.grow(slack).encloses(a): wrong.append("it takes other room than the drawing: %s, and the drawing %s" % [b, a])
		print("alike %s: %d triangles in code, %d with the part%s" % [name, corners(code[0]).size() / 3, corners(part[0]).size() / 3, "" if wrong.is_empty() else " | FAIL: " + "; ".join(wrong)])
		bad += wrong.size()
	var turned := _turned()
	for name: String in turned: # a part that is stretched to fit must be stretched along itself, whichever way it faces
		if Parts.file(turned[name][0]).is_empty(): continue
		var boxes := []
		for with_parts in [false, true]:
			var b := MB.new()
			var r := RandomNumberGenerator.new()
			r.seed = 7
			Look.level = 2 if with_parts else 0
			turned[name][1].call(b, r)
			boxes.append(around(b))
		Look.level = 2
		var off := maxf((boxes[0].size - boxes[1].size).abs().x, (boxes[0].size - boxes[1].size).abs().z)
		if off > 0.3:
			print("alike %s, turned: FAIL: %s, and the drawing %s" % [name, boxes[1], boxes[0]])
			bad += 1
	Look.level = 0 # Light draws every one of them in code
	for name: String in list(): assert(Parts.file(list()[name][0]).is_empty(), "%s has a plain set" % name)
	Look.level = was
	assert(bad == 0, "%d things are wrong with the parts" % bad)
	print("alike ok")
