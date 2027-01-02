class_name Meadow extends RefCounted
## Grass and flowers underfoot: squares of 40 m, made as you come near and dropped behind you. Each blade takes the colour of its own patch of ground.
var f: Node3D
var tiles := {}
var _season := -1
const REACH := 2
const THICK := [0, 6, 34, 52, 26, 18, 13, 0] # clumps to a cell of 8 m, by kind of country

func _init(field: Node3D) -> void: f = field

func clear() -> void:
	for k in tiles: if tiles[k]: tiles[k].queue_free()
	tiles.clear()

func update() -> void: # at most one square a frame, the one underfoot first
	var land: Land = f.land
	var year := Country.day(f.world) / Country.YEAR
	var season := Plants.season(year) # what is in flower
	if _season >= 0 and season != _season: clear()
	_season = season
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

func around(p: Vector2, reach: float) -> Array: # the squares that come within reach of a place
	var land: Land = f.land
	var at := p + Vector2(land.hx, land.hz)
	var a := Vector2i(((at - Vector2(reach, reach)) / 40.0).floor())
	var z := Vector2i(((at + Vector2(reach, reach)) / 40.0).floor())
	var out := []
	for j in range(a.y, z.y + 1): for i in range(a.x, z.x + 1):
		if tiles.get(Vector2i(i, j)) != null: out.append(tiles[Vector2i(i, j)])
	return out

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
	var short := [PackedFloat32Array(), PackedFloat32Array()] # grass in two forms, and sedge
	var tall := PackedFloat32Array()
	var low_ := {} # everything that stands in patches: flowers, ferns, heather, broken stone, what the sea leaves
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
		var many := int(THICK[biome] * clampf(1.05 + lush * 1.1, 0.7, 1.5) * (1.0 - steep / 11.0) * Look.GRASS[maxi(Look.level, 0)])
		var low := 1.0
		for t in streets: # kept short by feet and geese
			var bare: float = f.trod(t, mx, mz)
			if bare > 0.0:
				low = 0.5
				many = int(many * clampf(1.05 - bare * 1.9, 0.0, 1.0))
		var sedge := low == 1.0 and biome in [Land.Biome.MARSH, Land.Biome.MOOR, Land.Biome.HIGHLAND, Land.Biome.COAST]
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
		var spread := Plants.spread(biome)
		for w in spread.size():
			var what: Array = spread[w]
			if y < what[4] or y > what[5]: continue
			var taste := land.n_moisture.get_noise_2d(mx * 5.0 + w * 731.0 + biome * 97.0, mz * 5.0 - w * 419.0) # every kind has its own patches
			var thrive := smoothstep(what[2], what[2] + 0.16, taste)
			if thrive <= 0.0: continue
			for q in int(what[1] * thrive * Look.GRASS[maxi(Look.level, 0)] + r.randf()):
				var at := Vector2(ci + r.randf(), cj + r.randf()) * 8.0
				if roads[a] > 0.0 or low < 1.0 or absf(lanes[a].x) < 11.0 and absf(lanes[a].lerp(lanes[a + 7], at.x / 8.0 - ci).x) < 4.2 or built and f._paved(corner.x + at.x - f.origin.x, corner.y + at.y - f.origin.y) or wet and not land.river_at(corner + at, 0.6).is_empty(): continue
				var s: float = what[3] * r.randf_range(0.7, 1.3)
				var turn := r.randf() * TAU
				var c := cos(turn) * s
				var d := sin(turn) * s
				var tone := r.randf_range(0.86, 1.08)
				low_.get_or_add([what[0], r.randi() % Plants.forms(what[0])], []).append_array([c, 0.0, d, at.x, 0.0, s, 0.0, land.ground(corner.x + at.x, corner.y + at.y) - 0.04, -d, 0.0, c, at.y, tone, tone, tone, 1.0])
		var shift := Vector2(r.randf(), r.randf())
		for q in many:
			var u := fposmod(shift.x + q * 0.7548777, 1.0) # spread evenly, however many there are: chance leaves bald patches
			var v := fposmod(shift.y + q * 0.5698403, 1.0)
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
			var col := cols[a].lerp(cols[a + 1], u).lerp(cols[a + 6].lerp(cols[a + 7], u), v)
			var bright := r.randf_range(1.0, 1.2)
			var stiff := sedge or r.randf() < 0.09 and low == 1.0
			if stiff: col = col.lerp(Color(0.56, 0.53, 0.33), 0.5) # the moor is purple, its grass is not
			var up := s * (1.0 + lush * 0.5)
			(tall if stiff else short[q & 1]).append_array([c, 0.0, d, x, 0.0, up, 0.0, h, -d, 0.0, c, z, col.r * bright, col.g * bright, col.b * bright, 1.0])
	if short[0].is_empty() and short[1].is_empty() and tall.is_empty() and low_.is_empty(): return
	var tile := Node3D.new()
	var kinds := [["grass", short[0], 0], ["grass", short[1], 1], ["sedge", tall, 0]]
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
		mi.set_meta("stand", [[q[0], q[2]], q[1]]) # see thicket.gd
		tile.add_child(mi)
	tile.position = f.scene(corner)
	tiles[k] = tile
	f.outdoors.add_child(tile)
