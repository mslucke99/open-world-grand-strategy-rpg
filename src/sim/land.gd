class_name Land extends RefCounted
## The one source of truth for ground height: mesh, units, buildings and camps all ask here.
const CELL := 8.0
const VERSION := 3 # 3: an island four times the area. Older saves keep the size they were made at.
const CGX := 301
const CGZ := 226
enum Biome { WATER, COAST, MARSH, MEADOW, WOODLAND, MOOR, HIGHLAND, SNOW }
const BIOME_NAMES := ["Water", "Sandy Coast", "Reed Marsh", "Meadow", "Woodland", "Heather Moor", "Rocky Highland", "Snowfield"]
const BIOME_COLORS := [
	Color(0.16, 0.28, 0.36), Color(0.77, 0.67, 0.46), Color(0.29, 0.37, 0.23),
	Color(0.54, 0.60, 0.30), Color(0.28, 0.43, 0.26), Color(0.52, 0.40, 0.42),
	Color(0.50, 0.48, 0.44), Color(0.84, 0.90, 0.93),
]
const BIOME_SPEED := [0.60, 0.90, 0.72, 1.0, 0.97, 0.91, 0.83, 0.79]

var n_base := FastNoiseLite.new()
var n_hill := FastNoiseLite.new()
var n_mtn := FastNoiseLite.new()
var n_warp := FastNoiseLite.new()
var n_moisture := FastNoiseLite.new()
var terrain_version: int
var nx := 600
var nz := 450
var hx := 2400.0   # half extents
var hz := 1800.0
var cg := 16.0     # coarse grid step for county lookups and the map image
var _bridge_cells := {}
var h := PackedFloat32Array()      # (nx+1)*(nz+1) final heights
var road := PackedFloat32Array()
var county := PackedByteArray()    # CGX*CGZ nearest county
var centers: PackedVector2Array
var rivers := []
var bridges := []
var _river_cells := {}

func _init(world_seed: int, version := VERSION) -> void:
	terrain_version = version
	if version >= 3:
		nx *= 2
		nz *= 2
		hx *= 2.0
		hz *= 2.0
		cg *= 2.0
	for i in 4:
		var n: FastNoiseLite = [n_base, n_hill, n_mtn, n_warp][i]
		n.seed = world_seed + i * 101
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = [0.0011, 0.0045, 0.0016, 0.0035][i]
		n.fractal_octaves = [2, 3, 3, 2][i]
	n_moisture.seed = world_seed + 499
	n_moisture.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n_moisture.frequency = 0.0019
	n_moisture.fractal_octaves = 2

func raw(x: float, z: float) -> float:
	var v := 15.0 + n_base.get_noise_2d(x, z) * 24.0 + n_hill.get_noise_2d(x, z) * 9.0
	var m := n_mtn.get_noise_2d(x, z)
	if m > 0.18: v += pow((m - 0.18) * 2.0, 1.5) * 95.0
	if terrain_version >= 1:
		var wet := n_moisture.get_noise_2d(x, z)
		var lowland := (1.0 - smoothstep(12.0, 23.0, v)) * smoothstep(0.05, 0.45, wet)
		v = lerpf(v, 2.0 + n_hill.get_noise_2d(x, z) * 7.0, lowland * 0.88)
		var ridge := smoothstep(0.31, 0.65, m)
		v += ridge * (12.0 + absf(n_warp.get_noise_2d(x, z)) * 21.0)
	if terrain_version >= 2:
		v += n_hill.get_noise_2d(x * 1.7 + 713.0, z * 1.7) * 7.0 + smoothstep(0.21, 0.52, m) * 19.0
	var edge := maxf(absf(x) / hx, absf(z) / hz) + n_warp.get_noise_2d(x, z) * 0.04
	return lerpf(v, -25.0, smoothstep(0.88, 1.0, edge))

func biome(x: float, z: float, height: float) -> Biome:
	if height < -0.5: return Biome.WATER
	var wet := n_moisture.get_noise_2d(x, z)
	var edge := maxf(absf(x) / hx, absf(z) / hz)
	if height < 4.5 and (edge > 0.76 or wet < 0.04): return Biome.COAST
	if height < 13.0 + wet * 10.0 and wet > 0.03: return Biome.MARSH
	if height > 62.0 + z * 16.2 / hz + wet * 8.0: return Biome.SNOW
	if height > 37.0 + wet * 10.0: return Biome.HIGHLAND
	if wet > 0.10: return Biome.WOODLAND
	if wet < -0.18: return Biome.MOOR
	return Biome.MEADOW

