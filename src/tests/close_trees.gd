extends RefCounted
## The trees near you are drawn from the detailed parts (thicket.gd): each one taken out of its stand has exactly one finer one in its place,
## whoever is left behind gets the plain one back, and Light graphics have none.
class Ground extends Node3D: # as much of the field as the thicket asks for
	var player := Node3D.new()
	var land := {"hx": 400.0, "hz": 400.0}
	var _chunks := {}
	func flat(v: Vector3) -> Vector2: return Vector2(v.x, v.z)
	func _multi(m: Mesh, list: Array, _far: float) -> MultiMeshInstance3D:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = m
		mm.instance_count = list.size()
		for i in list.size(): mm.set_instance_transform(i, list[i][0])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		return mi

static func check() -> void:
	var was := Look.level
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for kind: String in Flora.CLOSE:
		for level in [1, 2]:
			Look.level = level
			assert(Flora.close(kind, 0) != null, "no close %s" % kind)
	assert(Flora.close("willow", 0) == null)
	var g := Ground.new()
	var all := []
	for i in 2: for j in 2: # four pieces of land of 200 m about the middle
		var mi := Node3D.new()
		mi.position = Vector3(i * 200.0 - 200.0, 0, j * 200.0 - 200.0)
		for kind in ["oak", "spruce", "willow"]:
			var list := []
			for k in 60: list.append([Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(0.8, 1.3)), Vector3(r.randf() * 200.0, 0, r.randf() * 200.0)), Color.WHITE])
			var n := g._multi(Flora.mesh(kind, 0), list, 0.0)
			n.set_meta("stand", [[kind, 0], list])
			mi.add_child(n)
			for q in list: all.append([kind, mi.position + q[0].origin])
		g.add_child(mi)
		g._chunks[Vector2i(i + 1, j + 1)] = mi
	var t = preload("res://src/world3d/thicket.gd").new(g)
	for at: Vector3 in [Vector3.ZERO, Vector3(40, 0, -60), Vector3(150, 0, 150)]:
		Look.level = 1
		g.player.position = at
		t.update()
		var due := all.filter(func(q): return q[0] != "willow" and Vector2(q[1].x - at.x, q[1].z - at.z).length() < t.REACH).size()
		var got := 0
		for q: Array in t._out:
			assert(q[1].size() == q[2].multimesh.instance_count and q[1].size() == q[3].size())
			var stand: Array = q[2].get_parent().get_children().filter(func(n): return n.has_meta("stand") and n.multimesh == q[0])[0].get_meta("stand")[1]
			for k in q[1].size(): assert(q[3][k] == stand[q[1][k]][0])
			got += q[1].size()
		assert(due > 0 and got == due, "%d finer trees, %d due" % [got, due])
		var before: Array = t._out.map(func(q): return q[2])
		t.update() # nobody moved: nothing is made again
		assert(before == t._out.map(func(q): return q[2]))
	g.player.position += Vector3(2, 0, 0)
	var kept: Array = t._out.map(func(q): return q[2])
	t.update()
	assert(kept == t._out.map(func(q): return q[2]))
	g._chunks[Vector2i(2, 2)].free() # a piece of land is dropped while you stand on it
	g._chunks.erase(Vector2i(2, 2))
	t.update()
	assert(t._out.is_empty())
	g.player.position = Vector3(-60, 0, -60)
	t.update()
	assert(not t._out.is_empty())
	Look.level = 0
	t.update()
	assert(t._out.is_empty())
	g.player.free()
	g.free()
	Look.level = was
	print("closetrees ok")
