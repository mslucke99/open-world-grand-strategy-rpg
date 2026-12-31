class_name Models extends RefCounted
## Shared, painted low-poly meshes. The actor owns the pose and the world owns the outfit choices.
const STEEL := Color(0.61, 0.66, 0.69)
const WOOD := Color(0.42, 0.29, 0.18)
const LEATHER := Color(0.24, 0.15, 0.10)
const BRASS := Color(0.73, 0.53, 0.27)
const LINEN := Color(0.78, 0.73, 0.60)
const SKINS := [Color(0.83, 0.61, 0.47), Color(0.65, 0.43, 0.31), Color(0.48, 0.30, 0.22), Color(0.76, 0.55, 0.42)]
const HAIR := [Color(0.19, 0.13, 0.10), Color(0.26, 0.15, 0.11), Color(0.11, 0.09, 0.085), Color(0.49, 0.33, 0.20)]

const GREY := Color(0.66, 0.64, 0.60)
## How somebody wears their hair and clothes: over 19 a look also says hair colour and cut, under 4 it is one of the plain old four.
enum Cut { SHORT = 1, BEARD, BALD, LONG, BRAID, SCARF, CAP, STRAW }
static func looks(skin: int, hair: int, cut: int) -> int: return skin + hair * 4 + cut * 20
static func anyone(n: int) -> int: return looks(posmod(n, 4), posmod(n / 4, 4), [1, 2, 7, 1, 2, 3][posmod(n / 16, 6)])

static var _people := {}
static var _equipment := {}

## Returns the usual body and limb pivots facing -Z. Horses have separate forelegs and hindlegs.
static func person(look: String, cloth: Color, accent: Color, outfit := "", variant := 0, bow := false, charm := false) -> Node3D:
	var root := Node3D.new()
	dress(root, look, cloth, accent, outfit, variant, bow, charm)
	if look in ["horse", "warhorse"]:
		var joints := {}
		for joint in root.get_children():
			joints[String(joint.name)] = joint
		root.set_meta("horse_joints", joints)
	return root

## Replace the shared meshes in place so a gear change preserves the current pose and attachments.
static func dress(root: Node3D, look: String, cloth: Color, accent: Color, outfit: String, variant: int, bow: bool, charm: bool) -> void:
	Look.ready()
	var key := [look, cloth.to_rgba32(), accent.to_rgba32(), outfit, variant, bow, charm, Look.level]
	if not _people.has(key):
		if _people.size() >= 384: _people.erase(_people.keys()[0])
		if look in ["wolf", "spider", "bones", "wraith", "troll"] and not Parts.file("beasts").is_empty(): _people[key] = Figures.monster(look, cloth, accent, variant)
		elif look in ["wolf", "spider"]: _people[key] = _beast(look, cloth)
		elif look == "bones": _people[key] = _bones(accent, variant)
		elif look == "wraith": _people[key] = _wraith(cloth)
		elif look == "troll": _people[key] = _troll(cloth)
		elif look in ["horse", "warhorse"]: _people[key] = _horse(cloth, accent, look == "warhorse", variant)
		else: _people[key] = _human(look, cloth, accent, outfit, variant, bow, charm)
	for part in _people[key]:
		var spec: Array = _people[key][part]
		var node: MeshInstance3D = root.get_node_or_null(part)
		if node == null:
			node = MeshInstance3D.new()
			node.name = part
			root.add_child(node)
		node.mesh = spec[0]
		node.position = spec[1]
		if spec.size() > 2: node.set_meta("as", spec[2])

## Elliptical cross-sections described by (horizontal offset, height, depth offset, radii).
static func _loft(m: MB, rows: Array, col: Color, sides := 8, rot := Vector3.ZERO, origin := Vector3.ZERO) -> void:
	var basis := Basis.from_euler(rot)
	var rings := []
	for row in rows:
		var points := PackedVector3Array()
		for i in sides:
			var a := TAU * i / sides
			points.append(origin + basis * Vector3(row[0] + cos(a) * row[3], row[1], row[2] + sin(a) * row[4]))
		rings.append(points)
	for j in range(1, rows.size()):
		var low := Vector3(rows[j - 1][0], rows[j - 1][1], rows[j - 1][2])
		var high := Vector3(rows[j][0], rows[j][1], rows[j][2])
		var center := origin + basis * low.lerp(high, 0.5)
		for i in sides:
			var next := (i + 1) % sides
			var tint := col.lightened(float(i % 3) * 0.026)
			m.tri(rings[j - 1][i], rings[j - 1][next], rings[j][i], center, tint)
			m.tri(rings[j - 1][next], rings[j][next], rings[j][i], center, tint)
	for j in [0, rows.size() - 1]:
		var row: Array = rows[j]
		var mid := origin + basis * Vector3(row[0], row[1], row[2])
		var direction := signf(rows[-1][1] - rows[0][1])
		var center := mid + basis.y * direction * (0.02 if j == 0 else -0.02)
		for i in sides: m.tri(rings[j][i], rings[j][(i + 1) % sides], mid, center, col)

static func _rod(m: MB, a: Vector3, b: Vector3, r0: float, r1: float, col: Color, sides := 6) -> void:
	var delta := b - a
	var rot := Basis(Quaternion(Vector3.UP, delta.normalized())).get_euler()
	m.cyl(a, r0, r1, delta.length(), col, sides, rot)

