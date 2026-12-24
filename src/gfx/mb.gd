class_name MB extends RefCounted
## Tiny mesh builder: coloured flat-shaded primitives merged into one mesh.
var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
static var _mat: StandardMaterial3D

static func material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
		_mat.roughness = 0.9
	return _mat

func tri(a: Vector3, b: Vector3, d: Vector3, center: Vector3, col: Color) -> void:
	var nn := (d - a).cross(b - a).normalized()
	if nn.dot((a + b + d) / 3.0 - center) < 0.0:
		var t := b
		b = d
		d = t
		nn = -nn
	v.append_array([a, b, d])
	n.append_array([nn, nn, nn])
	c.append_array([col, col, col])

func box(pos: Vector3, size: Vector3, col: Color, rot := Vector3.ZERO) -> MB:
	var bs := Basis.from_euler(rot)
	var p: Array[Vector3] = []
	for i in 8: p.append(pos + bs * (Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1) * size * 0.5))
	for f in [[0, 1, 3, 2], [4, 5, 7, 6], [0, 1, 5, 4], [2, 3, 7, 6], [0, 2, 6, 4], [1, 3, 7, 5]]:
		tri(p[f[0]], p[f[1]], p[f[2]], pos, col)
		tri(p[f[0]], p[f[2]], p[f[3]], pos, col)
	return self

## Vertical frustum from pos (base centre). r1 = 0 makes a cone.
func cyl(pos: Vector3, r0: float, r1: float, height: float, col: Color, sides := 7, rot := Vector3.ZERO) -> MB:
	var bs := Basis.from_euler(rot)
	var mid := pos + bs * Vector3(0, height * 0.5, 0)
	var top := pos + bs * Vector3(0, height, 0)
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		var p0 := pos + bs * Vector3(cos(a) * r0, 0, sin(a) * r0)
		var p1 := pos + bs * Vector3(cos(b) * r0, 0, sin(b) * r0)
		var q0 := pos + bs * Vector3(cos(a) * r1, height, sin(a) * r1)
		var q1 := pos + bs * Vector3(cos(b) * r1, height, sin(b) * r1)
		if r0 > 0.0:
			tri(p0, p1, q0, mid, col)
			tri(p0, p1, pos, mid, col)
		if r1 > 0.0:
			tri(p1, q1, q0, mid, col)
			tri(q0, q1, top, mid, col)
	return self

func ball(pos: Vector3, r: float, col: Color, squash := 1.0, seg := 6) -> MB:
	for j in seg / 2 + 1:
		for i in seg:
			var f := func(ii: int, jj: int) -> Vector3:
				var th := PI * jj / (seg / 2 + 1)
				var ph := TAU * ii / seg
				return pos + Vector3(sin(th) * cos(ph), cos(th) * squash, sin(th) * sin(ph)) * r
			var a: Vector3 = f.call(i, j)
			var b: Vector3 = f.call(i + 1, j)
			var d: Vector3 = f.call(i, j + 1)
			var e: Vector3 = f.call(i + 1, j + 1)
			if j > 0: tri(a, b, e, pos, col)
			if j < seg / 2: tri(a, e, d, pos, col)
	return self

## Gabled roof: base centre, size.x wide, size.z long, size.y tall.
func roof(pos: Vector3, size: Vector3, col: Color, rot := 0.0) -> MB:
	var bs := Basis(Vector3.UP, rot)
	var x := size.x * 0.5
	var z := size.z * 0.5
	var p: Array = [Vector3(-x, 0, -z), Vector3(x, 0, -z), Vector3(-x, 0, z), Vector3(x, 0, z), Vector3(0, size.y, -z), Vector3(0, size.y, z)].map(func(q): return pos + bs * q)
	var m := pos + Vector3(0, size.y * 0.3, 0)
	for f in [[0, 1, 4], [2, 3, 5], [0, 4, 5], [0, 5, 2], [1, 4, 5], [1, 5, 3], [0, 1, 3], [0, 3, 2]]: tri(p[f[0]], p[f[1]], p[f[2]], m, col)
	return self

func mesh() -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	var m := ArrayMesh.new()
	if v.size() > 0:
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		m.surface_set_material(0, material())
	return m

func node() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh()
	return mi
