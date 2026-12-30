class_name Land extends RefCounted
## The one source of truth for ground height: mesh, units, buildings and camps all ask here.
const CELL := 8.0
const DEEPEST := 9.0    # how far a stream may cut down through a rise before it ends there instead
const WATER_STEPS := 4 # samples along each 32 m stream segment
const VERSION := 3 # 3: an island four times the area. Older saves keep the size they were made at.
const CGX := 301
const CGZ := 226
const TILE := 64            # cells along one side of a tile: 512 m
## The sizes a new world comes in. `scale` is how much further apart things lie than on the first island.
const SIZES := [
	{"name": "Vale", "hx": 4800.0, "hz": 3600.0, "scale": 1.0},
	{"name": "March", "hx": 10000.0, "hz": 7500.0, "scale": 3.9},
	{"name": "Kingdom", "hx": 20000.0, "hz": 15000.0, "scale": 4.17},
]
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
var scale := 1.0
var _bridge_cells := {}
# Final heights are made a tile at a time, when somebody first asks. Every step touches one point at a time and looks only at
# what lies near it, so a tile comes out the same whenever, and in whatever order, it is made.
var tnx := 0
var tnz := 0
var _tiles := []            # tnx*tnz, each null or [heights, roads] of (TILE+1)^2 points
var _making := {}           # tile -> WorkerThreadPool task
var _made := {}             # tile -> result, handed over by the task
var _lock := Mutex.new()
var _near_tile := []        # tile -> {edges, flats, bridges}: what shapes the ground there
var county := PackedByteArray()    # CGX*CGZ nearest county
var centers: PackedVector2Array
var rivers := []
var bridges := []
var flood := PackedFloat32Array() # how far each river stands above its usual level, 0 to 1.6
var _river_cells := {}

func _init(world_seed: int, version := VERSION, size := 0) -> void:
	terrain_version = version
	if version >= 3:
		hx = SIZES[size].hx
		hz = SIZES[size].hz
		scale = SIZES[size].scale
		nx = roundi(hx * 2.0 / CELL)
		nz = roundi(hz * 2.0 / CELL)
		cg = hx * 2.0 / (CGX - 1)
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

func built() -> bool: return not _tiles.is_empty() # is there ground yet? The war can be thought through without any
func has_road(x: float, z: float, margin := 0) -> bool:
	var i := roundi((x + hx) / CELL)
	var j := roundi((z + hz) / CELL)
	for dj in range(-margin, margin + 1):
		for di in range(-margin, margin + 1):
			if road_at(clampi(i + di, 0, nx), clampi(j + dj, 0, nz)) > 0.0:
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

## Notes what shapes the ground where, and fills the coarse county grid. The heights themselves are made on demand.
func bake(w: World) -> void:
	tnx = ceili(float(nx + 1) / TILE)
	tnz = ceili(float(nz + 1) / TILE)
	_tiles.clear()
	_tiles.resize(tnx * tnz)
	_near_tile.clear()
	for i in tnx * tnz: _near_tile.append({"edges": [], "flats": [], "bridges": [], "spurs": [], "ways": [], "mounds": [], "stairs": []})
	for e in w.s.edges:
		var a: Vector2 = w.s.setts[e[0]].pos
		var b: Vector2 = w.s.setts[e[1]].pos
		_note("edges", [a, b], a.min(b), a.max(b), a.distance_to(b) * 0.08 + CELL * 2.0)
		var line := _way(w, w.s.setts[e[0]], w.s.setts[e[1]])
		var box := Rect2(line[0], Vector2.ZERO)
		for p in line: box = box.expand(p)
		_note("ways", line, box.position, box.end, CELL * 4.0)
	for t in w.s.setts:
		_note_flat(t.pos, World.radius(t) * 1.3, World.radius(t) * 1.3 + 95.0)
		if Crowns.built(w, t) != "": _note("mounds", [t.pos, float(t.id), World.radius(t)], t.pos, t.pos, World.radius(t) + CELL * 2.0)
	for p in w.s.pois: _note_flat(p.pos, 18.0, 34.0)
	for q in bridges: _note("bridges", q, q.pos, q.pos, q.half + 40.0 + CELL * 2.0)
	if not w.s.get("stairs", {}).is_empty(): _note("stairs", {"pos": w.s.stairs.pos, "dir": w.s.stairs.dir}, w.s.stairs.pos, w.s.stairs.pos, 460.0) # on the far shore: see Soundings
	var lines := []
	lines.resize(CGZ)
	var work := func(j: int) -> void:
		var line := PackedByteArray()
		line.resize(CGX)
		for i in CGX: line[i] = nearest_county(i * cg - hx, j * cg - hz)
		lines[j] = line
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(work, CGZ))
	county.clear()
	for line in lines: county.append_array(line)

