extends RefCounted
## What you are standing among, drawn finer than the rest (tools/blender: the trees and the sets of plants). Every stand of one kind goes on being one
## mesh drawn many times over; those close to you are taken out of it and drawn from the detailed part instead, in the same place.
## Why only those: finer trees everywhere would cost a laptop four to six milliseconds a picture in a wood, these about one. --play=trees measures it.
const REACH := 27.0 # for trees
const LOW := 16.0 # for what is smaller than a tree
const LOW_IN_BATTLE := 8.0 # when every thousandth of a second goes to the soldiers, and nobody looks at the daisies
const STEP := 6.0 # how far you go before it is worked out again
const LOW_STEP := 3.0
var f: Node3D
var _at := Vector2.INF
var _low_at := Vector2.INF
var _known := 0
var _low_known := 0
var _out := [] # the trees: [the stand's MultiMesh, which were taken from it, the node that draws them, where they stood]
var _low := {} # and the smaller plants, the same by the piece of land they stand on
var _due := [] # the pieces whose small plants are still to be worked out again: a few in every picture, or walking would stutter
const AT_ONCE := 900 # how many millionths of a second that may take in one picture

func _init(field: Node3D) -> void: f = field

func update(all := false) -> void:
	var here: Vector2 = f.flat(f.player.position)
	var c := Vector2i(((here + Vector2(f.land.hx, f.land.hz)) / 200.0).floor())
	var round_you := []
	for j in range(-1, 2): for i in range(-1, 2):
		var ground = f._chunks.get(c + Vector2i(i, j))
		if ground != null and is_instance_valid(ground): round_you.append(ground)
	var low := LOW_IN_BATTLE if f.get("live") != null else LOW
	var tiles: Array = f.meadow.around(here, low)
	var now := _names(round_you)
	var fresh := now != _known
	if fresh or here.distance_to(_at) >= STEP:
		_known = now
		_at = here
		_back(_out)
		if Look.level > 0: for ground: Node3D in round_you: _among(ground, REACH, true, _out)
	now = hash([low, _names(round_you + tiles)])
	if now != _low_known or here.distance_to(_low_at) >= LOW_STEP:
		_low_known = now
		_low_at = here
		_due = tiles + round_you
		for g in _low.keys(): # left behind, or gone
			if is_instance_valid(g) and g in _due and Look.level > 0: continue
			_back(_low[g])
			_low.erase(g)
		if Look.level == 0: _due.clear()
	var until := Time.get_ticks_usec() + AT_ONCE
	while not _due.is_empty() and (all or Time.get_ticks_usec() < until):
		var ground = _due.pop_front()
		if not is_instance_valid(ground): continue
		if _low.has(ground): _back(_low[ground])
		_low[ground] = []
		_among(ground, low, false, _low[ground])

func _names(list: Array) -> int: return hash([Look.level, list.map(func(n: Node) -> int: return n.get_instance_id())])

func clear() -> void:
	_back(_out)
	for g in _low: _back(_low[g])
	_low.clear()
	_due.clear()
	_low_known = 0

func _back(list: Array) -> void: # everybody back where they stood
	for q: Array in list:
		if is_instance_valid(q[2]): q[2].queue_free()
		if q[3] is PackedFloat32Array: q[0].buffer = q[3]
		else: for k in q[1].size(): q[0].set_instance_transform(q[1][k], q[3][k])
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
	var node: MultiMeshInstance3D
	if numbers: # always the whole lot of numbers at once: to ask for one of them, or change one, waits for the graphics chip
		var some := PackedFloat32Array()
		var left: PackedFloat32Array = list.duplicate()
		for i: int in near:
			some.append_array(list.slice(i * 16, i * 16 + 16))
			for k: int in [0, 2, 5, 8, 10]: left[i * 16 + k] *= 0.001 # a speck
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = fine
		mm.instance_count = near.size()
		mm.buffer = some
		node = MultiMeshInstance3D.new()
		node.multimesh = mm
		n.multimesh.buffer = left
		into.append([n.multimesh, near, node, list])
	else:
		node = f._multi(fine, near.map(func(i: int) -> Array: return list[i]), 0.0)
		for i: int in near: n.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), list[i][0].origin - Vector3.UP * 20.0)) # a speck under the ground
		into.append([n.multimesh, near, node, near.map(func(i: int) -> Transform3D: return list[i][0])])
	node.cast_shadow = n.cast_shadow
	ground.add_child(node)