static func _human(look: String, cloth: Color, accent: Color, outfit: String, variant: int, bow: bool, charm: bool) -> Dictionary:
	var b := MB.new()
	var near := look == "civ" # these are looked at, so the head is a part of its own: it turns, and Carved may give it a face
	var trunk := b
	var skin: Color = SKINS[variant % SKINS.size()]
	var shade := variant if variant < 4 else (variant / 4) % 5
	var cut: int = variant / 20 if variant >= 20 else [Cut.SHORT, Cut.BEARD][variant % 2]
	var hair: Color = GREY if shade == 4 else HAIR[shade % HAIR.size()]
	var skirted := look == "civ" and cut in [Cut.LONG, Cut.BRAID, Cut.SCARF]
	var plate := outfit == "plate" or look in ["knight", "shield"]
	var robes := outfit == "robe" or look in ["staff", "wraith"]
	var civilian := look == "civ"
	var hood := robes or look == "dagger" or outfit == "wool"
	var helmet := look in ["spear", "knight", "shield", "lance", "sword"]
	var seam := cloth.lightened(0.20)
	var dark := cloth.darkened(0.36)
	if look == "civ": dark = [Color(0.30, 0.23, 0.17), Color(0.25, 0.26, 0.28), Color(0.38, 0.32, 0.23), cloth.darkened(0.36)][(variant / 3 + cut) % 4] # hose were seldom cut from the same cloth
	var sleeve := LINEN.darkened(0.06) if civilian and (variant / 5 + cut) % 2 == 0 else cloth
	if Figures.there(): return Figures.human(look, cloth, accent, outfit, {"skin": skin, "hair": hair, "cut": cut, "dark": dark, "sleeve": sleeve, "grey": shade == 4}, bow, charm)
	var body_col := STEEL.darkened(0.24) if plate else cloth
	_loft(b, [[0, 0.71, 0, 0.23, 0.16], [0, 0.95, 0, 0.20, 0.16], [0, 1.28, 0, 0.28, 0.19], [0, 1.43, 0.01, 0.24, 0.15], [0, 1.51, 0.01, 0.10, 0.092]], body_col)
	_loft(b, [[0, 0.43 if robes else 0.65, 0.02, 0.27, 0.19], [0, 0.70, 0, 0.26, 0.183], [0, 0.86, 0, 0.23, 0.17]], cloth)
	if skirted: _loft(b, [[0, 0.13, 0.02, 0.315, 0.27], [0, 0.20, 0.02, 0.31, 0.265], [0, 0.55, 0.01, 0.275, 0.22], [0, 0.87, 0, 0.232, 0.172]], cloth.darkened(0.10), 11)
	if skirted: _loft(b, [[0, 0.12, 0.02, 0.322, 0.277], [0, 0.18, 0.02, 0.319, 0.273]], seam, 11)
	_loft(b, [[0, 0.818, 0, 0.239, 0.18], [0, 0.891, 0, 0.224, 0.175]], LEATHER)
	b.box(Vector3(0, 0.855, -0.181), Vector3(0.085, 0.071, 0.023), BRASS)
	b.box(Vector3(0.015, 0.855, -0.197), Vector3(0.054, 0.039, 0.010), LEATHER)
	b.box(Vector3(0.196, 0.775, 0.10), Vector3(0.18, 0.19, 0.111), LEATHER, Vector3(0.16, 0.4, 0.12))
	b.box(Vector3(0.222, 0.811, 0.15), Vector3(0.14, 0.064, 0.030), WOOD, Vector3(0, 0.4, 0.12))
	_loft(b, [[0, 1.44, 0, 0.082, 0.079], [0, 1.56, -0.008, 0.093, 0.082]], skin)
	if near: b = MB.new()
	_loft(b, [[0, 1.49, -0.035, 0.076, 0.081], [0, 1.55, -0.027, 0.106, 0.104], [0, 1.65, -0.007, 0.125, 0.120], [0, 1.75, 0.001, 0.106, 0.099], [0, 1.80, 0, 0.066, 0.065]], skin, 10)
	b.ball(Vector3(0, 1.618, -0.126), 0.026, skin.lightened(0.08), 1.45, 5)
	for side in [-1, 1]:
		b.ball(Vector3(side * 0.117, 1.62, 0.008), 0.025, skin.darkened(0.08), 1.35, 5)
		b.box(Vector3(side * 0.050, 1.656, -0.116), Vector3(0.042, 0.012, 0.016), hair)
		b.box(Vector3(side * 0.048, 1.632, -0.119), Vector3(0.030, 0.020, 0.012), Color(0.90, 0.87, 0.80))
		b.box(Vector3(side * 0.046, 1.632, -0.124), Vector3(0.015, 0.020, 0.008), Color(0.12, 0.10, 0.09))
	b.box(Vector3(0, 1.556, -0.130), Vector3(0.063, 0.010, 0.012), skin.darkened(0.32))
	if helmet:
		_loft(b, [[0, 1.677, 0, 0.156, 0.147], [0, 1.755, 0, 0.145, 0.133], [0, 1.865, 0, 0.066, 0.078], [0, 1.888, 0, 0.025, 0.028]], STEEL)
		b.box(Vector3(0, 1.643, -0.147), Vector3(0.038, 0.118, 0.031), STEEL.lightened(0.18))
		for side in [-1, 1]:
			b.box(Vector3(side * 0.136, 1.61, 0.033), Vector3(0.043, 0.16, 0.16), STEEL.darkened(0.25))
		if look == "knight":
			b.box(Vector3(0, 1.913, 0.07), Vector3(0.041, 0.15, 0.24), accent, Vector3(-0.33, 0, 0))
	elif hood:
		_loft(b, [[0, 1.48, 0.057, 0.142, 0.107], [0, 1.66, 0.048, 0.158, 0.123], [0, 1.776, 0.011, 0.127, 0.125], [0, 1.867, 0.045, 0.042, 0.058]], dark)
		_loft(trunk, [[0, 1.389, 0.013, 0.279, 0.174], [0, 1.505, 0.007, 0.147, 0.133]], cloth)
		# The scarf overlaps the cowl and leaves the eyes visible on the front.
		trunk.box(Vector3(0, 1.49 if not near else 1.45, -0.116), Vector3(0.186, 0.083 if not near else 0.050, 0.053), seam, Vector3(0, 0, -0.12))
	else:
		if cut != Cut.BALD: _loft(b, [[0, 1.573, 0.064, 0.114, 0.068], [0, 1.717, 0.018, 0.133, 0.123], [0, 1.806, 0.009, 0.086, 0.081]], hair)
		else: _loft(b, [[0, 1.565, 0.066, 0.110, 0.062], [0, 1.655, 0.040, 0.131, 0.098]], hair)
		match cut:
			Cut.LONG:
				_loft(b, [[0, 1.30, 0.105, 0.105, 0.040], [0, 1.46, 0.085, 0.140, 0.072], [0, 1.66, 0.046, 0.142, 0.100]], hair)
			Cut.BRAID:
				for i in 5: b.ball(Vector3(0, 1.56 - i * 0.075, 0.125 + i * 0.018), 0.044 - i * 0.004, hair.lightened(0.04 * (i % 2)), 1.1, 6)
				b.ball(Vector3(0, 1.20, 0.205), 0.024, accent, 1.0, 5)
			Cut.SCARF:
				_loft(b, [[0, 1.50, 0.075, 0.120, 0.075], [0, 1.66, 0.040, 0.150, 0.122], [0, 1.77, 0.012, 0.125, 0.118], [0, 1.832, 0.02, 0.055, 0.055]], accent.lightened(0.18))
				b.box(Vector3(0, 1.43, 0.13), Vector3(0.17, 0.15, 0.03), accent.lightened(0.10), Vector3(0.3, 0, 0.785))
			Cut.CAP:
				_loft(b, [[0, 1.715, 0, 0.150, 0.143], [0, 1.765, 0, 0.152, 0.146], [0.02, 1.835, 0.03, 0.125, 0.120], [0.05, 1.858, 0.05, 0.05, 0.05]], accent.darkened(0.30))
				_rod(b, Vector3(0.135, 1.76, 0.03), Vector3(0.20, 1.97, 0.13), 0.013, 0.003, LINEN, 4)
		if cut == Cut.BEARD or cut == Cut.BALD:
			_loft(b, [[0, 1.435, -0.105, 0.040, 0.030], [0, 1.500, -0.090, 0.086, 0.062], [0, 1.560, -0.066, 0.110, 0.080]], hair)
			b.box(Vector3(0, 1.578, -0.134), Vector3(0.088, 0.020, 0.020), hair)
		if outfit == "field" and cut != Cut.SCARF or cut == Cut.STRAW:
			_loft(b, [[0, 1.712, 0, 0.262, 0.250], [0, 1.735, 0, 0.250, 0.238], [0, 1.750, 0, 0.140, 0.132], [0, 1.850, 0.01, 0.105, 0.100]], Color(0.80, 0.68, 0.42), 12)
			_loft(b, [[0, 1.752, 0, 0.143, 0.136], [0, 1.785, 0, 0.133, 0.126]], accent.darkened(0.2), 12)
	var head := b
	b = trunk
	if outfit == "apron":
		b.box(Vector3(0, 0.82, -0.176), Vector3(0.31, 0.70, 0.043), LINEN)
		b.box(Vector3(0.07, 0.722, -0.206), Vector3(0.117, 0.103, 0.018), LINEN.darkened(0.20))
	elif outfit == "field":
		b.box(Vector3(0, 1.154, -0.185), Vector3(0.38, 0.13, 0.035), seam, Vector3(0, 0, -0.05))
	elif plate:
		for i in 3:
			_loft(b, [[0, 0.93 + i * 0.085, 0, 0.226 + 0.012 * i, 0.176 + i * 0.008], [0, 1.01 + i * 0.085, 0, 0.220 + 0.012 * i, 0.174 + i * 0.008]], STEEL.darkened(0.10 + i * 0.06))
		b.box(Vector3(0, 1.309, -0.184), Vector3(0.145, 0.16, 0.021), accent, Vector3(0, 0, PI / 4.0))
	elif not civilian:
		b.box(Vector3(0, 1.17, -0.178), Vector3(0.072, 0.53, 0.034), LEATHER, Vector3(0, 0, -0.69))
		b.box(Vector3(-0.059, 1.239, -0.204), Vector3(0.062, 0.062, 0.019), BRASS, Vector3(0, 0, -0.69))
	if look == "player" or look == "knight" or outfit == "wool":
		_loft(b, [[0, 0.61, 0.225, 0.242, 0.029], [0, 1.00, 0.210, 0.249, 0.031], [0, 1.40, 0.162, 0.25, 0.042]], accent.darkened(0.24) if not civilian else cloth.lightened(0.16))
		b.box(Vector3(0, 0.66, 0.253), Vector3(0.44, 0.045, 0.010), accent.lightened(0.12))
	if charm:
		_rod(b, Vector3(-0.085, 1.45, -0.115), Vector3(0, 1.31, -0.197), 0.008, 0.008, BRASS, 4)
		_rod(b, Vector3(0.085, 1.45, -0.115), Vector3(0, 1.31, -0.197), 0.008, 0.008, BRASS, 4)
		b.box(Vector3(0, 1.293, -0.2), Vector3(0.057, 0.057, 0.024), BRASS, Vector3(0, 0, PI / 4.0))
	if bow or look == "bow": _quiver(b, accent)
	var leg := MB.new()
	_loft(leg, [[0, -0.64, 0.006, 0.070, 0.073], [0, -0.38, -0.011, 0.088, 0.087], [0, -0.08, 0, 0.106, 0.106], [0, 0.06, 0, 0.106, 0.106]], dark)
	_loft(leg, [[0, -0.80, -0.06, 0.089, 0.153], [0, -0.73, -0.047, 0.088, 0.147], [0, -0.65, -0.01, 0.077, 0.083], [0, -0.45, 0, 0.089, 0.097]], LEATHER.lightened(0.07))
	_loft(leg, [[0, -0.51, 0, 0.093, 0.099], [0, -0.45, 0, 0.094, 0.102]], STEEL.darkened(0.17) if plate else WOOD)
	var left := _arm(sleeve, skin, plate, robes)
	if civilian and cut == Cut.SCARF: # to market and back
		_loft(left, [[0, -0.98, -0.02, 0.120, 0.150], [0, -0.80, -0.02, 0.160, 0.195]], Color(0.62, 0.47, 0.28), 9)
		_loft(left, [[0, -0.81, -0.02, 0.172, 0.207], [0, -0.775, -0.02, 0.172, 0.207]], Color(0.50, 0.36, 0.20), 9)
		for i in 5: left.ball(Vector3(cos(i * 1.26) * 0.07, -0.765, -0.02 + sin(i * 1.26) * 0.09), 0.055, [Color(0.72, 0.22, 0.15), Color(0.55, 0.62, 0.25), Color(0.82, 0.58, 0.24)][i % 3], 0.9, 6)
		for s in [-1, 1]: _rod(left, Vector3(0, -0.79, -0.02 + s * 0.19), Vector3(0, -0.655, -0.02 + s * 0.02), 0.014, 0.014, Color(0.50, 0.36, 0.20), 4)
	var right := _arm(sleeve, skin, plate, robes)
	var weapon_look: String = {"knight": "sword", "shield": "sword", "militia": "sword", "axe1": "hatchet"}.get(look, look)
	weapon(right, weapon_look, accent)
	if look in ["shield", "knight", "sword"]: _shield(left, accent, 2 if look == "shield" else 1 if look == "knight" else 0)
	var legs := leg.mesh()
	var parts := {"body": [b.mesh(), Vector3.ZERO], "leg_l": [legs, Vector3(-0.135, 0.80, 0)], "leg_r": [legs, Vector3(0.135, 0.80, 0)],
		"arm_l": [left.mesh(), Vector3(-0.304, 1.403, 0)], "arm_r": [right.mesh(), Vector3(0.304, 1.403, 0)]}
	if near:
		for i in head.v.size(): head.v[i] -= Carved.NECK
		for k in ["arm_l", "arm_r"]: parts[k].append({"sleeve": sleeve, "skin": skin, "robes": robes, "basket": k == "arm_l" and cut == Cut.SCARF, "bare": outfit == "apron"})
		parts["head"] = [head.mesh(), Carved.NECK, {"skin": skin, "hair": hair, "cut": cut, "trim": accent, "age": 58 if shade == 4 else 30, "hat": "straw" if outfit == "field" and cut != Cut.SCARF or cut == Cut.STRAW else "hood" if hood else ""}]
	return parts

