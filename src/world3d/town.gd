class_name Town extends Node3D
var f: Node3D
var t: Dictionary
var gates: Array[Vector3] = []
var wall_r := 0.0
var services: Array = []   # {pos, label, do, room (id, if indoors), stand (the keeper), out (before the door)}
var rooms: Array = []      # {id, c, hx, hz, cos, sin, din, dout, roof}
var owner_shown := -1
var people := false
var _folk: Array = []
var _b: MB
var _org: Vector3

func build(field: Node3D, sett: Dictionary) -> void:
	f = field
	t = sett
	owner_shown = t.owner
	position = f.at(t.pos)
	_org = position
	_b = MB.new()
	var r := RandomNumberGenerator.new()
	r.seed = hash([G.world.s.seed, t.id, "town"])
	var size: int = t.type
	var rad := World.radius(t)
	var col: Color = G.world.nation(t.owner).color
	var th: Color = DB.COLORS[t.theme]
	var wallc: Color = [Color(0.72, 0.64, 0.5), Color(0.76, 0.7, 0.58), Color(0.66, 0.65, 0.62)][size]
	# Plaza with the banner of whoever holds the place.
	_b.cyl(Vector3(0, 0.02, 0), 10.0 + size * 2.0, 10.0 + size * 2.0, 0.06, Color(0.55, 0.5, 0.42), 14)
	_b.cyl(Vector3.ZERO, 0.12, 0.1, 9.0, Models.WOOD, 6)
	_b.box(Vector3(1.3, 7.6, 0), Vector3(2.4, 2.4, 0.08), col).box(Vector3(1.3, 7.6, 0), Vector3(1.0, 1.0, 0.12), th)
	f.add_obstacle([_org.x, _org.z, 0.4])
	# Services ring the plaza, each a building with someone standing before it.
	var kinds := [["site", ""], ["merchant", "%s, merchant" % t.merchant], ["tavern", "%s, tavern keeper" % t.keeper], ["trainer", "%s, master of %s" % [t.trainer.name, DB.SKILL_NAMES[t.trainer.skill]]], ["hall", "%s, %s" % [t.reeve, ["reeve", "castellan", "war council"][size]]]]
	kinds[0][1] = "%s (%s of %s)" % [DB.SITES[t.theme][t.site][0], DB.SITE_KIND[t.site], DB.SKILL_NAMES[t.theme]]
	var ring := 16.0 + size * 3.0
	var nr := RandomNumberGenerator.new()
	nr.seed = hash([G.world.s.seed, t.id, "signs"])
	var inn := "The %s %s" % [["Gilded", "Drunken", "Laughing", "Black", "Broken", "Weary", "Red", "Honest"][nr.randi() % 8], ["Boar", "Lantern", "Griffin", "Barrel", "Crown", "Pilgrim", "Goose", "Anvil"][nr.randi() % 8]]
	var store: String = "%s's %s" % [t.merchant.split(" ")[0], ["Goods", "Arms & Wares", "Emporium"][size]]
	kinds[2][1] = "%s, keeper of %s" % [t.keeper, inn]
	for i in kinds.size():
		var a = i * TAU / kinds.size() + t.id
		var dir := Vector3(cos(a), 0, sin(a))
		var p := dir * ring
		var rot := atan2(-dir.x, -dir.z)
		var srv := {"pos": _org + p - dir * 5.8, "face": dir, "label": kinds[i][1], "kind": kinds[i][0], "do": G.ui.open_town.bind(t.id, kinds[i][0])}
		match kinds[i][0]:
			"site":
				_site(p, rot, th, size)
				_sign(p, rot, [3.5, 3.0, 3.0][t.site], ["sanctum", "workshop", "barracks"][t.site], DB.SITES[t.theme][t.site][0], th)
			"hall":
				_sign(p, rot, 3.5, "hall", ["Reeve's House", "Town Hall", "War Council"][size], col)
				_house(p, Vector3(8 + size * 2, 5 + size * 2, 7), rot, wallc, col.darkened(0.2))
				for sx in [-1, 1]: _b.box(p + Basis(Vector3.UP, rot) * Vector3(sx * 2.6, 3.4, 3.65), Vector3(1.1, 2.8, 0.08), col, Vector3(0, rot, 0))
			"tavern":
				_room(srv, p, Vector3(10.4, 3.5, 8.6), rot, Color(0.62, 0.48, 0.34), Color(0.5, 0.22, 0.14))
				_sign(p, rot, 4.62, "tavern", inn, Color(0.95, 0.75, 0.3))
			"merchant" when size > 0:
				_room(srv, p, Vector3(8.8, 3.5, 7.6), rot, wallc, Color(0.3, 0.4, 0.5))
				_sign(p, rot, 4.12, "merchant", store, Color(0.95, 0.8, 0.35))
			"merchant":
				_sign(p, rot, 2.5, "merchant", store, Color(0.95, 0.8, 0.35))
				_house(p, Vector3(6, 3.6, 5), rot, wallc, Color(0.3, 0.4, 0.5))
				_b.box(p - dir * 4.2 + Vector3(0, 2.3, 0), Vector3(4, 0.1, 2), Color(0.8, 0.3, 0.25), Vector3(0.2, rot, 0))
			"trainer":
				_house(p, Vector3(6, 4, 5.5), rot, wallc.darkened(0.1), DB.COLORS[t.trainer.skill].darkened(0.35))
				_sign(p, rot, 2.75, "trainer", "School of %s" % DB.SKILL_NAMES[t.trainer.skill], DB.COLORS[t.trainer.skill])
		services.append(srv)
	var held := _works(size, ring, rad, col)
	# Homes in rough rings between plaza and wall.
	var placed: Array[Vector2] = []
	for k in [9, 20, 44][size] * 6:
		if placed.size() >= [9, 20, 44][size]: break
		var a := r.randf() * TAU
		var q := Vector2.from_angle(a) * r.randf_range(ring + 9.0, rad - 7.0)
		if placed.any(func(o): return o.distance_to(q) < 8.0) or held.any(func(o): return o.distance_to(q) < 6.5): continue
		var gate_line := false
		for g in 4: # keep the streets to the gates open
			var gd := Vector2.from_angle(g * PI / 2 + t.id)
			if q.dot(gd) > 0 and absf(q.cross(gd)) < 6.0: gate_line = true
		if gate_line: continue
		placed.append(q)
		_house(Vector3(q.x, 0, q.y), Vector3(r.randf_range(4, 5.6), r.randf_range(2.7, 3.6) + (2.2 if size == 2 and r.randf() < 0.45 else 0.0), r.randf_range(4, 6)), -a + PI / 2 + r.randf_range(-0.2, 0.2), wallc.darkened(r.randf() * 0.18), Color(0.42, 0.26, 0.18).lerp(th.darkened(0.4), 0.3).darkened(r.randf() * 0.2))
	if size > 0: _walls(size, rad, col)
	var mi := _b.node()
	add_child(mi)
	for i in 1 + size:
		var l := OmniLight3D.new()
		l.light_color = Color(1, 0.75, 0.45)
		l.omni_range = 24
		l.light_energy = 0.9
		l.position = Vector3(cos(i * 2.1) * 9, 4.5, sin(i * 2.1) * 9)
		l.distance_fade_enabled = true
		l.distance_fade_begin = 120
		add_child(l)
	var name_l := Label3D.new()
	name_l.text = t.name
	name_l.font_size = 96
	name_l.pixel_size = 0.03
	name_l.position.y = 21 if size == 2 else 14
	name_l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_l.modulate = col.lightened(0.5)
	name_l.outline_size = 20
	name_l.visibility_range_begin = 90
	name_l.visibility_range_end = 700
	add_child(name_l)
	_b = null

