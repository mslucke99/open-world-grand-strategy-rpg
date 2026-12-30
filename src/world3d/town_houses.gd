class_name TownHouses extends RefCounted
## Draws what a TownPlan has put down: houses of every sort, the great buildings of the quarters, gardens and yards.
## Works on plain numbers only, so whole quarters of a city can be drawn on threads while the game goes on.
const S := RegionalArt.Surface
const GROUND := 2.75           # how high a ground floor is, and those above it
const FLOOR := 2.45
var plan: TownPlan
var style := 0
var seed_ := 0
var col := Color.WHITE         # the colours of whoever holds the place
var mark := Color.WHITE        # and of its own calling
var walls: Array = []          # what the place likes to paint its walls, and how it likes its roofs
var roofs: Array = []
var trims: Array = []
var frames := 0                # how the carpenters here set their beams
var manner := ""               # and whose way of building it is: see Manner
var way := {}

func _init(p: TownPlan, style_: int, s: int, col_: Color, mark_: Color, manner_ := "") -> void:
	manner = manner_
	way = Manner.ALL.get(manner, {})
	plan = p
	style = style_
	seed_ = s
	col = col_
	mark = mark_
	var r := RandomNumberGenerator.new()
	r.seed = hash([s, "taste"])
	var plasters: Array = [
		[Color("#e3c79c"), Color("#dcae72"), Color("#e8dabb"), Color("#d6a087"), Color("#c3c49c"), Color("#b4c0bd"), Color("#e6cf9a")],
		[Color("#97988a"), Color("#a89f8f"), Color("#858c80"), Color("#a5a69c"), Color("#8d8577")],
		[Color("#f0e8d6"), Color("#e6cda4"), Color("#dfae8e"), Color("#ead9b5"), Color("#e9e2d6")]][style]
	var tiles: Array = [
		[Color("#a65337"), Color("#8f4a36"), Color("#b8643c"), Color("#7d5140")],
		[Color("#535f70"), Color("#5f625f"), Color("#4c5a5e"), Color("#6b6460")],
		[Color("#c9a277"), Color("#d8b98c"), Color("#c08f68")]][style]
	if not way.is_empty():
		plasters = Manner.tones(manner, "walls")
		tiles = Manner.tones(manner, "roofs")
	for i in 3: walls.append(plasters.pop_at(r.randi() % plasters.size())) # three colours to a town, so that you can tell one from the next
	for i in 2: roofs.append(tiles.pop_at(r.randi() % tiles.size()))
	trims = [Color("#624332"), Color("#4a382e"), Color("#7a5a3e"), Color("#4d5a4a")] if style == 0 else [RegionalArt.TRIM[style], RegionalArt.TRIM[style].darkened(0.15), RegionalArt.TRIM[style].lightened(0.1)]
	if not way.is_empty(): trims = Manner.tones(manner, "trims")
	frames = r.randi() % 3

static func warm_up() -> void: # materials are shared, so they are made before any thread asks for them
	for s in S.values(): RegionalArt.material(s)
	RegionalArt.material(S.TIMBER, false)
	Dressing.pane()
	Dressing.pool()
	Dressing.cloth()
	Crowning.warm_up()
	Flora.material()

func _mat(b: MB, s: int, repeat := 2.0) -> MB: return b.surface(RegionalArt.material(s), repeat)
func height(p: Dictionary) -> float: return GROUND + (p.floors - 1) * FLOOR if p.use not in ["barn", "warehouse", "temple", "chapel", "merchants"] else {"barn": 3.0, "warehouse": 5.4, "temple": 7.2, "chapel": 4.8, "merchants": 6.4}[p.use]
func face(p: Dictionary) -> float: return p.d * 0.5 + (0.30 * (p.floors - 1) if style == 0 and way.is_empty() else 0.0) # how far out its upper front stands
func plain(p: Dictionary) -> bool: return p.use in ["house", "shop", "hovel", "workshop"] # what people live in. Great buildings are the same everywhere
func gable(p: Dictionary) -> bool:
	if way.has("gable") and plain(p): return true
	return p.use in ["temple", "chapel", "merchants", "warehouse"] or p.use not in ["barracks", "barn", "yard", "crafts", "poor", "hovel"] and p.floors >= 2 and p.w < p.d * 1.12
func top(p: Dictionary) -> float: # the ridge
	return height(p) + 0.9 if style == 2 or way.get("shape", "") == "earth" and plain(p) else height(p) + way.get("lift", 0.0) + (p.w if gable(p) else p.d) * _pitch(p) * 0.5
func _pitch(p: Dictionary) -> float: return way.pitch if way.has("pitch") and plain(p) else 1.30 if style == 1 else 1.35 if p.use in ["temple", "chapel"] else 1.18 if p.use in ["hovel", "barn"] else 1.02 if gable(p) else 0.86

## Everything in one part of the place. which: the numbers of its plots; plots: whether to draw gardens there too.
func draw(which: Array, greens: Array, hearts: Array) -> MB:
	var b := MB.new()
	var r := RandomNumberGenerator.new()
	var hilly := plan.crown != ""
	var since := {}
	for i in which:
		r.seed = hash([seed_, i, "house"])
		if hilly: since = b.mark()
		one(b, plan.plots[i], r)
		if not hilly: continue
		var p: Dictionary = plan.plots[i]
		var y := plan.step(p)
		var deep := y - plan.footing(p)
		if absf(y) > 0.02: b.lift(since, y)
		if deep > 0.05: _mat(b, S.STONE).box(Vector3(p.pos.x, y - deep * 0.5 - 0.25, p.pos.y), Vector3(p.w + 0.24, deep + 0.7, p.d + 0.24), Color("#8f8874"), Vector3(0, p.rot, 0)) # what it takes to be level on a hill
	if hilly: since = b.mark()
	for i in greens:
		r.seed = hash([seed_, i, "green"])
		green(b, plan.greens[i], r)
	for i in hearts:
		r.seed = hash([seed_, i, "heart"])
		heart(b, plan.wards[i], r)
	if hilly: b.drape(since, plan.rise)
	return b

func one(b: MB, p: Dictionary, r: RandomNumberGenerator) -> void:
	match p.use:
		"temple", "chapel": _temple(b, p, r)
		"merchants": _exchange(b, p, r)
		"crafts", "yard": _works(b, p, r)
		"poor": _washhouse(b, p, r)
		"barn": _barn(b, p, r)
		"barracks": _barracks(b, p, r)
		"warehouse": _warehouse(b, p, r)
		_: _home(b, p, r)

# ---------------------------------------------------------------- parts
func _roof(b: MB, c: Vector3, w: float, d: float, rot: float, along_front: bool, pitch: float, surface: int, tint: Color, wall: Color, wall_mat: int, eaves := 0.7) -> void:
	if style == 2:
		Town.Building.flat_roof(b, c, Vector3(w, 0, d), rot, tint, wall)
		return
	var yaw := rot + PI / 2 if along_front else rot
	var span := d if along_front else w
	var long := w if along_front else d
	var bs := Basis(Vector3.UP, yaw)
	var turn := Vector3(0, yaw, 0)
	var rise := span * 0.5 * pitch
	var skin := _mat(b, surface, 2.4)
	var beam := _mat(b, S.TIMBER, 1.9)
	# Two leaves with some thickness, and the gable walls under them.
	var g := _mat(b, wall_mat)
	for s in [-1, 1]:
		var e := c + bs * Vector3(0, 0, s * long * 0.5)
		g.tri(e + bs * Vector3(-span * 0.5, 0, 0), e + bs * Vector3(span * 0.5, 0, 0), e + Vector3.UP * rise, c, wall)
	var slope := atan2(rise, span * 0.5)
	var over := eaves * 0.5
	var leaf := Vector2(span * 0.5, rise).length() + over / cos(slope)
	for s in [-1.0, 1.0]:
		var mid := Vector3(s * (span * 0.25 + over * 0.5), rise * 0.5 - over * 0.5 * tan(slope) + 0.09, 0)
		skin.box(c + bs * mid, Vector3(long + eaves, 0.17 if surface != S.THATCH else 0.36, leaf), tint, Vector3(s * slope, yaw + PI / 2, 0)) # turned so that the courses lie along the eaves
		for k in [-1, 1]: if surface != S.THATCH: beam.box(c + bs * (mid + Vector3(0, -0.13, k * (long + eaves) * 0.5)), Vector3(leaf, 0.24, 0.10), trims[0], Vector3(0, yaw, -s * slope)) # bargeboards
	skin.box(c + Vector3.UP * (rise + 0.12), Vector3(0.36, 0.18, long + eaves + 0.04), tint.lightened(0.12), turn)

func _window(b: MB, at: Vector3, rot: float, w: float, h: float, trim: Color, lit: bool, shut := Color.TRANSPARENT, sill := true) -> void:
	var bs := Basis(Vector3.UP, rot)
	var turn := Vector3(0, rot, 0)
	b.box(at, Vector3(w + 0.17, h + 0.17, 0.10), trim, turn)
	(b.surface(Dressing.pane()) if lit else b).box(at + bs * Vector3(0, 0, 0.05), Vector3(w, h, 0.03), Color("#585044"), turn)
	b.box(at + bs * Vector3(0, 0, 0.08), Vector3(0.05, h, 0.03), trim, turn)
	if sill: b.box(at + bs * Vector3(0, -h * 0.5 - 0.08, 0.08), Vector3(w + 0.3, 0.09, 0.22), trim.lightened(0.06), turn)
	if shut.a > 0.0: for s in [-1, 1]: b.box(at + bs * Vector3(s * (w * 0.75 + 0.10), 0, 0.05), Vector3(w * 0.46, h + 0.06, 0.06), shut, turn)

func _door(b: MB, at: Vector3, rot: float, w: float, h: float, trim: Color, paint: Color) -> void: # at: the sill
	var bs := Basis(Vector3.UP, rot)
	var turn := Vector3(0, rot, 0)
	b.box(at + bs * Vector3(0, h * 0.5 + 0.06, 0.0), Vector3(w + 0.34, h + 0.26, 0.12), trim, turn)
	b.box(at + bs * Vector3(0, h * 0.5, 0.06), Vector3(w, h, 0.08), paint, turn)
	b.box(at + bs * Vector3(w * 0.34, h * 0.48, 0.12), Vector3(0.07, 0.07, 0.06), Color("#ab8650"), turn)
	_mat(b, S.STONE).box(at + bs * Vector3(0, 0.03, 0.34), Vector3(w + 0.55, 0.16, 0.66), Color("#a49c87"), turn)

