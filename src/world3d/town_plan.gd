class_name TownPlan extends RefCounted
## Where everything in a village, town or city goes: streets, the square, quarters, plots. Worked out from the world's seed and the
## lie of the land and never saved. It holds no scenery and touches no nodes, so it can be made on a thread and checked by a test.
## All positions are flat and measured from the middle of the place. A house faces (sin rot, cos rot).
enum { FREE, WAY, HOUSE, KEPT, GREEN }
const LIVINGS := {"water": "the water", "timber": "timber", "stone": "stone and ore", "wool": "wool", "peat": "peat and reeds", "grain": "grain"}
const NAMES := {
	"citadel": ["Castle Ward", "Keepside", "The Bailey"], "merchants": ["Cloth Row", "Scales Ward", "Coin Street", "The Exchange"],
	"crafts": ["Hammer Ward", "Smithfield", "Kilnside", "Chandlers' End"], "temple": ["Bellside", "Lantern Close", "Almsgate"],
	"gardens": ["Orchard Hill", "Greenward", "Pear Tree Rise"], "poor": ["The Shambles", "Low Ward", "Ragged Row", "Tallow End"],
	"yard": ["Workers' Yard", "The Yards", "Barrow Lane"], "chapel": ["Bell Green", "Chapel Close", "Lantern Green"]}
var size := 0
var rad := 38.0
var turn := 0.0                # gate 0 stands this way; the others follow at right angles
var kind := ""                 # rings, grid, market, knot; for villages: street, green, farms, rows
var living := "grain"
var highland := false
var sq := 10.0                 # the square's usual half-width
var shape := 0                 # round, square-cut, wedge
var ways: Array = []           # {pts, half, stone, rank}. 0 is a gate street, 1 a street, 2 a lane, 3 a path
var plots: Array = []          # {pos, w, d, floors, rot, use, ward, side}
var seats := {}                # hall, tavern, merchant, trainer, site -> {pos, rot}
var wards: Array = []          # {use, name, c, r, dir}
var greens: Array = []         # {c, r, kind, ward}
var ley := Vector2.ZERO
var banner := Vector2.ZERO
var stalls: Array = []         # {pos, rot}
var well := Vector2.ZERO
var keep := Vector2.INF
var crown := ""                # which realm built its capital here
var old_wall: Array = []       # what is left of the first wall, now well inside the second: {pos, rot, w, high}
var arches: Array = []         # and where the streets go through it: {pos, rot, half}
var grid := PackedByteArray()
var n := 0
var _r := RandomNumberGenerator.new()
var _blocks: Array = []        # [centre, radius]: streets go round these
var _lean := 0.0
var _hx := 0.0
var _hz := 0.0
var start_ley := 0.0
static func of(w: World, t: Dictionary) -> TownPlan: return draw_up(w.land, brief(w, t))

## All a plan needs to know, copied out, so that it can be worked out on a thread while the world goes on changing.
static func brief(w: World, t: Dictionary) -> Dictionary:
	var roads := []
	for e in w.s.edges: if t.id in e: roads.append([w.s.setts[e[0]].pos, w.s.setts[e[1]].pos, e[0] == t.id])
	return {"id": t.id, "type": t.type, "site": t.site, "pos": t.pos, "rad": World.radius(t), "seed": w.s.seed, "roads": roads, "crown": Crowns.built(w, t)}

static func draw_up(land: Land, t: Dictionary) -> TownPlan:
	var p := TownPlan.new()
	p.size = t.type
	p.rad = t.rad
	p.turn = float(t.id)
	p.crown = t.get("crown", "")
	p._r.seed = hash([t.seed, t.id, "plan"])
	p.n = ceili(p.rad + 4.0) * 2
	p.grid.resize(p.n * p.n)
	p.living = livelihood(land, t.pos, p.rad)
	p.highland = RegionalArt.style_at(land, t.pos) == RegionalArt.Style.HIGHLAND
	if p.size == 0:
		var roads: Array = []
		for e in t.roads:
			var line := PackedVector2Array()
			var far: float = e[0].distance_to(e[1])
			var k := 0.0
			while k <= p.rad + 3.0: # the road as it is drawn, not as the crow flies
				var u := k / far
				line.append(Land.road_point(e[0], e[1], u if e[2] else 1.0 - u) - t.pos)
				k += 3.0
			roads.append(line)
		p._village(t, roads)
	else: p._town(t)
	p._first = p.grid.duplicate()
	return p

# ---------------------------------------------------------------- up and down
var _gh := PackedFloat32Array() # the height of the ground at every corner of the land's own grid that this place covers, above the middle of it
var _gn := 0
var _go := Vector2.ZERO         # from the middle of the place to the first corner
func steep(q: Vector2) -> float: return Land.mound(q, turn, rad) if crown != "" else 0.0 # as it was meant, for choosing where things go
func level(land: Land, pos: Vector2) -> void: # as it is, for setting them down
	if crown == "" or not _gh.is_empty(): return
	var c := Land.CELL
	var first := Vector2(floorf((pos.x - rad - 6.0 + land.hx) / c), floorf((pos.y - rad - 6.0 + land.hz) / c)) * c - Vector2(land.hx, land.hz)
	_go = first - pos
	_gn = ceili((rad + 6.0) * 2.0 / c) + 3
	var base := land.ground(pos.x, pos.y)
	for j in _gn: for i in _gn: _gh.append(land.ground(first.x + i * c + 0.01, first.y + j * c + 0.01) - base)