func _obs(p: Vector3, hx: float, hz: float, rot: float, h: float) -> void:
	f.add_obstacle([_org.x + p.x, _org.z + p.z, hx, hz, cos(-rot), sin(-rot), h, t.id])

func _house(p: Vector3, s: Vector3, rot: float, wall: Color, roofc: Color) -> void:
	var bs := Basis(Vector3.UP, rot)
	_b.box(p + Vector3(0, s.y / 2 - 0.4, 0), Vector3(s.x, s.y + 0.8, s.z), wall, Vector3(0, rot, 0))
	_b.roof(p + Vector3(0, s.y, 0), Vector3(s.x + 0.9, s.x * 0.5, s.z + 0.9), roofc, rot)
	_b.box(p + bs * Vector3(0, 1.05, s.z / 2), Vector3(1.1, 2.1, 0.12), Models.WOOD, Vector3(0, rot, 0))
	for sx in [-1, 1]:
		_b.box(p + bs * Vector3(sx * s.x * 0.32, s.y * 0.62, s.z / 2), Vector3(0.7, 0.8, 0.1), Color(0.95, 0.8, 0.45), Vector3(0, rot, 0))
		_b.box(p + bs * Vector3(sx * s.x / 2, s.y / 2, s.z / 2), Vector3(0.22, s.y, 0.22), Models.WOOD, Vector3(0, rot, 0))
	_obs(p, s.x / 2 + 0.15, s.z / 2 + 0.15, rot, s.y + s.x * 0.3)

