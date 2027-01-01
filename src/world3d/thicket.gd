extends RefCounted
## The trees you are standing among, drawn finer than the rest (tools/blender/leafy.py and needled.py). Every stand of trees goes on being one mesh
## drawn many times over; those within REACH are taken out of it and drawn from the detailed part instead, in the same place.
## Why only those: finer trees everywhere would cost a laptop four to six milliseconds a picture in a wood, these about one. --play=trees measures it.
const REACH := 40.0
const STEP := 6.0 # how far you go before it is worked out again
var f: Node3D
var _at := Vector2.INF
var _known := 0
var _out := [] # [the stand's MultiMesh, which trees were taken from it, the node that draws them, where they stood]

func _init(field: Node3D) -> void: f = field

func update() -> void:
	var here: Vector2 = f.flat(f.player.position)
	var c := Vector2i(((here + Vector2(f.land.hx, f.land.hz)) / 200.0).floor())
	var round_you := []
	var ids := [Look.level]
	for j in range(-1, 2): for i in range(-1, 2):
		var ground = f._chunks.get(c + Vector2i(i, j))
		if ground == null or not is_instance_valid(ground): continue
		round_you.append(ground)
		ids.append(ground.get_instance_id())
	var known := hash(ids)
	if known == _known and here.distance_to(_at) < STEP: return
	_known = known
	_at = here
	clear()
	if Look.level == 0: return
	for ground: Node3D in round_you:
		for n in ground.get_children(): if n.has_meta("stand"): _take(ground, n)

func clear() -> void: # everybody back where they stood
	for q: Array in _out:
		if is_instance_valid(q[2]): q[2].queue_free()
		for k in q[1].size(): q[0].set_instance_transform(q[1][k], q[3][k])
	_out.clear()

func _take(ground: Node3D, n: MultiMeshInstance3D) -> void:
	var key: Array = n.get_meta("stand")[0]
	var list: Array = n.get_meta("stand")[1] # [transform, colour], as the field planted them
	var here: Vector3 = f.player.position - ground.position
	var near := []
	for i in list.size():
		var d: Vector3 = list[i][0].origin - here
		if d.x * d.x + d.z * d.z < REACH * REACH: near.append(i)
	if near.is_empty(): return
	var fine := Flora.close(key[0], key[1])
	if fine == null: return
	var node: MultiMeshInstance3D = f._multi(fine, near.map(func(i): return list[i]), 0.0)
	ground.add_child(node)
	for i: int in near: n.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), list[i][0].origin - Vector3.UP * 20.0)) # a speck under the ground
	_out.append([n.multimesh, near, node, near.map(func(i): return list[i][0])])
