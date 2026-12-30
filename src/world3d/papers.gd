class_name Papers extends RefCounted
## Where the reading matter is: a board by the square with the printer's sheet on it and whatever else is pinned up, a few stones outside the gate, words on doors, chalk on walls,
## the first milestone. Letters for you are kept behind the board by whoever has the gate. What there is, and where, comes from Library.
var f: Node3D
var town: Town
var node: Node3D
var list := []               # {pos, r, label, do}
var _t := 0.0

func _init(field: Node3D) -> void: f = field

func tick(dt: float) -> void:
	_t -= dt
	if _t > 0.0: return
	_t = 0.8
	var here: Vector2 = f.flat(f.player.position)
	var near: Town = null
	if f.dungeon == null and f.live == null: for id in f.towns:
		var x: Town = f.towns[id]
		if is_instance_valid(x) and x.t.battle < 0 and x.t.pos.distance_to(here) < World.radius(x.t) + 60.0: near = x
	if near != town or town and not is_instance_valid(node):
		clear()
		if near: _build(near)
func clear() -> void:
	if is_instance_valid(node): node.queue_free()
	node = null
	town = null
	list = []
func spots() -> Array:
	if town == null or not is_instance_valid(town): return []
	var out := list.filter(func(q): return q.pos.distance_squared_to(f.player.position) < 30.0)
	for q in out: if q.has("board"): q.label = label()
	return out

func read(id: String) -> void:
	var w: World = f.world
	var t: Dictionary = town.t if town else w.nearest_sett(f.flat(f.player.position))
	Library.note(w, G.hero.h, id)
	Reader.open(G.ui, Library.pages(w, t, id))
func board() -> void:
	var w: World = f.world
	f.keeping.read(town.t)
	var h: Dictionary = G.hero.h
	var out := []
	for id in Library.post(w, h): # yours first
		Library.note(w, h, id)
		out.append_array(Library.pages(w, town.t, id))
	out.append_array(Library.sheet_pages(w))
	for id in Library.lying(w, town.t, h).board:
		Library.note(w, h, id)
		out.append_array(Library.pages(w, town.t, id))
	if out.is_empty(): return G.say("Four nails, and nothing on them.", Color.GRAY)
	Reader.open(G.ui, out)
	G.save_soon()

# ---------------------------------------------------------------- the things themselves
func _clear(q: Vector3, r := 1.0) -> bool:
	for o in [Vector3.ZERO, Vector3(r, 0, 0), Vector3(-r, 0, 0), Vector3(0, 0, r), Vector3(0, 0, -r)]: if f.solid(q + o + Vector3.UP * 0.6): return false
	return true
func _build(x: Town) -> void:
	town = x
	node = Node3D.new()
	f.outdoors.add_child(node)
	node.position = town._org
	var t: Dictionary = town.t
	var lay := Library.lying(f.world, t, G.hero.h)
	var b := MB.new()
	var r := RandomNumberGenerator.new()
	r.seed = hash([t.id, "papers"])
	_board(b, r)
	if not lay.stone.is_empty(): _stones(b, r, lay.stone)
	_doors(b, r, lay.door + lay.odd)
	_walls(r, lay.wall)
	if t.type == 2 and not lay.milestone.is_empty(): _milestone(b, lay.milestone[0])
	if not lay.gate.is_empty() and not town.gates.is_empty() and town.ramparts:
		var g: Vector3 = town.gates[r.randi() % town.gates.size()]
		var out: Vector3 = (g - town._org).slide(Vector3.UP).normalized()
		var p: Vector3 = f.at(f.flat(g + out * 2.6 + out.cross(Vector3.UP) * 5.4))
		_plate(p + Vector3.UP * 1.7, atan2(out.x, out.z), Library.all()[lay.gate[0]].pages[0].text, Vector2(1.9, 0.62))
		list.append({"pos": p, "r": 2.4, "label": "Read what is on the gate", "do": read.bind(lay.gate[0])})
	node.add_child(b.node())

