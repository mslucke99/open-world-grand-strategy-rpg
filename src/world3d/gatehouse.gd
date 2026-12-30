class_name Gatehouse extends RefCounted
## What the eight days look like: the word on the inside of the gate, a ram that is much too nice, the ditch on Nobody's Night, two doors with eleven paces between them, and the
## dust on the last morning. The rules are in EightDays and the words are in content/scenes/eight_*. Occasion puts up the people.
const STONE := Color("#8b8578")
const PLANK := Color("#5f4630")
const OWNER := -5088
var f: Node3D
var _o: Occasion
var _door: Node3D            # the inner one, that has the bar on it
var _outer: Node3D
var _flock := false

func _init(field: Node3D) -> void: f = field

func facing(q: Dictionary, o: Vector2, was: float) -> float: # which way such a scene looks. Its far side is the gate, or the road, or whoever is outside
	var t := EightDays.wall(f.world)
	if t.is_empty() or q.id in ["eight_camp", "eight_sixth", "eight_light", "eight_face", "eight_asks"]: return was
	var g := People.gate_at(t, EightDays.south(t))
	var way: Vector2 = o - t.pos
	match q.id:
		"eight_date", "eight_door": way = g - o
		"eight_passage", "cellar": way = t.pos - o
		"eight_dust": way = EightDays.far_gate(f.world, t) - t.pos
	return -PI / 2.0 - way.angle()

func prop(o: Occasion, b: MB, x: Array, p: Vector3, y: float) -> void:
	_o = o
	match x[0]:
		"ram": _ram(b, p, y)
		"ditch": _ditch(b)
		"walk": _walk(b)
		"passage": _passage(b, x.size() > 3 and x[3] > 0)

func dress(o: Occasion) -> void: # after the props and the people
	_o = o
	if o.day.id == "eight_date": _word(o)
	if o.day.id == "eight_dust": _dust(o)

# ---------------------------------------------------------------- what is built
func _bx(b: MB, x: float, z: float, h: float, size: Vector3, col: Color, rot := Vector3.ZERO) -> void:
	b.box(_o._p(x, z) + Vector3.UP * h, size, col, rot + Vector3(0, _o.yaw, 0))
func _st(b: MB, x: float, z: float, h: float, size: Vector3, col: Color) -> void: _bx(b.surface(RegionalArt.material(RegionalArt.Surface.STONE), 1.6), x, z, h, size, col) # masonry
func _block(x: float, z: float, hx: float, hz: float) -> void:
	var p := _o._p(x, z)
	f.add_obstacle([p.x, p.z, hx, hz, cos(_o.yaw), -sin(_o.yaw), 4.0, OWNER])

func _word(o: Occasion) -> void: # two leaves of a gate, and one wet word
	var b := MB.new()
	for s in [-1, 1]:
		_bx(b, s * 1.55, -4.3, 1.75, Vector3(3.0, 3.5, 0.16), PLANK)
		for k in 5: _bx(b, s * 1.55 + (k - 2) * 0.6, -4.2, 1.75, Vector3(0.03, 3.4, 0.03), PLANK.darkened(0.45))
		for h in [0.7, 2.7]: _bx(b, s * 1.55, -4.19, h, Vector3(2.9, 0.16, 0.05), Color("#3a3733"))
		_st(b, s * 3.6, -4.4, 2.0, Vector3(1.1, 4.0, 1.0), STONE)
	_st(b, 0, -4.4, 4.2, Vector3(8.3, 0.7, 1.0), STONE.darkened(0.06))
	_bx(b, 0.9, -2.7, 0.22, Vector3(0.8, 0.44, 0.6), Color("#7a5c3c")) # what he is standing on
	b.cyl(o._p(1.7, -2.9), 0.14, 0.17, 0.3, Color("#4d4a45"), 8)
	b.cyl(o._p(1.7, -2.9) + Vector3.UP * 0.27, 0.15, 0.15, 0.03, Color("#efe9d8"), 8)
	o.node.add_child(b.node())
	_letters(o, EightDays.date_words(f.world), Vector2(0, -4.06), 2.05)
	if o.folk.get("perrin") and is_instance_valid(o.folk.perrin):
		o.folk.perrin.position = o._p(0.9, -2.7) + Vector3.UP * 0.44
		o.folk.perrin.post = o.folk.perrin.position
