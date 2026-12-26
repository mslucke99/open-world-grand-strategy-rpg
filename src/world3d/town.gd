class_name Town extends Node3D
var f: Node3D
var t: Dictionary
var gates: Array[Vector3] = []
var wall_r := 0.0
var services: Array = []   # {pos, label, do, room (id, if indoors), stand (the keeper), out (before the door)}
var rooms: Array = []      # {id, c, hx, hz, cos, sin, din, dout, roof}
var owner_shown := -1
var people := false
var homes: Array = []      # doorsteps
var fields: Array = []     # {c, dir, spots}
var ponds: Array = []
var _folk: Array = []      # {role, home, work, eve, from, to, off, actor, late, tool, face}
var _guards: Array = []
var _b: MB
var _org: Vector3
var style: RegionalArt.Style

func build(field: Node3D, sett: Dictionary) -> void:
	f = field
	t = sett
	owner_shown = t.owner
	style = RegionalArt.style_at(f.land, t.pos)
	position = f.at(t.pos)
	_org = position
	_b = MB.new()
	var r := RandomNumberGenerator.new()
	r.seed = hash([G.world.s.seed, t.id, "town"])
	var size: int = t.type
	var rad := World.radius(t)
	var col: Color = G.world.nation(t.owner).color
	var th: Color = DB.COLORS[t.theme]
	var wallc: Color = RegionalArt.WALLS[style]
	var roofc: Color = RegionalArt.ROOFS[style]
	# Plaza with the banner of whoever holds the place.
	var paving := RegionalArt.Surface.STONE if size > 0 else RegionalArt.Surface.GRAVEL
	var plaza := _b.surface(RegionalArt.material(paving), 2.0)
	plaza.cyl(Vector3(0, 0.02, 0), 10.0 + size * 2.0, 10.0 + size * 2.0, 0.06, Color(0.61, 0.56, 0.48), 14)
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
				_house(p, Vector3(8 + size * 2, 5 + size * 2, 7), rot, wallc, roofc.darkened(0.16))
				for sx in [-1, 1]: _b.box(p + Basis(Vector3.UP, rot) * Vector3(sx * 2.6, 3.4, 3.65), Vector3(1.1, 2.8, 0.08), col, Vector3(0, rot, 0))
			"tavern":
				_room(srv, p, Vector3(10.4, 3.5, 8.6), rot, wallc.darkened(0.08), roofc.darkened(0.08))
				_sign(p, rot, 4.62, "tavern", inn, Color(0.95, 0.75, 0.3))
			"merchant" when size > 0:
				_room(srv, p, Vector3(8.8, 3.5, 7.6), rot, wallc, roofc)
				_sign(p, rot, 4.12, "merchant", store, Color(0.95, 0.8, 0.35))
			"merchant":
				_sign(p, rot, 2.5, "merchant", store, Color(0.95, 0.8, 0.35))
				_house(p, Vector3(6, 3.6, 5), rot, wallc, roofc)
				_b.box(p - dir * 4.2 + Vector3(0, 2.3, 0), Vector3(4, 0.1, 2), Color(0.8, 0.3, 0.25), Vector3(0.2, rot, 0))
			"trainer":
				_house(p, Vector3(6, 4, 5.5), rot, wallc.darkened(0.1), roofc.lerp(DB.COLORS[t.trainer.skill], 0.14))
				_sign(p, rot, 2.75, "trainer", "School of %s" % DB.SKILL_NAMES[t.trainer.skill], DB.COLORS[t.trainer.skill])
		services.append(srv)
	_plaza_details(ring, size)
	var held := _works(size, ring, rad, col)
	var keep := Vector2.INF
	if size == 2 and t.has("r"):
		keep = Vector2.from_angle(PI / 4 + t.id) * (rad * 0.66)
		_keep(Vector3(keep.x, 0, keep.y), -(PI / 4 + t.id) - PI / 2, wallc.darkened(0.12), col)
	# Homes in rough rings between plaza and wall.
	var placed: Array[Vector2] = []
	var route: Dictionary = G.world.s.get("regional_route", {})
	var entrance := Vector2.ZERO
	if route.get("village", -1) == t.id:
		entrance = t.pos.direction_to(route.crossing)
	var many: int = [14, 38, 96][size] if t.has("r") else [9, 20, 44][size]
	for k in many * 6:
		if placed.size() >= many: break
		var a := r.randf() * TAU
		var q := Vector2.from_angle(a) * r.randf_range(ring + 9.0, rad - 7.0)
		if placed.any(func(o): return o.distance_to(q) < 8.0) or held.any(func(o): return o.distance_to(q) < 6.5) or q.distance_to(keep) < 17.0: continue
		if q.dot(entrance) > 0.0 and absf(q.cross(entrance)) < 13.0: continue
		var gate_line := false
		for g in 4: # keep the streets to the gates open
			var gd := Vector2.from_angle(g * PI / 2 + t.id)
			if q.dot(gd) > 0 and absf(q.cross(gd)) < 6.0: gate_line = true
		if gate_line: continue
		placed.append(q)
		_house(Vector3(q.x, 0, q.y), Vector3(r.randf_range(4, 5.6), r.randf_range(2.7, 3.6) + (2.2 if size == 2 and r.randf() < 0.45 else 0.0), r.randf_range(4, 6)), -a + PI / 2 + r.randf_range(-0.2, 0.2), wallc.darkened(r.randf() * 0.18), roofc.darkened(r.randf() * 0.2))
	if size > 0: _walls(size, rad, col)
	_outskirts(size, rad, r)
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