static func _arm(col: Color, skin: Color, plate: bool, robes: bool) -> MB:
	var arm := MB.new()
	_loft(arm, [[0, -0.62, 0, 0.072 if robes else 0.048, 0.062], [0, -0.37, 0.019, 0.071, 0.084], [0, -0.13, 0, 0.087, 0.088], [0, 0.08, 0.003, 0.066, 0.074]], col, 7)
	_loft(arm, [[0, -0.60, 0, 0.064, 0.062], [0, -0.48, 0.005, 0.074, 0.074]], STEEL if plate else LEATHER, 7)
	arm.ball(Vector3(0, -0.64, 0), 0.056, LEATHER if plate else skin, 1.10, 6)
	if plate:
		_loft(arm, [[0, -0.16, 0, 0.104, 0.114], [0, -0.055, 0, 0.116, 0.120], [0, 0.103, 0, 0.071, 0.083]], STEEL)
	return arm

static func _quiver(m: MB, accent: Color) -> void:
	var bottom := Vector3(-0.17, 0.73, 0.23)
	var top := Vector3(0.21, 1.42, 0.25)
	_rod(m, bottom, top, 0.063, 0.092, LEATHER, 8)
	_rod(m, top.lerp(bottom, 0.13), top, 0.087, 0.096, accent, 8)
	for i in 3:
		var p := top + Vector3((i - 1) * 0.041, 0.12 + i * 0.031, 0.024 * (i - 1))
		_rod(m, top + Vector3((i - 1) * 0.04, -0.04, 0), p, 0.007, 0.006, WOOD.lightened(0.25), 4)
		m.box(p, Vector3(0.043, 0.071, 0.012), LINEN.darkened(i * 0.12), Vector3(0, 0, -0.28))

static func equipment(look: String, accent: Color, grade := 0) -> ArrayMesh:
	Look.ready()
	var key := [look, accent.to_rgba32(), grade, Look.level]
	if not _equipment.has(key):
		var m := MB.new()
		match look:
			"shield": _shield(m, accent, grade)
			"tome": _tome(m, accent, grade)
			_: weapon(m, look, accent, grade)
		_equipment[key] = m.mesh()
	return _equipment[key]