func biome_at(x: float, z: float) -> Biome:
	return biome(x, z, ground(x, z))

func has_road(x: float, z: float, margin := 0) -> bool:
	var i := roundi((x + hx) / CELL)
	var j := roundi((z + hz) / CELL)
	for dj in range(-margin, margin + 1):
		for di in range(-margin, margin + 1):
			if road[clampi(j + dj, 0, nz) * (nx + 1) + clampi(i + di, 0, nx)] > 0.0:
				return true
	return false

func nearest_county(x: float, z: float) -> int:
	var p := Vector2(x + n_warp.get_noise_2d(x, z) * 110.0, z + n_warp.get_noise_2d(x + 5000.0, z) * 110.0)
	var best := 0
	var bd := INF
	for i in centers.size():
		var d := centers[i].distance_squared_to(p)
		if d < bd:
			bd = d
			best = i
	return best

## Bakes heights (flattening towns, sites and roads) and the county grid. ~1s.
func bake(w: World) -> void:
	h.resize((nx + 1) * (nz + 1))
	road.resize(h.size())
	var rows := []
	rows.resize(nz + 1)
	var work := func(j: int) -> void:
		var line := PackedFloat32Array()
		line.resize(nx + 1)
		for i in nx + 1: line[i] = raw(i * CELL - hx, j * CELL - hz)
		rows[j] = line
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(work, nz + 1))
	h.clear()
	for line in rows: h.append_array(line)
	for e in w.s.edges:
		var a: Vector2 = w.s.setts[e[0]].pos
		var b: Vector2 = w.s.setts[e[1]].pos
		var steps := maxi(1, int(a.distance_to(b) / 5.0))
		for k in steps + 1:
			var p := road_point(a, b, float(k) / steps)
			var ci := roundi((p.x + hx) / CELL)
			var cj := roundi((p.y + hz) / CELL)
			for dj in range(-1, 2):
				for di in range(-1, 2):
					var id := clampi(cj + dj, 0, nz) * (nx + 1) + clampi(ci + di, 0, nx)
					h[id] = maxf(h[id], 1.2)
					if di == 0 and dj == 0: road[id] = 1.0
	for t in w.s.setts: _flatten(t.pos, World.radius(t) * 1.3, World.radius(t) * 1.3 + 95.0)
	for p in w.s.pois: _flatten(p.pos, 18.0, 34.0)
	_carve_waterways()
	county.resize(CGX * CGZ)
	for j in CGZ:
		for i in CGX: county[j * CGX + i] = nearest_county(i * cg - hx, j * cg - hz)

static func road_point(a: Vector2, b: Vector2, t: float) -> Vector2:
	var side := (b - a).orthogonal() * 0.07 * sin(t * TAU) * (1.0 if fmod(a.x + b.y, 2.0) > 1.0 else -1.0)
	return a.lerp(b, t) + side

func _flatten(c: Vector2, r0: float, r1: float) -> void:
	var level := maxf(raw(c.x, c.y), 3.0)
	var n := int(r1 / CELL) + 1
	var ci := roundi((c.x + hx) / CELL)
	var cj := roundi((c.y + hz) / CELL)
	for j in range(maxi(cj - n, 0), mini(cj + n, nz) + 1):
		for i in range(maxi(ci - n, 0), mini(ci + n, nx) + 1):
			var d := Vector2(i * CELL - hx, j * CELL - hz).distance_to(c)
			var id := j * (nx + 1) + i
			h[id] = lerpf(level, h[id], smoothstep(r0, r1, d))

## Interpolates over the same two triangles the terrain mesh draws.
func ground(x: float, z: float) -> float:
	var fx := clampf((x + hx) / CELL, 0.0, nx - 0.001)
	var fz := clampf((z + hz) / CELL, 0.0, nz - 0.001)
	var i := int(fx)
	var j := int(fz)
	fx -= i
	fz -= j
	var o := j * (nx + 1) + i
	var h10 := h[o + 1]
	var h01 := h[o + nx + 1]
	if fx + fz < 1.0: return h[o] + (h10 - h[o]) * fx + (h01 - h[o]) * fz
	var h11 := h[o + nx + 2]
	return h11 + (h01 - h11) * (1.0 - fx) + (h10 - h11) * (1.0 - fz)

func county_at(x: float, z: float) -> int:
	return county[clampi(roundi((z + hz) / cg), 0, CGZ - 1) * CGX + clampi(roundi((x + hx) / cg), 0, CGX - 1)]