func rise(q: Vector2) -> float: # how far above the middle of the place you stand here
	if _gh.is_empty(): return 0.0
	var u := (q - _go) / Land.CELL
	var i := clampi(floori(u.x), 0, _gn - 2)
	var j := clampi(floori(u.y), 0, _gn - 2)
	u -= Vector2(i, j)
	var o := j * _gn + i
	if u.x + u.y < 1.0: return _gh[o] + (_gh[o + 1] - _gh[o]) * u.x + (_gh[o + _gn] - _gh[o]) * u.y
	return _gh[o + _gn + 1] + (_gh[o + _gn] - _gh[o + _gn + 1]) * (1.0 - u.x) + (_gh[o + 1] - _gh[o + _gn + 1]) * (1.0 - u.y)
func step(p: Dictionary) -> float: return rise(p.pos + Vector2(sin(p.rot), cos(p.rot)) * (p.d * 0.5 + 0.9)) # a house stands level with its own doorstep
func footing(p: Dictionary) -> float: # and goes down to the lowest corner
	var x: Vector2 = Vector2(cos(p.rot), -sin(p.rot)) * p.w * 0.5
	var z: Vector2 = Vector2(sin(p.rot), cos(p.rot)) * p.d * 0.5
	return minf(minf(rise(p.pos + x + z), rise(p.pos + x - z)), minf(rise(p.pos - x + z), rise(p.pos - x - z)))

var _first := PackedByteArray()
func renew() -> void: grid = _first.duplicate() # as it was drawn up, before anybody planted a tree

## What the people of a place live from is what lies round it.
static func livelihood(land: Land, pos: Vector2, rad: float) -> String:
	var count := {"water": 0.0, "timber": 0.0, "stone": 0.0, "wool": 0.0, "peat": 0.0, "grain": 0.0}
	for i in 16:
		for k in 2:
			var q := pos + Vector2.from_angle(i * TAU / 16.0) * (rad + 40.0 + k * 110.0)
			var b: int = land.rough_biome(q.x, q.y)
			var trade: String = {0: "water", 1: "water", 2: "peat", 4: "timber", 5: "wool", 6: "stone", 7: "stone"}.get(b, "grain")
			count[trade] += {"grain": 0.8, "water": 1.3, "peat": 0.45}.get(trade, 1.0)
			if not land.river_at(q, 6.0).is_empty(): count.water += 1.6
	var best := "grain"
	for c in count: if count[c] > count[best]: best = c
	return best

# ---------------------------------------------------------------- the ground plan, a metre to a cell
func at(q: Vector2) -> int:
	var i := floori(q.x) + n / 2
	var j := floori(q.y) + n / 2
	return grid[j * n + i] if i >= 0 and j >= 0 and i < n and j < n else KEPT

func _mark(q: Vector2, what: int) -> void:
	var i := floori(q.x) + n / 2
	var j := floori(q.y) + n / 2
	if i >= 0 and j >= 0 and i < n and j < n and (grid[j * n + i] != HOUSE or what == HOUSE): grid[j * n + i] = what

func mark_disc(c: Vector2, r: float, what: int) -> void:
	for i in range(floori(c.x - r), ceili(c.x + r) + 1):
		for j in range(floori(c.y - r), ceili(c.y + r) + 1):
			if Vector2(i + 0.5, j + 0.5).distance_squared_to(c) <= r * r: _mark(Vector2(i + 0.5, j + 0.5), what)

func mark_rect(c: Vector2, hx: float, hz: float, rot: float, what: int) -> void:
	var x := Vector2(cos(rot), -sin(rot))
	var z := Vector2(sin(rot), cos(rot))
	var a := ceili(hx / 0.35)
	var b := ceili(hz / 0.35)
	for i in range(-a, a + 1): for j in range(-b, b + 1): _mark(c + x * (hx * i / a) + z * (hz * j / b), what)

## Whether a box fits on ground nobody has a use for yet, clear of the wall and of the lane behind it.
func room(c: Vector2, hx: float, hz: float, rot: float) -> bool:
	var x := Vector2(cos(rot), -sin(rot))
	var z := Vector2(sin(rot), cos(rot))
	var most: float = rad - [1.0, 5.6, 7.0][size]
	for sx in [-1, 1]: for sz in [-1, 1]: if (c + x * hx * sx + z * hz * sz).length() > most: return false
	var a := ceili(hx * 1.2)
	var b := ceili(hz * 1.2)
	for i in range(-a, a + 1):
		for j in range(-b, b + 1): if at(c + x * (hx * i / a) + z * (hz * j / b)) != FREE: return false
	return true

var table := Vector2.INF        # a county seat keeps a war table outside its hall
var site := Vector2.INF         # and ground for a great work
func keep_door() -> Vector2: # where you stand to try it
	var d := Crowning.door(crown)
	var to := -keep.normalized()
	return keep + to * d.y + Vector2(to.y, -to.x) * d.x
func hall_dir() -> Vector2: return Vector2(sin(seats.hall.rot), cos(seats.hall.rot))
var moot := Vector2.INF         # where a province speaks to its Warden
func set_aside(capital := false) -> void: # called on a fresh grid, before anybody plants anything
	var door: Vector2 = seats.hall.pos + hall_dir() * 7.5
	table = nook(door, 1.7, [WAY, FREE], 5.0)
	if table != Vector2.INF: mark_disc(table, 2.2, KEPT)
	for want in [[3.4, [FREE]], [3.4, [FREE, GREEN]], [2.6, [FREE, GREEN, WAY]]]:
		site = nook(door + hall_dir().orthogonal() * 9.0, want[0], want[1], 0.0)
		if site != Vector2.INF: break
	if site != Vector2.INF: mark_disc(site, 3.4, KEPT)
	if capital:
		for want in [[2.9, [FREE]], [2.9, [FREE, GREEN]], [2.5, [FREE, GREEN, WAY]]]:
			moot = nook(door - hall_dir().orthogonal() * 7.0, want[0], want[1], 0.0)
			if moot != Vector2.INF: break
		if moot != Vector2.INF: mark_disc(moot, 2.9, KEPT)
