class_name Crowning extends RefCounted
## What you walk towards. Each kind of realm has one thing in its capital that can be seen from the road, and it stands where other cities have their keep.
## It belongs to whoever built the city, and stays when the city changes hands. x is across, z is towards the square.
const DOORS := {"valmere": Vector2(0, 11.4), "drakhan": Vector2(0, 5.6), "sarn": Vector2(0, 7.5), "dawnsee": Vector2(0, 12.3), "ulvar": Vector2(8.0, 5.1),
	"college": Vector2(0, 11.2), "greenhold": Vector2(0, 9.4), "skerry": Vector2(-6.2, 9.6), "ysmerin": Vector2(0, -3.0), "maravel": Vector2(0, 10.6)}
const COATS := [Color("#8a4b3c"), Color("#4d6a83"), Color("#6b7a44"), Color("#a5834a"), Color("#6d5673"), Color("#8b8578"), Color("#45575a")]
static var _lit: StandardMaterial3D
var b: MB
var p: Vector3
var rot := 0.0
var bs: Basis
var stone: MB
var col: Color
var mark: Color
var r := RandomNumberGenerator.new()

static func words(kind: String, what: String) -> String: return Content.file("capitals").get(kind, {}).get(what, "")
static func door(kind: String) -> Vector2: return DOORS.get(kind, Vector2(0, 8.6))

static func warm_up() -> void: lit()
static func lit() -> StandardMaterial3D: # what burns by day as well
	if _lit == null:
		_lit = StandardMaterial3D.new()
		_lit.vertex_color_use_as_albedo = true
		_lit.vertex_color_is_srgb = true
		_lit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return _lit

## Everything solid about it: [x, z, half across, half deep, height, turned], or [x, z, radius, height].
static func solid(kind: String) -> Array:
	match kind:
		"valmere": return [[0, 0, 10.6, 10.6, 25.0, 0.0]]
		"drakhan": return [[-6.2, 0, 4.4, 9.2, 26.0, 0.0], [6.2, 0, 4.4, 9.2, 26.0, 0.0], [0, -2.2, 2.2, 6.6, 20.0, 0.0]]
		"sarn": return [[0, 0, 6.6, 6.6, 30.0, 0.0]] + [[-1, -1], [1, -1], [-1, 1], [1, 1]].map(func(s): return [s[0] * 9.0, s[1] * 9.0, 1.9, 1.9, 24.0, 0.0])
		"dawnsee": return [[0, 0, 11.6, 31.0]]
		"ulvar": return [[-8.4, 0, 2.6, 4.2, 20.0, 0.0], [8.4, 0, 2.6, 4.2, 20.0, 0.0], [-11.6, 0, 3.0, 26.0], [11.6, 0, 3.0, 26.0], [-4.6, -10.0, 2.3, 3.0], [4.4, -10.8, 2.7, 3.4], [0.2, 0.6, 0.6, 1.0]]
		"college": return [[0, 0, 10.4, 10.4, 20.0, 0.0]]
		"greenhold": return [[0, -1.0, 11.4, 9.4, 18.0, 0.0], [-13.2, 3.0, 1.2, 20.0], [13.0, -5.0, 1.2, 20.0]]
		"skerry": return [[0, -1.6, 10.8, 9.6, 17.0, 0.0]]
		"ysmerin":
			var out := [[0, 0, 0.6, 1.0], [0, -6.2, 2.4, 2.2, 3.4, 0.0]]
			for i in 9:
				var a := (i + 0.5) * TAU / 9.0
				out.append([sin(a) * 11.6, cos(a) * 11.6, 1.5, 28.0])
			return out
		"maravel":
			var out := [[0, 0, 9.4, 18.0]]
			for i in 11: out.append([sin((i + 0.5) * TAU / 11.0) * 11.8, cos((i + 0.5) * TAU / 11.0) * 11.8, 0.95, 26.0])
			return out
	return []

func draw(kind: String, b_: MB, p_: Vector3, rot_: float, col_: Color, mark_: Color, seed_: int) -> void:
	b = b_
	p = p_
	rot = rot_
	bs = Basis(Vector3.UP, rot)
	col = col_
	mark = mark_
	r.seed = seed_
	stone = b.surface(RegionalArt.material(RegionalArt.Surface.STONE), 2.6)
	call("_" + kind)

# ---------------------------------------------------------------- small tools, all in its own space
func _at(x: float, y: float, z: float) -> Vector3: return p + bs * Vector3(x, y, z)
func _box(m: MB, x: float, y: float, z: float, s: Vector3, c: Color, yaw := 0.0, tip := 0.0, lean := 0.0) -> void: m.box(_at(x, y, z), s, c, Vector3(tip, rot + yaw, lean))
func _cyl(m: MB, x: float, y: float, z: float, r0: float, r1: float, h: float, c: Color, sides := 12) -> void: m.cyl(_at(x, y, z), r0, r1, h, c, sides, Vector3(0, rot, 0))
func _tile(s: int, k := 2.0) -> MB: return b.surface(RegionalArt.material(s), k)
func _light(k := 0.0) -> MB: return b.surface(lit()) if k == 0.0 else b.surface(Dressing.pane())
func _flag(x: float, y: float, z: float, w := 2.2, tall := 3.0, c := Color.TRANSPARENT) -> void:
	b.cyl(_at(x, y, z), 0.07, 0.04, tall, Models.WOOD, 5)
	Dressing.flag(b, _at(x, y + tall - 0.1, z), Vector3(0.94, 0, 0.34), w, w * 0.45, col if c.a == 0.0 else c, mark, true)
func _pane(x: float, y: float, z: float, w: float, h: float, yaw := 0.0) -> void: # a window: dark by day
	var out := Basis(Vector3.UP, yaw) * Vector3(0, 0, 0.05)
	_box(b, x, y, z, Vector3(w + 0.34, h + 0.34, 0.1), Color("#3d3a36"), yaw)
	_box(b.surface(Dressing.pane()), x + out.x, y, z + out.z, Vector3(w, h, 0.1), Color("#5a5247"), yaw)
func _somebody(x: float, y: float, z: float, yaw: float, i: int) -> void: # seen from below and a long way off
	var coat: Color = COATS[i % COATS.size()]
	var tall := 1.0 + 0.08 * (i % 4) - 0.05
	b.cyl(_at(x, y, z), 0.25, 0.17, 1.38 * tall, coat, 6).ball(_at(x, y + 1.56 * tall, z), 0.15, Color("#d8b394").darkened(0.08 * (i % 4)), 1.15, 6)
	if i % 3 == 0: b.cyl(_at(x, y + 1.66 * tall, z), 0.24, 0.08, 0.14, coat.darkened(0.35), 7)
	if i % 4 == 1: _box(b, x + 0.3 * cos(yaw), y + 0.75, z - 0.3 * sin(yaw), Vector3(0.22, 0.3, 0.26), Color("#7a6242"), yaw) # and what they brought

