class_name Carved extends RefCounted
## A head with a face on it, for somebody who stands near enough to be looked at: painted wood with the marks of the knife still in it, eyebrows and eyelids that
## move, and a neck that turns. Figures far away keep the plain head that Models gives them; Carved.on swaps it when you come close.
const NECK := Vector3(0, 1.47, 0)   # what the head turns on
const EYE := Vector3(0.049, 0.172, -0.107)
static var _kept := {}

## Turns somebody's plain head into a carved one. spec may name {skin, hair (Color), age, iris (Color), heavy (a wide face), long (a narrow one)}.
static func on(model: Node3D, spec := {}) -> Node3D:
	var head: MeshInstance3D = model.get_node_or_null("head")
	if head == null or head.has_node("lids"): return head
	var as_: Dictionary = head.get_meta("as", {}).duplicate()
	as_.merge(spec, true)
	var key := str(as_, Look.level)
	if not _kept.has(key):
		if _kept.size() >= 96: _kept.erase(_kept.keys()[0])
		_kept[key] = Figures.carved(as_) if Figures.there() else _make(as_)
	var parts: Dictionary = _kept[key]
	head.mesh = parts.head
	for k in ["lids", "brow_l", "brow_r"]:
		var n := MeshInstance3D.new()
		n.name = k
		n.mesh = parts[k]
		n.position = parts[k + "_at"]
		n.visibility_range_end = 26.0
		head.add_child(n)
	head.get_node("lids").scale.y = 0.05
	for k in ["arm_l", "arm_r"]: _arm(model.get_node(k), -1.0 if k == "arm_l" else 1.0)
	return head

const ELBOW := Vector3(0, -0.30, 0)
static func _arm(arm: MeshInstance3D, s: float) -> void: # a shoulder and an elbow, like a jointed doll's. Whatever was in the hand stays in it
	var q: Dictionary = arm.get_meta("as", {})
	if q.is_empty() or arm.has_node("fore"): return
	var key := str([q, s, Look.level])
	if not _kept.has(key) and Figures.there(): _kept[key] = Figures.jointed(q, s)
	if not _kept.has(key):
		var a := MB.new()
		var b := MB.new()
		var cloth: Color = q.sleeve
		var skin: Color = q.skin
		var cuff: Color = Models.LEATHER if not q.bare else skin
		var salt := hash([cloth, s])
		a.ball(Vector3(-s * 0.055, 0.000, 0), 0.088, cloth.darkened(0.04), 0.98, 8)
		_hew(a, [[0, -0.315, 0, 0.056, 0.060], [0, -0.16, 0, 0.074, 0.076], [0, 0.0, 0, 0.082, 0.084], [0, 0.045, 0, 0.060, 0.064]], cloth, 8, salt)
		b.ball(Vector3.ZERO, 0.058, cloth.darkened(0.08), 1.0, 7)
		var low := 0.092 if q.robes else 0.050
		_hew(b, [[0, -0.235, -0.004, low, low], [0, -0.12, -0.006, 0.060, 0.062], [0, 0.0, 0, 0.054, 0.056]], cloth if not q.bare else skin.darkened(0.03), 8, salt + 1)
		if q.bare: _hew(b, [[0, -0.035, 0, 0.066, 0.068], [0, 0.020, 0, 0.062, 0.064]], cloth.lightened(0.10), 8, salt + 2) # sleeves rolled
		elif not q.robes: _hew(b, [[0, -0.245, -0.004, 0.049, 0.049], [0, -0.195, -0.005, 0.056, 0.057]], cuff, 8, salt + 3)
		b.box(Vector3(0, -0.290, -0.006), Vector3(0.048, 0.080, 0.076), skin, Vector3(0.06, 0, 0))                                    # a palm
		b.box(Vector3(-s * 0.004, -0.348, -0.012), Vector3(0.040, 0.060, 0.070), skin.darkened(0.05), Vector3(0.34, 0, 0))             # fingers, a little curled
		b.box(Vector3(-s * 0.030, -0.290, -0.036), Vector3(0.020, 0.058, 0.022), skin.lightened(0.03), Vector3(0.42, 0, s * 0.24))     # and a thumb
		if q.basket: _basket(b)
		_kept[key] = {"up": a.mesh(), "fore": b.mesh()}
	arm.mesh = _kept[key].up
	var f := MeshInstance3D.new()
	f.name = "fore"
	f.mesh = _kept[key].fore
	f.position = ELBOW
	f.rotation.x = 0.22
	for c in arm.get_children():
		if not c is Node3D: continue
		arm.remove_child(c)
		f.add_child(c)
		c.position -= ELBOW
	arm.add_child(f)