func nook(from: Vector2, wide: float, among: Array, gap: float) -> Vector2: # the nearest spot with nothing on it
	for i in 34:
		var r := gap + i * 1.4
		var k := maxi(int(r * 1.6), 6)
		for j in k:
			var c := from + Vector2.from_angle(j * TAU / k + hall_dir().angle()) * r
			if c.length() < rad * 0.92 and c.distance_to(well) > wide + 3.5 and steep(c) <= 0.0 and room_disc(c, wide, among): return c
	return Vector2.INF

func room_disc(c: Vector2, r: float, among: Array = [FREE]) -> bool:
	if c.length() + r > rad - [1.0, 5.6, 7.0][size]: return false
	for i in range(floori(c.x - r), ceili(c.x + r) + 1):
		for j in range(floori(c.y - r), ceili(c.y + r) + 1):
			var q := Vector2(i + 0.5, j + 0.5)
			if q.distance_squared_to(c) <= r * r and at(q) not in among: return false
	return true

func axis(g: int) -> Vector2: return Vector2.from_angle(turn + g * PI / 2)

# ---------------------------------------------------------------- streets
## Lays a street, leaving out whatever runs through a court, the square or the lane behind the wall.
func lay(pts: PackedVector2Array, half: float, stone: bool, rank: int, most := INF) -> void:
	most = minf(most, rad - [0.0, 5.0, 6.0][size])
	var run := PackedVector2Array()
	var close := func() -> void:
		if run.size() > 2 or rank == 0 and run.size() > 1:
			ways.append({"pts": run.duplicate(), "half": half, "stone": stone, "rank": rank})
			for i in run.size() - 1:
				var k := ceili(run[i].distance_to(run[i + 1]) / 0.6)
				var side := run[i].direction_to(run[i + 1]).orthogonal()
				for u in k + 1:
					var c := run[i].lerp(run[i + 1], float(u) / k)
					var a := ceili(half / 0.6)
					for v in range(-a, a + 1): _mark(c + side * (half * v / a), WAY)
		run.clear()
	for i in pts.size() - 1:
		var steps := maxi(1, ceili(pts[i].distance_to(pts[i + 1]) / 2.0))
		for k in steps + (1 if i == pts.size() - 2 else 0):
			var q := pts[i].lerp(pts[i + 1], float(k) / steps)
			if q.length() > most and rank > 0 or _blocks.any(func(b): return b[0].distance_squared_to(q) < b[1] * b[1]): close.call()
			else: run.append(q)
	close.call()

func _arc(r: float, wob: float, seed_: float) -> PackedVector2Array: # round the middle, not quite true
	var out := PackedVector2Array()
	for i in 61:
		var a := i * TAU / 60.0
		var on := absf(sin(2.0 * a)) # true where the gate streets cross it
		out.append(Vector2.from_angle(turn + a) * r * (1.0 + wob * on * (0.6 * sin(3.0 * a + seed_) + 0.4 * sin(5.0 * a + seed_ * 2.0))))
	return out

func _gate_streets(half: float, bent: float) -> void:
	for g in 4:
		var d := axis(g)
		var s := d.orthogonal()
		var pts := PackedVector2Array()
		var mid := rad * 0.52
		var first := _r.randf_range(-bent, bent)
		var second := _r.randf_range(-bent, bent)
		for i in 7: pts.append(d * lerpf(edge(d.angle()) - 1.0, mid, i / 6.0) + s * first * sin(i / 6.0 * PI))
		for i in range(1, 9): pts.append(d * lerpf(mid, rad + 1.0, i / 8.0) + s * second * sin(clampf(i / 6.4, 0.0, 1.0) * PI))
		lay(pts, half * (1.5 if kind == "market" and g % 2 == 0 else 1.0), true, 0)

## Winding lanes: each sets off from an older one and goes on till it meets another.
func _knot(many: int, half: float) -> void:
	for tries in many * 7:
		if many <= 0: break
		var from: Dictionary = ways[_r.randi() % ways.size()]
		var i: int = _r.randi_range(1, from.pts.size() - 2)
		var p: Vector2 = from.pts[i]
		if p.length() < sq + 9.0 or p.length() > rad - 14.0: continue
		var side := 1.0 if _r.randf() < 0.5 else -1.0
		var head: float = (from.pts[i + 1] - from.pts[i - 1]).angle() + side * PI / 2 + _r.randf_range(-0.35, 0.35)
		var drift := _r.randf_range(-0.10, 0.10)
		var pts := PackedVector2Array([p])
		var good := false
		var gap := 11.0
		for step in 26:
			head += drift + _r.randf_range(-0.07, 0.07)
			p += Vector2.from_angle(head) * 4.0
			if p.length() > rad - 9.0:
				good = true
				break
			if _blocks.any(func(b): return b[0].distance_to(p) < b[1]):
				good = true
				break
			pts.append(p)
			if step < 3: continue
			if at(p) == WAY:
				good = true
				break
			var o := Vector2.from_angle(head).orthogonal() * gap
			if at(p + o) == WAY or at(p - o) == WAY: break
		if good and pts.size() >= 5:
			lay(pts, half * _r.randf_range(0.85, 1.15), size == 2 and _r.randf() < 0.4, 2)
			many -= 1

func _line(d: Vector2, off: float, far: float, bow := 0.0) -> PackedVector2Array: # a lane along d, `off` to its side; bow draws its ends in
	var out := PackedVector2Array()
	for i in 25:
		var u := (i / 12.0 - 1.0) * far
		out.append(d * u + d.orthogonal() * off * (cos(u / rad * bow) if bow > 0.0 else 1.0))
	return out

