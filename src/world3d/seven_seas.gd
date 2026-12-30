class_name SevenSeas extends RefCounted
## What the stair is made of. Everything is drawn about the foot of it, with x to the right, y up and the way up along -z, and nothing here knows any story.
## See Soundings for the measurements, and Crossing for what happens on it.
const STONE := Color("#cdb48c")
const PALE := Color("#e0cda6")
const DARK := Color("#8f7a5c")
const PAINT := [Color("#d9c49a"), Color("#c98f62"), Color("#e6d9bb"), Color("#7fa3a0"), Color("#cfa24e"), Color("#b9805f")]
const CLOTH := [Color("#d08a4a"), Color("#3f7f78"), Color("#8c4a5c"), Color("#c9b35a")]

static func p(u: float, v: float, y: float) -> Vector3: return Vector3(v, y, -u)
static func _slab(b: MB, u0: float, u1: float, v0: float, v1: float, y0: float, y1: float, col: Color) -> void:
	b.box(p((u0 + u1) * 0.5, (v0 + v1) * 0.5, (y0 + y1) * 0.5), Vector3(v1 - v0, y1 - y0, u1 - u0), col)

static func quay(k: int) -> float: return Soundings.level(k) + 0.68 # the stone edge of each sea. It is as high as the second landing beside it
static func water(k: int) -> float: return Soundings.level(k) - (1.72 if k == 0 else 0.0) # the lowest of them is nearly out

static func build(seed_: int, mat: Material) -> Node3D:
	var node := Node3D.new()
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	var b := MB.new()
	var stone := b.surface(RegionalArt.material(RegionalArt.Surface.STONE), 2.4)
	var floor_ := b.surface(RegionalArt.material(RegionalArt.Surface.PAVER), 2.2)
	_stair(stone, floor_)
	for k in range(-1, Soundings.SEAS): _sea(b, stone, floor_, mat, k, r)
	_gate(b, stone, mat)
	_rooms(b, stone, r)
	_top(b, stone, floor_, r)
	_foot(b, stone, floor_, r)
	_small_harbour(b, floor_)
	var m := b.node()
	m.visibility_range_end = 1500.0
	node.add_child(m)
	return node

static func _stair(stone: MB, floor_: MB) -> void:
	for i in Soundings.FLIGHTS:
		var u0 := i * Soundings.FLIGHT
		var y0 := Soundings.FOOT + i * Soundings.RISE
		for j in Soundings.STEPS:
			var u := u0 + j * Soundings.TREAD
			_slab(floor_, u, u + Soundings.TREAD + 0.05, -3.3, 3.3, y0 - 0.9, y0 + (j + 1) * Soundings.UP, STONE.lightened(0.05 * (j % 2)))
		_slab(floor_, u0 + Soundings.STEPS * Soundings.TREAD, u0 + Soundings.FLIGHT, -3.3, 3.3, y0 - 0.6, y0 + Soundings.RISE, PALE)
		_slab(stone, u0, u0 + Soundings.FLIGHT + 0.02, 3.3, 3.75, y0 - 3.0, y0 + Soundings.RISE + 0.12, DARK) # what holds the rooms up

