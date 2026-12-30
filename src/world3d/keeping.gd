class_name Keeping extends RefCounted
## What a place keeps of you, where you can see it: a mug on the counter, a box by the last stone, four spades. And in every town there is a low fire with a bench by it,
## where anybody may sit up. What is kept, and why, is in Marks. Nobody ever tells you.
var f: Node3D
var town: Town
var node: Node3D
var fire := Vector3.INF     # the open hearth, from town._org
var shelf := Vector3.INF    # whatever they are keeping, the same
var _t := 0.0
var _down := {}             # where you last got off a horse: {pos, h}
var _up := false
var _came := {"sid": -1, "h": -99.0}

func _init(field: Node3D) -> void: f = field

func tick(dt: float) -> void:
	if _up and not f.player.mounted: _down = {"pos": f.flat(f.player.position), "h": f.world.s.hour}
	_up = f.player.mounted
	_t -= dt
	if _t > 0.0: return
	_t = 0.9
	var here: Vector2 = f.flat(f.player.position)
	var near: Town = null
	if f.dungeon == null and f.live == null: for id in f.towns:
		var x: Town = f.towns[id]
		if is_instance_valid(x) and x.t.battle < 0 and x.t.pos.distance_to(here) < World.radius(x.t) + 70.0: near = x
	if near != town or town and not is_instance_valid(node):
		clear()
		if near: _build(near)
func clear() -> void:
	if is_instance_valid(node): node.queue_free()
	node = null
	town = null
	fire = Vector3.INF
	shelf = Vector3.INF

## You have come in at the gate.
func came(t: Dictionary) -> String:
	var w: World = f.world
	_came = {"sid": t.id, "h": w.s.hour}
	if not f.player.mounted and not _down.is_empty() and w.s.hour - _down.h < 1.0:
		var gap: float = _down.pos.distance_to(t.pos) - World.radius(t)
		if gap > 6.0 and gap < 90.0: Marks.again(w, "foot", t.id, _down.pos)
	return Marks.arrive(w, t.id)
func read(t: Dictionary) -> void: # the board, before anything else
	if _came.sid == t.id and f.world.s.hour - _came.h < 0.5: Marks.again(f.world, "read", t.id)

func _build(x: Town) -> void:
	town = x
	var w: World = f.world
	var t: Dictionary = town.t
	node = Node3D.new()
	f.outdoors.add_child(node)
	node.position = town._org
	var b := MB.new()
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.s.seed, t.id, "open hearth"])
	for i in 60: # by the middle, and out of the way of the board
		var a := r.randf() * TAU
		var q: Vector3 = f.at(f.flat(town._org + Vector3(cos(a), 0, sin(a)) * (10.0 + i * 0.7)))
		if not f.papers._clear(q, 2.4) or f.papers.town == town and f.papers.list.any(func(o): return o.has("board") and o.pos.distance_to(q) < 5.0): continue
		fire = q - town._org
		break
	if fire != Vector3.INF:
		for k in 9: b.ball(fire + Vector3(cos(k * TAU / 9.0), 0.08, sin(k * TAU / 9.0)) * 0.62, 0.17, Color("#6d675e"), 0.0, 5)
		for k in 3: b.cyl(fire + Vector3(0, 0.05, 0), 0.06, 0.05, 0.4, Dressing.WOOD.darkened(0.35), 5, Vector3(0.9, k * 2.1, 0))
		var to := atan2(-fire.x, -fire.z)
		var side := Basis(Vector3.UP, to)
		Occasion._bench(b, fire + side * Vector3(0, 0, -1.5), to, 1.9)
		Dressing.crate(b, fire + side * Vector3(1.5, 0, -1.3), to, 0.4, Color(0.45, 0.32, 0.2))
		if Marks.habit(w, "watch", t.id).get("stage", "") != "": b.box(fire + side * Vector3(-0.5, 0.52, -1.5), Vector3(0.6, 0.08, 0.36), Color("#7a4a4a"), Vector3(0, to, 0)) # a blanket, folded
		f.ambience.flame(node, fire + Vector3.UP * 0.05, 0.5)
		var o := OmniLight3D.new()
		o.position = fire + Vector3.UP * 0.8
		o.light_color = Color(1.0, 0.66, 0.36)
		o.omni_range = 7.0
		o.light_energy = 1.1
		o.distance_fade_enabled = true
		o.distance_fade_begin = 40.0
		node.add_child(o)
	var inn: Array = town.services.filter(func(s): return s.kind == "tavern" and s.has("room"))
	if not inn.is_empty(): _inn(b, inn[0], t)
	var foot := Marks.habit(w, "foot", t.id)
	if foot.get("stage", "") != "" and foot.has("pos"):
		var q: Vector3 = f.at(foot.pos) - town._org
		Dressing.crate(b, q, 0.4, 0.55, Color(0.5, 0.37, 0.24))
		b.ball(q + Vector3(0.8, 0.2, 0.2), 0.36, Color("#8f8c84"), 0.7, 7)
	node.add_child(b.node())