func _streets() -> void:
	var city := size == 2
	var lane := 1.7 if city else 1.45
	match kind:
		"rings":
			lay(_arc(rad * 0.52, 0.03, _r.randf() * TAU), 2.4 if city else 1.8, city, 1)
			if city: lay(_arc(rad * 0.79, 0.035, _r.randf() * TAU), 1.7, false, 2)
			for q in 4:
				lay(_ray(q, 45.0 + _r.randf_range(-7, 7), sq, rad * 0.52), lane, city, 2)
				for a in ([24.0, 47.0, 68.0] if city else [32.0, 60.0]): lay(_ray(q, a + _r.randf_range(-5, 5), rad * 0.52, rad), lane, false, 2)
		"grid":
			for f in ([0.27, 0.52, 0.77] if city else [0.40, 0.74]):
				for s in [-1, 1]: for g in 2:
					var main: bool = is_equal_approx(f, 0.52)
					lay(_line(axis(g), rad * (f * s + (0.0 if main else _r.randf_range(-0.02, 0.02))), rad), (2.3 if main else lane), city and f < 0.6, 1 if main else 2)
		"market":
			for f in ([0.27, 0.52, 0.76] if city else [0.40, 0.72]): for s in [-1, 1]:
				lay(_line(axis(0), rad * f * s, rad, 0.75), 2.3 if f == 0.52 else lane, city and f == 0.52, 1 if f == 0.52 else 2)
			for s in [-1, 1]: # cross-lanes, never quite opposite each other
				var bands: Array = [0.0, 0.27, 0.52, 0.76, 0.96] if city else [0.0, 0.40, 0.72, 0.95]
				for b in bands.size() - 1:
					var u := -rad * 0.80 + _r.randf_range(0.0, 14.0)
					while u < rad * 0.82:
						if absf(u) > (sq + 4.0 if b == 0 else 9.0):
							var bow := cos(u / rad * 0.75)
							lay(PackedVector2Array([axis(0) * u + axis(0).orthogonal() * rad * bands[b] * s * bow, axis(0) * u + axis(0).orthogonal() * rad * bands[b + 1] * s * bow]), lane, false, 2)
						u += _r.randf_range(27.0, 40.0) if city else _r.randf_range(30.0, 42.0)
			if city: for s in [-1, 1]: lay(PackedVector2Array([axis(0) * rad * 0.52 * s - axis(1) * rad * 0.24, axis(0) * rad * 0.52 * s + axis(1) * rad * 0.24]), 2.2, true, 1)
		"knot":
			lay(_arc(rad * 0.52, 0.10, _r.randf() * TAU), 2.2 if city else 1.7, city, 1)
			_knot(34 if city else 8, lane)

func _ray(q: int, deg: float, from: float, to: float) -> PackedVector2Array:
	var d := Vector2.from_angle(turn + q * PI / 2 + deg_to_rad(deg))
	var s := d.orthogonal() * _r.randf_range(-3.0, 3.0)
	var out := PackedVector2Array()
	for i in 9: out.append(d * lerpf(from, to, i / 8.0) + s * sin(i / 8.0 * PI))
	return out

# ---------------------------------------------------------------- the square
func edge(a: float) -> float: # how far the square reaches towards a
	var c := a - turn
	match shape:
		1: return minf(_hx / maxf(absf(cos(c)), 0.001), _hz / maxf(absf(sin(c)), 0.001))
		2: return sq * (1.0 + 0.16 * cos(c - _lean) + 0.10 * cos(2.0 * c + _lean))
	return sq * (1.0 + 0.03 * cos(3.0 * c))

func outline(step := 7.5) -> PackedVector2Array:
	var out := PackedVector2Array()
	var a := 0.0
	while a < 359.9:
		out.append(Vector2.from_angle(turn + deg_to_rad(a)) * edge(turn + deg_to_rad(a)))
		a += step
	if shape == 1: # true corners
		for sx in [-1, 1]: for sz in [-1, 1]: out.append(axis(0) * _hx * sx + axis(1) * _hz * sz)
		var list := Array(out)
		list.sort_custom(func(x, y): return fposmod(x.angle() - turn, TAU) < fposmod(y.angle() - turn, TAU))
		out = PackedVector2Array(list)
	return out

func _pave_square() -> void:
	for i in range(-n / 2, n / 2): for j in range(-n / 2, n / 2):
		var q := Vector2(i + 0.5, j + 0.5)
		if q.length() < sq * 2.0 and q.length() <= edge(q.angle()): _mark(q, WAY)

func _face_at(a: float) -> Vector2: # which way the edge of the square looks out, towards a
	if shape != 1: return Vector2.from_angle(a)
	var d := Vector2.from_angle(a)
	var x := d.dot(axis(0))
	var z := d.dot(axis(1))
	return axis(0) * signf(x) if _hx / maxf(absf(x), 0.001) < _hz / maxf(absf(z), 0.001) else axis(1) * signf(z)

## A place on the square for a building so wide and deep, as near as may be to where it was asked for; failing that, on a gate street.
func _seat(what: String, w: float, d: float, want: float) -> void:
	for i in 72:
		var a := want + deg_to_rad(5.0 * ((i + 1) / 2) * (1 if i % 2 else -1))
		var out := _face_at(a)
		var c := Vector2.from_angle(a) * edge(a) + out * (d * 0.5 + 1.7)
		if _put_seat(what, c, atan2(-out.x, -out.y), w, d): return
	for back in [1.0, 5.0, 10.0]:
		for way in ways:
			if way.rank > 1 and size > 0: continue
			for i in way.pts.size() - 1: for s in [-1, 1]:
				var out: Vector2 = way.pts[i].direction_to(way.pts[i + 1]).orthogonal() * s
				if _put_seat(what, way.pts[i] + out * (way.half + d * 0.5 + back), atan2(-out.x, -out.y), w, d): return
	for i in 900: # anywhere at all
		var c := Vector2.from_angle(i * 2.4) * (sq + d * 0.6 + i * 0.03)
		if _put_seat(what, c, atan2(-c.x, -c.y), w, d): return
	push_error("no room for the %s" % what)