func _stack(b: MB, c: Vector3, rot: float, h: float, tone: Color, w := 0.62) -> void: # a chimney
	var m := _mat(b, S.STONE)
	m.box(c + Vector3.UP * h * 0.5, Vector3(w, h, w), tone, Vector3(0, rot, 0)).box(c + Vector3.UP * (h + 0.06), Vector3(w + 0.17, 0.14, w + 0.17), tone.darkened(0.18), Vector3(0, rot, 0))

## Where the smoke of a house comes out.
func mouth(p: Dictionary) -> Vector3:
	var bs := Basis(Vector3.UP, p.rot)
	return Vector3(p.pos.x, 0, p.pos.y) + bs * Vector3(p.side * p.w * 0.27, top(p) + 0.75, -p.d * 0.18)

func _beams(b: MB, c: Vector3, rot: float, w: float, h: float, z: float, trim: Color, how: int, both: bool) -> void: # the timber face of one floor. c: middle of its foot
	var bs := Basis(Vector3.UP, rot)
	var turn := Vector3(0, rot, 0)
	var m := _mat(b, S.TIMBER, 1.9)
	for s in ([1, -1] if both else [1]):
		m.box(c + bs * Vector3(0, 0.10, s * z), Vector3(w + 0.06, 0.22, 0.12), trim, turn)
		for x in [-1, 1]: m.box(c + bs * Vector3(x * (w * 0.5 - 0.09), h * 0.5, s * z), Vector3(0.19, h, 0.12), trim, turn)
		if s < 0: continue
		match how:
			0: for x in [-1, 1]: m.box(c + bs * Vector3(x * w * 0.385, h * 0.52, s * z), Vector3(0.13, h * 1.02, 0.09), trim, turn + Vector3(0, 0, x * 0.42))
			1: for x in [-0.17, 0.17]: m.box(c + bs * Vector3(x * w * 0.6, h * 0.5, s * z), Vector3(0.12, h, 0.09), trim, turn)
			2:
				m.box(c + bs * Vector3(0, h * 0.26, s * z), Vector3(w, 0.11, 0.09), trim, turn)
				for x in [-0.36, 0.0, 0.36]: m.box(c + bs * Vector3(x * w, h * 0.13, s * z), Vector3(0.11, h * 0.26, 0.09), trim, turn)

# ---------------------------------------------------------------- where people live and trade
func _home(b: MB, p: Dictionary, r: RandomNumberGenerator) -> void:
	var o := Vector3(p.pos.x, 0, p.pos.y)
	var rot: float = p.rot
	var bs := Basis(Vector3.UP, rot)
	var turn := Vector3(0, rot, 0)
	var w: float = p.w
	var d: float = p.d
	var poor: bool = p.use == "hovel"
	var wall: Color = walls[[0, 0, 1, 1, 2][r.randi() % 5]].darkened(r.randf() * 0.09)
	var trim: Color = trims[r.randi() % trims.size()]
	var stone := Color("#9d9583").darkened(r.randf() * 0.12)
	if not way.is_empty(): return _built(b, p, r)
	var plaster: int = RegionalArt.WALL_SURFACES[style]
	var stone_foot: bool = style != 2 and not poor and (style == 1 or p.floors > 1 and r.randf() < 0.55)
	var jetty: float = 0.30 if style == 0 and p.floors > 1 else 0.0
	var h := 0.0
	var front := d * 0.5
	for k in p.floors: # floor upon floor, each leaning a little further over the street
		var tall := GROUND if k == 0 else FLOOR
		var out: float = jetty * k
		var m := _mat(b, S.STONE if stone_foot and k == 0 else S.PLASTER if style == 1 and k > 0 else plaster)
		var tone: Color = (stone if style == 0 else wall.darkened(0.08)) if stone_foot and k == 0 else wall.lerp(Color("#d9d2bf"), 0.75) if style == 1 and k > 0 else wall
		m.box(o + bs * Vector3(0, h + tall * 0.5 - (0.4 if k == 0 else 0.0), out * 0.5), Vector3(w, tall + (0.8 if k == 0 else 0.0), d + out), tone, turn)
		front = d * 0.5 + out
		if style == 0 or style == 1 and k > 0: if not (k == 0 and stone_foot): _beams(b, o + bs * Vector3(0, h, out * 0.5), rot, w, tall, (d + out) * 0.5 + 0.03, trim, (frames + (1 if r.randf() < 0.25 else 0)) % 3, true)
		if style == 2 and k == 0: m.box(o + Vector3.UP * 0.4, Vector3(w + 0.07, 1.2, d + 0.07), [RegionalArt.TRIM[2], Color("#bd7f4c"), wall.darkened(0.12)][r.randi() % 3], turn)
		if k > 0 and jetty > 0.0: for i in 5: b.box(o + bs * Vector3((i - 2) * w * 0.23, h - 0.09, front - 0.16), Vector3(0.14, 0.16, 0.42), trim, turn) # joist ends
		var paint: Color = Color.TRANSPARENT if poor or r.randf() < 0.35 or style == 1 and k == 0 else [Color("#6f8263"), Color("#8c4a3b"), Color("#4f6c7a"), Color("#8b6a42")][(seed_ + r.randi() % 2) % 4]
		if k > 0:
			var many := 3 if w > 6.3 else 2
			for i in many: _window(b, o + bs * Vector3((i - (many - 1) * 0.5) * w / (many + 0.35), h + tall * 0.55, front + 0.05), rot, 0.62, 0.98, trim, r.randf() < 0.62, paint if many == 2 else Color.TRANSPARENT)
			_window(b, o + bs * Vector3(-p.side * w * 0.2, h + tall * 0.55, -d * 0.5 - 0.04), rot + PI, 0.6, 0.8, trim, r.randf() < 0.4)
			if r.randf() < 0.22: Dressing.flowerbox(b, o + bs * Vector3((many - 1) * -0.5 * w / (many + 0.35), h + tall * 0.55 - 0.62, front + 0.26), rot, 0.85, Yards.FLOWERS[r.randi() % Yards.FLOWERS.size()])
		else:
			_window(b, o + bs * Vector3(p.side * w * 0.15, 1.6, -d * 0.5 - 0.04), rot + PI, 0.6, 0.75, trim, r.randf() < 0.4)
		if p.gap > 0.8 and r.randf() < 0.7: _window(b, o + bs * Vector3(p.side * (w * 0.5 + 0.03), h + tall * 0.55, 0.1 * d), rot + p.side * PI / 2, 0.56, 0.74, trim, r.randf() < 0.4)
		h += tall
	var f0 := d * 0.5 # the ground floor's own front
	if style != 2: _mat(b, S.STONE).box(o + bs * Vector3(0, 0.12, 0), Vector3(w + 0.14, 0.75, d + 0.14), stone.darkened(0.12), turn)
	match str(p.use):
		"shop": _shopfront(b, o, rot, w, f0, trim, r)
		"workshop": _workfront(b, o, p, rot, w, f0, trim, r)
		_:
			var x: float = p.side * w * (0.24 if w > 5.4 else 0.2)
			_door(b, o + bs * Vector3(x, 0.05, f0 + 0.02), rot, 0.98, 2.02, trim, [Color("#624431"), Color("#5d6b4f"), Color("#7b3f33"), Color("#42596a")][r.randi() % 4] if not poor else Color("#5a4534"))
			for i in (2 if w > 6.4 else 1): _window(b, o + bs * Vector3(-p.side * w * (0.22 + 0.0 * i) + p.side * i * 1.35, 1.55, f0 + 0.04), rot, 0.66, 0.88, trim, r.randf() < 0.7, Color.TRANSPARENT if poor or w > 6.4 else Color("#7a6a4a"))
			if not poor and r.randf() < 0.30: # a hood over the door
				b.box(o + bs * Vector3(x, 2.42, f0 + 0.42), Vector3(1.6, 0.09, 0.95), roofs[0].darkened(0.1), Vector3(0.28, rot, 0))
	var surface: int = S.THATCH if poor and style != 2 or p.floors == 1 and style == 0 and plan.size == 0 and r.randf() < 0.55 else RegionalArt.ROOF_SURFACES[style]
	var tint: Color = Color("#b79a60").darkened(r.randf() * 0.22) if surface == S.THATCH else roofs[0 if r.randf() < 0.75 else 1].darkened(r.randf() * 0.14)
	var gab := gable(p)
	var out_: float = jetty * (p.floors - 1)
	_roof(b, o + bs * Vector3(0, h, out_ * 0.5), w, d + out_, rot, not gab, _pitch(p), surface, tint, wall if style != 1 else wall.darkened(0.04), plaster, 0.5 if p.gap < 0.5 else 0.8)
	if gab and style != 2: _window(b, o + bs * Vector3(0, h + 0.75, front + 0.04), rot, 0.5, 0.66, trim, r.randf() < 0.35) # the loft
	if style != 2 and r.randf() < (0.85 if style == 1 else 0.7):
		var foot := o + bs * Vector3(p.side * w * 0.27, h - 0.2, -d * 0.18)
		_stack(b, foot, rot, top(p) + 0.75 - h + 0.2, Color("#8f7565") if style == 0 else stone.darkened(0.15))
	_clutter(b, o, p, rot, f0, r)

