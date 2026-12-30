class_name Interior extends Dungeon
## A house from the inside. HousePlan says where everything is; this draws it, puts people in it, and says what your hands can do.
const LOW := 3.1
const LOFTY := 4.7
const TALL_KINDS := ["chapel", "temple", "barn", "warehouse", "hall", "keep", "barracks", "exchange"]
const SCREENS := ["wardrobe", "books", "shelves", "vault", "clock", "hearth", "dresser"]
const FRONT := ["nave", "workroom", "counting", "almonry"]     # where the public may be, in working hours
const FOES := {"squatters": ["bandit", "bandit", "bandit_archer"], "gang": ["bandit", "bandit", "t_blade"], "smugglers": ["t_shadow", "bandit"], "bones": ["skeleton", "skeleton", "wraith"]}

var h: Dictionary
var t: Dictionary
var hp: HousePlan
var town: Town
var welcome := ""                # "" (you should not be here), "open", "guest", "empty"
var people: Array = []           # [{a, who, room, asleep, wake, look, t, gone}]
var lights: Array = []           # [{at, reach, on, lamp, room, flame, tall}]
var took := {"gold": 0.0, "worth": 0.0, "goods": [], "n": 0}
var day := true
var _spot_t := 0.0
var _ways := {}
var _style := 0
var _look := {}                  # room colours

func build(field: Node3D, poi: Dictionary) -> void:
	f = field
	q = poi
	h = q.house
	t = f.world.s.setts[h.sid]
	town = f.towns.get(h.sid)
	T = HousePlan.T
	N = HousePlan.N
	indoors = true
	high = LOFTY if h.kind in TALL_KINDS else LOW
	hp = HousePlan.new(h)
	open = hp.walk
	day = World.daylight(f.world.s.hour)
	_style = RegionalArt.style_at(f.land, q.pos)
	astar.region = Rect2i(0, 0, N, N)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()
	for z in N: for x in N: if not hp.fits(Vector2i(x, z)): astar.set_point_solid(Vector2i(x, z))
	entry = HousePlan.between(hp.entry)
	entry_yaw = 0.0
	welcome = "empty" if h.trouble != "" else q.get("welcome", "")
	_people()
	_draw_rooms()
	for x in hp.things: if x.what in SCREENS: for c in HousePlan._cells(x.foot): hp.wall[c.y * N + c.x] = 1 # neither eyes nor the camera go through a wardrobe
	if h.trouble in FOES: _foes()
	elif h.trouble == "hiding": _hiding()
	_spots()

# ---------------------------------------------------------------- where things are
func isle(p: Vector3) -> int: return (1 if p.x > 0.0 else 0) + (2 if p.z > 0.0 else 0)
func room(p: Vector3) -> int: return hp.room_of(HousePlan.cell(p))
func role(p: Vector3) -> String:
	var i := room(p)
	return hp.rooms[i].role if i >= 0 else ""
func solid_at(x: float, z: float) -> bool: return hp.solid(HousePlan.cell(Vector3(x, 0, z)))
func sees(a: Vector3, b: Vector3) -> bool:
	if isle(a) != isle(b): return false
	var n := ceili(a.distance_to(b) / 0.35)
	for i in range(1, n):
		var p := a.lerp(b, float(i) / n)
		if solid_at(p.x, p.z): return false
	return true
func _clear(a: Vector3, b: Vector3) -> bool: # can a body go straight there?
	var n := ceili(a.distance_to(b) / 0.3)
	for i in range(1, n + 1):
		var p := a.lerp(b, float(i) / n)
		for d in [Vector3(0.36, 0, 0.36), Vector3(-0.36, 0, 0.36), Vector3(0.36, 0, -0.36), Vector3(-0.36, 0, -0.36)]: if not hp.open(HousePlan.cell(p + d)): return false
	return true
func _block(p: Vector3) -> Vector2i: # the nearest place where a body fits
	var c := HousePlan.cell(p - Vector3(0.25, 0, 0.25))
	if hp.fits(c): return c
	for r in range(1, 5): for dz in range(-r, r + 1): for dx in range(-r, r + 1): if maxi(absi(dx), absi(dz)) == r and hp.fits(c + Vector2i(dx, dz)): return c + Vector2i(dx, dz)
	return c
func _flight(from: int, to: int) -> Dictionary: # the stairs to take next: every floor hangs on the one below, and the cellar on the street
	var up := {0: 0, 1: 1, 2: 2, 3: -1}
	for s in hp.stairs: if s.floor == from and signi(up[s.to] - up[from]) == signi(up[to] - up[from]): return s
	return {}
func waypoint(a: Vector3, b: Vector3) -> Vector3:
	if isle(a) != isle(b):
		var s := _flight(isle(a), isle(b))
		if s.is_empty(): return a
		b = HousePlan.at(s.land.x, s.land.y)
	if _clear(a, b): return b
	var key := [_block(a), _block(b)]
	if not _ways.has(key):
		if _ways.size() > 600: _ways.clear()
		var path := astar.get_id_path(key[0], key[1])
		var got := HousePlan.between(key[0])
		for i in range(1, path.size()):
			var p := HousePlan.between(path[i])
			if i > 1 and not _clear(HousePlan.between(key[0]), p): break
			got = p
		_ways[key] = got if path.size() > 1 else b
	var way: Vector3 = _ways[key]
	return way if way.distance_to(a) > 0.12 else b