func _plaza_details(ring: float, size: int) -> void:
	var angle: float = t.id + TAU * 0.5 / 5.0
	var vector := Vector3(cos(angle), 0, sin(angle))
	var across := vector.cross(Vector3.UP)
	var p := vector * (ring + 1.6)
	var yaw := atan2(-vector.x, -vector.z)
	var rotation_ := Vector3(0, yaw, 0)
	var stone := Color(0.56, 0.53, 0.46)
	# A public well and benches leave the centre of the square open.
	var well := -vector * 7.0
	_b.cyl(well, 1.3, 1.25, 0.85, stone, 10)
	_b.cyl(well + Vector3.UP * 0.85, 1.12, 1.12, 0.04, Color(0.16, 0.29, 0.35), 10)
	for side in [-1, 1]:
		_b.box(well + across * 0.98 * side + Vector3.UP * 1.35, Vector3(0.15, 2.7, 0.15), Models.WOOD, rotation_)
		_b.box(-vector * 7.1 + across * 3.0 * side + Vector3.UP * 0.42, Vector3(1.8, 0.26, 0.49), Models.WOOD, rotation_)
	_roof(_b, well + Vector3.UP * 2.36, Vector3(2.9, 0, 2.25), yaw, RegionalArt.ROOFS[style])
	_obs(well, 1.08, 1.08, yaw, 3.2)
	# The market stall and visible grain stores mark the trade side of the plaza.
	for i in size + 1:
		var stall := p + across * (i - size * 0.5) * 3.15
		_b.box(stall + Vector3.UP * 0.88, Vector3(2.65, 0.18, 1.45), Models.WOOD, rotation_)
		for side in [-1, 1]:
			_b.box(stall + across * 1.23 * side + Vector3.UP * 1.24, Vector3(0.12, 2.5, 0.12), Models.WOOD)
			_b.ball(stall + across * 0.60 * side + Vector3.UP, 0.41, Color(0.73, 0.58, 0.30), 0.43)
		if style == RegionalArt.Style.HIGHLAND:
			_roof(_b, stall + Vector3.UP * 2.34, Vector3(2.64, 0, 1.70), yaw, RegionalArt.ROOFS[style])
		else:
			for stripe in 5:
				var canvas := stall + across * (stripe - 2) * 0.58 + Vector3.UP * 2.42
				_b.box(canvas, Vector3(0.59, 0.1, 2.15), Color.WHEAT if stripe % 2 == 0 else Color("#9f5945"), rotation_)
		_b.cyl(stall + vector * 1.35 + across * 0.84, 0.48, 0.43, 0.86, Models.WOOD, 8)
		_b.box(stall + vector * 1.25 - across * 0.54 + Vector3.UP * 0.34, Vector3(0.76, 0.68, 0.74), Models.WOOD.lightened(0.14), rotation_)
		_obs(stall, 1.35, 0.78, yaw, 1.1)

