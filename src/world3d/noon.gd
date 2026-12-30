class_name Noon extends RefCounted
## Eight bells at noon, on the first day of spring. Two Marshals, a table, two pens and you; and for ten seconds, between the seventh stroke and the eighth, every boon
## in the country goes out. Somebody has to stand between them with the pens. Then the peace breaks, and how is yours.
var f: Node3D
var node: Node3D
var here: Callable           # the fairground's own measure: how far out from the gate, how far to the side
var folk := {}
var lamps: Array = []
var dancer: Node3D
var dark := false            # nothing that comes from the land works
var _t := 0.0
const TABLE := Vector2(42, -6)

func _init(field: Node3D) -> void: f = field

func build(root: Node3D, o: Vector3, at_: Callable, out: Vector2) -> void: # a carpet, a table, two chairs, eight lamps, and a wire with somebody on it
	here = at_
	node = root
	var w: World = f.world
	var q := Fair.rec(w)
	var rot := atan2(-out.x, -out.y)
	var put := func(p: Vector2, h: float) -> Vector3: return f.at(at_.call(p.x, p.y)) - o + Vector3.UP * h
	var b := MB.new()
	var c: Vector3 = put.call(TABLE, 0.0)
	b.box(c + Vector3.UP * 0.04, Vector3(7.6, 0.16, 4.6), Color("#5c4632"), Vector3(0, rot + PI / 2, 0))
	b.box(c + Vector3.UP * 0.13, Vector3(7.0, 0.03, 4.0), Color("#7d3b34"), Vector3(0, rot + PI / 2, 0))
	_table(b, c + Vector3.UP * 0.14, rot + PI / 2)
	for s in [-1, 1]:
		var n := w.nation(q.host if s < 0 else q.foe)
		var p: Vector3 = put.call(TABLE + Vector2(2.6, s * 3.0), 0.0)
		b.cyl(p - Vector3.UP * 0.4, 0.06, 0.045, 5.4, Dressing.WOOD, 6)
		b.box(p + Vector3.UP * 3.7 + Basis(Vector3.UP, rot) * Vector3(0, 0, 0.05), Vector3(1.15, 2.3, 0.05), Color(n.color), Vector3(0, rot, 0))
		b.box(p + Vector3.UP * 3.7 + Basis(Vector3.UP, rot) * Vector3(0, 0, 0.09), Vector3(0.52, 0.52, 0.05), Color(n.color).lightened(0.55), Vector3(0, rot, PI / 4))
	var tub: Vector3 = put.call(Vector2(18.5, 3.9), 0.0) # and a pie, on a barrel, between two brothers
	Dressing.barrel(b, tub, 0.9)
	b.cyl(tub + Vector3.UP * 0.90, 0.17, 0.21, 0.07, Color("#b98a4c"), 10)
	b.cyl(tub + Vector3.UP * 0.965, 0.185, 0.15, 0.035, Color("#d3a35c"), 10)
	b.box(tub + Vector3(0.06, 1.0, 0.0), Vector3(0.10, 0.02, 0.16), Color("#6e3524"), Vector3(0, 0.7, 0))
	for s in [-1, 1]: b.cyl(put.call(Vector2(24, s * 5.2), -0.4), 0.09, 0.07, 5.2, Dressing.WOOD, 6)
	var a: Vector3 = put.call(Vector2(24, -5.2), 4.6)
	var z: Vector3 = put.call(Vector2(24, 5.2), 4.6)
	for i in 6: # the wire
		var x0 := a.lerp(z, i / 6.0) - Vector3.UP * sin(PI * i / 6.0) * 0.16
		var x1 := a.lerp(z, (i + 1) / 6.0) - Vector3.UP * sin(PI * (i + 1) / 6.0) * 0.16
		Models._rod(b, x0, x1, 0.012, 0.012, Color("#3a3028"), 4)
	root.add_child(b.node())
	for i in 8:
		var l := MB.new()
		l.cyl(Vector3.ZERO, 0.07, 0.06, 0.16, Models.BRASS, 7)
		l.ball(Vector3(0, 0.24, 0), 0.055, Color("#ffd27a"), 1.5, 6)
		var n := l.node()
		n.position = put.call(TABLE + Vector2(-2.3, -3.2 + i * 0.92), 0.13)
		var g := OmniLight3D.new()
		g.light_color = Color(1.0, 0.72, 0.36)
		g.light_energy = 0.35
		g.omni_range = 2.4
		g.position.y = 0.4
		n.add_child(g)
		root.add_child(n)
		lamps.append(n)
	_stand("guard_a", TABLE + Vector2(1.7, 4.0), {"coat": w.nation(q.foe).color.darkened(0.35).to_html(), "trim": "#30343a", "hat": "kettle", "cut": "short", "age": 41, "tall": 1.08}, "Bodyguard")
	_stand("guard_b", TABLE + Vector2(1.7, -4.8), {"coat": w.nation(q.host).color.darkened(0.35).to_html(), "trim": "#30343a", "hat": "kettle", "cut": "beard", "age": 39, "tall": 1.06, "skin": 2}, "Bodyguard")
	_stand("fire", Vector2(30.5, 3.4), {"coat": "#8a3a22", "trim": "#d8a03a", "cut": "bald", "age": 36, "skin": 1}, "Fire-eater")
	dancer = Models.person("civ", Color("#b65a6a"), Color("#e8d8b0"), "plain", Models.looks(0, 2, Models.Cut.BRAID))
	Carved.on(dancer, {"age": 23, "trim": Color("#e8d8b0")})
	for s in ["arm_l", "arm_r"]: # arms out, for balance
		var arm: Node3D = dancer.get_node_or_null(s)
		if arm: arm.rotation.z = signf(arm.position.x) * 1.35
	root.add_child(dancer)
	dancer.set_meta("wire", [a, z])