## A road as it is drawn. At a walled place it leaves the straight way and bends to the nearest gate.
func _way(w: World, from: Dictionary, to: Dictionary) -> PackedVector2Array:
	var steps := maxi(2, int(from.pos.distance_to(to.pos) / 9.0))
	var line := PackedVector2Array()
	for k in steps + 1: line.append(road_point(from.pos, to.pos, float(k) / steps))
	for t in [from, to]:
		line.reverse() # the end is the end to work at
		if t.type == 0: continue
		var here: Vector2 = t.pos
		var rad := World.radius(t)
		var off := rad + 40.0
		for q in bridges:
			if q.edge.x in [from.id, to.id] and q.edge.y in [from.id, to.id] and q.pos.distance_to(here) < off + q.half + 10.0: off = maxf(q.pos.distance_to(here) - q.half - 3.0, rad + 5.0)
		while line.size() > 2 and line[-1].distance_to(here) < off: line.remove_at(line.size() - 1)
		var meet := line[-1]
		var out := Vector2.from_angle(t.id)
		for g in 4:
			var d := Vector2.from_angle(g * PI / 2 + t.id)
			if d.dot(meet - here) > out.dot(meet - here): out = d
		var bend := here + out * (rad + 14.0)
		var gate := here + out * (rad - 1.0)
		for k in range(1, 7): line.append(meet.bezier_interpolate(meet.lerp(bend, 0.6), bend, gate, k / 6.0))
		_note("spurs", [meet, bend], meet.min(bend), meet.max(bend), CELL * 3.0)
		_note("spurs", [bend, gate], bend.min(gate), bend.max(gate), CELL * 3.0)
	return line

## A capital has an up and a down. Its citadel stands on a hill inside the walls: a long slope towards the square, and a bank behind. q: from the middle of the place.
const HILL := 8.0
static func mound(q: Vector2, turn: float, rad: float) -> float:
	var up := clampf((57.0 - q.distance_to(Vector2.from_angle(turn + PI / 4) * rad * 0.66)) / 37.0, 0.0, 1.0)
	return 0.0 if up <= 0.0 else HILL * lerpf(up, smoothstep(0.0, 1.0, up), 0.45) * (1.0 - smoothstep(rad - 21.0, rad - 12.0, q.length()))

func near_spur(p: Vector2, wide: float) -> bool: # is this on the way to somebody's gate
	var ti := clampi(floori((p.x + hx) / (CELL * TILE)), 0, tnx - 1)
	var tj := clampi(floori((p.y + hz) / (CELL * TILE)), 0, tnz - 1)
	return _near_tile[tj * tnx + ti].spurs.any(func(s): return Geometry2D.get_closest_point_to_segment(p, s[0], s[1]).distance_to(p) < wide)

func _note(kind: String, what: Variant, lo: Vector2, hi: Vector2, pad: float) -> void:
	var size := CELL * TILE
	for tj in range(maxi(floori((lo.y - pad + hz) / size), 0), mini(floori((hi.y + pad + hz) / size), tnz - 1) + 1):
		for ti in range(maxi(floori((lo.x - pad + hx) / size), 0), mini(floori((hi.x + pad + hx) / size), tnx - 1) + 1):
			_near_tile[tj * tnx + ti][kind].append(what)