func _obs(p: Vector3, hx: float, hz: float, rot: float, h: float) -> void:
	f.add_obstacle([_org.x + p.x, _org.z + p.z, hx, hz, cos(-rot), sin(-rot), h, t.id])

func _wall() -> MB:
	return _b.surface(RegionalArt.material(RegionalArt.WALL_SURFACES[style]))

func _roof(builder: MB, p: Vector3, size: Vector3, rot: float, tint: Color, wall := Color.TRANSPARENT) -> void:
	var peaked := style == RegionalArt.Style.HIGHLAND
	var eaves := 0.52 if peaked else 1.18
	var shape := Vector3(size.x + eaves, size.x * (0.67 if peaked else 0.32), size.z + eaves)
	var gable := builder.surface(RegionalArt.material(RegionalArt.WALL_SURFACES[style])) if wall.a > 0.0 else null
	builder.surface(RegionalArt.material(RegionalArt.ROOF_SURFACES[style]), 2.4).roof(p, shape, tint, rot, gable, wall)

func _trim(p: Vector3, s: Vector3, rot: float) -> void:
	var bs := Basis(Vector3.UP, rot)
	var turn := Vector3(0, rot, 0)
	var trim: Color = RegionalArt.TRIM[style]
	if style == RegionalArt.Style.LOWLAND:
		var beams := _b.surface(RegionalArt.material(RegionalArt.Surface.TIMBER), 1.9)
		for side in [-1, 1]:
			beams.box(p + bs * Vector3(0, s.y - 0.29, side * s.z * 0.5), Vector3(s.x + 0.10, 0.33, 0.18), trim, turn)
			for x in [-1, 1]:
				beams.box(p + bs * Vector3(x * s.x * 0.37, s.y * 0.52, side * (s.z * 0.5 + 0.02)), Vector3(0.17, s.y * 0.92, 0.16), trim, turn + Vector3(0, 0, side * x * 0.24))
	else:
		var stone := _b.surface(RegionalArt.material(RegionalArt.Surface.STONE))
		for x in [-1, 1]:
			for z in [-1, 1]:
				stone.box(p + bs * Vector3(x * s.x * 0.48, 0.57, z * s.z * 0.48), Vector3(0.48, 1.2, 0.48), trim, turn)

func _house(p: Vector3, s: Vector3, rot: float, wall: Color, roofc: Color) -> void:
	var bs := Basis(Vector3.UP, rot)
	var turn := Vector3(0, rot, 0)
	_wall().box(p + Vector3(0, s.y / 2 - 0.4, 0), Vector3(s.x, s.y + 0.8, s.z), wall, turn)
	_roof(_b, p + Vector3.UP * s.y, s, rot, roofc, wall)
	_trim(p, s, rot)
	if style == RegionalArt.Style.HIGHLAND:
		var chimney := _b.surface(RegionalArt.material(RegionalArt.Surface.STONE))
		chimney.box(p + bs * Vector3(s.x * 0.28, s.y + s.x * 0.30, -s.z * 0.26), Vector3(0.68, s.x * 0.31, 0.68), wall.darkened(0.2), turn)
	_b.surface(RegionalArt.material(RegionalArt.Surface.TIMBER)).box(p + bs * Vector3(0, 1.05, s.z / 2 + 0.04), Vector3(1.1, 2.1, 0.12), Models.WOOD, turn)
	for sx in [-1, 1]:
		var width := 0.43 if style == RegionalArt.Style.HIGHLAND else 0.82
		var window := Vector3(sx * s.x * 0.27, s.y * 0.62, s.z / 2 + 0.04)
		_b.box(p + bs * window, Vector3(width + 0.15, 0.94, 0.12), RegionalArt.TRIM[style], turn)
		_b.box(p + bs * (window + Vector3(0, 0, 0.07)), Vector3(width, 0.76, 0.02), Color("#585044"), turn)
		_b.box(p + bs * (window + Vector3(0, -0.43, 0.05)), Vector3(width + 0.24, 0.09, 0.22), RegionalArt.TRIM[style], turn)
	_obs(p, s.x / 2 + 0.15, s.z / 2 + 0.15, rot, s.y + s.x * 0.3)
	homes.append(_org + p + bs * Vector3(0, 0, s.z / 2 + 1.0))