func _table(b: MB, c: Vector3, yaw: float) -> void:
	var t := Basis(Vector3.UP, yaw)
	b.box(c + Vector3.UP * 0.78, Vector3(2.6, 0.07, 1.0), Color("#6b4a30"), Vector3(0, yaw, 0))
	b.box(c + Vector3.UP * 0.82, Vector3(1.5, 0.02, 1.06), Color("#e3d8be"), Vector3(0, yaw, 0))
	for x in [-1.15, 1.15]: for z in [-0.38, 0.38]: b.box(c + t * Vector3(x, 0.38, z), Vector3(0.09, 0.78, 0.09), Color("#5a3d28"), Vector3(0, yaw, 0))
	for x in [-1, 1]:
		b.box(c + t * Vector3(x * 0.55, 0.835, 0.12), Vector3(0.34, 0.012, 0.44), Color("#f1e9d2"), Vector3(0, yaw + x * 0.08, 0))
		b.box(c + t * Vector3(x * 0.55, 0.846, 0.28), Vector3(0.05, 0.012, 0.05), Color("#8a2f2a"), Vector3(0, yaw, 0))

func _stand(role: String, p: Vector2, look: Dictionary, title: String) -> Actor:
	var a: Actor = f.spawn("militia", -1, f.at(here.call(p.x, p.y)))
	Cast.dress(a, look)
	a.calm = true
	a.slot = 1
	a.title = title
	a.post = a.position
	var to: Vector3 = f.at(here.call(TABLE.x, TABLE.y)) if role.begins_with("guard") else f.at(here.call(0, 0))
	a.rotation.y = atan2(a.position.x - to.x, a.position.z - to.z)
	folk[role] = a
	return a

func clear() -> void:
	for k in folk: if is_instance_valid(folk[k]) and not folk[k].dead: f.remove(folk[k])
	folk = {}
	lamps = []
	node = null
	_back()

func tick(dt: float) -> void:
	if node == null or not is_instance_valid(node): return
	if is_instance_valid(dancer): # up and down the wire, one foot and then the other
		var ends: Array = dancer.get_meta("wire")
		_t += dt * (0.0 if dark else 0.10)
		var k := 0.5 + 0.40 * sin(_t * TAU)
		dancer.position = ends[0].lerp(ends[1], k) - Vector3.UP * sin(PI * k) * 0.16
		var way: Vector3 = (ends[1] - ends[0]) * cos(_t * TAU)
		if not dark: dancer.rotation.y = lerp_angle(dancer.rotation.y, atan2(-way.x, -way.z), dt * 2.0)
	var w: World = f.world
	var q := Fair.rec(w)
	if q.stage != "fair" or q.has("noon"): return
	var away: float = f.flat(f.player.position).distance_to(here.call(TABLE.x, TABLE.y))
	if w.s.hour > 11.45 and not q.has("called") and f.talk.quiet():
		q["called"] = true
		f.talk.aside("Somebody by the table is waving at you, and pointing at the sky. It is nearly noon." if away < 90.0 else "It is nearly noon. Two Marshals are waiting for somebody to hold their pens.")
	if w.s.hour >= 11.93 and w.s.hour < 12.0: w.s.hour = minf(w.s.hour, 11.93) # noon waits for you, for as long as you are on your way
	if away < 7.5 and w.s.hour >= 11.4 and f.talk.quiet() and not f.player.mounted or w.s.hour >= 12.0: begin()
	elif w.s.hour >= 11.92:
		q["patience"] = q.get("patience", 0.0) + dt
		if q.patience > 75.0: # somebody else holds the pens. It comes out the same
			q["noon"] = "missed"
			_break("missed")