## Weapons use the hand pivot at y=-0.64 and point along -Z when held low.
static func weapon(m: MB, look: String, accent: Color, grade := 0) -> void:
	if Figures.held(m, look, accent, grade): return
	var h := Vector3(0, -0.64, 0)
	match look:
		"sword", "dagger":
			var sword := look == "sword"
			var length := (1.12 if sword else 0.50) + 0.07 * grade
			_rod(m, h + Vector3.BACK * (0.18 if sword else 0.109), h + Vector3.FORWARD * 0.12, 0.029, 0.027, LEATHER)
			_rod(m, h + Vector3.BACK * (0.18 if sword else 0.10), h + Vector3.BACK * (0.23 if sword else 0.149), 0.041, 0.031, BRASS)
			m.box(h + Vector3.FORWARD * 0.13, Vector3(0.061, 0.30 if sword else 0.18, 0.053), BRASS)
			_blade(m, h + Vector3.FORWARD * 0.144, length, 0.065 if sword else 0.042)
			if grade > 0:
				m.box(h + Vector3.FORWARD * 0.23 + Vector3.RIGHT * 0.020, Vector3(0.012, 0.027, 0.11), accent)
		"axe", "hatchet":
			var short := look == "hatchet"
			var tip := 0.77 if short else 1.22
			_rod(m, h + Vector3.BACK * 0.45, h + Vector3.FORWARD * (tip + 0.10), 0.029, 0.024, WOOD)
			_rod(m, h + Vector3.BACK * 0.22, h + Vector3.BACK * 0.045, 0.034, 0.033, LEATHER)
			var center := h + Vector3.FORWARD * tip
			_loft(m, [[0, -0.30 if short else -0.42, -0.07, 0.014, 0.19], [0, -0.18, 0.004, 0.034, 0.145], [0, -0.053, 0.015, 0.045, 0.075], [0, 0.08, 0.019, 0.051, 0.077]], STEEL, 8, Vector3.ZERO, center)
		"club":
			_rod(m, h + Vector3.BACK * 0.15, h + Vector3.FORWARD * 1.37, 0.062, 0.155, WOOD, 7)
			_rod(m, h + Vector3.FORWARD * 1.15, h + Vector3.FORWARD * 1.25, 0.15, 0.156, STEEL.darkened(0.36), 7)
		"spear", "lance":
			var lance := look == "lance"
			var tip := 3.04 if lance else 1.93
			_rod(m, h + Vector3.BACK * 0.68, h + Vector3.FORWARD * tip, 0.049 if lance else 0.028, 0.026, WOOD)
			_rod(m, h + Vector3.FORWARD * 0.22, h + Vector3.FORWARD * 0.37, 0.063 if lance else 0.040, 0.036, STEEL)
			_blade(m, h + Vector3.FORWARD * tip, 0.41, 0.052)
			if lance:
				var corner := h + Vector3.FORWARD * (tip - 0.22)
				var end := corner + Vector3.BACK * 0.52 + Vector3.DOWN * 0.10
				for side in [-1, 1]:
					m.tri(corner, corner + Vector3.DOWN * 0.21, end, corner + Vector3.RIGHT * side, accent)
		"bow":
			var points := [Vector3(0, -0.73, 0.11), Vector3(0, -0.52, -0.12), Vector3(0, -0.28, -0.19), Vector3(0, 0, -0.21), Vector3(0, 0.28, -0.19), Vector3(0, 0.52, -0.12), Vector3(0, 0.73, 0.11)]
			var size_ := 1.0 + grade * 0.09
			var shift := Vector3(0, 0, 0.21 * size_)
			for i in range(1, points.size()):
				_rod(m, h + shift + points[i - 1] * size_, h + shift + points[i] * size_, 0.016 if i == 1 else 0.025, 0.014 if i == 6 else 0.025, WOOD.lightened(0.22))
			_rod(m, h + Vector3.DOWN * 0.11, h + Vector3.UP * 0.11, 0.038, 0.038, LEATHER)
			_rod(m, h + shift + points[0] * size_, h + shift + points[-1] * size_, 0.006, 0.006, LINEN, 4)
		"staff":
			var top := h + Vector3(0, 0.97 + grade * 0.12, -0.11)
			_rod(m, h + Vector3(0, -0.91, 0.10), top, 0.024, 0.037, WOOD)
			_rod(m, h + Vector3.DOWN * 0.14, h + Vector3.UP * 0.13, 0.042, 0.041, LEATHER)
			_loft(m, [[0, 0, 0, 0.066, 0.066], [0, 0.085, 0, 0.094, 0.094], [0, 0.17, 0, 0.082, 0.082], [0, 0.255, 0, 0.007, 0.007]], accent.lightened(0.14), 5, Vector3.ZERO, top)
			for i in 3:
				var angle := TAU * i / 3.0
				_rod(m, top, top + Vector3(cos(angle) * 0.085, 0.18, sin(angle) * 0.085), 0.024, 0.010, BRASS, 5)

static func _blade(m: MB, base: Vector3, length: float, width: float) -> void:
	_loft(m, [[0, 0, 0, 0.021, width], [0, length * 0.19, 0, 0.025, width * 1.07], [0, length * 0.83, 0, 0.018, width * 0.72], [0, length, 0, 0.002, 0.002]], STEEL.lightened(0.19), 4, Vector3(-PI / 2.0, 0, 0), base)

static func _shield(m: MB, accent: Color, grade: int) -> void:
	var center := Vector3(-0.14, -0.43, -0.08)
	if Figures.held(m, "shield", accent, grade, center): return
	var rows: Array
	if grade == 0:
		_loft(m, [[0, -0.04, 0, 0.29, 0.29], [0, 0.01, 0, 0.294, 0.294], [0, 0.042, 0, 0.27, 0.27]], STEEL.darkened(0.27), 12, Vector3(0, 0, PI / 2.0), center)
		var paint := center + Vector3.LEFT * 0.044
		_loft(m, [[0, 0, 0, 0.255, 0.255], [0, 0.025, 0, 0.203, 0.203]], accent.darkened(0.10), 12, Vector3(0, 0, PI / 2.0), paint)
	else:
		rows = [[0, -0.42, 0, 0.04, 0.025], [0, -0.271, 0, 0.047, 0.22], [0, 0.10, 0, 0.049, 0.33], [0, 0.34 + grade * 0.06, 0, 0.041, 0.31], [0, 0.39 + grade * 0.06, 0, 0.020, 0.268]]
		_loft(m, rows, STEEL.darkened(0.21), 8, Vector3.ZERO, center)
		rows = rows.map(func(row): return [-0.021, row[1] * 0.91, 0, row[3] * 0.88, row[4] * 0.9])
		_loft(m, rows, accent.darkened(0.13), 8, Vector3.ZERO, center)
		m.box(center + Vector3.LEFT * 0.067, Vector3(0.014, 0.54, 0.069), accent.lightened(0.42))
	m.ball(center + Vector3.LEFT * 0.078, 0.089, BRASS, 1.0, 8)

static func _tome(m: MB, accent: Color, grade: int) -> void:
	var p := Vector3(0, -0.67, -0.153)
	if Figures.held(m, "tome", accent, grade, p): return
	m.box(p, Vector3(0.252, 0.089, 0.32), LINEN.darkened(0.10))
	for edge in [-1, 1]:
		m.box(p + Vector3.UP * 0.054 * edge, Vector3(0.278, 0.025, 0.35), accent.darkened(0.36))
		m.box(p + Vector3.RIGHT * 0.10 + Vector3.UP * 0.072 * edge, Vector3(0.030, 0.012, 0.31), BRASS)
	m.box(p + Vector3.LEFT * 0.13, Vector3(0.037, 0.132, 0.354), LEATHER)
	if grade > 0: m.box(p + Vector3.UP * 0.079, Vector3(0.079, 0.018, 0.084), BRASS, Vector3(0, PI / 4.0, 0))

static func arrow(accent: Color) -> ArrayMesh:
	Look.ready()
	var key := ["arrow", accent.to_rgba32(), Look.level]
	if not _equipment.has(key):
		var m := MB.new()
		if Figures.held(m, "arrow", accent, 0, Vector3.ZERO):
			_equipment[key] = m.mesh()
			return _equipment[key]
		_rod(m, Vector3.BACK * 0.39, Vector3.FORWARD * 0.39, 0.011, 0.009, WOOD.lightened(0.33), 4)
		_blade(m, Vector3.FORWARD * 0.33, 0.15, 0.031)
		m.box(Vector3.BACK * 0.29, Vector3(0.021, 0.064, 0.17), accent)
		m.box(Vector3.BACK * 0.29, Vector3(0.064, 0.021, 0.17), accent)
		_equipment[key] = m.mesh()
	return _equipment[key]