static func _basket(m: MB) -> void:
	var o := -ELBOW
	for r in [[-0.98, 0.120, 0.150, -0.80, 0.160, 0.195, Color(0.62, 0.47, 0.28)], [-0.81, 0.172, 0.207, -0.775, 0.172, 0.207, Color(0.50, 0.36, 0.20)]]:
		_hew(m, [[0, r[0] + o.y, -0.02, r[1], r[2]], [0, r[3] + o.y, -0.02, r[4], r[5]]], r[6], 9, 3)
	for i in 5: m.ball(Vector3(cos(i * 1.26) * 0.07, -0.765 + o.y, -0.02 + sin(i * 1.26) * 0.09), 0.055, [Color(0.72, 0.22, 0.15), Color(0.55, 0.62, 0.25), Color(0.82, 0.58, 0.24)][i % 3], 0.9, 6)
	for s in [-1, 1]: m.box(Vector3(0, -0.72 + o.y, -0.02 + s * 0.10), Vector3(0.02, 0.02, 0.24), Color(0.50, 0.36, 0.20), Vector3(s * 0.62, 0, 0))

static func _hew(m: MB, rows: Array, col: Color, sides: int, salt: int) -> void: # a loft whose every facet took the paint a little differently
	var rings := []
	for r in rows:
		var ring := PackedVector3Array()
		for i in sides:
			var a := TAU * (i + 0.5) / sides
			ring.append(Vector3(r[0] + cos(a) * r[3], r[1], r[2] + sin(a) * r[4]))
		rings.append(ring)
	for j in range(1, rows.size()):
		var mid := Vector3(0, (rows[j][1] + rows[j - 1][1]) * 0.5, (rows[j][2] + rows[j - 1][2]) * 0.5)
		for i in sides:
			var k := (i + 1) % sides
			var t := (posmod(hash([i, j, salt]), 100) / 100.0 - 0.5) * 0.085
			var c := col.lightened(t) if t > 0.0 else col.darkened(-t)
			m.tri(rings[j - 1][i], rings[j - 1][k], rings[j][i], mid, c)
			m.tri(rings[j - 1][k], rings[j][k], rings[j][i], mid, c)
	for j in [0, rows.size() - 1]:
		var end := Vector3(rows[j][0], rows[j][1], rows[j][2])
		var inside := end + Vector3(0, 0.02 if j == 0 else -0.02, 0)
		for i in sides: m.tri(rings[j][i], rings[j][(i + 1) % sides], end, inside, col)