# ---------------------------------------------------------------- the same house, as they would build it here
func _built(b: MB, p: Dictionary, r: RandomNumberGenerator) -> void:
	if r.randf() < way.get("tents", 0.0) * (1.0 if p.floors == 1 else 0.45) and p.use in ["house", "hovel"]: return _tent(b, p, r)
	var o := Vector3(p.pos.x, way.get("lift", 0.0), p.pos.y)
	var bs := Basis(Vector3.UP, p.rot)
	var turn := Vector3(0, p.rot, 0)
	var w: float = p.w
	var d: float = p.d
	var h := height(p)
	var z := d * 0.5
	var poor: bool = p.use == "hovel"
	var wall: Color = walls[[0, 0, 1, 1, 2][r.randi() % 5] if manner != "painted" else r.randi() % 3].darkened(r.randf() * 0.07)
	var trim: Color = trims[r.randi() % trims.size()]
	var shape: String = way.get("shape", "")
	var m := _mat(b, way.wall, 1.15 if manner == "gabled" else 2.4 if way.wall == S.STONE else 1.7 if way.wall == S.TIMBER else 2.0)
	if way.has("lift"): # legs, a deck to stand on, and steps down to dry land
		for x in 3: for y in 3: b.cyl(Vector3(o.x, -0.5, o.z) + bs * Vector3((x - 1) * w * 0.46, 0, (y - 1) * d * 0.46), 0.13, 0.11, o.y + 0.5, trims[0], 6)
		_mat(b, S.TIMBER, 1.4).box(o + bs * Vector3(0, -0.09, 0.45), Vector3(w + 0.7, 0.18, d + 1.5), trims[1].lightened(0.1), turn)
		for i in 3: b.box(o + bs * Vector3(p.side * w * 0.22, -0.28 - i * 0.26, z + 1.35 + i * 0.26), Vector3(1.3, 0.09, 0.30), trims[1], turn)
		for x in [-0.5, -0.17, 0.17, 0.5]: if absf(x - p.side * 0.22) > 0.2: b.cyl(o + bs * Vector3(x * (w + 0.5), 0, z + 1.1), 0.05, 0.05, 0.95, trims[0], 5)
		b.box(o + bs * Vector3(-p.side * w * 0.16, 0.92, z + 1.1), Vector3(w * 0.66, 0.07, 0.07), trims[0], turn)
		m.box(o + Vector3.UP * h * 0.5, Vector3(w, h, d), wall, turn)
	else: m.box(o + Vector3.UP * (h * 0.5 - 0.4), Vector3(w, h + 0.8, d), wall, turn)
	if shape == "earth": _earthen(b, o, p, h, wall, r)
	elif not way.has("lift"): _mat(b, S.STONE).box(o + Vector3.UP * 0.12, Vector3(w + 0.14, 0.75, d + 0.14), Color("#8f8778") if way.wall != S.STONE else wall.darkened(0.18), turn)
	if way.wall == S.TIMBER: for x in [-1, 1]: for y in [-1, 1]: _mat(b, S.TIMBER, 1.9).box(o + bs * Vector3(x * w * 0.5, h * 0.5, y * z), Vector3(0.24, h, 0.24), trims[0].darkened(0.1), turn)
	if way.has("pilasters"): # everything where it was drawn
		for x in [-0.5, 0.5]: m.box(o + bs * Vector3(x * (w - 0.3), h * 0.5, z + 0.05), Vector3(0.42, h, 0.16), trims[0], turn)
		for k in p.floors: m.box(o + bs * Vector3(0, GROUND + k * FLOOR - 0.06, z + 0.06), Vector3(w + 0.2, 0.20, 0.20), trims[0], turn)
	elif way.wall == S.STONE and manner == "gabled": for k in p.floors: m.box(o + bs * Vector3(0, GROUND + k * FLOOR - 0.04, z + 0.03), Vector3(w + 0.04, 0.15, 0.10), trims[0], turn)
	# Windows, floor by floor.
	var shut: Color = [Color("#5d7f74"), Color("#4f6c8a"), Color("#8c4a3b"), Color("#6f7c4a")][(seed_ + r.randi() % 3) % 4] if manner in ["painted", "keel"] else Color.TRANSPARENT
	var slit: bool = manner == "tower"
	for k in range(1, int(p.floors)):
		var y := GROUND + (k - 1) * FLOOR + FLOOR * 0.55
		var many := 3 if w > 6.3 or way.has("pilasters") else 2
		if way.has("gallery"): # one walk round the whole of it, and every door the same
			_mat(b, S.TIMBER, 1.6).box(o + bs * Vector3(0, y - FLOOR * 0.55 + 0.02, z + 0.62), Vector3(w + 0.3, 0.12, 1.25), trims[0], turn)
			b.box(o + bs * Vector3(0, y - FLOOR * 0.55 + 0.95, z + 1.18), Vector3(w + 0.3, 0.08, 0.08), trims[0], turn)
			for i in 9: b.box(o + bs * Vector3((i - 4) * (w + 0.1) / 8.0, y - FLOOR * 0.55 + 0.5, z + 1.18), Vector3(0.06, 0.9, 0.05), trims[0].lightened(0.06), turn)
			for x in [-1, 1]: _mat(b, S.TIMBER, 1.9).box(o + bs * Vector3(x * w * 0.5, y - FLOOR * 0.55 - 0.2, z + 1.15), Vector3(0.15, GROUND * 2.0 - 0.6, 0.15), trims[0], turn)
			for i in many: _window(b, o + bs * Vector3((i - (many - 1) * 0.5) * w / (many + 0.35), y - 0.1, z + 0.05), p.rot, 0.72, 1.35, trims[0], r.randf() < 0.6, Color.TRANSPARENT, false)
		else:
			for i in many: _window(b, o + bs * Vector3((i - (many - 1) * 0.5) * w / (many + 0.35), y, z + 0.05), p.rot, 0.34 if slit else 0.64, 0.8 if slit else 1.08, trim, r.randf() < 0.62, shut if many == 2 else Color.TRANSPARENT, not slit)
			if way.has("balcony") and k == 1 and r.randf() < 0.6:
				var x := (r.randi() % many - (many - 1) * 0.5) * w / (many + 0.35)
				b.box(o + bs * Vector3(x, y - 0.72, z + 0.42), Vector3(1.55, 0.10, 0.80), trims[0], turn)
				for i in 7: b.box(o + bs * Vector3(x + (i - 3) * 0.24, y - 0.32, z + 0.79), Vector3(0.035, 0.72, 0.035), Color("#3a3431"), turn)
				b.box(o + bs * Vector3(x, y + 0.05, z + 0.79), Vector3(1.55, 0.05, 0.06), Color("#3a3431"), turn)
				Dressing.flowerbox(b, o + bs * Vector3(x, y - 0.58, z + 0.92), p.rot, 1.2, Yards.FLOWERS[r.randi() % Yards.FLOWERS.size()])
		_window(b, o + bs * Vector3(-p.side * w * 0.2, y, -z - 0.04), p.rot + PI, 0.3 if slit else 0.6, 0.8, trim, r.randf() < 0.4)
		if p.gap > 0.8 and r.randf() < 0.7: _window(b, o + bs * Vector3(p.side * (w * 0.5 + 0.03), y, 0.1 * d), p.rot + p.side * PI / 2, 0.3 if slit else 0.56, 0.74, trim, r.randf() < 0.4)
	_window(b, o + bs * Vector3(p.side * w * 0.15, 1.6, -z - 0.04), p.rot + PI, 0.6, 0.75, trim, r.randf() < 0.4)
	match str(p.use):
		"shop": _shopfront(b, o, p.rot, w, z, trim, r)
		"workshop": _workfront(b, o, p, p.rot, w, z, trim, r)
		_:
			var x: float = p.side * w * (0.24 if w > 5.4 else 0.2)
			_door(b, o + bs * Vector3(x, 0.05, z + 0.02), p.rot, 0.98, 2.02, trim, [Color("#624431"), Color("#5d6b4f"), Color("#7b3f33"), Color("#42596a")][r.randi() % 4] if not poor else Color("#5a4534"))
			_window(b, o + bs * Vector3(-p.side * w * 0.22, 1.55, z + 0.04), p.rot, 0.5 if slit else 0.72, 0.9, trim, r.randf() < 0.7, shut if w > 5.4 else Color.TRANSPARENT)
	# And over it all.
	var tint: Color = roofs[0 if r.randf() < 0.75 else 1].darkened(r.randf() * 0.12)
	var c := o + Vector3.UP * h
	var gab := gable(p)
	var skin: int = S.THATCH if way.has("thatch") else S.TIMBER if way.has("timber_roof") else RegionalArt.ROOF_SURFACES[1 if way.wall == S.STONE else 0]
	match shape:
		"earth": pass
		"keel": _keel(b, c, w, d, p.rot, tint, wall, trim)
		"hip": _hip(b, c, w, d, p.rot, tint)
		"turf": _roof(b, c, w, d, p.rot, not gab, _pitch(p), S.GRASS, tint, wall, way.wall, 0.4)
		"steps":
			_roof(b, c + bs * Vector3(0, 0, 0), w - 0.5, d - 0.3, p.rot, false, _pitch(p) * w / maxf(w - 0.5, 1.0), skin, tint, wall, way.wall, 0.0)
			var rise := w * 0.5 * _pitch(p)
			var n := 5
			for s in [-1, 1]: for i in n:
				var wide := w * (1.0 - i / float(n)) + 0.02
				m.box(c + bs * Vector3(0, rise * (i + 0.5) / n + 0.22, s * (z - 0.12)), Vector3(wide, rise / n + 0.5, 0.26), wall, turn)
				b.box(c + bs * Vector3(0, rise * (i + 1.0) / n + 0.46, s * (z - 0.12)), Vector3(wide + 0.1, 0.10, 0.36), trims[0], turn)
			_window(b, c + bs * Vector3(0, rise * 0.42, z + 0.04), p.rot, 0.62, 0.95, trims[0], r.randf() < 0.4, Color.TRANSPARENT)
			if p.floors > 1 and r.randf() < 0.4: b.box(c + bs * Vector3(0, rise * 0.82, z + 0.5), Vector3(0.14, 0.16, 1.2), Color("#4a382b"), turn) # everybody here has something to haul up
		_: _roof(b, c, w, d, p.rot, not gab, _pitch(p), skin, tint, wall, way.wall, way.get("eaves", 0.7) if p.gap > 0.5 else minf(way.get("eaves", 0.7), 0.5))
	if way.has("attic"): for i in 2: # more floors, under the thatch, each smaller than the last
		for x in ([-1, 1] if i == 0 else [0]): _window(b, c + bs * Vector3(x * w * 0.15, 0.85 + i * 1.6, z + 0.05), p.rot, 0.62, 0.78, trims[0], r.randf() < 0.5, Color.TRANSPARENT, false)
	if way.has("cupola") and r.randf() < way.cupola:
		var q := c + Vector3.UP * ((w if gab else d) * _pitch(p) * 0.5 - 0.15)
		_mat(b, S.STONE).box(q, Vector3(1.5, 0.7, 1.5), wall, turn)
		b.surface(Dressing.pane()).box(q + Vector3.UP * 0.85, Vector3(1.15, 1.0, 1.15), Color("#f0d9a0"), turn)
		for x in [-1, 1]: for y in [-1, 1]: b.box(q + bs * Vector3(x * 0.6, 0.85, y * 0.6), Vector3(0.13, 1.1, 0.13), trims[0], turn)
		_mat(b, S.SLATE).cyl(q + Vector3.UP * 1.4, 1.15, 0.0, 0.95, tint, 4, Vector3(0, p.rot + PI / 4, 0))
	if way.has("tower") and not poor and p.w > 4.6 and absi(hash([seed_, p.pos])) % 100 < way.tower * 100.0: _family(b, o + bs * Vector3(-p.side * (w * 0.5 - 1.25), 0, -z + 1.25), p.rot, h + 6.2 + r.randf() * 2.6, wall, tint)
	elif shape != "earth" and not way.has("lift") and r.randf() < 0.75:
		_stack(b, o + bs * Vector3(p.side * w * 0.27, h - 0.2, -d * 0.18), p.rot, top(p) + 0.75 - h + 0.2, Color("#8f7565") if way.wall != S.STONE else wall.darkened(0.15))
	_clutter(b, Vector3(o.x, 0, o.z), p, p.rot, z + (1.4 if way.has("lift") else 0.0), r)