## Builds streams from selected rural crossings, following rising ground upstream and valleys downstream.
func make_waterways(w: World) -> void:
	var choices := []
	for e in w.s.edges:
		var a: Vector2 = w.s.setts[e[0]].pos
		var b: Vector2 = w.s.setts[e[1]].pos
		var p := road_point(a, b, 0.5)
		var elevation := raw(p.x, p.y)
		if elevation < 5.0 or elevation > 52.0 or a.distance_to(b) < 270.0: continue
		choices.append({"pos": p, "normal": (b - a).normalized().orthogonal(), "rank": posmod(hash([w.s.seed, e[0], e[1], "river"]), 1009)})
	choices.sort_custom(func(a, b): return a.rank < b.rank)
	for pick in choices:
		if rivers.size() >= (16 if terrain_version >= 3 else 6): break
		if not river_at(pick.pos, 80.0).is_empty(): continue
		if rivers.any(func(r): return r.anchor.distance_to(pick.pos) < 485.0): continue
		var p: Vector2 = pick.pos
		var axis: Vector2 = pick.normal
		var left := p + axis * 52.0
		var right := p - axis * 52.0
		if raw(left.x, left.y) < raw(right.x, right.y): axis = -axis
		var upstream := _trace_stream(w, p, axis, 1.0)
		var downstream := _trace_stream(w, p, -axis, -1.0)
		if upstream.size() < 4 or downstream.size() < 4: continue
		upstream.reverse()
		var points := PackedVector2Array(upstream)
		points.append(p)
		points.append_array(PackedVector2Array(downstream))
		var levels := PackedFloat32Array()
		for point in points:
			var level := raw(point.x, point.y) - 0.9
			if not levels.is_empty(): level = minf(level, levels[-1] - 0.06)
			levels.append(level)
		var width: float = 7.0 + int(pick.rank) % 4
		rivers.append({"points": points, "levels": levels, "width": width, "anchor": p})
		for i in points.size() - 1:
			var segment := {"a": points[i], "b": points[i + 1], "y0": levels[i], "y1": levels[i + 1], "width": width}
			var lo := _stream_cell(segment.a.min(segment.b) - Vector2.ONE * 100.0)
			var hi := _stream_cell(segment.a.max(segment.b) + Vector2.ONE * 100.0)
			for x in range(lo.x, hi.x + 1):
				for z in range(lo.y, hi.y + 1): _river_cells.get_or_add(Vector2i(x, z), []).append(segment)
	_find_crossings(w)

func _trace_stream(w: World, start: Vector2, axis: Vector2, rise: float) -> Array:
	var out := []
	var p := start
	var previous := raw(p.x, p.y)
	for i in 16:
		var best := Vector2.INF
		var score := INF
		for turn in [0.0, -0.35, 0.35, -0.65, 0.65, -1.0, 1.0]:
			var q := p + axis.rotated(turn) * 32.0
			if absf(q.x) > hx - 45.0 or absf(q.y) > hz - 45.0: continue
			if not river_at(q, 26.0).is_empty(): continue
			if w.s.setts.any(func(t): return t.pos.distance_squared_to(q) < (World.radius(t) + 45.0) ** 2): continue
			if w.s.pois.any(func(site): return site.pos.distance_squared_to(q) < 30.0 ** 2): continue
			var hgt := raw(q.x, q.y)
			var change := (hgt - previous) * rise
			var rank := absf(change - 1.7) + absf(turn) * 1.4
			if change < -2.0: rank += 6.0
			if rank < score:
				best = q
				score = rank
		if best == Vector2.INF: break
		p = best
		previous = raw(p.x, p.y)
		out.append(p)
		if rise < 0.0 and previous < 0.4: break
	return out

