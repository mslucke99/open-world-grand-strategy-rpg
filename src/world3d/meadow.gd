class_name Meadow extends RefCounted
## Grass and flowers underfoot: squares of 40 m, made as you come near and dropped behind you. Each blade takes the colour of its own patch of ground.
var f: Node3D
var tiles := {}
var _flowering := false
var _season_set := false
const REACH := 2
const THICK := [0, 6, 34, 52, 26, 18, 13, 0] # clumps to a cell of 8 m, by kind of country
const PETALS := [Color(0.93, 0.92, 0.88), Color(0.87, 0.23, 0.16), Color(0.36, 0.45, 0.86), Color(0.95, 0.79, 0.24), Color(0.76, 0.46, 0.80)]

func _init(field: Node3D) -> void: f = field

func clear() -> void:
	for k in tiles: if tiles[k]: tiles[k].queue_free()
	tiles.clear()

func update() -> void: # at most one square a frame, the one underfoot first
	var land: Land = f.land
	var year := Country.day(f.world) / Country.YEAR
	var flowering := year > 0.05 and year < 0.52
	if _season_set and flowering != _flowering: clear()
	_flowering = flowering
	_season_set = true
	var here := Vector2i(((f.flat(f.player.position) + Vector2(land.hx, land.hz)) / 40.0).floor())
	for k in tiles.keys():
		if maxi(absi(k.x - here.x), absi(k.y - here.y)) > REACH + 1:
			if tiles[k]: tiles[k].queue_free()
			tiles.erase(k)
	var next := here
	var nearest := INF
	for j in range(-REACH, REACH + 1):
		for i in range(-REACH, REACH + 1):
			var k := here + Vector2i(i, j)
			if i * i + j * j < nearest and not tiles.has(k):
				next = k
				nearest = i * i + j * j
	if nearest < INF: _grow(next)

