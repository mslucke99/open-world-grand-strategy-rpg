class_name Wares extends RefCounted
## What stands on a shopkeeper's shelves and an innkeeper's tables.
const DYES := [Color(0.62, 0.24, 0.20), Color(0.26, 0.40, 0.55), Color(0.76, 0.62, 0.32), Color(0.32, 0.46, 0.30), Color(0.48, 0.30, 0.45)]

static func bottle(b: MB, p: Vector3, col: Color, s := 1.0) -> void:
	if Parts.piece(b, "bottle", p, fposmod(p.x * 9.1 + p.z * 6.7, TAU), {"glass": col, "dye": col}, s): return
	b.cyl(p, 0.065 * s, 0.075 * s, 0.17 * s, col, 7).cyl(p + Vector3.UP * 0.17 * s, 0.075 * s, 0.024 * s, 0.06 * s, col, 7)
	b.cyl(p + Vector3.UP * 0.23 * s, 0.024 * s, 0.028 * s, 0.08 * s, col.lightened(0.1), 6).cyl(p + Vector3.UP * 0.30 * s, 0.02 * s, 0.02 * s, 0.035 * s, Color(0.66, 0.50, 0.32), 5)

static func pot(b: MB, p: Vector3, col: Color, s := 1.0) -> void:
	if Parts.put(b, "pot", p, fposmod(p.x * 9.7 + p.z * 5.3, TAU), s, {"glaze": col}): return
	b.cyl(p, 0.09 * s, 0.15 * s, 0.16 * s, col, 8).cyl(p + Vector3.UP * 0.16 * s, 0.15 * s, 0.09 * s, 0.10 * s, col, 8).cyl(p + Vector3.UP * 0.26 * s, 0.11 * s, 0.11 * s, 0.04 * s, col.darkened(0.2), 8)

static func books(b: MB, p: Vector3, yaw: float, r: RandomNumberGenerator) -> void:
	var bs := Basis(Vector3.UP, yaw)
	for i in 5:
		var h := r.randf_range(0.22, 0.32)
		b.box(p + bs * Vector3((i - 2) * 0.07, h * 0.5, 0), Vector3(0.055, h, 0.2), DYES[r.randi() % 5].darkened(0.15), Vector3(0, yaw, -0.18 if i == 4 else 0.0))
		b.box(p + bs * Vector3((i - 2) * 0.07, h * 0.72, 0.1), Vector3(0.056, 0.025, 0.01), Color(0.84, 0.70, 0.36), Vector3(0, yaw, -0.18 if i == 4 else 0.0))

static func rolls(b: MB, p: Vector3, yaw: float, wide: float, r: RandomNumberGenerator) -> void: # bolts of cloth, stacked
	var bs := Basis(Vector3.UP, yaw)
	for row in 3: for i in 3 - row:
		var c: Color = DYES[r.randi() % 5]
		var q := p + bs * Vector3((i - (2 - row) * 0.5) * 0.25, 0.12 + row * 0.21, -wide * 0.5)
		b.cyl(q, 0.12, 0.12, wide, c, 9, Vector3(PI / 2, yaw, 0))
		b.cyl(q + bs * Vector3(0, 0, -0.03), 0.03, 0.03, wide + 0.06, Dressing.WOOD, 5, Vector3(PI / 2, yaw, 0))

static func folded(b: MB, p: Vector3, yaw: float, r: RandomNumberGenerator) -> void:
	for i in 3: b.box(p + Vector3.UP * (0.045 + i * 0.085), Vector3(0.32, 0.08, 0.26), DYES[r.randi() % 5], Vector3(0, yaw + r.randf_range(-0.1, 0.1), 0))