func _letters(o: Occasion, text: String, at: Vector2, h: float) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 150
	l.pixel_size = 0.0052
	l.outline_size = 0
	l.modulate = Color("#ece5d2")
	l.shaded = true
	l.double_sided = false
	l.position = o._p(at.x, at.y) + Vector3.UP * h
	l.rotation = Vector3(0, o.yaw, deg_to_rad(-1.6))
	o.node.add_child(l)

func _ram(b: MB, p: Vector3, y: float) -> void:
	var t := Basis(Vector3.UP, y)
	for x in [-1.9, 1.9]: for z in [-0.95, 0.95]:
		Dressing.wheel(b, p + t * Vector3(z * 1.15, 0.5, x), y, 0.5)
		b.cyl(p + t * Vector3(z, 0.5, x), 0.08, 0.07, 1.75, PLANK, 6)
	for z in [-0.95, 0.95]: b.box(p + t * Vector3(z, 0.55, 0), Vector3(0.16, 0.16, 5.0), PLANK, Vector3(0, y, 0))
	for s in [-1, 1]: b.box(p + t * Vector3(s * 0.62, 2.45, 0), Vector3(1.55, 0.09, 5.2), Color("#8d7152") if s < 0 else Color("#7d6448"), Vector3(0, y, 0) + Vector3(0, 0, -s * 0.62)) # hides
	b.cyl(p + t * Vector3(0, 1.25, 2.9), 0.27, 0.27, 5.8, Color("#a8855a"), 12, Vector3(-PI / 2.0, y, 0)) # and it has been sanded
	for z in [-2.2, -0.7, 0.8, 2.2]: b.cyl(p + t * Vector3(0, 1.25, z + 0.06), 0.30, 0.30, 0.1, Color("#c49a66"), 12, Vector3(-PI / 2.0, y, 0)) # a bead
	b.cyl(p + t * Vector3(0, 1.25, -2.8), 0.33, 0.22, 0.5, Color("#4a4d52"), 12, Vector3(-PI / 2.0, y, 0))
	for z in [-1.9, 1.9]: for s in [-0.28, 0.28]: b.box(p + t * Vector3(s, 1.85, z), Vector3(0.03, 1.2, 0.03), Color("#b9ab8c"), Vector3(0, y, 0))

func _ditch(b: MB) -> void:
	for i in 9:
		var x := (i - 4) * 1.35
		_bx(b, x, sin(i * 1.9) * 0.1, 0.03, Vector3(1.42, 0.05, 1.15), Color("#2c261e"))
		for s in [-1, 1]: _bx(b, x + 0.2 * s, s * 0.86 + sin(i * 1.9) * 0.1, 0.10, Vector3(1.5, 0.26, 0.55), Color("#6a5a41").lerp(Color("#5d6641"), 0.25 * (i % 3)), Vector3(0.18 * s, 0, 0.05 * (i % 3 - 1)))
	for s in [-1, 1]:
		b.ball(_o._p(-0.45 + 0.35 * s, 0.86 * s) + Vector3.UP * 0.30, 0.17, Color("#b98d55"), 0.62, 8)
	_bx(b, 0.55, -0.82, 0.27, Vector3(0.62, 0.10, 0.42), Color("#7f4038"))
	_bx(b, 0.55, -0.82, 0.325, Vector3(0.62, 0.02, 0.08), Color("#d8cdb4"))

func _walk(b: MB) -> void: # a piece of the east wall, with the tops of it low enough to look over
	_st(b, 0, -2.5, 0.55, Vector3(13.0, 1.1, 0.7), STONE)
	for i in 9: _st(b, (i - 4) * 1.55, -2.55, 1.32, Vector3(0.72, 0.46, 0.6), STONE.lightened(0.04 * (i % 2)))
	_block(0, -2.5, 6.5, 0.4)