# ---------------------------------------------------------------- the ten
func _valmere() -> void: # a white stair, and a blue door at the top of it that is never shut
	var white := Color("#e8e4d8")
	var fronts := [10.4, 7.3, 4.2, 1.1, -2.0]
	var wide := [10.4, 9.0, 7.5, 5.9, 4.2]
	for k in 5:
		var deep: float = fronts[k] + 10.4
		var y := k * 5.0
		_box(stone, 0, y + 2.5, fronts[k] - deep * 0.5, Vector3(wide[k] * 2.0, 5.0 + (1.0 if k == 0 else 0.0), deep), white.darkened(0.025 * (4 - k)))
		_box(stone, 0, y + 4.9, fronts[k] - deep * 0.5, Vector3(wide[k] * 2.0 + 0.5, 0.3, deep + 0.5), white.lightened(0.3))
		for i in int(wide[k] * 0.9): # the balustrade, and offices behind the wall
			var x: float = (i - (int(wide[k] * 0.9) - 1) * 0.5) * 2.05
			_box(stone, x, y + 5.45, fronts[k] + 0.05, Vector3(0.3, 0.8, 0.3), white)
			if k > 0: _pane(x, y + 3.5, fronts[k] + 0.02, 0.6, 1.0)
		_box(stone, 0, y + 5.9, fronts[k] + 0.05, Vector3(wide[k] * 2.0 + 0.2, 0.18, 0.42), white.lightened(0.3))
		for side in [-1, 1]:
			for i in 3: _pane(side * (wide[k] + 0.02), y + 2.6, fronts[k] - deep * (0.25 + 0.25 * i), 0.7, 1.3, side * PI / 2)
	for k in 5: # the flights go up from side to side
		var way := 1.0 if k % 2 == 0 else -1.0
		var span: float = wide[k] * 1.5
		for i in 13:
			var x: float = way * (i / 12.0 - 0.5) * span
			var h: float = (i + 1) / 13.0 * 5.0
			_box(stone, x, k * 5.0 + h * 0.5, fronts[k] + 0.85, Vector3(span / 12.0 + 0.05, h, 1.7), white.darkened(0.10 if i % 2 else 0.05))
			if (i + k) % 2 == 0 and i > 0 and i < 12: _somebody(x, k * 5.0 + h, fronts[k] + 0.7 + 0.3 * (i % 3), way * PI / 2, i * 5 + k)
		for i in 2: # and a bench at the turn, because the queue lives here
			_box(b, -way * (span * 0.5 + 0.2 - i), k * 5.0 + 0.45, fronts[k] + 0.5, Vector3(0.9, 0.1, 0.4), Models.WOOD)
			Town.Building.lantern(b, _at(way * (span * 0.5 - i * span), k * 5.0 + 5.6, fronts[k] + 1.5), rot)
	_box(stone, 0, 28.4, -6.2, Vector3(6.4, 6.8, 6.4), white.lightened(0.15))
	_box(b, 0, 28.0, -2.96, Vector3(3.5, 5.6, 0.16), Color("#d8b75a"))
	_box(_light(), 0, 27.7, -2.9, Vector3(2.7, 4.7, 0.14), Color("#ffd98a"))
	for s in [-1, 1]:
		_box(b, s * 1.95, 27.7, -2.2, Vector3(0.16, 4.8, 1.45), Color("#2f63a8"), s * 0.30) # both leaves, standing open
		_box(stone, s * 2.7, 28.2, -2.8, Vector3(0.6, 6.4, 0.5), white)
	_tile(RegionalArt.Surface.SLATE).cyl(_at(0, 31.8, -6.2), 5.2, 0.0, 5.4, Color("#4a6a94"), 4, Vector3(0, rot + PI / 4, 0))
	_flag(0, 37.0, -6.2, 3.2, 4.0)
	_arch(10.6, 2.6, 3.4, white.darkened(0.12), Color("#4a4640"))

func _arch(z: float, w: float, h: float, tone: Color, dark: Color) -> void: # the way in at the foot
	_box(b, 0, h * 0.5, z, Vector3(w, h, 0.14), dark)
	for s in [-1, 1]: _box(stone, s * (w * 0.5 + 0.25), h * 0.5, z + 0.1, Vector3(0.5, h, 0.5), tone)
	_box(stone, 0, h + 0.2, z + 0.1, Vector3(w + 1.2, 0.5, 0.6), tone)
	for i in 5: _box(b, (i - 2) * w * 0.19, h * 0.48, z + 0.08, Vector3(w * 0.18, h * 0.94, 0.1), Models.WOOD.darkened(0.1 * (i % 2)))