static func sword(b: MB, p: Vector3, yaw: float, tilt: float, col: Color) -> void: # flat on a wall
	var turn := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, tilt)
	var rot := turn.get_euler()
	b.box(p + turn * Vector3(0, 0.42, 0), Vector3(0.075, 1.0, 0.02), Color(0.76, 0.78, 0.81), rot)
	b.box(p + turn * Vector3(0, -0.10, 0), Vector3(0.30, 0.05, 0.05), Color(0.72, 0.56, 0.28), rot)
	b.box(p + turn * Vector3(0, -0.24, 0), Vector3(0.045, 0.24, 0.045), col, rot)
	b.ball(p + turn * Vector3(0, -0.39, 0), 0.04, Color(0.72, 0.56, 0.28), 1.0, 5)

static func shield(b: MB, p: Vector3, yaw: float, col: Color, mark: Color, s := 0.42) -> void:
	var bs := Basis(Vector3.UP, yaw)
	b.cyl(p, s, s * 0.96, 0.06, Dressing.WOOD, 14, Vector3(PI / 2, yaw, 0)).cyl(p + bs * Vector3(0, 0, 0.02), s * 0.9, s * 0.86, 0.06, col, 14, Vector3(PI / 2, yaw, 0))
	b.box(p + bs * Vector3(0, 0, 0.085), Vector3(s * 0.28, s * 1.6, 0.02), mark, Vector3(0, yaw, 0))
	b.ball(p + bs * Vector3(0, 0, 0.09), s * 0.24, Color(0.72, 0.74, 0.77), 1.0, 7)

static func mug(b: MB, p: Vector3) -> void:
	if Parts.piece(b, "mug", p, fposmod(p.x * 7.7 + p.z * 4.3, TAU)): return
	b.cyl(p, 0.065, 0.06, 0.15, Color(0.56, 0.40, 0.24), 8).cyl(p + Vector3.UP * 0.14, 0.055, 0.045, 0.035, Color(0.93, 0.88, 0.76), 8)
	b.box(p + Vector3(0.09, 0.075, 0), Vector3(0.05, 0.09, 0.02), Color(0.45, 0.31, 0.18))

static func meal(b: MB, p: Vector3, k: int) -> void:
	if Parts.piece(b, "meal%d" % (k % 3), p, fposmod(p.x * 5.9 + p.z * 8.1, TAU), {"dye": Color(0.46, 0.20, 0.34)}): return
	b.cyl(p, 0.15, 0.17, 0.025, Color(0.70, 0.62, 0.50), 10)
	match k % 3:
		0: b.ball(p + Vector3.UP * 0.07, 0.11, Color(0.72, 0.47, 0.24), 0.65, 7)
		1:
			b.cyl(p + Vector3.UP * 0.025, 0.11, 0.12, 0.06, Color(0.90, 0.76, 0.38), 10)
			b.box(p + Vector3(0.05, 0.075, 0.05), Vector3(0.1, 0.03, 0.05), Color(0.94, 0.84, 0.52), Vector3(0, 0.6, 0))
		_:
			b.ball(p + Vector3.UP * 0.08, 0.09, Color(0.55, 0.30, 0.17), 0.8, 6)
			Flora.limb(b, p + Vector3(0.05, 0.08, 0), p + Vector3(0.2, 0.12, 0.02), 0.025, 0.02, Color(0.88, 0.83, 0.72), 5)

static func candle(b: MB, p: Vector3) -> void:
	if not Parts.piece(b, "candle", p, fposmod(p.x * 3.3 + p.z * 9.9, TAU)):
		b.cyl(p, 0.07, 0.05, 0.03, Color(0.42, 0.36, 0.26), 7).cyl(p + Vector3.UP * 0.03, 0.028, 0.024, 0.14, Color(0.90, 0.84, 0.70), 6)
	b.surface(Deeps.glowing(Color(1.0, 0.66, 0.24), 3.0)).cyl(p + Vector3.UP * 0.17, 0.016, 0.0, 0.07, Color.WHITE, 5)

static func lantern(b: MB, p: Vector3, yaw: float) -> void: # about its foot. Only the detailed set has one; it is extra, so there is nothing to draw without it
	if Parts.piece(b, "lantern", p, yaw): b.surface(Deeps.glowing(Color(1.0, 0.66, 0.24), 2.2)).cyl(p + Vector3.UP * 0.095, 0.014, 0.0, 0.06, Color.WHITE, 5)