func _inn(b: MB, s: Dictionary, t: Dictionary) -> void:
	var w: World = f.world
	var room: Dictionary = {}
	for q in town.rooms: if q.id == s.room: room = q
	if room.is_empty(): return
	var rot := -atan2(room.sin, room.cos)
	var bs := Basis(Vector3.UP, rot)
	var o: Vector3 = room.c - town._org
	var spot := func(x: float, y: float, z: float) -> Vector3: return o + bs * Vector3(x, y, z)
	if Marks.habit(w, "bury", t.id).get("stage", "") != "": # by the door, clean
		for i in 4:
			var p: Vector3 = spot.call(room.hx * 0.45 + i * 0.32, 0.0, room.hz + 0.42)
			b.cyl(p + Vector3.UP * 0.34, 0.025, 0.025, 1.0, Dressing.WOOD, 5, Vector3(-0.12, rot, 0))
			b.box(p + Vector3.UP * 0.2, Vector3(0.2, 0.34, 0.03), Color("#8d9196"), Vector3(-0.12, rot, 0))
	var peg := Marks.peg(w, t.id)
	if peg.is_empty(): return
	var top: Vector3 = spot.call(0.95, 1.17, -room.hz * 0.35 + 0.12) # the end of the counter
	var wall: Vector3 = spot.call(room.hx - 0.34, 1.65, room.hz * 0.12)
	var out := Vector3(0, rot - PI / 2, 0)
	var chair: Vector3 = spot.call(-room.hx + 1.75, 0.05, -1.35)
	shelf = top
	match peg.what:
		"mug": Wares.mug(b, top)
		"bowl": b.cyl(top, 0.07, 0.15, 0.10, Color("#a07850"), 11).ball(top + Vector3(0.13, 0.09, 0.0), 0.035, Color("#4a3626"), 1.0, 5)
		"slate": b.box(top + Vector3.UP * 0.20, Vector3(0.34, 0.40, 0.03), Color("#3a3f45"), Vector3(-0.25, rot, 0)).box(top + bs * Vector3(0, 0.30, 0.03), Vector3(0.18, 0.02, 0.01), Color("#d9d9d2"), Vector3(-0.25, rot, 0))
		"candle": for i in 3: Wares.candle(b, top + bs * Vector3(i * 0.09, 0, 0))
		"boots":
			shelf = spot.call(1.6, 0.05, -room.hz * 0.35 + 0.75)
			for s2 in [-1, 1]: b.cyl(shelf + bs * Vector3(s2 * 0.11, 0.0, 0), 0.075, 0.09, 0.34, Color("#4a3322"), 8).box(shelf + bs * Vector3(s2 * 0.11, 0.05, 0.10), Vector3(0.13, 0.10, 0.28), Color("#4a3322"), Vector3(0, rot, 0))
		"peg", "key", "spoon":
			shelf = wall
			for i in 6: # a coat on every one of them but the last
				var p: Vector3 = spot.call(room.hx - 0.31, 1.75, room.hz * 0.12 - i * 0.3)
				b.box(p, Vector3(0.05, 0.05, 0.12), Dressing.WOOD, out)
				if i > 0 and peg.what == "peg": b.box(p + bs * Vector3(-0.08, -0.45, 0), Vector3(0.24, 0.85, 0.12), [Color("#5a4a3a"), Color("#4a5a66"), Color("#6a4a4a"), Color("#4e5a44"), Color("#6a6250")][i - 1], out)
			if peg.what == "key": b.box(wall + bs * Vector3(-0.05, -0.08, 0), Vector3(0.05, 0.16, 0.02), Color("#b99b52"), out).box(wall + bs * Vector3(-0.05, 0.03, 0), Vector3(0.08, 0.05, 0.03), Color("#a83a34"), out)
			if peg.what == "spoon": b.box(wall + bs * Vector3(-0.05, -0.22, 0), Vector3(0.05, 0.52, 0.03), Color("#c9a878"), out).ball(wall + bs * Vector3(-0.05, -0.50, 0), 0.10, Color("#c9a878"), 1.0, 7)
		"cushion", "blanket":
			shelf = chair + Vector3.UP * 0.5
			for k in 4: b.cyl(chair + bs * Vector3(0.18 * (1 if k % 2 else -1), 0, 0.18 * (1 if k > 1 else -1)), 0.03, 0.03, 0.44, Dressing.WOOD, 5)
			b.box(chair + Vector3.UP * 0.46, Vector3(0.46, 0.05, 0.46), Dressing.WOOD, Vector3(0, rot, 0)).box(chair + bs * Vector3(0, 0.80, -0.21), Vector3(0.46, 0.62, 0.05), Dressing.WOOD, Vector3(0, rot, 0))
			if peg.what == "cushion": b.box(chair + Vector3.UP * 0.53, Vector3(0.40, 0.11, 0.40), Color("#8c3f46"), Vector3(0, rot, 0)).box(chair + bs * Vector3(0, 0.59, 0.02), Vector3(0.20, 0.012, 0.12), Color("#7a5a38"), Vector3(0, rot, 0))
			else: b.box(chair + bs * Vector3(0, 0.96, -0.21), Vector3(0.52, 0.42, 0.12), Color("#6a5a3c"), Vector3(0, rot, 0))

func spots() -> Array:
	if town == null or not is_instance_valid(town) or f.talk.on() or f.player.mounted: return []
	var w: World = f.world
	var out := []
	var t: Dictionary = town.t
	if shelf != Vector3.INF and (shelf + town._org).distance_squared_to(f.player.position) < 11.5:
		out.append({"pos": shelf + town._org, "r": 3.4, "label": Marks.book().pegs[Marks.peg(w, t.id).what].label, "do": func(): f.talk.aside(Marks.look(w, t.id))})
	if fire != Vector3.INF and (fire + town._org).distance_squared_to(f.player.position) < 14.0 and Keepsakes.night(w) and not World.daylight(w.s.hour) and not w.at_war(t.owner, G.nation()):
		out.append({"pos": fire + town._org, "r": 4.0, "label": "Sit up by the fire", "do": Keepsakes.by_a_hearth.bind(t)})
	return out