func _drakhan() -> void: # a crack in the ground, full of lamps
	var black := Color("#5a5655")
	for s in [-1, 1]:
		var tall := 23.0 if s < 0 else 27.0
		for k in 4: # each half in four lifts, leaning away from the other
			var h := tall / 4.0
			_box(stone, s * (6.2 + 0.18 * k), h * (k + 0.5) - 0.3, 0.1 * k, Vector3(8.8 - 0.75 * k, h + 0.7, 18.4 - 1.3 * k), black.lightened(0.035 * (k % 2)), 0.0, 0.0, -s * 0.03)
			_box(stone, s * (6.2 + 0.18 * k), h * (k + 1.0), 0.1 * k, Vector3(9.2 - 0.75 * k, 0.4, 18.8 - 1.3 * k), black.lightened(0.14))
			for z in [-5.5, 0.5, 5.5]: _pane(s * (6.2 + 0.18 * k + (4.4 - 0.37 * k) + 0.1), h * (k + 0.55), z, 0.55, 1.5, s * PI / 2)
			for x in [-2.2, 0.0, 2.2]: if k > 0: _pane(s * (6.2 + 0.18 * k) + x, h * (k + 0.55), 9.25 - 0.55 * k, 0.6, 1.5)
		_box(_light(), s * 6.2, 1.7, 9.2, Vector3(3.6, 3.0, 0.2), Color("#ff7a26")) # the forges
		_box(_light(), s * 6.2, 1.2, 9.34, Vector3(2.6, 1.7, 0.2), Color("#ffc25e"))
		_box(stone, s * 6.2, 3.5, 9.4, Vector3(4.8, 0.7, 0.9), black.darkened(0.2))
		for x in [-2.2, 2.2]: _box(stone, s * 6.2 + x, 1.6, 9.4, Vector3(0.7, 3.4, 0.9), black.darkened(0.2))
		Dressing.shine(b, _at(s * 6.2, 0.12, 11.2), 5.5)
	for q in _stacks(): # chimneys
		_cyl(_tile(RegionalArt.Surface.ROCK, 2.2), q[0], q[1], q[2], 1.35, 0.92, q[3], Color("#6a5148"), 10)
		_cyl(b, q[0], q[1] + q[3], q[2], 1.12, 1.12, 0.5, Color("#38322f"), 10)
		_cyl(_light(), q[0], q[1] + q[3] + 0.3, q[2], 0.72, 0.72, 0.24, Color("#ff8a35"), 8)
	_box(stone, 0, 9.5, -2.2, Vector3(4.2, 19.0, 13.0), black.darkened(0.35)) # the back of the crack
	_box(b, 0, 2.0, 4.42, Vector3(2.7, 4.0, 0.2), Color("#6e5130"))
	for i in 3: _box(b, 0, 0.9 + i * 1.1, 4.56, Vector3(2.7, 0.16, 0.06), Color("#2d2927"))
	for k in 4: # bridges from one side to the other, and lamps
		var y := 6.2 + k * 4.4
		_box(_tile(RegionalArt.Surface.TIMBER), 0, y, 7.0 - k * 0.9, Vector3(4.6 + k * 0.5, 0.24, 1.3), Color("#6b5037"))
		for z in [-0.6, 0.6]: _box(b, 0, y + 0.85, 7.0 - k * 0.9 + z, Vector3(4.4 + k * 0.5, 0.08, 0.08), Color("#6b5037"))
		_somebody(-0.6 + k * 0.5, y + 0.12, 7.0 - k * 0.9, 0.0, k * 3 + 1)
		for i in 5:
			var u := (i + 0.5) / 5.0
			var x := (u - 0.5) * (3.6 + k * 0.4)
			b.surface(lit()).ball(_at(x, y + 3.0 - sin(u * PI) * 0.6, 7.6 - k * 0.8), 0.17, Color("#ffb860"), 1.2, 6)
	_flag(-7.0, 23.0, 6.0, 2.8, 4.0)
	_flag(7.4, 27.0, 6.0, 2.8, 4.0)
static func _stacks() -> Array: return [[-8.4, 22.0, -4.0, 8.0], [-5.4, 22.0, -6.6, 12.0], [5.2, 26.0, -6.2, 9.0], [8.6, 26.0, -3.6, 12.5], [7.8, 26.0, 2.4, 6.5]]

func _sarn() -> void: # a clock with no hands. They were sold
	var brick := Color("#c99a6b")
	var pale := Color("#ece0c4")
	_box(stone, 0, 3.6, 0, Vector3(13.2, 8.2, 13.2), brick)
	_box(stone, 0, 7.8, 0, Vector3(14.0, 0.5, 14.0), pale)
	for side in 4: # an arcade on every side, for doing business in
		var a := side * PI / 2
		var f := Basis(Vector3.UP, a)
		for i in 4:
			var q := f * Vector3((i - 1.5) * 3.1, 0, 6.66)
			_box(b, q.x, 2.1, q.z, Vector3(2.0, 3.6, 0.14), Color("#3f362e"), a)
			_box(stone, q.x, 4.1, q.z, Vector3(2.6, 0.4, 0.4), pale, a)
			_pane(q.x, 5.9, q.z, 0.9, 1.5, a)
	for k in 3:
		_box(stone, 0, 8.0 + 4.3 + k * 8.0, 0, Vector3(7.4 - k * 0.4, 8.6, 7.4 - k * 0.4), brick.lightened(0.04 * k))
		_box(stone, 0, 16.0 + k * 8.0, 0, Vector3(8.0 - k * 0.4, 0.4, 8.0 - k * 0.4), pale)
	for side in 4:
		var a := side * PI / 2
		var f := Basis(Vector3.UP, a)
		for y in [12.0, 19.5]: for x in [-1.6, 1.6]:
			var w := f * Vector3(x, 0, 3.74 - (0.2 if y > 16.0 else 0.0))
			_pane(w.x, y, w.z, 0.7, 2.2, a)
		var c := f * Vector3(0, 0, 3.32)
		var turn := Vector3(PI / 2, rot + a, 0)
		b.cyl(_at(c.x, 28.2, c.z), 2.95, 2.95, 0.22, Color("#8f6a34"), 28, turn)
		b.surface(Dressing.pane()).cyl(_at(c.x, 28.2, c.z) + bs * f * Vector3(0, 0, 0.14), 2.6, 2.6, 0.16, Color("#f3ecd8"), 28, turn)
		for i in 12: # the hours are all there
			var ha := i * TAU / 12.0
			var h := c + f * Vector3(sin(ha) * 2.15, 0, 0.36)
			b.box(_at(h.x, 28.2 + cos(ha) * 2.15, h.z), Vector3(0.18, 0.62 if i % 3 == 0 else 0.36, 0.08), Color("#33291f"), Vector3(0, rot + a, 0) if i % 6 == 0 else Basis(bs * f * Basis(Vector3.BACK, -ha)).get_euler())
		var pin := c + f * Vector3(0, 0, 0.36)
		b.ball(_at(pin.x, 28.2, pin.z), 0.2, Color("#8f6a34"), 1.0, 6)
		for s in [-1, 1]:
			var q := f * Vector3(s * 2.5, 0, 2.5)
			_box(stone, q.x, 34.2, q.z, Vector3(1.0, 4.4, 1.0), brick, a)
	_box(stone, 0, 36.6, 0, Vector3(7.0, 0.5, 7.0), pale)
	_tile(RegionalArt.Surface.TILE).cyl(_at(0, 36.8, 0), 5.0, 0.0, 7.0, Color("#a4503a"), 4, Vector3(0, rot + PI / 4, 0))
	b.cyl(_at(0, 33.0, 0), 1.0, 0.55, 1.3, Color("#a77f3d"), 10) # a bell
	_flag(0, 43.2, 0, 2.8, 3.4)
	var i := 0
	for q in [[-9.0, -9.0, 24.0, 0.0], [9.0, -9.0, 30.0, 0.0], [-9.0, 9.0, 17.0, 0.035], [9.0, 9.0, 21.0, 0.0]]: # four of the sixty-one. The city takes bets on the third
		var tone := brick.darkened(0.06 * i).lerp(pale, 0.15 * (i % 2))
		_box(stone, q[0] - q[3] * q[2] * 0.5, q[2] * 0.5 - 0.3, q[1], Vector3(3.5, q[2] + 0.6, 3.5), tone, 0.0, 0.0, q[3])
		_box(stone, q[0] - q[3] * q[2], q[2] - 0.2, q[1], Vector3(4.3, 0.5, 4.3), pale)
		for s in 4: _box(stone, q[0] - q[3] * q[2] + [-1.7, 1.7, -1.7, 1.7][s], q[2] + 0.5, q[1] + [-1.7, -1.7, 1.7, 1.7][s], Vector3(0.8, 1.2, 0.8), tone)
		for y in range(5, int(q[2]) - 2, 5): _pane(q[0] - q[3] * y, y, q[1] + 1.78, 0.5, 1.4)
		_flag(q[0] - q[3] * q[2], q[2], q[1], 2.0, 3.6, COATS[i + 1])
		i += 1