static func tool(m: MB, role: String) -> void:
	if Figures.held(m, "hoe" if role == "farmer" else "rod", Color(0.64, 0.24, 0.12)): return
	var hand := Vector3(0, -0.64, 0)
	if role == "farmer":
		var head := hand + Vector3(0, 0, -1.24)
		_rod(m, hand + Vector3.BACK * 0.25, head + Vector3.FORWARD * 0.03, 0.031, 0.023, WOOD.lightened(0.14))
		_rod(m, head, head + Vector3.DOWN * 0.18, 0.040, 0.042, STEEL.darkened(0.25))
		m.box(head + Vector3(0, -0.17, -0.065), Vector3(0.255, 0.035, 0.22), STEEL.darkened(0.15), Vector3(-0.23, 0, 0))
	else:
		var tip := hand + Vector3(0, 0.24, -2.48)
		var bend := hand + Vector3(0, 0.32, -1.61)
		_rod(m, hand + Vector3.BACK * 0.37, hand + Vector3.FORWARD * 0.2, 0.035, 0.033, LEATHER)
		_rod(m, hand + Vector3.FORWARD * 0.15, bend, 0.026, 0.014, WOOD.lightened(0.25))
		_rod(m, bend, tip, 0.014, 0.007, WOOD.lightened(0.25))
		_rod(m, tip, tip + Vector3.DOWN * 1.13, 0.005, 0.005, LINEN, 4)
		m.ball(tip + Vector3.DOWN * 1.10, 0.027, Color(0.64, 0.24, 0.12))

static func _horse(coat: Color, accent: Color, war: bool, variant: int) -> Dictionary:
	if not Parts.file("horse").is_empty(): return Figures.horse(coat, accent, war, variant)
	var mane := coat.darkened(0.63)
	var b := MB.new()
	var rings := [[0, -0.91, 1.27, 0.22, 0.29], [0, -0.58, 1.26, 0.32, 0.38], [0, -0.04, 1.25, 0.34, 0.40], [0, 0.48, 1.19, 0.36, 0.43], [0, 0.89, 1.22, 0.28, 0.33], [0, 1.00, 1.26, 0.17, 0.19]]
	_loft(b, rings, coat, 10, Vector3(-PI / 2.0, 0, 0))
	_loft(b, [[0, 1.13, -0.58, 0.224, 0.31], [0, 1.51, -0.69, 0.232, 0.345], [0, 1.82, -0.88, 0.173, 0.28], [0, 2.11, -1.04, 0.121, 0.19], [0, 2.28, -1.12, 0.113, 0.127]], coat.lightened(0.035), 9)
	_loft(b, [[0, 1.52, -0.45, 0.084, 0.095], [0, 1.83, -0.60, 0.073, 0.106], [0, 2.20, -0.93, 0.069, 0.115], [0, 2.30, -1.09, 0.068, 0.081]], mane)
	_loft(b, [[0, 1.91, -1.43, 0.114, 0.148], [0, 2.02, -1.37, 0.135, 0.20], [0, 2.20, -1.23, 0.162, 0.21], [0, 2.32, -1.16, 0.104, 0.122]], coat, 10)
	_loft(b, [[0, 1.887, -1.47, 0.087, 0.108], [0, 1.955, -1.49, 0.12, 0.12], [0, 2.01, -1.44, 0.109, 0.107]], coat.darkened(0.23))
	if variant % 2 == 0 and not war:
		var bottom := Vector3(0, 2.09, -1.517)
		var mid := Vector3(0, 2.20, -1.436)
		var top := Vector3(0, 2.29, -1.316)
		var center := Vector3(0, 2.20, -1.25)
		var width := Vector3.RIGHT * 0.031
		b.tri(bottom, mid - width, mid + width, center, LINEN)
		b.tri(mid - width, mid + width, top, center, LINEN)
	_loft(b, [[0, 1.44, 0.08, 0.377, 0.48], [0, 1.62, 0.062, 0.32, 0.45], [0, 1.678, 0.047, 0.21, 0.38]], accent.darkened(0.26), 10)
	_loft(b, [[0, 1.652, 0.04, 0.216, 0.33], [0, 1.73, 0.06, 0.202, 0.32]], LEATHER, 10)
	b.box(Vector3(0, 1.756, 0.307), Vector3(0.35, 0.09, 0.12), LEATHER, Vector3(-0.2, 0, 0))
	b.box(Vector3(0, 1.764, -0.212), Vector3(0.32, 0.10, 0.11), LEATHER, Vector3(0.2, 0, 0))
	for side in [-1, 1]:
		_rod(b, Vector3(side * 0.07, 2.253, -1.11), Vector3(side * 0.115, 2.51, -1.079), 0.059, 0.015, coat, 6)
		b.ball(Vector3(side * 0.143, 2.205, -1.285), 0.027, mane.darkened(0.22), 0.92, 6)
		b.ball(Vector3(side * 0.085, 1.963, -1.585), 0.023, mane, 0.86, 6)
		_rod(b, Vector3(side * 0.143, 1.998, -1.49), Vector3(side * 0.158, 2.26, -1.105), 0.018, 0.017, LEATHER, 5)
		_rod(b, Vector3(side * 0.136, 1.998, -1.49), Vector3(side * 0.23, 1.83, -0.90), 0.013, 0.013, LEATHER, 5)
		_rod(b, Vector3(side * 0.23, 1.83, -0.90), Vector3(side * 0.30, 1.73, -0.20), 0.013, 0.013, LEATHER, 5)
		b.ball(Vector3(side * 0.147, 2.0, -1.495), 0.035, BRASS, 1.0, 6)
		b.box(Vector3(side * 0.29, 1.43, 0.07), Vector3(0.047, 0.55, 0.083), LEATHER, Vector3(0.17, 0, side * 0.27))
		b.box(Vector3(side * 0.366, 1.16, 0.02), Vector3(0.112, 0.042, 0.15), STEEL.darkened(0.22))
		if war:
			for i in 3:
				var p := Vector3(side * 0.318, 1.145, -0.43 + i * 0.43)
				b.box(p, Vector3(0.085, 0.53, 0.46), accent.darkened(0.16 + i * 0.03), Vector3(0, 0, side * 0.2))
				b.box(p + Vector3.DOWN * 0.23, Vector3(0.092, 0.039, 0.46), BRASS)
		else:
			b.box(Vector3(side * 0.266, 1.38, 0.44), Vector3(0.21, 0.31, 0.28), LEATHER, Vector3(-0.18, 0, side * 0.24))
			b.box(Vector3(side * 0.375, 1.44, 0.44), Vector3(0.025, 0.11, 0.23), WOOD)
	if war:
		_loft(b, [[0, 2.035, -1.51, 0.083, 0.09], [0, 2.19, -1.33, 0.107, 0.141], [0, 2.344, -1.155, 0.089, 0.126]], STEEL, 6)
	var tail := MB.new()
	_loft(tail, [[0, -0.82, 0.32, 0.025, 0.058], [0, -0.55, 0.27, 0.080, 0.094], [0, -0.25, 0.13, 0.083, 0.088], [0, 0.03, 0, 0.066, 0.067]], mane, 8)
	var front := _horse_leg(coat, false, variant)
	var hind := _horse_leg(coat, true, variant)
	return {"body": [b.mesh(), Vector3.ZERO], "tail": [tail.mesh(), Vector3(0, 1.47, 0.82)],
		"leg_l": [front, Vector3(-0.201, 1.23, -0.58)], "leg_r": [front, Vector3(0.201, 1.23, -0.58)],
		"hind_l": [hind, Vector3(-0.216, 1.23, 0.61)], "hind_r": [hind, Vector3(0.216, 1.23, 0.61)]}

