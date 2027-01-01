class_name Critters extends RefCounted
## Beasts that are nobody's enemy: hens in a yard, sheep on the common, deer at the edge of a wood. They keep to their ground and run from boots and hooves.
var f: Node3D
var herd: Array = []   # {node, kind, home, goal, wait, pace, phase, scare, owner}
var _wait := 0.0
var _marches: Array = [] # actual hosts close enough to disturb the animals
const KINDS := {
	"hen": {"pace": 0.7, "run": 3.4, "near": 2.6, "roam": 5.0, "size": 1.0},
	"cat": {"pace": 1.0, "run": 6.0, "near": 1.8, "roam": 9.0, "size": 1.0},
	"dog": {"pace": 1.7, "run": 5.0, "near": 1.0, "roam": 14.0, "size": 1.0},
	"sheep": {"pace": 0.6, "run": 4.2, "near": 4.0, "roam": 9.0, "size": 1.0},
	"cow": {"pace": 0.6, "run": 3.4, "near": 2.4, "roam": 10.0, "size": 1.0},
	"goat": {"pace": 0.9, "run": 5.0, "near": 3.4, "roam": 9.0, "size": 1.0},
	"deer": {"pace": 0.9, "run": 11.5, "near": 26.0, "roam": 14.0, "size": 1.0},
	"child": {"pace": 3.1, "run": 3.6, "near": 0.0, "roam": 8.5, "size": 1.0},
	"rabbit": {"pace": 1.2, "run": 8.5, "near": 10.0, "roam": 8.0, "size": 1.0},
}
static var _meshes := {}
static var _shader: Shader

func _init(field: Node3D) -> void: f = field

static func _child(b: MB, v: int) -> void:
	var skin: Color = Models.SKINS[v % 4]
	var hair: Color = Models.HAIR[(v + 1) % 4]
	var cloth: Color = [Color(0.62, 0.30, 0.22), Color(0.30, 0.42, 0.52), Color(0.58, 0.50, 0.28), Color(0.36, 0.46, 0.30), Color(0.50, 0.32, 0.46), Color(0.70, 0.62, 0.48)][v]
	var part := func(c: Color, a: float) -> Color: return Color(c.r, c.g, c.b, a)
	for s in [-1, 1]:
		var a := 0.6 if s > 0 else 0.3
		b.cyl(Vector3(s * 0.075, 0.05, 0), 0.045, 0.062, 0.46, part.call([Color(0.34, 0.26, 0.19), Color(0.28, 0.29, 0.32)][v % 2], a), 6)
		b.box(Vector3(s * 0.075, 0.035, -0.03), Vector3(0.085, 0.07, 0.17), part.call(Models.LEATHER.lightened(0.1), a))
		b.cyl(Vector3(s * 0.20, 0.56, -0.02), 0.032, 0.048, 0.32, part.call(cloth.lightened(0.12), a), 6, Vector3(0, 0, s * 0.18))
		b.ball(Vector3(s * 0.225, 0.54, -0.03), 0.042, part.call(skin, a), 1.0, 5)
	var hem := 0.24 if v % 2 else 0.42
	Models._loft(b, [[0, hem, 0, 0.175 if v % 2 else 0.145, 0.15], [0, 0.62, 0, 0.120, 0.095], [0, 0.82, 0, 0.140, 0.095], [0, 0.90, 0, 0.060, 0.055]], cloth, 8)
	Models._loft(b, [[0, 0.60, 0, 0.128, 0.103], [0, 0.64, 0, 0.126, 0.101]], Models.LEATHER, 8)
	Models._loft(b, [[0, 0.88, -0.02, 0.060, 0.062], [0, 0.96, -0.012, 0.100, 0.100], [0, 1.06, 0, 0.108, 0.106], [0, 1.15, 0, 0.060, 0.060]], skin, 9)
	Models._loft(b, [[0, 0.86 if v % 2 else 0.96, 0.055, 0.098, 0.062], [0, 1.09, 0.020, 0.118, 0.112], [0, 1.175, 0.008, 0.066, 0.064]], hair, 9)
	for s in [-1, 1]: b.box(Vector3(s * 0.040, 1.035, -0.106), Vector3(0.018, 0.022, 0.012), Color(0.12, 0.10, 0.09))

