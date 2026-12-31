class_name Figures extends RefCounted
## People put together from the pieces in assets/parts/fine/folk.glb (tools/blender/folk.py): garments, limbs, heads, hair and hats,
## painted as Models._human and Carved paint theirs. Only Balanced and Rich graphics have them. Where the file is missing,
## there() is false and those two draw people in code, as they always did.

static func there() -> bool: return not Parts.file("folk").is_empty()

static func _paint(skin: Color, hair: Color, cloth: Color, accent: Color, hose := Color(0.25, 0.26, 0.28), iris := Color(0.30, 0.24, 0.16)) -> Dictionary:
	return {"skin": skin, "hair": hair, "coat": cloth, "trim": accent, "hose": hose, "cloak": cloth.lightened(0.16),
		"lip": skin.lerp(Color(0.66, 0.26, 0.22), 0.36), "iris": iris, "steel": Models.STEEL, "leather": Models.LEATHER, "brass": Models.BRASS, "linen": Models.LINEN, "wood": Models.WOOD}

static func _bit(m: MB, what: String, paint: Dictionary, at := Vector3.ZERO, s := Vector3.ONE) -> void:
	Parts.add(m, "folk", Transform3D(Basis.from_scale(s), at), paint, what)

## Hair and hat for a head, about the neck. hat: "", "kettle", "hood", "straw" or "old".
static func _head(m: MB, paint: Dictionary, cut: int, hat: String, at := Vector3.ZERO) -> void:
	var bit := func(what: String, col := paint) -> void: _bit(m, what, col, at)
	match cut:
		Models.Cut.LONG: bit.call("h_long")
		Models.Cut.BRAID: bit.call("h_braid")
		Models.Cut.SCARF: bit.call("h_scarf")
		Models.Cut.BALD: bit.call("h_bald")
		_:
			if hat in ["straw", "kettle"] or cut in [Models.Cut.CAP, Models.Cut.STRAW]: bit.call("h_under")
			elif hat == "": bit.call("h_short")
	if cut == Models.Cut.CAP and hat == "": bit.call("cap")
	if cut == Models.Cut.BEARD or cut == Models.Cut.BALD: bit.call("beard")
	match hat:
		"kettle": bit.call("kettle")
		"hood": bit.call("hood")
		"straw":
			var straw := paint.duplicate()
			straw.trim = (paint.trim as Color).darkened(0.2)
			bit.call("strawhat", straw)
		"old": bit.call("oldhelm")

## The pieces of Models._human, in the same shape. who: {skin, hair, cut, dark, sleeve}.
static func human(look: String, cloth: Color, accent: Color, outfit: String, who: Dictionary, bow: bool, charm: bool) -> Dictionary:
	var near := look == "civ"
	var cut: int = who.cut
	var civilian := look == "civ"
	var skirted := civilian and cut in [Models.Cut.LONG, Models.Cut.BRAID, Models.Cut.SCARF]
	var plate := outfit == "plate" or look in ["knight", "shield"]
	var robes := outfit == "robe" or look in ["staff", "wraith"]
	var hood := robes or look == "dagger" or outfit == "wool"
	var helmet := look in ["spear", "knight", "shield", "lance", "sword"]
	var straw := not helmet and (outfit == "field" and cut != Models.Cut.SCARF or cut == Models.Cut.STRAW)
	var paint := _paint(who.skin, who.hair, cloth, accent, who.dark)

	var b := MB.new()
	_bit(b, "plate" if plate else "torso", paint)
	if skirted: _bit(b, "skirt", paint)
	if robes: _bit(b, "robe", paint)
	if outfit == "apron": _bit(b, "apron", paint)
	elif outfit == "field": _bit(b, "sash", paint)
	elif not civilian and not plate: _bit(b, "strap", paint)
	if hood: _bit(b, "cowl", paint)
	if look == "player" or look == "knight" or outfit == "wool":
		var caped := paint.duplicate()
		if not civilian: caped.cloak = accent.darkened(0.24)
		caped.trim = accent.lightened(0.12)
		_bit(b, "cape", caped)
	if charm: _bit(b, "charm", paint)
	if bow or look == "bow": _bit(b, "quiver", paint)

	var head := MB.new() if near else b
	var at := Vector3.ZERO if near else Carved.NECK
	_bit(head, "farface", paint, at)
	var hooded := paint.duplicate()
	hooded.trim = who.dark
	if helmet:
		_bit(head, "h_under", paint, at)
		_bit(head, "helm", paint, at)
		if look == "knight": _bit(head, "crest", paint, at)
		if cut == Models.Cut.BEARD or cut == Models.Cut.BALD: _bit(head, "beard", paint, at)
	elif hood: _head(head, hooded, cut, "hood", at)
	else: _head(head, paint, cut, "straw" if straw else "", at)

	var leg := MB.new()
	_bit(leg, "leg_plate" if plate else "leg", paint)
	var sleeved := paint.duplicate()
	sleeved.coat = who.sleeve
	var arms := [MB.new(), MB.new()]
	var kind := "armp" if plate else "armr" if robes else "arm"
	_bit(arms[0], kind + "_l", sleeved)
	_bit(arms[1], kind + "_r", sleeved)
	var basket := civilian and cut == Models.Cut.SCARF
	if basket: _bit(arms[0], "basket", _fruit(paint))
	var weapon_look: String = {"knight": "sword", "shield": "sword", "militia": "sword", "axe1": "hatchet"}.get(look, look)
	Models.weapon(arms[1], weapon_look, accent)
	if look in ["shield", "knight", "sword"]: Models._shield(arms[0], accent, 2 if look == "shield" else 1 if look == "knight" else 0)

	var legs := leg.mesh()
	var parts := {"body": [b.mesh(), Vector3.ZERO], "leg_l": [legs, Vector3(-0.135, 0.80, 0)], "leg_r": [legs, Vector3(0.135, 0.80, 0)],
		"arm_l": [arms[0].mesh(), Vector3(-0.304, 1.403, 0)], "arm_r": [arms[1].mesh(), Vector3(0.304, 1.403, 0)]}
	if near:
		for k in ["arm_l", "arm_r"]: parts[k].append({"sleeve": who.sleeve, "skin": who.skin, "robes": robes, "basket": k == "arm_l" and basket, "bare": outfit == "apron"})
		parts["head"] = [head.mesh(), Carved.NECK, {"skin": who.skin, "hair": who.hair, "cut": cut, "trim": accent, "age": 58 if who.grey else 30, "hat": "straw" if straw else "hood" if hood else ""}]
	return parts