func _dawnsee() -> void: # a hill, a stair and a queue: three times and a half round, and one small lamp
	var rock := Color("#c2b190")
	var tiers := 7
	for k in tiers: _cyl(stone, 0, k * 4.4 - 0.4, 0, _rise(k) , _rise(k) - 0.55, 4.9, rock.darkened(0.03 * (k % 2)), 26)
	var steps := 128
	for i in steps:
		var u := i / float(steps)
		var a := PI * 0.42 + u * TAU * 3.5
		var y := u * tiers * 4.4
		var rr := _rise(u * tiers) + 0.55
		var x := sin(a) * rr
		var z := cos(a) * rr
		_box(stone, x, y * 0.5 + 0.1 if y < 1.5 else y - 0.55, z, Vector3(TAU * rr * 3.5 / steps + 0.25, maxf(y, 0.4) if y < 1.5 else 1.3, 2.0), rock.lightened(0.10 if i % 2 else 0.04), a)
		if i % 3 == 1: # each of them has brought a light to stand by
			var out := rr + 0.55
			_somebody(sin(a) * out, y + 0.1, cos(a) * out, a, i)
			b.surface(lit()).ball(_at(sin(a + 0.05) * (out + 0.1), y + 1.0, cos(a + 0.05) * (out + 0.1)), 0.21, Color("#ffcf7d"), 1.2, 5)
	var top := tiers * 4.4
	_box(stone, 0, top + 1.5, 0, Vector3(3.4, 3.2, 3.4), Color("#d9cdb2"))
	_tile(RegionalArt.Surface.TILE).cyl(_at(0, top + 3.0, 0), 2.9, 0.0, 2.2, Color("#9c6b45"), 4, Vector3(0, rot + PI / 4, 0))
	_box(b, 0, top + 1.2, 1.72, Vector3(1.3, 2.3, 0.12), Color("#2e2822"))
	b.surface(lit()).ball(_at(0, top + 1.1, 1.8), 0.13, Color("#fff0b8"), 1.3, 6) # the smallest light in the city
	_arch(11.35, 2.2, 2.7, rock.darkened(0.2), Color("#3a342c"))
	for i in 5: # stools and soup, for people who cannot leave their place
		var a := PI * 0.42 + i * 0.27
		_box(b, sin(a) * 14.0, 0.9, cos(a) * 14.0, Vector3(1.9, 0.1, 1.0), Color("#a08058"), a)
		_box(b, sin(a) * 14.0, 2.3, cos(a) * 14.0, Vector3(2.3, 0.08, 1.7), Dressing.LINEN[i], a, 0.18)
		for s in [-1, 1]: _box(b, sin(a) * 14.0 + cos(a) * s, 1.15, cos(a) * 14.0 - sin(a) * s, Vector3(0.1, 2.3, 0.1), Models.WOOD, a)
static func _rise(k: float) -> float: return 10.8 - 1.32 * k

func _ulvar() -> void: # forty feet high, wide open, with a goat in it
	var grey := Color("#8f8c82")
	for s in [-1, 1]:
		_box(stone, s * 8.4, 9.4, 0, Vector3(5.2, 19.6, 8.4), grey)
		_cyl(stone, s * 11.6, -0.4, 0, 3.4, 2.9, 24.0, grey.darkened(0.05), 16)
		_cyl(stone, s * 11.6, 23.4, 0, 2.9, 3.5, 0.9, grey.lightened(0.12), 16)
		for i in 10: _box(stone, s * 11.6 + sin(i * TAU / 10.0) * 3.1, 25.0, cos(i * TAU / 10.0) * 3.1, Vector3(1.0, 1.4, 0.6), grey, i * TAU / 10.0)
		for y in [6.0, 11.5, 17.0]: _pane(s * 11.6, y, 3.32 - y * 0.018, 0.5, 1.7)
		for k in 6: # the shoulders of the arch
			var w: float = [2.6, 1.9, 1.3, 0.85, 0.5, 0.25][k]
			_box(stone, s * (5.8 - w * 0.5 + 0.1), 12.0 - k * 0.62, 0, Vector3(w, 0.66, 8.0), grey.lightened(0.10 if k % 2 else 0.04))
		for i in 6: # leaves nobody has shut since the race
			_box(_tile(RegionalArt.Surface.TIMBER), s * (5.5 + 0.02 * i), 5.7, 4.6 + i * 0.95, Vector3(0.34, 11.2, 0.92), Color("#5f4732").darkened(0.08 * (i % 2)))
		for y in [2.0, 6.0, 10.0]: _box(b, s * 5.3, y, 7.0, Vector3(0.12, 0.34, 5.6), Color("#37312d"))
		_box(b, s * 8.4, 13.0, 4.3, Vector3(2.4, 6.0, 0.1), col)
		_box(b, s * 8.4, 13.4, 4.38, Vector3(0.7, 3.6, 0.08), mark)
	_box(stone, 0, 15.9, 0, Vector3(12.0, 6.6, 8.4), grey.lightened(0.03))
	_box(stone, 0, 19.4, 0, Vector3(22.0, 0.5, 9.0), grey.lightened(0.18))
	for i in 9: for z in [-4.1, 4.1]: _box(stone, (i - 4) * 2.1, 20.3, z, Vector3(1.15, 1.5, 0.7), grey)
	_box(b, 8.0, 1.5, 4.26, Vector3(1.7, 3.0, 0.14), Models.WOOD)
	for q in [[-3.4, 19.6, 0.4, 1.9, 2.5], [2.6, 19.6, -0.6, 2.2, 2.9], [-4.6, 0.0, -10.0, 2.3, 2.7], [4.4, 0.0, -10.8, 2.7, 3.2]]: # tents, on top of it and behind it
		_cyl(b, q[0], q[1], q[2], q[3], q[3] * 0.94, q[4] * 0.5, Color("#cdbf9f"), 12)
		_cyl(b, q[0], q[1] + q[4] * 0.5, q[2], q[3] * 1.06, 0.3, q[4] * 0.6, Color("#b7a581"), 12)
		_cyl(b, q[0], q[1] + q[4] * 0.32, q[2], q[3] * 1.01, q[3] * 1.0, 0.24, col, 12)
		_box(b, q[0], q[1] + 0.7, q[2] + q[3] * 0.98, Vector3(0.9, 1.4, 0.12), Color("#7c4636"))
	for i in 5: # felt, drying on the battlements
		_box(b, -8.4 + i * 4.2, 18.3, 4.62, Vector3(1.6, 2.0, 0.05), [Color("#d8ccb0"), Color("#a65a3e"), Color("#7e8a5a")][i % 3], 0.0, 0.05)
	for s in [-1, 1]: # horsetails
		b.cyl(_at(s * 11.6, 24.0, 0), 0.1, 0.06, 7.0, Models.WOOD, 5)
		b.cyl(_at(s * 11.6, 28.4, 0), 0.42, 0.10, 2.2, Color("#4a3a30"), 7)
		b.ball(_at(s * 11.6, 31.1, 0), 0.3, Color("#c79a45"), 1.0, 6)
	goat(b, _at(0.2, 0.0, 0.6), rot + 0.5)