const HIP := {"hen": 0.17, "cat": 0.1872, "dog": 0.36, "sheep": 0.42, "goat": 0.42, "cow": 0.72, "deer": 0.80, "rabbit": 0.08} # the joint the shader bends about, as mesh() sets it

## The same beasts from tools/blender/critters.py, in the detailed set. Each slot is painted with the colour the code gives its
## part, and with the alpha the shader reads: 1 body, 0.8 head, 0.6 and 0.3 the two pairs of legs. The child is not a beast.
static func _set_parts(b: MB, kind: String, v: int) -> void:
	var objects := [kind + "_body", kind + "_head", kind + "_legs"]
	if kind == "cow" and v == 1: objects.append("cow_spots")
	if kind == "deer" and v == 0: objects.append("deer_antlers")
	var paint := _paint(kind, v)
	for o: String in objects: Parts.add(b, "critters", Transform3D.IDENTITY, paint, o)

static func _paint(kind: String, v: int) -> Dictionary:
	var tone := func(c: Color, a: float) -> Color: return Color(c.r, c.g, c.b, a)
	var p := {"white": Color(0.93, 0.90, 0.84), "ink": Color(0.12, 0.10, 0.09), "tint": Color(0.80, 0.74, 0.62)}
	var body := Color.WHITE
	var legs := Color.WHITE
	match kind:
		"hen":
			body = [Color(0.86, 0.82, 0.74), Color(0.58, 0.32, 0.16), Color(0.22, 0.19, 0.18)][v]
			legs = Color(0.86, 0.62, 0.20)
			p["head_red"] = tone.call(Color(0.78, 0.14, 0.10), 0.8)
			p["head_gold"] = tone.call(Color(0.90, 0.68, 0.22), 0.8)
		"cat", "dog":
			body = ([Color(0.52, 0.36, 0.20), Color(0.24, 0.21, 0.20), Color(0.80, 0.74, 0.62)] if kind == "dog" else [Color(0.74, 0.46, 0.20), Color(0.15, 0.14, 0.15), Color(0.62, 0.61, 0.60)])[v]
			legs = body
		"sheep", "goat":
			var face := Color(0.22, 0.19, 0.18) if v < 2 else Color(0.26, 0.22, 0.20)
			body = [Color(0.88, 0.85, 0.77), Color(0.80, 0.76, 0.67), Color(0.34, 0.29, 0.26)][v] if kind == "sheep" else [Color(0.72, 0.66, 0.56), Color(0.45, 0.34, 0.25), Color(0.85, 0.83, 0.78)][v]
			legs = face
			p["head_ink"] = tone.call(face, 0.8)
			p["head_tint"] = tone.call(Color(0.62, 0.52, 0.42), 0.8)
			p["head_horn"] = tone.call(Color(0.62, 0.57, 0.48), 0.8)
		"cow":
			body = [Color(0.50, 0.28, 0.15), Color(0.86, 0.82, 0.76), Color(0.24, 0.20, 0.18)][v]
			legs = body.darkened(0.12)
			p["tint"] = Color(0.80, 0.62, 0.56)
			p["ink"] = Color(0.28, 0.18, 0.13)
			p["head_tint"] = tone.call(Color(0.72, 0.56, 0.50), 0.8)
			p["head_horn"] = tone.call(Color(0.86, 0.81, 0.70), 0.8)
		"deer":
			body = [Color(0.54, 0.35, 0.20), Color(0.58, 0.40, 0.24), Color(0.48, 0.32, 0.19)][v]
			legs = body.darkened(0.15)
			p["tint"] = Color(0.82, 0.74, 0.62)
			p["head_horn"] = tone.call(Color(0.70, 0.62, 0.48), 0.8)
		"rabbit":
			body = [Color(0.50, 0.42, 0.32), Color(0.60, 0.52, 0.42), Color(0.42, 0.36, 0.30)][v]
			p["white"] = Color(0.93, 0.91, 0.87)
	p["pelt"] = body
	p["head"] = tone.call(body, 0.8)
	p["leg_a"] = tone.call(legs, 0.6)
	p["leg_b"] = tone.call(legs, 0.3)
	return p