static func keg(b: MB, p: Vector3, yaw: float, s := 1.0) -> void: # on its side, its tap towards yaw
	if Parts.piece(b, "keg", p, yaw, {}, s): return
	var bs := Basis(Vector3.UP, yaw)
	var turn := Vector3(PI / 2, yaw, 0)
	var wood := Color(0.47, 0.31, 0.18)
	for q in [[-0.42, 0.27, 0.34], [0.0, 0.34, 0.27]]: b.cyl(p + bs * Vector3(0, 0.36, q[0]) * s, q[1] * s, q[2] * s, 0.42 * s, wood, 12, turn)
	for z in [-0.38, -0.12, 0.10, 0.34]: b.cyl(p + bs * Vector3(0, 0.36, z) * s, (0.345 if absf(z) < 0.2 else 0.30) * s, (0.345 if absf(z) < 0.2 else 0.30) * s, 0.045 * s, Color(0.30, 0.30, 0.32), 12, turn)
	b.cyl(p + bs * Vector3(0, 0.36, 0.415) * s, 0.24 * s, 0.24 * s, 0.02, wood.lightened(0.16), 12, turn)
	b.box(p + bs * Vector3(0, 0.22, 0.49) * s, Vector3(0.05, 0.05, 0.16) * s, Color(0.72, 0.56, 0.28), Vector3(0, yaw, 0))
	b.box(p + bs * Vector3(0, 0.27, 0.54) * s, Vector3(0.10, 0.05, 0.03) * s, Color(0.72, 0.56, 0.28), Vector3(0, yaw, 0))

static func rug(b: MB, p: Vector3, yaw: float, w: float, d: float, col: Color, mark: Color) -> void:
	var turn := Vector3(0, yaw, 0)
	var bs := Basis(Vector3.UP, yaw)
	b.box(p, Vector3(w, 0.02, d), col.darkened(0.25), turn)
	b.box(p + Vector3.UP * 0.006, Vector3(w * 0.9, 0.02, d * 0.86), mark, turn)
	b.box(p + Vector3.UP * 0.012, Vector3(w * 0.84, 0.02, d * 0.78), col, turn)
	for i in 3: b.box(p + bs * Vector3((i - 1) * w * 0.26, 0.018, 0), Vector3(d * 0.24, 0.02, d * 0.24), mark, turn + Vector3(0, PI / 4, 0))
	for i in 14: for s in [-1, 1]: b.box(p + bs * Vector3(s * (w * 0.5 + 0.05), 0, (i - 6.5) * d / 14.0), Vector3(0.10, 0.012, 0.03), mark, turn)

static func table(b: MB, p: Vector3, r: RandomNumberGenerator) -> void: # laid, with stools about it
	var oak := Color(0.55, 0.38, 0.22)
	if not Parts.piece(b, "table", p, fposmod(p.x * 2.3 + p.z * 1.7, TAU), {"wood": oak}): b.cyl(p, 0.34, 0.26, 0.10, Dressing.WOOD, 8).cyl(p + Vector3.UP * 0.1, 0.12, 0.10, 0.75, Dressing.WOOD, 8).cyl(p + Vector3.UP * 0.84, 0.80, 0.80, 0.08, oak, 16).cyl(p + Vector3.UP * 0.80, 0.74, 0.78, 0.05, oak.darkened(0.2), 16)
	candle(b, p + Vector3.UP * 0.92)
	for i in 3:
		var a := i * 2.1
		var d := Vector3(cos(a), 0, sin(a))
		var q := p + d * 1.15
		if not Parts.put(b, "stool", q, a * 1.7):
			b.cyl(q + Vector3.UP * 0.45, 0.23, 0.23, 0.07, oak.darkened(0.08), 10)
			for k in 3: Flora.limb(b, q + Vector3(cos(k * 2.1), 0, sin(k * 2.1)) * 0.22, q + Vector3(cos(k * 2.1), 0, sin(k * 2.1)) * 0.12 + Vector3.UP * 0.47, 0.03, 0.03, Dressing.WOOD, 5)
		mug(b, p + d.rotated(Vector3.UP, 0.5) * 0.52 + Vector3.UP * 0.92)
		if r.randf() < 0.7: meal(b, p + d * 0.50 + Vector3.UP * 0.92, r.randi())

