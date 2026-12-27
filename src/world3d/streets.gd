class_name Streets extends RefCounted
## The ways inside a town: paved from the gates to the square, trodden from every doorstep to the nearest of them. Nothing here stands in anybody's way.
var t: Town
var ways: Array = []       # [from, to] of what is laid, on the flat
var _r := RandomNumberGenerator.new()

func _init(town: Town) -> void: t = town

func lay(size: int, ring: float, rad: float) -> void:
	_r.seed = hash([G.world.s.seed, t.t.id, "streets"])
	var square := 10.0 + size * 2.0
	var outs: Array[Vector2] = []
	if size > 0: for g in 4: outs.append(Vector2.from_angle(g * PI / 2 + t.t.id))
	else: for e in G.world.s.edges: if t.t.id in e: outs.append(t.t.pos.direction_to(G.world.s.setts[e[1] if e[0] == t.t.id else e[0]].pos))
	for d in outs:
		var half: float = [1.5, 2.1, 2.7][size]
		var end := rad + (1.5 if size > 0 else -2.0)
		if size == 0: # a village grew as it liked: the way stops where a house stands in it
			while end > square and not _clear(d * square, d * end, 0.4): end -= 4.0
			if end < square + 4.0: continue
		_strip(d * (square - 0.6), d * end, half, size > 0, 0.055)
		ways.append([d * square, d * end])
		if size > 0: _furnish(d, half, ring, rad, size)
	for srv in t.services: # an apron from the square to the shop's door
		var p := Vector2(srv.pos.x - t._org.x, srv.pos.z - t._org.z)
		_strip(p.normalized() * (square - 0.6), p.normalized() * (ring - 3.0), 1.7, size > 0, 0.045)
	var doors := []
	for h in t.houses:
		var face := Vector2(sin(h[2]), cos(h[2]))
		var foot := Vector2(h[0].x, h[0].z)
		if foot.length() < ring + 5.0: continue # the great houses on the square
		doors.append([foot + face * (h[1].z * 0.5 + 0.2), face, foot])
	doors.sort_custom(func(a, b): return a[0].length_squared() < b[0].length_squared())
	for q in doors:
		var from: Vector2 = q[0] + q[1] * 1.7
		var best := Vector2.INF
		var goals := ways.map(func(w): return Geometry2D.get_closest_point_to_segment(from, w[0], w[1]))
		goals.append(from.normalized() * square)
		for goal in goals:
			if goal.distance_to(from) < best.distance_to(from) and _clear(from, goal, 0.7, q[2]): best = goal
		if best == Vector2.INF or best.distance_to(from) > 34.0: continue
		_strip(q[0], from, 0.62, false, 0.030)
		_strip(from, best, 0.62, false, 0.030)
		ways.append([from, best])

func _clear(a: Vector2, z: Vector2, wide: float, own := Vector2.INF) -> bool:
	for h in t.houses:
		var foot := Vector2(h[0].x, h[0].z)
		if foot.distance_squared_to(own) < 0.1: continue
		if Geometry2D.get_closest_point_to_segment(foot, a, z).distance_to(foot) < maxf(h[1].x, h[1].z) * 0.60 + wide: return false
	return true