static func mesh(kind: String, variant: int) -> Mesh: # alpha: 1 body, 0.8 head, 0.6 and 0.3 the two pairs of legs
	var key := [kind, variant % (6 if kind == "child" else 3)]
	if _meshes.has(key): return _meshes[key]
	var b := MB.new()
	var v := variant % 3
	var part := func(c: Color, a: float) -> Color: return Color(c.r, c.g, c.b, a)
	var hip := 0.5
	var from_set := kind != "child" and Parts.file("critters").has(kind + "_body") # the detailed set has this beast
	if from_set:
		hip = HIP[kind]
		_set_parts(b, kind, v)
	var legs := func(x: float, z0: float, z1: float, h: float, r: float, c: Color) -> void:
		for q in [[x, z0, 0.6], [-x, z0, 0.3], [x, z1, 0.3], [-x, z1, 0.6]]: b.cyl(Vector3(q[0], 0.0, q[1]), r * 0.75, r, h, part.call(c, q[2]), 5)
	match ("" if from_set else kind): # nothing is drawn in code for a beast that the detailed set has
		"child":
			hip = 0.50
			_child(b, variant % 6)
		"hen":
			var c: Color = [Color(0.86, 0.82, 0.74), Color(0.58, 0.32, 0.16), Color(0.22, 0.19, 0.18)][v]
			hip = 0.17
			for x in [[0.05, 0.6], [-0.05, 0.3]]: b.cyl(Vector3(x[0], 0, 0.01), 0.014, 0.016, 0.17, part.call(Color(0.86, 0.62, 0.20), x[1]), 4)
			b.ball(Vector3(0, 0.26, 0), 0.15, c, 0.85, 7)
			b.box(Vector3(0, 0.36, 0.17), Vector3(0.05, 0.20, 0.13), c.darkened(0.15), Vector3(0.6, 0, 0))
			b.cyl(Vector3(0, 0.28, -0.10), 0.075, 0.045, 0.17, part.call(c, 0.8), 6, Vector3(-0.35, 0, 0))
			b.ball(Vector3(0, 0.47, -0.17), 0.058, part.call(c, 0.8), 1.0, 6)
			b.box(Vector3(0, 0.54, -0.17), Vector3(0.02, 0.06, 0.09), part.call(Color(0.78, 0.14, 0.10), 0.8))
			b.cyl(Vector3(0, 0.465, -0.21), 0.018, 0.0, 0.06, part.call(Color(0.90, 0.68, 0.22), 0.8), 4, Vector3(-PI / 2, 0, 0))
		"cat", "dog":
			var big := kind == "dog"
			var c: Color = ([Color(0.52, 0.36, 0.20), Color(0.24, 0.21, 0.20), Color(0.80, 0.74, 0.62)] if big else [Color(0.74, 0.46, 0.20), Color(0.15, 0.14, 0.15), Color(0.62, 0.61, 0.60)])[v]
			var k := 1.0 if big else 0.52
			hip = 0.36 * k
			legs.call(0.10 * k, -0.24 * k, 0.24 * k, 0.40 * k, 0.045 * k, c)
			b.box(Vector3(0, 0.46 * k, 0), Vector3(0.23, 0.24, 0.70) * k, c)
			b.box(Vector3(0, 0.64 * k, -0.42 * k), Vector3(0.20, 0.20, 0.24) * k, part.call(c.lightened(0.05), 0.8))
			b.box(Vector3(0, 0.60 * k, -0.58 * k), Vector3(0.10, 0.10, 0.14) * k, part.call(c.darkened(0.25), 0.8))
			for x in [-1, 1]: b.cyl(Vector3(x * 0.07 * k, 0.72 * k, -0.40 * k), 0.045 * k, 0.0, 0.13 * k, part.call(c.darkened(0.2), 0.8), 4)
			b.cyl(Vector3(0, 0.52 * k, 0.33 * k), 0.035 * k, 0.018 * k, (0.34 if big else 0.62) * k, c, 5, Vector3(0.75, 0, 0))
		"sheep", "goat":
			var wool: Color = [Color(0.88, 0.85, 0.77), Color(0.80, 0.76, 0.67), Color(0.34, 0.29, 0.26)][v]
			var face := Color(0.22, 0.19, 0.18) if v < 2 else Color(0.26, 0.22, 0.20)
			hip = 0.42
			legs.call(0.15, -0.28, 0.28, 0.46, 0.045, face)
			if kind == "sheep":
				var r := RandomNumberGenerator.new()
				r.seed = v
				Flora.clump(b, Vector3(0, 0.66, 0.02), Vector3(0.34, 0.31, 0.52), wool.darkened(0.12), wool, r, true, 0.09)
			else: b.box(Vector3(0, 0.64, 0), Vector3(0.32, 0.34, 0.86), [Color(0.72, 0.66, 0.56), Color(0.45, 0.34, 0.25), Color(0.85, 0.83, 0.78)][v])
			b.box(Vector3(0, 0.84, -0.56), Vector3(0.17, 0.20, 0.30), part.call(face if kind == "sheep" else Color(0.62, 0.52, 0.42), 0.8), Vector3(0.35, 0, 0))
			for x in [-1, 1]:
				b.box(Vector3(x * 0.14, 0.90, -0.46), Vector3(0.13, 0.04, 0.07), part.call(face, 0.8), Vector3(0, 0, -x * 0.3))
				if kind == "goat": b.cyl(Vector3(x * 0.06, 0.92, -0.46), 0.028, 0.006, 0.28, part.call(Color(0.62, 0.57, 0.48), 0.8), 4, Vector3(0.7, 0, x * -0.16))
		"cow":
			var c: Color = [Color(0.50, 0.28, 0.15), Color(0.86, 0.82, 0.76), Color(0.24, 0.20, 0.18)][v]
			hip = 0.72
			legs.call(0.24, -0.62, 0.62, 0.78, 0.085, c.darkened(0.12))
			b.box(Vector3(0, 1.10, 0), Vector3(0.66, 0.72, 1.72), c)
			b.box(Vector3(0, 1.42, 0.1), Vector3(0.50, 0.14, 1.5), c.lightened(0.05))
			if v == 1: for q in [Vector3(0.335, 1.18, 0.3), Vector3(-0.335, 1.05, -0.2), Vector3(0.335, 1.0, -0.45)]: b.box(q, Vector3(0.02, 0.40, 0.52), Color(0.28, 0.18, 0.13))
			b.box(Vector3(0, 1.30, -1.00), Vector3(0.36, 0.42, 0.46), part.call(c, 0.8), Vector3(0.3, 0, 0))
			b.box(Vector3(0, 1.30, -1.32), Vector3(0.30, 0.32, 0.42), part.call(c.lightened(0.04), 0.8), Vector3(0.45, 0, 0))
			b.box(Vector3(0, 1.17, -1.50), Vector3(0.24, 0.18, 0.12), part.call(Color(0.72, 0.56, 0.50), 0.8), Vector3(0.45, 0, 0))
			for x in [-1, 1]: b.cyl(Vector3(x * 0.15, 1.48, -1.16), 0.04, 0.008, 0.32, part.call(Color(0.86, 0.81, 0.70), 0.8), 5, Vector3(0, 0, -x * 0.9))
			b.cyl(Vector3(0, 1.36, 0.86), 0.03, 0.022, 0.85, c.darkened(0.2), 4, Vector3(PI - 0.12, 0, 0))
			b.ball(Vector3(0, 0.80, 0.42), 0.20, Color(0.80, 0.62, 0.56), 0.6, 6)
		"deer":
			var c: Color = [Color(0.54, 0.35, 0.20), Color(0.58, 0.40, 0.24), Color(0.48, 0.32, 0.19)][v]
			hip = 0.80
			legs.call(0.13, -0.40, 0.42, 0.86, 0.042, c.darkened(0.15))
			b.box(Vector3(0, 1.02, 0), Vector3(0.34, 0.40, 1.08), c)
			b.box(Vector3(0, 0.84, 0.05), Vector3(0.28, 0.08, 0.86), Color(0.82, 0.74, 0.62))
			b.box(Vector3(0, 1.10, 0.56), Vector3(0.15, 0.17, 0.06), Color(0.93, 0.90, 0.84))
			b.cyl(Vector3(0, 1.08, -0.44), 0.13, 0.085, 0.60, part.call(c, 0.8), 6, Vector3(-0.55, 0, 0))
			b.box(Vector3(0, 1.66, -0.88), Vector3(0.15, 0.16, 0.36), part.call(c, 0.8), Vector3(0.25, 0, 0))
			for x in [-1, 1]:
				b.box(Vector3(x * 0.14, 1.75, -0.74), Vector3(0.17, 0.09, 0.04), part.call(c.lightened(0.1), 0.8), Vector3(0, 0, x * 0.5))
				if v == 0: # a stag
					var a := Vector3(x * 0.05, 1.74, -0.76)
					var m := a + Vector3(x * 0.24, 0.38, 0.14)
					for q in [[a, m], [m, m + Vector3(x * 0.03, 0.36, -0.08)], [m, m + Vector3(x * 0.20, 0.20, 0.10)], [a.lerp(m, 0.45), a.lerp(m, 0.45) + Vector3(x * 0.02, 0.22, -0.20)]]:
						Flora.limb(b, q[0], q[1], 0.026, 0.012, part.call(Color(0.70, 0.62, 0.48), 0.8), 4)
		"rabbit":
			var c: Color = [Color(0.50, 0.42, 0.32), Color(0.60, 0.52, 0.42), Color(0.42, 0.36, 0.30)][v]
			hip = 0.08
			b.ball(Vector3(0, 0.14, 0.05), 0.135, c, 0.9, 7)
			b.ball(Vector3(0, 0.22, -0.11), 0.082, part.call(c, 0.8), 0.95, 6)
			for x in [-1, 1]: b.box(Vector3(x * 0.032, 0.36, -0.09), Vector3(0.034, 0.18, 0.018), part.call(c.lightened(0.08), 0.8), Vector3(-0.15, 0, -x * 0.12))
			b.ball(Vector3(0, 0.15, 0.19), 0.048, Color(0.93, 0.91, 0.87), 1.0, 5)
	var m := b.mesh()
	if _shader == null:
		_shader = Shader.new()
		_shader.code = """
shader_type spatial;
render_mode specular_disabled;
uniform float hip = 0.5;
instance uniform float phase = 0.0;
instance uniform float stride = 0.0;
instance uniform float graze = 0.0;
varying vec3 hide;
void vertex() {
	float a = COLOR.a;
	if (a < 0.7) VERTEX.z += (hip - VERTEX.y) * sin(phase + (a < 0.45 ? 3.14159 : 0.0)) * stride;
	else if (a < 0.9) {
		vec3 neck = vec3(0.0, hip * 1.25, -hip * 0.45);
		vec3 q = VERTEX - neck;
		float t = -graze;
		VERTEX = neck + vec3(q.x, q.y * cos(t) - q.z * sin(t), q.y * sin(t) + q.z * cos(t));
	}
	hide = COLOR.rgb;
}
void fragment() { ALBEDO = pow(hide, vec3(2.2)); ROUGHNESS = 1.0; }
"""
	var mat := ShaderMaterial.new()
	mat.shader = _shader
	mat.set_shader_parameter("hip", hip)
	m.surface_set_material(0, mat)
	_meshes[key] = m
	return m