static func goat(m: MB, at: Vector3, yaw: float) -> void:
	var t := Basis(Vector3.UP, yaw)
	var hide := Color("#dcd5c4")
	m.box(at + t * Vector3(0, 0.62, 0), Vector3(0.36, 0.38, 0.88), hide, Vector3(0, yaw, 0)).box(at + t * Vector3(0, 0.92, 0.50), Vector3(0.18, 0.38, 0.22), hide, Vector3(0.5, yaw, 0))
	m.box(at + t * Vector3(0, 1.06, 0.70), Vector3(0.17, 0.19, 0.36), hide.lightened(0.05), Vector3(0.25, yaw, 0)).box(at + t * Vector3(0, 0.90, 0.80), Vector3(0.06, 0.18, 0.06), hide.darkened(0.1), Vector3(0, yaw, 0))
	for s: float in [-0.11, 0.11]:
		m.cyl(at + t * Vector3(s * 0.6, 1.14, 0.60), 0.03, 0.01, 0.26, Color("#6a5a48"), 5, Vector3(-0.5, yaw, 0))
		for z: float in [-0.32, 0.32]: m.box(at + t * Vector3(s, 0.22, z), Vector3(0.08, 0.46, 0.08), hide.darkened(0.2), Vector3(0, yaw, 0))
	m.box(at + t * Vector3(0, 0.78, -0.48), Vector3(0.06, 0.20, 0.08), hide.darkened(0.3), Vector3(-0.4, yaw, 0))

func _college() -> void: # courts within courts, and a lit window with somebody in it, whatever hour it is
	var dark := Color("#7b8078")
	var ice := Color("#dfeaf0")
	for q in [[10.2, 5.0], [7.6, 9.0], [5.2, 13.5]]:
		for side in 4:
			var a := side * PI / 2
			var f := Basis(Vector3.UP, a)
			var m := f * Vector3(0, 0, q[0] - 0.6)
			_box(stone, m.x, q[1] * 0.5 - 0.25, m.z, Vector3(q[0] * 2.0, q[1] + 0.5, 1.2), dark.darkened(0.03 * side), a)
			_box(b, m.x, q[1] + 0.05, m.z, Vector3(q[0] * 2.0 + 0.2, 0.14, 1.5), ice, a) # it is always cold
			for i in 5:
				var w := f * Vector3((i - 2) * q[0] * 0.36, 0, q[0] + 0.01)
				if i != 2 or side != 0: _pane(w.x, q[1] - 2.0, w.z, 0.5, 1.5, a)
		for sx in [-1, 1]: for sz in [-1, 1]:
			_cyl(stone, sx * (q[0] - 0.4), -0.4, sz * (q[0] - 0.4), 0.95, 0.85, q[1] + 2.2, dark.lightened(0.05), 8)
			_cyl(_tile(RegionalArt.Surface.SLATE), sx * (q[0] - 0.4), q[1] + 1.7, sz * (q[0] - 0.4), 1.15, 0.0, 2.6, Color("#4a5a66"), 8)
	for i in 3: # the first three doors, each inside the last
		var z: float = [10.24, 7.64, 5.24][i]
		_box(b, 0, 1.4 + 2.0 * i, z, Vector3(1.9, 2.8, 0.12), [Color("#6d4b34"), Color("#3f5a4c"), Color("#4c3f63")][i])
		_box(stone, 0, 3.0 + 2.0 * i, z + 0.1, Vector3(2.6, 0.4, 0.5), dark.lightened(0.25))
	_box(stone, 0, 16.0, 0, Vector3(6.6, 33.0, 6.6), dark.lightened(0.06))
	for y in [15.0, 22.0, 32.0]: _box(stone, 0, y, 0, Vector3(7.2, 0.4, 7.2), dark.lightened(0.28))
	for side in 4:
		var a := side * PI / 2
		var f := Basis(Vector3.UP, a)
		var n := func(x: float, z: float) -> Vector3: return f * Vector3(x, 0, z)
		for x in [-1.5, 1.5]:
			var w: Vector3 = n.call(x, 3.32)
			_pane(w.x, 18.6, w.z, 0.5, 2.0, a)
		var c: Vector3 = n.call(0.0, 3.34)
		_box(b, c.x, 27.2, c.z, Vector3(3.1, 4.4, 0.16), Color("#3b3a36"), a)
		c = n.call(0.0, 3.42)
		_box(_light(), c.x, 27.2, c.z, Vector3(2.6, 3.9, 0.12), Color("#ffd27a"), a)
		for x in [-0.45, 0.45]:
			var bar: Vector3 = n.call(x * 1.0, 3.5)
			_box(b, bar.x, 27.2, bar.z, Vector3(0.09, 3.9, 0.06), Color("#3b3a36"), a)
		var who: Vector3 = n.call(0.22, 3.52) # reading
		_box(b, who.x, 25.95, who.z, Vector3(1.1, 1.3, 0.06), Color("#4a3423"), a)
		b.ball(_at(who.x, 26.9, who.z), 0.34, Color("#4a3423"), 1.15, 8)
		var book: Vector3 = n.call(-0.62, 3.54)
		_box(b, book.x, 26.0, book.z, Vector3(0.6, 0.42, 0.06), Color("#6d4b34"), a, 0.0, 0.25)
		for s in [-1, 1]:
			var q: Vector3 = n.call(s * 3.0, 3.0)
			_cyl(stone, q.x, 31.6, q.z, 0.5, 0.4, 2.6, dark, 6)
			_cyl(_tile(RegionalArt.Surface.SLATE), q.x, 34.1, q.z, 0.62, 0.0, 2.2, Color("#4a5a66"), 6)
	_tile(RegionalArt.Surface.SLATE).cyl(_at(0, 32.3, 0), 4.7, 0.0, 11.0, Color("#45555f"), 4, Vector3(0, rot + PI / 4, 0))
	b.ball(_at(0, 43.3, 0), 0.4, Color("#c79a45"), 1.0, 7)