static func _make(q: Dictionary) -> Dictionary:
	var skin: Color = q.get("skin", Models.SKINS[0])
	var hair: Color = q.get("hair", Models.HAIR[0])
	var age: int = q.get("age", 30)
	var cut: int = q.get("cut", Models.Cut.SHORT)
	var trim: Color = q.get("trim", Color(0.5, 0.35, 0.25))
	var hat: String = q.get("hat", "")
	var wide: float = q.get("wide", 1.0)
	var salt := hash([skin, hair, cut, age])
	var old := age > 50
	var small := age < 15
	var warm := skin.lerp(Color(0.80, 0.36, 0.28), 0.11)
	var m := MB.new()
	var jaw := (0.84 if small else 1.0) * (1.04 if cut in [Models.Cut.SHORT, Models.Cut.CAP, Models.Cut.BALD, Models.Cut.BEARD] else 0.93) * wide
	_hew(m, [[0, 0.003, -0.052, 0.040 * jaw, 0.040], [0, 0.030, -0.046, 0.073 * jaw, 0.078], [0, 0.078, -0.030, 0.099 * jaw, 0.100], [0, 0.135, -0.014, 0.115 * wide, 0.112], [0, 0.182, -0.004, 0.119 * wide, 0.112],
		[0, 0.236, 0.0, 0.117, 0.118], [0, 0.290, 0.004, 0.093, 0.098], [0, 0.326, 0.006, 0.050, 0.054]], skin, 14, salt)
	# brow ridge, cheekbones, nose: three cuts of the knife each
	m.box(Vector3(0, 0.201, -0.105), Vector3(0.150, 0.020, 0.030), skin.lightened(0.03), Vector3(0.25, 0, 0))
	for s in [-1, 1]:
		m.ball(Vector3(s * 0.060 * wide, 0.116, -0.074), 0.038, warm, 0.80, 8)
		m.box(EYE * Vector3(s, 1, 1) + Vector3(0, 0, 0.010), Vector3(0.050, 0.032, 0.020), skin.darkened(0.20))                       # the socket
		m.box(EYE * Vector3(s, 1, 1) + Vector3(0, 0, -0.001), Vector3(0.041, 0.021, 0.014), Color(0.93, 0.90, 0.82))                    # white
		m.box(EYE * Vector3(s, 1, 1) + Vector3(-s * 0.002, 0, -0.0045), Vector3(0.0185, 0.021, 0.010), q.get("iris", Color(0.30, 0.24, 0.16)))
		m.box(EYE * Vector3(s, 1, 1) + Vector3(-s * 0.002, 0.0005, -0.0062), Vector3(0.0085, 0.011, 0.009), Color(0.06, 0.05, 0.05))
		m.box(EYE * Vector3(s, 1, 1) + Vector3(-s * 0.002 + 0.0045, 0.0055, -0.0069), Vector3(0.0045, 0.0045, 0.009), Color(0.98, 0.97, 0.92))      # one dab of light, both on the same side
		m.box(EYE * Vector3(s, 1, 1) + Vector3(0, 0.0125, -0.004), Vector3(0.046, 0.006, 0.016), skin.darkened(0.34))                    # lash
		m.box(EYE * Vector3(s, 1, 1) + Vector3(0, -0.0145, -0.002), Vector3(0.038, 0.005, 0.014), skin.darkened(0.14 if not old else 0.26))
		m.ball(Vector3(s * 0.116 * wide, 0.150, 0.010), 0.024, skin.darkened(0.07), 1.45, 6)
		if old: # what the years have done
			m.box(Vector3(s * 0.047, 0.083, -0.108), Vector3(0.005, 0.046, 0.012), skin.darkened(0.24), Vector3(0, 0, s * 0.35))
			m.box(EYE * Vector3(s, 1, 1) + Vector3(s * 0.031, 0.002, 0.012), Vector3(0.016, 0.004, 0.012), skin.darkened(0.22), Vector3(0, 0, -s * 0.4))
	var tip := Vector3(0, 0.118, -0.150 if not small else -0.136)
	m.tri(Vector3(0, 0.196, -0.112), Vector3(-0.020, 0.112, -0.112), tip, Vector3(0, 0.14, -0.09), skin.lightened(0.05))
	m.tri(Vector3(0, 0.196, -0.112), Vector3(0.020, 0.112, -0.112), tip, Vector3(0, 0.14, -0.09), skin.darkened(0.04))
	m.tri(Vector3(-0.020, 0.112, -0.112), Vector3(0.020, 0.112, -0.112), tip, Vector3(0, 0.14, -0.09), skin.darkened(0.20))
	m.box(Vector3(0, 0.077, -0.124), Vector3(0.050, 0.006, 0.012), skin.darkened(0.48))
	m.box(Vector3(0, 0.0685, -0.123), Vector3(0.040, 0.010, 0.013), skin.lerp(Color(0.66, 0.26, 0.22), 0.34))
	m.box(Vector3(0, 0.0825, -0.122), Vector3(0.034, 0.006, 0.012), skin.lerp(Color(0.60, 0.24, 0.20), 0.26))
	_hair(m, cut, hair, trim, salt, hat)
	var lids := MB.new()
	for s in [-1, 1]: lids.box(Vector3(EYE.x * s, 0.0, 0), Vector3(0.045, 0.026, 0.015), skin.darkened(0.08))
	var out := {"lids": _hang(lids), "lids_at": Vector3(0, EYE.y + 0.0125, EYE.z - 0.0055)}
	for s in [-1, 1]:
		var b := MB.new() # thick at the nose and thin at the temple. It turns on its middle
		var tone := hair if cut != Models.Cut.BALD else hair.lightened(0.05)
		b.box(Vector3(-s * 0.010, 0, 0), Vector3(0.026, 0.0125 if not old else 0.016, 0.015), tone.darkened(0.06))
		b.box(Vector3(s * 0.013, -0.0015, 0.004), Vector3(0.024, 0.0085, 0.013), tone, Vector3(0, -s * 0.28, -s * 0.12))
		out["brow_l" if s < 0 else "brow_r"] = b.mesh()
		out["brow_l_at" if s < 0 else "brow_r_at"] = Vector3(EYE.x * s, EYE.y + 0.033, EYE.z - 0.010)
	out["head"] = m.mesh()
	return out