func _passage(b: MB, inside: bool) -> void: # the inner door, eleven paces of dark, and the outer one
	var z0 := -1.9 if not inside else -4.6 # where the inner door is. Going in, you are standing in between
	var far := -9.6 if not inside else 5.4
	for s in [-1, 1]:
		_st(b, s * 2.75, z0, 1.9, Vector3(3.2, 3.8, 0.7), STONE)
		_block(s * 2.75, z0, 1.6, 0.35)
		_st(b, s * 1.65, (z0 + far) * 0.5, 1.6, Vector3(0.55, 3.2, absf(far - z0)), STONE.darkened(0.12))
		if not inside: _block(s * 1.65, (z0 + far) * 0.5, 0.27, absf(far - z0) * 0.5)
		_st(b, s * 2.75, far, 1.9, Vector3(3.2, 3.8, 0.7), STONE)
	for z in [z0, far]: _st(b, 0, z, 3.35, Vector3(2.5, 0.9, 0.7), STONE.darkened(0.06))
	if not inside: _bx(b, 0, (z0 + far) * 0.5, 3.15, Vector3(3.4, 0.2, absf(far - z0)), PLANK.darkened(0.3))
	_bx(b, 1.65, z0 + 0.38, 2.7, Vector3(0.5, 0.18, 0.06), Color("#1d1a16")) # the slit
	_door = _leaf(-1.12, z0, true)
	_outer = _leaf(-1.12, far, false)
	if inside:
		_outer.rotation.y += 1.9 # they have left it open
		_o.light(_o._p(0, 2.0) + Vector3.UP * 2.0, 6.5, 0.7)
	else: _block(0, z0, 1.2, 0.2)
func _leaf(x: float, z: float, bar: bool) -> Node3D: # hung on its left
	var b := MB.new()
	b.box(Vector3(1.12, 1.45, 0), Vector3(2.2, 2.9, 0.14), PLANK)
	for k in 4: b.box(Vector3(0.35 + k * 0.52, 1.45, 0.075), Vector3(0.03, 2.8, 0.02), PLANK.darkened(0.45))
	for h in [0.5, 2.4]: b.box(Vector3(0.75, h, 0.085), Vector3(1.4, 0.12, 0.03), Color("#3a3733"))
	if bar:
		b.box(Vector3(1.12, 1.35, 0.2), Vector3(2.5, 0.17, 0.14), Color("#7d5f3d"))
		b.box(Vector3(1.12, 1.35, 0.275), Vector3(0.24, 0.12, 0.01), Color("#a88557")) # where it has been rubbed
	var n := Node3D.new()
	n.add_child(b.node())
	_o.node.add_child(n)
	n.position = _o._p(x, z)
	n.rotation.y = _o.yaw
	return n

func _dust(o: Occasion) -> void: # it might be anything
	var army: bool = EightDays.army_near(f.world)
	for i in 5 if army else 2:
		var p: Vector3 = o._p((i - 2) * 9.0, -95.0 - i * 6.0)
		var s: GPUParticles3D = f.ambience.smoke(o.node, p, 3.6 if army else 1.7, 0.0)
		if s: s.visibility_range_end = 0.0
	if army or _flock: return
	_flock = true
	for i in 26: f.critters.add("sheep", o.here + Vector2((i % 9 - 4) * 2.3 + (i / 9) * 0.8, -33.0 - (i / 9) * 2.6).rotated(-o.yaw), OWNER, i % 3)

func clear() -> void: # called when whatever was up is taken down
	if _o == null: return
	f.clear_obstacles(OWNER)
	if _flock: f.critters.drop(OWNER)
	_flock = false
	_o = null
	_door = null
	_outer = null

# ---------------------------------------------------------------- what happens in it
func acts() -> Dictionary: # besides what the file says that these do
	return {"ram": _thud, "eleven": _eleven, "noise": _spoons, "out": _out, "stones": _stones, "home": _home, "sits": _sits, "south": _to_gate, "look": _to_gate, "north": _to_gate, "told": func(): pass, "with": _to_road}

func _after(sec: float, fn: Callable) -> void:
	var o := _o
	f.get_tree().create_timer(sec / (6.0 if Talk.hasty else 1.0)).timeout.connect(func(): if is_instance_valid(f) and _o == o and _o != null: fn.call())
func _far(what: String, from: Vector3, loud := 0.8) -> void: f.soundscape.call_out(what, from, loud, 500.0)
func _thud() -> void:
	var t := EightDays.wall(f.world)
	var g := People.gate_at(t, (EightDays.south(t) + 2) % 4)
	for i in 5: _after(0.3 + i * 2.1, func(): _far("ram", f.at(g, 2.0), 1.0))
func _to_gate() -> void:
	G.ui.marker = EightDays.spot(f.world, "eight_gate").pos
	G.say("The south gate is on the other side of the town. You have until about four.", Color.WHEAT)
func _to_road() -> void:
	G.ui.marker = EightDays.spot(f.world, "eight_road").pos