func _put_seat(what: String, c: Vector2, rot: float, w: float, d: float) -> bool:
	if not room(c, w * 0.5 + 0.7, d * 0.5 + 0.5, rot) or steep(c + c.normalized() * d) > 0.0: return false # whoever serves the traveller does it on the level
	seats[what] = {"pos": c, "rot": rot}
	mark_rect(c, w * 0.5 + 0.35, d * 0.5 + 0.35, rot, HOUSE)
	var face := Vector2(sin(rot), cos(rot))
	mark_rect(c + face * (d * 0.5 + 1.6), 1.6, 1.1, rot, WAY) # the way in stays open
	return true

func _services(t: Dictionary) -> void:
	var start := turn + PI / 4 + PI / 2 * (_r.randi() % 4)
	_seat("tavern", 11.4, 9.6, start + PI * 0.55)
	_seat("hall", 8.6 + size * 2, 7.6, start)
	_seat("merchant", 9.8 if size > 0 else 6.6, 8.6 if size > 0 else 5.8, start + PI)
	if not seats.has("site"): _seat("site", [8.0, 10.4, 12.8][t.site], [8.0, 7.6, 7.6][t.site], start - PI * 0.45)
	_seat("trainer", 7.0, 6.4, start + PI * 1.25)

func _furnish_square() -> void: # stalls in rows, a well, the war standard and the ley circle
	var d := axis(1) if shape == 1 and _hx > _hz else Vector2.from_angle(turn + PI / 4)
	var along := d.orthogonal()
	well = d.rotated(PI) * sq * 0.46
	banner = d * sq * (0.62 if shape != 1 else 0.70)
	for i in ([1, 3, 6][size]):
		var row: float = (i % 2 * 2 - 1.0)
		var c: Vector2 = along * (row * (sq * 0.60)) + d * ((i / 2) - ([1, 3, 6][size] - 1) / 4.0) * 5.4
		if size == 0: c = along * sq * 0.62
		if c.length() > edge(c.angle()) - 1.6: c = c.normalized() * (edge(c.angle()) - 1.8)
		var clear := true
		for g in 4: if size > 0 and c.dot(axis(g)) > 0.0 and absf(c.cross(axis(g))) < 5.2: clear = false # not in the way through
		if not clear: c = c.rotated(deg_to_rad(24.0))
		if c.distance_to(well) < 4.0 or c.distance_to(banner) < 3.6 or stalls.any(func(o): return o.pos.distance_to(c) < 4.6): continue
		stalls.append({"pos": c, "rot": atan2(-c.x, -c.y) if size == 0 else atan2(-along.x * row, -along.y * row)})
	for i in 400: # off the square, but in sight of it
		var c := Vector2.from_angle(start_ley + i * 2.4) * (sq + 5.5 + i * 0.10)
		if room_disc(c, 4.4) and steep(c * 1.1) <= 0.0:
			ley = c
			mark_disc(c, 4.6, KEPT)
			return