func _family(b: MB, c: Vector3, rot: float, tall: float, wall: Color, tint: Color) -> void: # a tower, for one family. It is a little wider at the top, so that things can be dropped
	var turn := Vector3(0, rot, 0)
	var bs := Basis(Vector3.UP, rot)
	var m := _mat(b, S.STONE, 2.2)
	m.box(c + Vector3.UP * (tall * 0.5 - 0.4), Vector3(2.5, tall + 0.8, 2.5), wall.lightened(0.05), turn)
	m.box(c + Vector3.UP * (tall + 0.75), Vector3(3.0, 1.6, 3.0), wall.lightened(0.09), turn)
	for k in 4:
		var f := Basis(Vector3.UP, rot + k * PI / 2)
		var way_ := Vector3(0, rot + k * PI / 2, 0)
		for i in 3:
			b.box(c + f * Vector3((i - 1) * 0.85, tall - 0.22, 1.38), Vector3(0.24, 0.42, 0.34), wall.darkened(0.25), way_)
			if i != 1: b.box(c + f * Vector3((i - 1) * 0.55, tall + 0.75, 1.51), Vector3(0.34, 0.72, 0.03), Color("#1f1c1a"), way_)
		b.box(c + f * Vector3(0, tall * 0.62, 1.26), Vector3(0.26, 0.66, 0.03), Color("#1f1c1a"), way_)
	_mat(b, S.SLATE).cyl(c + Vector3.UP * (tall + 1.55), 2.35, 0.0, 1.25, tint, 4, Vector3(0, rot + PI / 4, 0))

func _keel(b: MB, c: Vector3, w: float, d: float, rot: float, tint: Color, wall: Color, trim: Color) -> void: # a boat, turned over: the ends stand up
	var bs := Basis(Vector3.UP, rot)
	var rise := w * 0.5 * 1.25
	var long := d + 2.0
	var skin := _mat(b, S.TIMBER, 1.5)
	var n := 7
	var line := func(i: float) -> Vector2: # along, up
		var u := i / n * 2.0 - 1.0
		return Vector2(u * long * 0.5, u * u * u * u * 0.7 + u * u * 0.55)
	for s in [-1, 1]:
		_mat(b, S.TIMBER, 1.7).tri(c + bs * Vector3(-w * 0.5, 0, s * d * 0.5), c + bs * Vector3(w * 0.5, 0, s * d * 0.5), c + bs * Vector3(0, rise + 0.3, s * d * 0.5), c, wall.lightened(0.06))
		b.box(c + bs * Vector3(0, rise + line.call(n if s > 0 else 0).y + 0.55, s * (long * 0.5 + 0.1)), Vector3(0.16, 1.3, 0.34), trim, Vector3(s * 0.35, rot, 0)) # stem and stern
	for i in n:
		var a: Vector2 = line.call(i)
		var e: Vector2 = line.call(i + 1)
		for s in [-1.0, 1.0]:
			var over := 1.16
			var p := [Vector3(0, rise + a.y, a.x), Vector3(0, rise + e.y, e.x), Vector3(s * w * 0.5 * over, a.y * 0.55 - 0.12, a.x * 0.97), Vector3(s * w * 0.5 * over, e.y * 0.55 - 0.12, e.x * 0.97)].map(func(q): return c + bs * q)
			var under := c + bs * Vector3(0, -2.0, (a.x + e.x) * 0.5)
			for lift in [0.0, 0.16]: # planks with a thickness
				var up: Vector3 = Vector3.UP * float(lift)
				var from: Vector3 = under if float(lift) > 0.0 else c + Vector3.UP * 40.0
				skin.tri(p[0] + up, p[1] + up, p[2] + up, from, tint if i % 2 else tint.darkened(0.07))
				skin.tri(p[1] + up, p[3] + up, p[2] + up, from, tint if i % 2 else tint.darkened(0.07))
		var mid := (a + e) * 0.5
		b.box(c + bs * Vector3(0, rise + mid.y + 0.20, mid.x), Vector3(0.26, 0.20, a.distance_to(e) + 0.08), trim.darkened(0.1), Vector3(-atan2(e.y - a.y, e.x - a.x), rot, 0))

func _hip(b: MB, c: Vector3, w: float, d: float, rot: float, tint: Color) -> void: # four slopes, all the same
	var bs := Basis(Vector3.UP, rot)
	var skin := _mat(b, S.SLATE, 2.2)
	var x := w * 0.5 + 0.35
	var z := d * 0.5 + 0.35
	var k := minf(x, z)
	var rise := k * 0.72
	_mat(b, S.STONE).box(c + Vector3.UP * 0.02, Vector3(x * 2.0, 0.24, z * 2.0), trims[0], Vector3(0, rot, 0))
	var r0 := c + bs * Vector3(-(x - k), rise, -(z - k))
	var r1 := c + bs * Vector3(x - k, rise, z - k)
	var q := [Vector3(-x, 0.13, -z), Vector3(x, 0.13, -z), Vector3(x, 0.13, z), Vector3(-x, 0.13, z)].map(func(v): return c + bs * v)
	var under := c - Vector3.UP * 3.0
	var all := [[q[0], q[1], r0], [q[1], r1, r0], [q[3], q[2], r1], [q[3], r1, r0], [q[0], q[3], r0], [q[1], q[2], r1]] if x > z else [[q[0], q[1], r0], [q[2], q[3], r1], [q[1], q[2], r1], [q[1], r1, r0], [q[0], q[3], r0], [q[3], r1, r0]]
	for f in all: skin.tri(f[0], f[1], f[2], under, tint)

func _earthen(b: MB, o: Vector3, p: Dictionary, h: float, wall: Color, r: RandomNumberGenerator) -> void: # soft corners, and beam ends that are there to be climbed on, once a year
	var bs := Basis(Vector3.UP, p.rot)
	var m := _mat(b, S.PLASTER)
	var turn := Vector3(0, p.rot, 0)
	for x in [-1, 1]: for z in [-1, 1]:
		m.cyl(o + bs * Vector3(x * p.w * 0.48, -0.3, z * p.d * 0.48), 0.52, 0.34, h + 1.1, wall.lightened(0.03), 8)
		m.ball(o + bs * Vector3(x * p.w * 0.48, h + 0.85, z * p.d * 0.48), 0.33, wall.lightened(0.07), 1.7, 8)
	for x in [-1, 1]: m.box(o + bs * Vector3(x * p.w * 0.5, h + 0.25, 0), Vector3(0.34, 0.75, p.d), wall, turn)
	for z in [-1, 1]:
		m.box(o + bs * Vector3(0, h + 0.25, z * p.d * 0.5), Vector3(p.w, 0.75, 0.34), wall, turn)
		for i in 3: m.ball(o + bs * Vector3((i - 1) * p.w * 0.24, h + 0.66, z * p.d * 0.5), 0.24, wall.lightened(0.05), 1.5, 7)
	m.box(o + Vector3.UP * (h + 0.02), Vector3(p.w, 0.14, p.d), wall.darkened(0.08), turn)
	for y in (range(1, int(p.floors) + 1)):
		for i in 4: b.cyl(o + bs * Vector3((i - 1.5) * p.w * 0.25, y * FLOOR + 0.12, p.d * 0.5 - 0.1), 0.075, 0.065, 0.72, trims[0], 6, Vector3(0, p.rot, 0) + Vector3(PI / 2, 0, 0))
	if r.randf() < 0.3: # somebody's supper, drying
		b.box(o + bs * Vector3(0.6, h + 0.14, -0.4), Vector3(1.6, 0.06, 1.1), Color("#c9622e"), turn + Vector3(0, 0.2, 0))

func _tent(b: MB, p: Dictionary, r: RandomNumberGenerator) -> void: # round, felt, and gone by noon
	var o := Vector3(p.pos.x, 0, p.pos.y)
	var bs := Basis(Vector3.UP, p.rot)
	var rr := minf(p.w, p.d) * 0.5
	var felt: Color = walls[r.randi() % 3].lightened(0.12)
	var trim: Color = trims[r.randi() % trims.size()]
	var m := _mat(b, S.PLASTER, 1.6)
	m.cyl(o - Vector3.UP * 0.2, rr, rr * 0.97, 2.15, felt, 14)
	m.cyl(o + Vector3.UP * 1.95, rr * 1.04, 0.55, 1.35, felt.darkened(0.05), 14)
	b.cyl(o + Vector3.UP * 3.24, 0.58, 0.50, 0.20, trim, 10).cyl(o + Vector3.UP * 3.40, 0.34, 0.34, 0.05, Color("#2b2521"), 8)
	for y in [0.75, 1.72]: b.cyl(o + Vector3.UP * y, rr * 1.012, rr * 1.012, 0.13, trim if y > 1.0 else Color("#7c6a4c"), 14)
	_door(b, o + bs * Vector3(0, 0.02, rr * 0.985), p.rot, 0.95, 1.72, trim.darkened(0.15), trim)
	for x in [-1, 1]: b.cyl(o + bs * Vector3(x * rr * 0.75, 0, rr * 0.95), 0.035, 0.03, 2.3, Color("#6b5135"), 5)
	if r.randf() < 0.5: Wares.folded(b, o + bs * Vector3(rr * 0.7, 0.1, rr * 1.05), p.rot, r)