static func _sea(b: MB, stone: MB, floor_: MB, mat: Material, k: int, r: RandomNumberGenerator) -> void:
	if k < 0: return
	var u0 := k * Soundings.SEA
	var u1 := u0 + Soundings.SEA
	var top := quay(k)
	var under := Soundings.level(k - 1) - 6.0
	var far := -Soundings.FAR
	_slab(stone, u0, u1, -Soundings.BANK, -3.8, under, top - 0.12, STONE) # the quay along the stair
	_slab(floor_, u0, u1, -Soundings.BANK, -3.8, top - 0.13, top, PALE)
	var gap := u0 + Soundings.FLIGHT * 2.0 - 1.5 # where you can step across
	for i in int(Soundings.SEA / 1.24): # a wall between the quay and the stair, lower and lower, and then a rail
		var u := u0 + i * 1.24
		var y := maxf(top, Soundings.stair(u + 0.6)) + 0.85
		if absf(u + 0.62 - gap) < 1.5: y = top - 0.02
		_slab(stone, u, u + 1.24, -3.8, -3.3, under, y, STONE.darkened(0.06 * (i % 2)))
	for x: Array in [[u0 - 1.7, u0, far - 9.0, -Soundings.BANK + 0.1, under, top + 0.1]]: _slab(stone, x[0], x[1], x[2], x[3], x[4], x[5], STONE.darkened(0.08)) # the dam that holds it
	for i in 15: # with ribs
		var v := lerpf(far - 4.0, -Soundings.BANK - 3.0, i / 14.0)
		if absf(v + 57.0) < 9.5 or absf(v + 21.0) < 6.5: continue
		stone.box(p(u0 - 2.1, v, (under + top) * 0.5 - 0.4), Vector3(1.3, top - under - 0.8, 1.3), DARK.lightened(0.12))
	for i in 24: # and bollards along the top of it
		var v := lerpf(far, -Soundings.BANK - 2.0, i / 23.0)
		if absf(v + 57.0) > 9.0 and absf(v + 21.0) > 5.5: b.cyl(p(u0 - 0.85, v, top + 0.1), 0.20, 0.15, 0.55, Color("#4a4238"), 7)
	for s: float in [-1.0, 1.0]: # the lock that a ship goes through
		stone.box(p(u0 - 1.0, -21.0 + s * 5.6, (under + top) * 0.5 + 1.6), Vector3(1.6, top - under + 3.0, 4.0), PALE)
		b.box(p(u0 - 0.9, -21.0 + s * 2.35, (under + top) * 0.5 - 0.3), Vector3(4.7, top - under + 0.6, 0.35), Color("#5a4634"), Vector3(0, s * 0.10, 0))
		for i in 4: b.box(p(u0 - 1.2, -21.0 + s * 2.35, lerpf(under + 3.0, top - 0.8, i / 3.0)), Vector3(4.6, 0.22, 0.2), Color("#3a3029"), Vector3(0, s * 0.10, 0))
	var w := b.surface(mat)
	var y1 := water(k)
	if k > 0: _sheet(w, u0, u1 - 1.6, far - 8.0, -Soundings.BANK, y1)
	var lip := top - 0.55 # what comes over the top, white, all day long
	var foot := water(k - 1) if k > 0 else 0.0
	if k != 0: _fall(w, u0 - 1.9, -57.0, 14.0, lip, foot)
	else: _fall(w, u0 - 1.9, -57.0, 2.2, lip - 1.0, foot) # nearly out
	for i in 3: # ships
		var v: float = [-34.0, -78.0, -96.0][i] + r.randf_range(-3.0, 3.0)
		var u: float = u0 + [24.0, 14.0, 26.0][i] + r.randf_range(-3.0, 3.0)
		if k == 0: _aground(b, p(u, v, y1 - 0.2), r)
		else: Sites.ship(b, p(u, v, y1), r.randf_range(-0.5, 0.5) + (PI if r.randf() < 0.5 else 0.0), Color(0.40, 0.27, 0.17).lightened(r.randf() * 0.15), Color(0.88, 0.83, 0.70), CLOTH[r.randi() % 4])
	for i in 3: Dressing.rowboat(b, p(u0 + 5.0 + i * 9.0, -Soundings.BANK - 1.6, y1 + (0.05 if k > 0 else 0.1)), r.randf_range(-0.3, 0.3), CLOTH[i])
	for i in 3: # and what stands about on any quay
		var at := p(u0 + 19.0 + i * 5.2, -8.6, top)
		match (i + k) % 4:
			0: Dressing.barrel(b, at, 0.9)
			1: Dressing.crate(b, at, r.randf() * 2.0, 0.7)
			2: Dressing.sacks(b, at, r.randf() * 2.0)
			3: Dressing.washing(b, at, at + Vector3(0.6, 0, -5.0), r)
	for i in 3: b.cyl(p(u0 + 4.0 + i * 12.0, -9.5, top), 0.20, 0.15, 0.55, Color("#4a4238"), 7)
	var post := p(u0 + 15.5, -7.2, top) # the bowl
	b.cyl(post, 0.16, 0.12, 0.95, DARK, 7)
	b.cyl(post + Vector3.UP * 0.95, 0.18, 0.40, 0.20, Color("#6f8f8a"), 14)
	b.cyl(post + Vector3.UP * 1.12, 0.35, 0.35, 0.02, Color("#9fc4c8"), 14)
	b.cyl(post + Vector3(0.9, 0, 0.3), 0.19, 0.17, 0.42, Dressing.WOOD, 7)
	hanging_fire(b, p(u0 + 11.0, -5.0, top), 3.0)
	for i in 5: # whoever lives across the water
		var v := far - 13.0 - r.randf() * 4.0
		_house(b, p(u0 + 4.0 + i * 7.2, v, Soundings.level(k) + 1.0), PI * 0.5, Vector3(5.8, r.randf_range(3.0, 6.4), 5.0), r)

