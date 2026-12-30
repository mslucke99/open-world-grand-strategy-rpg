class_name MB extends RefCounted
## Tiny mesh builder: coloured flat-shaded primitives merged into one mesh.
var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var _uv := PackedVector2Array()
var _tiles := {}
var _tile_size := 0.0
static var _mat: StandardMaterial3D

static func material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
		_mat.roughness = 0.9
	return _mat

func surface(mat: Material, repeat_m := 2.0) -> MB:
	var key := [mat, repeat_m]
	if not _tiles.has(key):
		var builder := MB.new()
		builder._tile_size = repeat_m
		_tiles[key] = builder
	return _tiles[key]

func tri(a: Vector3, b: Vector3, d: Vector3, center: Vector3, col: Color, coords := PackedVector2Array()) -> void:
	var nn := (d - a).cross(b - a).normalized()
	if nn.dot((a + b + d) / 3.0 - center) < 0.0:
		var t := b
		b = d
		d = t
		nn = -nn
		if not coords.is_empty():
			var swap := coords[1]
			coords[1] = coords[2]
			coords[2] = swap
	v.append_array([a, b, d])
	n.append_array([nn, nn, nn])
	c.append_array([col, col, col])
	if _tile_size > 0.0:
		_uv.append_array(coords if not coords.is_empty() else _project([a, b, d], nn))

func _project(points: Array, normal: Vector3) -> PackedVector2Array:
	var u := Vector3.UP.cross(normal).normalized() if absf(normal.y) < 0.99 else Vector3.RIGHT
	var up := normal.cross(u)
	var coords := PackedVector2Array()
	for p: Vector3 in points:
		coords.append(Vector2(p.dot(u), -p.dot(up)) / _tile_size)
	return coords

func _face(p: Array, f: Array, center: Vector3, col: Color, basis: Basis) -> void:
	if _tile_size <= 0.0:
		tri(p[f[0]], p[f[1]], p[f[2]], center, col)
		return
	var inverse := basis.transposed()
	var local: Array = f.map(func(i): return inverse * (p[i] - center))
	var normal: Vector3 = (local[1] - local[0]).cross(local[2] - local[0]).normalized()
	tri(p[f[0]], p[f[1]], p[f[2]], center, col, _project(local, normal))

func box(pos: Vector3, size: Vector3, col: Color, rot := Vector3.ZERO) -> MB:
	var bs := Basis.from_euler(rot)
	var p: Array[Vector3] = []
	for i in 8: p.append(pos + bs * (Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1) * size * 0.5))
	for f in [[0, 1, 3, 2], [4, 5, 7, 6], [0, 1, 5, 4], [2, 3, 7, 6], [0, 2, 6, 4], [1, 3, 7, 5]]:
		if _tile_size > 0.0:
			_face(p, [f[0], f[1], f[2]], pos, col, bs)
			_face(p, [f[0], f[2], f[3]], pos, col, bs)
		else:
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
func roof(pos: Vector3, size: Vector3, col: Color, rot := 0.0, gable: MB = null, gable_color := Color.WHITE) -> MB:
	var bs := Basis(Vector3.UP, rot)
	var x := size.x * 0.5
	var z := size.z * 0.5
	var p: Array = [Vector3(-x, 0, -z), Vector3(x, 0, -z), Vector3(-x, 0, z), Vector3(x, 0, z), Vector3(0, size.y, -z), Vector3(0, size.y, z)].map(func(q): return pos + bs * q)
	var m := pos + Vector3(0, size.y * 0.3, 0)
	for f in [[0, 4, 5], [0, 5, 2], [1, 4, 5], [1, 5, 3], [0, 1, 3], [0, 3, 2]]:
		_face(p, f, m, col, bs)
	var ends := gable if gable else self
	var tint := gable_color if gable else col
	for f in [[0, 1, 4], [2, 3, 5]]:
		ends._face(p, f, m, tint, bs)
	return self

## Lifts whatever has been drawn since `mark` was called, or lets it hang over the ground: how(x, z) is how far up each point goes.
func mark() -> Dictionary:
	var m := {"": v.size()}
	for k in _tiles: m[k] = _tiles[k].v.size()
	return m
func lift(since: Dictionary, up: float) -> void:
	for i in range(since[""], v.size()): v[i] += Vector3(0, up, 0)
	for k in _tiles: _tiles[k].lift({"": since.get(k, 0)}, up)
func drape(since: Dictionary, how: Callable) -> void:
	for i in range(since[""], v.size()): v[i] += Vector3(0, how.call(Vector2(v[i].x, v[i].z)), 0)
	for k in _tiles: _tiles[k].drape({"": since.get(k, 0)}, how)

func _add_surface(m: ArrayMesh, mat: Material) -> void:
	if v.is_empty(): return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	if not _uv.is_empty():
		arr[Mesh.ARRAY_TEX_UV] = _uv
		if mat is BaseMaterial3D and mat.normal_enabled:
			arr[Mesh.ARRAY_TANGENT] = _tangents()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(m.get_surface_count() - 1, mat)

func _tangents() -> PackedFloat32Array:
	var result := PackedFloat32Array()
	result.resize(v.size() * 4)
	for i in range(0, v.size(), 3):
		var ab := v[i + 1] - v[i]
		var ac := v[i + 2] - v[i]
		var uv_b := _uv[i + 1] - _uv[i]
		var uv_c := _uv[i + 2] - _uv[i]
		var area := uv_b.cross(uv_c)
		var tangent := Vector3.UP.cross(n[i]).normalized() if absf(n[i].y) < 0.99 else Vector3.RIGHT
		var handedness := 1.0
		if not is_zero_approx(area):
			tangent = ((ab * uv_c.y - ac * uv_b.y) / area).normalized()
			var bitangent := (ac * uv_b.x - ab * uv_c.x) / area
			handedness = -1.0 if n[i].cross(tangent).dot(bitangent) < 0.0 else 1.0
		for corner in 3:
			var offset := (i + corner) * 4
			result[offset] = tangent.x
			result[offset + 1] = tangent.y
			result[offset + 2] = tangent.z
			result[offset + 3] = handedness
	return result

func mesh() -> ArrayMesh:
	var m := ArrayMesh.new()
	_add_surface(m, material())
	for key in _tiles:
		_tiles[key]._add_surface(m, key[0])
	return m

func node() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh()
	return mi