func add(kind: String, at: Vector2, owner: int, variant := randi() % 3) -> Dictionary:
	var n := MeshInstance3D.new()
	n.mesh = mesh(kind, variant)
	n.visibility_range_end = 190.0 if kind in ["deer", "cow", "sheep", "goat"] else 75.0
	n.position = f.at(at)
	n.rotation.y = randf() * TAU
	n.scale = Vector3.ONE * randf_range(0.88, 1.12)
	f.outdoors.add_child(n)
	var q := {"node": n, "kind": kind, "home": at, "goal": at, "wait": randf() * 6.0, "phase": randf() * TAU, "scare": 0.0, "owner": owner, "graze": 0.0}
	herd.append(q)
	return q

func drop(owner: int) -> void:
	for q in herd: if q.owner == owner: q.node.queue_free()
	herd = herd.filter(func(q): return q.owner != owner)

## A startled animal carries its alarm to its own nearby group.
func _warn_herd(first: Dictionary, threat: Vector3) -> void:
	if first.kind not in ["deer", "sheep", "goat", "cow", "hen", "rabbit"]: return
	var start: Vector3 = first.node.position
	for other in herd:
		if other == first or other.owner != first.owner or other.kind != first.kind or other.scare > 0.0: continue
		if other.home.distance_squared_to(first.home) > 900.0 or other.node.position.distance_squared_to(start) > 324.0: continue
		var away := Vector2(other.node.position.x - threat.x, other.node.position.z - threat.z)
		if away.length_squared() < 0.01: away = Vector2.from_angle(randf() * TAU)
		other.scare = randf_range(1.4, 3.0)
		other.goal = f.flat(other.node.position) + away.normalized().rotated(randf_range(-0.35, 0.35)) * KINDS[other.kind].run * 2.0
		other.wait = 0.0

