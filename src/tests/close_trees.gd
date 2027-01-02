extends RefCounted
## What grows near you is drawn from the detailed parts (thicket.gd): each one taken out of its stand has exactly one finer one in its place,
## whoever is left behind gets the plain one back, and Light graphics have none.
class Tiles: # and of the meadow
	var list := []
	func around(_p: Vector2, _reach: float) -> Array: return list.filter(func(n): return is_instance_valid(n))
class Ground extends Node3D: # as much of the field as the thicket asks for
	var player := Node3D.new()
	var land := {"hx": 400.0, "hz": 400.0}
	var _chunks := {}
	var meadow := Tiles.new()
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

static func _low(t) -> int: # how many smaller plants are drawn finer
	var n := 0
	for g in t._low: for q: Array in t._low[g]: n += q[1].size()
	return n

static func check() -> void:
	_tables()
	var was := Look.level
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for kind: String in Flora.CLOSE:
		for level in [1, 2]:
			Look.level = level
			assert(Flora.close(kind, 0) != null, "no close %s" % kind)
	assert(Flora.close("rock", 0) == null and Flora.close("willow", 0) != null)
	var g := Ground.new()
	var all := []
	for i in 2: for j in 2: # four pieces of land of 200 m about the middle
		var mi := Node3D.new()
		mi.position = Vector3(i * 200.0 - 200.0, 0, j * 200.0 - 200.0)
		for kind in ["oak", "spruce", "willow", "bush", "rock"]:
			var list := []
			for k in 60: list.append([Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(0.8, 1.3)), Vector3(r.randf() * 200.0, 0, r.randf() * 200.0)), Color.WHITE])
			var n := g._multi(Flora.mesh(kind, 0), list, 0.0)
			n.set_meta("stand", [[kind, 0], list])
			mi.add_child(n)
			for q in list: all.append([kind, mi.position + q[0].origin])
		g.add_child(mi)
		g._chunks[Vector2i(i + 1, j + 1)] = mi
	var tile := Node3D.new() # a piece of meadow with two tufts of grass, one of them by your feet
	var tufts := PackedFloat32Array([1, 0, 0, 2, 0, 1, 0, 0, 0, 0, 1, 3, 1, 1, 1, 1, 1, 0, 0, 90, 0, 1, 0, 0, 0, 0, 1, 3, 1, 1, 1, 1])
	var grass := MultiMeshInstance3D.new()
	grass.multimesh = MultiMesh.new()
	grass.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	grass.multimesh.use_colors = true
	grass.multimesh.mesh = Flora.mesh("grass")
	grass.multimesh.instance_count = 2
	grass.multimesh.buffer = tufts
	grass.set_meta("stand", [["grass", 0], tufts])
	tile.add_child(grass)
	g.add_child(tile)
	g.meadow.list = [tile]
	var t = preload("res://src/world3d/thicket.gd").new(g)
	for at: Vector3 in [Vector3.ZERO, Vector3(40, 0, -60), Vector3(150, 0, 150)]:
		Look.level = 1
		g.player.position = at
		t.update()
		var due := all.filter(func(q): return q[0] in Flora.TREES and Vector2(q[1].x - at.x, q[1].z - at.z).length() < t.REACH).size()
		var got := 0
		for q: Array in t._out:
			assert(q[1].size() == q[2].multimesh.instance_count and q[1].size() == q[3].size())
			var stand: Array = q[2].get_parent().get_children().filter(func(n): return n.has_meta("stand") and n.multimesh == q[0])[0].get_meta("stand")[1]
			for k in q[1].size(): assert(q[3][k] == stand[q[1][k]][0])
			got += q[1].size()
		assert(due > 0 and got == due, "%d finer trees, %d due" % [got, due])
		t.update(true)
		assert(_low(t) == all.filter(func(q): return q[0] == "bush" and Vector2(q[1].x - at.x, q[1].z - at.z).length() < t.LOW).size() + int(at == Vector3.ZERO), "the bushes, and one tuft of grass")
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
	assert(t._out.is_empty() and t._low.is_empty())
	assert(grass.multimesh.buffer == tufts)
	g.player.free()
	g.free()
	Look.level = was
	print("closetrees ok")

static func _tables() -> void: # what the country is planted with can all be drawn, and there is room for it
	for table: Dictionary in [Flora.GROWS, Flora.GROWS_FAR, Flora.BETWEEN, Flora.BETWEEN_FAR]:
		for biome: int in table:
			var sum := 0.0
			for q: Array in table[biome]:
				sum += q[2]
				assert(q[1] < Plants.forms(q[0]) or Plants.known(q[0]).is_empty(), "there is no %s%d" % [q[0], q[1]])
				assert(Flora.mesh(q[0], q[1]).get_surface_count() > 0, "%s has no drawing" % q[0])
			if table == Flora.BETWEEN or table == Flora.BETWEEN_FAR: assert(sum <= Flora.TRIES, "more plants than places in %d" % biome)
			else: assert(absf(sum - 1.0) < 0.005, "the shares in %d come to %.2f" % [biome, sum])
	for table: Dictionary in [Plants.SPREAD, Plants.SPREAD_FAR]: for list: Array in table.values(): for q: Array in list:
		assert(Flora.mesh(q[0]).get_surface_count() > 0 and q[4] < q[5], "%s has no drawing or no season" % q[0])