func _shopfront(b: MB, o: Vector3, rot: float, w: float, z: float, trim: Color, r: RandomNumberGenerator) -> void: # a hatch that lets down into a counter
	var bs := Basis(Vector3.UP, rot)
	var turn := Vector3(0, rot, 0)
	var s := -1.0 if r.randf() < 0.5 else 1.0
	_door(b, o + bs * Vector3(s * w * 0.32, 0.05, z + 0.02), rot, 0.98, 2.05, trim, Color("#5d4632"))
	var wide := w * 0.48
	var c := bs * Vector3(-s * w * 0.18, 0, 0)
	b.box(o + c + bs * Vector3(0, 1.62, z + 0.02), Vector3(wide + 0.2, 1.5, 0.10), trim, turn)
	b.box(o + c + bs * Vector3(0, 1.62, z + 0.05), Vector3(wide, 1.3, 0.05), Color("#2b241d"), turn)
	for y in [1.45, 1.95]: b.box(o + c + bs * Vector3(0, y, z + 0.09), Vector3(wide * 0.94, 0.05, 0.10), Color("#6a4d35"), turn)
	for i in 6: b.ball(o + c + bs * Vector3((i - 2.5) * wide * 0.15, 1.55 + 0.5 * (i % 2), z + 0.11), 0.08, Wares.DYES[(i + seed_) % 5], 1.0, 5)
	b.surface(Dressing.pane()).box(o + c + bs * Vector3(wide * 0.38, 2.14, z + 0.12), Vector3(0.16, 0.20, 0.10), Color("#e9a85c"), turn) # a lamp inside
	b.box(o + c + bs * Vector3(0, 0.95, z + 0.42), Vector3(wide + 0.1, 0.09, 0.85), Dressing.WOOD.lightened(0.16), turn)
	for x in [-1, 1]: b.box(o + c + bs * Vector3(x * wide * 0.42, 0.5, z + 0.62), Vector3(0.09, 0.95, 0.09), Dressing.WOOD, turn)
	var cloth: Color = [Color("#9c3f35"), Color("#3f6583"), Color("#8d7a34"), Color("#5c7a4d"), Color("#7a4c74")][r.randi() % 5]
	for i in 6: b.box(o + c + bs * Vector3((i - 2.5) * (wide + 0.5) / 6.0, 2.52, z + 0.55), Vector3((wide + 0.5) / 6.0, 0.05, 1.25), cloth if i % 2 else Color("#e2d8c0"), Vector3(0.30, rot, 0))
	var sell := r.randi() % 5
	for i in 4:
		var q := o + c + bs * Vector3((i - 1.5) * wide * 0.23, 1.0, z + 0.42)
		match sell:
			0: for k in 3: b.ball(q + bs * Vector3((k - 1) * 0.13, 0.09, (k % 2) * 0.12), 0.09, [Color("#b5432e"), Color("#d2a13c"), Color("#6d8c3f"), Color("#c96f2c")][i], 0.9, 5)
			1: Wares.pot(b, q, Color(0.66, 0.42, 0.28).lerp(Wares.DYES[i % 5], 0.3), 1.2)
			2: Wares.folded(b, q, rot, r)
			3: for k in 2: b.ball(q + bs * Vector3(k * 0.22 - 0.1, 0.08, 0), 0.13, Color("#c79a5a").darkened(k * 0.1), 0.62, 6) # loaves
			_: Wares.bottle(b, q, Wares.DYES[i % 5], 1.3)
	var icon := o + bs * Vector3(s * (w * 0.5 - 0.1), 2.95, z + 0.75) # a painted board at the corner
	b.box(icon + bs * Vector3(0, 0.42, -0.3), Vector3(0.06, 0.06, 1.0), Color("#26211e"), turn)
	b.box(icon, Vector3(0.07, 0.62, 0.62), cloth.darkened(0.2), turn).box(icon, Vector3(0.09, 0.34, 0.34), Color("#e0c169"), turn + Vector3(PI / 4, 0, 0))

func _workfront(b: MB, o: Vector3, p: Dictionary, rot: float, w: float, z: float, trim: Color, r: RandomNumberGenerator) -> void: # wide doors, a dark shop behind them and the work spilling out
	var bs := Basis(Vector3.UP, rot)
	var turn := Vector3(0, rot, 0)
	var s: float = p.side
	var wide := minf(2.7, w * 0.42)
	var c := o + bs * Vector3(-s * w * 0.2, 0, 0)
	b.box(c + bs * Vector3(0, 1.3, z + 0.02), Vector3(wide + 0.36, 2.75, 0.10), trim, turn)
	b.box(c + bs * Vector3(0, 1.25, z + 0.05), Vector3(wide, 2.5, 0.05), Color("#1d1815"), turn)
	for x in [-1, 1]: b.box(c + bs * Vector3(x * (wide * 0.5 + 0.55), 1.25, z + 0.22), Vector3(1.2, 2.45, 0.08), Color("#6a4d35"), turn + Vector3(0, x * 0.35, 0))
	_door(b, o + bs * Vector3(s * w * 0.31, 0.05, z + 0.02), rot, 0.92, 2.0, trim, Color("#5d4632"))
	var q := c + bs * Vector3(0, 0, z + 0.75)
	var trades: Array = {"timber": ["wood", "cooper", "wood"], "stone": ["forge", "forge", "mason"], "wool": ["dyer", "dyer", "cooper"], "water": ["cooper", "nets", "wood"], "peat": ["potter", "forge", "cooper"], "grain": ["cooper", "forge", "potter"]}[plan.living]
	match trades[r.randi() % 3]:
		"forge":
			b.box(q + Vector3.UP * 0.3, Vector3(0.42, 0.6, 0.42), Color("#5b4330"), turn).box(q + Vector3.UP * 0.72, Vector3(0.72, 0.22, 0.30), Color("#4b4d52"), turn)
			b.surface(Dressing.pane()).box(c + bs * Vector3(0, 0.75, z + 0.08), Vector3(0.9, 0.35, 0.03), Color("#d4682c"), turn)
			for i in 3: Wares.sword(b, o + bs * Vector3(s * w * 0.06 + i * 0.25, 1.75, z + 0.10), rot, 0.1 * i, Color("#4b4d52"))
		"cooper": for i in 4: Dressing.barrel(b, q + bs * Vector3((i - 1.5) * 0.66, 0, 0.1 * (i % 2)), 0.85 + 0.1 * (i % 3), i % 2 == 0)
		"wood": Dressing.woodpile(b, q + bs * Vector3(0, 0, 0.15), rot, 2.4)
		"dyer":
			for i in 3: b.cyl(q + bs * Vector3((i - 1) * 0.95, 0, 0), 0.42, 0.46, 0.62, Dressing.WOOD, 9).cyl(q + bs * Vector3((i - 1) * 0.95, 0.60, 0), 0.38, 0.38, 0.03, Wares.DYES[(i + seed_) % 5], 9)
		"potter": for i in 5: Wares.pot(b, q + bs * Vector3((i - 2) * 0.42, 0, 0.12 * (i % 2)), Color(0.66, 0.42, 0.28).lightened(0.05 * i), 1.7)
		"nets":
			for x in [-1, 1]: b.cyl(q + bs * Vector3(x * 1.2, 0, 0.1), 0.05, 0.05, 1.7, Dressing.WOOD, 5)
			for i in 7: b.box(q + bs * Vector3((i - 3) * 0.36, 1.1, 0.1), Vector3(0.03, 1.1, 0.03), Color("#8c8468"), turn)
			for i in 4: b.box(q + bs * Vector3(0, 0.65 + i * 0.3, 0.1), Vector3(2.4, 0.03, 0.03), Color("#8c8468"), turn)
		"mason": for i in 5: _mat(b, S.STONE).box(q + bs * Vector3((i % 3 - 1) * 0.85, 0.24 + (i / 3) * 0.46, 0), Vector3(0.78, 0.44, 0.55), Color("#a9a18e").darkened(0.04 * i), turn)

func _clutter(b: MB, o: Vector3, p: Dictionary, rot: float, z: float, r: RandomNumberGenerator) -> void: # by the wall, never in the way
	var bs := Basis(Vector3.UP, rot)
	var luck := r.randf()
	var at := o + bs * Vector3(-p.side * (p.w * 0.5 - 0.4), 0, z + 0.45)
	if p.use in ["shop", "workshop"]: return
	if luck < 0.16: Dressing.barrel(b, at, r.randf_range(0.8, 1.0), r.randf() < 0.6)
	elif luck < 0.28: Dressing.crate(b, at, rot + 0.3, 0.55, [Color.TRANSPARENT, Color(0.76, 0.22, 0.15), Color(0.82, 0.60, 0.22)][r.randi() % 3])
	elif luck < 0.36: Dressing.sacks(b, at, rot)
	elif luck < 0.50: b.box(at + bs * Vector3(p.side * 0.5, 0.42, 0), Vector3(1.4, 0.09, 0.40), Dressing.WOOD.lightened(0.1), Vector3(0, rot, 0)).box(at + bs * Vector3(p.side * 0.5, 0.2, 0), Vector3(1.0, 0.4, 0.1), Dressing.WOOD, Vector3(0, rot, 0))
	elif luck < 0.60 and style != 2: Dressing.ivy(b, o + bs * Vector3(-p.side * (p.w * 0.36), 0, z + 0.03), rot, 1.1, r.randf_range(1.8, 2.6), r)
	if p.gap > 1.6 and r.randf() < 0.5: Dressing.woodpile(b, o + bs * Vector3(-p.side * (p.w * 0.5 + 0.5), 0, -0.2), rot + PI / 2, minf(p.d * 0.5, 2.2))

# ---------------------------------------------------------------- the larger buildings
func _barn(b: MB, p: Dictionary, r: RandomNumberGenerator) -> void:
	var o := Vector3(p.pos.x, 0, p.pos.y)
	var bs := Basis(Vector3.UP, p.rot)
	var turn := Vector3(0, p.rot, 0)
	var h := height(p)
	var wood := Color("#7c6148").darkened(r.randf() * 0.15)
	_mat(b, S.STONE).box(o + Vector3.UP * 0.2, Vector3(p.w + 0.12, 1.0, p.d + 0.12), Color("#938b7a"), turn)
	_mat(b, S.TIMBER, 1.6).box(o + Vector3.UP * h * 0.5, Vector3(p.w, h + 0.4, p.d), wood, turn)
	for s in [-1, 1]:
		b.box(o + bs * Vector3(s * 0.78, 1.25, p.d * 0.5 + 0.06), Vector3(1.5, 2.45, 0.10), wood.darkened(0.25), turn)
		b.box(o + bs * Vector3(s * 0.78, 1.25, p.d * 0.5 + 0.12), Vector3(0.12, 2.75, 0.05), wood.lightened(0.18), turn + Vector3(0, 0, s * 0.52))
		for z in [-1, 1]: _mat(b, S.TIMBER, 1.9).box(o + bs * Vector3(s * p.w * 0.5, h * 0.5, z * p.d * 0.5), Vector3(0.24, h, 0.24), trims[0], turn)
	_roof(b, o + Vector3.UP * h, p.w, p.d, p.rot, true, _pitch(p), S.THATCH if style != 2 else S.PLASTER, Color("#b1945a").darkened(r.randf() * 0.2), wood, S.TIMBER, 1.0)
	Dressing.hay(b, o + bs * Vector3(p.side * (p.w * 0.5 + 0.1), 0, p.d * 0.5 + 0.8), 0.42)
	if r.randf() < 0.5: Dressing.trough(b, o + bs * Vector3(-p.side * p.w * 0.36, 0, p.d * 0.5 + 0.6), p.rot)

