class_name Land extends RefCounted
## The one source of truth for ground height: mesh, units, buildings and camps all ask here.
const CELL := 8.0
const NX := 600
const NZ := 450
const HX := 2400.0 # half extents
const HZ := 1800.0
const CG := 16.0   # coarse grid step for county lookups and the map image
const CGX := 301
const CGZ := 226

var n_base := FastNoiseLite.new()
var n_hill := FastNoiseLite.new()
var n_mtn := FastNoiseLite.new()
var n_warp := FastNoiseLite.new()
var h := PackedFloat32Array()      # (NX+1)*(NZ+1) final heights
var road := PackedFloat32Array()
var county := PackedByteArray()    # CGX*CGZ nearest county
var centers: PackedVector2Array

func _init(world_seed: int) -> void:
	for i in 4:
		var n: FastNoiseLite = [n_base, n_hill, n_mtn, n_warp][i]
		n.seed = world_seed + i * 101
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = [0.0011, 0.0045, 0.0016, 0.0035][i]
		n.fractal_octaves = [2, 3, 3, 2][i]

func raw(x: float, z: float) -> float:
	var v := 15.0 + n_base.get_noise_2d(x, z) * 24.0 + n_hill.get_noise_2d(x, z) * 9.0
	var m := n_mtn.get_noise_2d(x, z)
	if m > 0.18: v += pow((m - 0.18) * 2.0, 1.5) * 95.0
	var edge := maxf(absf(x) / HX, absf(z) / HZ) + n_warp.get_noise_2d(x, z) * 0.04
	return lerpf(v, -25.0, smoothstep(0.88, 1.0, edge))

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
	h.resize((NX + 1) * (NZ + 1))
	road.resize(h.size())
	for j in NZ + 1:
		for i in NX + 1: h[j * (NX + 1) + i] = raw(i * CELL - HX, j * CELL - HZ)
	for e in w.s.edges:
		var a: Vector2 = w.s.setts[e[0]].pos
		var b: Vector2 = w.s.setts[e[1]].pos
		var steps := int(a.distance_to(b) / 5.0)
		for k in steps + 1:
			var p := road_point(a, b, float(k) / steps)
			var ci := roundi((p.x + HX) / CELL)
			var cj := roundi((p.y + HZ) / CELL)
			for dj in range(-1, 2):
				for di in range(-1, 2):
					var id := clampi(cj + dj, 0, NZ) * (NX + 1) + clampi(ci + di, 0, NX)
					h[id] = maxf(h[id], 1.2)
					if di == 0 and dj == 0: road[id] = 1.0
	for t in w.s.setts: _flatten(t.pos, World.radius(t) * 1.3, World.radius(t) * 1.3 + 95.0)
	for p in w.s.pois: _flatten(p.pos, 18.0, 34.0)
	county.resize(CGX * CGZ)
	for j in CGZ:
		for i in CGX: county[j * CGX + i] = nearest_county(i * CG - HX, j * CG - HZ)

static func road_point(a: Vector2, b: Vector2, t: float) -> Vector2:
	var side := (b - a).orthogonal() * 0.07 * sin(t * TAU) * (1.0 if fmod(a.x + b.y, 2.0) > 1.0 else -1.0)
	return a.lerp(b, t) + side

func _flatten(c: Vector2, r0: float, r1: float) -> void:
	var level := maxf(raw(c.x, c.y), 3.0)
	var n := int(r1 / CELL) + 1
	var ci := roundi((c.x + HX) / CELL)
	var cj := roundi((c.y + HZ) / CELL)
	for j in range(maxi(cj - n, 0), mini(cj + n, NZ) + 1):
		for i in range(maxi(ci - n, 0), mini(ci + n, NX) + 1):
			var d := Vector2(i * CELL - HX, j * CELL - HZ).distance_to(c)
			var id := j * (NX + 1) + i
			h[id] = lerpf(level, h[id], smoothstep(r0, r1, d))

## Interpolates over the same two triangles the terrain mesh draws.
func ground(x: float, z: float) -> float:
	var fx := clampf((x + HX) / CELL, 0.0, NX - 0.001)
	var fz := clampf((z + HZ) / CELL, 0.0, NZ - 0.001)
	var i := int(fx)
	var j := int(fz)
	fx -= i
	fz -= j
	var o := j * (NX + 1) + i
	var h10 := h[o + 1]
	var h01 := h[o + NX + 1]
	if fx + fz < 1.0: return h[o] + (h10 - h[o]) * fx + (h01 - h[o]) * fz
	var h11 := h[o + NX + 2]
	return h11 + (h01 - h11) * (1.0 - fx) + (h10 - h11) * (1.0 - fz)

func county_at(x: float, z: float) -> int:
	return county[clampi(roundi((z + HZ) / CG), 0, CGZ - 1) * CGX + clampi(roundi((x + HX) / CG), 0, CGX - 1)]