func bright(p: Vector3) -> float: # 0 to 1: how well you can be seen there
	var k := 0.12 if not day or isle(p) == HousePlan.CELLAR else 0.72
	for l in lights: if l.on and isle(l.at) == isle(p):
		var d: float = Vector2(l.at.x - p.x, l.at.z - p.z).length()
		if d < l.reach and sees(l.at, p): k = maxf(k, 1.0 - 0.75 * d / l.reach)
	return k

func trespass(p: Vector3) -> bool: # may you be standing here?
	match welcome:
		"empty": return false
		"guest": return isle(p) != 0
		"open": return isle(p) != 0 or not role(p) in FRONT
	return true

# ---------------------------------------------------------------- drawing
func _colours() -> Dictionary: # by what kind of house it is
	var S := RegionalArt.Surface
	var plaster: Color = RegionalArt.WALLS[_style].lerp(Color("#e8dcc4"), 0.45)
	var o := {"wall": [S.PLASTER, plaster], "floor": [S.TIMBER, Color("#8d6b49")], "ceiling": [S.TIMBER, Color("#5b422e")], "trim": Color("#4c3626"), "panel": 0.16}
	match h.kind:
		"hovel": o.merge({"wall": [S.PLASTER, Color("#a8957a")], "floor": [S.DIRT, Color("#7b6750")]}, true)
		"barn": o.merge({"wall": [S.TIMBER, Color("#86684a")], "floor": [S.DIRT, Color("#8a7450")]}, true)
		"warehouse": o.merge({"wall": [S.TIMBER, Color("#7a5f45")], "floor": [S.TIMBER, Color("#75593d")]}, true)
		"workshop", "guildhall": o.merge({"wall": [S.PLASTER, plaster.darkened(0.14)], "floor": [S.PAVER, Color("#8b8274")]}, true)
		"barracks", "keep": o.merge({"wall": [S.STONE, Color("#9a9386")], "floor": [S.PAVER, Color("#857e72")]}, true)
		"chapel", "temple": o.merge({"wall": [S.STONE, Color("#bdb39c")], "floor": [S.PAVER, Color("#a39883")]}, true)
		"tall", "exchange", "hall": o.merge({"panel": 1.05, "floor": [S.TIMBER, Color("#7c5234")]}, true)
	if h.trouble != "": o.merge({"wall": [o.wall[0], o.wall[1].darkened(0.34)], "floor": [o.floor[0], o.floor[1].darkened(0.25)], "panel": 0.16}, true)
	return o

static func _less(r: Rect2i, holes: Array) -> Array: # a floor with stairwells cut out of it
	var out := [r]
	for hole: Rect2i in holes:
		var next := []
		for a: Rect2i in out:
			var c := a.intersection(hole)
			if c.size.x <= 0 or c.size.y <= 0:
				next.append(a)
				continue
			for b in [Rect2i(a.position, Vector2i(a.size.x, c.position.y - a.position.y)), Rect2i(Vector2i(a.position.x, c.end.y), Vector2i(a.size.x, a.end.y - c.end.y)),
				Rect2i(Vector2i(a.position.x, c.position.y), Vector2i(c.position.x - a.position.x, c.size.y)), Rect2i(Vector2i(c.end.x, c.position.y), Vector2i(a.end.x - c.end.x, c.size.y))]: if b.size.x > 0 and b.size.y > 0: next.append(b)
		out = next
	return out

func _draw_rooms() -> void:
	_look = _colours()
	for i in hp.rooms.size(): _draw_room(i)
	var b := MB.new()
	for g in hp.doorways: # jambs and a lintel, with the wall above
		var top := 2.25
		var along := Vector3.RIGHT if g.across else Vector3.BACK
		var deep := Vector3.BACK if g.across else Vector3.RIGHT
		var wide: float = HousePlan.DOOR * T
		var stuff: MB = b.surface(RegionalArt.material(_look.wall[0], false), 2.0)
		stuff.box(g.pos + Vector3.UP * (top + high) * 0.5, along * wide + deep * T + Vector3.UP * (high - top), _look.wall[1])
		b.box(g.pos + Vector3.UP * (top + 0.04), along * (wide + 0.02) + deep * (T + 0.08) + Vector3.UP * 0.16, _look.trim)
		for s in [-1, 1]: b.box(g.pos + along * s * (wide * 0.5 - 0.04) + Vector3.UP * top * 0.5, along * 0.10 + deep * (T + 0.08) + Vector3.UP * top, _look.trim)
		b.box(g.pos + Vector3.UP * 0.012, along * wide + deep * (T + 0.04) + Vector3.UP * 0.03, _look.trim.lightened(0.1))
	for s in hp.stairs: _draw_stairs(b, s)
	_front_door(b)
	add_child(b.node())