func _greenhold() -> void: # the Barn. It holds two thousand and is too small
	var beam := Color("#6f5238")
	var board := _tile(RegionalArt.Surface.TIMBER, 2.4)
	_box(board, 0, 3.4, -1.0, Vector3(22.4, 7.4, 18.4), Color("#8d6c4a"))
	for i in 9: for z in [8.3, -10.3]: _box(b, (i - 4) * 2.75, 3.4, z, Vector3(0.36, 7.4, 0.3), beam)
	for i in 7: for x in [-11.3, 11.3]: _box(b, x, 3.4, -9.6 + i * 2.9, Vector3(0.3, 7.4, 0.36), beam)
	var thatch := _tile(RegionalArt.Surface.THATCH, 2.6)
	for q in [[18.6, 14.8, 6.0, 3.4, 0.05], [14.8, 7.2, 9.4, 8.6, 0.0], [7.2, 2.6, 18.0, 5.6, 0.03]]: # a roof like a hill, thick enough to lose a cat in
		thatch.cyl(_at(0, q[2], -1.0), q[0], q[1], q[3], Color("#b09a5c").darkened(q[4]), 4, Vector3(0, rot + PI / 4, 0))
	thatch.cyl(_at(0, 5.3, -1.0), 17.9, 18.6, 0.8, Color("#8b7842"), 4, Vector3(0, rot + PI / 4, 0))
	thatch.cyl(_at(0, 23.4, -1.0), 3.0, 2.2, 1.1, Color("#8b7842"), 4, Vector3(0, rot + PI / 4, 0))
	for s in [-1, 1]: Models._rod(b, _at(s * 2.6, 23.2, -1.0), _at(-s * 1.0, 27.0, -1.0), 0.16, 0.12, beam, 5)
	for x in [-11.4, -5.0, 5.0, 11.4]: # and posts to hold up the front of it
		_box(b, x, 2.8, 11.2, Vector3(0.42, 6.0, 0.42), beam)
		Models._rod(b, _at(x, 4.0, 11.2), _at(x, 5.8, 9.4), 0.13, 0.13, beam, 5)
	_box(b, 0, 3.0, 8.42, Vector3(6.4, 6.0, 0.14), Color("#2c241c"))
	_box(b.surface(Dressing.pane()), 0, 2.7, 8.5, Vector3(5.6, 5.0, 0.08), Color("#5a4630"))
	for s in [-1, 1]:
		_box(board, s * 4.7, 3.0, 9.6, Vector3(3.1, 6.0, 0.2), Color("#7a5b3c"), s * 0.9) # doors that will not shut for the ivy
		Town.Building.lantern(b, _at(s * 3.6, 5.2, 8.9), rot)
		for i in 4: # bird boxes
			_box(b, s * (6.4 + i * 1.3), 4.4 + 0.7 * (i % 3), 8.55, Vector3(0.5, 0.6, 0.42), [Color("#c9b27a"), Color("#8aa06a"), Color("#b87a55")][i % 3])
			_box(b, s * (6.4 + i * 1.3), 4.78 + 0.7 * (i % 3), 8.6, Vector3(0.66, 0.1, 0.6), beam)
	for q in [[-13.2, 3.0, 27.0], [13.0, -5.0, 30.0], [2.4, -13.2, 24.0]]: # it was built between trees, and they have gone on growing
		_cyl(_tile(RegionalArt.Surface.TIMBER), q[0], -0.4, q[1], 1.25, 0.6, q[2] * 0.72, Color("#6a5743"), 9)
		for i in 9:
			var a: float = i * 2.4 + q[0]
			var far: float = 1.0 + 2.6 * fmod(i * 0.37, 1.0)
			b.ball(_at(q[0] + sin(a) * far, q[2] * (0.62 + 0.045 * i), q[1] + cos(a) * far), 3.5 - 0.22 * i, Color("#5f7d42").lightened(0.05 * (i % 3)), 0.78, 9)
	for i in 6: _box(b, (i - 2.5) * 3.0, 0.45, 12.4 + 0.6 * (i % 2), Vector3(2.0, 0.12, 0.5), Color("#8a6a48"), 0.12 * (i - 2.5)) # benches, for the argument