# ---------------------------------------------------------------- towns and cities
func _town(t: Dictionary) -> void:
	var city := size == 2
	sq = 18.0 if city else 13.6
	start_ley = turn + 0.6
	var odds: Dictionary = {"rings": 1.0, "grid": 1.0, "market": 1.0, "knot": 1.0}
	if highland: odds.merge({"knot": 2.4, "grid": 0.3}, true)
	odds.merge({"water": {"market": 2.2}, "grain": {"grid": 1.8}, "wool": {"market": 1.8}, "stone": {"knot": 2.0}, "timber": {"rings": 1.7}, "peat": {"rings": 1.5}}[living], true)
	var total: float = odds.values().reduce(func(a, b): return a + b)
	var pick := _r.randf() * total
	for k in odds:
		kind = k
		pick -= odds[k]
		if pick <= 0.0: break
	shape = {"rings": 0, "grid": 1, "market": 1, "knot": 2}[kind]
	_hx = sq * (1.12 if kind == "grid" else 1.32)
	_hz = sq * (0.86 if kind == "grid" else 0.74)
	_lean = _r.randf() * TAU
	# Quarters first: each has a court of its own, with something to see in it.
	var uses: Array
	if city:
		uses = ["merchants", "crafts", ["temple", "gardens", "poor"][_r.randi() % 3]]
		for i in 3: # shuffled, but always the same for this place
			var j := _r.randi() % 3
			var was = uses[i]
			uses[i] = uses[j]
			uses[j] = was
		uses.push_front("citadel")
	else:
		uses = ["", "", "", ""]
		var k := _r.randi() % 4
		uses[k] = "yard"
		uses[(k + 1 + _r.randi() % 3) % 4] = "chapel"
	var reach: float = {"rings": 0.655, "knot": 0.655, "grid": 0.56, "market": 0.56}[kind] if city else {"rings": 0.70, "knot": 0.68, "grid": 0.73, "market": 0.72}[kind]
	_pave_square()
	_blocks.append([Vector2.ZERO, sq * 0.72])
	for q in 4:
		if uses[q] == "": continue
		var d := Vector2.from_angle(turn + PI / 4 + q * PI / 2)
		var c := d * rad * reach
		var r := 10.0 if city else 6.0
		if uses[q] == "citadel":
			keep = d * (rad * 0.66)
			c = keep
			r = 17.5
			_blocks.append([keep, 15.5])
			mark_disc(keep, 17.5, KEPT)
			mark_rect(keep, 9.9, 9.9, -(turn + PI / 4) - PI / 2, HOUSE)
		else: mark_disc(c, r, KEPT)
		var ward := {"use": uses[q], "name": NAMES[uses[q]][_r.randi() % NAMES[uses[q]].size()], "c": c, "r": r, "dir": d, "q": q}
		wards.append(ward)
		if uses[q] == "citadel": continue
		var foot: Vector2 = {"merchants": Vector2(10, 15), "crafts": Vector2(12, 9), "temple": Vector2(11, 18), "gardens": Vector2.ZERO, "poor": Vector2(7, 5.5), "yard": Vector2(11, 7.5), "chapel": Vector2(7.4, 12)}[uses[q]]
		if foot == Vector2.ZERO: continue
		var back := axis(q + _r.randi() % 2) if kind in ["grid", "market"] else d # square to the streets, where the streets are square
		var to := c + back * (r + foot.y * 0.5 - 1.6)
		var rot := atan2(-back.x, -back.y)
		while to.length() + foot.y * 0.5 > rad - 8.5: to -= back
		mark_rect(to, foot.x * 0.5 + 0.4, foot.y * 0.5 + 0.4, rot, HOUSE)
		_blocks.append([to, foot.length() * 0.5 + 2.2])
		plots.append({"pos": to, "w": foot.x, "d": foot.y, "floors": 2, "rot": rot, "use": uses[q], "ward": wards.size() - 1, "side": 1.0, "gap": 1.0, "back": 0.0})
	_gate_streets(3.5 if city else 2.8, {"rings": 3.0, "knot": 7.0 if city else 5.0}.get(kind, 0.0))
	if city: for g in 4: mark_disc(axis(g) * rad * 0.52, 9.0, WAY) # where each gate street meets the ring there is a place to make a stand
	# The works of defence keep the ground they stand on.
	for g in 4:
		mark_disc(axis(g) * (rad - 5.5) + axis(g).orthogonal() * 7.5, 2.8, KEPT)
		mark_disc(axis(g) * (rad - 8.0) - axis(g).orthogonal() * 6.5, 2.4, KEPT)
	if crown != "": # the broad way: whoever stands in the square can see what the city is for
		var d := keep.normalized()
		for a in range(-26, 27, 2): for k in 13: # nobody builds on the bank
			var q := d.rotated(deg_to_rad(a)) * (rad - 21.5 + k)
			if steep(d.rotated(deg_to_rad(a)) * (rad - 23.0)) > 0.8: mark_disc(q, 2.2, KEPT)
		for a in [-0.27, 0.0, 0.27]: _blocks.append([d.rotated(a) * (rad - 15.0), 10.0])
		var pts := PackedVector2Array()
		var to := keep.length() - 14.0
		for i in 9: pts.append(d * lerpf(edge(d.angle()) - 1.0, to, i / 8.0))
		lay(pts, 4.6, true, 1)
	_streets()
	if crown != "": _first_wall()
	if city: # the guild house stands in the quarter it belongs to
		var want: Array = [["temple", "gardens", "poor"], ["crafts"], ["citadel"]][t.site]
		for ward in wards: if ward.use in want and not seats.has("site"):
			for i in 40:
				var a: float = (-ward.dir).angle() + 0.6 + i * 0.35
				var c: Vector2 = ward.c + Vector2.from_angle(a) * (ward.r + [4.6, 4.4, 4.4][t.site] + i * 0.12)
				var out := Vector2.from_angle(a)
				if _put_seat("site", c, atan2(-out.x, -out.y), [8.0, 10.4, 12.8][t.site], [8.0, 7.6, 7.6][t.site]): break
	_services(t)
	_furnish_square()
	var edge_ring := outline(15.0)
	edge_ring.append(edge_ring[0])
	_front(edge_ring, 0.5, 1.0)
	for rank in 3:
		if rank == 1: # houses look onto the quarters' courts before the back lanes are filled
			for ward in wards:
				var ring := PackedVector2Array()
				for i in 33: ring.append(ward.c + Vector2.from_angle(i * TAU / 32.0) * ward.r)
				_front(ring, 0.6, 1.0)
		for way in ways.filter(func(x): return x.rank == rank): for s in [-1.0, 1.0]: _front(way.pts, way.half, s)
	_greenery()

## The city was smaller once. Its first wall goes round inside it, with gaps where people wanted the stone, and houses have been built against what is left.
func _first_wall() -> void:
	var at_ := rad * 0.40
	var many := roundi(TAU * at_ / 4.2)
	var wide := TAU * at_ / many
	for way in ways:
		if way.rank > 1 or way.half < 3.0: continue
		for i in way.pts.size() - 1:
			var a: float = way.pts[i].length()
			var z: float = way.pts[i + 1].length()
			if (a - at_) * (z - at_) > 0.0 or absf(a - z) < 0.5: continue
			var c: Vector2 = way.pts[i].lerp(way.pts[i + 1], (at_ - a) / (z - a))
			var d: Vector2 = way.pts[i].direction_to(way.pts[i + 1])
			if arches.any(func(q): return q.pos.distance_to(c) < 12.0): continue
			arches.append({"pos": c, "rot": atan2(d.x, d.y), "half": way.half, "open": way.half > 4.5}) # nothing goes over the broad way
			for s in [-1, 1]: mark_rect(c + d.orthogonal() * s * (way.half + 1.2), 1.7, 1.7, atan2(d.x, d.y), HOUSE)
	for i in many:
		var d := Vector2.from_angle(turn + i * TAU / many)
		var rot := atan2(d.x, d.y)
		if sin(i * 0.55 + turn) + 0.6 * sin(i * 1.31) < -0.55 or not room(d * at_, wide * 0.5, 0.9, rot): continue
		mark_rect(d * at_, wide * 0.5 + 0.1, 0.9, rot, HOUSE)
		old_wall.append({"pos": d * at_, "rot": rot, "w": wide, "high": clampf(3.7 + 1.5 * sin(i * 0.8) + 0.9 * sin(i * 2.3), 1.6, 5.6)})