func _draw_room(i: int) -> void:
	var room_: Dictionary = hp.rooms[i]
	var rc: Rect2i = room_.rect
	var cellar: bool = room_.floor == HousePlan.CELLAR
	var S := RegionalArt.Surface
	var r := RandomNumberGenerator.new()
	r.seed = hash([h.seed, i, "looks"])
	var b := MB.new()
	var tone: Color = _look.wall[1]
	if not cellar and _look.wall[0] == S.PLASTER and h.trouble == "" and h.kind != "hovel": tone = tone.lerp([Color("#d9c08a"), Color("#a9b79c"), Color("#c9a08a"), Color("#b3bcc4"), tone][r.randi() % 5], 0.42)
	var walls: MB = b.surface(RegionalArt.material(S.STONE if cellar else _look.wall[0], false), 2.0)
	var paint: Color = Color("#7f786c") if cellar else tone
	var stone_floor: bool = cellar or room_.role in ["kitchen", "stockroom"] and h.kind != "warehouse"
	var ground: MB = b.surface(RegionalArt.material(S.PAVER if stone_floor else _look.floor[0], false), 2.0)
	var holes := []
	for s in hp.stairs: if not s.up and s.floor == room_.floor and rc.intersects(s.foot): holes.append(s.foot)
	for a in _less(rc, holes): ground.box(HousePlan.mid(a) - Vector3.UP * 0.1, Vector3(a.size.x * T, 0.2, a.size.y * T), Color("#8a8071") if stone_floor else _look.floor[1])
	var lid: MB = b.surface(RegionalArt.material(S.STONE if cellar else _look.ceiling[0], false), 2.0)
	var mid := HousePlan.mid(rc)
	lid.box(mid + Vector3.UP * (high + 0.1), Vector3(rc.size.x * T + 0.5, 0.2, rc.size.y * T + 0.5), Color("#5d574e") if cellar else _look.ceiling[1])
	var by_x: bool = rc.size.x <= rc.size.y # beams go the short way
	var long: int = rc.size.y if by_x else rc.size.x
	var n := maxi(roundi(long * T / 1.7), 1)
	for k in n:
		var at := ((k + 0.5) / n - 0.5) * long * T
		b.box(mid + (Vector3(0, 0, at) if by_x else Vector3(at, 0, 0)) + Vector3.UP * (high - 0.11), Vector3(rc.size.x * T, 0.22, 0.20) if by_x else Vector3(0.20, 0.22, rc.size.y * T), _look.trim.darkened(0.1))
	# Walls: this room paints its own half of them.
	var blocked := {} # wall cells behind something tall
	for x in hp.things: if x.room == i and x.what in Furnish.TALL: for c in HousePlan._cells(x.foot.grow(1)): blocked[c] = true
	for s in hp.stairs: if s.floor == room_.floor: for c in HousePlan._cells(s.foot.grow(1)): blocked[c] = true
	var area: Rect2i
	for q in hp.floors: if q.level == room_.floor: area = q.rect
	for side in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		var ns: bool = side.y != 0 # this wall runs along x
		var len_: int = rc.size.x if ns else rc.size.y
		var line: int = {Vector2i.UP: rc.position.y - 1, Vector2i.DOWN: rc.end.y, Vector2i.LEFT: rc.position.x - 1, Vector2i.RIGHT: rc.end.x}[side]
		var out := Vector3(side.x, 0, side.y)
		var along := Vector3.RIGHT if ns else Vector3.BACK
		var cell_at := func(k: int) -> Vector2i: return Vector2i(rc.position.x + k, line) if ns else Vector2i(line, rc.position.y + k)
		var from := 0
		while from < len_:
			if not hp.solid(cell_at.call(from)):
				from += 1
				continue
			var to := from
			while to < len_ and hp.solid(cell_at.call(to)): to += 1
			var a := HousePlan.at(cell_at.call(from).x, cell_at.call(from).y)
			var z := HousePlan.at(cell_at.call(to - 1).x, cell_at.call(to - 1).y)
			var c := (a + z) * 0.5 - out * T * 0.25 # the half on our side
			var wide := (to - from) * T
			walls.box(c + Vector3.UP * high * 0.5, along * wide + out.abs() * T * 0.5 + Vector3.UP * high, paint)
			var face := c - out * T * 0.25
			if not cellar:
				b.box(face + Vector3.UP * _look.panel * 0.5, along * wide + out.abs() * 0.05 + Vector3.UP * _look.panel, _look.trim.lightened(0.08))
				if _look.panel > 0.5:
					b.box(face + Vector3.UP * (_look.panel + 0.02), along * wide + out.abs() * 0.09 + Vector3.UP * 0.05, _look.trim.lightened(0.16))
					for k in int(wide / 0.8): b.box(face + along * (((k + 0.5) / int(wide / 0.8) - 0.5) * wide) + Vector3.UP * _look.panel * 0.52, along * 0.58 + out.abs() * 0.075 + Vector3.UP * _look.panel * 0.62, _look.trim.lightened(0.02))
				elif _look.wall[0] == S.PLASTER: # a timber frame shows through
					for k in maxi(int(wide / 2.2), 1) + 1: b.box(face + along * ((float(k) / maxi(int(wide / 2.2), 1) - 0.5) * (wide - 0.14)) + Vector3.UP * high * 0.5, along * 0.14 + out.abs() * 0.06 + Vector3.UP * high, _look.trim)
			# Windows where the street, the yard or the sky is, and otherwise something to look at.
			var outside: bool = not cellar and not area.grow(-1).has_point(cell_at.call(from) - side)
			var k := from + 2
			while k + 3 <= to - 1:
				var free := true
				for j in range(-1, 4): if blocked.has(cell_at.call(k + j)) or absi(cell_at.call(k + j).x - hp.entry.x) < 4 and side == Vector2i.DOWN and room_.floor == 0 and i == 0: free = false
				if free and outside:
					_window(b, (HousePlan.at(cell_at.call(k).x, cell_at.call(k).y) + HousePlan.at(cell_at.call(k + 2).x, cell_at.call(k + 2).y)) * 0.5 - out * T * 0.5, -out, along, i, r)
					k += 7
				elif free and not cellar and r.randf() < 0.45 and h.kind in ["home", "tall", "shop", "hall", "exchange"]:
					_picture(b, (HousePlan.at(cell_at.call(k).x, cell_at.call(k).y) + HousePlan.at(cell_at.call(k + 1).x, cell_at.call(k + 1).y)) * 0.5 - out * (T * 0.5 + 0.03), out, along, r)
					k += 5
				else: k += 1
			from = to
	# Furniture, and whatever gives light.
	var kept: Color = f.world.nation(t.owner).color
	for x in hp.things: if x.room == i:
		var yaw: float = x.yaw
		var lit := Furnish.draw(x.what, b, x.pos, yaw, x.hx * 2.0, x.hz * 2.0, r, {"map": x.act == "map", "cloth": kept, "guards": h.kind in ["barracks", "keep"], "slept": people.any(func(p): return p.asleep and p.get("bed", {}) == x)})
		if lit.has("fire"): _light(lit.fire, 7.5, 1.5, Color(1.0, 0.60, 0.30), i, true, not lit.has("small"), h.trouble == "" or room_.role == "den")
		elif lit.has("lamp"): _light(lit.lamp, 6.0, 1.15, Color(1.0, 0.78, 0.48), i, false, false, _lit(i) or lit.has("holy"))
	if room_.role in ["hall", "bedroom", "parlour", "study", "office"] and h.trouble == "" and h.kind != "hovel" and minf(rc.size.x, rc.size.y) > 7: Wares.rug(b, mid + Vector3.UP * 0.02, 0.0 if rc.size.x > rc.size.y else PI / 2, minf(maxi(rc.size.x, rc.size.y) * T * 0.55, 3.4), minf(mini(rc.size.x, rc.size.y) * T * 0.5, 2.1), Wares.DYES[r.randi() % 5].darkened(0.1), Furnish.BRASS)
	if h.trouble != "" or cellar:
		for k in 3: Deeps.web(b, HousePlan.at(rc.position.x if k % 2 == 0 else rc.end.x - 1, rc.position.y if k < 2 else rc.end.y - 1) + Vector3(-0.24 if k % 2 == 0 else 0.24, high - 0.2, -0.24 if k < 2 else 0.24), Vector3.RIGHT if k % 2 == 0 else Vector3.LEFT, Vector3.BACK if k < 2 else Vector3.FORWARD, r)
		if h.trouble == "bones": Deeps.bones(b, hp.somewhere(i, r), r, 7)
		if h.trouble != "": Deeps.rubble(walls, hp.somewhere(i, r), paint, r, 5)
	add_child(b.node())