func begin() -> void:
	var q := Fair.rec(f.world)
	if f.talk.on(): f.talk.stop("cut")
	q["noon"] = "nothing"
	var who := {}
	for id in ["corwin", "garrick", "hob", "rowena"]: if f.cast.body(id): who[id] = f.cast.body(id)
	f.talk.begin("eight_bells", Content.file("scenes/eight_bells"), who, f.at(here.call(TABLE.x, TABLE.y)), {"seven": _seven, "hush": _hush, "less": _less, "eighth": _eighth, "signed": _signed, "broken": _broken, "inside": _inside, "hurt": _hurt},
		func(how: String) -> void: if how != "" and not q.has("broke"): _broken())
	f.talk.point = f.at(here.call(TABLE.x, TABLE.y))

func _toll(late: float) -> void: f.get_tree().create_timer(maxf(late, 0.01)).timeout.connect(func(): if is_instance_valid(f): f.soundscape.call_out("bell", f.player.position + Vector3(0, 6, -14), 1.0, 400.0))
func _seven() -> void: for i in 7: _toll(i * 1.6)
func _hush() -> void: # it goes out of everything, a layer at a time
	dark = true
	f.world.s["hushed"] = true
	G.hero.refresh(f.world)
	f.soundscape.hush = 0.86
	for r in folk: if is_instance_valid(folk[r]): folk[r].hands = {"guard_a": "test", "guard_b": "test", "fire": "both"}.get(r, "")
func _less() -> void:
	f.soundscape.hush = maxf(f.soundscape.hush - 0.125, 0.0)
	for i in 2: if not lamps.is_empty() and f.soundscape.hush < 0.72: _out(lamps.pop_front())
	if is_instance_valid(dancer) and f.soundscape.hush < 0.4 and dancer.has_node("head"): dancer.get_node("head").rotation.x = -0.6
func _out(n: Node3D) -> void:
	if not is_instance_valid(n): return
	for c in n.get_children(): if c is OmniLight3D: c.visible = false
	n.scale = Vector3(1, 0.62, 1)
func _eighth() -> void:
	_toll(0.0)
	_back()
	if is_instance_valid(dancer) and dancer.has_node("head"): dancer.get_node("head").rotation.x = 0.0
	G.hero.h["silence"] = f.world.s.hour
	People.mark(f.world, "first_silence")
	if folk.has("fire") and is_instance_valid(folk.fire): f.sparks.burst(folk.fire.position + Vector3.UP * 1.6, DB.COLORS.fire, 60, 7.0)
	Sfx.play("fire")
	f.player.shake = 0.5
	for a in f.actors: if a.calm and not a.dead and a.near_by:
		a.mien = "afraid"
		a.hands = ""
func _back() -> void:
	dark = false
	f.soundscape.hush = 1.0
	if f.world.s.has("hushed"):
		f.world.s.erase("hushed")
		G.hero.refresh(f.world)
func _signed() -> void:
	Fair.sign(f.world)
	for a in f.actors: if a.calm: a.mien = ""
func _inside() -> void: f.world.s.fair["saved"] = Fair.shelter(f.world, ceili(Fair.rec(f.world).outside.size() * 0.5))
func _hurt() -> void:
	G.hero.hp = maxf(G.hero.hp - G.hero.st("max_hp") * 0.22, 12.0)
	Sfx.play("clang")
	f.player.shake = 1.0
func _broken() -> void: _break({"noon_both": "both", "noon_gates": "gates", "noon_between": "between"}.get(["noon_both", "noon_gates", "noon_between"].filter(func(k): return People.happened(f.world, k)).pop_front(), "nothing"))
func _break(how: String) -> void:
	var q := Fair.rec(f.world)
	q["noon"] = how
	q["broke"] = true
	_back()
	q.cause = "At noon, with the pens in the air, every lamp and ward and boon in the country went out for ten breaths. When it came back, each side was looking at the other."
	q.bell = f.world.s.hour
	Fair.bell(f.world)