## The citadel: a landmark you can find your way by from anywhere in the city.
func _keep(p: Vector3, rot: float, wall: Color, col: Color) -> void:
	var bs := Basis(Vector3.UP, rot)
	var turn := Vector3(0, rot, 0)
	_b.box(p + Vector3(0, 7.0, 0), Vector3(15, 15, 15), wall, turn)
	for i in 5: _b.box(p + bs * Vector3((i - 2) * 3.0, 15.0, 7.2), Vector3(1.5, 1.2, 0.7), wall, turn).box(p + bs * Vector3((i - 2) * 3.0, 15.0, -7.2), Vector3(1.5, 1.2, 0.7), wall, turn)
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			var q := p + bs * Vector3(sx * 7.6, 0, sz * 7.6)
			_b.cyl(q + Vector3(0, -0.5, 0), 2.5, 2.2, 19.5, wall.darkened(0.06), 8).cyl(q + Vector3(0, 19.0, 0), 2.9, 0.0, 4.6, col.darkened(0.25), 8)
			_obs(q, 2.2, 2.2, rot, 19.0)
	_b.box(p + bs * Vector3(0, 1.9, 7.55), Vector3(3.2, 4.4, 0.2), Models.WOOD, turn)
	for sx in [-1, 1]: _b.box(p + bs * Vector3(sx * 3.7, 8.0, 7.6), Vector3(1.8, 6.5, 0.1), col, turn)
	_obs(p, 7.6, 7.6, rot, 15.0)