func _skerry() -> void: # a black headland, ladders up it, and seven fires
	var black := Color("#4a4d52")
	var rock := _tile(RegionalArt.Surface.ROCK, 3.4)
	for q in [[0.0, 3.0, -1.6, 17.0, 7.2, 14.6, 0.02], [-1.0, 8.2, -3.0, 14.4, 6.4, 11.6, 0.10], [1.2, 12.8, -4.0, 11.6, 5.4, 9.6, -0.09], [0.4, 16.6, -4.6, 10.4, 3.4, 8.6, 0.03]]:
		_box(rock, q[0], q[1] - 0.4, q[2], Vector3(q[3], q[4], q[5]), black.lightened(0.02 * q[1] / 4.0), q[6])
	for i in 60: # columns of it, all the way round, no two broken off at the same height
		var k := 0 if i < 26 else 1 if i < 43 else 2
		var many: int = [26, 17, 17][k]
		var a: float = (i - [0, 26, 43][k]) * TAU / many + 0.1 * k
		if k == 0 and (absf(wrapf(a - 2.0 * PI + 0.62, -PI, PI)) < 0.16): continue # the door
		var out: Vector2 = [Vector2(9.6, 8.6), Vector2(7.6, 6.6), Vector2(6.0, 5.2)][k]
		var foot: float = [0.0, 6.2, 11.4][k]
		var tall: float = [r.randf_range(4.2, 9.0), r.randf_range(3.0, 7.2), r.randf_range(2.4, 6.4)][k]
		var wide := r.randf_range(1.35, 1.9)
		_cyl(rock, sin(a) * out.x, foot - 0.5, cos(a) * out.y - [1.6, 3.0, 4.4][k], wide, wide * 0.92, tall + 0.5, black.lightened(r.randf() * 0.16), 6)
		_cyl(b, sin(a) * out.x, foot + tall - 0.02, cos(a) * out.y - [1.6, 3.0, 4.4][k], wide * 0.92, wide * 0.7, 0.16, Color("#6d7a5c").darkened(r.randf() * 0.2), 6) # and grass on top of each
	for q in [[4.6, 0.0, 9.3, 8.8], [1.0, 6.8, 6.0, 7.0], [-3.0, 11.0, 2.8, 7.2]]: # ladders
		for s in [-0.42, 0.42]: _box(b, q[0] + s, q[1] + q[3] * 0.5, q[2] + 0.25, Vector3(0.11, q[3], 0.11), Color("#8b7355"), 0.0, -0.06)
		for i in int(q[3] / 0.42): _box(b, q[0], q[1] + 0.3 + i * 0.42, q[2] + 0.25 + (q[3] * 0.5 - i * 0.42) * 0.06, Vector3(0.84, 0.07, 0.07), Color("#8b7355"))
	for k in 6: # a hall that has been a ship
		var u := k / 5.0
		var half := 2.9 * (1.0 - u * u * 0.94)
		_box(_tile(RegionalArt.Surface.TIMBER), 0.4, 18.4 + k * 0.72, -4.8, Vector3(8.6 + 2.2 * u, 0.8, half * 2.0), Color("#6d5640").darkened(0.05 * (k % 2)))
	_box(b, 0.4, 22.4, -4.8, Vector3(12.0, 0.5, 0.4), Color("#4d3b2b"))
	_pane(-1.6, 19.0, -1.86, 0.8, 0.9)
	_pane(2.4, 19.0, -1.86, 0.8, 0.9)
	for q in fires(): # the old women have not let one go out in the town's history
		_cyl(b, q.x, q.y - 1.5, q.z, 0.12, 0.10, 1.4, Color("#37332f"), 5)
		_cyl(b, q.x, q.y - 0.25, q.z, 0.42, 0.72, 0.6, Color("#37332f"), 9)
		b.surface(lit()).ball(_at(q.x, q.y + 0.4, q.z), 0.52, Color("#ff9a3c"), 0.9, 7)
		b.surface(lit()).cyl(_at(q.x, q.y + 0.5, q.z), 0.40, 0.0, 1.25, Color("#ffd070"), 6)
		_somebody(q.x + 1.0, q.y - 1.5, q.z - 0.2, 0.0, int(q.y * 3.0))
	_box(b, -6.2, 1.5, 7.9, Vector3(1.9, 3.0, 0.3), Models.WOOD)
	_box(b, -6.2, 3.2, 8.0, Vector3(2.8, 0.4, 0.9), Color("#6d5640"))
	for s in [-1, 1]: _box(b, 9.0 + s * 1.3, 2.0, 8.6, Vector3(0.24, 4.0, 0.24), Color("#6d5640"))
	_box(b, 9.0, 4.0, 8.6, Vector3(3.2, 0.26, 0.26), Color("#6d5640"))
	for i in 3: b.cyl(_at(8.1 + i * 0.9, 2.9 - 0.1 * i, 8.6), 0.34 + 0.05 * i, 0.16, 0.7 + 0.1 * i, Color("#a77f3d"), 9) # three of the harbour's bells
	_flag(5.4, 18.2, -2.0, 2.4, 5.0)
static func fires() -> Array: return [Vector3(-7.6, 9.0, 4.6), Vector3(-9.0, 9.4, -4.0), Vector3(7.6, 9.2, 4.4), Vector3(-6.0, 13.9, 0.6), Vector3(6.8, 14.0, -0.4), Vector3(-5.0, 20.2, -7.4), Vector3(6.6, 21.0, -7.4)]

func _ysmerin() -> void: # a star, drawn with a ruler. In the exact middle is the first milestone, and it says 0
	var white := Color("#e4e3dd")
	var pave := _tile(RegionalArt.Surface.PAVER, 1.6)
	pave.cyl(_at(0, -0.1, 0), 14.6, 14.6, 0.2, Color("#7d7c78"), 36, Vector3(0, rot, 0))
	for i in 9:
		var a := (i + 0.5) * TAU / 9.0
		var tip := _at(sin(a) * 14.2, 0.13, cos(a) * 14.2)
		var l := _at(sin(a - TAU / 18.0) * 5.4, 0.13, cos(a - TAU / 18.0) * 5.4)
		var g := _at(sin(a + TAU / 18.0) * 5.4, 0.13, cos(a + TAU / 18.0) * 5.4)
		pave.tri(tip, l, g, p + Vector3.DOWN * 9.0, white)
		pave.tri(_at(0, 0.13, 0), l, g, p + Vector3.DOWN * 9.0, white)
		var x := sin(a) * 11.6
		var z := cos(a) * 11.6
		_box(stone, x, 0.5, z, Vector3(3.4, 1.6, 2.4), white.darkened(0.12), a)
		for k in 4: _box(stone, x, 1.0 + 7.0 * k + 3.5, z, Vector3(2.5 - 0.22 * k, 7.1, 1.5 - 0.12 * k), white.darkened(0.02 * (k % 2)), a)
		_box(stone, x, 29.2, z, Vector3(2.4, 0.4, 1.7), white.lightened(0.3), a)
		_cyl(b, x, 29.4, z, 0.95, 0.0, 2.4, Color("#c9a24a"), 4)
		_box(b, x - sin(a) * 0.9, 16.0, z - cos(a) * 0.9, Vector3(0.9, 9.0, 0.06), col.lerp(Color("#5a2c62"), 0.4), a)
	_cyl(stone, 0, 0.1, 0, 0.62, 0.56, 0.3, white.darkened(0.2), 12)
	_box(stone, 0, 0.85, 0, Vector3(0.62, 1.1, 0.42), white)
	b.cyl(_at(0, 1.4, 0), 0.31, 0.31, 0.02, white, 12)
	b.cyl(_at(0.62, 0.1, 0.35), 0.10, 0.14, 0.24, Color("#d6d2c4"), 10).cyl(_at(0.62, 0.32, 0.35), 0.12, 0.12, 0.01, Color("#9fc0cc"), 10) # and a clean cup of water, for the emperor's horse
	_box(stone, 0, 1.6, -6.2, Vector3(4.8, 3.6, 4.4), white.darkened(0.08)) # the way down to the kitchens
	_box(stone, 0, 3.5, -6.2, Vector3(5.4, 0.4, 5.0), white.lightened(0.2))
	_box(b, 0, 1.5, -3.98, Vector3(2.4, 2.8, 0.1), Color("#23211f"))
	b.surface(lit()).ball(_at(0.5, 0.8, -3.9), 0.08, Color("#ffe2a0"), 1.3, 5) # one light, a long way down