static func _sheet(w: MB, u0: float, u1: float, v0: float, v1: float, y: float) -> void: # flat water. It is drawn in strips, so that it does not look like a river
	var n := 7
	for i in n:
		var a := lerpf(v0, v1, float(i) / n)
		var z := lerpf(v0, v1, float(i + 1) / n)
		var q := [p(u1, a, y), p(u1, z, y), p(u0, a, y), p(u0, z, y)]
		var below: Vector3 = (q[0] + q[3]) * 0.5 - Vector3.UP * 9.0
		w.tri(q[0], q[1], q[2], below, Color(0.13, 0.36, 0.40), PackedVector2Array([Vector2(0.2, i * 3.0), Vector2(0.8, i * 3.0), Vector2(0.2, i * 3.0 + 9.0)]))
		w.tri(q[1], q[3], q[2], below, Color(0.13, 0.36, 0.40), PackedVector2Array([Vector2(0.8, i * 3.0), Vector2(0.8, i * 3.0 + 9.0), Vector2(0.2, i * 3.0 + 9.0)]))
static func _fall(w: MB, u: float, v: float, wide: float, from: float, to: float) -> void:
	var tint := Color(0.62, 0.78, 0.80)
	var steps := 5
	var last := [p(u + 1.6, v - wide * 0.5, from), p(u + 1.6, v + wide * 0.5, from)]
	for i in range(1, steps + 1):
		var k := float(i) / steps
		var out_ := 0.35 + 1.1 * sqrt(k)
		var next := [p(u - out_, v - wide * 0.5, lerpf(from, to, k * k)), p(u - out_, v + wide * 0.5, lerpf(from, to, k * k))]
		var behind: Vector3 = (last[0] + next[1]) * 0.5 + Vector3(0, -2.0, -8.0)
		var a := (i - 1) * 2.0
		w.tri(last[0], last[1], next[0], behind, tint, PackedVector2Array([Vector2(0, a), Vector2(1, a), Vector2(0, a + 2.0)]))
		w.tri(last[1], next[1], next[0], behind, tint, PackedVector2Array([Vector2(1, a), Vector2(1, a + 2.0), Vector2(0, a + 2.0)]))
		last = next

static func hanging_fire(b: MB, at: Vector3, h: float) -> void: # nobody here would light one on the ground
	b.cyl(at, 0.09, 0.06, h, Color("#3d3a36"), 6)
	b.box(at + Vector3(0.45, h - 0.05, 0), Vector3(1.0, 0.08, 0.08), Color("#3d3a36"))
	pot(b, at + Vector3(0.88, h - 0.95, 0))
static func pot(b: MB, at: Vector3) -> void:
	for i in 3: b.box(at + Vector3(cos(i * 2.1) * 0.12, 0.55, sin(i * 2.1) * 0.12), Vector3(0.02, 0.8, 0.02), Color("#2e2b28"), Vector3(sin(i * 2.1) * 0.28, 0, -cos(i * 2.1) * 0.28))
	b.cyl(at, 0.12, 0.27, 0.24, Color("#352f2c"), 9)
	for i in 5: b.surface(Dressing.pane()).ball(at + Vector3(cos(i * 2.5) * 0.12, 0.26, sin(i * 2.5) * 0.12), 0.10, Color("#c8541c"), 0.8, 5)

