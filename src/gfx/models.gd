class_name Models extends RefCounted
## Procedural people, beasts and props. Meshes are cached and shared.
static var cache := {}
const SKIN := Color(0.85, 0.66, 0.52)
const STEEL := Color(0.68, 0.7, 0.75)
const WOOD := Color(0.42, 0.29, 0.18)

## Returns a Node3D with children body, leg_l, leg_r, arm_r, arm_l facing -Z.
static func person(look: String, cloth: Color, accent: Color) -> Node3D:
	var key := "%s|%s|%s" % [look, cloth.to_html(), accent.to_html()]
	if not cache.has(key): cache[key] = _build(look, cloth, accent)
	var parts: Dictionary = cache[key]
	var root := Node3D.new()
	for k in parts:
		var mi := MeshInstance3D.new()
		mi.name = k
		mi.mesh = parts[k][0]
		mi.position = parts[k][1]
		root.add_child(mi)
	return root

static func _build(look: String, cloth: Color, accent: Color) -> Dictionary:
	if look in ["wolf", "spider", "horse", "warhorse"]: return _beast(look, cloth, accent)
	var b := MB.new()
	var skin := SKIN
	var dark := cloth.darkened(0.35)
	var heavy := look in ["knight", "shield"]
	if look == "bones":
		skin = Color(0.88, 0.86, 0.76)
		dark = skin.darkened(0.2)
	elif look == "troll":
		skin = Color(0.42, 0.52, 0.36)
		dark = Color(0.3, 0.25, 0.2)
	elif look == "wraith": skin = Color(0.35, 0.75, 0.85)
	b.box(Vector3(0, 1.12, 0), Vector3(0.52, 0.68, 0.3), STEEL if heavy else cloth)
	b.box(Vector3(0, 1.0, -0.16), Vector3(0.3, 0.6, 0.04), accent)
	b.box(Vector3(0, 0.8, 0), Vector3(0.54, 0.1, 0.32), dark)
	b.ball(Vector3(0, 1.66, 0), 0.19, skin, 1.12, 8)
	match look:
		"staff", "wraith":
			b.cyl(Vector3(0, 0.1, 0), 0.4, 0.24, 0.85, cloth)
			b.cyl(Vector3(0, 1.66, 0.02), 0.24, 0.0, 0.42, cloth)
		"bones", "troll": b.box(Vector3(0, 1.58, -0.17), Vector3(0.18, 0.06, 0.05), Color.WHITE)
		"bow", "dagger": b.cyl(Vector3(0, 1.6, 0.03), 0.25, 0.03, 0.34, dark)
		"axe1": b.box(Vector3(0, 1.78, 0), Vector3(0.36, 0.1, 0.36), dark)
		"civ", "player":
			var hair := [Color(0.25, 0.17, 0.1), Color(0.55, 0.4, 0.2), Color(0.15, 0.13, 0.12), Color(0.5, 0.25, 0.12)][absi(cloth.to_rgba32()) % 4] as Color
			b.ball(Vector3(0, 1.74, 0.05), 0.2, hair, 0.95, 8)
		_:
			b.cyl(Vector3(0, 1.64, 0), 0.26, 0.22, 0.14, STEEL, 8).cyl(Vector3(0, 1.78, 0), 0.22, 0.06, 0.16, STEEL, 8)
			if look == "knight": b.box(Vector3(0, 1.95, 0.05), Vector3(0.05, 0.22, 0.36), accent)
	if look in ["knight", "player"]: b.box(Vector3(0, 0.98, 0.2), Vector3(0.5, 1.05, 0.05), accent, Vector3(0.12, 0, 0))
	for sx in [-1, 1]:
		if heavy: b.box(Vector3(0.33 * sx, 1.42, 0), Vector3(0.22, 0.16, 0.3), STEEL)
	var leg := MB.new().box(Vector3(0, -0.38, 0), Vector3(0.2, 0.78, 0.22), dark).box(Vector3(0, -0.74, -0.05), Vector3(0.2, 0.12, 0.34), WOOD.darkened(0.4)).mesh()
	var al := MB.new().box(Vector3(0, -0.3, 0), Vector3(0.15, 0.62, 0.17), STEEL if heavy else cloth).ball(Vector3(0, -0.64, 0), 0.08, skin)
	var ar := MB.new().box(Vector3(0, -0.3, 0), Vector3(0.15, 0.62, 0.17), STEEL if heavy else cloth).ball(Vector3(0, -0.64, 0), 0.08, skin)
	var wl := look
	if look in ["knight", "militia", "bones"]: wl = "sword"
	elif look == "troll": wl = "club"
	elif look == "player": wl = ""
	if wl != "" and wl != "wraith" and wl != "civ": weapon(ar, "axe" if wl == "axe1" else ("sword" if wl == "shield" else wl), accent)
	if look in ["shield", "knight", "sword"]: al.box(Vector3(-0.12, -0.42, -0.08), Vector3(0.07, 0.85 if look == "shield" else 0.6, 0.6 if look == "shield" else 0.45), accent)
	return {"body": [b.mesh(), Vector3.ZERO], "leg_l": [leg, Vector3(-0.14, 0.8, 0)], "leg_r": [leg, Vector3(0.14, 0.8, 0)], "arm_l": [al.mesh(), Vector3(-0.35, 1.42, 0)], "arm_r": [ar.mesh(), Vector3(0.35, 1.42, 0)]}