## A band of paving or trodden earth. Its edge wanders, as the edges of such things do.
func _strip(a: Vector2, z: Vector2, half: float, stone: bool, y: float) -> void:
	var highland: bool = t.style == RegionalArt.Style.HIGHLAND
	var b := t._b.surface(RegionalArt.material(RegionalArt.Surface.PAVER if stone else RegionalArt.Surface.GRAVEL if highland else RegionalArt.Surface.DIRT), 1.7 if stone else 2.6)
	var kerb := t._b.surface(RegionalArt.material(RegionalArt.Surface.STONE), 1.6)
	var far := a.distance_to(z)
	if far < 0.3: return
	var d := (z - a) / far
	var side := d.orthogonal()
	var n := maxi(1, roundi(far / 2.4))
	var sway := 0.10 if stone else 0.26
	var tone := Color(0.55, 0.51, 0.45) if stone else Color(0.52, 0.49, 0.43) if highland else Color(0.60, 0.46, 0.31)
	var was := [a - side * half, a + side * half]
	for i in range(1, n + 1):
		var at := a.lerp(z, float(i) / n)
		var next := [at - side * (half + _r.randf_range(-sway, sway)), at + side * (half + _r.randf_range(-sway, sway))]
		var c := tone.lightened(_r.randf() * 0.06)
		var p := [was[0], was[1], next[0], next[1]].map(func(v): return Vector3(v.x, y, v.y))
		var under := Vector3(at.x, -9.0, at.y)
		b.tri(p[0], p[1], p[2], under, c)
		b.tri(p[1], p[3], p[2], under, c)
		if stone: for k in 2: # kerbs, a few of them gone
			if _r.randf() < 0.12: continue
			var m: Vector2 = (was[k] + next[k]) * 0.5
			var run: Vector2 = next[k] - was[k]
			kerb.box(Vector3(m.x, 0.05, m.y), Vector3(run.length() * 0.97, 0.17, 0.26), Color("#a49c87").darkened(_r.randf() * 0.12), Vector3(0, atan2(-run.y, run.x), 0))
		was = next
	for i in int(far / 0.7) + 1: # no grass grows on it
		var c := a + d * minf(i * 0.7, far)
		for k in range(-ceili(half / 0.7), ceili(half / 0.7) + 1): t.worn[Vector2i((c + side * clampf(k * 0.7, -half, half)).floor())] = true

## Lamps down one side and the other, and in the cities pennants across the street before the square.
func _furnish(d: Vector2, half: float, ring: float, rad: float, size: int) -> void:
	var side := d.orthogonal()
	var b := t._b
	var k := 0
	var at := ring + 6.0
	while at < rad - 7.0:
		var q := d * at + side * (half + 0.45) * (1.0 if k % 2 else -1.0)
		var p := Vector3(q.x, 0, q.y)
		var turn := atan2(-d.y, d.x)
		var inward := -side * (1.0 if k % 2 else -1.0)
		b.surface(RegionalArt.material(RegionalArt.Surface.STONE), 1.6).box(p + Vector3.UP * 0.14, Vector3(0.40, 0.34, 0.40), Color("#a49c87"), Vector3(0, turn, 0))
		b.cyl(p, 0.075, 0.06, 3.1, Dressing.WOOD, 6)
		b.box(p + Vector3(inward.x * 0.32, 2.95, inward.y * 0.32), Vector3(0.07, 0.07, 0.8), Dressing.WOOD, Vector3(0, turn, 0))
		Town.Building.lantern(b, p + Vector3(inward.x * 0.62, 2.68, inward.y * 0.62), turn)
		Dressing.shine(b, p + Vector3(inward.x * 0.8, 0.10, inward.y * 0.8), 5.2)
		if k % 3 == 1: Dressing.barrel(b, p + Vector3(d.x, 0, d.y) * 0.75, 0.9)
		k += 1
		at += 15.0
	if size < 2: return
	var hues := [G.world.nation(t.t.owner).color, DB.COLORS[t.t.theme], Color(0.93, 0.88, 0.74)]
	for i in 2:
		var c := d * (ring + 3.0 + i * 8.0)
		var ends := [c - side * (half + 1.0), c + side * (half + 1.0)]
		for e in ends: b.cyl(Vector3(e.x, 0, e.y), 0.07, 0.05, 5.2, Dressing.WOOD, 6)
		var old := Vector3(ends[0].x, 5.0, ends[0].y)
		for j in range(1, 11): # the line sags, and the pennants hang from it
			var u := j / 10.0
			var v: Vector2 = ends[0].lerp(ends[1], u)
			var p := Vector3(v.x, 5.0 - sin(u * PI) * 0.55, v.y)
			Models._rod(b, old, p, 0.014, 0.014, Color(0.55, 0.47, 0.34), 3)
			var m := (old + p) * 0.5
			var w := (p - old) * 0.40
			for face in [-1.0, 1.0]: b.tri(m - w, m + w, m + Vector3.DOWN * 0.52, m - Vector3(d.x, 0, d.y) * face, hues[j % 3])
			old = p