func _note_flat(c: Vector2, r0: float, r1: float) -> void: _note("flats", [c, r0, r1, maxf(raw(c.x, c.y), 3.0)], c, c, r1 + CELL * 2.0)

func _make_tile(id: int) -> Array:
	var i0 := (id % tnx) * TILE
	var j0 := (id / tnx) * TILE
	var w := TILE + 1
	var h := PackedFloat32Array()
	var road := PackedFloat32Array()
	h.resize(w * w)
	road.resize(w * w)
	for j in w:
		for i in w: h[j * w + i] = raw((i0 + i) * CELL - hx, (j0 + j) * CELL - hz)
	var near: Dictionary = _near_tile[id]
	for e in near.edges:
		var steps := maxi(1, int(e[0].distance_to(e[1]) / 5.0))
		for k in steps + 1:
			var p := road_point(e[0], e[1], float(k) / steps)
			var ci := roundi((p.x + hx) / CELL) - i0
			var cj := roundi((p.y + hz) / CELL) - j0
			if ci < -1 or cj < -1 or ci > w or cj > w: continue
			for j in range(maxi(cj - 1, 0), mini(cj + 1, TILE) + 1):
				for i in range(maxi(ci - 1, 0), mini(ci + 1, TILE) + 1): h[j * w + i] = maxf(h[j * w + i], 1.2)
			if ci >= 0 and cj >= 0 and ci < w and cj < w: road[cj * w + ci] = 1.0
	for f in near.flats:
		var c: Vector2 = f[0]
		var n := int(f[2] / CELL) + 1
		var ci := roundi((c.x + hx) / CELL) - i0
		var cj := roundi((c.y + hz) / CELL) - j0
		for j in range(maxi(cj - n, 0), mini(cj + n, TILE) + 1):
			for i in range(maxi(ci - n, 0), mini(ci + n, TILE) + 1):
				var d := Vector2((i0 + i) * CELL - hx, (j0 + j) * CELL - hz).distance_to(c)
				h[j * w + i] = lerpf(f[3], h[j * w + i], smoothstep(f[1], f[2], d))
	for m in near.mounds:
		var c: Vector2 = m[0]
		var n := int(m[2] / CELL) + 1
		var ci := roundi((c.x + hx) / CELL) - i0
		var cj := roundi((c.y + hz) / CELL) - j0
		for j in range(maxi(cj - n, 0), mini(cj + n, TILE) + 1):
			for i in range(maxi(ci - n, 0), mini(ci + n, TILE) + 1): h[j * w + i] += mound(Vector2((i0 + i) * CELL - hx, (j0 + j) * CELL - hz) - c, m[1], m[2])
	for s in near.stairs:
		for j in w:
			for i in w: h[j * w + i] = Soundings.ground(Soundings.to(s, Vector2((i0 + i) * CELL - hx, (j0 + j) * CELL - hz)), h[j * w + i])
	_carve_waterways(h, i0, j0, near.bridges)
	return [h, road]

func _tile(id: int) -> Array:
	var t: Variant = _tiles[id]
	if t != null: return t
	if _making.has(id):
		WorkerThreadPool.wait_for_task_completion(_making[id])
		_collect(id)
	else: _tiles[id] = _make_tile(id)
	return _tiles[id]

func _collect(id: int) -> void:
	_making.erase(id)
	_lock.lock()
	_tiles[id] = _made[id]
	_made.erase(id)
	_lock.unlock()

func _task(id: int) -> void:
	var t := _make_tile(id)
	_lock.lock()
	_made[id] = t
	_lock.unlock()

## Has the ground within `reach` of a point made in the background, and lets go of what lies far behind.
func prepare(p: Vector2, reach: float) -> void:
	for id in _making.keys():
		if WorkerThreadPool.is_task_completed(_making[id]):
			WorkerThreadPool.wait_for_task_completion(_making[id])
			_collect(id)
	var size := CELL * TILE
	var at := (p + Vector2(hx, hz)) / size
	var n := ceili(reach / size)
	for tj in range(maxi(int(at.y) - n, 0), mini(int(at.y) + n, tnz - 1) + 1):
		for ti in range(maxi(int(at.x) - n, 0), mini(int(at.x) + n, tnx - 1) + 1):
			var id := tj * tnx + ti
			if _tiles[id] == null and not _making.has(id):
				var me := self # the job holds on to this land until it is done
				_making[id] = WorkerThreadPool.add_task(func(): me._task(id))
	if scale > 1.0:
		for id in _tiles.size():
			if _tiles[id] != null and Vector2(id % tnx + 0.5, id / tnx + 0.5).distance_to(at) > n + 5.0: _tiles[id] = null