## Weapons hang from the hand and point along -Z when the arm is down.
static func weapon(m: MB, look: String, accent: Color) -> void:
	var h := Vector3(0, -0.64, 0)
	match look:
		"sword":
			m.box(h + Vector3(0, 0, -0.62), Vector3(0.035, 0.1, 1.0), STEEL)
			m.box(h + Vector3(0, 0, -0.12), Vector3(0.05, 0.28, 0.05), accent)
		"dagger": m.box(h + Vector3(0, 0, -0.28), Vector3(0.03, 0.07, 0.42), STEEL)
		"axe":
			m.box(h + Vector3(0, 0, -0.45), Vector3(0.05, 0.05, 1.5), WOOD)
			m.box(h + Vector3(0, -0.14, -1.05), Vector3(0.05, 0.42, 0.32), STEEL)
		"club": m.cyl(h + Vector3(0, 0, 0.2), 0.05, 0.17, 1.4, WOOD, 6, Vector3(-PI / 2, 0, 0))
		"spear":
			m.box(h + Vector3(0, 0, -0.7), Vector3(0.045, 0.045, 2.6), WOOD)
			m.cyl(h + Vector3(0, 0, -1.95), 0.06, 0.0, 0.32, STEEL, 4, Vector3(-PI / 2, 0, 0))
		"lance":
			m.cyl(h + Vector3(0, 0, 0.7), 0.035, 0.05, 3.9, WOOD, 5, Vector3(-PI / 2, 0, 0))
			m.cyl(h + Vector3(0, 0, -0.35), 0.13, 0.05, 0.25, STEEL, 6, Vector3(-PI / 2, 0, 0))
			m.cyl(h + Vector3(0, 0, -3.2), 0.05, 0.0, 0.4, STEEL, 4, Vector3(-PI / 2, 0, 0))
			m.box(h + Vector3(0, -0.12, -2.7), Vector3(0.03, 0.3, 0.6), accent)
		"bow":
			for s in [-1, 1]: m.box(h + Vector3(0, 0.36 * s, -0.08), Vector3(0.04, 0.74, 0.05), WOOD, Vector3(0.32 * s, 0, 0))
			m.box(h + Vector3(0, 0, 0.05), Vector3(0.01, 1.35, 0.01), Color.WHITE)
		"staff":
			m.box(h + Vector3(0, 0.1, -0.1), Vector3(0.05, 1.9, 0.05), WOOD)
			m.ball(h + Vector3(0, 1.12, -0.1), 0.13, accent)

static func _beast(look: String, col: Color, accent := Color.BLACK) -> Dictionary:
	var b := MB.new()
	if look == "spider":
		b.ball(Vector3(0, 0.55, 0.35), 0.5, col, 0.8, 8).ball(Vector3(0, 0.5, -0.3), 0.3, col.lightened(0.1), 0.8, 8)
		for s in [-1, 1]: b.ball(Vector3(0.1 * s, 0.6, -0.55), 0.06, Color.RED)
		var l := MB.new()
		for s in [-1, 1]:
			for i in 2:
				l.box(Vector3(0.5 * s, 0.2, 0.3 - i * 0.5), Vector3(0.75, 0.06, 0.06), col, Vector3(0, 0, 0.5 * s))
				l.box(Vector3(0.95 * s, 0.02, 0.3 - i * 0.5), Vector3(0.06, 0.8, 0.06), col)
		return {"body": [b.mesh(), Vector3.ZERO], "leg_l": [l.mesh(), Vector3(0, 0.38, 0)], "leg_r": [l.mesh(), Vector3(0, 0.38, -0.25)]}
	var k := 1.0 if look == "wolf" else 1.75
	b.box(Vector3(0, 0.72, 0) * k, Vector3(0.36, 0.4, 1.1) * k, col)
	b.box(Vector3(0, 0.95 if look == "wolf" else 1.12, -0.62) * k, Vector3(0.22, 0.3 if look == "wolf" else 0.62, 0.3) * k, col, Vector3(-0.3, 0, 0))
	b.box(Vector3(0, 0.98 if look == "wolf" else 1.36, -0.88) * k, Vector3(0.18, 0.18, 0.42) * k, col.darkened(0.1))
	b.box(Vector3(0, 0.75, 0.7) * k, Vector3(0.1, 0.1, 0.45) * k, col.darkened(0.3), Vector3(0.6, 0, 0))
	if look != "wolf":
		b.box(Vector3(0, 1.62, 0.05), Vector3(0.62, 0.12, 0.7), Color(0.4, 0.15, 0.12))
		b.box(Vector3(0, 2.25, -0.78), Vector3(0.08, 0.95, 0.3), col.darkened(0.55), Vector3(-0.3, 0, 0)) # mane
		for s in [-1, 1]: b.box(Vector3(0.1 * s, 2.62, -1.3), Vector3(0.07, 0.18, 0.07), col.darkened(0.2))
	if look == "warhorse": # cloth and steel
		for s in [-1, 1]: b.box(Vector3(0.34 * s, 1.12, 0), Vector3(0.05, 0.85, 1.85), accent)
		b.box(Vector3(0, 1.12, 0.97), Vector3(0.66, 0.85, 0.05), accent).box(Vector3(0, 1.12, -0.97), Vector3(0.66, 0.85, 0.05), accent)
		b.box(Vector3(0, 2.45, -1.62), Vector3(0.36, 0.3, 0.6), STEEL)
	var out := {"body": [b.mesh(), Vector3.ZERO]}
	for i in 2:
		var l := MB.new()
		for q in 2:
			var sx := 1 if (q + i) % 2 == 0 else -1
			l.box(Vector3(0.13 * sx, -0.28, -0.42 if q == 0 else 0.42) * k, Vector3(0.1, 0.58, 0.12) * k, col.darkened(0.15))
		out["leg_l" if i == 0 else "leg_r"] = [l.mesh(), Vector3(0, 0.58 * k, 0)]
	return out