static func _fruit(paint: Dictionary) -> Dictionary:
	var col := paint.duplicate()
	col.merge({"dye": Color(0.72, 0.22, 0.15), "glass": Color(0.40, 0.48, 0.20), "straw": Color(0.68, 0.53, 0.30)}, true)
	return col

## Carved's face, for somebody close enough to be looked at: the same answer as Carved._make.
static func carved(q: Dictionary) -> Dictionary:
	var skin: Color = q.get("skin", Models.SKINS[0])
	var hair: Color = q.get("hair", Models.HAIR[0])
	var age: int = q.get("age", 30)
	var cut: int = q.get("cut", Models.Cut.SHORT)
	var paint := _paint(skin, hair, Color.GRAY, q.get("trim", Color(0.5, 0.35, 0.25)), Color.BLACK, q.get("iris", Color(0.30, 0.24, 0.16)))
	var wide: float = q.get("wide", 1.0)
	var shape := Vector3(wide * (0.93 if age < 15 else 1.0), 1.0, 1.0)
	var m := MB.new()
	_bit(m, "face", paint, Vector3.ZERO, shape)
	if age > 50: _bit(m, "lines", paint, Vector3.ZERO, shape)
	_head(m, paint, cut, q.get("hat", ""))
	var out := {"head": m.mesh(), "lids_at": Vector3(0, Carved.EYE.y + 0.0125, Carved.EYE.z - 0.0055)}
	for what in ["lids", "brow_l", "brow_r"]:
		var piece := MB.new()
		var tone := paint
		if cut == Models.Cut.BALD and what != "lids":
			tone = paint.duplicate()
			tone.hair = hair.lightened(0.05)
		_bit(piece, what, tone)
		out[what] = piece.mesh()
	for s in [-1, 1]: out["brow_l_at" if s < 0 else "brow_r_at"] = Vector3(Carved.EYE.x * s, Carved.EYE.y + 0.033, Carved.EYE.z - 0.010)
	return out

## Something held, from assets/parts/fine/arms.glb (tools/blender/arms.py), with the hand at `at`. False if there is none
## modelled, so that Models draws it. Where the better grades have pieces of their own the name carries the number.
static func held(m: MB, what: String, accent: Color, grade := 0, at := Vector3(0, -0.64, 0)) -> bool:
	var set_ := Parts.file("arms")
	if set_.is_empty(): return false
	var named := what + str(clampi(grade, 0, 2))
	while not set_.has(named) and named != what: # a tome stops improving before a sword does
		named = what + str(int(named.right(1)) - 1) if named.right(1) > "0" else what
	return Parts.add(m, "arms", Transform3D(Basis.IDENTITY, at), {"trim": accent, "wood": Models.WOOD, "steel": Models.STEEL,
		"leather": Models.LEATHER, "brass": Models.BRASS, "linen": Models.LINEN}, named)