func _lit(i: int) -> bool: # does anybody need a candle here?
	if h.trouble != "": return hp.rooms[i].role == "den"
	if day: return false
	return people.any(func(p): return not p.asleep and p.room == i) or welcome == "open"

func _light(at: Vector3, reach: float, strong: float, col: Color, i: int, flame: bool, tall: bool, on: bool) -> void:
	var l := {"at": at, "reach": reach, "on": on, "room": i, "fire": flame, "strong": strong, "nodes": []}
	lamp(at + Vector3.UP * (0.5 if flame else 0.25), col, reach, strong if on else 0.0, on)
	l["lamp"] = _lamps[-1]
	if flame and on:
		var had := get_child_count()
		f.ambience.flame(self, at, 0.75 if tall else 0.3, false)
		for k in range(had, get_child_count()): l.nodes.append(get_child(k))
	lights.append(l)
func switch(l: Dictionary, on: bool) -> void:
	l.on = on
	l.lamp[1] = l.strong if on else 0.0
	l.lamp[2] = on
	l.lamp[0].light_energy = l.lamp[1]
	for n in l.nodes: if is_instance_valid(n): n.visible = on

func _window(b: MB, p: Vector3, inward: Vector3, along: Vector3, i: int, r: RandomNumberGenerator) -> void:
	var y := 1.55 if high < 4.0 else 2.3
	var tall := 1.15 if high < 4.0 else 1.9
	var wide := 1.1
	if h.kind == "hovel": wide = 0.7
	var hour := fmod(f.world.s.hour, 24.0)
	var warm := clampf(1.0 - absf(hour - 18.5) / 2.2, 0.0, 1.0) + clampf(1.0 - absf(hour - 6.8) / 1.8, 0.0, 1.0)
	var sky := Color(0.80, 0.90, 1.0).lerp(Color(1.0, 0.72, 0.42), warm) if day else Color(0.11, 0.14, 0.22)
	if h.trouble == "bones": sky = Color(0.05, 0.05, 0.06)
	b.surface(Deeps.glowing(sky, 0.85 if day else 0.5)).box(p + inward * 0.02 + Vector3.UP * y, along * wide + inward.abs() * 0.02 + Vector3.UP * tall, Color.WHITE)
	var frame: Color = _look.trim
	for s in [-1, 0, 1]: b.box(p + inward * 0.05 + along * s * wide * 0.5 + Vector3.UP * y, along * (0.11 if s != 0 else 0.05) + inward.abs() * 0.09 + Vector3.UP * (tall + 0.1), frame)
	for s in [-1, 0, 1]: b.box(p + inward * 0.05 + Vector3.UP * (y + s * tall * 0.5), along * (wide + 0.12) + inward.abs() * 0.09 + Vector3.UP * (0.11 if s != 0 else 0.05), frame)
	b.box(p + inward * 0.11 + Vector3.UP * (y - tall * 0.5 - 0.06), along * (wide + 0.3) + inward.abs() * 0.24 + Vector3.UP * 0.06, frame.lightened(0.12))
	if h.trouble != "": for k in 3: b.box(p + inward * 0.12 + Vector3.UP * (y + (k - 1) * 0.36), along * (wide + 0.4) + inward.abs() * 0.04 + Vector3.UP * 0.2, _look.trim.lightened(0.18), Vector3(0, 0, 0) if absf(along.x) < 0.5 else Vector3(0, 0, r.randf_range(-0.12, 0.12)))
	elif h.kind in ["home", "tall", "shop"]:
		var cloth: Color = Wares.DYES[(h.seed + i) % 5].lightened(0.1)
		for s in [-1, 1]: for k in 3: b.cyl(p + inward * 0.14 + along * s * (wide * 0.5 + 0.02 + k * 0.09) + Vector3.UP * (y - tall * 0.5 - 0.15), 0.075, 0.055, tall + 0.42, cloth.darkened(0.08 * (k % 2)), 6)
		b.box(p + inward * 0.15 + Vector3.UP * (y + tall * 0.5 + 0.27), along * (wide + 0.8) + inward.abs() * 0.04 + Vector3.UP * 0.04, frame.darkened(0.2))
	elif h.kind != "hovel" and r.randf() < 0.5: Wares.pot(b, p + inward * 0.13 + along * 0.25 + Vector3.UP * (y - tall * 0.5 - 0.03), Color(0.62, 0.36, 0.24))
	if h.trouble != "": return
	if day:
		_ray(p + inward * 0.06 + Vector3.UP * y, inward, along, wide, tall, sky)
		lamp(p + inward * 0.9 + Vector3.UP * (y + 0.1), sky, 6.5, 0.85 - 0.45 * minf(warm, 1.0), false)
	else: lamp(p + inward * 0.7 + Vector3.UP * y, Color(0.42, 0.55, 0.95), 4.5, 0.45, false)