func _barracks(b: MB, p: Dictionary, r: RandomNumberGenerator) -> void:
	var o := Vector3(p.pos.x, 0, p.pos.y)
	var bs := Basis(Vector3.UP, p.rot)
	var h := height(p)
	var stone := Color("#9b9789")
	_mat(b, S.STONE, 2.4).box(o + Vector3.UP * (h * 0.5 - 0.3), Vector3(p.w, h + 0.6, p.d), stone, Vector3(0, p.rot, 0))
	for i in 5:
		var x: float = (i - 2) * p.w * 0.2
		if i == 2: _door(b, o + bs * Vector3(x, 0.05, p.d * 0.5 + 0.02), p.rot, 1.2, 2.1, stone.darkened(0.3), Color("#4e3c2e"))
		else: _window(b, o + bs * Vector3(x, 1.7, p.d * 0.5 + 0.04), p.rot, 0.42, 0.9, stone.darkened(0.25), i % 2 == 0)
	_roof(b, o + Vector3.UP * h, p.w, p.d, p.rot, true, _pitch(p), RegionalArt.ROOF_SURFACES[style] if style != 0 else S.SLATE, Color("#5a6470"), stone, S.STONE, 0.7)
	_stack(b, o + bs * Vector3(p.w * 0.34, h, 0), p.rot, p.d * 0.5, stone.darkened(0.2))
	Sites.shields(b, o + bs * Vector3(-p.w * 0.27, 0, p.d * 0.5 + 0.55), p.rot, col, mark)
	Sites.spears(b, o + bs * Vector3(p.w * 0.36, 0, p.d * 0.5 + 0.6), p.rot)

func _warehouse(b: MB, p: Dictionary, r: RandomNumberGenerator) -> void: # doors above doors, and a hoist to reach them
	var o := Vector3(p.pos.x, 0, p.pos.y)
	var bs := Basis(Vector3.UP, p.rot)
	var turn := Vector3(0, p.rot, 0)
	var h := height(p)
	var wall: Color = walls[1].darkened(0.10)
	var trim: Color = trims[0]
	var z: float = p.d * 0.5
	_mat(b, S.STONE, 2.2).box(o + Vector3.UP * 1.2, Vector3(p.w + 0.1, 3.2, p.d + 0.1), Color("#958c7a"), turn)
	_mat(b, RegionalArt.WALL_SURFACES[style]).box(o + Vector3.UP * (h * 0.5 + 1.3), Vector3(p.w, h - 2.6, p.d), wall, turn)
	if style == 0: _beams(b, o + Vector3.UP * 2.8, p.rot, p.w, h - 2.8, z + 0.03, trim, 1, true)
	for y in [0.0, 2.95]:
		b.box(o + bs * Vector3(0, y + 1.2, z + 0.06), Vector3(2.5, 2.3, 0.10), trim, turn)
		for s in [-1, 1]: b.box(o + bs * Vector3(s * 0.56, y + 1.15, z + 0.12), Vector3(1.05, 2.1, 0.06), Color("#6d4f36"), turn)
	for s in [-1, 1]: for y in [1.7, 4.2]: _window(b, o + bs * Vector3(s * p.w * 0.35, y, z + 0.06), p.rot, 0.5, 0.6, trim, false)
	_roof(b, o + Vector3.UP * h, p.w, p.d, p.rot, false, _pitch(p), RegionalArt.ROOF_SURFACES[style], roofs[1], wall, RegionalArt.WALL_SURFACES[style])
	var arm := o + bs * Vector3(0, h + p.w * 0.27, z + 0.9)
	b.box(arm, Vector3(0.18, 0.2, 2.2), trim, turn)
	b.cyl(arm + bs * Vector3(0, 0, 0.85), 0.02, 0.02, -h * 0.55, Color("#a08a5c"), 4)
	Dressing.crate(b, arm + bs * Vector3(0, -h * 0.55 - 0.7, 0.85), p.rot, 0.7)
	for i in 3: Dressing.crate(b, o + bs * Vector3(p.side * (p.w * 0.36), 0.62 * (i / 2), z + 0.75 + 0.75 * (i % 2)), p.rot + 0.1 * i, 0.66)
	Dressing.sacks(b, o + bs * Vector3(-p.side * p.w * 0.36, 0, z + 0.7), p.rot)

## A place for the lamps of the dead: a tall nave, long windows and a bell tower seen from every gate.
func _temple(b: MB, p: Dictionary, r: RandomNumberGenerator) -> void:
	var great: bool = p.use == "temple"
	var o := Vector3(p.pos.x, 0, p.pos.y)
	var bs := Basis(Vector3.UP, p.rot)
	var turn := Vector3(0, p.rot, 0)
	var h := height(p)
	var stone: Color = [Color("#cfc4a8"), Color("#a7a79b"), Color("#eee6d4")][style]
	var pale := stone.lightened(0.18)
	var m := _mat(b, S.STONE if style != 2 else S.PLASTER, 2.6)
	var z: float = p.d * 0.5
	var nave: float = p.d if not great else p.d - 1.0
	m.box(o + bs * Vector3(0, h * 0.5 - 0.3, 0), Vector3(p.w, h + 0.6, nave), stone, turn)
	m.box(o + Vector3.UP * 0.25, Vector3(p.w + 0.5, 1.1, nave + 0.5), stone.darkened(0.12), turn)
	var bays := 5 if great else 3
	for s in [-1, 1]:
		for i in bays:
			var at := (i - (bays - 1) * 0.5) * nave / bays
			m.box(o + bs * Vector3(s * (p.w * 0.5 + 0.35), h * 0.38, at + nave / bays * 0.5), Vector3(0.9, h * 0.76, 0.6), pale, turn)
			var side := o + bs * Vector3(s * (p.w * 0.5 + 0.03), h * 0.52, at)
			_window(b, side, p.rot + s * PI / 2, 0.85, h * 0.46, pale, true, Color.TRANSPARENT, false)
			b.surface(Dressing.pane()).box(side + bs * Vector3(s * 0.07, h * 0.12, 0), Vector3(0.03, 0.55, 0.7), mark.lightened(0.15), turn)
	_roof(b, o + Vector3.UP * h, p.w, nave, p.rot, false, _pitch(p), RegionalArt.ROOF_SURFACES[style] if style != 0 else S.SLATE, mark.lerp(Color("#5b6672"), 0.72), stone, S.STONE, 0.8)
	var front := nave * 0.5
	for i in 7: # a pointed door
		var a := PI * i / 6.0
		m.box(o + bs * Vector3(cos(a) * 1.15, 2.1 + sin(a) * 1.35, front + 0.14), Vector3(0.45, 0.62, 0.42), pale, turn + Vector3(0, 0, a))
	b.box(o + bs * Vector3(0, 1.35, front + 0.10), Vector3(2.0, 2.7, 0.12), Color("#533a2a"), turn).cyl(o + bs * Vector3(0, 2.3, front + 0.06), 0.98, 0.98, 0.1, Color("#533a2a"), 12, Vector3(PI / 2, p.rot, 0))
	for s in [-1, 1]: Dressing.brazier(b, o + bs * Vector3(s * 2.3, 0, front + 1.1), 0.9)
	b.surface(Dressing.pane()).cyl(o + bs * Vector3(0, h + 0.5, front + 0.05), 1.0 if great else 0.6, 1.0 if great else 0.6, 0.1, mark.lightened(0.3), 12, Vector3(PI / 2, p.rot, 0))
	var tall := 17.0 if great else 9.5
	var wide := 4.4 if great else 2.6
	var t := o + bs * Vector3(-p.side * (p.w * 0.5 - wide * 0.32), 0, -nave * 0.5 + wide * 0.4)
	m.box(t + Vector3.UP * (tall * 0.5 - 0.3), Vector3(wide, tall + 0.6, wide), stone.darkened(0.03), turn)
	for y in ([5.5, 11.2] if great else [6.6]): m.box(t + Vector3.UP * y, Vector3(wide + 0.35, 0.34, wide + 0.35), pale, turn)
	for k in 4: # the bell openings
		var f := Basis(Vector3.UP, p.rot + k * PI / 2)
		b.box(t + f * Vector3(0, tall - wide * 0.55, wide * 0.5 + 0.02), Vector3(wide * 0.42, wide * 0.7, 0.08), Color("#231f1c"), Vector3(0, p.rot + k * PI / 2, 0))
		b.cyl(t + f * Vector3(0, tall - wide * 0.72, wide * 0.5 + 0.02), wide * 0.13, wide * 0.07, wide * 0.26, Color("#a8843f"), 8)
		if great: _window(b, t + f * Vector3(0, 8.3, wide * 0.5 + 0.03), p.rot + k * PI / 2, 0.6, 1.9, pale, k % 2 == 0, Color.TRANSPARENT, false)
	m.box(t + Vector3.UP * tall, Vector3(wide + 0.5, 0.4, wide + 0.5), pale, turn)
	if style == 2: m.ball(t + Vector3.UP * (tall + 0.3), wide * 0.5, Color("#4d8a94"), 1.1, 12)
	else: _mat(b, S.SLATE, 2.2).cyl(t + Vector3.UP * (tall + 0.2), wide * 0.74, 0.0, wide * 1.9, mark.lerp(Color("#4c5866"), 0.7), 4, Vector3(0, p.rot + PI / 4, 0))
	b.cyl(t + Vector3.UP * (tall + wide * (0.5 if style == 2 else 1.9)), 0.06, 0.03, 1.6, Color("#a8843f"), 5).ball(t + Vector3.UP * (tall + wide * (0.5 if style == 2 else 1.9) + 1.0), 0.24, Color("#d8b254"), 1.0, 7)

