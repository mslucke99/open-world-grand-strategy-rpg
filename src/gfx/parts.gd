class_name Parts extends RefCounted
## Things modelled in Blender (tools/blender). A part is only shapes with named slots; the paint is chosen here, so one part
## can be many barrels. They are appended to an MB, so they share its one mesh and material with everything drawn in code.
## Where a file is missing or not yet imported, the answer is false and the caller draws the thing itself.
## There are two sets: the plain one, and under fine/ a detailed one with the same names, slots and sizes. Light graphics use the plain.
const DIR := "res://assets/parts/"
const STEP := 0.03 # what "wood~1" is lighter than "wood" by
const PAINT := {"wood": Color(0.47, 0.33, 0.21), "oak": Color(0.55, 0.38, 0.22), "iron": Color(0.25, 0.24, 0.24), "steel": Color(0.54, 0.58, 0.61),
	"sack": Color(0.70, 0.61, 0.44), "cord": Color(0.45, 0.35, 0.22), "glaze": Color(0.62, 0.36, 0.22), "leather": Color(0.24, 0.15, 0.10),
	"brass": Color(0.73, 0.53, 0.27), "linen": Color(0.78, 0.73, 0.60), "white": Color(0.93, 0.90, 0.82), "pupil": Color(0.06, 0.05, 0.05), "glint": Color(0.98, 0.97, 0.92),
	"dye": Color(0.55, 0.24, 0.20), "straw": Color(0.76, 0.63, 0.34), "glass": Color(0.30, 0.44, 0.34), "wax": Color(0.90, 0.85, 0.70), "bread": Color(0.72, 0.48, 0.24),
	"crust": Color(0.60, 0.38, 0.18), "cheese": Color(0.90, 0.76, 0.38), "meat": Color(0.55, 0.30, 0.17), "bone": Color(0.88, 0.83, 0.72), "pewter": Color(0.52, 0.53, 0.54),
	"skin": Color(0.83, 0.61, 0.47), "hair": Color(0.26, 0.15, 0.11), "coat": Color(0.27, 0.31, 0.37), "cloak": Color(0.38, 0.42, 0.48), "trim": Color(0.65, 0.50, 0.25),
	"hose": Color(0.25, 0.26, 0.28), "iris": Color(0.30, 0.24, 0.16), "lip": Color(0.72, 0.42, 0.35), "blush": Color(0.83, 0.55, 0.43),
		"stone": Color(0.50, 0.48, 0.44), "water": Color(0.22, 0.36, 0.42), "hull": Color(0.24, 0.43, 0.47), "cloth": Color(0.55, 0.24, 0.20), "hide": Color(0.42, 0.31, 0.22), "canvas": Color(0.80, 0.75, 0.62), "mark": Color(0.55, 0.24, 0.20), "tent_dark": Color(0.10, 0.08, 0.07),
	"pelt": Color(0.50, 0.40, 0.30), "ink": Color(0.12, 0.10, 0.09), "tint": Color(0.80, 0.74, 0.62), "head": Color(0.50, 0.40, 0.30), "head_ink": Color(0.22, 0.19, 0.18),
	"head_tint": Color(0.62, 0.52, 0.42), "head_horn": Color(0.66, 0.60, 0.48), "head_red": Color(0.78, 0.14, 0.10), "head_gold": Color(0.90, 0.68, 0.22),
	"leg_a": Color(0.40, 0.30, 0.24), "leg_b": Color(0.40, 0.30, 0.24),
	"stem": Color(0.38, 0.45, 0.25, 0.36), "petal": Color(0.80, 0.50, 0.60, 0.36), "petal_low": Color(0.60, 0.35, 0.50, 0.36), "heart": Color(0.92, 0.76, 0.30, 0.36), "seed": Color(0.55, 0.42, 0.24, 0.36),
	"bark": Color(0.34, 0.26, 0.19), "scar": Color(0.17, 0.15, 0.14), "leaf_low": Color(0.20, 0.30, 0.14, 0.5), "leaf": Color(0.33, 0.43, 0.20, 0.5), "leaf_high": Color(0.47, 0.57, 0.25, 0.5), "fruit": Color(0.78, 0.31, 0.16, 0.7)}
static var on := true # off, everything is drawn the old way: for comparing the two
static var _kept := {} # file -> {object name -> [{slot, step, v, n, shade, made}]}