## Archer towers by the gates, barricades behind them, a ley circle and a war standard near the square.
func _works(size: int, ring: float, rad: float, col: Color) -> Array:
	var out := []
	var put := func(kind: String, q: Vector2, dir: Vector2, theme := "any", h := 5.2) -> void:
		var w: Dictionary = f.add_work(t.id, kind, t.pos + q, dir, theme, h)
		f.draw_work(_b, w, w.pos - _org, col)
		out.append(q)
	for g in (4 if size > 0 else 2):
		var gd := Vector2.from_angle((g * PI / 2 if size > 0 else g * PI + 0.9) + t.id)
		var across := gd.orthogonal()
		if size > 0 or g == 0: put.call("tower", gd * (rad - 5.5) + across * 7.5, -gd, "any", [4.8, 5.8, 8.6][size])
		put.call("cover", gd * (rad - 8.0) - across * 6.5, gd)
	put.call("ley", Vector2.from_angle(TAU * 0.1 + t.id) * (ring + 1.0), Vector2.RIGHT, t.theme if t.theme in DB.MAGIC else "any")
	put.call("banner", Vector2.from_angle(TAU * 0.5 + t.id) * (ring + 1.0), -Vector2.from_angle(TAU * 0.5 + t.id))
	return out

## A board over the door with the name, and a painted sign on a bracket that can be read from down the street.
func _sign(p: Vector3, rot: float, front: float, icon: String, title: String, col: Color) -> void:
	var bs := Basis(Vector3.UP, rot)
	var turn := Vector3(0, rot, 0)
	var wide := clampf(title.length() * 0.21 + 0.5, 2.4, 5.2)
	_b.box(p + bs * Vector3(0, 2.85, front + 0.14), Vector3(wide, 0.62, 0.12), Color(0.24, 0.15, 0.09), turn)
	_b.box(p + bs * Vector3(0, 3.2, front + 0.14), Vector3(wide + 0.1, 0.08, 0.18), col, turn)
	var l := Label3D.new()
	l.text = title
	l.font_size = 64
	l.pixel_size = 0.0062
	l.outline_size = 10
	l.modulate = Color(1, 0.93, 0.75)
	l.double_sided = false
	l.position = p + bs * Vector3(0, 2.85, front + 0.22)
	l.rotation.y = rot
	l.visibility_range_end = 60
	add_child(l)
	var o := Vector3(-wide / 2 - 0.35, 2.9, front + 1.0)
	_b.box(p + bs * (o + Vector3(0, 0.68, -0.4)), Vector3(0.08, 0.08, 1.5), Color(0.15, 0.13, 0.12), turn)
	_b.box(p + bs * o, Vector3(0.1, 1.15, 1.15), Color(0.3, 0.19, 0.11), turn)
	for sx in [-1, 1]:
		var put := func(y: float, z: float, h: float, w: float, c: Color, tilt := 0.0) -> void: _b.box(p + bs * (o + Vector3(sx * 0.07, y, z)), Vector3(0.05, h, w), c, Vector3(tilt, rot, 0))
		match icon:
			"tavern":
				put.call(-0.05, 0.05, 0.55, 0.42, col)
				put.call(0.27, 0.05, 0.14, 0.5, Color.WHITE)
				put.call(-0.05, -0.27, 0.32, 0.1, col)
			"merchant":
				put.call(-0.12, 0.0, 0.5, 0.6, Color(0.55, 0.33, 0.16))
				put.call(0.2, 0.0, 0.16, 0.26, Color(0.75, 0.2, 0.15))
				for z in [-0.18, 0.0, 0.18]: put.call(-0.12, z, 0.15, 0.13, col)
			"trainer", "barracks":
				for a in [-0.75, 0.75]:
					put.call(0.0, 0.0, 0.95, 0.1, Models.STEEL, a)
					put.call(-0.2, 0.2 * signf(a), 0.08, 0.32, col, a)
			"hall":
				put.call(-0.18, 0.0, 0.25, 0.7, Color.GOLD)
				for z in [-0.28, 0.0, 0.28]: put.call(0.08, z, 0.35, 0.13, Color.GOLD)
			"workshop":
				put.call(0.18, 0.0, 0.3, 0.65, Models.STEEL)
				put.call(-0.15, 0.0, 0.55, 0.12, col)
			_:
				put.call(0.0, 0.0, 0.5, 0.5, col, PI / 4)
				put.call(0.0, 0.0, 0.8, 0.08, col.lightened(0.4))