## The things that are fought, in the shape Models._beast, _bones, _wraith and _troll give them, from
## assets/parts/fine/beasts.glb (tools/blender/beasts.py). Their lights are drawn here, where the heads are.
static func monster(look: String, col: Color, accent: Color, variant: int) -> Dictionary:
	var made := func(what: String, paint: Dictionary, m := MB.new()) -> ArrayMesh:
		Parts.add(m, "beasts", Transform3D.IDENTITY, paint, what)
		return m.mesh()
	var m := MB.new()
	match look:
		"wolf":
			var paint := {"coat": col, "hair": col.darkened(0.45), "linen": col.lerp(Color(0.72, 0.68, 0.62), 0.42), "dye": Color(0.55, 0.18, 0.16)}
			var eyes := m.surface(Deeps.glowing(Color(1.0, 0.78, 0.25), 1.6))
			for s in [-1, 1]: eyes.ball(Vector3(0.068 * s, 1.108, -0.872), 0.018, Color.WHITE, 0.8, 6)
			var fore: ArrayMesh = made.call("wolffore", paint)
			var hind: ArrayMesh = made.call("wolfhind", paint)
			return {"body": [made.call("wolf", paint, m), Vector3.ZERO], "tail": [made.call("wolftail", paint), Vector3(0, 0.80, 0.58)],
				"leg_l": [fore, Vector3(-0.125, 0.62, -0.38)], "leg_r": [fore, Vector3(0.125, 0.62, -0.38)],
				"hind_l": [hind, Vector3(-0.115, 0.62, 0.44)], "hind_r": [hind, Vector3(0.115, 0.62, 0.44)]}
		"spider":
			var paint := {"coat": col, "dye": Color(0.62, 0.20, 0.14)}
			var eyes := m.surface(Deeps.glowing(Color(1.0, 0.16, 0.08), 1.6))
			for s in [-1, 1]: eyes.ball(Vector3(0.065 * s, 0.548, -0.488), 0.045, Color.WHITE, 1.0, 8).ball(Vector3(0.150 * s, 0.556, -0.418), 0.030, Color.WHITE, 1.0, 6)
			return {"body": [made.call("spider", paint, m), Vector3.ZERO],
				"leg_l": [made.call("spiderlegs0", paint), Vector3(0, 0.40, 0)], "leg_r": [made.call("spiderlegs1", paint), Vector3(0, 0.40, 0)]}
		"bones":
			var paint := {"bone": Color(0.80, 0.76, 0.62), "coat": accent.darkened(0.45).lerp(Color(0.25, 0.23, 0.19), 0.5), "leather": Models.LEATHER, "steel": Models.STEEL}
			var eyes := m.surface(Deeps.glowing(Color(0.45, 0.95, 0.70), 1.8))
			for s in [-1, 1]: eyes.ball(Vector3(0.047 * s, 1.662, -0.116), 0.011, Color.WHITE, 1.0, 6)
			Parts.add(m, "beasts", Transform3D.IDENTITY, paint, "skeleton")
			if variant % 2 == 0: Parts.add(m, "beasts", Transform3D.IDENTITY, paint, "cap")
			var leg: ArrayMesh = made.call("boneleg", paint)
			var armed := MB.new()
			Models.weapon(armed, "sword", Color(0.45, 0.33, 0.24))
			return {"body": [m.mesh(), Vector3.ZERO], "leg_l": [leg, Vector3(-0.115, 0.80, 0)], "leg_r": [leg, Vector3(0.115, 0.80, 0)],
				"arm_l": [made.call("bonearm", paint), Vector3(-0.304, 1.403, 0)], "arm_r": [made.call("bonearm", paint, armed), Vector3(0.304, 1.403, 0)]}
		"wraith":
			var paint := {"coat": col, "steel": Models.STEEL}
			var cold := m.surface(Deeps.glowing(Color(0.45, 0.92, 1.0), 2.2))
			for s in [-1, 1]: cold.ball(Vector3(0.045 * s, 1.655, -0.104), 0.018, Color.WHITE, 0.7, 8)
			var arm := MB.new()
			var hand := arm.surface(Deeps.glowing(Color(0.45, 0.92, 1.0), 1.1))
			for k in 4: # long fingers, two joints and a nail
				var x := (k - 1.5) * 0.026
				Models._rod(hand, Vector3(x, -0.56, -0.01), Vector3(x * 1.5, -0.67, -0.04), 0.014, 0.010, Color.WHITE, 5)
				Models._rod(hand, Vector3(x * 1.5, -0.67, -0.04), Vector3(x * 1.7, -0.76 - 0.02 * (k % 2), -0.09), 0.010, 0.002, Color.WHITE, 5)
			Models._rod(hand, Vector3(-0.045, -0.57, -0.01), Vector3(-0.085, -0.66, -0.07), 0.014, 0.003, Color.WHITE, 5)
			var sleeve: ArrayMesh = made.call("shroudarm", paint, arm)
			var trail: ArrayMesh = made.call("wisp", paint)
			return {"body": [made.call("wraith", paint, m), Vector3.ZERO], "leg_l": [trail, Vector3(-0.10, 0.80, 0.04)], "leg_r": [trail, Vector3(0.10, 0.80, 0.04)],
				"arm_l": [sleeve, Vector3(-0.304, 1.403, 0)], "arm_r": [sleeve, Vector3(0.304, 1.403, 0)]}
		"troll":
			var paint := {"skin": Color(0.45, 0.50, 0.36), "blush": Color(0.60, 0.60, 0.44), "iris": Color(0.30, 0.42, 0.17), "bone": Color(0.86, 0.82, 0.68),
				"hair": Color(0.22, 0.20, 0.14), "coat": col, "leather": Models.LEATHER, "steel": Models.STEEL}
			var eyes := m.surface(Deeps.glowing(Color(1.0, 0.70, 0.20), 1.4))
			for s in [-1, 1]: eyes.ball(Vector3(0.066 * s, 1.500, -0.380), 0.018, Color.WHITE, 0.8, 6)
			var leg: ArrayMesh = made.call("trollleg", paint)
			var armed := MB.new()
			Models.weapon(armed, "club", col)
			return {"body": [made.call("troll", paint, m), Vector3.ZERO], "leg_l": [leg, Vector3(-0.17, 0.80, 0)], "leg_r": [leg, Vector3(0.17, 0.80, 0)],
				"arm_l": [made.call("trollarm", paint), Vector3(-0.41, 1.34, 0)], "arm_r": [made.call("trollarm", paint, armed), Vector3(0.41, 1.34, 0)]}
	return {}