## Waits for every tile still being made. Call it before letting go of a land that prepare() was used on.
func finish() -> void:
	for id in _making.keys():
		WorkerThreadPool.wait_for_task_completion(_making[id])
		_collect(id)

func height_at(i: int, j: int) -> float:
	i = mini(i, nx)
	j = mini(j, nz)
	return _tile((j / TILE) * tnx + i / TILE)[0][(j % TILE) * (TILE + 1) + i % TILE]

func road_at(i: int, j: int) -> float: return _tile((j / TILE) * tnx + i / TILE)[1][(j % TILE) * (TILE + 1) + i % TILE]

## For the eye only: on w by w points of the grid, how far each lies to one side of the nearest road, and how sure it is that only one road is near.
func lanes(i0: int, j0: int, w: int) -> PackedVector2Array:
	const REACH := 24.0
	var out := PackedVector2Array()
	out.resize(w * w)
	var lo := Vector2(i0 * CELL - hx, j0 * CELL - hz)
	var box := Rect2(lo, Vector2.ONE * (w - 1) * CELL).grow(REACH)
	var roads := []
	for tj in range(maxi(floori((box.position.y + hz) / (CELL * TILE)), 0), mini(floori((box.end.y + hz) / (CELL * TILE)), tnz - 1) + 1):
		for ti in range(maxi(floori((box.position.x + hx) / (CELL * TILE)), 0), mini(floori((box.end.x + hx) / (CELL * TILE)), tnx - 1) + 1):
			for line in _near_tile[tj * tnx + ti].ways: if not roads.has(line): roads.append(line)
	var best := PackedFloat32Array()
	best.resize(w * w)
	best.fill(99.0)
	var second := best.duplicate()
	var side := best.duplicate()
	for line: PackedVector2Array in roads:
		var near := PackedFloat32Array()
		for k in range(1, line.size()):
			var a := line[k - 1]
			var p := line[k]
			if not box.has_point(a) and not box.has_point(p): continue
			if near.is_empty():
				near.resize(w * w)
				near.fill(99.0)
			var dir := p - a
			var len2 := maxf(dir.length_squared(), 0.01)
			var from := ((a.min(p) - lo - Vector2.ONE * REACH) / CELL).ceil()
			var till := ((a.max(p) - lo + Vector2.ONE * REACH) / CELL).floor()
			for j in range(maxi(int(from.y), 0), mini(int(till.y), w - 1) + 1):
				for i in range(maxi(int(from.x), 0), mini(int(till.x), w - 1) + 1):
					var q := lo + Vector2(i, j) * CELL - a
					var d := q.distance_to(dir * clampf(q.dot(dir) / len2, 0.0, 1.0))
					var o := j * w + i
					if d >= absf(near[o]): continue
					near[o] = d if dir.cross(q) >= 0.0 else -d
		for o in near.size():
			var d := absf(near[o])
			if d < best[o]:
				second[o] = best[o]
				best[o] = d
				side[o] = near[o]
			elif d < second[o]: second[o] = d
	for o in w * w: out[o] = Vector2(clampf(side[o], -REACH, REACH), (1.0 - smoothstep(11.3, 12.7, best[o])) * smoothstep(13.0, 21.0, second[o]))
	return out

static func road_point(a: Vector2, b: Vector2, t: float) -> Vector2:
	var side := (b - a).orthogonal() * 0.07 * sin(t * TAU) * (1.0 if fmod(a.x + b.y, 2.0) > 1.0 else -1.0)
	return a.lerp(b, t) + side