## A shop you can walk into: real walls with a doorway, and a roof that lifts away while you are inside.
func _room(srv: Dictionary, p: Vector3, s: Vector3, rot: float, wall: Color, roofc: Color) -> void:
	var bs := Basis(Vector3.UP, rot)
	var turn := Vector3(0, rot, 0)
	var hx := s.x / 2
	var hz := s.z / 2
	var h := s.y
	var door := 1.05
	var seg := (s.x - door * 2) / 2
	var id := "%d:%s" % [t.id, srv.kind]
	var put := func(c: Vector3, size_: Vector3, col: Color, solid := true) -> void:
		_b.box(p + bs * c, size_, col, turn)
		if solid: _obs(p + bs * c, size_.x / 2, size_.z / 2, rot, c.y + size_.y / 2)
	put.call(Vector3(0, h / 2 - 0.3, -hz), Vector3(s.x + 0.5, h + 0.6, 0.5), wall)
	for sx in [-1, 1]:
		put.call(Vector3(sx * hx, h / 2 - 0.3, 0), Vector3(0.5, h + 0.6, s.z), wall)
		put.call(Vector3(sx * (door + seg / 2), h / 2 - 0.3, hz), Vector3(seg, h + 0.6, 0.5), wall)
		put.call(Vector3(sx * (door + 0.08), 1.2, hz + 0.05), Vector3(0.18, 2.5, 0.62), Models.WOOD, false)
		put.call(Vector3(sx * hx * 0.66, 1.75, hz + 0.24), Vector3(0.9, 0.9, 0.08), Color(0.95, 0.8, 0.45), false)
		for sz in [-1, 1]: put.call(Vector3(sx * hx, h / 2, sz * hz), Vector3(0.6, h, 0.6), Models.WOOD, false)
	_b.box(p + bs * Vector3(0, (h + 2.4) / 2, hz), Vector3(door * 2, h - 2.4, 0.5), wall, turn)
	_b.box(p + Vector3(0, 0.03, 0), Vector3(s.x, 0.1, s.z), Color(0.4, 0.28, 0.18), turn)
	for i in 6: _b.box(p + bs * Vector3((i - 2.5) * s.x / 6, 0.06, 0), Vector3(0.05, 0.06, s.z), Color(0.3, 0.2, 0.13), turn)
	put.call(Vector3(0, 0.55, -hz * 0.35), Vector3(s.x * 0.55, 1.1, 0.6), Color(0.45, 0.3, 0.17))
	_b.box(p + bs * Vector3(0, 1.13, -hz * 0.35), Vector3(s.x * 0.58, 0.08, 0.75), Color(0.58, 0.4, 0.24), turn)
	var goods := [Color(0.7, 0.25, 0.2), Color(0.25, 0.45, 0.65), Color(0.8, 0.7, 0.35), Color(0.35, 0.55, 0.3), Models.STEEL]
	for y in [1.2, 2.0]: # shelves behind the counter
		_b.box(p + bs * Vector3(0, y, -hz + 0.5), Vector3(s.x * 0.75, 0.07, 0.45), Models.WOOD, turn)
		for i in 9: _b.box(p + bs * Vector3((i - 4) * s.x * 0.08, y + 0.2, -hz + 0.5), Vector3(0.26, 0.24 + 0.12 * ((i * 7 + int(y)) % 3), 0.26), goods[(i * 3 + int(y * 2)) % 5], turn)
	var round_ := func(x: float, z: float, r: float) -> void:
		var q := p + bs * Vector3(x, 0, z)
		f.add_obstacle([_org.x + q.x, _org.z + q.z, r, t.id])
	if srv.kind == "tavern":
		for sx in [-1, 1]:
			var q := p + bs * Vector3(sx * hx * 0.6, 0, hz * 0.42)
			_b.cyl(q, 0.14, 0.14, 0.85, Models.WOOD, 6).cyl(q + Vector3(0, 0.85, 0), 0.8, 0.8, 0.09, Color(0.55, 0.38, 0.22), 9)
			for i in 3:
				_b.cyl(q + Vector3(cos(i * 2.1), 0, sin(i * 2.1)) * 1.15, 0.22, 0.22, 0.5, Models.WOOD, 6)
				_b.cyl(q + Vector3(cos(i * 2.1 + 0.5) * 0.45, 0.94, sin(i * 2.1 + 0.5) * 0.45), 0.08, 0.08, 0.18, Color(0.85, 0.7, 0.35), 6)
			round_.call(sx * hx * 0.6, hz * 0.42, 0.75)
			_b.cyl(p + bs * Vector3(sx * hx * 0.82, 0, -hz * 0.72), 0.45, 0.45, 1.1, Color(0.42, 0.27, 0.15), 8)
		_b.box(p + bs * Vector3(-hx + 0.6, 0.9, -0.3), Vector3(0.8, 1.9, 1.6), Color(0.45, 0.44, 0.43), turn).box(p + bs * Vector3(-hx + 0.95, 0.5, -0.3), Vector3(0.2, 0.8, 0.9), Color(1.0, 0.5, 0.12), turn)
	else:
		for sx in [-1, 1]: # racks of arms and bolts of cloth
			put.call(Vector3(sx * (hx - 0.65), 0.45, hz * 0.2), Vector3(0.7, 0.9, hz * 0.95), Color(0.42, 0.29, 0.18))
			for i in 5: _b.box(p + bs * Vector3(sx * (hx - 0.65), 1.15, hz * 0.2 + (i - 2) * 0.55), Vector3(0.5, 0.5, 0.35) if sx > 0 else Vector3(0.08, 1.3, 0.12), goods[i], turn + Vector3(0, 0, 0.0 if sx > 0 else 0.15))
	var top := MB.new()
	top.roof(p + Vector3(0, h, 0), Vector3(s.x + 1.1, s.x * 0.42, s.z + 1.1), roofc, rot)
	var roof := top.node()
	add_child(roof)
	var lamp := OmniLight3D.new()
	lamp.position = p + bs * Vector3(0, 2.7, hz * 0.15)
	lamp.light_color = Color(1, 0.78, 0.5)
	lamp.omni_range = 9
	lamp.light_energy = 1.6
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 40
	add_child(lamp)
	var w := func(x: float, z: float) -> Vector3: return _org + p + bs * Vector3(x, 0, z)
	rooms.append({"id": id, "c": _org + p, "hx": hx, "hz": hz, "cos": cos(-rot), "sin": sin(-rot), "din": w.call(0, hz - 1.1), "dout": w.call(0, hz + 1.6), "roof": roof})
	srv.pos = w.call(0, -hz * 0.35 + 1.2)
	srv["room"] = id
	srv["stand"] = w.call(0, -hz * 0.64)
	srv["out"] = w.call(0, hz + 2.0)
	if srv.kind == "tavern": srv["guests"] = [w.call(-hx * 0.6 + 1.3, hz * 0.42 - 0.6), w.call(hx * 0.6, hz * 0.42 - 1.3)]