## The pieces of Models._horse, in the same shape, from assets/parts/fine/horse.glb (tools/blender/horse.py).
static func horse(coat: Color, accent: Color, war: bool, variant: int) -> Dictionary:
	var paint := {"coat": coat, "hair": coat.darkened(0.63), "hose": Models.LINEN.darkened(0.21) if variant == 1 else coat.darkened(0.4), "trim": accent,
		"leather": Models.LEATHER, "brass": Models.BRASS, "steel": Models.STEEL, "linen": Models.LINEN}
	var made := func(pieces: Array) -> ArrayMesh:
		var m := MB.new()
		for what: String in pieces: Parts.add(m, "horse", Transform3D.IDENTITY, paint, what)
		return m.mesh()
	var carried := ["body", "war", "chanfron"] if war else ["body", "bags"]
	if variant % 2 == 0 and not war: carried.append("blaze")
	var fore: ArrayMesh = made.call(["fore"])
	var hind: ArrayMesh = made.call(["hind"])
	return {"body": [made.call(carried), Vector3.ZERO], "tail": [made.call(["tail"]), Vector3(0, 1.47, 0.82)],
		"leg_l": [fore, Vector3(-0.201, 1.23, -0.58)], "leg_r": [fore, Vector3(0.201, 1.23, -0.58)],
		"hind_l": [hind, Vector3(-0.216, 1.23, 0.61)], "hind_r": [hind, Vector3(0.216, 1.23, 0.61)]}

## The two halves of a jointed arm, for Carved._arm. s: -1 left, 1 right. q: the arm's {sleeve, skin, robes, basket, bare}.
static func jointed(q: Dictionary, s: float) -> Dictionary:
	var side := "_l" if s < 0.0 else "_r"
	var paint := _paint(q.skin, Models.HAIR[0], q.sleeve, Color(0.5, 0.35, 0.25))
	var up := MB.new()
	var fore := MB.new()
	_bit(up, "upper" + side, paint)
	_bit(fore, ("forer" if q.robes else "foreb" if q.bare else "fore") + side, paint)
	if q.basket: _bit(fore, "basketf", _fruit(paint))
	return {"up": up.mesh(), "fore": fore.mesh()}