func _find_crossings(w: World) -> void:
	for e in w.s.edges:
		var a: Vector2 = w.s.setts[e[0]].pos
		var b: Vector2 = w.s.setts[e[1]].pos
		var n := maxi(6, ceili(a.distance_to(b) / 13.0))
		var old := a
		for i in range(1, n + 1):
			var p := road_point(a, b, float(i) / n)
			for segment in _river_cells.get(_stream_cell(p), []):
				var cross_point: Variant = Geometry2D.segment_intersects_segment(old, p, segment.a, segment.b)
				if cross_point == null: continue
				var center: Vector2 = cross_point
				if not bridges.is_empty() and bridges.any(func(q): return q.pos.distance_to(center) < 32.0): continue
				var direction := (p - old).normalized()
				var bank: Vector2 = (segment.b - segment.a).normalized()
				var length := clampf((segment.width + 7.0) / maxf(absf(direction.cross(bank)), 0.25), 16.0, 52.0)
				var left := center - direction * length
				var right := center + direction * length
				var river_y: float = river_at(center).level
				var center_y := maxf(raw(center.x, center.y) + 0.6, river_y + 2.65)
				var origin_y := clampf(raw(left.x, left.y) + 0.55, center_y - length * 0.24, center_y + length * 0.24)
				var end_y := clampf(raw(right.x, right.y) + 0.55, center_y - length * 0.24, center_y + length * 0.24)
				var middle := maxf((origin_y + end_y) * 0.5, river_y + 2.65)
				var grade := (end_y - origin_y) / (length * 2.0)
				var near_bank := center - direction * (length + 13.0) + direction.orthogonal() * 12.0
				for bx in range(-1, 2):
					for bz in range(-1, 2): _bridge_cells.get_or_add(_stream_cell(center) + Vector2i(bx, bz), []).append(bridges.size())
				bridges.append({"pos": center, "post": near_bank, "dir": direction, "half": length, "height": middle, "grade": grade, "edge": Vector2i(e[0], e[1])})
			old = p

static func _stream_cell(p: Vector2) -> Vector2i: return Vector2i(floori(p.x / 64.0), floori(p.y / 64.0))

func river_at(p: Vector2, extra := 0.0) -> Dictionary:
	var best := INF
	var result := {}
	for segment in _river_cells.get(_stream_cell(p), []):
		var q := Geometry2D.get_closest_point_to_segment(p, segment.a, segment.b)
		var d := p.distance_to(q)
		if d < best and d <= segment.width + extra:
			best = d
			result = {"distance": d, "width": segment.width, "level": lerpf(segment.y0, segment.y1, segment.a.distance_to(q) / segment.a.distance_to(segment.b))}
	return result

func bridge_height(p: Vector2) -> float:
	for id in _bridge_cells.get(_stream_cell(p), []):
		var q: Dictionary = bridges[id]
		var offset: Vector2 = p - q.pos
		if absf(offset.dot(q.dir)) <= q.half + 0.2 and absf(offset.cross(q.dir)) <= 4.4: return q.height + offset.dot(q.dir) * q.grade
	return -INF

func _carve_waterways() -> void:
	var touched := {}
	for river in rivers:
		var width: float = river.width
		var pad := Vector2.ONE * (width + 14.0)
		for p in river.points:
			var lo: Vector2 = (p - pad - Vector2.ONE * 20.0 + Vector2(hx, hz)) / CELL
			var hi: Vector2 = (p + pad + Vector2.ONE * 20.0 + Vector2(hx, hz)) / CELL
			for i in range(maxi(int(lo.x), 0), mini(ceili(hi.x), nx) + 1):
				for j in range(maxi(int(lo.y), 0), mini(ceili(hi.y), nz) + 1):
					var id := j * (nx + 1) + i
					if touched.has(id): continue
					touched[id] = true
					var stream := river_at(Vector2(i * CELL - hx, j * CELL - hz), 13.0)
					if stream.is_empty(): continue
					var blend := 1.0 - smoothstep(stream.width - 1.0, stream.width + 13.0, stream.distance)
					h[id] = lerpf(h[id], minf(h[id], stream.level - 2.0), blend)
	for bridge in bridges:
		var extent: float = bridge.half + 40.0
		var ci := roundi((bridge.pos.x + hx) / CELL)
		var cj := roundi((bridge.pos.y + hz) / CELL)
		var steps := ceili(extent / CELL)
		for i in range(maxi(ci - steps, 0), mini(ci + steps, nx) + 1):
			for j in range(maxi(cj - steps, 0), mini(cj + steps, nz) + 1):
				var local: Vector2 = Vector2(i * CELL - hx, j * CELL - hz) - bridge.pos
				var along: float = local.dot(bridge.dir)
				var across: float = absf(local.cross(bridge.dir))
				var distance: float = absf(along) - bridge.half
				if across > 19.0 or distance > 36.0: continue
				var id := j * (nx + 1) + i
				var deck: float = bridge.height + along * bridge.grade
				var bank := 1.0 - smoothstep(6.0, 19.0, across)
				var shoulder := 1.0 - smoothstep(4.0, 36.0, distance)
				if distance < -6.0:
					if across < 9.0: h[id] = minf(h[id], deck - 0.8)
				else:
					h[id] = lerpf(h[id], deck - 0.29, bank * shoulder)
