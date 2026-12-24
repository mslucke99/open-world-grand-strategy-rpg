class_name Dungeon extends Node3D
## Rooms and corridors on a 4 m grid. While one is loaded the outdoors is hidden and the field asks this for walls.
const T := 4.0
const N := 34
var f: Node3D
var q: Dictionary
var open := PackedByteArray()
var astar := AStarGrid2D.new()
var entry: Vector3
var entry_yaw := 0.0
var boss: Actor

func _c(x: int, z: int) -> Vector3: return Vector3((x - N / 2 + 0.5) * T, 0, (z - N / 2 + 0.5) * T)
func _tile(x: float, z: float) -> Vector2i: return Vector2i(clampi(floori(x / T) + N / 2, 0, N - 1), clampi(floori(z / T) + N / 2, 0, N - 1))
func is_open(x: int, z: int) -> bool: return x >= 0 and z >= 0 and x < N and z < N and open[z * N + x] == 1
func solid_at(x: float, z: float) -> bool:
	var t := _tile(x, z)
	return not is_open(t.x, t.y)

func build(field: Node3D, poi: Dictionary) -> void:
	f = field
	q = poi
	open.resize(N * N)
	var r := RandomNumberGenerator.new()
	r.seed = q.seed
	var rooms: Array[Rect2i] = []
	for i in 200:
		if rooms.size() >= 5 + q.tier: break
		var s := Vector2i(r.randi_range(3, 5), r.randi_range(3, 5))
		var rc := Rect2i(Vector2i(r.randi_range(1, N - s.x - 2), r.randi_range(1, N - s.y - 2)), s)
		if rooms.any(func(o): return o.grow(2).intersects(rc)): continue
		rooms.append(rc)
	var sorted: Array[Rect2i] = [rooms.pop_front()] # chain each room to its nearest neighbour
	while not rooms.is_empty():
		var last: Rect2i = sorted.back()
		rooms.sort_custom(func(a, b): return a.get_center().distance_squared_to(last.get_center()) < b.get_center().distance_squared_to(last.get_center()))
		sorted.append(rooms.pop_front())
	for i in sorted.size():
		for z in range(sorted[i].position.y, sorted[i].end.y):
			for x in range(sorted[i].position.x, sorted[i].end.x): open[z * N + x] = 1
		if i > 0:
			var a := sorted[i - 1].get_center()
			var b := sorted[i].get_center()
			while a != b:
				if a.x != b.x: a.x += signi(b.x - a.x)
				else: a.y += signi(b.y - a.y)
				open[a.y * N + a.x] = 1
	astar.region = Rect2i(0, 0, N, N)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()
	var tint: Color = {"barrow": Color(0.4, 0.4, 0.44), "cave": Color(0.4, 0.34, 0.29), "ruin": Color(0.46, 0.44, 0.4)}[q.kind]
	var m := MB.new()
	for z in N:
		for x in N:
			if is_open(x, z): m.box(_c(x, z) + Vector3(0, -0.25, 0), Vector3(T, 0.5, T), tint.darkened(0.2 + 0.08 * ((x + z) % 2)))
			else:
				astar.set_point_solid(Vector2i(x, z))
				var edge := false
				for dz in range(-1, 2):
					for dx in range(-1, 2):
						if is_open(x + dx, z + dz): edge = true
				if edge: m.box(_c(x, z) + Vector3(0, 2.2, 0), Vector3(T, 4.4 + 0.5 * ((x * 7 + z * 3) % 3), T), tint.darkened(0.05 * ((x * 5 + z) % 3)))
	var first := sorted[0].get_center()
	entry = _c(first.x, first.y)
	if sorted.size() > 1:
		var to := _c(sorted[1].get_center().x, sorted[1].get_center().y) - entry
		entry_yaw = atan2(-to.x, -to.z)
	m.cyl(entry + Vector3(0, 0.02, 0), 1.5, 1.5, 0.08, Color(0.5, 0.75, 0.95), 10)
	f.spots.append({"pos": entry, "label": "Leave", "do": f.leave_dungeon})
	var def: Dictionary = DB.POIS[q.kind]
	var live: bool = q.cleared < 0.0
	for i in sorted.size():
		var rc := sorted[i]
		var c := _c(rc.get_center().x, rc.get_center().y)
		_light(c + Vector3(0, 3.4, 0), Color(1, 0.65, 0.35) if i < sorted.size() - 1 else DB.COLORS[q.theme])
		m.cyl(_c(rc.position.x, rc.position.y) + Vector3(-1.5, 0, -1.5), 0.15, 0.25, 2.2, Models.WOOD, 5).ball(_c(rc.position.x, rc.position.y) + Vector3(-1.5, 2.4, -1.5), 0.25, Color(1, 0.6, 0.2))
		if i == 0 or not live: continue
		var last := i == sorted.size() - 1
		for k in (2 if last else r.randi_range(2, 3 + q.tier / 2)):
			var u: Actor = f.spawn(def.foes[r.randi() % def.foes.size()], Actor.MONSTER, c + Vector3(r.randf_range(-3, 3), 0, r.randf_range(-3, 3)), f.foe_power() * (1.0 + q.tier * 0.12))
			u.aggro = 17.0
			u.post = u.position
		if last:
			boss = f.spawn(def.boss, Actor.MONSTER, c, f.foe_power() * (0.75 + q.tier * 0.15))
			boss.make_boss()
			boss.aggro = 20.0
			boss.post = c
		elif r.randf() < 0.55:
			var cp := _c(rc.end.x - 1, rc.end.y - 1)
			m.box(cp + Vector3(0, 0.4, 0), Vector3(1.2, 0.8, 0.8), Color(0.5, 0.33, 0.16)).box(cp + Vector3(0, 0.85, 0), Vector3(1.25, 0.15, 0.85), Color(0.8, 0.65, 0.25))
			var spot := {"pos": cp, "label": "Open chest"}
			spot["do"] = func():
				f.spots.erase(spot)
				_chest()
			f.spots.append(spot)
	add_child(m.node())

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

func _light(p: Vector3, col: Color) -> void:
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = col
	l.omni_range = 15
	l.light_energy = 2.2
	add_child(l)

func on_death(a: Actor) -> void:
	if a == boss and q.cleared < 0.0: f.clear_poi(q)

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