## Farmland and a fishing pond on the levelled ground outside the houses.
func _outskirts(size: int, rad: float, r: RandomNumberGenerator) -> void:
	var fits := func(c: Vector2, reach: float) -> bool:
		for i in 9:
			var q: Vector2 = t.pos + c + (Vector2.ZERO if i == 0 else Vector2.from_angle(i * TAU / 8.0) * reach)
			var h: float = f.land.ground(q.x, q.y)
			if h < 0.6 or absf(h - _org.y) > 2.2 or f.land.has_road(q.x, q.y) or not f.land.river_at(q).is_empty(): return false
		return true
	var turn := r.randf() * TAU
	var lanes := 9 if size == 0 else 13 if size == 1 else 20
	for i in lanes:
		var pond: bool = ponds.size() < (2 if size == 2 else 1) and i % 4 == 1
		if not pond and fields.size() >= [3, 4, 6][size]: continue
		var dir := Vector2.from_angle(turn + i * TAU / lanes)
		var c := dir * (rad + 11.5)
		if not fits.call(c, 7.5): continue
		var across := dir.orthogonal()
		var y := func(q: Vector2) -> Vector3: return Vector3(q.x, f.land.ground(t.pos.x + q.x, t.pos.y + q.y) - _org.y, q.y)
		var rot := atan2(dir.x, dir.y)
		if pond:
			var top: float = maxf(y.call(c).y, maxf(y.call(c + dir * 4.0).y, y.call(c - dir * 4.0).y)) + 0.07
			_b.cyl(Vector3(c.x, top - 0.5, c.y), 6.0, 6.0, 0.5, Color(0.17, 0.36, 0.45), 18)
			for k in 18:
				var q := c + Vector2.from_angle(k * TAU / 18.0) * 6.1
				_b.ball(y.call(q), 0.55 + 0.2 * (k % 3), Color(0.5, 0.49, 0.45), 0.6, 5)
			var spots := []
			for k in 3: spots.append(_org + y.call(c + Vector2.from_angle(turn + i * TAU / lanes + PI + (k - 1) * 0.8) * 7.0))
			_b.box(Vector3(c.x, top + 0.05, c.y) + Vector3(-dir.x, 0, -dir.y) * 4.2, Vector3(1.6, 0.14, 4.6), Models.WOOD.lightened(0.1), Vector3(0, rot, 0))
			ponds.append({"c": _org + y.call(c), "spots": spots})
			continue
		var crop: Color = [Color(0.78, 0.66, 0.28), Color(0.38, 0.55, 0.24), Color(0.6, 0.62, 0.26)][r.randi() % 3]
		var spots := []
		for row in 7:
			for k in 5:
				var q := c + dir * ((row - 3) * 1.55) + across * ((k - 2) * 3.2)
				var at_: Vector3 = y.call(q)
				_b.box(at_ + Vector3(0, 0.04, 0), Vector3(3.25, 0.22, 1.5), Color(0.33, 0.23, 0.15).lightened(0.05 * (row % 2)), Vector3(0, rot, 0))
				for e in 3: _b.box(at_ + Vector3(across.x, 0, across.y) * (e - 1) * 1.05 + Vector3(0, 0.38, 0), Vector3(0.75, 0.55 + 0.12 * ((row + k + e) % 3), 0.3), crop.darkened(0.07 * ((k + e) % 3)), Vector3(0, rot, 0))
				if row in [1, 3, 5] and k in [0, 2, 4]: spots.append(_org + at_ + Vector3(dir.x, 0, dir.y) * 0.78)
		fields.append({"c": _org + y.call(c), "spots": spots})

func paved(p: Vector2) -> bool: # nothing wild grows on worked land
	for q in fields + ponds: if Vector2(q.c.x, q.c.z).distance_squared_to(p) < 100.0: return true
	return false