func _ray(at: Vector3, inward: Vector3, along: Vector3, wide: float, tall: float, col: Color) -> void: # daylight lying across the room
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fall := inward * 1.9 - Vector3.UP * (at.y - tall * 0.5)
	for s in [-1.0, -0.33, 0.33, 1.0]:
		var a: Vector3 = at + along * s * wide * 0.46
		var c := [a + Vector3.UP * tall * 0.46, a - Vector3.UP * tall * 0.46]
		for k in [[c[0], 0.06], [c[1], 0.06], [c[0] + fall, 0.0], [c[1], 0.06], [c[1] + fall * 0.98, 0.0], [c[0] + fall, 0.0]]:
			st.set_normal(along)
			st.set_color(Color(col.r, col.g, col.b, k[1]))
			st.add_vertex(k[0])
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = _dust()
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
static var _dust_mat: StandardMaterial3D
static func _dust() -> StandardMaterial3D:
	if _dust_mat == null:
		_dust_mat = StandardMaterial3D.new()
		_dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_dust_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_dust_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_dust_mat.vertex_color_use_as_albedo = true
	return _dust_mat

func _picture(b: MB, p: Vector3, out: Vector3, along: Vector3, r: RandomNumberGenerator) -> void:
	var size := Vector2(r.randf_range(0.45, 0.85), r.randf_range(0.5, 0.75))
	var y := 1.75
	var flat := func(at: Vector3, w: float, tall: float, thick: float, col: Color) -> void: b.box(at, along * w + out.abs() * thick + Vector3.UP * tall, col)
	flat.call(p + Vector3.UP * y, size.x, size.y, 0.05, Furnish.BRASS.darkened(0.25))
	var front := p - out * 0.03
	var sky := [Color(0.52, 0.62, 0.68), Color(0.72, 0.55, 0.38), Color(0.24, 0.22, 0.24)][r.randi() % 3] as Color
	flat.call(front + Vector3.UP * y, size.x - 0.1, size.y - 0.1, 0.01, sky)
	if sky.v < 0.4: # somebody's grandmother
		b.ball(front - out * 0.004 + Vector3.UP * (y + 0.07), 0.085, Color(0.80, 0.64, 0.50), 1.1, 8)
		flat.call(front - out * 0.006 + Vector3.UP * (y - 0.12), 0.26, 0.2, 0.02, Wares.DYES[r.randi() % 5].darkened(0.2))
	else:
		flat.call(front - out * 0.006 + Vector3.UP * (y - size.y * 0.24), size.x - 0.1, size.y * 0.34, 0.01, Color(0.30, 0.38, 0.22))
		for k in 3: flat.call(front - out * 0.01 + along * r.randf_range(-0.14, 0.14) + Vector3.UP * (y - size.y * 0.06), r.randf_range(0.05, 0.14), r.randf_range(0.08, 0.2), 0.01, Color(0.22, 0.28, 0.19).lerp(Color(0.62, 0.46, 0.34), r.randf()))