func _eleven() -> void: # you cannot see it, and nobody is going to show you
	if f.soundscape: f.soundscape.hush = 0.15
	for i in 9: _after(0.8 + i * 0.85, func(): _far(["stone", "ram", "stone"][i % 3], _o._p(0, -6.0), 0.55))
	_after(11.0, func(): f.soundscape.hush = 1.0)
func _spoons() -> void: for i in 14: _after(0.1 + randf() * 1.6, func(): _far("spoon", _o._p(randf_range(-1, 1), -5.0), 0.5))
func _stones() -> void:
	for i in 7: _after(0.2 + i * 0.5, func(): _far("stone", _o._p(randf_range(-1, 1), -2.0), 0.9))

func _out() -> void: # the inner door is opened, and there they are
	if not is_instance_valid(_door): return
	var taken: bool = EightDays.rec(f.world).get("door", "") == "taken"
	var tw := f.create_tween()
	tw.tween_property(_door, "rotation:y", _door.rotation.y - 1.75, 1.1).set_trans(Tween.TRANS_SINE)
	f.clear_obstacles(OWNER)
	for i in 10:
		var a: Actor = _o._some({"at": [-0.55 if i % 2 else 0.55, -3.0 - (i / 2) * 1.05], "face": [0, 4], "hands": "up" if taken else "", "look": {"age": [22, 41, 19, 33, 27, 52, 24, 30, 45, 21][i], "cut": ["short", "beard", "short", "bald", "short"][i % 5], "skin": i % 4, "hair": i % 4, "dress": "eight"}})
		if a == null: continue
		_o.rest.append(a)
		if i == 0:
			Cast.dress(a, People.file("tam").look)
			a.title = "Tam Vane" if People.happened(f.world, "met_brothers") or Tale.did(f.world, "ditch") else ""
			_o.folk["tam"] = a
			f.talk.who["tam"] = a
		if taken: # out, in twos, and along the wall
			_after(1.6 + (i / 2) * 1.0, func(): if is_instance_valid(a): a.post = _o._p((-1.0 if i % 2 else 0.0) - 3.6 - (4 - i / 2) * 0.9 if i > 1 else -1.9 + i * 0.9, 1.6 + (0.9 if i % 2 else 0.0) if i > 1 else 0.2))
		else: _after(7.5 + (4 - i / 2) * 0.7, func(): if is_instance_valid(a): a.post = _o._p(-0.4 if i % 2 else 0.4, -30.0))

func _home() -> void: # out again, and down the road, where somebody is standing with a lantern
	var os: Actor = _o._some({"at": [0.4, 15.0], "face": [0, 0], "hands": "hold", "look": People.file("osric").look}, "osric")
	if os:
		_o._carry(os)
		_o.folk["osric"] = os
		f.talk.who["osric"] = os
	var i := 0
	for a in _o.rest + [_o.folk.get("sergeant"), _o.folk.get("tam")]:
		if a == null or not is_instance_valid(a) or a == os: continue
		var k := i
		_after(0.3 + k * 0.35, func(): if is_instance_valid(a): a.post = _o._p((k % 3 - 1) * 1.0, 17.0 + (k / 3) * 1.1))
		i += 1
func _sits() -> void:
	var a: Variant = _o.folk.get("osric")
	if a == null or not is_instance_valid(a): return
	a.post = _o._p(1.5, -0.5)
	a.hands = "sit"

# ---------------------------------------------------------------- and being there for it
func woken(hours: float) -> float: # nobody sleeps through this
	var w: World = f.world
	var q := EightDays.rec(w)
	if q.get("stage", "") != "ring" or q.has("door") or hours < 1.5: return hours
	var at_ := EightDays.door_hour(w) - 1.35
	if w.s.hour >= at_ or w.s.hour + hours <= at_: return hours
	var t := EightDays.wall(w)
	var d: float = f.flat(f.player.position).distance_to(t.pos)
	if not (EightDays.may(w, "wall_ok") and d < World.radius(t) + 12.0 or q.get("with", false) and d < World.radius(t) + 260.0): return hours
	G.say("Somebody is shaking you. It is not light yet. \"There's something at the south gate,\" says Colm. \"I don't like to say what.\"" if not q.get("with", false) else "Somebody is shaking you. It is Tam. He has blacked his face, and missed an ear. \"It's time,\" he says. \"Walk on the grass.\"", Color.WHEAT)
	G.ui.marker = EightDays.spot(w, "eight_road" if q.get("with", false) else "eight_gate").pos
	return at_ - w.s.hour