func _maravel() -> void: # a theatre, eleven slim towers, and a window with a child in it
	var rose := Color("#d9a79a")
	var pale := Color("#f0e4d2")
	var wall := _tile(RegionalArt.Surface.PLASTER, 2.4)
	_cyl(stone, 0, -0.4, 0, 9.5, 9.4, 1.6, pale.darkened(0.12), 28)
	_cyl(wall, 0, 1.0, 0, 9.1, 9.0, 11.0, rose, 28)
	_cyl(stone, 0, 6.2, 0, 9.35, 9.35, 0.35, pale, 28)
	_cyl(stone, 0, 11.8, 0, 9.3, 9.7, 0.6, pale, 28)
	for i in 14:
		var a := i * TAU / 14.0
		if i > 0: _pane(sin(a) * 9.06, 3.8, cos(a) * 9.06, 1.1, 2.6, a)
		if i != 1: _pane(sin(a) * 9.04, 9.0, cos(a) * 9.04, 1.0, 2.0, a)
		var c := a + TAU / 28.0
		_box(stone, sin(c) * 9.2, 6.4, cos(c) * 9.2, Vector3(0.5, 11.0, 0.4), pale, c)
	var roof := _tile(RegionalArt.Surface.SLATE, 2.2)
	for k in 7: # the dome
		var u0 := k / 7.0 * PI / 2.0
		var u1 := (k + 1) / 7.0 * PI / 2.0
		_cyl(roof, 0, 12.3 + sin(u0) * 8.2, 0, cos(u0) * 9.0, maxf(cos(u1) * 9.0, 0.6), (sin(u1) - sin(u0)) * 8.2, Color("#5f8f86"), 28)
	_cyl(stone, 0, 20.2, 0, 1.6, 1.5, 2.6, pale, 10)
	_cyl(roof, 0, 22.8, 0, 2.0, 0.0, 2.6, Color("#c79a45"), 10)
	_flag(0, 25.0, 0, 3.0, 4.0)
	for i in 11:
		var a := (i + 0.5) * TAU / 11.0
		var tall := 21.0 + 5.0 * absf(sin(i * 1.9))
		var x := sin(a) * 11.8
		var z := cos(a) * 11.8
		_cyl(wall, x, -0.4, z, 1.0, 0.72, tall, pale.lerp(rose, 0.25 * (i % 3)), 10)
		_cyl(stone, x, tall - 0.6, z, 0.78, 1.15, 0.5, pale, 10)
		_cyl(roof, x, tall - 0.1, z, 1.05, 1.22, 0.7, [Color("#5f8f86"), Color("#b8667a"), Color("#c79a45")][i % 3], 10)
		_cyl(roof, x, tall + 0.6, z, 1.22, 0.0, 2.8, [Color("#5f8f86"), Color("#b8667a"), Color("#c79a45")][i % 3], 10)
		_flag(x, tall + 3.0, z, 1.5, 1.8, [Color("#b8667a"), Color("#5f8f86"), Color("#e0b860")][i % 3])
		for y in [6.0, 12.0, 17.0]: _pane(sin(a) * 12.75, y, cos(a) * 12.75, 0.3, 1.1, a)
	_box(b, 0, 2.6, 9.3, Vector3(3.4, 4.4, 0.3), Color("#8c3346")) # the great doors, and curtains
	_box(stone, 0, 5.1, 9.5, Vector3(4.6, 0.5, 0.9), pale)
	for s in [-1, 1]:
		_cyl(stone, s * 2.1, 0.0, 9.9, 0.34, 0.28, 5.0, pale, 10)
		Town.Building.lantern(b, _at(s * 2.1, 4.0, 10.4), rot)
	var w := window()
	var a := atan2(w.x, w.z)
	_box(b, w.x, w.y, w.z, Vector3(1.7, 2.3, 0.16), pale, a)
	_box(_light(), w.x * 1.008, w.y, w.z * 1.008, Vector3(1.3, 1.9, 0.14), Color("#ffe0a0"), a)
	for i in 22: # hedges, with ways through them that everybody knows
		var h := i * TAU / 22.0
		if i in [0, 1, 21, 7, 15]: continue
		_box(b, sin(h) * 14.6, 0.75, cos(h) * 14.6, Vector3(3.6, 1.5, 0.9), Color("#4d6b3a").lightened(0.05 * (i % 2)), h)
static func window() -> Vector3: return Vector3(sin(TAU / 14.0) * 9.1, 8.9, cos(TAU / 14.0) * 9.1)

# ---------------------------------------------------------------- what moves about it
static func enliven(town: Node3D, kind: String, at: Vector3, yaw: float) -> Dictionary: # {arm: the child's}
	var t := Basis(Vector3.UP, yaw)
	var f: Node3D = town.f
	match kind:
		"drakhan": for q in _stacks(): f.ambience.smoke(town, at + t * Vector3(q[0], q[1] + q[3] + 0.8, q[2]), 2.2)
		"skerry": for q in fires().slice(3): f.ambience.smoke(town, at + t * (q + Vector3.UP * 1.4), 1.3)
		"ulvar": f.ambience.smoke(town, at + t * Vector3(2.6, 23.2, -0.6), 0.9)
		"ysmerin":
			var label := Label3D.new()
			label.text = "0"
			label.font_size = 64
			label.pixel_size = 0.009
			label.modulate = Color("#2b2926")
			label.outline_size = 0
			label.position = at + t * Vector3(0, 1.0, 0.22)
			label.rotation.y = yaw
			label.visibility_range_end = 60.0
			town.add_child(label)
		"maravel":
			var w := window()
			var face := yaw + atan2(w.x, w.z)
			var who := Node3D.new()
			who.position = at + t * (w * Vector3(1.03, 1.0, 1.03)) + Vector3.DOWN * 0.75
			who.rotation.y = face
			var m := MB.new()
			m.cyl(Vector3.ZERO, 0.22, 0.15, 0.62, Color("#4d6a83"), 7).ball(Vector3(0, 0.80, 0), 0.17, Color("#d8b394"), 1.1, 8).ball(Vector3(0, 0.88, -0.04), 0.18, Color("#5a3b26"), 0.9, 8)
			who.add_child(m.node())
			var arm := Node3D.new()
			arm.position = Vector3(0.18, 0.55, 0.02)
			var am := MB.new()
			am.cyl(Vector3.ZERO, 0.05, 0.04, 0.42, Color("#4d6a83"), 6).ball(Vector3(0, 0.46, 0), 0.06, Color("#d8b394"), 1.0, 6)
			arm.add_child(am.node())
			who.add_child(arm)
			town.add_child(who)
			return {"arm": arm}
	return {}