static func _horse_leg(coat: Color, hind: bool, variant: int) -> ArrayMesh:
	var leg := MB.new()
	_loft(leg, [[0, -0.09, 0, 0.135, 0.19 if hind else 0.138], [0, -0.41, -0.10 if hind else -0.018, 0.091, 0.127], [0, -0.70, 0.12 if hind else -0.057, 0.068, 0.075], [0, -1.04, 0.014, 0.049, 0.057], [0, -1.16, -0.045, 0.065, 0.073]], coat.darkened(0.12), 8)
	_loft(leg, [[0, -1.13, -0.033, 0.071, 0.082], [0, -0.956, 0.021, 0.053, 0.059]], LINEN.darkened(0.21) if variant == 1 else coat.darkened(0.4))
	_loft(leg, [[0, -1.23, -0.054, 0.082, 0.110], [0, -1.12, -0.041, 0.071, 0.080]], coat.darkened(0.72))
	return leg.mesh()

## Use the same four phases at liberty and under a rider, closing to diagonal pairs at speed.
static func pose_horse(horse: Node3D, phase: float, speed: float) -> float:
	var joints: Dictionary = horse.get_meta("horse_joints")
	var run := smoothstep(4.5, 10.0, speed)
	var stride := minf(speed * 0.075, 0.69)
	var bounce := absf(sin(phase)) * stride * 0.12
	var hind_phase := phase + lerpf(PI * 0.55, PI, run)
	joints.leg_l.rotation.x = sin(phase) * stride
	joints.leg_r.rotation.x = -joints.leg_l.rotation.x
	joints.hind_l.rotation.x = sin(hind_phase) * stride
	joints.hind_r.rotation.x = -joints.hind_l.rotation.x
	joints.tail.rotation.z = sin(phase * 0.67) * (0.11 + stride * 0.23)
	joints.tail.rotation.x = -stride * 0.32
	joints.body.rotation.x = cos(phase) * stride * 0.055
	return bounce

static func _beast(look: String, col: Color) -> Dictionary:
	var b := MB.new()
	var eyes := b.surface(Deeps.glowing(Color(1.0, 0.16, 0.08) if look == "spider" else Color(1.0, 0.78, 0.25), 1.6))
	if look == "spider":
		_loft(b, [[0, -0.98, 0.52, 0.05, 0.05], [0, -0.80, 0.56, 0.30, 0.27], [0, -0.45, 0.62, 0.42, 0.38], [0, -0.12, 0.56, 0.30, 0.27], [0, 0.0, 0.48, 0.10, 0.10]], col, 9, Vector3(-PI / 2, 0, 0))
		_loft(b, [[0, -0.08, 0.46, 0.14, 0.12], [0, 0.18, 0.46, 0.26, 0.19], [0, 0.44, 0.43, 0.19, 0.15], [0, 0.54, 0.41, 0.09, 0.08]], col.lightened(0.09), 8, Vector3(-PI / 2, 0, 0))
		for i in 3: b.box(Vector3(0, 0.955 - i * i * 0.035, 0.28 + i * 0.20), Vector3(0.20 - i * 0.04, 0.05, 0.11), Color(0.62, 0.20, 0.14), Vector3(-0.1 - i * 0.22, 0.785, 0))
		for s in [-1, 1]:
			eyes.ball(Vector3(0.065 * s, 0.545, -0.47), 0.045, Color.WHITE, 1.0, 6).ball(Vector3(0.145 * s, 0.555, -0.40), 0.030, Color.WHITE, 1.0, 5)
			_rod(b, Vector3(0.07 * s, 0.38, -0.50), Vector3(0.05 * s, 0.20, -0.60), 0.040, 0.006, Color(0.10, 0.07, 0.07), 5)
		var pair := [MB.new(), MB.new()]
		for s in [-1, 1]: for i in 4:
			var l: MB = pair[(i + int(s > 0)) % 2]
			var spread := (i - 1.5) * 0.52
			var hip := Vector3(0.17 * s, 0.08, -0.20 + (i - 1.5) * 0.13)
			var knee := Vector3(0.62 * s, 0.50 - absf(spread) * 0.12, hip.z + spread * 0.62)
			var foot := Vector3(1.05 * s, -0.40, hip.z + spread * 1.25)
			_rod(l, hip, knee, 0.055, 0.042, col.lightened(0.05))
			_rod(l, knee, knee.lerp(foot, 0.55), 0.046, 0.030, col.darkened(0.1))
			_rod(l, knee.lerp(foot, 0.55), foot, 0.028, 0.006, Color(0.30, 0.22, 0.20))
			l.ball(knee, 0.052, Color(0.62, 0.20, 0.14).darkened(0.25), 1.0, 5)
		return {"body": [b.mesh(), Vector3.ZERO], "leg_l": [pair[0].mesh(), Vector3(0, 0.40, 0)], "leg_r": [pair[1].mesh(), Vector3(0, 0.40, 0)]}
	var pale := col.lerp(Color(0.72, 0.68, 0.62), 0.42)
	var dark := col.darkened(0.45)
	_loft(b, [[0, -0.60, 0.74, 0.09, 0.11], [0, -0.42, 0.72, 0.155, 0.18], [0, -0.05, 0.71, 0.150, 0.17], [0, 0.26, 0.71, 0.195, 0.235], [0, 0.48, 0.78, 0.165, 0.21], [0, 0.56, 0.82, 0.08, 0.10]], col, 9, Vector3(-PI / 2, 0, 0))
	_loft(b, [[0, 0.60, -0.40, 0.13, 0.13], [0, 0.78, -0.50, 0.185, 0.20], [0, 0.95, -0.60, 0.165, 0.185], [0, 1.08, -0.68, 0.10, 0.11]], col.darkened(0.12), 9)
	_loft(b, [[0, 0.58, -0.44, 0.09, 0.09], [0, 0.80, -0.62, 0.11, 0.12], [0, 0.95, -0.73, 0.07, 0.07]], pale)
	_loft(b, [[0, 0.56, 1.03, 0.09, 0.10], [0, 0.72, 1.05, 0.130, 0.125], [0, 0.86, 1.02, 0.098, 0.090], [0, 1.02, 0.985, 0.058, 0.050], [0, 1.10, 0.98, 0.040, 0.034]], col, 8, Vector3(-PI / 2, 0, 0))
	_loft(b, [[0, 0.80, 0.955, 0.070, 0.028], [0, 1.05, 0.930, 0.040, 0.020]], pale, 6, Vector3(-PI / 2, 0, 0))
	b.ball(Vector3(0, 1.0, -1.10), 0.030, Color(0.07, 0.06, 0.06), 0.9, 6)
	for i in 6: _rod(b, Vector3(0, 1.10 - i * 0.045, -0.60 + i * 0.13), Vector3(0, 1.21 - i * 0.055, -0.50 + i * 0.13), 0.060, 0.004, dark, 4) # its hackles are up
	for s in [-1, 1]:
		_rod(b, Vector3(0.075 * s, 1.13, -0.68), Vector3(0.105 * s, 1.31, -0.65), 0.050, 0.004, dark, 5)
		eyes.ball(Vector3(0.068 * s, 1.075, -0.855), 0.020, Color.WHITE, 0.8, 5)
		for k in 2: _rod(b, Vector3(0.036 * s, 0.962, -1.05 + k * 0.10), Vector3(0.034 * s, 0.905, -1.05 + k * 0.10), 0.011, 0.001, Color(0.92, 0.89, 0.78), 4)
	var tail := MB.new()
	_loft(tail, [[0, -0.56, 0.24, 0.012, 0.015], [0, -0.42, 0.22, 0.060, 0.062], [0, -0.20, 0.14, 0.078, 0.080], [0, 0.02, 0, 0.045, 0.050]], dark, 7)
	var fore := MB.new()
	_loft(fore, [[0, -0.62, -0.045, 0.052, 0.088], [0, -0.565, -0.03, 0.048, 0.066], [0, -0.30, 0.0, 0.042, 0.048], [0, 0.0, 0, 0.075, 0.105], [0, 0.10, 0, 0.055, 0.07]], col.darkened(0.12), 7)
	var hind := MB.new()
	_loft(hind, [[0, -0.62, 0.02, 0.052, 0.088], [0, -0.565, 0.04, 0.045, 0.060], [0, -0.33, 0.125, 0.040, 0.046], [0, -0.12, 0.02, 0.078, 0.105], [0, 0.08, 0, 0.075, 0.13]], col.darkened(0.12), 7)
	return {"body": [b.mesh(), Vector3.ZERO], "tail": [tail.mesh(), Vector3(0, 0.80, 0.58)],
		"leg_l": [fore.mesh(), Vector3(-0.125, 0.62, -0.38)], "leg_r": [fore.mesh(), Vector3(0.125, 0.62, -0.38)],
		"hind_l": [hind.mesh(), Vector3(-0.115, 0.62, 0.44)], "hind_r": [hind.mesh(), Vector3(0.115, 0.62, 0.44)]}