func _draw_stairs(b: MB, s: Dictionary) -> void:
	var c := HousePlan.mid(s.foot)
	var dir := Vector3(s.dir.x, 0, s.dir.y) # towards its foot
	var side := dir.cross(Vector3.UP)
	var stone: bool = s.to == HousePlan.CELLAR or s.floor == HousePlan.CELLAR
	var m: MB = b.surface(RegionalArt.material(RegionalArt.Surface.STONE if stone else RegionalArt.Surface.TIMBER, false), 1.5)
	var col := Color("#8b8377") if stone else Color("#80603f")
	var n := 10
	var wide := 2 * T - 0.06
	var deep := 5 * T
	for k in n:
		var out := dir * (deep * 0.5 - (k + 0.5) * deep / n)
		var y := (k + 1) * high / n if s.up else -(k + 1) * high / n
		if s.up: m.box(c + out + Vector3.UP * y * 0.5, side.abs() * wide + dir.abs() * deep / n + Vector3.UP * y, col.darkened(0.03 * (k % 2)))
		else: m.box(c + out + Vector3.UP * (y - 0.1), side.abs() * wide + dir.abs() * deep / n + Vector3.UP * 0.2, col.darkened(0.06 * k))
	if s.up:
		b.box(c - dir * deep * 0.24 + Vector3.UP * (high - 0.02), side.abs() * wide + dir.abs() * deep * 0.5 + Vector3.UP * 0.26, Color(0.03, 0.03, 0.04))
	else: # the well: four dark walls
		for q in [[side * (wide * 0.5 + 0.02), side.abs() * 0.04 + dir.abs() * deep], [-side * (wide * 0.5 + 0.02), side.abs() * 0.04 + dir.abs() * deep], [-dir * (deep * 0.5), side.abs() * wide + dir.abs() * 0.04]]: b.box(c + q[0] - Vector3.UP * high * 0.5, q[1] + Vector3.UP * high, Color(0.16, 0.14, 0.13))
		b.box(c - Vector3.UP * high, side.abs() * wide + dir.abs() * deep + Vector3.UP * 0.05, Color(0.02, 0.02, 0.02))
	for sx in [-1, 1]: # a rail on the open side
		var beside: Vector3 = c + side * sx * (wide * 0.5 + 0.1)
		if solid_at((c + side * sx * 0.8).x, (c + side * sx * 0.8).z): continue
		var a: Vector3 = beside + dir * deep * 0.5
		var z: Vector3 = beside - dir * deep * 0.5
		var lift := high * (0.9 if s.up else 0.0)
		Flora.limb(b, a + Vector3.UP * 0.95, z + Vector3.UP * (0.95 + lift), 0.045, 0.045, _look.trim, 6)
		for k in 7: Flora.limb(b, a.lerp(z, k / 6.0) + Vector3.UP * (lift * k / 6.0), a.lerp(z, k / 6.0) + Vector3.UP * (0.95 + lift * k / 6.0), 0.024, 0.024, _look.trim.lightened(0.1), 5)
		b.box(a + Vector3.UP * 0.55, Vector3(0.14, 1.1, 0.14), _look.trim)

func _front_door(b: MB) -> void:
	var rc: Rect2i = hp.rooms[0].rect
	for q in hp.rooms: if q.rect.has_point(hp.entry): rc = q.rect
	var p := Vector3(entry.x, 0, HousePlan.at(0, rc.end.y).z - T * 0.5)
	var wood: Color = Wares.DYES[h.seed % 5].lerp(Color("#5a4029"), 0.62) if h.kind != "hovel" else Color("#6e5539")
	var wide := 1.15 if high < 4.0 else 1.7
	var tall := 2.15 if high < 4.0 else 2.7
	for k in 5: b.box(p + Vector3((k - 2) * wide / 5.0, tall * 0.5, -0.05), Vector3(wide / 5.0 - 0.015, tall, 0.08), wood.darkened(0.05 * (k % 2)))
	for y in [0.35, tall - 0.4]: b.box(p + Vector3(0, y, -0.10), Vector3(wide * 0.94, 0.09, 0.03), Furnish.IRON)
	for s in [-1, 1]: b.box(p + Vector3(s * (wide * 0.5 + 0.08), tall * 0.5, -0.06), Vector3(0.16, tall + 0.1, 0.16), _look.trim)
	b.box(p + Vector3(0, tall + 0.09, -0.06), Vector3(wide + 0.34, 0.18, 0.18), _look.trim)
	b.ball(p + Vector3(wide * 0.36, 1.05, -0.13), 0.05, Furnish.BRASS, 1.0, 7)
	b.box(p + Vector3(wide * 0.36, 1.05, -0.095), Vector3(0.12, 0.24, 0.02), Furnish.IRON)
	Wares.rug(b, p + Vector3(0, 0.02, -0.75), 0.0, 1.1, 0.7, Color("#7a6447"), Color("#5a4a34"))

# ---------------------------------------------------------------- who is in
func _people() -> void:
	if h.trouble != "" or t.battle >= 0: return
	var r := RandomNumberGenerator.new()
	r.seed = hash([h.seed, int(f.world.s.hour)])
	var beds := hp.things.filter(func(x): return x.what in ["bed", "bunk", "pallet"])
	var used := {}
	for who in Houses.inside(f.world, t, h):
		if q.get("known", false) and who.pid < 0 and who.guard and h.kind == "hall" and welcome == "guest": continue
		var i := hp.room_named(who.room)
		var rooms := range(hp.rooms.size()).filter(func(k): return hp.rooms[k].role == who.room)
		if not rooms.is_empty(): i = rooms[people.size() % rooms.size()]
		var p := {"who": who, "room": i, "asleep": who.asleep, "wake": 0.0, "look": Vector3.INF, "t": r.randf_range(1.0, 5.0), "gone": false, "notice": 0.0, "bed": {}}
		if who.asleep:
			for x in beds: if used.get(x, 0) < (2 if x.what == "bed" else 1) and (x.room == i or not beds.any(func(y): return y.room == i)):
				p.bed = x
				p.room = x.room
				break
			if p.bed.is_empty(): p.asleep = false # nowhere to lie down: they sit up
			else: used[p.bed] = used.get(p.bed, 0) + 1
		var a := _body(who, hp.somewhere(p.room, r), r)
		p["a"] = a
		people.append(p)
		if p.asleep:
			var bs := Basis(Vector3.UP, p.bed.yaw)
			f.actors.erase(a)
			f.remove_child(a)
			add_child(a)
			a.position = p.bed.pos + bs * Vector3((0.32 * (1 if used[p.bed] == 1 else -1)) if p.bed.what == "bed" else 0.0, {"bed": 0.62, "bunk": 0.52}.get(p.bed.what, 0.26), 0.95)
			a.rotation.y = p.bed.yaw + PI
			a.model.rotation.x = PI / 2
			_cover(p, bs)