static func _house(b: MB, at: Vector3, yaw: float, size: Vector3, r: RandomNumberGenerator, door := true) -> void: # flat-roofed, plastered, with a tap by the door
	var bs := Basis(Vector3.UP, yaw)
	var turn := Vector3(0, yaw, 0)
	var col: Color = PAINT[r.randi() % PAINT.size()]
	b.surface(RegionalArt.material(RegionalArt.Surface.PLASTER)).box(at + Vector3(0, size.y * 0.5 - 1.5, 0), Vector3(size.x, size.y + 3.0, size.z), col, turn)
	b.box(at + Vector3(0, size.y + 0.12, 0), Vector3(size.x + 0.3, 0.24, size.z + 0.3), col.darkened(0.16), turn)
	for i in 2: b.box(at + bs * Vector3([-1, 1][i] * size.x * 0.5, size.y + 0.45, 0), Vector3(0.22, 0.5, size.z), col.lightened(0.08), turn)
	if r.randf() < 0.3: b.ball(at + Vector3(0, size.y + 0.2, 0), minf(size.x, size.z) * 0.36, Color("#e8dfc8"), 0.8, 10)
	if door: b.box(at + bs * Vector3(size.x * 0.18, 1.05, size.z * 0.5 + 0.02), Vector3(1.05, 2.1, 0.12), CLOTH[r.randi() % 4].darkened(0.25), turn)
	for i in int(size.y / 2.9):
		for s: float in [-0.30, 0.02] if i == 0 and door else [-0.30, 0.02, 0.32]:
			b.surface(Dressing.pane()).box(at + bs * Vector3(size.x * s, 1.55 + i * 2.8, size.z * 0.5 + 0.02), Vector3(0.62, 0.85, 0.10), Color("#4a4236"), turn)
			b.box(at + bs * Vector3(size.x * s, 1.08 + i * 2.8, size.z * 0.5 + 0.08), Vector3(0.85, 0.09, 0.26), DARK, turn)
	if r.randf() < 0.45: Sites.awning(b, at + bs * Vector3(size.x * 0.1, 0, size.z * 0.5 + 1.0), yaw, size.x * 0.7, 1.7, CLOTH[r.randi() % 4])

static func _aground(b: MB, at: Vector3, r: RandomNumberGenerator) -> void: # a ship lying over on its side, and a family in it
	var since := b.mark()
	Sites.ship(b, Vector3.ZERO, 0.0, Color(0.45, 0.33, 0.23), Color(0.80, 0.74, 0.62), CLOTH[r.randi() % 4])
	var lean := Basis.from_euler(Vector3(0, r.randf_range(-0.5, 0.5), 0.34 * (1.0 if r.randf() < 0.5 else -1.0)))
	for i in range(since[""], b.v.size()):
		b.v[i] = at + lean * b.v[i] + Vector3.UP * 0.9
		b.n[i] = lean * b.n[i]
	Dressing.washing(b, at + Vector3(-3.0, 0.1, 5.0), at + Vector3(4.0, 0.1, 6.0), r)
	b.box(at + Vector3(2.8, 1.0, 0), Vector3(0.08, 2.8, 0.08), Dressing.WOOD, Vector3(0, 0, 0.35)).box(at + Vector3(2.8, 1.0, 0.7), Vector3(0.08, 2.8, 0.08), Dressing.WOOD, Vector3(0, 0, 0.35))
	for i in 6: b.box(at + Vector3(3.2 - i * 0.16, 0.0 + i * 0.42, 0.35), Vector3(0.07, 0.07, 0.75), Dressing.WOOD)