func lift_roofs(p: Vector3) -> void:
	for q in rooms:
		var l: Vector2 = f.room_local(q, p)
		q.roof.visible = absf(l.x) > q.hx + 0.1 or absf(l.y) > q.hz + 0.4

func _site(p: Vector3, rot: float, col: Color, size: int) -> void:
	var stone := Color(0.6, 0.58, 0.56)
	match int(t.site):
		0:
			var h := 9.0 + size * 5.0
			_b.cyl(p + Vector3(0, -0.4, 0), 3.4, 2.4, h, stone, 8).cyl(p + Vector3(0, h - 0.4, 0), 3.0, 0.4, 3.2, col.darkened(0.25), 8).ball(p + Vector3(0, h + 3.8, 0), 0.9, col)
			var l := OmniLight3D.new()
			l.light_color = col
			l.omni_range = 26
			l.light_energy = 3.0
			l.position = p + Vector3(0, h + 3.8, 0)
			add_child(l)
			_obs(p, 3.0, 3.0, rot, h)
		1:
			_house(p, Vector3(9, 4, 6), rot, stone, col.darkened(0.35))
			_b.cyl(p + Basis(Vector3.UP, rot) * Vector3(3, 2, -1), 0.8, 0.6, 7, stone.darkened(0.3), 6)
		2:
			_house(p, Vector3(11, 4.4, 6), rot, stone.darkened(0.1), col.darkened(0.3))
			for sx in [-1, 1]:
				var q := p + Basis(Vector3.UP, rot) * Vector3(sx * 5.8, 0, 3.4)
				_b.cyl(q, 0.08, 0.08, 6, Models.WOOD, 5).box(q + Vector3(0, 5, 0), Vector3(0.9, 1.6, 0.06), col, Vector3(0, rot, 0))