func _exchange(b: MB, p: Dictionary, r: RandomNumberGenerator) -> void: # an arcade below, a hall above, a clock turret over all
	var o := Vector3(p.pos.x, 0, p.pos.y)
	var bs := Basis(Vector3.UP, p.rot)
	var turn := Vector3(0, p.rot, 0)
	var stone: Color = [Color("#cbbd9b"), Color("#a5a498"), Color("#eadfc8")][style]
	var m := _mat(b, S.STONE if style != 2 else S.PLASTER, 2.4)
	var h := height(p)
	m.box(o + Vector3.UP * 1.5, Vector3(p.w - 1.5, 3.8, p.d - 1.5), stone.darkened(0.30), turn)
	m.box(o + Vector3.UP * (h * 0.5 + 1.75), Vector3(p.w, h - 3.5, p.d), stone, turn)
	for face in 4:
		var f := Basis(Vector3.UP, p.rot + face * PI / 2)
		var long: float = p.w if face % 2 == 0 else p.d
		var deep: float = (p.d if face % 2 == 0 else p.w) * 0.5
		var n := 3 if face % 2 == 0 else 5
		for i in n + 1: m.box(o + f * Vector3((i / float(n) - 0.5) * (long - 0.7), 1.6, deep - 0.35), Vector3(0.7, 3.8, 0.7), stone.lightened(0.10), Vector3(0, p.rot + face * PI / 2, 0))
		for i in n:
			var x := ((i + 0.5) / n - 0.5) * (long - 0.7)
			for s in [-1, 1]: m.box(o + f * Vector3(x + s * long / n * 0.34, 3.15, deep - 0.35), Vector3(long / n * 0.28, 0.75, 0.62), stone.lightened(0.05), Vector3(0, p.rot + face * PI / 2, s * 0.6))
			_window(b, o + f * Vector3(x, 4.9, deep + 0.04), p.rot + face * PI / 2, 0.95, 1.6, stone.lightened(0.2), true, Color.TRANSPARENT, true)
		m.box(o + f * Vector3(0, 3.6, deep + 0.05), Vector3(long + 0.3, 0.26, 0.3), stone.lightened(0.18), Vector3(0, p.rot + face * PI / 2, 0))
	_roof(b, o + Vector3.UP * h, p.w, p.d, p.rot, false, 0.95, RegionalArt.ROOF_SURFACES[style], roofs[0], stone, S.STONE, 0.9)
	var t: Vector3 = o + Vector3.UP * (h + (p.w * 0.42 if style != 2 else 0.3))
	b.box(t + Vector3.UP * 0.9, Vector3(2.0, 2.6, 2.0), Color("#e4dbc4"), turn)
	for k in 4:
		var f := Basis(Vector3.UP, p.rot + k * PI / 2)
		b.surface(Dressing.pane()).cyl(t + f * Vector3(0, 1.25, 1.0), 0.72, 0.72, 0.06, Color("#f0e6c8"), 14, Vector3(PI / 2, p.rot + k * PI / 2, 0))
		b.box(t + f * Vector3(0.0, 1.45, 1.08), Vector3(0.07, 0.5, 0.03), Color("#2a2420"), Vector3(0, p.rot + k * PI / 2, 0)).box(t + f * Vector3(0.17, 1.25, 1.08), Vector3(0.36, 0.07, 0.03), Color("#2a2420"), Vector3(0, p.rot + k * PI / 2, 0))
	_mat(b, S.SLATE, 2.2).cyl(t + Vector3.UP * 2.2, 1.7, 0.0, 2.6, col.darkened(0.15), 4, Vector3(0, p.rot + PI / 4, 0))
	b.cyl(t + Vector3.UP * 4.7, 0.05, 0.04, 1.6, Color("#a8843f"), 5)
	for s in [-1, 1]: Dressing.hanging(b, o + bs * Vector3(s * p.w * 0.36 - 0.5, 6.0, p.d * 0.5 + 0.2), o + bs * Vector3(s * p.w * 0.36 + 0.5, 6.0, p.d * 0.5 + 0.2), 2.4, col, mark)

## The common works of the quarter: whatever the place lives from is worked up here.
func _works(b: MB, p: Dictionary, r: RandomNumberGenerator) -> void:
	var o := Vector3(p.pos.x, 0, p.pos.y)
	var bs := Basis(Vector3.UP, p.rot)
	var turn := Vector3(0, p.rot, 0)
	var h := 3.6
	var stone := Color("#988f7e")
	var z: float = p.d * 0.5
	_mat(b, S.STONE, 2.2).box(o + Vector3.UP * (h * 0.5 - 0.2), Vector3(p.w, h + 0.5, p.d), stone, turn)
	for i in 3: # three open bays
		var x: float = (i - 1) * p.w * 0.31
		b.box(o + bs * Vector3(x, 1.45, z + 0.04), Vector3(p.w * 0.25, 2.8, 0.10), Color("#1c1714"), turn)
		b.box(o + bs * Vector3(x, 2.95, z + 0.10), Vector3(p.w * 0.29, 0.3, 0.24), trims[0], turn)
		if plan.living in ["stone", "peat", "grain"] and i != 1: b.surface(Dressing.pane()).box(o + bs * Vector3(x, 0.8, z + 0.10), Vector3(p.w * 0.16, 0.5, 0.04), Color("#dd6a28"), turn)
	_roof(b, o + Vector3.UP * h, p.w, p.d, p.rot, true, 0.95, RegionalArt.ROOF_SURFACES[style], roofs[1].darkened(0.1), stone, S.STONE, 1.0)
	var q := o + bs * Vector3(0, 0, z + 1.9)
	match plan.living:
		"stone", "peat": # smelters or kilns, with tall stacks
			for s in [-1, 1]:
				var c := o + bs * Vector3(s * p.w * 0.30, 0, -z * 0.3)
				_mat(b, S.STONE, 1.8).cyl(c + Vector3.UP * h, 1.0, 0.62, 6.4, Color("#87705f"), 9).cyl(c + Vector3.UP * (h + 6.3), 0.72, 0.80, 0.45, Color("#6e5a4d"), 9)
			for i in 6: b.ball(q + bs * Vector3(p.w * 0.36 + (i % 2) * 0.6, 0.2, (i / 2) * 0.5 - 0.6), 0.42, Color("#4a4440").lightened(0.05 * (i % 3)), 0.7, 5)
		"timber":
			for i in 3: b.cyl(q + bs * Vector3(-p.w * 0.45, 0.3 + (i / 2) * 0.5, (i % 2) * 0.6 - 0.2), 0.3, 0.27, 4.6, Dressing.WOOD.darkened(0.08 * i), 8, Vector3(0, p.rot, -PI / 2))
			b.cyl(o + bs * Vector3(p.w * 0.33, 2.0, z + 0.5), 1.1, 1.1, 0.06, Color("#8f9297"), 18, Vector3(PI / 2, p.rot, 0)) # the great saw
		"wool":
			for i in 3: b.cyl(q + bs * Vector3((i - 1) * 2.0, 0, 0), 0.85, 0.95, 0.8, Dressing.WOOD, 11).cyl(q + bs * Vector3((i - 1) * 2.0, 0.78, 0), 0.8, 0.8, 0.03, Wares.DYES[(i + seed_) % 5], 11)
		"water":
			Dressing.rowboat(b, q + bs * Vector3(-p.w * 0.25, 0.35, 0.1), p.rot + PI / 2, Color("#56707c"))
			for i in 3: Dressing.barrel(b, q + bs * Vector3(p.w * 0.30 + (i % 2) * 0.7, 0, (i / 2) * 0.7 - 0.3), 1.0)
		_: # grain: a hoist and a store on legs
			var g := o + bs * Vector3(p.w * 0.34, 0, z + 2.2)
			for x in [-1, 1]: for y in [-1, 1]: b.cyl(g + bs * Vector3(x * 0.9, 0, y * 0.9), 0.14, 0.24, 1.0, Color("#a49c87"), 7)
			_mat(b, S.TIMBER, 1.6).box(g + Vector3.UP * 2.0, Vector3(2.5, 2.0, 2.5), Color("#8b6c4d"), turn)
			if style != 2: _roof(b, g + Vector3.UP * 3.0, 2.5, 2.5, p.rot, false, 1.3, S.THATCH, Color("#b79a60"), Color("#8b6c4d"), S.TIMBER, 0.7)
			Dressing.sacks(b, q + bs * Vector3(-p.w * 0.3, 0, 0), p.rot)

func _washhouse(b: MB, p: Dictionary, r: RandomNumberGenerator) -> void:
	var o := Vector3(p.pos.x, 0, p.pos.y)
	var bs := Basis(Vector3.UP, p.rot)
	var turn := Vector3(0, p.rot, 0)
	_mat(b, S.STONE).box(o + Vector3.UP * 0.35, Vector3(p.w - 0.8, 0.8, p.d - 0.8), Color("#8f8777"), turn)
	b.box(o + Vector3.UP * 0.74, Vector3(p.w - 1.7, 0.06, p.d - 1.7), Color("#3f6675"), turn)
	for x in [-1, 0, 1]: for z in [-1, 1]: _mat(b, S.TIMBER, 1.9).box(o + bs * Vector3(x * (p.w * 0.5 - 0.3), 1.4, z * (p.d * 0.5 - 0.3)), Vector3(0.22, 2.8, 0.22), trims[0], turn)
	_roof(b, o + Vector3.UP * 2.8, p.w, p.d, p.rot, true, 0.9, S.THATCH if style != 2 else S.PLASTER, Color("#a68c58"), Color("#7c6148"), S.TIMBER, 0.8)