static func _rooms(b: MB, stone: MB, r: RandomNumberGenerator) -> void: # one landing to a year, and each a room, with the papers of that year in it
	for i in Soundings.FLIGHTS:
		var mid := (i + 1) * Soundings.FLIGHT - 1.5
		var y := Soundings.FOOT + (i + 1) * Soundings.RISE
		if i in [17, 18]: continue # the old harbour is there
		var col: Color = PAINT[(i * 5) % PAINT.size()]
		var h := 3.3 + 0.5 * (i % 3)
		b.surface(RegionalArt.material(RegionalArt.Surface.PLASTER)).box(p(mid - 0.2, 7.6, y + h * 0.5 - 2.0), Vector3(7.6, h + 4.0, 5.9), col)
		b.box(p(mid - 0.2, 7.6, y + h + 0.12), Vector3(7.9, 0.24, 6.15), col.darkened(0.18))
		b.box(p(mid, 3.74, y + 1.12), Vector3(0.16, 2.24, 1.15), Color("#4d5f5c") if i % 2 == 0 else Color("#6a4632")) # its door
		b.box(p(mid, 3.70, y + 2.34), Vector3(0.24, 0.20, 1.5), DARK)
		b.surface(Dressing.pane()).box(p(mid - 1.7, 3.74, y + 1.7), Vector3(0.12, 0.8, 0.7), Color("#4a4236"))
		if i % 3 == 0: pot(b, p(mid + 1.1, 3.1, y + 2.5))
		if i % 4 == 1: for j in 5: b.box(p(mid - 1.0 + j * 0.05, 3.35, y + 0.06 + j * 0.11), Vector3(0.36, 0.10, 0.5), Color("#e6dcc0").darkened(0.05 * (j % 2)), Vector3(0, j * 0.2, 0)) # what would not go in
	for i in 34: # and the town behind them
		var u := 6.0 + i * 6.6 + r.randf_range(-1.0, 1.0)
		var v: float = [17.5, 26.5, 35.0][i % 3] + r.randf_range(-1.0, 1.0)
		if u > 100.0 and u < 124.0 and v < 31.0: continue
		_house(b, p(u, v, Soundings.FOOT + u * Soundings.RISE / Soundings.FLIGHT - 1.3 + maxf(v - 20.0, 0.0) * 0.1), -PI * 0.5, Vector3(5.6, r.randf_range(3.0, 7.0), 5.4), r)

static func _small_harbour(b: MB, floor_: MB) -> void: # halfway up a dry cliff. A ship sailed from here
	var u := 18.0 * Soundings.FLIGHT
	var y := Soundings.FOOT + 18.0 * Soundings.RISE
	_slab(floor_, u - 5.0, u + 4.6, 3.3, 15.0, y - 4.0, y, PALE.darkened(0.12))
	for i in 10: b.cyl(p(u - 4.0 + i * 0.9, 13.6, y), 0.22, 0.17, 0.75, Color("#5d564a") if i != 3 else Color("#2f7fa0"), 8) # somebody has always kept one of them painted
	b.box(p(u + 3.4, 8.0, y + 0.3), Vector3(6.0, 0.6, 0.4), STONE)
	Dressing.rowboat(b, p(u + 0.4, 9.8, y + 0.05), 1.3, Color("#7a6a52"))