func tick(dt: float) -> void:
	if f.dungeon: return
	var me: Vector3 = f.player.position
	var loud: float = 1.7 if f.player.mounted else 0.45 if f.player.moving < 2.5 else 1.0
	for q in herd:
		var n: MeshInstance3D = q.node
		var k: Dictionary = KINDS[q.kind]
		var off := Vector2(n.position.x - me.x, n.position.z - me.z)
		var far := off.length()
		if far > 200.0: continue
		var here: Vector2 = f.flat(n.position)
		if (far < k.near * loud and f.player.moving > 0.4) or f.live != null and far < 60.0:
			if q.scare <= 0.0: _warn_herd(q, me)
			q.scare = randf_range(1.4, 3.0)
			q.goal = here + off.normalized().rotated(randf_range(-0.6, 0.6)) * k.run * 2.6
			q.wait = 0.0
		elif q.scare <= 0.0 and q.kind != "child":
			for host in _marches:
				if host.state not in ["march", "retreat"] or host.men <= 0.0: continue
				var away: Vector2 = here - host.pos
				var reach: float = 24.0 + clampf(host.men / 80.0, 0.0, 24.0)
				if away.length_squared() > reach * reach: continue
				if away.length_squared() < 0.01: away = Vector2.from_angle(randf() * TAU)
				_warn_herd(q, f.scene(host.pos, n.position.y))
				q.scare = randf_range(2.0, 4.0)
				q.goal = here + away.normalized().rotated(randf_range(-0.35, 0.35)) * k.run * 2.6
				q.wait = 0.0
				break
		q.scare -= dt
		var pace: float = 0.0
		var to: Vector2 = q.goal - here
		if to.length() > 0.35 and q.wait <= 0.0:
			pace = k.run if q.scare > 0.0 else k.pace
			var step := to.normalized() * pace * dt
			var next := here + step
			var p: Vector3 = f.at(next)
			if f.solid(p + Vector3.UP * 0.3) or f.in_water(p) or absf(p.y - n.position.y) > 0.9 * maxf(step.length(), 0.2) + 0.25:
				q.goal = here
				q.wait = randf_range(0.2, 1.0)
			else:
				n.position = p
				n.rotation.y = lerp_angle(n.rotation.y, atan2(-to.x, -to.y), minf(dt * 7.0, 1.0))
				if q.kind == "rabbit" or q.kind == "hen" and q.scare > 0.0: n.position.y += absf(sin(q.phase * 0.5)) * (0.26 if q.kind == "rabbit" else 0.12)
		else:
			q.wait -= dt
			if q.wait <= 0.0:
				q.goal = q.home + Vector2.from_angle(randf() * TAU) * randf() * k.roam
				q.wait = 0.0 if randf() < 0.55 else randf_range(2.0, 9.0)
				if q.kind == "child": # one runs, the others are after them
					var others := herd.filter(func(o): return o.owner == q.owner and o != q)
					q.wait = 0.0 if randf() < 0.8 else randf_range(0.6, 2.5)
					if not others.is_empty() and randf() < 0.6: q.goal = f.flat(others.pick_random().node.position)
				if q.wait > 0.0: q.goal = here
				if q.scare < -20.0 and here.distance_to(q.home) > k.roam * 4.0: q.home = here # they have moved on
		q.phase += dt * (pace * 5.0 / maxf(sqrt(KINDS[q.kind].size), 0.5) if pace > 0.0 else 0.0)
		var down := 1.0 if pace == 0.0 and q.scare < -2.0 and q.kind in ["sheep", "cow", "deer", "goat", "hen", "rabbit"] and fmod(q.phase + f._drift * 40.0 + q.home.x, 5.0) < 3.4 else 0.0
		q.graze = move_toward(q.graze, down * (0.95 if q.kind != "deer" else 1.25), dt * 1.6)
		n.set_instance_shader_parameter("phase", q.phase)
		n.set_instance_shader_parameter("stride", minf(pace * 0.16, 0.62))
		n.set_instance_shader_parameter("graze", q.graze)
	_wait -= dt
	if _wait > 0.0: return
	_wait = 2.0
	var player_at: Vector2 = f.flat(me)
	_marches = f.world.s.armies.filter(func(a): return a.state in ["march", "retreat"] and a.men > 0.0 and a.pos.distance_squared_to(player_at) < 300.0 * 300.0)
	_wild()

