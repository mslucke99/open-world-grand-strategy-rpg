class_name Dungeon extends Node3D
## Rooms and corridors on a 4 m grid. While one is loaded the outdoors is hidden and the field asks this for walls.
var T := 4.0            # the size of a cell, and how many each way. A house (Interior) has smaller ones
var N := DelvePlan.SIZE
var high := Deeps.HIGH
var indoors := false    # a house: lower, warmer, and nothing drips
var f: Node3D
var q: Dictionary
var open := PackedByteArray()
var astar := AStarGrid2D.new()
var entry: Vector3
var entry_yaw := 0.0
var shaft_landing := Vector3.ZERO
var shaft_yaw := 0.0
var boss: Actor
var rooms_: Array = []
var plan: DelvePlan
var props: Array = []   # [x, z, r]: furniture you walk round
var _lamps: Array = []  # [light, strength, flickers]
var _t := 0.0

func _c(x: int, z: int) -> Vector3: return Vector3((x - N / 2 + 0.5) * T, 0, (z - N / 2 + 0.5) * T)
func _tile(x: float, z: float) -> Vector2i: return Vector2i(clampi(floori(x / T) + N / 2, 0, N - 1), clampi(floori(z / T) + N / 2, 0, N - 1))
func is_open(x: int, z: int) -> bool: return x >= 0 and z >= 0 and x < N and z < N and open[z * N + x] == 1
func solid_at(x: float, z: float) -> bool:
	var t := _tile(x, z)
	return not is_open(t.x, t.y)

func floor_at(_x: float, _z: float) -> float: return 0.0
func blocks(_p: Vector3) -> bool: return false # something over your head, for the camera
var eye := Vector3.INF  # you are looking out from here, and not from behind yourself
var lens := 58.0        # and this closely

func build(field: Node3D, poi: Dictionary) -> void:
	f = field
	q = poi
	plan = DelvePlan.new(q.kind, q.seed, q.tier)
	open = plan.cells
	var r := RandomNumberGenerator.new()
	r.seed = q.seed
	astar.region = Rect2i(0, 0, N, N)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()
	var m := MB.new()
	for z in N: for x in N: if not is_open(x, z): astar.set_point_solid(Vector2i(x, z))
	rooms_ = plan.rooms
	var first: Vector2i = rooms_[0].get_center()
	entry = _c(first.x, first.y)
	var next: Vector2i = rooms_[1].get_center()
	var to := _c(next.x, next.y) - entry
	entry_yaw = atan2(-to.x, -to.z)
	Deeps.draw(self, rooms_, f.ambience)
	f.spots.append({"pos": entry, "label": "Leave", "do": f.leave_dungeon})
	_waymark(m, to.normalized())
	var def: Dictionary = DB.POIS[q.kind]
	var live: bool = q.cleared < 0.0
	for i in rooms_.size():
		var rc: Rect2i = rooms_[i]
		var c := _c(rc.get_center().x, rc.get_center().y)
		if plan.roles[i] == "chimney":
			shaft_landing = CavePassage.furnish(self, c)
			shaft_yaw = atan2(shaft_landing.x - c.x, shaft_landing.z - c.z)
		if plan.roles[i] == "stores":
			DelveCache.furnish(self, c)
			continue
		if i == 0 or not live: continue
		if q.kind == "barrow": DelveRites.furnish(self, plan.roles[i], c)
		var last := i == rooms_.size() - 1
		var count := 2 if last else r.randi_range(2, 3 + q.tier / 2)
		if plan.roles[i] in ["cart_bay", "offerings", "chimney"]: count = 1
		for k in count:
			var u: Actor = f.spawn(def.foes[r.randi() % def.foes.size()], Actor.MONSTER, c + Vector3(r.randf_range(-3, 3), 0, r.randf_range(-3, 3)), f.foe_power() * (1.0 + q.tier * 0.12))
			u.aggro = 17.0
			u.post = u.position
		if last:
			boss = f.spawn(def.boss, Actor.MONSTER, c, f.foe_power() * (0.75 + q.tier * 0.15))
			boss.make_boss()
			boss.aggro = 20.0
			boss.post = c
		elif r.randf() < 0.55 and not q.get("chests", {}).has(plan.roles[i]):
			var cp := _c(rc.end.x - 1, rc.end.y - 1)
			m.box(cp + Vector3(0, 0.4, 0), Vector3(1.2, 0.8, 0.8), Color(0.5, 0.33, 0.16)).box(cp + Vector3(0, 0.85, 0), Vector3(1.25, 0.15, 0.85), Color(0.8, 0.65, 0.25))
			var spot := {"pos": cp, "label": "Open chest"}
			spot["do"] = _open_chest.bind(spot, plan.roles[i])
			f.spots.append(spot)
	add_child(m.node())