func _cover(p: Dictionary, bs: Basis) -> void: # what they lie under
	var b := MB.new()
	var y: float = {"bed": 0.60, "bunk": 0.50}.get(p.bed.what, 0.24)
	var col: Color = Wares.DYES[(h.seed + people.size()) % 5] if h.kind != "barracks" else Color(0.42, 0.40, 0.36)
	var x: float = (p.a.position - p.bed.pos).dot(bs.x)
	var wide := 0.72 if p.bed.what == "bed" else 0.8
	for k in 5: b.box(p.bed.pos + bs * Vector3(x + (k - 2) * wide * 0.2, y + 0.12 + 0.12 * cos((k - 2) * 0.75), 0.28), Vector3(wide * 0.22, 0.14, 1.5), col, Vector3(0, p.bed.yaw, 0) + Vector3(0, 0, -(k - 2) * 0.3))
	b.box(p.bed.pos + bs * Vector3(x, y + 0.20, -0.42), Vector3(wide * 0.95, 0.10, 0.18), Furnish.LINEN, Vector3(0, p.bed.yaw, 0))
	var n := b.node()
	add_child(n)
	p["cover"] = n

func _body(who: Dictionary, at: Vector3, r: RandomNumberGenerator) -> Actor:
	var a: Actor = f.spawn("militia", t.owner if who.guard else -1, at)
	a.calm = true
	a.title = who.name
	a.stride = 1.1
	a.pid = -1 # talked to through our own spots
	if not who.guard and is_instance_valid(town):
		town._dress(a, Wares.DYES[r.randi() % 5], {"smith": "smith", "farmer": "farmer"}.get(who.trade, "shop" if h.kind in ["shop", "store", "workshop"] else "town"), posmod(hash([who.name, t.id]), 997), who.pid)
	a.post = a.position
	return a

func _foes() -> void:
	var list: Array = FOES[h.trouble]
	var r := RandomNumberGenerator.new()
	r.seed = h.seed
	for k in 2 + t.type + int(h.floors > 1):
		var i := 1 + r.randi() % maxi(hp.rooms.size() - 1, 1) if hp.rooms.size() > 1 else 0
		if k == 0: i = hp.room_named("den")
		var u: Actor = f.spawn(list[k % list.size()], Actor.MONSTER, hp.somewhere(i, r), f.foe_power())
		u.aggro = 9.0
		u.post = u.position
		if k == 0 and h.trouble == "gang": u.scale_body(1.12)

func _hiding() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = h.seed
	var i := hp.room_named("den")
	for k in 2 + r.randi() % 2:
		var who := {"pid": -1, "name": "%s %s" % [World._FIRST[r.randi() % World._FIRST.size()], h.family], "trade": "hiding", "guard": false, "asleep": false, "room": "den"}
		people.append({"a": _body(who, hp.somewhere(i, r), r), "who": who, "room": i, "asleep": false, "wake": 0.0, "look": Vector3.INF, "t": 99.0, "gone": false, "notice": 0.0, "bed": {}})

func on_death(_a: Actor) -> void:
	if not h.trouble in FOES or f.actors.any(func(o): return o.side == Actor.MONSTER and not o.dead): return
	cleared()
func cleared() -> void:
	Houses.cleared(f.world, t, h)
	if h.ward >= 0 and town and h.ward < town.plan.wards.size(): Quarters.like(f.world, t.id, town.plan.wards[h.ward].use, 10.0)
	G.gain_influence(4.0 + 2.0 * t.type)
	G.hero.gain_level_xp(35.0)
	G.say({"squatters": "The house is empty again. Somebody across the street opens a window", "gang": "Nobody will be paying them this week", "smugglers": "The cellar is quiet. The rest of it is yours to look at", "bones": "They lie still. Somebody should put a name on that wall"}.get(h.trouble, "It is done"), Color.LIGHT_GREEN)

# ---------------------------------------------------------------- frame
func tick(dt: float) -> void:
	for a: Actor in f.actors.duplicate(): # whoever is after you, or going home, takes the stairs
		if a == f.player or a.dead: continue
		var goal: Vector3 = a.target.position if a.target != null and is_instance_valid(a.target) else f.player.position if a.leader == f.player else a.post
		if goal == Vector3.INF or isle(goal) == isle(a.position): continue
		var s := _flight(isle(a.position), isle(goal))
		if not s.is_empty() and a.position.distance_to(HousePlan.at(s.land.x, s.land.y)) < 0.9: a.position = HousePlan.at(s.there.x, s.there.y)
	for p in people: _live(p, dt)
	_spot_t -= dt
	if _spot_t <= 0.0:
		_spot_t = 0.2
		_spots()

func _live(p: Dictionary, dt: float) -> void: # somebody at home
	if p.gone: return
	if p.asleep:
		p.wake = maxf(p.wake - dt * 0.05, 0.0)
		if p.wake >= 1.0: rouse(p, f.player.position)
		return
	var a: Actor = p.a
	if not is_instance_valid(a) or a.dead: 
		p.gone = true
		return
	if not a.calm: return
	p.t -= dt
	if p.get("fetch", false):
		a.stride = 4.2
		a.post = entry
		if a.position.distance_to(entry) < 1.2:
			p.gone = true
			f.remove(a)
		return
	if p.look != Vector3.INF: # what was that?
		a.post = p.look
		a.stride = 1.8
		if a.position.distance_to(p.look) < 1.3 or p.t < -9.0:
			p.look = Vector3.INF
			p.t = 3.0
			a.post = a.position
		return
	a.stride = 1.1
	if h.trouble == "hiding" or p.t > 0.0: return
	p.t = randf_range(4.0, 11.0)
	var i: int = p.room
	if p.who.guard: # they walk round
		var near := range(hp.rooms.size()).filter(func(k): return hp.rooms[k].floor == hp.rooms[p.room].floor)
		i = near[randi() % near.size()]
	a.post = hp.somewhere(i, G.rng)