## Houses along one side of a street, shoulder to shoulder or well apart as the quarter has it.
func _front(pts: PackedVector2Array, half: float, side: float) -> void:
	var most: int = [15, 84, 250][size]
	for i in pts.size() - 1:
		var far := pts[i].distance_to(pts[i + 1])
		if far < 0.1: continue
		var d := pts[i].direction_to(pts[i + 1])
		var out := d.orthogonal() * side
		var s := 0.0
		while s < far:
			if plots.size() >= most: return
			var p := pts[i] + d * s
			var lot := _lot(p + out * (half + 4.0))
			var c: Vector2 = p + out * (half + 0.9 + lot.back + lot.d * 0.5)
			var rot := atan2(-out.x, -out.y) + _r.randf_range(-lot.skew, lot.skew)
			if room(c, lot.w * 0.5 + 0.12, lot.d * 0.5 + 0.3, rot):
				mark_rect(c, lot.w * 0.5 + lot.gap * 0.5, lot.d * 0.5 + 0.3, rot, HOUSE)
				mark_rect(c - out * (lot.d * 0.5 + 0.9 + lot.back * 0.5), 0.8, 0.7 + lot.back * 0.5, rot, WAY)
				lot.merge({"pos": c, "rot": rot, "side": 1.0 if _r.randf() < 0.5 else -1.0})
				plots.append(lot)
				s += lot.w * 0.6
			s += 1.4

func ward_at(q: Vector2) -> int:
	if size == 0 or wards.is_empty(): return -1
	var k := int(fposmod(q.angle() - turn, TAU) / (PI / 2)) % 4
	for i in wards.size(): if wards[i].q == k and (size == 2 or q.distance_to(wards[i].c) < 24.0): return i
	return -1

func _lot(q: Vector2) -> Dictionary:
	var out := q.length() / rad
	var i := ward_at(q)
	var use: String = wards[i].use if i >= 0 else ""
	var f := _r.randf()
	var lot := {"w": 6.0, "d": 7.0, "floors": 1, "use": "house", "ward": i, "gap": 1.0, "back": 0.6, "skew": 0.03}
	var put := func(w0: float, w1: float, d0: float, d1: float, floors: int, gap: float, back: float) -> void:
		lot.w = _r.randf_range(w0, w1)
		lot.d = _r.randf_range(d0, d1)
		lot.floors = floors
		lot.gap = gap
		lot.back = back
	if size == 0:
		put.call(5.0, 7.4, 5.0, 6.4, 1, _r.randf_range(0.8, 3.0), _r.randf_range(0.8, 2.4))
		lot.skew = 0.14
		if f < 0.24:
			put.call(7.4, 9.4, 5.6, 6.6, 1, 3.0, 2.6)
			lot.use = "barn"
		return lot
	if size == 1:
		if out < 0.44: put.call(4.8, 6.4, 6.2, 7.6, 2 if f < 0.72 else 1, 0.4, 0.4)
		else: put.call(4.8, 6.8, 5.2, 6.6, 2 if f < 0.24 else 1, _r.randf_range(0.6, 2.6), _r.randf_range(0.4, 1.4))
		if use == "yard" and f > 0.45: lot.use = "workshop"
		elif out < 0.5 and f > 0.55: lot.use = "shop"
		elif out > 0.6 and f > 0.86: lot.use = "barn"
		return lot
	lot.skew = 0.02
	if out < 0.40: # the old town, tall and close
		put.call(5.0, 6.6, 7.4, 9.4, 3 if f < 0.55 else 2, 0.24, 0.4)
		if f > 0.4: lot.use = "shop"
	elif out > 0.84 or use == "poor":
		put.call(4.2, 5.4, 4.4, 6.0, 2 if use == "poor" and f < 0.35 else 1, _r.randf_range(0.3, 1.6), 0.4)
		lot.use = "hovel"
		lot.skew = 0.10
	else:
		match use:
			"merchants":
				if f < 0.22:
					put.call(8.0, 9.6, 10.0, 12.0, 2, 1.0, 0.8)
					lot.use = "warehouse"
				else:
					put.call(6.0, 7.8, 8.4, 10.6, 3 if f < 0.75 else 2, 0.3, 0.5)
					if f > 0.5: lot.use = "shop"
			"crafts":
				put.call(6.0, 8.4, 6.6, 8.6, 2 if f < 0.45 else 1, _r.randf_range(0.5, 2.4), 1.0)
				if f > 0.4: lot.use = "workshop"
			"citadel":
				put.call(5.4, 7.0, 6.4, 7.6, 2, 0.4, 0.6)
				if f < 0.26:
					put.call(10.0, 12.5, 5.6, 6.2, 1, 1.4, 0.8)
					lot.use = "barracks"
			"temple": put.call(5.4, 7.4, 5.8, 7.2, 2 if f < 0.5 else 1, _r.randf_range(0.6, 3.6), _r.randf_range(0.6, 2.4))
			_: put.call(6.8, 9.0, 6.2, 7.6, 2, _r.randf_range(3.5, 8.0), _r.randf_range(1.2, 3.2))
	return lot

## What is left behind the houses: orchards, gardens, drying greens, timber yards.
func _greenery() -> void:
	var most: int = [9, 20, 46][size]
	for r in ([7.5, 5.5, 3.8] if size > 0 else [6.0, 4.4]):
		var step: float = r * 0.9
		var m := int(rad / step)
		for i in range(-m, m + 1): for j in range(-m, m + 1):
			if greens.size() >= most: return
			var c := Vector2(i, j) * step + Vector2(_r.randf(), _r.randf())
			if c.length() < sq + 2.0 or not room_disc(c, r): continue
			var k := ward_at(c)
			var use: String = wards[k].use if k >= 0 else ""
			var kinds: Array = {"crafts": ["timber", "timber", "garden"], "yard": ["timber", "garden", "timber"], "merchants": ["court", "garden", "court"], "temple": ["graves", "orchard", "garden"], "chapel": ["graves", "orchard", "garden"], "poor": ["washing", "pigs", "washing"], "citadel": ["drill", "garden"], "gardens": ["orchard", "garden", "orchard"]}.get(use, ["garden", "orchard", "washing", "garden", "pigs"])
			greens.append({"c": c, "r": r, "kind": kinds[_r.randi() % kinds.size()], "ward": k})
			mark_disc(c, r, GREEN)