static func file(name: String) -> Dictionary:
	if not on: return {}
	Look.ready() # or the first things built would be detailed on every machine
	var path := DIR + "fine/" + name + ".glb" if Look.level != 0 else DIR + name + ".glb"
	if not ResourceLoader.exists(path): path = DIR + name + ".glb" # no detailed one yet: the plain one will do
	if not _kept.has(path): _kept[path] = _read(path)
	return _kept[path]

static func _read(path: String) -> Dictionary:
	if not ResourceLoader.exists(path): return {}
	var scene := load(path) as PackedScene
	if scene == null: return {}
	var root := scene.instantiate()
	var found := {}
	for node: Node in [root] + root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi == null: continue
		var surfaces := []
		for s in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(s)
			var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var facing: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			var order: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var v := PackedVector3Array()
			var n := PackedVector3Array()
			if order.is_empty():
				v = at
				n = facing
			else:
				v.resize(order.size())
				n.resize(order.size())
				for i in order.size():
					v[i] = at[order[i]]
					n[i] = facing[order[i]]
			var baked: PackedColorArray = a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR] != null else PackedColorArray()
			var shade := PackedFloat32Array() # the soft shading that was worked out in Blender; white where there is none
			shade.resize(v.size())
			shade.fill(1.0)
			if not baked.is_empty():
				for i in v.size(): shade[i] = baked[order[i] if not order.is_empty() else i].r
			var slot := mi.mesh.surface_get_material(s).resource_name.split("~")
			surfaces.append({"slot": slot[0], "step": int(slot[1]) if slot.size() > 1 else 0, "v": mi.transform * v, "n": Transform3D(mi.transform.basis, Vector3.ZERO) * n,
				"shade": shade, "made": {}})
		found[String(mi.name)] = surfaces
	root.free()
	return found

## Adds a part to b, placed by xf. paint names a colour for any slot; the rest keep the usual one. Says whether it could.
static func add(b: MB, name: String, xf: Transform3D, paint := {}, object := "") -> bool:
	if b._tile_size > 0.0: return false # textured surfaces want coordinates that a part has not got
	var surfaces: Array = file(name).get(object if object != "" else name, [])
	if surfaces.is_empty(): return false
	var turned := Transform3D(xf.basis.orthonormalized(), Vector3.ZERO)
	for s: Dictionary in surfaces:
		var col: Color = paint.get(s.slot, PAINT.get(s.slot, Color.MAGENTA))
		var k: float = s.step * STEP
		if k > 0.0: col = col.lightened(k)
		elif k < 0.0: col = col.darkened(-k)
		b.v.append_array(xf * (s.v as PackedVector3Array))
		b.n.append_array(turned * (s.n as PackedVector3Array))
		b.c.append_array(_painted(s, col))
	return true

static func _painted(s: Dictionary, col: Color) -> PackedColorArray: # kept, because a town asks for the same barrel hundreds of times
	if not s.made.has(col):
		var colours := PackedColorArray()
		colours.resize(s.v.size())
		for i in colours.size():
			var k: float = s.shade[i]
			colours[i] = Color(col.r * k, col.g * k, col.b * k, col.a)
		s.made[col] = colours
	return s.made[col]

## Puts a whole person's pieces on a figure made by Models, on the joints that already move: the meshes change and nothing else.
## Where the figure has a carved face its lids and brows stay, and so does whatever it is holding.
const BODY := [["body", "body"], ["head", "head"], ["leg_l", "leg"], ["leg_r", "leg"], ["arm_l", "arm_l"], ["arm_r", "arm_r"], ["arm_l/fore", "fore_l"], ["arm_r/fore", "fore_r"], ["head/brow_l", "brow_l"], ["head/brow_r", "brow_r"], ["head/lids", "lids"]] # brows and lids only in the detailed set
static func wear(model: Node3D, name: String, paint: Dictionary) -> bool:
	if file(name).is_empty(): return false
	for pair: Array in BODY:
		var node := model.get_node_or_null(pair[0]) as MeshInstance3D
		if node == null or not file(name).has(pair[1]): continue
		var b := MB.new()
		if add(b, name, Transform3D.IDENTITY, paint, pair[1]): node.mesh = b.mesh()
	return true

## One thing from the household set (tools/blender/furniture.py), which only the detailed graphics have. It faces +z of yaw, as Furnish draws.
static func piece(b: MB, what: String, p: Vector3, yaw := 0.0, paint := {}, s := 1.0) -> bool:
	return add(b, "room", Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), p), paint, what)

## The same, standing at p, turned yaw, and s times the size.
static func put(b: MB, name: String, p: Vector3, yaw := 0.0, s := 1.0, paint := {}) -> bool:
	return add(b, name, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), p), paint)