static func _top(b: MB, stone: MB, floor_: MB, r: RandomNumberGenerator) -> void:
	var u0 := Soundings.LONG
	var y := Soundings.TOP
	_slab(floor_, u0, u0 + 42.0, -9.0, 36.0, y - 0.6, y, PALE)
	_slab(stone, u0 - 0.1, u0 + 42.2, -9.6, -9.0, y - 9.0, y + 0.95, STONE)
	_slab(stone, u0 - 0.4, u0, 3.3, 36.6, y - 9.0, y + 0.95, STONE)
	_slab(stone, u0 - 0.4, u0, -9.6, -3.3, y - 9.0, y + 0.95, STONE)
	_slab(stone, u0, u0 + 42.2, 36.0, 36.6, y - 6.0, y + 0.95, STONE)
	for i in 12: # the back wall, which is all doors
		var v := -6.8 + i * 3.6
		stone.box(p(u0 + 42.6, v, y + 2.6), Vector3(3.6, 6.4, 1.4), PALE.darkened(0.04 * (i % 2)))
		b.box(p(u0 + 41.86, v, y + 1.3), Vector3(1.4, 2.6, 0.16), Color("#4d5f5c") if i % 3 else Color("#6a4632"))
		b.surface(Dressing.pane()).box(p(u0 + 41.86, v, y + 3.9), Vector3(1.0, 1.0, 0.12), Color("#4a4236"))
	for i in 5: for s: float in [6.0, 24.0]: # and a roof of cloth over where they sit
		var at := p(u0 + 13.0 + i * 5.6, s, y)
		b.cyl(at, 0.20, 0.15, 5.0, PALE.lightened(0.1), 9)
		b.cyl(at, 0.36, 0.30, 0.35, STONE, 9)
	for i in 4:
		var a := p(u0 + 13.0 + i * 5.6, 6.0, y + 5.0)
		for j in 6:
			var sag := [0.0, 0.5, 0.75, 0.75, 0.5, 0.0]
			var z := lerpf(6.0, 24.0, j / 6.0)
			var c: Color = CLOTH[0] if j % 2 == 0 else Color("#efe2c4")
			b.box(p(u0 + 15.8 + i * 5.6, z + 1.5, y + 4.9 - sag[j]), Vector3(3.05, 0.05, 5.6), c, Vector3(0, 0, [-0.16, -0.08, 0.0, 0.0, 0.08, 0.16][j]))
		if i % 2 == 0: pot(b, a + Vector3(9.0, -2.2, -2.8))
	for i in 6: b.box(p(u0 + 9.0 + i * 0.02, -5.6 + i * 0.03, y + 0.35 + i * 0.16), Vector3(0.8, 0.14, 0.6), Color("#e6dcc0").darkened(0.05 * (i % 2)), Vector3(0, i * 0.13, 0))
	b.box(p(u0 + 5.0, -2.4, y + 1.2), Vector3(0.5, 0.35, 0.4), CLOTH[1]) # you take a number
	b.cyl(p(u0 + 5.0, -2.4, y), 0.05, 0.05, 1.1, Dressing.WOOD, 6)
	var sign := p(u0 + 10.3, 3.0, y)
	b.cyl(sign, 0.04, 0.04, 1.5, Dressing.WOOD, 5)
	var w := p(u0 + 2.2, -8.3, y) # the small wheel, that works the large one
	stone.box(w + Vector3(0, 0.5, 0), Vector3(0.7, 1.0, 0.6), STONE)
	for i in 10:
		var a := TAU * i / 10.0
		b.box(w + Vector3(0.42, 1.15 + sin(a) * 0.46, cos(a) * 0.46), Vector3(0.10, 0.09, 0.30), Color("#3d3a36"), Vector3(-a + PI * 0.5, 0, 0))
		if i % 2 == 0: b.box(w + Vector3(0.42, 1.15, 0), Vector3(0.07, 0.92, 0.07), Color("#3d3a36"), Vector3(-a + PI * 0.5, 0, 0))
	for i in 5: b.box(p(u0 + 1.4 - i * 0.6, -10.0 - i * 9.6, y + 1.4 + i * 0.5), Vector3(9.7, 0.07, 0.07), Color("#8a7a5a"), Vector3(0, 0.06, -0.05)) # and the rope between them
	b.box(w + Vector3(0.1, 1.05, 0.52), Vector3(0.5, 0.34, 0.03), Color("#e6dcc0")) # a towel
	b.box(sign + Vector3(0, 1.55, 0.04), Vector3(1.5, 0.42, 0.05), Color("#efe6cd"))
	for s: float in [-3.0, 33.0]: for d: float in [8.0, 30.0]: hanging_fire(b, p(u0 + d, s, y), 3.2)