const WILD := -7
func _wild() -> void: # a few beasts of the country, met while travelling
	var p: Vector2 = f.flat(f.player.position)
	for q in herd: if q.owner == WILD and f.flat(q.node.position).distance_to(p) > 230.0:
		q.node.queue_free()
		q.owner = -999
	herd = herd.filter(func(q): return q.owner != -999)
	if herd.filter(func(q): return q.owner == WILD).size() > 7 or f.player.moving < 1.5 or f.live != null: return
	var at := p + Vector2.from_angle(randf() * TAU) * randf_range(75.0, 150.0)
	if absf(at.x) > f.land.hx - 60.0 or absf(at.y) > f.land.hz - 60.0: return
	if f.world.s.setts.any(func(t): return t.pos.distance_to(at) < World.radius(t) + 60.0): return
	var h: float = f.land.ground(at.x, at.y)
	var kind: String = {Land.Biome.WOODLAND: "deer", Land.Biome.MEADOW: ["deer", "rabbit", "rabbit"].pick_random(), Land.Biome.MOOR: ["rabbit", "sheep"].pick_random(), Land.Biome.HIGHLAND: "goat"}.get(f.land.biome(at.x, at.y, h), "")
	if kind == "" or not f.land.river_at(at, 4.0).is_empty(): return
	for i in {"deer": 4, "rabbit": 3, "sheep": 5, "goat": 4}[kind]: add(kind, at + Vector2.from_angle(i * 2.4) * (1.5 + i * 1.3), WILD, i if kind == "deer" else randi() % 3)