func _waymark(m: MB, ahead: Vector3) -> void:
	var side := ahead.cross(Vector3.UP)
	var point := entry + ahead * 3.5 + side * 1.5
	var yaw := atan2(ahead.x, ahead.z)
	var stone := m.surface(RegionalArt.material(RegionalArt.Surface.STONE, false))
	stone.box(point + Vector3.UP * 0.65, Vector3(0.55, 1.3, 0.48), Color("#84725f"), Vector3(0, yaw, 0))
	m.box(point + Vector3.UP * 1.23, Vector3(0.69, 0.22, 0.57), Color("#a99771"), Vector3(0, yaw, 0))
	props.append([point.x, point.z, 0.38])
	var message: String = {
		"ruin": "The worn cart grooves turn into a side passage. The guardroom is straight ahead.",
		"barrow": "Pilgrims went straight through the forecourt. The keepers took a side gallery around the memorial.",
		"cave": "Ore carts took the timbered fork. Water runs into the other passage beneath the mine.",
	}[q.kind]
	f.spots.append({"pos": point, "r": 2.7, "label": "Read the waymark", "do": G.say.bind(message, Color.KHAKI)})

## Somebody or something has moved back in: they brought their own chests, and whoever lies here wants naming again.
static func refilled(site: Dictionary) -> void:
	site.erase("chests")
	site.erase("rites_read")

func _open_chest(spot: Dictionary, role: String) -> void:
	var opened: Dictionary = q.get_or_add("chests", {})
	if opened.has(role): return
	opened[role] = true
	f.spots.erase(spot)
	_chest()

func _chest() -> void:
	Sfx.play("coin")
	var g := G.earn(randf_range(20, 45) * (1 + q.tier * 0.5))
	if randf() < 0.6:
		var it := DB.make_item(G.rng, q.theme, clampi(q.tier + G.hero.h.level / 8, 0, 4))
		G.hero.h.bag.append(it)
		G.say("%s and %d gold" % [it.name, g], DB.RARITY_COLORS[it.rarity])
	else:
		G.hero.h.potions.health += 1
		G.say("A health potion and %d gold" % g, Color.PLUM)

func lamp(p: Vector3, col: Color, reach: float, strong: float, flickers: bool) -> void:
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = col
	l.omni_range = reach
	l.light_energy = strong
	add_child(l)
	_lamps.append([l, strong, flickers])

func _process(dt: float) -> void:
	_t += dt
	for i in _lamps.size():
		var q: Array = _lamps[i]
		if q[2]: q[0].light_energy = q[1] * (1.0 + 0.07 * sin(_t * 9.0 + i * 2.0) + 0.05 * sin(_t * 23.0 + i))

func on_death(a: Actor) -> void:
	if a == boss and q.cleared < 0.0:
		f.clear_poi(q)
		for spot in f.spots.duplicate():
			if spot.get("rite", false): f.spots.erase(spot)

func resolve(p: Vector3, r: float) -> Vector3:
	var t := _tile(p.x, p.z)
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			if is_open(t.x + dx, t.y + dz): continue
			var c := Vector3((t.x + dx - N / 2 + 0.5) * T, 0, (t.y + dz - N / 2 + 0.5) * T)
			var lx := p.x - c.x
			var lz := p.z - c.z
			var qx := clampf(lx, -T / 2, T / 2)
			var qz := clampf(lz, -T / 2, T / 2)
			var ox := lx - qx
			var oz := lz - qz
			var l := sqrt(ox * ox + oz * oz)
			if l >= r: continue
			if l > 0.001:
				p.x = c.x + qx + ox / l * r
				p.z = c.z + qz + oz / l * r
			elif T / 2 - absf(lx) < T / 2 - absf(lz): p.x = c.x + (T / 2 + r) * signf(lx)
			else: p.z = c.z + (T / 2 + r) * signf(lz)
	for q in props:
		var o := Vector2(p.x - q[0], p.z - q[1])
		var gap: float = q[2] + r
		if o.length_squared() < gap * gap and o.length_squared() > 0.0001:
			o = o.normalized() * gap
			p.x = q[0] + o.x
			p.z = q[1] + o.y
	return p

func sees(a: Vector3, b: Vector3) -> bool:
	var n := int(a.distance_to(b))
	for i in range(1, n):
		var p := a.lerp(b, float(i) / n)
		if solid_at(p.x, p.z): return false
	return true

func waypoint(a: Vector3, b: Vector3) -> Vector3:
	if sees(a, b): return b
	var path := astar.get_id_path(_tile(a.x, a.z), _tile(b.x, b.z))
	return _c(path[1].x, path[1].y) if path.size() > 1 else b