## Somebody who was buried here once, in what is left of what they were buried in.
static func _bones(accent: Color, variant: int) -> Dictionary:
	var bone := Color(0.80, 0.76, 0.62)
	var b := MB.new()
	var eyes := b.surface(Deeps.glowing(Color(0.45, 0.95, 0.70), 1.8))
	_loft(b, [[0, 0.76, 0.01, 0.13, 0.08], [0, 0.84, 0.01, 0.185, 0.11], [0, 0.90, 0.02, 0.15, 0.09]], bone.darkened(0.08), 8)
	for i in 9: b.box(Vector3(0, 0.90 + i * 0.065, 0.045), Vector3(0.060, 0.048, 0.065), bone.darkened(0.05 * (i % 2)))
	for i in 5:
		var w: float = [0.150, 0.185, 0.200, 0.195, 0.160][i]
		for k in 9: # each rib runs round from the spine to the breastbone
			var a0 := -PI / 2 + 0.25 + k * (TAU - 0.5) / 9.0
			var a1 := a0 + (TAU - 0.5) / 9.0
			_rod(b, Vector3(cos(a0) * w, 1.07 + i * 0.075 + sin(a0) * 0.03, sin(a0) * w * 0.72), Vector3(cos(a1) * w, 1.07 + i * 0.075 + sin(a1) * 0.03, sin(a1) * w * 0.72), 0.016, 0.016, bone, 4)
	b.box(Vector3(0, 1.22, -0.125), Vector3(0.045, 0.32, 0.025), bone.darkened(0.06))
	for s in [-1, 1]:
		_rod(b, Vector3(0, 1.43, -0.09), Vector3(0.27 * s, 1.44, 0.01), 0.022, 0.026, bone)
		b.ball(Vector3(0.285 * s, 1.42, 0), 0.052, bone, 1.0, 6)
	_loft(b, [[0, 1.585, -0.028, 0.080, 0.090], [0, 1.655, -0.008, 0.112, 0.118], [0, 1.745, 0.008, 0.118, 0.125], [0, 1.815, 0.012, 0.075, 0.080]], bone.lightened(0.10), 10)
	b.box(Vector3(0, 1.525, -0.070), Vector3(0.112, 0.045, 0.080), bone.darkened(0.06), Vector3(0.12, 0, 0))
	for i in 5: b.box(Vector3(-0.036 + i * 0.018, 1.565, -0.116), Vector3(0.011, 0.028, 0.012), bone.lightened(0.2))
	b.box(Vector3(0, 1.612, -0.121), Vector3(0.022, 0.030, 0.014), Color(0.08, 0.07, 0.06))
	for s in [-1, 1]:
		b.ball(Vector3(0.045 * s, 1.665, -0.103), 0.032, Color(0.07, 0.06, 0.055), 1.0, 6)
		eyes.ball(Vector3(0.045 * s, 1.665, -0.130), 0.010, Color.WHITE, 1.0, 5)
	var rag := accent.darkened(0.45).lerp(Color(0.25, 0.23, 0.19), 0.5)
	_loft(b, [[0, 0.80, 0, 0.20, 0.135], [0, 0.88, 0, 0.195, 0.13]], LEATHER.lightened(0.05))
	for i in 5: b.box(Vector3(-0.13 + i * 0.065, 0.66 - 0.05 * (i * 3 % 4), -0.125), Vector3(0.058, 0.22 + 0.10 * (i * 3 % 4), 0.018), rag.lightened(0.04 * (i % 2)), Vector3(0.05, 0, 0))
	for i in 5: b.box(Vector3(-0.17 + i * 0.085, 0.98 + 0.06 * (i * 2 % 3), 0.150), Vector3(0.080, 0.95 - 0.12 * (i * 2 % 3), 0.016), rag.darkened(0.06 * (i % 2)), Vector3(-0.06, 0, 0))
	if variant % 2 == 0: _loft(b, [[0, 1.72, 0, 0.145, 0.146], [0, 1.80, 0, 0.128, 0.13], [0, 1.885, 0, 0.03, 0.03]], Color(0.42, 0.30, 0.22))
	var leg := MB.new()
	_rod(leg, Vector3.ZERO, Vector3(0, -0.38, -0.02), 0.034, 0.027, bone)
	_rod(leg, Vector3(0, -0.40, -0.02), Vector3(0, -0.74, 0.01), 0.030, 0.021, bone)
	leg.ball(Vector3(0, -0.39, -0.025), 0.045, bone, 1.0, 6).ball(Vector3(0, 0, 0), 0.048, bone, 1.0, 6)
	leg.box(Vector3(0, -0.775, -0.055), Vector3(0.075, 0.045, 0.21), bone.darkened(0.08))
	var arms := [MB.new(), MB.new()]
	for a in arms:
		_rod(a, Vector3.ZERO, Vector3(0, -0.29, 0.02), 0.027, 0.021, bone)
		for s in [-1, 1]: _rod(a, Vector3(0.014 * s, -0.31, 0.02), Vector3(0.018 * s, -0.59, 0), 0.015, 0.013, bone, 5)
		a.ball(Vector3(0, -0.30, 0.02), 0.034, bone, 1.0, 6).ball(Vector3(0, -0.64, 0), 0.044, bone.darkened(0.05), 1.0, 6)
	weapon(arms[1], "sword", Color(0.45, 0.33, 0.24))
	return {"body": [b.mesh(), Vector3.ZERO], "leg_l": [leg.mesh(), Vector3(-0.115, 0.80, 0)], "leg_r": [leg.mesh(), Vector3(0.115, 0.80, 0)],
		"arm_l": [arms[0].mesh(), Vector3(-0.304, 1.403, 0)], "arm_r": [arms[1].mesh(), Vector3(0.304, 1.403, 0)]}