static func _gate(b: MB, stone: MB, mat: Material) -> void: # the first sluice, and what is behind it
	var u := Soundings.LONG
	var under := Soundings.level(Soundings.SEAS - 1) - 6.0
	var top := Soundings.level(Soundings.SEAS) + 1.2
	_slab(stone, u - 1.7, u, -Soundings.FAR - 9.0, -9.6, under, top, STONE.darkened(0.10))
	for s: float in [-1.0, 1.0]:
		stone.box(p(u - 1.2, -57.0 + s * 12.0, (under + top) * 0.5 + 5.0), Vector3(6.0, top - under + 10.0, 5.0), PALE)
		b.box(p(u - 1.2, -57.0 + s * 12.0, top + 10.2), Vector3(6.8, 0.6, 5.8), DARK)
	stone.box(p(u - 1.2, -57.0, top + 8.4), Vector3(20.0, 1.8, 3.0), PALE.darkened(0.06))
	for i in 9: b.box(p(u - 2.0, -65.0 + i * 2.0, top + 1.6), Vector3(1.9, 12.0, 0.5), Color("#5d6a68").darkened(0.05 * (i % 2)))
	for i in 12: # the wheel. You really should not
		var a := TAU * i / 12.0
		b.box(p(u - 3.2, -57.0 + cos(a) * 2.2, top + 8.4 + sin(a) * 2.2), Vector3(1.25, 0.2, 0.2), Color("#3d3a36"), Vector3(0, 0, a + PI * 0.5))
		if i % 2 == 0: b.box(p(u - 3.2, -57.0 + cos(a) * 1.1, top + 8.4 + sin(a) * 1.1), Vector3(2.2, 0.13, 0.13), Color("#3d3a36"), Vector3(0, 0, a))
	_sheet(b.surface(mat), u, u + Soundings.DEEP - 14.0, -Soundings.FAR - 8.0, -9.6, Soundings.level(Soundings.SEAS) + 0.2)
	for i in 4: # above that there is snow
		var at := p(u + 175.0 + 40.0 * (i % 2), -200.0 + i * 95.0, 0.0)
		var tall: float = [118.0, 150.0, 132.0, 96.0][i]
		stone.cyl(at, 105.0, 34.0, tall * 0.62, Color("#8e8f8c"), 9)
		b.cyl(at + Vector3.UP * tall * 0.62, 34.4, 3.0, tall * 0.38, Color("#eef2f4"), 9)

static func _foot(b: MB, stone: MB, floor_: MB, r: RandomNumberGenerator) -> void: # the quay, thirty feet too high, and what has been added to the bottom of it
	var y := Soundings.FOOT
	_slab(stone, -8.0, 0.0, -9.6, 24.0, -7.0, y - 0.1, STONE.darkened(0.1))
	_slab(floor_, -8.0, 0.05, -9.6, 24.0, y - 0.1, y, PALE)
	for i in 42: b.box(p(-8.3 - i * 0.62, 6.0 + r.randf_range(-0.05, 0.05), y - 0.07), Vector3(3.8, 0.13, 0.56), Dressing.WOOD.lightened(0.10 + r.randf() * 0.14))
	for i in 9: for s: float in [-1.0, 1.0]: b.cyl(p(-9.0 - i * 3.1, 6.0 + s * 1.7, -6.0), 0.17, 0.15, y + 6.0 + (0.7 if i % 2 == 0 else 0.0), Dressing.WOOD.darkened(0.18 * r.randf()), 6)
	for q: Array in [[-7.0, 11.0], [-7.2, 17.0], [-2.0, 20.0]]: Dressing.crate(b, p(q[0], q[1], y), r.randf() * 3.0, 0.7)
	Dressing.barrel(b, p(-6.4, 12.1, y), 0.9)
	for i in 2: # nets
		var q := p(-1.6, 9.0 + i * 3.4, y)
		for s: float in [0.0, 2.8]: b.cyl(q + Vector3(s, 0, 0), 0.05, 0.04, 2.3, Dressing.WOOD, 5)
		Dressing.hanging(b, q + Vector3(0, 2.2, 0), q + Vector3(2.8, 2.2, 0), 1.5, Color(0.42, 0.42, 0.36))
	hanging_fire(b, p(-5.0, -3.4, y), 3.1)
	hanging_fire(b, p(-5.0, 14.5, y), 3.1)
	for i in 4: _house(b, p(-3.6 + r.randf_range(-0.3, 0.3), 28.0 + i * 6.4, y - 0.4), PI, Vector3(5.6, r.randf_range(3.0, 6.0), 5.0), r)