# ---------------------------------------------------------------- villages
func _village(t: Dictionary, roads: Array) -> void:
	sq = 10.0
	start_ley = turn
	var bag: Array = ["street", "street", "green", "farms"] if roads.size() > 1 else ["green", "farms", "green"]
	if highland: bag = ["rows", "rows", "farms", "street"]
	kind = bag[_r.randi() % bag.size()]
	if kind == "green": sq = 12.5
	shape = 2 if kind == "green" else 0
	_lean = _r.randf() * TAU
	_pave_square()
	_blocks.append([Vector2.ZERO, sq * 0.7])
	for line in roads: lay(line, 2.3, false, 0)
	for dir in [0.9, 0.9 + PI]: # a tower and a barricade on the ways in
		var gd := Vector2.from_angle(dir + turn)
		mark_disc(gd * (rad - 5.5) + gd.orthogonal() * 7.5, 2.6, KEPT)
		mark_disc(gd * (rad - 8.0) - gd.orthogonal() * 6.5, 2.4, KEPT)
	match kind:
		"rows": # terraces one above another
			var d := Vector2.from_angle(_r.randf() * TAU)
			for off in [-22.0, 22.0]: lay(_line(d, off, rad - 7.0, 0.5), 1.3, false, 2)
			lay(PackedVector2Array([d.orthogonal() * -22.0, d.orthogonal() * -sq]), 1.2, false, 2)
			lay(PackedVector2Array([d.orthogonal() * sq, d.orthogonal() * 22.0]), 1.2, false, 2)
		"farms":
			for i in 5 if roads.size() < 6 else 1: lay(_ray_v(turn + i * TAU / 5.0 + _r.randf_range(-0.25, 0.25), 27.0), 1.1, false, 2)
		"street": # one lane more than the roads make
			lay(_ray_v(turn + _r.randf() * TAU, 30.0), 1.2, false, 2)
	_services(t)
	_furnish_square()
	var ring := outline(12.0)
	ring.append(ring[0])
	_front(ring, 1.2, 1.0)
	for rank in [2, 0]: for way in ways.filter(func(x): return x.rank == rank): for s in [-1.0, 1.0]: _front(way.pts, way.half, s)
	_greenery()

func _ray_v(a: float, far: float) -> PackedVector2Array:
	var d := Vector2.from_angle(a)
	var s := d.orthogonal() * _r.randf_range(-4.0, 4.0)
	var out := PackedVector2Array()
	for i in 9: out.append(d * lerpf(sq - 1.0, far, i / 8.0) + s * sin(i / 8.0 * PI))
	return out

# ---------------------------------------------------------------- checking it
## Everywhere that can be walked to from the middle of the square, as cells.
func reachable() -> PackedByteArray:
	var seen := PackedByteArray()
	seen.resize(n * n)
	var todo := PackedInt32Array([n / 2 * n + n / 2])
	seen[todo[0]] = 1
	while not todo.is_empty():
		var c := todo[-1]
		todo.remove_at(todo.size() - 1)
		for step in [1, -1, n, -n]:
			var q: int = c + step
			if q < 0 or q >= n * n or seen[q] or grid[q] == HOUSE: continue
			if step in [1, -1] and q / n != c / n: continue
			seen[q] = 1
			todo.append(q)
	return seen

func picture(k := 4) -> Image: # the plan as a surveyor would draw it
	var im := Image.create(n * k, n * k, false, Image.FORMAT_RGB8)
	var tones := [Color(0.80, 0.80, 0.66), Color(0.62, 0.60, 0.56), Color(0.45, 0.30, 0.24), Color(0.74, 0.76, 0.72), Color(0.52, 0.68, 0.42)]
	for j in n: for i in n: im.fill_rect(Rect2i(i * k, j * k, k, k), tones[grid[j * n + i]] if Vector2(i + 0.5 - n / 2, j + 0.5 - n / 2).length() < rad else Color(0.70, 0.78, 0.60))
	var rect := func(c: Vector2, hx: float, hz: float, rot: float, col: Color) -> void:
		var x := Vector2(cos(rot), -sin(rot))
		var z := Vector2(sin(rot), cos(rot))
		for i in range(-int(hx * k), int(hx * k) + 1): for j in range(-int(hz * k), int(hz * k) + 1):
			var q := (c + x * i / k + z * j / k + Vector2.ONE * n / 2.0) * k
			if q.x >= 0 and q.y >= 0 and q.x < n * k and q.y < n * k: im.set_pixel(int(q.x), int(q.y), col if j < int(hz * k) - k else col.darkened(0.4))
	var hues := {"house": Color("#c8674a"), "shop": Color("#e09a50"), "workshop": Color("#8d6cb0"), "warehouse": Color("#7a5a3a"), "hovel": Color("#a58f63"), "barn": Color("#93503a"), "barracks": Color("#56749c")}
	for p in plots: rect.call(p.pos, p.w * 0.5, p.d * 0.5, p.rot, hues.get(p.use, Color("#f0e060")))
	for s in seats: rect.call(seats[s].pos, 4.0, 3.5, seats[s].rot, Color("#3f8fc0"))
	for s in stalls: rect.call(s.pos, 1.8, 1.0, s.rot, Color.WHITE)
	for q in [[ley, Color.CYAN, 4.0], [well, Color.BLUE, 1.2], [banner, Color.RED, 1.0]]: rect.call(q[0], q[2], q[2], 0.0, q[1])
	return im