func _board(b: MB, r: RandomNumberGenerator) -> void:
	var p := Vector3.INF
	var yaw := 0.0
	for i in 40: # near the middle, not in anybody's way
		var a := r.randf() * TAU
		var q: Vector3 = f.at(f.flat(town._org + Vector3(cos(a), 0, sin(a)) * (9.0 + i * 0.6)))
		if _clear(q, 1.7):
			p = q
			yaw = atan2(town._org.x - q.x, town._org.z - q.z)
			break
	if p == Vector3.INF: return
	var o: Vector3 = p - town._org
	var t := Basis(Vector3.UP, yaw)
	for s in [-1, 1]: b.cyl(o + t * Vector3(s * 0.92, 0, 0), 0.06, 0.05, 2.25, Dressing.WOOD, 6)
	b.box(o + Vector3.UP * 1.45, Vector3(1.84, 1.1, 0.07), Dressing.WOOD.lightened(0.10), Vector3(0, yaw, 0))
	b.box(o + Vector3.UP * 2.22, Vector3(2.2, 0.07, 0.44), Dressing.WOOD.darkened(0.25), Vector3(0, yaw, 0))
	for i in 6: # paper, at every angle but straight
		var q: Vector3 = o + Vector3.UP * (1.20 + 0.46 * (i % 2)) + t * Vector3(-0.62 + (i / 2) * 0.60 + r.randf_range(-0.06, 0.06), 0, 0.045 + i * 0.002)
		b.box(q, Vector3(r.randf_range(0.30, 0.42), r.randf_range(0.34, 0.44), 0.006), Color(0.92, 0.87, 0.74).darkened(r.randf() * 0.16), Vector3(0, yaw, r.randf_range(-0.13, 0.13)))
		for k in 3: b.box(q + Vector3.UP * (0.08 - k * 0.07) + t * Vector3(0, 0, 0.005), Vector3(0.20, 0.014, 0.004), Color(0.35, 0.30, 0.25), Vector3(0, yaw, 0))

	list.append({"pos": f.at(f.flat(p + t * Vector3(0, 0, 0.9))), "r": 2.4, "label": "", "do": board, "board": true})

func label() -> String: # what the board has for you today
	var mail := Library.post(f.world, G.hero.h).size()
	return "Read what is pinned up" if mail == 0 else "There is a letter here for you" if mail == 1 else "There are %d letters here for you" % mail

func _stones(b: MB, r: RandomNumberGenerator, ids: Array) -> void: # outside the gate, off the road, under a tree if there is one
	var t: Dictionary = town.t
	var rad := World.radius(t)
	for i in 60:
		var a := r.randf() * TAU
		var c: Vector2 = t.pos + Vector2.from_angle(a) * (rad + 11.0 + r.randf() * 22.0)
		if f.world.land.has_road(c.x, c.y, 3) or not f.world.land.river_at(c, 6.0).is_empty(): continue
		var mid: Vector3 = f.at(c)
		if not _clear(mid, 3.5) or not _clear(mid, 1.6) or town.paved(c) or town.paved(c + Vector2(5, 0)) or town.paved(c - Vector2(5, 0)): continue
		if absf(f.at(c + Vector2(5, 0)).y - f.at(c - Vector2(5, 0)).y) > 2.4: continue
		var yaw := r.randf() * TAU
		var bs := Basis(Vector3.UP, yaw)
		for k in ids.size() + 5:
			var q: Vector3 = f.at(f.flat(mid + bs * Vector3((k % 4 - 1.5) * 2.1 + r.randf_range(-0.25, 0.25), 0, (k / 4 - 1.0) * 2.7 + r.randf_range(-0.2, 0.2))))
			var o: Vector3 = q - town._org
			var col := Color("#8f8d86").darkened(r.randf() * 0.25)
			var turn := yaw + r.randf_range(-0.12, 0.12)
			var tall := r.randf_range(0.75, 1.15)
			b.box(o + Vector3.UP * tall * 0.42, Vector3(0.62, tall, 0.15), col, Vector3(r.randf_range(-0.09, 0.05), turn, r.randf_range(-0.08, 0.08)))
			if k % 3 != 0: b.box(o + Vector3.UP * tall * 0.95, Vector3(0.70, 0.09, 0.2), col.darkened(0.1), Vector3(0, turn, 0))
			b.box(o + Basis(Vector3.UP, turn) * Vector3(0, 0.02, 0.95), Vector3(0.72, 0.13, 1.5), Color("#6b6a44").darkened(r.randf() * 0.2), Vector3(0, turn, 0))
			if k >= ids.size(): continue
			if ids[k] == "stone_nobody": for z in 5: b.ball(o + Basis(Vector3.UP, turn) * Vector3(-0.2 + z * 0.1, 0.14, 0.34), 0.05, [Color("#e6d95a"), Color("#f2f0e6"), Color("#c878a0")][z % 3], 1.0, 5)
			list.append({"pos": f.at(f.flat(q + Basis(Vector3.UP, turn) * Vector3(0, 0, 0.8))), "r": 1.5, "label": "Read the stone", "do": read.bind(ids[k])})
		return