func _grow(k: Vector2i) -> void:
	tiles[k] = null
	var land: Land = f.land
	var corner := Vector2(k) * 40.0 - Vector2(land.hx, land.hz)
	if absf(corner.x + 20.0) > land.hx - 40.0 or absf(corner.y + 20.0) > land.hz - 40.0: return
	var r := RandomNumberGenerator.new()
	r.seed = hash([f.world.s.seed, k.x, k.y, "grass"])
	var hs := PackedFloat32Array()
	var roads := PackedFloat32Array()
	var cols := PackedColorArray()
	var lanes := land.lanes(k.x * 5, k.y * 5, 6)
	for j in 6: for i in 6:
		var gi := k.x * 5 + i
		var gj := k.y * 5 + j
		var h := land.height_at(gi, gj)
		hs.append(h)
		roads.append(maxf(land.road_at(gi, gj), smoothstep(7.0, 2.5, absf(lanes[j * 6 + i].x))) * (1.0 - lanes[j * 6 + i].y))
		cols.append(f.ground_color(corner.x + i * 8.0, corner.y + j * 8.0, h, (absf(land.height_at(gi + 1, gj) - h) + absf(land.height_at(gi, gj + 1) - h)) / 8.0))
	var middle := corner + Vector2(20, 20)
	var built: bool = f.world.s.setts.any(func(t): return t.pos.distance_squared_to(middle) < (World.radius(t) + 60.0) ** 2) or not f.works.is_empty()
	var streets: Array = f.world.s.setts.filter(func(t): return t.pos.distance_squared_to(middle) < (World.radius(t) + 36.0) ** 2)
	var wet: bool = not land.river_at(middle, 42.0).is_empty()
	var y := Country.day(f.world) / Country.YEAR
	var bloom := y > 0.05 and y < 0.52
	var short := PackedFloat32Array() # the three kinds: grass, sedge, flowers
	var tall := PackedFloat32Array()
	var petals := PackedFloat32Array()
	var bluebells := PackedFloat32Array()
	var irises := PackedFloat32Array()
	var low_ := {} # cushions of heather, broken stone, what the sea leaves
	for cj in 5: for ci in 5:
		var a := cj * 6 + ci
		var h00 := hs[a]
		var h10 := hs[a + 1]
		var h01 := hs[a + 6]
		var h11 := hs[a + 7]
		var steep := maxf(maxf(h00, h10), maxf(h01, h11)) - minf(minf(h00, h10), minf(h01, h11))
		if steep > 7.0 or h00 < 0.5: continue
		var mx := corner.x + ci * 8.0 + 4.0
		var mz := corner.y + cj * 8.0 + 4.0
		var biome := land.biome(mx, mz, (h00 + h11) * 0.5)
		var lush := land.n_hill.get_noise_2d(mx * 4.0, mz * 4.0)
		var many := int(THICK[biome] * clampf(0.85 + lush * 1.1, 0.25, 1.5) * (1.0 - steep / 11.0) * Look.GRASS[maxi(Look.level, 0)])
		var low := 1.0
		for t in streets: # kept short by feet and geese
			var bare: float = f.trod(t, mx, mz)
			if bare > 0.0:
				low = 0.5
				many = int(many * clampf(1.05 - bare * 1.9, 0.0, 1.0))
		var sedge := low == 1.0 and biome in [Land.Biome.MARSH, Land.Biome.MOOR, Land.Biome.HIGHLAND, Land.Biome.COAST]
		var gay := land.n_moisture.get_noise_2d(mx * 9.0, mz * 9.0)
		var blooms := int(clampf((gay - 0.12) * 26.0, 0.0, 9.0)) if bloom and biome in [Land.Biome.MEADOW, Land.Biome.WOODLAND, Land.Biome.MOOR, Land.Biome.MARSH] else 0
		if biome == Land.Biome.WOODLAND: blooms /= 3
		var petal: Color = PETALS[posmod(int(floorf(land.n_moisture.get_noise_2d(mx * 2.0 + 900.0, mz * 2.0) * 9.0)), PETALS.size())]
		if wet and low == 1.0 and biome != Land.Biome.SNOW:
			for q in int(5.0 * Look.GRASS[maxi(Look.level, 0)]):
				var at := Vector2(ci + r.randf(), cj + r.randf()) * 8.0
				var point := corner + at
				var bank: Dictionary = land.river_at(point, 5.0)
				if bank.is_empty() or bank.distance < bank.width + 0.8: continue
				var ground := land.ground(point.x, point.y)
				if ground < bank.level + 0.15 or ground > bank.level + 3.0: continue
				if land.has_road(point.x, point.y, 1) or land.bridge_height(point) > -INF: continue
				if built and f._paved(point.x - f.origin.x, point.y - f.origin.y): continue
				var size := r.randf_range(0.55, 1.0)
				var angle := r.randf() * TAU
				var c := cos(angle) * size
				var d := sin(angle) * size
				var shade := r.randf_range(0.85, 1.08)
				low_.get_or_add(["reeds", 0], []).append_array([c, 0.0, d, at.x, 0.0, size, 0.0, ground - 0.08, -d, 0.0, c, at.y, shade, shade, shade, 1.0])
		var strewn: Array = {Land.Biome.MOOR: ["heather", 6.5], Land.Biome.HIGHLAND: ["scree", 2.2], Land.Biome.SNOW: ["scree", 0.9], Land.Biome.COAST: ["shells", 1.2]}.get(biome, ["", 0.0])
		for q in int(strewn[1] * clampf(0.8 + lush * 2.6, 0.0, 2.0) * Look.GRASS[maxi(Look.level, 0)] + r.randf()):
			var at := Vector2(ci + r.randf(), cj + r.randf()) * 8.0
			if roads[a] > 0.0 or low < 1.0 or absf(lanes[a].x) < 11.0 and absf(lanes[a].lerp(lanes[a + 7], at.x / 8.0 - ci).x) < 4.2 or built and f._paved(corner.x + at.x - f.origin.x, corner.y + at.y - f.origin.y) or wet and not land.river_at(corner + at, 0.6).is_empty(): continue
			var s := r.randf_range(0.42, 0.95)
			var turn := r.randf() * TAU
			var c := cos(turn) * s
			var d := sin(turn) * s
			var tone := r.randf_range(0.86, 1.08)
			low_.get_or_add([strewn[0], int(gay * 40.0) & 1], []).append_array([c, 0.0, d, at.x, 0.0, s, 0.0, land.ground(corner.x + at.x, corner.y + at.y) - 0.06, -d, 0.0, c, at.y, tone, tone, tone, 1.0])
		for q in many + blooms:
			var u := r.randf()
			var v := r.randf()
			var road := lerpf(lerpf(roads[a], roads[a + 1], u), lerpf(roads[a + 6], roads[a + 7], u), v)
			if road > 0.16: continue
			var lane := lanes[a].lerp(lanes[a + 1], u).lerp(lanes[a + 6].lerp(lanes[a + 7], u), v)
			var off := absf(lane.x)
			var verge := 1.0
			if lane.y > 0.5:
				if off < 2.9 and (off > 0.34 or q % 3): continue # wheels keep it down, but for a strip in the middle
				verge = 0.5 if off < 1.0 else 1.35 if off < 5.2 else 1.0
			var x := (ci + u) * 8.0
			var z := (cj + v) * 8.0
			if wet and not land.river_at(corner + Vector2(x, z), 0.3).is_empty(): continue
			if built and f._paved(corner.x + x - f.origin.x, corner.y + z - f.origin.y): continue
			var h := h00 + (h10 - h00) * u + (h01 - h00) * v if u + v < 1.0 else h11 + (h01 - h11) * (1.0 - u) + (h10 - h11) * (1.0 - v)
			var s := r.randf_range(0.75, 1.5) * (1.0 - road * 3.0) * low * verge
			var turn := r.randf() * TAU
			var c := cos(turn) * s
			var d := sin(turn) * s
			if q >= many:
				var regional := biome in [Land.Biome.WOODLAND, Land.Biome.MARSH]
				var shade := Color.WHITE if regional else petal.lerp(Color.WHITE, r.randf() * 0.22)
				var instance := [c, 0.0, d, x, 0.0, s, 0.0, h, -d, 0.0, c, z, shade.r, shade.g, shade.b, 1.0]
				if biome == Land.Biome.WOODLAND: bluebells.append_array(instance)
				elif biome == Land.Biome.MARSH: irises.append_array(instance)
				else: petals.append_array(instance)
				continue
			var col := cols[a].lerp(cols[a + 1], u).lerp(cols[a + 6].lerp(cols[a + 7], u), v)
			var bright := r.randf_range(1.0, 1.2)
			var up := s * (1.0 + lush * 0.5)
			(tall if sedge or r.randf() < 0.09 and low == 1.0 else short).append_array([c, 0.0, d, x, 0.0, up, 0.0, h, -d, 0.0, c, z, col.r * bright, col.g * bright, col.b * bright, 1.0])
	if short.is_empty() and tall.is_empty() and petals.is_empty() and bluebells.is_empty() and irises.is_empty() and low_.is_empty(): return
	var tile := Node3D.new()
	var kinds := [["grass", short, 0], ["sedge", tall, 0], ["flowers", petals, 0], ["bluebells", bluebells, 0], ["irises", irises, 0]]
	for q in low_: kinds.append([q[0], PackedFloat32Array(low_[q]), q[1]])
	for q in kinds:
		if q[1].is_empty(): continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = Flora.mesh(q[0], q[2])
		mm.instance_count = q[1].size() / 16
		mm.buffer = q[1]
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tile.add_child(mi)
	tile.position = f.scene(corner)
	tiles[k] = tile
	f.outdoors.add_child(tile)