func rouse(p: Dictionary, at: Vector3) -> void: # out of bed
	if not p.asleep: return
	p.asleep = false
	var a: Actor = p.a
	remove_child(a)
	f.add_child(a)
	f.actors.append(a)
	a.model.rotation.x = 0.0
	a.position = p.bed.stand
	a.post = a.position
	p.look = hp.somewhere(p.room, G.rng) if isle(at) != isle(a.position) else at
	p.t = 2.0
	if p.has("cover"): p.cover.queue_free()
	for l in lights: if l.room == p.room and not l.on: switch(l, true)
	G.say("Somebody upstairs is out of bed" if isle(a.position) != isle(f.player.position) else "\"Is somebody there?\"", Color.WHEAT)

func hear(at: Vector3, much: float) -> void:
	for p in people:
		if p.gone or not is_instance_valid(p.a): continue
		var d: float = p.a.position.distance_to(at)
		var k := much * 0.22 if isle(p.a.position) != isle(at) else much * maxf(1.0 - d / 13.0, 0.0) * (1.0 if p.room == room(at) else 0.6)
		if p.asleep: p.wake += k
		elif k > 0.18 and p.a.calm and trespass(at) and p.look == Vector3.INF and not p.get("fetch", false) and not p.get("settled", false):
			p.look = at
			p.t = 1.0

# ---------------------------------------------------------------- what your hands can do
func _spots() -> void:
	var list := []
	var w: World = f.world
	list.append({"pos": Vector3(entry.x, 0, entry.z + 0.3), "r": 1.5, "label": "Step outside", "do": f.leave_house})
	for s in hp.stairs: list.append({"pos": HousePlan.at(s.land.x, s.land.y), "r": 1.25, "label": "Down to the cellar" if s.to == HousePlan.CELLAR else "Go upstairs" if s.up else "Go downstairs", "do": climb.bind(s)})
	if f.prowl.busy.is_empty():
		for x in hp.things:
			if x.act == "": continue
			var no := Houses.block(w, t, h, x.act, G.hero.h)
			if no == "none of our business": continue
			var a: Dictionary = Houses.ACTS[x.act]
			if h.trouble in FOES and x.act == "cache" and f.actors.any(func(o): return o.side == Actor.MONSTER and not o.dead): no = "not while they are still here"
			var text: String = a.text
			if a.has("lock") and no == "" and not Houses.rec(t, h.i).get("cracked", -9999.0) > w.s.hour - Houses.AGAIN: text = "Work on the lock: %s" % Locks.title(a.lock)
			list.append({"pos": x.stand, "r": 1.35, "label": text if no == "" else "%s: %s" % [a.text, no], "do": f.prowl.start.bind(self, x) if no == "" else func(): pass, "act": x.act, "blocked": no != ""})
		var kept := hp.things.filter(func(x): return x.act != "")
		for c in f.prowl.jobs(t, h): list.append({"pos": kept[h.seed % kept.size()].stand, "r": 1.8, "label": "Look for " + c.item, "do": f.prowl.lift.bind(self, c), "act": "lift"})
		var lies := Library.at_desk(w, t, G.hero.h, h.i)
		if lies != "" and not trespass(f.player.position) or lies != "" and f.world.at_war(t.owner, G.nation()): # on whatever is most like a table
			var tables := hp.things.filter(func(x): return x.what in ["dresser", "books", "counter", "table", "shelves"] and x.act == "")
			if not tables.is_empty(): list.append({"pos": tables[h.seed % tables.size()].stand, "r": 1.6, "label": "Read what is lying here", "do": f.papers.read.bind(lies)})
		if trespass(f.player.position): for l in lights: if l.on and Vector2(l.at.x - f.player.position.x, l.at.z - f.player.position.z).length() < 1.7:
			list.append({"pos": Vector3(l.at.x, 0, l.at.z), "r": 1.0, "label": "Smother the fire" if l.fire else "Put out the light", "do": douse.bind(l)})
	for p in people: if not p.gone and not p.asleep and p.a.calm and p.a.position.distance_to(f.player.position) < 2.4:
		if h.trouble == "hiding": list.append({"pos": p.a.position, "r": 2.2, "label": "Talk to them", "do": f.prowl.found_hiding.bind(self)})
		elif not trespass(f.player.position): list.append({"pos": p.a.position, "r": 2.0, "label": "Talk to %s, %s" % [p.who.name, p.who.trade], "do": f.prowl.talk.bind(self, p)})
	f.spots = list

func douse(l: Dictionary) -> void:
	switch(l, false)
	Sfx.play("step")
	hear(l.at, 0.12)
func climb(s: Dictionary) -> void:
	f.player.position = HousePlan.between(_block(HousePlan.at(s.there.x, s.there.y)))
	f.player.yaw = atan2(-s.dir.x, -s.dir.y)
	Sfx.play("step")
	f.prowl.noise(f.player.position, 0.04 if f.player.walking else 0.16)
	for a in f.actors: if a.leader == f.player and not a.dead: a.position = resolve(f.player.position + Vector3(randf() - 0.5, 0, randf() - 0.5), 0.45)
	_spots()