static func _hang(b: MB) -> ArrayMesh: # lids come down from the top
	for i in b.v.size(): b.v[i].y -= 0.013
	return b.mesh()

static func _hair(m: MB, cut: int, hair: Color, trim: Color, salt: int, hat: String) -> void:
	var lock := func(at: Vector3, size: Vector3, rot: Vector3, k: int) -> void: m.box(at, size, hair.lightened(0.05 * (k % 3)) if k % 2 else hair.darkened(0.06 * (k % 3)), rot)
	if hat == "": _hew(m, [[0, 0.150, 0.072, 0.108, 0.058], [0, 0.215, 0.032, 0.128, 0.104], [0, 0.262, 0.016, 0.127, 0.117], [0, 0.312, 0.012, 0.096, 0.096], [0, 0.345, 0.012, 0.044, 0.048]] if cut != Models.Cut.BALD else
		[[0, 0.090, 0.066, 0.106, 0.060], [0, 0.180, 0.046, 0.129, 0.088]], hair, 12, salt)
	if cut != Models.Cut.BALD and hat == "":
		for i in 6: lock.call(Vector3(-0.082 + i * 0.033, 0.262 + 0.012 * sin(i * 1.9), -0.098 + absf(i - 2.5) * 0.010), Vector3(0.037, 0.040, 0.026), Vector3(0.35, 0, 0.30 - i * 0.11), i) # what falls over the forehead
		for s in [-1, 1]: lock.call(Vector3(s * 0.119, 0.190, -0.030), Vector3(0.020, 0.075, 0.050), Vector3(0.1, 0, s * 0.06), 1)
	match cut:
		Models.Cut.LONG:
			_hew(m, [[0, -0.150, 0.100, 0.098, 0.036], [0, -0.010, 0.082, 0.136, 0.066], [0, 0.190, 0.046, 0.137, 0.096]], hair, 10, salt + 1)
			for s in [-1, 1]: lock.call(Vector3(s * 0.122, 0.055, 0.000), Vector3(0.024, 0.200, 0.060), Vector3(0, 0, s * 0.05), 2)
		Models.Cut.BRAID:
			for i in 7:
				m.ball(Vector3(0.016 * (1 if i % 2 else -1), 0.105 - i * 0.055, 0.125 + i * 0.014), 0.042 - i * 0.0035, hair.lightened(0.07 * (i % 2)), 0.9, 6)
			m.ball(Vector3(0, -0.282, 0.222), 0.022, trim, 0.8, 6)
			for s in [-1, 1]: lock.call(Vector3(s * 0.124, 0.140, -0.044), Vector3(0.014, 0.110, 0.018), Vector3(0.12, 0, s * 0.12), 1) # the two that never stay in
		Models.Cut.SCARF:
			_hew(m, [[0, 0.040, 0.076, 0.114, 0.066], [0, 0.190, 0.040, 0.142, 0.112], [0, 0.290, 0.016, 0.122, 0.118], [0, 0.352, 0.022, 0.050, 0.052]], trim.lightened(0.14), 12, salt + 2)
			m.box(Vector3(0, -0.030, 0.128), Vector3(0.150, 0.130, 0.024), trim.lightened(0.06), Vector3(0.3, 0, 0.785))
		Models.Cut.CAP:
			_hew(m, [[0, 0.232, 0.0, 0.141, 0.137], [0, 0.284, 0.002, 0.146, 0.142], [0.02, 0.352, 0.03, 0.118, 0.114], [0.05, 0.376, 0.05, 0.046, 0.046]], trim.darkened(0.25), 11, salt + 3)
		Models.Cut.BEARD, Models.Cut.BALD:
			_hew(m, [[0, -0.045, -0.078, 0.036, 0.026], [0, 0.012, -0.066, 0.078, 0.058], [0, 0.062, -0.040, 0.105, 0.086], [0, 0.100, -0.020, 0.113, 0.094]], hair, 11, salt + 4)
			for s in [-1, 1]: m.box(Vector3(s * 0.021, 0.0925, -0.132), Vector3(0.044, 0.013, 0.016), hair.lightened(0.04), Vector3(0, 0, -s * 0.30))
			m.box(Vector3(0, 0.069, -0.133), Vector3(0.038, 0.009, 0.010), Color(0.55, 0.27, 0.23))
	match hat:
		"kettle": # the watch: a brim to keep off rain, and whatever is thrown
			_hew(m, [[0, 0.222, 0.0, 0.218, 0.208], [0, 0.238, 0.0, 0.140, 0.134], [0, 0.300, 0.0, 0.126, 0.122], [0, 0.352, 0.0, 0.060, 0.060]], Models.STEEL.darkened(0.12), 14, salt + 5)
			_hew(m, [[0, 0.150, 0.072, 0.110, 0.058], [0, 0.224, 0.030, 0.124, 0.100]], hair, 12, salt)
			for s in [-1, 1]: m.box(Vector3(s * 0.121, 0.110, -0.012), Vector3(0.008, 0.230, 0.018), Models.LEATHER, Vector3(0.12, 0, s * 0.10))
		"hood":
			_hew(m, [[0, -0.020, 0.070, 0.132, 0.090], [0, 0.180, 0.052, 0.155, 0.122], [0, 0.300, 0.016, 0.126, 0.126], [0, 0.400, 0.060, 0.034, 0.044]], trim, 12, salt + 6)
			for i in 5: lock.call(Vector3(-0.066 + i * 0.033, 0.258, -0.100), Vector3(0.036, 0.034, 0.022), Vector3(0.35, 0, 0.24 - i * 0.12), i)
		"straw":
			_hew(m, [[0, 0.250, 0.0, 0.262, 0.250], [0, 0.268, 0.0, 0.140, 0.132], [0, 0.372, 0.01, 0.100, 0.096]], Color(0.80, 0.68, 0.42), 14, salt + 7)
			_hew(m, [[0, 0.150, 0.072, 0.110, 0.058], [0, 0.256, 0.026, 0.126, 0.110]], hair, 12, salt)
		"old": # like the ones on tombs
			_hew(m, [[0, -0.050, 0.020, 0.150, 0.130], [0, 0.090, 0.040, 0.140, 0.104], [0, 0.214, 0.024, 0.136, 0.118]], Models.STEEL.darkened(0.34), 14, salt + 8)
			_hew(m, [[0, 0.206, 0.0, 0.137, 0.132], [0, 0.290, 0.0, 0.118, 0.116], [0, 0.400, 0.004, 0.026, 0.026]], Models.STEEL.darkened(0.18), 10, salt + 9)
			m.box(Vector3(0, 0.168, -0.142), Vector3(0.022, 0.092, 0.016), Models.STEEL.darkened(0.14))