## Light and shade for the map, from the lie of the land before anyone built on it: no tile has to be made for this. -1 is water.
func relief() -> PackedFloat32Array:
	var lines := []
	lines.resize(CGZ)
	var n := 1 if scale <= 1.0 else 3 # on wide maps a cell is many hills across, and one look at it says little
	var work := func(j: int) -> void:
		var line := PackedFloat32Array()
		line.resize(CGX * 2)
		for i in CGX:
			var h := 0.0
			var next := 0.0
			for q in n * n:
				var x := (i + float(q % n) / n) * cg - hx
				var z := (j + float(q / n) / n) * cg - hz
				h += raw(x, z) / (n * n)
				if n == 1: next = raw(x + 12.0, z + 12.0)
			line[i] = -1.0 if h < -0.5 or not river_at(Vector2(i * cg - hx, j * cg - hz), cg * 0.3).is_empty() else h
			line[CGX + i] = next
		lines[j] = line
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(work, CGZ))
	var out := PackedFloat32Array()
	out.resize(CGX * CGZ)
	for j in CGZ:
		for i in CGX:
			var h: float = lines[j][i]
			var drop: float = h - lines[j][CGX + i] if n == 1 else (h - maxf(lines[mini(j + 1, CGZ - 1)][mini(i + 1, CGX - 1)], 0.0)) * 0.35
			out[j * CGX + i] = h if h == -1.0 else clampf(0.86 + drop * 0.045 + h * 0.0015, 0.5, 1.3)
	return out

func rough_biome(x: float, z: float) -> Biome: return biome(x, z, raw(x, z))

## Interpolates over the same two triangles the terrain mesh draws.
func ground(x: float, z: float) -> float:
	var fx := clampf((x + hx) / CELL, 0.0, nx - 0.001)
	var fz := clampf((z + hz) / CELL, 0.0, nz - 0.001)
	var i := int(fx)
	var j := int(fz)
	fx -= i
	fz -= j
	var id := (j >> 6) * tnx + (i >> 6)
	var t: Variant = _tiles[id]
	var h: PackedFloat32Array = t[0] if t != null else _tile(id)[0]
	var o := (j & 63) * (TILE + 1) + (i & 63)
	var h10 := h[o + 1]
	var h01 := h[o + TILE + 1]
	if fx + fz < 1.0: return h[o] + (h10 - h[o]) * fx + (h01 - h[o]) * fz
	var h11 := h[o + TILE + 2]
	return h11 + (h01 - h11) * (1.0 - fx) + (h10 - h11) * (1.0 - fz)

func county_at(x: float, z: float) -> int:
	if cg > 40.0: return nearest_county(x, z) # the grid is too coarse to stand on
	return county[clampi(roundi((z + hz) / cg), 0, CGZ - 1) * CGX + clampi(roundi((x + hx) / cg), 0, CGX - 1)]

## Builds streams from selected rural crossings, following rising ground upstream and valleys downstream.
func make_waterways(w: World) -> void:
	var choices := []
	for e in w.s.edges.slice(0, w.s.get("first_roads", w.s.edges.size())): # a road laid later moves no river
		var a: Vector2 = w.s.setts[e[0]].pos
		var b: Vector2 = w.s.setts[e[1]].pos
		var p := road_point(a, b, 0.5)
		var elevation := raw(p.x, p.y)
		if elevation < 5.0 or elevation > 52.0 or a.distance_to(b) < 270.0: continue
		choices.append({"pos": p, "normal": (b - a).normalized().orthogonal(), "rank": posmod(hash([w.s.seed, e[0], e[1], "river"]), 1009)})
	choices.sort_custom(func(a, b): return a.rank < b.rank)
	for pick in choices:
		if rivers.size() >= (6 if terrain_version < 3 else 16 if scale <= 1.0 else roundi(hx * 0.0024)): break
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
		var width: float = 7.0 + int(pick.rank) % 4
		var profile := _stream_profile(points, width)
		var levels := PackedFloat32Array()
		for i in points.size(): levels.append(profile[i * WATER_STEPS])
		rivers.append({"points": points, "levels": levels, "profile": profile, "width": width, "anchor": p})
		for i in points.size() - 1:
			var segment := {"a": points[i], "b": points[i + 1], "levels": profile.slice(i * WATER_STEPS, (i + 1) * WATER_STEPS + 1), "foot": profile.slice(i * WATER_STEPS, (i + 1) * WATER_STEPS + 3), "width": width, "river": rivers.size() - 1}
			var lo := _stream_cell(segment.a.min(segment.b) - Vector2.ONE * 100.0)
			var hi := _stream_cell(segment.a.max(segment.b) + Vector2.ONE * 100.0)
			for x in range(lo.x, hi.x + 1):
				for z in range(lo.y, hi.y + 1): _river_cells.get_or_add(Vector2i(x, z), []).append(segment)
	_find_crossings(w)