## The boat that Skerry rows: ten oars, and an eye on either side of the bow. Her bow is towards -z.
static func longboat(oars := true) -> MeshInstance3D:
	var b := MB.new()
	var wood := Color("#6d5138")
	var at := func(u: float, side: float, k: int) -> Vector3:
		var wide: float = 1.55 * (1.0 - pow(absf(u), 2.8)) * [0.10, 0.84, 1.0][k]
		return Vector3(wide * side, [-0.45, 0.10, 0.72][k] + pow(absf(u), 3.0) * [0.35, 0.8, 1.35][k], u * 6.6)
	for i in 14:
		var u0 := -1.0 + i / 7.0
		var u1 := u0 + 1.0 / 7.0
		for side: float in [-1.0, 1.0]: for k in 2:
			var q := [at.call(u0, side, k), at.call(u1, side, k), at.call(u1, side, k + 1), at.call(u0, side, k + 1)]
			var mid := Vector3(0, 0.5, (u0 + u1) * 3.3)
			for v: Array in [[0, 1, 2], [0, 2, 3]]:
				b.tri(q[v[0]], q[v[1]], q[v[2]], mid, wood.darkened(0.1 * (i % 2)))
				b.tri(q[v[0]], q[v[1]], q[v[2]], mid + Vector3(side * 40.0, 0, 0), wood.lightened(0.10))
		b.box(Vector3(0, -0.02, (u0 + u1) * 3.3), Vector3(2.4 * (1.0 - pow(absf(u0 + u1) * 0.5, 2.4)), 0.05, 0.92), wood.lightened(0.16))
	for i in 5:
		var z := -3.4 + i * 1.6
		b.box(Vector3(0, 0.36, z), Vector3(2.6, 0.07, 0.30), wood.lightened(0.08))
		if oars: for s: float in [-1.0, 1.0]: Flora.limb(b, Vector3(s * 0.5, 0.85, z + 0.3), Vector3(s * 3.9, -0.12, z - 0.5), 0.035, 0.05, Dressing.WOOD.lightened(0.2), 5)
	for s: float in [-1.0, 1.0]:
		b.ball(Vector3(s * 0.66, 0.95, -5.4), 0.20, Color("#efe8d6"), 0.8)
		b.ball(Vector3(s * 0.76, 0.95, -5.5), 0.10, Color("#26303a"))
	return b.node()

## An island of pear trees, about as big as a barn. x is along it.
static func orchard(seed_: int) -> Node3D:
	var node := Node3D.new()
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	var b := MB.new()
	b.cyl(Vector3(0, -1.6, 0), 5.6, 7.4, 2.0, Color("#6b5a43"), 14)
	b.cyl(Vector3(0, 0.4, 0), 7.4, 6.9, 0.35, Color("#7d8f4e"), 14)
	for i in 16: b.cyl(Vector3(cos(i * TAU / 16) * 7.1, -1.2, sin(i * TAU / 16) * 7.1), 0.10, 0.08, 2.3, Dressing.WOOD.darkened(0.1 * (i % 3)), 5)
	b.box(Vector3(2.6, 1.7, -2.0), Vector3(2.4, 2.0, 2.0), Color("#c98f62")).box(Vector3(2.6, 2.8, -2.0), Vector3(2.8, 0.2, 2.4), Color("#8a5a3c"))
	b.surface(Dressing.pane()).box(Vector3(2.6, 1.7, -0.96), Vector3(0.6, 0.6, 0.1), Color("#4a4236"))
	Dressing.washing(b, Vector3(-1.5, 0.7, 3.6), Vector3(3.0, 0.7, 3.8), r)
	b.box(Vector3(-3.0, 0.1, 7.05), Vector3(4.4, 0.9, 0.12), Color("#efe6cd"))
	node.add_child(b.node())
	for i in 7:
		var t := MeshInstance3D.new()
		t.mesh = Flora.mesh("apple", i % 2)
		t.material_override = null
		t.position = Vector3(cos(i * 0.9) * (2.4 + 2.8 * (i % 2)), 0.65, sin(i * 0.9) * (2.4 + 2.8 * (i % 2)))
		t.rotation.y = r.randf() * TAU
		t.scale = Vector3.ONE * r.randf_range(0.8, 1.05)
		node.add_child(t)
	return node