## A shroud with something cold inside it. Nothing below the hem touches the floor.
static func _wraith(cloth: Color) -> Dictionary:
	var b := MB.new()
	var cold := b.surface(Deeps.glowing(Color(0.45, 0.92, 1.0), 2.2))
	var dark := cloth.darkened(0.55)
	_loft(b, [[0, 0.42, 0.05, 0.27, 0.24], [0, 0.80, 0.02, 0.22, 0.18], [0, 1.15, 0, 0.26, 0.19], [0, 1.40, 0, 0.29, 0.18], [0, 1.52, 0.01, 0.13, 0.11]], cloth.darkened(0.25), 10)
	for i in 14:
		var a := TAU * i / 14.0
		var rim := Vector3(cos(a) * 0.265, 0.45, 0.05 + sin(a) * 0.235)
		_rod(b, rim, rim + Vector3(cos(a) * 0.07, -0.20 - 0.09 * (i * 5 % 4), sin(a) * 0.07 + 0.05), 0.062, 0.004, cloth.darkened(0.30 + 0.06 * (i % 3)), 4)
	_loft(b, [[0, 1.45, 0.05, 0.175, 0.125], [0, 1.64, 0.04, 0.180, 0.150], [0, 1.79, 0.03, 0.135, 0.135], [0, 1.90, 0.09, 0.045, 0.055], [0, 1.95, 0.17, 0.010, 0.012]], cloth.darkened(0.12), 10)
	_loft(b, [[0, 1.52, -0.075, 0.095, 0.050], [0, 1.64, -0.090, 0.118, 0.050], [0, 1.75, -0.075, 0.080, 0.045]], Color(0.02, 0.03, 0.04), 8)
	for s in [-1, 1]:
		cold.ball(Vector3(0.045 * s, 1.655, -0.140), 0.019, Color.WHITE, 0.7, 6)
		for i in 4: b.box(Vector3(s * (0.10 + 0.05 * i), 1.16 - 0.05 * (i % 3), 0.20), Vector3(0.055, 0.66 + 0.12 * (i % 3), 0.014), dark, Vector3(-0.16, 0, 0.06 * s))
	for i in 6: _rod(b, Vector3(-0.15 + i * 0.06, 1.12 + absf(i - 2.5) * 0.045, -0.19), Vector3(-0.09 + i * 0.06, 1.12 + absf(i - 1.5) * 0.045, -0.19), 0.014, 0.014, STEEL.darkened(0.35), 4)
	var wisp := MB.new()
	for i in 3: _rod(wisp, Vector3((i - 1) * 0.05, -0.30, 0.03), Vector3((i - 1) * 0.07, -0.62 - 0.05 * (i % 2), 0.12), 0.050, 0.003, dark, 4)
	var arms := [MB.new(), MB.new()]
	for a in arms:
		_loft(a, [[0, -0.60, -0.01, 0.105, 0.115], [0, -0.42, 0.01, 0.090, 0.10], [0, -0.13, 0, 0.082, 0.085], [0, 0.08, 0, 0.066, 0.074]], cloth.darkened(0.2), 7)
		var hand: MB = a.surface(Deeps.glowing(Color(0.45, 0.92, 1.0), 1.1))
		for k in 4: _rod(hand, Vector3((k - 1.5) * 0.026, -0.60, -0.01), Vector3((k - 1.5) * 0.040, -0.76 - 0.02 * (k % 2), -0.05), 0.013, 0.003, Color.WHITE, 4)
	return {"body": [b.mesh(), Vector3.ZERO], "leg_l": [wisp.mesh(), Vector3(-0.10, 0.80, 0.04)], "leg_r": [wisp.mesh(), Vector3(0.10, 0.80, 0.04)],
		"arm_l": [arms[0].mesh(), Vector3(-0.304, 1.403, 0)], "arm_r": [arms[1].mesh(), Vector3(0.304, 1.403, 0)]}

static func _troll(cloth: Color) -> Dictionary:
	var hide := Color(0.45, 0.50, 0.36)
	var belly := Color(0.60, 0.60, 0.44)
	var b := MB.new()
	var eyes := b.surface(Deeps.glowing(Color(1.0, 0.70, 0.20), 1.4))
	_loft(b, [[0, 0.60, 0.02, 0.27, 0.22], [0, 0.82, -0.02, 0.36, 0.31], [0, 1.02, -0.02, 0.37, 0.32], [0, 1.25, 0.03, 0.37, 0.27], [0, 1.44, 0.05, 0.32, 0.22], [0, 1.53, 0.03, 0.15, 0.13]], hide, 11)
	_loft(b, [[0, 0.74, -0.15, 0.20, 0.17], [0, 0.95, -0.17, 0.26, 0.20], [0, 1.18, -0.12, 0.22, 0.15]], belly, 9)
	_loft(b, [[0, 1.33, -0.22, 0.09, 0.09], [0, 1.40, -0.25, 0.155, 0.13], [0, 1.50, -0.23, 0.160, 0.145], [0, 1.60, -0.19, 0.125, 0.125], [0, 1.67, -0.16, 0.06, 0.07]], hide.lightened(0.06), 9)
	b.box(Vector3(0, 1.535, -0.355), Vector3(0.25, 0.045, 0.06), hide.darkened(0.22), Vector3(0.15, 0, 0))
	b.ball(Vector3(0, 1.465, -0.395), 0.058, hide.lightened(0.16), 1.1, 7)
	b.box(Vector3(0, 1.385, -0.350), Vector3(0.19, 0.022, 0.05), Color(0.20, 0.10, 0.09))
	for s in [-1, 1]:
		eyes.ball(Vector3(0.066 * s, 1.500, -0.375), 0.019, Color.WHITE, 0.8, 5)
		_rod(b, Vector3(0.070 * s, 1.37, -0.365), Vector3(0.085 * s, 1.475, -0.400), 0.021, 0.003, Color(0.90, 0.86, 0.70), 5)
		_rod(b, Vector3(0.14 * s, 1.50, -0.19), Vector3(0.32 * s, 1.58, -0.12), 0.055, 0.006, hide.lightened(0.10), 5)
		for i in 4: b.ball(Vector3(s * (0.16 + 0.06 * i), 1.47 - 0.05 * i, 0.12 + 0.04 * (i % 2)), 0.085 - 0.01 * i, Color(0.30, 0.42, 0.17).lightened(0.05 * i), 0.6, 6)
	for i in 5: b.ball(Vector3(0.10 * sin(i * 2.4), 1.42 - i * 0.12, 0.27 + 0.03 * (i % 2)), 0.060, Color(0.50, 0.49, 0.44), 0.8, 5)
	_loft(b, [[0, 0.70, -0.01, 0.335, 0.285], [0, 0.79, -0.02, 0.362, 0.318]], LEATHER.lightened(0.08), 11)
	for i in 7: b.box(Vector3(-0.21 + i * 0.07, 0.55 - 0.03 * (i % 3), -0.285), Vector3(0.068, 0.30 + 0.06 * (i % 3), 0.024), cloth.darkened(0.1 * (i % 2)), Vector3(0.06, 0, 0))
	for i in 7: b.box(Vector3(-0.21 + i * 0.07, 0.55, 0.255), Vector3(0.068, 0.32, 0.024), cloth.darkened(0.12), Vector3(-0.06, 0, 0))
	Deeps.skull(b, Vector3(0.24, 0.70, -0.32), 0.3 * 0.4)
	var leg := MB.new()
	_loft(leg, [[0, -0.80, -0.06, 0.135, 0.205], [0, -0.70, -0.04, 0.130, 0.185], [0, -0.58, 0, 0.105, 0.115], [0, -0.25, -0.02, 0.145, 0.150], [0, 0.04, 0, 0.150, 0.165]], hide.darkened(0.06), 9)
	for i in 3: leg.ball(Vector3((i - 1) * 0.075, -0.765, -0.245), 0.038, Color(0.72, 0.68, 0.52), 0.8, 5)
	var arms := [MB.new(), MB.new()]
	for a in arms:
		_loft(a, [[0, -0.60, 0, 0.085, 0.090], [0, -0.40, 0.01, 0.125, 0.130], [0, -0.28, 0.02, 0.095, 0.100], [0, -0.08, 0, 0.140, 0.145], [0, 0.10, 0, 0.09, 0.10]], hide, 9)
		_loft(a, [[0, -0.56, 0, 0.100, 0.105], [0, -0.48, 0, 0.115, 0.120]], LEATHER, 9)
		a.ball(Vector3(0, -0.65, 0), 0.105, hide.lightened(0.05), 0.95, 7)
	weapon(arms[1], "club", cloth)
	return {"body": [b.mesh(), Vector3.ZERO], "leg_l": [leg.mesh(), Vector3(-0.17, 0.80, 0)], "leg_r": [leg.mesh(), Vector3(0.17, 0.80, 0)],
		"arm_l": [arms[0].mesh(), Vector3(-0.41, 1.34, 0)], "arm_r": [arms[1].mesh(), Vector3(0.41, 1.34, 0)]}