func closest_gate_to(p: Vector2) -> Vector3:
	return gates.reduce(func(a: Vector3, b: Vector3): return b if f.flat(b).distance_squared_to(p) < f.flat(a).distance_squared_to(p) else a)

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
	if size == 2 and t.has("r"): # the market ward can be held as well
		for g in 4:
			var gd := Vector2.from_angle(g * PI / 2 + t.id)
			for sx in [-1, 1]: put.call("cover", gd * (rad * 0.52 - 5.0) + gd.orthogonal() * 7.0 * sx, gd)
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
	var walls := _wall()
	var put := func(c: Vector3, size_: Vector3, col: Color, solid := true, structural := false) -> void:
		(walls if structural else _b).box(p + bs * c, size_, col, turn)
		if solid: _obs(p + bs * c, size_.x / 2, size_.z / 2, rot, c.y + size_.y / 2)
	put.call(Vector3(0, h / 2 - 0.3, -hz), Vector3(s.x + 0.5, h + 0.6, 0.5), wall, true, true)
	for sx in [-1, 1]:
		put.call(Vector3(sx * hx, h / 2 - 0.3, 0), Vector3(0.5, h + 0.6, s.z), wall, true, true)
		put.call(Vector3(sx * (door + seg / 2), h / 2 - 0.3, hz), Vector3(seg, h + 0.6, 0.5), wall, true, true)
		put.call(Vector3(sx * (door + 0.08), 1.2, hz + 0.05), Vector3(0.18, 2.5, 0.62), Models.WOOD, false)
		put.call(Vector3(sx * hx * 0.66, 1.75, hz + 0.24), Vector3(0.9, 0.9, 0.08), Color(0.95, 0.8, 0.45), false)
		for sz in [-1, 1]: put.call(Vector3(sx * hx, h / 2, sz * hz), Vector3(0.6, h, 0.6), Models.WOOD, false)
	walls.box(p + bs * Vector3(0, (h + 2.4) / 2, hz), Vector3(door * 2, h - 2.4, 0.5), wall, turn)
	_trim(p, s + Vector3(0.55, 0, 0.55), rot)
	_b.surface(RegionalArt.material(RegionalArt.Surface.TIMBER)).box(p + Vector3(0, 0.03, 0), Vector3(s.x, 0.1, s.z), Color(0.48, 0.34, 0.23), turn)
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
	_roof(top, p + Vector3.UP * h, s + Vector3(0.5, 0, 0.5), rot, roofc, wall)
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
			_house(p, Vector3(9, 4, 6), rot, stone, RegionalArt.ROOFS[style].lerp(col, 0.12))
			_b.cyl(p + Basis(Vector3.UP, rot) * Vector3(3, 2, -1), 0.8, 0.6, 7, stone.darkened(0.3), 6)
		2:
			_house(p, Vector3(11, 4.4, 6), rot, stone.darkened(0.1), RegionalArt.ROOFS[style].lerp(col, 0.12))
			for sx in [-1, 1]:
				var q := p + Basis(Vector3.UP, rot) * Vector3(sx * 5.8, 0, 3.4)
				_b.cyl(q, 0.08, 0.08, 6, Models.WOOD, 5).box(q + Vector3(0, 5, 0), Vector3(0.9, 1.6, 0.06), col, Vector3(0, rot, 0))

func _walls(size: int, rad: float, col: Color) -> void:
	wall_r = rad
	var n := (28 if size == 1 else 36) if not t.has("r") else 4 * roundi(TAU * rad / 42.4)
	var h := 3.4 if size == 1 else 6.5
	var c := Color(0.45, 0.33, 0.22) if size == 1 else Color(0.62, 0.61, 0.6)
	var stony := size == 2 or style == RegionalArt.Style.HIGHLAND
	if stony: c = Color("#929181")
	var facing := _b.surface(RegionalArt.material(RegionalArt.Surface.STONE if stony else RegionalArt.Surface.TIMBER))
	var seg := TAU * rad / n
	for i in n:
		var a = i * TAU / n + t.id
		var p := Vector3(cos(a), 0, sin(a)) * rad
		var rot = -a + PI / 2
		if i % (n / 4) == 0:
			gates.append(_org + p)
			for sx in [-1, 1]:
				var q := p + Basis(Vector3.UP, rot) * Vector3(sx * (seg * 0.5 + 0.6), 0, 0)
				_b.cyl(q + Vector3(0, -0.5, 0), 1.5, 1.3, h + 3.0, c, 6).cyl(q + Vector3(0, h + 2.5, 0), 1.8, 0.0, 2.0, RegionalArt.ROOFS[style], 6)
				_b.box(q + Vector3(0, h + 1.5, 0), Vector3(0.65, 1.0, 2.75), col, Vector3(0, rot, 0))
				f.add_obstacle([_org.x + q.x, _org.z + q.z, 1.2, 1.2, 1.0, 0.0, h, t.id])
			facing.box(p + Vector3(0, h + 0.7, 0), Vector3(seg, 1.2, 1.4), c, Vector3(0, rot, 0))
			continue
		facing.box(p + Vector3(0, h / 2 - 0.5, 0), Vector3(seg + 0.4, h + 1.0, 1.1 if size == 2 else 0.5), c.darkened(0.05 * (i % 2)), Vector3(0, rot, 0))
		if size == 2:
			for q in 3: _b.box(p + Basis(Vector3.UP, rot) * Vector3((q - 1) * seg / 3, h + 0.35, 0), Vector3(seg / 6, 0.7, 1.1), c, Vector3(0, rot, 0))
		_obs(p, seg / 2 + 0.2, 0.6, rot, h)