func _walls(size: int, rad: float, col: Color) -> void:
	wall_r = rad
	var n := 28 if size == 1 else 36
	var h := 3.4 if size == 1 else 6.5
	var c := Color(0.45, 0.33, 0.22) if size == 1 else Color(0.62, 0.61, 0.6)
	var seg := TAU * rad / n
	for i in n:
		var a = i * TAU / n + t.id
		var p := Vector3(cos(a), 0, sin(a)) * rad
		var rot = -a + PI / 2
		if i % (n / 4) == 0:
			gates.append(_org + p)
			for sx in [-1, 1]:
				var q := p + Basis(Vector3.UP, rot) * Vector3(sx * (seg * 0.5 + 0.6), 0, 0)
				_b.cyl(q + Vector3(0, -0.5, 0), 1.5, 1.3, h + 3.0, c, 6).cyl(q + Vector3(0, h + 2.5, 0), 1.8, 0.0, 2.0, col.darkened(0.2), 6)
				f.add_obstacle([_org.x + q.x, _org.z + q.z, 1.2, 1.2, 1.0, 0.0, h, t.id])
			_b.box(p + Vector3(0, h + 0.7, 0), Vector3(seg, 1.2, 1.4), c, Vector3(0, rot, 0))
			continue
		_b.box(p + Vector3(0, h / 2 - 0.5, 0), Vector3(seg + 0.4, h + 1.0, 1.1 if size == 2 else 0.5), c.darkened(0.05 * (i % 2)), Vector3(0, rot, 0))
		if size == 2:
			for q in 3: _b.box(p + Basis(Vector3.UP, rot) * Vector3((q - 1) * seg / 3, h + 0.35, 0), Vector3(seg / 6, 0.7, 1.1), c, Vector3(0, rot, 0))
		_obs(p, seg / 2 + 0.2, 0.6, rot, h)

func update_people(dist: float) -> void:
	var busy: bool = t.battle >= 0
	if people and (dist > 190.0 or busy): clear_people()
	elif not people and dist < 150.0 and not busy and f.live == null: _populate()
	elif people:
		for a in _folk: # a slow drift about the square
			if is_instance_valid(a) and a.side == -1 and a.slot < 0 and randf() < 0.08: a.post = _org + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * (12.0 + t.type * 3.0)

func _populate() -> void:
	people = true
	for s in services:
		if s.kind == "site": continue
		var a: Actor = f.spawn("militia", -1, s.get("stand", s.pos))
		_dress(a, DB.COLORS[t.theme] if s.kind != "trainer" else DB.COLORS[t.trainer.skill])
		a.slot = 1
		a.rotation.y = atan2(s.face.x, s.face.z)
		_folk.append(a)
		for g in s.get("guests", []):
			var o: Actor = f.spawn("militia", -1, g)
			_dress(o, Color.from_hsv(randf(), 0.35, 0.5))
			o.slot = 1
			_folk.append(o)
	for i in 4 + t.type * 4:
		var a: Actor = f.spawn("militia", -1, _org + Vector3(randf_range(-12, 12), 0, randf_range(-12, 12)))
		_dress(a, Color.from_hsv(randf(), 0.35, 0.55))
		a.slot = -1
		_folk.append(a)
	var posts: Array = gates if not gates.is_empty() else [_org + Vector3(8, 0, 8)]
	for g in posts:
		for k in 2:
			var a: Actor = f.spawn("spearman", t.owner, g + (g - _org).normalized().cross(Vector3.UP) * (k * 4.0 - 2.0) - (g - _org).normalized() * 3.0)
			a.calm = true
			a.rotation.y = atan2(-(g - _org).x, -(g - _org).z)
			_folk.append(a)

func _dress(a: Actor, col: Color) -> void:
	a.calm = true
	a.model.free()
	a.model = Models.person("civ", col, col.lightened(0.3))
	a.add_child(a.model)

func clear_people() -> void:
	people = false
	for a in _folk:
		if is_instance_valid(a) and not a.dead: f.remove(a)
	_folk.clear()