## Keep the water below the downhill bank as well as the middle of the channel.
## Carving, wading and the visible river all use this downhill profile.
func _stream_profile(points: PackedVector2Array, width: float) -> PackedFloat32Array:
	var profile := PackedFloat32Array()
	var previous := INF
	for i in (points.size() - 1) * WATER_STEPS + 1:
		var segment := mini(i / WATER_STEPS, points.size() - 2)
		var fraction := float(i - segment * WATER_STEPS) / WATER_STEPS
		var a := points[segment]
		var b := points[segment + 1]
		var point := a.lerp(b, fraction)
		var across := a.direction_to(b).orthogonal() * (width + CELL * 0.5)
		var left := point + across
		var right := point - across
		var level := minf(raw(point.x, point.y), minf(raw(left.x, left.y), raw(right.x, right.y))) - 0.9
		previous = minf(level, previous - 0.06 / WATER_STEPS)
		profile.append(previous)
	return profile

func _trace_stream(w: World, start: Vector2, axis: Vector2, rise: float) -> Array:
	var out := []
	var p := start
	var was := 0.0 # the last turn, so that it winds and never doubles back
	var reached := raw(p.x, p.y) # the lowest ground passed on the way down, or the highest on the way up: the water has to follow it
	for i in 16:
		var best := Vector2.INF
		var score := INF
		var bend := 0.0
		for turn: float in [0.0, -0.35, 0.35, -0.65, 0.65, -1.0, 1.0]:
			if absf(turn - was) > 0.8: continue
			var q := p + axis.rotated(turn) * 32.0
			if absf(q.x) > hx - 45.0 or absf(q.y) > hz - 45.0: continue
			if not river_at(q, 26.0).is_empty(): continue
			if w.s.setts.any(func(t): return t.pos.distance_squared_to(q) < (World.radius(t) + 45.0) ** 2): continue
			if w.s.pois.any(func(site): return site.pos.distance_squared_to(q) < 30.0 ** 2): continue
			var hgt := raw(q.x, q.y)
			var change := (hgt - reached) * rise
			if change < -DEEPEST: continue
			var rank := absf(change - 1.7) + absf(turn) * 1.4
			if change < -2.0: rank += 6.0
			if rank < score:
				best = q
				score = rank
				bend = turn
		if best == Vector2.INF: break
		p = best
		was = bend
		var here := raw(p.x, p.y)
		reached = maxf(reached, here) if rise > 0.0 else minf(reached, here)
		out.append(p)
		if rise < 0.0 and here < 0.4: break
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
			var offset: float = segment.a.distance_to(q) / segment.a.distance_to(segment.b) * WATER_STEPS
			var i := mini(int(offset), WATER_STEPS - 1)
			var level := lerpf(segment.levels[i], segment.levels[i + 1], offset - i)
			result = {"distance": d, "width": segment.width, "river": segment.river, "point": q, "level": level, "foot": segment.foot[mini(ceili(offset) + 1, segment.foot.size() - 1)]}
	return result

const RISE := 1.1            # metres of water at the top of the banks
func stream_dir(p: Vector2) -> Vector2: # which way the water runs here
	var best := Vector2.ZERO
	var bd := INF
	for q in _river_cells.get(_stream_cell(p), []):
		var d := Geometry2D.get_closest_point_to_segment(p, q.a, q.b).distance_to(p)
		if d < bd:
			bd = d
			best = (q.b - q.a).normalized()
	return best