func _plate(p: Vector3, yaw: float, words: String, big: Vector2, bare := false) -> void: # a board or some chalk, with the words really on it
	if not bare:
		var b := MB.new()
		b.box(Vector3.ZERO, Vector3(big.x, big.y, 0.05), Dressing.WOOD.lightened(0.24)).box(Vector3(0, big.y * 0.5, 0), Vector3(big.x + 0.08, 0.05, 0.08), Dressing.WOOD.darkened(0.2))
		var m := b.node()
		m.position = p - town._org
		m.rotation.y = yaw
		node.add_child(m)
	var l := Label3D.new()
	l.text = words
	l.font = Reader.face("wick" if bare else "paint")
	l.font_size = 40
	l.width = big.x * 0.9 / 0.0036
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.pixel_size = 0.0036
	l.outline_size = 0
	l.modulate = Color(0.94, 0.93, 0.89, 0.85) if bare else Color("#2a1c12")
	l.double_sided = false
	l.position = p - town._org + Vector3(sin(yaw), 0, cos(yaw)) * (0.02 if bare else 0.04)
	l.rotation = Vector3(0, yaw, -0.04 if bare else 0.0)
	l.visibility_range_end = 24.0
	node.add_child(l)

func _front(i: int) -> Dictionary: # the middle of the front wall of a house, and which way it looks
	var h: Array = town.houses[i]
	var bs := Basis(Vector3.UP, h[2])
	return {"p": town._org + h[0] + bs * Vector3(0, 0, h[1].z * 0.5), "yaw": h[2], "wide": h[1].x, "bs": bs}
func _doors(_b: MB, r: RandomNumberGenerator, ids: Array) -> void:
	if town.houses.is_empty(): return
	for id in ids:
		for try_ in 12:
			var q := _front(r.randi() % town.houses.size())
			var out: Vector3 = q.bs * Vector3(0, 0, 1)
			var p: Vector3 = q.p + q.bs * Vector3(minf(1.5, q.wide * 0.32), 0, 0.05)
			var stand: Vector3 = f.at(f.flat(p + out * 1.0))
			if f.solid(stand + Vector3.UP * 0.6) or list.any(func(l): return l.pos.distance_to(stand) < 4.0): continue
			var x: Dictionary = Library.all()[id]
			p.y = stand.y + 1.55
			_plate(p, q.yaw, x.pages[0].text if x.kind == "sign" else "The undersigned", Vector2(1.15, 0.5) if x.kind == "sign" else Vector2(0.4, 0.3))
			list.append({"pos": stand, "r": 1.9, "label": "Read what is on the door" if x.kind == "sign" else "Take down a paper that is nailed here", "do": read.bind(id)})
			break
func _walls(r: RandomNumberGenerator, ids: Array) -> void:
	if town.houses.is_empty(): return
	for id in ids:
		var many := clampi(1 + int((f.world.s.hour / 24.0 - 119.0) / 24.0), 1, 6) if id == "wall_night" else 1 # there are more of them every season
		for n in many: for try_ in 12:
			var q := _front(r.randi() % town.houses.size())
			var out: Vector3 = q.bs * Vector3(0, 0, 1)
			var p: Vector3 = q.p + q.bs * Vector3(-minf(1.6, q.wide * 0.34), 0, 0.03)
			var stand: Vector3 = f.at(f.flat(p + out * 0.9))
			if f.solid(stand + Vector3.UP * 0.6) or list.any(func(l): return l.pos.distance_to(stand) < 3.0): continue
			p.y = stand.y + (0.95 if Library.all()[id].hand == "wick" else 1.5)
			_plate(p, q.yaw, Library.all()[id].pages[0].text, Vector2(1.3, 0.4), true)
			list.append({"pos": stand, "r": 1.7, "label": "Read what is on the wall", "do": read.bind(id)})
			break
func _milestone(b: MB, id: String) -> void:
	var g: Vector3 = town.gates[0]
	var out: Vector3 = (g - town._org).slide(Vector3.UP).normalized()
	for s in [6.0, -6.0, 8.0, -8.0]:
		var p: Vector3 = f.at(f.flat(g + out * 9.0 + out.cross(Vector3.UP) * s))
		if not _clear(p): continue
		var o: Vector3 = p - town._org
		b.box(o + Vector3.UP * 0.42, Vector3(0.46, 0.95, 0.30), Color("#cfcabc"), Vector3(0, atan2(out.x, out.z), 0)).ball(o + Vector3.UP * 0.90, 0.23, Color("#cfcabc"), 0.7, 8)
		list.append({"pos": p, "r": 2.2, "label": "Read the milestone", "do": read.bind(id)})
		return