# ---------------------------------------------------------------- courts and gardens
func heart(b: MB, w: Dictionary, r: RandomNumberGenerator) -> void:
	var c := Vector3(w.c.x, 0, w.c.y)
	var out := Vector3(w.dir.x, 0, w.dir.y)
	var side := out.cross(Vector3.UP)
	var yaw := atan2(-out.x, -out.z)
	var rr: float = w.r
	var paved: bool = plan.size == 2 and w.use in ["merchants", "temple", "citadel"]
	if plan.crown != "" and w.use == "citadel": # in small pieces, so that it lies on the hill it was laid on
		var pave := _mat(b, S.PAVER, 2.2)
		var ring := func(k: int, i: int) -> Vector3: return c + Vector3(cos(i * TAU / 36.0), 0, sin(i * TAU / 36.0)) * minf(k * 1.9, rr) + Vector3.UP * 0.09
		for k in ceili(rr / 1.9): for i in 36:
			var tone := Color("#8b8272").lightened(0.05 * ((i * 7 + k * 3) % 4) * 0.4)
			pave.tri(ring.call(k, i), ring.call(k + 1, i), ring.call(k + 1, i + 1), c + Vector3.DOWN * 9.0, tone)
			if k > 0: pave.tri(ring.call(k, i), ring.call(k + 1, i + 1), ring.call(k, i + 1), c + Vector3.DOWN * 9.0, tone)
	elif w.use != "gardens": _mat(b, S.PAVER if paved else S.GRAVEL if style == 1 or w.use == "chapel" else S.DIRT, 2.2).cyl(c + Vector3.UP * 0.01, rr, rr, 0.03, Color("#8b8272") if paved else Color("#99805f") if style != 1 else Color("#84806f"), 24)
	match w.use:
		"merchants":
			for i in 3:
				var a := side * (i - 1) * 4.6 - out * 4.4
				Sites.stall(b, c + a, yaw + PI, [Color("#9c3f35"), Color("#3f6583"), Color("#8d7a34")][i], ["weaver", "pots", "food"][i], r)
			_statue(b, c + out * 1.0, yaw)
		"crafts", "yard":
			for s in [-1, 1]: Dressing.woodpile(b, c + side * s * rr * 0.72, yaw + s * PI / 2, 2.6)
			Dressing.cart(b, c - out * rr * 0.45 + side * rr * 0.34, yaw + 0.8, 2)
			_pump(b, c - side * rr * 0.36 - out * rr * 0.3, yaw)
		"temple", "chapel":
			for s in [-1, 1]:
				b.box(c + side * s * rr * 0.55 + Vector3.UP * 0.42, Vector3(1.8, 0.12, 0.5), Dressing.WOOD.lightened(0.1), Vector3(0, yaw + PI / 2, 0))
				for k in 3: Dressing.shine(b, c + side * s * (rr * 0.8) - out * (k - 1) * rr * 0.4 + Vector3.UP * 0.06, 1.6)
				for k in 3: # lamps for the dead
					var q: Vector3 = c + side * s * (rr * 0.8) - out * (k - 1) * rr * 0.4
					_mat(b, S.STONE).box(q + Vector3.UP * 0.4, Vector3(0.36, 0.8, 0.36), Color("#a9a18e"), Vector3(0, yaw, 0))
					Town.Building.lantern(b, q + Vector3.UP * 1.0, yaw)
		"poor":
			_pump(b, c + side * 1.6, yaw)
			for i in 3: Dressing.washing(b, c + side * -rr * 0.7 + out * (i - 1) * 3.4, c + side * rr * 0.7 + out * ((i - 1) * 3.4 + 0.6), r)
		"gardens":
			b.cyl(c + Vector3.UP * 0.02, 4.2, 4.2, 0.05, Color("#35616e"), 20)
			for i in 20: b.ball(c + Vector3(cos(i * TAU / 20.0), 0, sin(i * TAU / 20.0)) * 4.3, 0.36 + 0.12 * (i % 3), Color("#98917f"), 0.6, 5)
			for i in 4: b.box(c + Vector3(cos(i * PI / 2 + 0.7), 0, sin(i * PI / 2 + 0.7)) * 6.2 + Vector3.UP * 0.42, Vector3(1.8, 0.12, 0.5), Dressing.WOOD.lightened(0.1), Vector3(0, -i * PI / 2 - 0.7 + PI / 2, 0))
			for i in 8: Dressing.flowerbox(b, c + Vector3(cos(i * PI / 4), 0, sin(i * PI / 4)) * 7.8 + Vector3.UP * 0.1, -i * PI / 4 + PI / 2, 2.0, Yards.FLOWERS[i % Yards.FLOWERS.size()])
		"citadel":
			for s in [-1, 1]: Sites.spears(b, c - out * 13.0 + side * s * 6.0, yaw)

func _pump(b: MB, p: Vector3, yaw: float) -> void:
	_mat(b, S.STONE).box(p + Vector3.UP * 0.28, Vector3(2.0, 0.6, 1.1), Color("#968e7d"), Vector3(0, yaw, 0))
	b.box(p + Vector3.UP * 0.56, Vector3(1.6, 0.06, 0.75), Color("#3f6675"), Vector3(0, yaw, 0))
	b.cyl(p + Basis(Vector3.UP, yaw) * Vector3(0, 0, -0.7), 0.14, 0.12, 1.7, Dressing.WOOD, 7).box(p + Basis(Vector3.UP, yaw) * Vector3(0, 1.45, -0.35), Vector3(0.09, 0.09, 0.7), Dressing.WOOD, Vector3(0, yaw, 0))

func _statue(b: MB, p: Vector3, yaw: float) -> void:
	var m := _mat(b, S.STONE, 1.8)
	var c := Color("#b3ab97")
	m.cyl(p, 1.5, 1.4, 0.3, c, 8).box(p + Vector3.UP * 1.0, Vector3(1.1, 1.6, 1.1), c.darkened(0.06), Vector3(0, yaw, 0)).box(p + Vector3.UP * 1.86, Vector3(1.35, 0.16, 1.35), c, Vector3(0, yaw, 0))
	var bronze := Color("#5f7d6b")
	b.cyl(p + Vector3.UP * 1.95, 0.42, 0.24, 1.25, bronze, 8).ball(p + Vector3.UP * 3.45, 0.2, bronze, 1.1, 8).cyl(p + Vector3.UP * 3.05, 0.30, 0.12, 0.3, bronze, 8)
	b.cyl(p + Basis(Vector3.UP, yaw) * Vector3(0.42, 1.95, 0.15), 0.035, 0.035, 2.5, bronze.lightened(0.15), 5)

func green(b: MB, g: Dictionary, r: RandomNumberGenerator) -> void:
	var c := Vector3(g.c.x, 0, g.c.y)
	var rr: float = g.r
	var yaw := atan2(-g.c.x, -g.c.y)
	var bs := Basis(Vector3.UP, yaw)
	match g.kind:
		"garden": Dressing.garden(b, c, yaw, rr * 1.35, rr * 1.25, r)
		"washing": for i in 2: Dressing.washing(b, c + bs * Vector3(-rr * 0.7, 0, i * 2.0 - 1.0), c + bs * Vector3(rr * 0.7, 0, i * 2.0 - 0.7), r)
		"orchard":
			for i in 4: Dressing.fence(b, c + bs * Vector3([-1, 1, 1, -1][i], 0, [-1, -1, 1, 1][i]) * rr * 0.68, c + bs * Vector3([1, 1, -1, -1][i], 0, [-1, 1, 1, -1][i]) * rr * (0.68 if i != 2 else 0.2))
			if r.randf() < 0.5: Dressing.hives(b, c, yaw)
		"graves":
			for i in int(rr * 1.6):
				var q := c + bs * Vector3((i % 3 - 1) * rr * 0.42, 0, (i / 3 - 1) * rr * 0.42)
				_mat(b, S.STONE, 1.4).box(q + Vector3.UP * 0.36, Vector3(0.62, 0.95, 0.16), Color("#a09a8c").darkened(r.randf() * 0.2), Vector3(r.randf_range(-0.12, 0.08), yaw, r.randf_range(-0.08, 0.08)))
				b.box(q + bs * Vector3(0, 0.05, 0.75), Vector3(0.7, 0.14, 1.3), Color("#5f6b41"), Vector3(0, yaw, 0))
		"timber":
			for i in 2: Dressing.woodpile(b, c + bs * Vector3((i - 0.5) * rr * 0.8, 0, -0.4), yaw + 0.15 * i, minf(rr * 0.7, 3.0))
			for i in 5: b.box(c + bs * Vector3(0, 0.14 + i * 0.15, rr * 0.45), Vector3(rr, 0.11, 0.42 + 0.06 * (i % 2)), Color("#a98458").darkened(0.05 * i), Vector3(0, yaw + 0.02 * (i % 3), 0))
		"court":
			_mat(b, S.PAVER, 2.0).cyl(c + Vector3.UP * 0.01, rr * 0.9, rr * 0.9, 0.03, Color("#8d8473"), 14)
			for i in 4: Dressing.crate(b, c + bs * Vector3(-rr * 0.4 + (i % 2) * 0.72, 0.6 * (i / 3), rr * 0.2 + (i / 2) * 0.72), yaw + 0.12 * i, 0.66)
			Dressing.cart(b, c + bs * Vector3(rr * 0.35, 0, 0), yaw + 0.5, r.randi() % 3)
		"pigs":
			b.surface(RegionalArt.material(S.DIRT), 2.0).cyl(c + Vector3.UP * 0.01, rr * 0.72, rr * 0.72, 0.03, Color("#6e5338"), 12)
			for i in 8: if i != 3: Dressing.fence(b, c + Vector3(cos(i * PI / 4), 0, sin(i * PI / 4)) * rr * 0.78, c + Vector3(cos((i + 1) * PI / 4), 0, sin((i + 1) * PI / 4)) * rr * 0.78)
			for i in 3:
				var q := c + Vector3(cos(i * 2.2), 0, sin(i * 2.2)) * rr * 0.36
				b.cyl(q + Vector3(cos(i * 1.3), 0.42, sin(i * 1.3)) * -0.5 + Vector3.UP * 0.84, 0.30, 0.27, 1.0, Color("#cf9c88"), 8, Vector3(0, -i * 1.3, -PI / 2)).ball(q + Vector3(cos(i * 1.3) * 0.62, 0.46, sin(i * 1.3) * 0.62), 0.22, Color("#cf9c88"), 0.9, 6)
			Dressing.trough(b, c + bs * Vector3(0, 0, rr * 0.4), yaw)
		"drill":
			for i in 3: Sites.target(b, c + bs * Vector3((i - 1) * rr * 0.6, 0, -rr * 0.55), yaw)
			Sites.spears(b, c + bs * Vector3(rr * 0.6, 0, rr * 0.4), yaw)

## Trees that belong to the plan: orchards in rows, one by the graves. [[kind, place, size], ...]
func trees() -> Array:
	var out := []
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed_, "trees"])
	var fruit: String = ["oak", "birch", "olive"][style]
	for g in plan.greens:
		var c := Vector3(g.c.x, 0, g.c.y)
		var bs := Basis(Vector3.UP, atan2(-g.c.x, -g.c.y))
		if g.kind == "orchard":
			var k := 3 if g.r > 5.0 else 2
			for i in k: for j in k: out.append([fruit, c + bs * Vector3(i - (k - 1) * 0.5, 0, j - (k - 1) * 0.5) * g.r * 0.46, r.randf_range(0.42, 0.56)])
		elif g.kind in ["graves", "court"]: out.append([["oak", "pine", "cypress"][style], c + bs * Vector3(-g.r * 0.6, 0, -g.r * 0.6), r.randf_range(0.6, 0.8)])
		elif r.randf() < 0.4: out.append([fruit, c + bs * Vector3(g.r * 0.72, 0, -g.r * 0.6), r.randf_range(0.5, 0.7)])
	for w in plan.wards:
		var c := Vector3(w.c.x, 0, w.c.y)
		if w.use == "gardens": for i in 9: out.append([fruit, c + Vector3(cos(i * 0.7 + 0.3), 0, sin(i * 0.7 + 0.3)) * w.r * 0.93, r.randf_range(0.6, 0.85)])
		elif w.use in ["chapel", "temple"]: out.append([["oak", "birch", "olive"][style], c - Vector3(w.dir.x, 0, w.dir.y) * w.r * 0.55, 0.85])
	return out