# ---------------------------------------------------------------- the people
const HOURS := {"merchant": [8, 19], "trainer": [7, 18], "hall": [7, 18]}
const BEDTIME := 21.5
static var _tools := {}

static func closed(kind: String, hour: float) -> String: # "" while someone is there to serve you
	if not HOURS.has(kind): return ""
	var h := fmod(hour, 24.0)
	return "" if h >= HOURS[kind][0] and h < HOURS[kind][1] else "Closed until %02d:00" % HOURS[kind][0]

## Everyone has a doorstep, a day's work and an evening. In a fight they run for their own door.
func update_people(dist: float) -> void:
	var near_: float = World.radius(t) + 115.0
	if people and dist > near_ + 40.0: clear_people()
	elif not people and dist < near_: _populate()
	elif people: _daily_round(false)

func _populate() -> void:
	clear_people()
	people = true
	var r := RandomNumberGenerator.new()
	r.seed = hash([G.world.s.seed, t.id, "folk"])
	var seats := []
	var door := func(near_to: Vector3) -> Vector3: # people live close to their work
		var best := _org
		var bd := INF
		for i in 7:
			if homes.is_empty(): break
			var q: Vector3 = homes[r.randi() % homes.size()]
			if q.distance_squared_to(near_to) < bd:
				bd = q.distance_squared_to(near_to)
				best = q
		return best
	var add := func(role: String, work: Vector3, from: float, to: float, col: Color, face := Vector3.ZERO) -> Dictionary:
		var p := {"role": role, "home": door.call(work), "work": work, "eve": _square(r), "from": from, "to": to, "off": 0.0 if HOURS.has(role) or role == "tavern" else r.randf_range(-0.7, 0.7), "col": col, "face": face, "actor": null, "late": 0.0, "spots": []}
		_folk.append(p)
		return p
	for s in services:
		if s.kind == "site": continue
		var h: Array = HOURS.get(s.kind, [0, 24])
		add.call(s.kind, s.get("stand", s.pos), h[0] - 0.9, h[1] + 0.0, DB.COLORS[t.theme] if s.kind != "trainer" else DB.COLORS[t.trainer.skill], s.face)
		seats += s.get("guests", [])
	var cloth := func() -> Color: return Color.from_hsv(r.randf(), 0.35, r.randf_range(0.42, 0.6))
	for q in fields:
		for i in 2:
			var p: Dictionary = add.call("farmer", q.spots[r.randi() % q.spots.size()], 6.2, 17.5, Color(0.55, 0.45, 0.28).lerp(cloth.call(), 0.4))
			p.spots = q.spots
	for q in ponds:
		for i in 2: add.call("fisher", q.spots[i], 5.8, 16.5, Color(0.3, 0.42, 0.5).lerp(cloth.call(), 0.3), (q.spots[i] - q.c).normalized())
	for i in [4, 8, 16][t.type]: add.call("town", _square(r), 7.5, 18.0, cloth.call())
	var evening := _folk.filter(func(p): return p.role in ["farmer", "fisher", "town"])
	for i in mini(seats.size(), evening.size()): evening[i].eve = seats[i]
	_daily_round(true)

func _square(r: RandomNumberGenerator) -> Vector3: return _org + Vector3(r.randf_range(-1, 1), 0, r.randf_range(-1, 1)) * (11.0 + t.type * 4.0)

## Where someone ought to be now, or their own doorstep if they should be indoors.
func _whereabouts(p: Dictionary) -> Vector3:
	if t.battle >= 0:
		if not p.has("shelter"): # any open door will do
			p["shelter"] = p.home
			if is_instance_valid(p.actor):
				for q in homes:
					if q.distance_squared_to(p.actor.position) < p.shelter.distance_squared_to(p.actor.position): p.shelter = q
		return p.shelter
	p.erase("shelter")
	if p.role == "tavern": return p.work
	var h: float = fmod(G.world.s.hour, 24.0) + p.off
	if h < p.from or h >= BEDTIME: return p.home
	if h >= p.to: return p.eve
	if p.role in ["farmer", "fisher"] and not G.world.besiegers(t.id).is_empty(): return p.eve # the gates are shut
	return p.work