static func hearth(b: MB, p: Vector3, yaw: float) -> Vector3: # against a wall, facing yaw. Returns where the fire is
	var bs := Basis(Vector3.UP, yaw)
	var turn := Vector3(0, yaw, 0)
	Parts.piece(b, "irons", p + bs * Vector3(-0.92, 0.16, 0.62), yaw) # the fire irons, on the hearthstone
	var rock := b.surface(RegionalArt.material(RegionalArt.Surface.STONE, false), 1.6)
	var c := Color(0.66, 0.63, 0.57)
	for s in [-1, 1]: rock.box(p + bs * Vector3(s * 0.88, 0.75, 0), Vector3(0.42, 1.5, 0.85), c, turn)
	rock.box(p + bs * Vector3(0, 1.62, 0), Vector3(2.3, 0.36, 0.95), c.lightened(0.05), turn)
	rock.box(p + bs * Vector3(0, 2.6, -0.1), Vector3(1.5, 1.7, 0.65), c.darkened(0.05), turn)
	rock.box(p + bs * Vector3(0, 0.08, 0.35), Vector3(2.3, 0.16, 1.3), c.darkened(0.1), turn)
	b.box(p + bs * Vector3(0, 0.8, -0.32), Vector3(1.4, 1.4, 0.1), Color(0.07, 0.06, 0.055), turn)
	b.box(p + bs * Vector3(0, 1.85, 0.05), Vector3(2.5, 0.09, 1.1), Dressing.WOOD.lightened(0.08), turn) # the mantel, and what gets put on it
	pot(b, p + bs * Vector3(-0.8, 1.9, 0.25), DYES[1])
	candle(b, p + bs * Vector3(0.0, 1.9, 0.3))
	bottle(b, p + bs * Vector3(0.75, 1.9, 0.25), DYES[3])
	shield(b, p + bs * Vector3(0, 2.75, 0.24), yaw, DYES[0], DYES[2], 0.40)
	for i in 3: b.cyl(p + bs * Vector3(-0.36, 0.24 + (0.13 if i == 1 else 0.0), -0.12 + i * 0.15), 0.075, 0.065, 0.72, Color(0.20, 0.14, 0.10), 6, Vector3(0, yaw, -PI / 2))
	b.surface(Deeps.glowing(Color(1.0, 0.34, 0.07), 1.3)).box(p + bs * Vector3(0, 0.19, 0.03), Vector3(0.8, 0.06, 0.4), Color.WHITE, turn)
	return p + bs * Vector3(0, 0.34, 0.03)

static func larder(b: MB, a: Vector3, z: Vector3, r: RandomNumberGenerator) -> void: # hams, herbs and onions hung in a row
	Flora.limb(b, a, z, 0.035, 0.035, Dressing.WOOD, 5)
	for i in 7:
		var p := a.lerp(z, (i + 0.5) / 7.0)
		b.cyl(p - Vector3.UP * 0.16, 0.008, 0.008, 0.16, Color(0.6, 0.52, 0.36), 3)
		match i % 3:
			0: b.cyl(p - Vector3.UP * 0.55, 0.13, 0.05, 0.40, Color(0.58, 0.28, 0.20), 7).ball(p - Vector3.UP * 0.53, 0.13, Color(0.58, 0.28, 0.20), 0.8, 7)
			1: for k in 5: b.cyl(p - Vector3.UP * 0.18, 0.012, 0.05, 0.28, Color(0.34, 0.45, 0.24).darkened(r.randf() * 0.2), 4, Vector3(PI + (k - 2) * 0.14, k * 1.3, 0))
			_: for k in 5: b.ball(p - Vector3.UP * (0.18 + k * 0.08), 0.065, Color(0.80, 0.56, 0.32), 0.9, 6)
