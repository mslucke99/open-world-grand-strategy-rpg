extends RefCounted
## What you are standing among, drawn finer than the rest (tools/blender: the trees and the sets of plants). Every stand of one kind goes on being one
## mesh drawn many times over; those close to you are taken out of it and drawn from the detailed part instead, in the same place.
## Why only those: finer trees everywhere would cost a laptop four to six milliseconds a picture in a wood, these about one. --play=trees measures it.
const REACH := 34.0 # for trees
const LOW := 20.0 # for what is smaller than a tree
const STEP := 6.0 # how far you go before it is worked out again
const LOW_STEP := 3.0
var f: Node3D
var _at := Vector2.INF
var _low_at := Vector2.INF
var _known := 0
var _out := [] # the trees: [the stand's MultiMesh, which were taken from it, the node that draws them, where they stood]
var _low := [] # and the smaller plants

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
	ids.append(f.meadow.made)
	var known := hash(ids)
	var new_ground := known != _known
	_known = known
	if new_ground or here.distance_to(_at) >= STEP:
		_at = here
		_back(_out)
		if Look.level > 0: for ground: Node3D in round_you: _among(ground, REACH, true, _out)
	elif here.distance_to(_low_at) < LOW_STEP: return
	_low_at = here
	_back(_low)
	if Look.level == 0: return
	for ground: Node3D in round_you: _among(ground, LOW, false, _low)
	for tile in f.meadow.around(here, LOW): _among(tile, LOW, false, _low)

func clear() -> void:
	_back(_out)
	_back(_low)

func _back(list: Array) -> void: # everybody back where they stood
	for q: Array in list:
		if is_instance_valid(q[2]): q[2].queue_free()
		for k in q[1].size(): q[0].set_instance_transform(q[1][k], q[3][k])
	list.clear()

func _among(ground: Node3D, reach: float, trees: bool, into: Array) -> void:
	for n in ground.get_children():
		if not n.has_meta("stand"): continue
		var stand: Array = n.get_meta("stand") # [[kind, form], where each stands]: a list of [transform, colour], or a MultiMesh's own numbers
		if (stand[0][0] in Flora.TREES) != trees: continue
		var fine := Flora.close(stand[0][0], stand[0][1])
		if fine: _take(ground, n, fine, stand[1], reach, into)

func _take(ground: Node3D, n: MultiMeshInstance3D, fine: Mesh, list, reach: float, into: Array) -> void:
	var here: Vector3 = f.player.position - ground.position
	var near := []
	var numbers: bool = list is PackedFloat32Array
	for i in (list.size() / 16 if numbers else list.size()):
		var x: float = (list[i * 16 + 3] if numbers else list[i][0].origin.x) - here.x
		var z: float = (list[i * 16 + 11] if numbers else list[i][0].origin.z) - here.z
		if x * x + z * z < reach * reach: near.append(i)
	if near.is_empty(): return
	var taken: Array = near.map(func(i: int) -> Array: return list[i]) if not numbers else near.map(func(i: int) -> Array:
		var a: PackedFloat32Array = list.slice(i * 16, i * 16 + 16)
		return [Transform3D(Vector3(a[0], a[4], a[8]), Vector3(a[1], a[5], a[9]), Vector3(a[2], a[6], a[10]), Vector3(a[3], a[7], a[11])), Color(a[12], a[13], a[14], a[15])])
	var node: MultiMeshInstance3D = f._multi(fine, taken, 0.0)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if not numbers else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ground.add_child(node)
	for k in near.size(): n.multimesh.set_instance_transform(near[k], Transform3D(Basis.from_scale(Vector3.ONE * 0.001), taken[k][0].origin - Vector3.UP * 20.0)) # a speck under the ground
	into.append([n.multimesh, near, node, taken.map(func(q: Array) -> Transform3D: return q[0])])