func _daily_round(arriving: bool) -> void:
	var fight: bool = t.battle >= 0
	var hurry := 5.8 if fight else 2.5
	for p in _folk:
		var a: Actor = p.actor if is_instance_valid(p.actor) else null
		var to := _whereabouts(p)
		if fight or to == p.home:
			if a == null: continue
			p.late += 0.4
			if Vector2(a.position.x - to.x, a.position.z - to.z).length() < 1.7 or f.in_room(a.position) and fight or p.late > (26.0 if fight else 90.0):
				f.remove(a)
				p.actor = null
				continue
		else:
			p.late = 0.0
			if a == null:
				a = f.spawn("militia", -1, to if arriving else p.home)
				_dress(a, p.col)
				a.slot = 1
				p.actor = a
				_hand_tool(a, p.role)
		a.stride = hurry
		a.post = to
		var there := Vector2(a.position.x - to.x, a.position.z - to.z).length() < 1.0
		if not there or fight: continue
		if p.role == "farmer" and to == p.work:
			if randf() < 0.3: a.swing(0.9)
			if randf() < 0.06: p.work = p.spots.pick_random()
		elif to == p.work and p.face != Vector3.ZERO: a.rotation.y = lerp_angle(a.rotation.y, atan2(p.face.x, p.face.z), 0.5)
		elif p.role == "town" and randf() < 0.07:
			p.work = _org + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * (11.0 + t.type * 4.0)
	_guards = _guards.filter(func(a): return is_instance_valid(a) and not a.dead)
	if fight:
		for a in _guards: f.remove(a) # they join the ranks
		_guards.clear()
	elif _guards.is_empty() and f.live == null: _post_guards()

func _post_guards() -> void:
	var posts: Array = gates if not gates.is_empty() else [_org + Vector3(8, 0, 8)]
	for g in posts:
		for k in 2:
			var a: Actor = f.spawn("spearman", t.owner, g + (g - _org).normalized().cross(Vector3.UP) * (k * 4.0 - 2.0) - (g - _org).normalized() * 3.0)
			a.calm = true
			a.rotation.y = atan2(-(g - _org).x, -(g - _org).z)
			_guards.append(a)

func _hand_tool(a: Actor, role: String) -> void:
	if not role in ["farmer", "fisher"]: return
	if not _tools.has(role):
		var m := MB.new()
		if role == "farmer": m.box(Vector3(0, -0.64, -0.5), Vector3(0.05, 0.05, 1.6), Models.WOOD).box(Vector3(0, -0.78, -1.28), Vector3(0.28, 0.3, 0.06), Models.STEEL)
		else: m.box(Vector3(0, -0.2, -1.3), Vector3(0.035, 0.035, 2.8), Models.WOOD.lightened(0.2), Vector3(0.32, 0, 0)).box(Vector3(0, -0.45, -2.6), Vector3(0.012, 1.4, 0.012), Color.WHITE)
		_tools[role] = m.mesh()
	var mi := MeshInstance3D.new()
	mi.mesh = _tools[role]
	a.model.get_node("arm_r").add_child(mi)

func _dress(a: Actor, col: Color) -> void:
	a.calm = true
	a.model.free()
	a.model = Models.person("civ", col, col.lightened(0.3))
	a.add_child(a.model)

func clear_people() -> void:
	people = false
	for p in _folk: if is_instance_valid(p.actor) and not p.actor.dead: f.remove(p.actor)
	for a in _guards: if is_instance_valid(a) and not a.dead: f.remove(a)
	_folk.clear()
	_guards.clear()