func water_at(p: Vector2) -> Dictionary: # the river as it stands today
	var q := river_at(p)
	if not q.is_empty() and q.river < flood.size():
		q["high"] = flood[q.river]
		q.level += flood[q.river] * RISE
	return q

func bridge_height(p: Vector2) -> float:
	for id in _bridge_cells.get(_stream_cell(p), []):
		var q: Dictionary = bridges[id]
		if q.get("gone", false): continue
		var offset: Vector2 = p - q.pos
		if absf(offset.dot(q.dir)) <= q.half + 0.2 and absf(offset.cross(q.dir)) <= 4.4: return q.height + offset.dot(q.dir) * q.grade
	return -INF

func _carve_waterways(h: PackedFloat32Array, i0: int, j0: int, near: Array) -> void: # in the tile whose corner is i0, j0
	var w := TILE + 1
	var corner := _stream_cell(Vector2(i0 * CELL - hx, j0 * CELL - hz))
	for cx in range(corner.x, corner.x + 10): # only where a stream runs
		for cz in range(corner.y, corner.y + 10):
			if not _river_cells.has(Vector2i(cx, cz)): continue
			for i in range(maxi(ceili((cx * 64.0 + hx) / CELL) - i0, 0), mini(ceili(((cx + 1) * 64.0 + hx) / CELL) - i0, w)):
				for j in range(maxi(ceili((cz * 64.0 + hz) / CELL) - j0, 0), mini(ceili(((cz + 1) * 64.0 + hz) / CELL) - j0, w)):
					var stream := river_at(Vector2((i0 + i) * CELL - hx, (j0 + j) * CELL - hz), 18.0)
					if stream.is_empty(): continue
					var id := j * w + i
					var shoulder: float = stream.width + CELL * 0.5
					var blend := 1.0 - smoothstep(shoulder, shoulder + 14.0, stream.distance)
					var bank := smoothstep(stream.width - 3.0, shoulder, stream.distance)
					var bed := minf(h[id], stream.foot - 2.2) # as deep as the water a little further down, or rock stands out of the foot of a fall
					var rim := maxf(h[id], stream.level + RISE * 1.6) if stream.level > 0.0 else h[id]
					h[id] = lerpf(h[id], lerpf(bed, rim, bank), blend)
	for bridge in near:
		var extent: float = bridge.half + 40.0
		var ci := roundi((bridge.pos.x + hx) / CELL) - i0
		var cj := roundi((bridge.pos.y + hz) / CELL) - j0
		var steps := ceili(extent / CELL)
		for i in range(maxi(ci - steps, 0), mini(ci + steps, TILE) + 1):
			for j in range(maxi(cj - steps, 0), mini(cj + steps, TILE) + 1):
				var local: Vector2 = Vector2((i0 + i) * CELL - hx, (j0 + j) * CELL - hz) - bridge.pos
				var along: float = local.dot(bridge.dir)
				var across: float = absf(local.cross(bridge.dir))
				var distance: float = absf(along) - bridge.half
				if across > 19.0 or distance > 36.0: continue
				var id := j * w + i
				var deck: float = bridge.height + along * bridge.grade
				var bank := 1.0 - smoothstep(6.0, 19.0, across)
				var shoulder := 1.0 - smoothstep(4.0, 36.0, distance)
				if distance < -6.0:
					if across < 9.0: h[id] = minf(h[id], deck - 0.8)
				else:
					var stream := river_at(local + bridge.pos, 6.0) # the ramp stops at the water where the stream comes back beside the road
					var dry := 1.0 if stream.is_empty() else maxf(smoothstep(stream.width, stream.width + 6.0, stream.distance), (1.0 - smoothstep(0.0, 8.0, distance)) * (1.0 - smoothstep(6.0, 11.0, across)))
					h[id] = lerpf(h[id], deck - 0.29, bank * shoulder * dry)
