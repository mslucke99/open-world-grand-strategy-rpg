class_name Crossing extends RefCounted
## The big stairs on the far shore, and what one does there: a girl with some nets, a man in a cardigan, four sittings, an address, a night on the stairs, and the way home.
## Soundings knows how far it has got and SevenSeas draws it. What is said is in content/scenes/far_*.json, and the night is in content/soundings.json.
const OWNER := -7000001
const TUNE := [0, 3, 5, 7, 5, 3, 2, 0] # half-steps. A note to each landing
const GIVES := {
	"sounding": ["How deep are you here?", "A long way down there is something as big as a county, breathing out. You will know where the bottom is, for a while.", ["you've been rude about it. You never said good morning."]],
	"glass": ["What did you see last?", "You see a kitchen, a long way off, on the other shore. There is a light on in it. Somebody is waiting up.", ["it was private.", "you never said good morning, did you?"]],
	"salt": ["Could you hold us as we are?", "Everything that hurt stops where it is. Nobody in your company is any worse than they were a minute ago, and most of them are better.", ["there's nothing the matter with you. It ought to be let go."]],
	"wind": ["May I have some of that?", "It comes round behind you, and leans. It will be there when you want to go home.", ["somebody else is using it."]],
	"grafting": ["Would you two like to try?", "You hold two twigs together over the bowl. When you take your hand away there is one twig. It has two kinds of leaf.", ["one of them wouldn't.", "there's a nest in it."]],
	"return": ["Where is the other half?", "Somebody comes up the ladder with a purse. They have been looking for you since your first spring. It has got your name in it.", ["it isn't lost. You've got it in your coat."]]}
var f: Node3D
var node: Node3D
var _low: MeshInstance3D      # the water in the lowest sea
var orchard: Node3D
var folk: Array = []
var kite: Node3D
var _line: MeshInstance3D
var night := {}               # {i, t, nine, end}
var boat := {}                # {node, k, x, u, v, y, fall, t, bumps, rocks}
var run := {}                 # {t, n}: somebody has taken the letters
var _t := 0.0
var _afloat := 0.0

func _init(field: Node3D) -> void: f = field
func here() -> Dictionary: return f.world.s.get("stairs", {}) if Shore.here(f.world) else {}
func home() -> World: return Soundings.tale(f.world)
func deck(p: Vector2) -> float: # what there is to stand on, or -INF
	if node == null: return -INF
	var s := here()
	var q := Soundings.to(s, p)
	if q.x > 0.0 and q.x < Soundings.LONG and q.y <= -3.2 and q.y > -Soundings.BANK: return SevenSeas.quay(Soundings.sea(q.x))
	if absf(q.x - 18.0 * Soundings.FLIGHT) < 4.8 and q.y >= 3.2 and q.y < 14.9: return Soundings.FOOT + 18.0 * Soundings.RISE
	return Soundings.deck(s, p)
func covers(p: Vector2) -> bool: return not here().is_empty() and Soundings.near(here(), p)
func wet(p: Vector2) -> bool: return node != null and Soundings.wet(here(), p)
func pace() -> float: # how fast one goes, on this of all nights. Below nought: as always
	if night.is_empty(): return -1.0
	var slow := lerpf(0.46, 0.22, clampf(night.i / 35.0, 0.0, 1.0))
	return slow * (0.35 if night.t > 0.0 else 1.0)

func tick(dt: float) -> void:
	if not boat.is_empty(): return
	_fly()
	if not night.is_empty(): _night(dt)
	if not run.is_empty(): _run(dt)
	if orchard and Tale.did(home(), "later_afloat"):
		_afloat += dt
		orchard.position.y = lerpf(orchard.position.y, 0.55 + sin(_afloat * 0.7) * 0.10, minf(dt * 0.6, 1.0))
		orchard.rotation.x = lerpf(orchard.rotation.x, sin(_afloat * 0.5) * 0.02, minf(dt * 0.6, 1.0))
		orchard.rotation.y += dt * 0.012
	_t -= dt
	if _t > 0.0 or f.dungeon: return
	_t = 0.4
	if not Soundings.on(f.world): return
	var s := here()
	var me: Vector2 = f.flat(f.player.position)
	var far := me.distance_to(Soundings.from(s, 110.0, -30.0))
	if far < 1000.0 and node == null: _build(s)
	elif far > 1250.0 and node != null: _clear()
	if node == null: return
	var hour := fmod(f.world.s.hour, 24.0)
	for l in node.get_children(): if l.has_meta("lamp"): l.light_energy = 1.5 if hour < World.DAWN + 0.4 or hour > World.DUSK - 0.6 else 0.0
	if not night.is_empty(): return
	if far > 330.0: _nobody()
	elif folk.is_empty() and not f.live: _somebody(s)
	_scene(s, me)

func _build(s: Dictionary) -> void:
	node = SevenSeas.build(hash([f.world.s.seed, "seas"]), f._river_mat)
	f.outdoors.add_child(node)
	node.position = f.scene(s.pos)
	node.rotation.y = atan2(-s.dir.x, -s.dir.y)
	var b := MB.new()
	SevenSeas._sheet(b.surface(f._river_mat), 0.0, Soundings.SEA - 1.6, -Soundings.FAR - 8.0, -Soundings.BANK, 0.0)
	_low = b.node()
	_low.position.y = SevenSeas.water(0)
	node.add_child(_low)
	orchard = SevenSeas.orchard(hash([f.world.s.seed, "later"]))
	orchard.position = SevenSeas.p(-26.0, -24.0, 0.55 if Tale.did(home(), "later_afloat") else -0.35)
	if not Tale.did(home(), "later_afloat"): orchard.rotation = Vector3(0.10, 0.5, 0.05)
	node.add_child(orchard)
	var tied := SevenSeas.longboat()
	tied.position = SevenSeas.p(-29.0, 10.2, 0.1)
	node.add_child(tied)
	for u: float in [-5.0, 40.0, 78.0, 115.0, 152.0, 190.0, Soundings.LONG + 14.0]:
		var l := OmniLight3D.new()
		l.position = SevenSeas.p(u, 1.0 if u < Soundings.LONG else 8.0, Soundings.stair(u) + 3.2)
		l.light_color = Color(1, 0.72, 0.42)
		l.omni_range = 17.0
		l.distance_fade_enabled = true
		l.distance_fade_begin = 90.0
		l.set_meta("lamp", true)
		node.add_child(l)
	_walls(s)
func _clear() -> void:
	_nobody()
	node.queue_free()
	node = null
	orchard = null
	f.clear_obstacles(OWNER)
func _wall(s: Dictionary, u0: float, u1: float, v0: float, v1: float, high: float) -> void:
	var c := Soundings.from(s, (u0 + u1) * 0.5, (v0 + v1) * 0.5)
	var q: Vector3 = f.scene(c)
	f.add_obstacle([q.x, q.z, (u1 - u0) * 0.5, (v1 - v0) * 0.5, s.dir.x, s.dir.y, high, OWNER])
func _walls(s: Dictionary) -> void:
	var top := Soundings.LONG
	for i in Soundings.FLIGHTS: # the rooms on one side
		if not i in [17, 18]: _wall(s, i * Soundings.FLIGHT, (i + 1) * Soundings.FLIGHT, 3.3, 10.4, 3.0)
	_wall(s, 17.0 * Soundings.FLIGHT, 18.0 * Soundings.FLIGHT - 4.8, 3.3, 15.0, 2.0)
	_wall(s, 18.0 * Soundings.FLIGHT + 4.8, 19.0 * Soundings.FLIGHT, 3.3, 15.0, 1.0)
	_wall(s, 18.0 * Soundings.FLIGHT - 4.8, 18.0 * Soundings.FLIGHT + 4.8, 14.6, 15.4, 0.8)
	_wall(s, 18.0 * Soundings.FLIGHT - 4.8, 18.0 * Soundings.FLIGHT - 2.9, 3.3, 3.7, 0.4) # one goes in from the landing
	_wall(s, 18.0 * Soundings.FLIGHT + 0.2, 18.0 * Soundings.FLIGHT + 4.8, 3.3, 3.7, 0.4)
	for k in Soundings.SEAS: # and the water on the other, with one way through to each quay
		var u0 := k * Soundings.SEA
		var gap := u0 + 2.0 * Soundings.FLIGHT - 1.5
		_wall(s, u0, gap - 1.5, -3.9, -3.3, 0.9)
		_wall(s, gap + 1.5, u0 + Soundings.SEA, -3.9, -3.3, 0.9)
		_wall(s, u0, u0 + Soundings.SEA, -Soundings.BANK - 0.7, -Soundings.BANK + 0.1, 0.5)
		_wall(s, u0 - 0.1, u0 + 0.5, -Soundings.BANK, -3.3, 0.9)
		var bowl: Vector3 = f.scene(Soundings.from(s, u0 + 15.5, -7.2))
		f.add_obstacle([bowl.x, bowl.z, 0.4, OWNER])
	_wall(s, top - 0.4, top + 0.2, -9.6, -3.2, 0.95)
	_wall(s, top - 0.4, top + 0.2, 3.2, 36.6, 0.95)
	_wall(s, top, top + 42.0, -9.6, -8.9, 0.95)
	_wall(s, top, top + 42.0, 35.9, 36.6, 0.95)
	_wall(s, top + 41.7, top + 43.3, -9.6, 36.6, 5.5)
	for i in 5: for v: float in [6.0, 24.0]:
		var q: Vector3 = f.scene(Soundings.from(s, top + 13.0 + i * 5.6, v))
		f.add_obstacle([q.x, q.z, 0.3, OWNER])
	_wall(s, -8.0, 0.2, -9.9, -9.0, 0.6) # the quay at the foot
	_wall(s, -8.6, -7.9, -9.6, 4.0, 0.4)
	_wall(s, -8.6, -7.9, 8.0, 24.0, 0.4)
	_wall(s, -8.0, 0.2, 23.8, 24.6, 0.6)
	_wall(s, -0.2, 0.4, -9.6, -3.3, 2.0)
	_wall(s, -0.2, 0.4, 3.3, 24.0, 2.0)
	_wall(s, -34.8, -34.1, 4.0, 8.0, 0.3)
	_wall(s, -34.0, -8.4, 3.6, 4.0, 0.3)
	_wall(s, -34.0, -8.4, 8.0, 8.4, 0.3)

func dress(o: Occasion, sea: Vector2) -> void: # at home, on the sand: what they came in
	var h := home()
	var out_ := func(far: float, side: float, up: float) -> Vector3: return f.scene(o.here + sea * far + sea.orthogonal() * side, up)
	var way := atan2(-sea.x, -sea.y)
	if o.day.id == "row":
		var b := SevenSeas.longboat(false)
		o.node.add_child(b)
		b.position = out_.call(10.0, -6.5, 0.75)
		b.rotation = Vector3(0.03, way + PI + 0.25, 0.07)
		return
	var b := MB.new()
	if Tale.did(h, "went_loan"): # half of a fleet, and their gardens with them
		for i in 5: Sites.ship(b, out_.call(46.0 + i * 21.0, -34.0 + i * 23.0 - 40.0 * (i % 2), 0.0), way + 0.3 * (i % 3) - 0.3, Color(0.40, 0.27, 0.17), Color(0.88, 0.83, 0.70), SevenSeas.CLOTH[i % 4])
		for i in 3:
			var isle := SevenSeas.orchard(i + 5)
			o.node.add_child(isle)
			isle.position = out_.call(62.0 + i * 26.0, [22.0, -30.0, 50.0][i], 0.5)
			isle.rotation.y = i * 1.9
	elif Tale.did(h, "went_names"): Sites.ship(b, out_.call(27.0, -13.0, -0.1), way + 0.5, Color(0.36, 0.26, 0.2), Color(0.74, 0.66, 0.52), SevenSeas.CLOTH[1])
	else: Dressing.rowboat(b, out_.call(9.5, -6.0, 0.35), way + 0.4, Color("#3d6f78"))
	o.node.add_child(b.node())

# ---------------------------------------------------------------- whoever is about
func _person(s: Dictionary, u: float, v: float, face: Vector2, look: Dictionary, hands := "") -> Actor:
	var a: Actor = f.spawn("militia", -1, f.at(Soundings.from(s, u, v)))
	Cast.dress(a, look)
	a.calm = true
	a.slot = 1
	a.post = a.position
	a.hands = hands
	var to: Vector3 = f.at(Soundings.from(s, face.x, face.y))
	a.rotation.y = atan2(a.position.x - to.x, a.position.z - to.z)
	return a
func _somebody(s: Dictionary) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash([f.world.s.seed, Almanac.days(f.world), "stairs"])
	for k in Soundings.SEAS: # there is always one of them on
		var u := k * Soundings.SEA + 16.6
		folk.append(_person(s, u, -6.7, Vector2(u - 1.2, -7.4), {"as": "f", "age": r.randi_range(40, 70), "skin": r.randi() % 4, "hair": r.randi() % 4, "grey": r.randf(), "cut": ["scarf", "braid", "long"][r.randi() % 3], "coat": SevenSeas.PAINT[r.randi() % 6].darkened(0.2).to_html(), "trim": "#3f6a68"}, "mend"))
	for i in 9:
		var n := 3 + i * 4 - (i % 2)
		var u := n * Soundings.FLIGHT - 1.4 + r.randf_range(-0.6, 0.6)
		var v: float = (2.4 if i % 2 == 0 else -2.3) + r.randf_range(-0.3, 0.3)
		folk.append(_person(s, u, v, Vector2(u - 3.0, r.randf_range(-6.0, 6.0)), {"as": "f" if i % 2 else "m", "age": r.randi_range(18, 75), "skin": r.randi() % 4, "hair": r.randi() % 4, "cut": ["short", "beard", "bald", "long"][(i * 3) % 4] if i % 2 == 0 else ["braid", "scarf", "long"][i % 3],
			"coat": SevenSeas.PAINT[r.randi() % 6].darkened(0.12).to_html(), "trim": "#5a4a3a"}, ["hold", "write", "tuck", "hips", "both"][r.randi() % 5]))
	var top := Soundings.LONG
	folk.append(_person(s, top + 3.4, -7.2, Vector2(top + 8.0, 4.0), {"as": "f", "age": 71, "skin": 2, "grey": 0.9, "cut": "braid", "coat": "#e8e2d2", "trim": "#5a7f8c"}, "tuck"))
	folk.append(_person(s, -5.4, 20.6, Vector2(-14.0, 26.0), {"age": 18, "tall": 0.62, "skin": 3, "hair": 0, "cut": "short", "coat": "#c9803a", "trim": "#e6dcc0"}, "up"))
	for i in 3: folk.append(_person(s, -3.2 + i * 1.1, 15.6 + (i % 2) * 0.9, Vector2(-2.0, 13.0), {"as": "f" if i == 1 else "m", "age": 44 + i * 9, "skin": (i + 1) % 4, "grey": 0.3 * i, "cut": ["cap", "scarf", "beard"][i], "coat": ["#6a675e", "#7a6a58", "#5c6266"][i], "trim": "#8a8272"}, ["mend", "hold", "tuck"][i]))
	kite = Node3D.new()
	node.add_child(kite)
	var b := MB.new()
	b.box(Vector3.ZERO, Vector3(1.1, 1.1, 0.03), Color("#b5463c"), Vector3(0, 0, PI / 4)).box(Vector3(0, 0, 0.02), Vector3(0.05, 1.5, 0.03), Dressing.WOOD).box(Vector3(0, 0.1, 0.02), Vector3(1.4, 0.05, 0.03), Dressing.WOOD)
	for i in 6: b.box(Vector3(sin(i * 1.1) * 0.16, -0.95 - i * 0.34, 0), Vector3(0.24, 0.09, 0.02), [Color("#efe2c4"), Color("#2f7f74")][i % 2], Vector3(0, 0, i * 0.5))
	kite.add_child(b.node())
	_line = MeshInstance3D.new()
	var thread := BoxMesh.new()
	thread.size = Vector3(0.015, 0.015, 1.0)
	var pale := StandardMaterial3D.new()
	pale.albedo_color = Color("#e6dcc0")
	thread.material = pale
	_line.mesh = thread
	node.add_child(_line)
func _fly() -> void: # there used to be sixty feet of water where that is
	if not is_instance_valid(kite): return
	var t := Time.get_ticks_msec() * 0.001
	var hand := SevenSeas.p(-5.4, 20.6, Soundings.FOOT + 1.2)
	kite.position = SevenSeas.p(-17.0 + sin(t * 0.31) * 1.6, 31.0 + sin(t * 0.47) * 2.4, Soundings.FOOT + 14.5 + sin(t * 0.8) * 0.9)
	kite.rotation = Vector3(0.5, 0.4 + sin(t * 0.6) * 0.3, sin(t * 1.3) * 0.22)
	_line.position = (hand + kite.position) * 0.5
	_line.transform = _line.transform.looking_at(kite.position, Vector3.UP)
	_line.scale = Vector3(1, 1, hand.distance_to(kite.position))
func _nobody() -> void:
	for a in folk: if is_instance_valid(a) and not a.dead: f.remove(a)
	folk = []
	for n in [kite, _line]: if is_instance_valid(n): n.queue_free()
	kite = null
	_line = null

# ---------------------------------------------------------------- the matter itself
func _yaw(s: Dictionary) -> float: return atan2(-s.dir.x, -s.dir.y)
func _scene(s: Dictionary, me: Vector2) -> void:
	var o: Occasion = f.occasion
	var now_ := Soundings.step(f.world)
	var id := "far_" + now_
	var up: bool = Content.has("scenes/" + id) and Soundings.open(f.world)
	if o.on():
		if f.talk.on(): return
		var away := me.distance_to(o.here)
		if f.live or away > 150.0 or o.day.id != id and (up or away > 60.0): return o.clear()
		if o.folk.values().any(func(a): return typeof(a) == TYPE_OBJECT and not is_instance_valid(a)): return o.clear()
		if o.day.id != id: return
		if o.said and away > 13.0: o.said = false
		if not o.said and away < o.data.get("near", 6.5) and o._still(): o.begin()
		return
	if not up or f.live or f.in_danger or f.player.dead or f.talk.on(): return
	var at := Soundings.at(f.world)
	if at.distance_to(me) > 130.0: return
	var took: int = f.world.s.setts.filter(func(t): return t.owner == f.world.s.player_nation and t.home != t.owner).size() # a flag that nobody here asked for
	o.build({"id": id, "scene": id, "at": "far", "fixed": _yaw(s), "facts": {"took": took}, "names": {"took_n": Story.spell(took)}}, at)
	o.special = acts()
func acts() -> Dictionary:
	var h := home()
	var out := {
		"cross": func(): G.voyage(true) if not Shore.here(f.world) else flood(),
		"up": func(): G.ui.map_dirty = true,
		"until": func(): Curtain.over(G.ui, "Ten in the morning", func(): G.pass_time(Soundings.tomorrow(h))),
		"address": func(): Soundings.go(h, "address"), "tenth": func(): Soundings.go(h, "tenth"), "shut": shut, "wind": _wind,
		"fled": func():
			Soundings.go(h, "home")
			run = {"t": 0.0, "n": 0},
		"shake": func():
			f.player.shake = 1.0
			Sfx.play("splash")}
	for k: String in ["sit1", "sit2", "sit3", "sit4"]: out[k] = func(): Soundings.go(h, k, Soundings.tomorrow(h) - 1.0)
	return out
func _run(dt: float) -> void: # it goes down the stairs from mouth to mouth
	run.t -= dt
	if run.t > 0.0 or f.talk.on(): return
	run.t = 2.6
	run.n += 1
	var near_ := folk.filter(func(a): return is_instance_valid(a) and a.position.distance_to(f.player.position) < 26.0)
	f.talk.remark("Somebody on the stairs", ["Late!", "Late.", "*Late!*", "They're *late!*"][run.n % 4])
	for a in near_:
		a.hands = "up"
		a.gaze = f.player.position + Vector3(0, 1.6, 0)
	if run.n > 14 or Soundings.to(here(), f.flat(f.player.position)).x < 0.0: run = {}
func _wind() -> void: # does any other party wish to be heard
	Sfx.play("swing")
	f.soundscape.call_out("splash", f.player.position + Vector3(0, 3, -6), 0.3, 90.0)
	var o: Occasion = f.occasion
	if not is_instance_valid(o.node): return
	var paper := BoxMesh.new()
	paper.size = Vector3(0.24, 0.01, 0.32)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#efe6cd")
	paper.material = mat
	for i in 46:
		var m := MeshInstance3D.new()
		m.mesh = paper
		o.node.add_child(m)
		m.position = o._p(randf_range(-2.4, 2.4), -3.2 + randf_range(-0.4, 0.4)) + Vector3.UP * 0.9
		m.rotation = Vector3(randf(), randf() * TAU, randf())
		var to: Vector3 = o._p(randf_range(-12.0, 12.0), randf_range(4.0, 17.0)) + Vector3.UP * randf_range(2.0, 6.0)
		var tw: Tween = m.create_tween()
		tw.tween_property(m, "position", to, randf_range(1.2, 2.4)).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.parallel().tween_property(m, "rotation", m.rotation + Vector3(randf() * 9.0, randf() * 9.0, randf() * 9.0), 2.4)
		tw.tween_property(m, "position", to + Vector3(randf_range(-3, 3), -8.0, randf_range(-3, 3)), 5.0).set_trans(Tween.TRANS_SINE)
		tw.tween_callback(m.queue_free)

# ---------------------------------------------------------------- what there is to press [E] at
func spots() -> Array:
	if node == null or not night.is_empty(): return _night_spots()
	var s := here()
	var out := []
	var q := Soundings.to(s, f.flat(f.player.position))
	var h := home()
	if f.talk.on() or f.live: return []
	for k in Soundings.SEAS:
		var u := k * Soundings.SEA + 15.5
		if Vector2(u, -7.2).distance_to(q) < 2.6: out.append({"pos": f.at(Soundings.from(s, u, -7.2)), "r": 2.6, "label": "Look at the bowl", "do": bowl.bind(k)})
	if q.x < 1.0 and q.y < -4.0: out.append({"pos": f.at(Soundings.from(s, -4.0, -8.0)), "r": 5.0, "label": "Talk to the man in the pear tree", "do": later})
	if Vector2(18.0 * Soundings.FLIGHT - 1.0, 12.4).distance_to(q) < 2.6: out.append({"pos": f.player.position, "label": "Look at the ten bollards", "do": func(): f.talk.aside("There are ten of them, halfway up a dry cliff. One has been painted, blue, a great many times. The paint is as thick as your hand.")})
	if Vector2(Soundings.LONG + 2.8, -7.2).distance_to(q) < 2.6: out.append({"pos": f.player.position, "label": "Talk to the woman at the wheel", "do": wheel})
	if Vector2(-5.4, 20.0).distance_to(q) < 2.6: out.append({"pos": f.player.position, "label": "Look up", "do": func(): f.talk.aside("There used to be sixty feet of water where that kite is. He lets it out a bit more. \"That's a herring,\" he says. \"That's as high as the herring were.\"")})
	if Vector2(-2.4, 15.2).distance_to(q) < 2.6: out.append({"pos": f.player.position, "label": "Listen", "do": func():
		Tale.mark(h, "missing_line")
		f.talk.aside("They live down in the dry lock, and they are singing while they work. You know it. It is the harbour song, that every widow sings at home, and there has always been a line gone out of it. They do not know that it has gone. They sing it. \"I asked them. They said, 'Later.'\"")})
	if absf(q.x) < 3.0 and absf(q.y) < 3.2 and Soundings.step(f.world) == "tenth": out.append({"pos": f.player.position, "label": "Go up, as %s did" % Story.names(h).went if Soundings.open(f.world) else "The stair. They have not shut yet", "do": shut if Soundings.open(f.world) else func(): f.talk.aside("There are still people on it, going home.")})
	if q.x < -24.0 and absf(q.y - 6.0) < 3.0 and Soundings.step(f.world) != "home": out.append({"pos": f.player.position, "label": "Ask to be rowed home", "do": func(): Curtain.over(G.ui, "Into the fog", G.voyage.bind(false))})
	return out
func wheel() -> void: # you really should not
	var h := home()
	var at_: Vector3 = f.at(Soundings.from(here(), Soundings.LONG + 3.4, -7.2))
	f.talk.begin("far_gate", Content.file("scenes/far_gate"), {}, at_, {"turn": func():
		Tale.mark(h, "turned_gate")
		Soundings.rec(h)["wind"] = true # an early tide
		f.player.shake = 1.4
		Sfx.play("splash")
		for i in 6: f.get_tree().create_timer(0.5 + i * 0.7).timeout.connect(func(): if is_instance_valid(f) and node: f.soundscape.call_out("splash", node.to_global(SevenSeas.p(Soundings.LONG - i * 30.0, -40.0, Soundings.TOP - i * 7.0)), 0.9, 260.0))},
		func(_how: String): G.save_soon(), {"facts": {"turned_gate": Tale.did(h, "turned_gate")}})
	f.talk.point = at_ + Vector3.UP * 1.4
func bowl(k: int) -> void:
	var h := home()
	var rec := Soundings.rec(h)
	var art: String = Shore.ARTS.keys()[k]
	var day: int = Almanac.days(h)
	var asked: Dictionary = rec.get_or_add("asked", {})
	var no := ""
	var why: Array = GIVES[art][2]
	var facts := {"bowl_seen": rec.has("bowl"), "greeted": rec.get("greeted", -1) == day, "flat": false, "grafted": Tale.did(h, "grafted")}
	var names := {"art": Shore.ARTS[art].name, "question": GIVES[art][0], "gives": GIVES[art][1], "why": ""}
	var acts_ := {
		"seen": func(): rec["bowl"] = true,
		"greet": func():
			rec["greeted"] = day
			f.talk._more["greeted"] = true,
		"ask": func():
			var hurt: bool = G.hero.hp < G.hero.st("max_hp") - 1.0 or G.hero.h.retinue.any(func(m): return m.get("hp", 1.0) < 0.98)
			var ans := ""
			if asked.get(art, -9) >= day - 1: ans = "you asked for the same thing yesterday." if asked[art] < day else "you've only just asked her."
			elif rec.get("greeted", -1) != day: ans = "you never said good morning." if art != "sounding" else why[0]
			elif art == "salt" and not hurt: ans = why[0]
			elif art == "return" and Soundings.ready(h) and not Tale.did(h, "two_files"): ans = why[0]
			elif art in ["glass", "wind", "grafting"] and posmod(hash([h.s.seed, day, art]), 3) == 0: ans = why[0]
			asked[art] = day
			f.talk.names["why"] = ans
			f.talk._more["flat"] = ans == "",
		"give": func(): _give(art)}
	if no != "": return
	f.talk.begin("far_bowl", Content.file("scenes/far_bowl"), {}, f.at(Soundings.from(here(), k * Soundings.SEA + 15.5, -7.2)), acts_, func(_how: String): G.save_soon(), {"names": names, "facts": facts})
	f.talk.point = f.at(Soundings.from(here(), k * Soundings.SEA + 15.5, -7.2)) + Vector3.UP
func _give(art: String) -> void:
	var h := home()
	Tale.mark(h, "asked_her") # nobody says so. Nothing in the journal says so
	match art:
		"sounding": Soundings.rec(h)["deep"] = true
		"glass": for a in h.s.armies: if a.nation != h.s.player_nation: a.known = true
		"salt":
			G.hero.hp = G.hero.st("max_hp")
			for m in G.hero.h.retinue: m.hp = 1.0
			f.sync_retinue()
		"wind": Soundings.rec(h)["wind"] = true
		"grafting": Tale.mark(h, "grafted")
		"return":
			if Tale.mark(h, "purse_back"):
				G.hero.h.gold += 140
				G.say("+140 gold", Color.GOLD)
func later() -> void:
	var h := home()
	var up := func():
		Tale.mark(h, "later_afloat")
		f.player.shake = 0.5
		f.soundscape.call_out("splash", f.player.position + Vector3(-9, 0, 4), 0.8, 90.0)
	f.talk.begin("far_later", Content.file("scenes/far_later"), {}, f.player.position, {"up": up, "dig": func(): Curtain.over(G.ui, "Six hours, with shovels", func():
		G.pass_time(6.0)
		up.call()), "slip": func():
		up.call()
		_low.position.y = Soundings.level(0) - 0.9}, func(_how: String): G.save_soon(), {"facts": {"later_afloat": Tale.did(h, "later_afloat"), "grafted": Tale.did(h, "grafted")}})
	f.talk.point = node.to_global(orchard.position) + Vector3.UP * 2.0
	f.player.yaw = atan2(f.player.position.x - f.talk.point.x, f.player.position.z - f.talk.point.z)
	f.player.pitch = -0.08

# ---------------------------------------------------------------- the tenth night
func _words() -> Dictionary: return Content.file("soundings")
func _told(text: String) -> String: return text.format(Story.names(home()))
func shut() -> void:
	Curtain.over(G.ui, "The stairs, after they had shut", func() -> void:
		if f.talk.on(): f.talk.stop("")
		f.occasion.clear()
		_nobody()
		var hour := fmod(f.world.s.hour, 24.0)
		if hour < 21.0 and hour > 4.0: G.pass_time(21.5 - hour)
		_nobody()
		var s := here()
		f.player.set_mounted(false)
		f.place_player(Soundings.from(s, -1.2, 0.0))
		f.player.yaw = _yaw(s)
		f.player.rotation.y = f.player.yaw
		f.player.pitch = 0.05
		night = {"i": 0, "t": 6.0, "nine": -1, "end": 0}
		_alone(true)
		f.talk.aside(_told("You are {went}, {went_trade}. It is the first winter. You have a letter, and there is only the one flight of steps.")))
func _alone(so: bool) -> void: # nobody else was there
	for a in f.actors.duplicate(): if is_instance_valid(a) and a.leader == f.player: a.visible = not so
	if is_instance_valid(f.player.steed): f.player.steed.scale = Vector3.ONE * (0.001 if so else 1.0)

func _note(k: int, loud := 0.32) -> void:
	if not Tones.made.has("bell") or DisplayServer.get_name() == "headless": return
	var a := AudioStreamPlayer.new()
	a.stream = Tones.made["bell"]
	a.pitch_scale = 1.5 * pow(2.0, TUNE[k % 8] / 12.0)
	a.volume_db = linear_to_db(maxf(loud * Sfx.volume, 0.001))
	a.finished.connect(a.queue_free)
	f.add_child(a)
	a.play()
func _night(dt: float) -> void:
	if f.player.dead or f.live or node == null:
		night = {}
		_alone(false)
		return
	var s := here()
	var q := Soundings.to(s, f.flat(f.player.position))
	night.t -= dt
	if night.end > 0:
		if night.end == 1 and night.t <= 0.0:
			night.end = 2
			night.t = 1.0
			f.talk.aside(_words().top[1])
		return
	if q.x < night.i * Soundings.FLIGHT - 14.0 or q.x < -6.0: # you have had enough. So did a good many people
		night = {}
		_alone(false)
		f.talk.aside("You go down again. It is still there. It has always been very good at waiting.")
		return
	var n := floori((q.x + 2.5) / Soundings.FLIGHT)
	if night.nine < 0:
		if n > night.i and night.i < 35:
			night.i += 1
			var x: Dictionary = _words().winters[night.i - 1]
			_note(night.i - 1)
			f.talk.line = {}
			if x.has("who"): f.talk.remark(x.who, _told(x.text), Color("#d8cdb4"))
			else: f.talk.aside(_told(x.text))
			night.t = 1.4 + x.text.length() * 0.036
			if f.talk.line.has("t"): f.talk.line.t += 2.0
		_stop_at(s, q, minf((night.i + 1) * Soundings.FLIGHT - 0.2, 35.0 * Soundings.FLIGHT - 0.1))
		if night.i == 35 and night.t <= 0.0:
			night.nine = 0
			f.talk.line = {}
			f.talk.aside(_told(_words().winters[35].text))
	else: _stop_at(s, q, 35.0 * Soundings.FLIGHT + night.nine * Soundings.TREAD - 0.05 if night.nine < 9 else INF)
	if night.nine >= 9 and q.x > Soundings.LONG - 1.2:
		night.end = 1
		night.t = 5.0
		f.talk.line = {}
		f.talk.aside(_words().top[0])
func _stop_at(s: Dictionary, q: Vector2, most: float) -> void:
	if q.x <= most: return
	var p := Soundings.from(s, most, q.y)
	f.player.position = Vector3(f.scene(p).x, f.player.position.y, f.scene(p).z)
func _night_spots() -> Array:
	if night.is_empty() or node == null: return []
	if night.end == 2 and night.t <= 0.0: return [{"pos": f.player.position, "label": "Knock", "do": _knock}]
	if night.nine >= 0 and night.nine < 9 and Soundings.to(here(), f.flat(f.player.position)).x > 35.0 * Soundings.FLIGHT + night.nine * Soundings.TREAD - 1.0: return [{"pos": f.player.position, "label": "Another step", "do": _step}]
	return []
func _step() -> void:
	var s := here()
	night.nine += 1
	var p := Soundings.from(s, 35.0 * Soundings.FLIGHT + night.nine * Soundings.TREAD - 0.1, Soundings.to(s, f.flat(f.player.position)).y)
	var tw: Tween = f.create_tween()
	tw.tween_property(f.player, "position", f.at(p), 0.5)
	f.talk.line = {}
	f.talk.aside(_told(_words().steps[night.nine - 1]))
	if night.nine < 8: _note(night.nine + 2, 0.2)
func _knock() -> void:
	var h := home()
	_note(7, 0.5)
	night.end = 3
	f.talk.line = {}
	f.talk.aside(_words().knock[0])
	Tale.mark(h, "tenth_night")
	Tale.mark(h, "night_hallow")
	f.get_tree().create_timer(6.0).timeout.connect(func() -> void:
		if not is_instance_valid(f) or night.is_empty(): return
		f.talk.line = {}
		f.talk.aside(_words().knock[1])
		for i in 8: f.get_tree().create_timer(0.6 + i * 0.42).timeout.connect(func(): if is_instance_valid(f): _note(i, 0.18))
		f.get_tree().create_timer(9.0).timeout.connect(func() -> void:
			if not is_instance_valid(f): return
			Curtain.over(G.ui, "Morning", func() -> void:
				night = {}
				Soundings.go(h, "home")
				G.pass_time(fposmod(6.4 - fmod(f.world.s.hour, 24.0), 24.0))
				_alone(false)
				G.did_tell("tenth_night")
				if TenNights.learn(h, G.hero.h, "hallow"): G.say(TenNights.words().nights.hallow.learn + "  [C]", DB.COLORS.command)
				G.hero.refresh(f.world)
				G.save_soon())))

# ---------------------------------------------------------------- the way home: seven seas, in one afternoon
const SPEED := 8.8
func flood() -> void:
	Curtain.over(G.ui, "The Snow Gate", func() -> void:
		if f.talk.on(): f.talk.stop("")
		f.occasion.clear()
		_nobody()
		var hour := fmod(f.world.s.hour, 24.0)
		if hour < 9.0 or hour > 16.0: G.pass_time(fposmod(12.0 - hour, 24.0))
		_nobody()
		start_boat())
func start_boat() -> void:
	var b := SevenSeas.longboat()
	node.add_child(b)
	boat = {"node": b, "k": Soundings.SEAS - 1, "x": 0.0, "u": Soundings.LONG - 7.0, "y": SevenSeas.water(Soundings.SEAS - 1) + 1.0, "fall": 0.0, "t": 0.0, "bumps": 0, "rocks": [], "wave": [], "yaw": 0.0, "pitch": 0.0, "said": -1}
	var crew := [{"age": 50, "cut": "beard", "coat": "#33424c", "trim": "#9a8a6a", "skin": 1, "hair": 2, "hat": "cap"}]
	for i in 5: crew.append({"age": 24 + i * 8, "cut": ["short", "beard", "bald", "cap", "short"][i], "coat": ["#4a5a62", "#6a5444", "#3f4a40", "#59505f", "#6d6152"][i], "trim": "#8a7a5a", "skin": i % 3, "hair": i % 4})
	if People.here(home(), "ineni"): crew.append(People.file("ineni").look)
	for i in crew.size():
		var m := _figure(crew[i])
		m.position = Vector3([0.0, -0.55, 0.55, -0.55, 0.55, -0.5, 0.75][i], -0.32 if i else 0.05, [5.0, -3.0, -1.6, 0.2, 1.8, 3.2, -4.3][i])
		m.rotation.y = PI if i > 0 and i < 6 else 0.0
		b.add_child(m)
	var foam := MB.new()
	for i in 44: # thrown up at the bow, and wider and flatter as it goes by
		var t := (i / 2) / 21.0
		var side := 1.0 if i % 2 else -1.0
		foam.ball(Vector3(side * (0.7 + 2.6 * sqrt(t) + 0.35 * sin(i * 2.4)), -0.92 + 0.22 * (1.0 - t), -6.4 + t * 15.0), 0.34 + 0.30 * absf(sin(i * 1.7)), Color("#eef5f3").darkened(0.05 * (i % 3)), 0.34, 6)
	b.add_child(foam.node())
	for k in Soundings.SEAS: # what comes down behind you
		var w := MB.new()
		SevenSeas._sheet(w.surface(f._river_mat), k * Soundings.SEA, (k + 1) * Soundings.SEA - 1.6, -Soundings.FAR - 8.0, -Soundings.BANK, Soundings.level(k) + 0.42)
		SevenSeas._fall(w.surface(f._river_mat), k * Soundings.SEA - 1.9, -57.0, 40.0, Soundings.level(k) + 0.9, Soundings.level(k - 1) if k > 0 else 0.0)
		var m := w.node()
		m.visible = false
		node.add_child(m)
		boat.wave.append(m)
		for i in 2: # things to steer round
			var at := _course(k * Soundings.SEA + [24.0, 11.0][i], k)
			var off: float = [1.4, 3.6][i] * (1.0 if posmod(hash([k, i, f.world.s.seed]), 2) == 0 else -1.0)
			var rock := MB.new()
			Dressing.rowboat(rock, Vector3.ZERO, 0.7 * i, SevenSeas.CLOTH[(k + i) % 4])
			Dressing.crate(rock, Vector3(0.2, 0.3, 0.3), 0.4, 0.6)
			var n := rock.node()
			n.position = SevenSeas.p(k * Soundings.SEA + [24.0, 11.0][i], at + off, Soundings.level(k) + 0.55)
			node.add_child(n)
			boat.rocks.append({"u": k * Soundings.SEA + [24.0, 11.0][i], "v": at + off, "node": n, "hit": false})
		for i in 4: # and people, to wave
			var m2 := _figure({"age": 20 + i * 14, "as": "f" if i % 2 else "m", "cut": ["short", "braid", "bald", "scarf"][i], "skin": (i + k) % 4, "hair": i, "coat": SevenSeas.PAINT[(i + k) % 6].to_html(), "trim": "#5a4a3a"})
			m2.position = SevenSeas.p(k * Soundings.SEA - 0.85, -57.0 + [-13.0, -10.6, 10.8, 13.2][i], SevenSeas.quay(k) + 0.1)
			m2.rotation.y = PI
			if m2.has_node("arm_r"): m2.get_node("arm_r").rotation.x = 2.7
			node.add_child(m2)
			boat.rocks.append({"u": INF, "v": 0.0, "node": m2, "hit": true})
	f.player.vel = Vector3.ZERO
	f.player.carried = true
	f.player.set_mounted(false)
	for a in f.actors: if a.leader == f.player: a.visible = false
	if is_instance_valid(f.player.steed): f.player.steed.scale = Vector3.ONE * 0.001
	f.talk.aside(_words().flood.start[0])
	f.player.yaw = _yaw(here()) + PI
	f.player.pitch = -0.22
func _figure(look: Dictionary) -> Node3D: # somebody who only has to be seen
	var m := Models.person("civ", Color(look.get("coat", "#6b5b48")), Color(look.get("trim", "#9a7b45")), look.get("outfit", "plain"), Models.looks(int(look.get("skin", 0)), int(look.get("hair", 0)), Cast.CUTS.get(look.get("cut", "short"), Models.Cut.SHORT)))
	Carved.on(m, {"age": int(look.get("age", 30)), "trim": Color(look.get("trim", "#9a7b45")), "wide": 1.0, "hat": look.get("hat", "")})
	if look.has("parts"): Parts.wear(m, look.parts, Cast.paint(look, Color(look.get("coat", "#6b5b48")), Color(look.get("trim", "#9a7b45"))))
	return m
static func _course(u: float, k: int) -> float: # out to one side of each sea and back again, to where it goes over
	var t := clampf((u - k * Soundings.SEA) / Soundings.SEA, 0.0, 1.0)
	return -56.0 + sin(t * PI) * (11.0 if k % 2 == 0 else -11.0) # between the ships
func carry(dt: float) -> void: # you are not doing this. You can lean
	dt = minf(dt, 0.05)
	var words: Dictionary = _words().flood
	var ran := Tale.did(home(), "went_run")
	boat.t += dt
	var turn := float(f.player.act("right")) - float(f.player.act("left"))
	boat.x = clampf(boat.x - turn * dt * 6.5, -7.5, 7.5)
	var k: int = boat.k
	var u: float = boat.u
	var v0: float = (_course(u, k) if k >= 0 else -57.0) + boat.x
	var slope: float = 0.0 if k < 0 else absf(_course(u - 0.5, k) - _course(u + 0.5, k))
	var fast: float = SPEED * minf(boat.t * 0.5 + 0.2, 1.0) if k >= 0 else maxf(SPEED * (1.0 + u / 78.0), 1.5)
	boat.u = u - fast * dt / sqrt(1.0 + slope * slope)
	var v: float = (_course(boat.u, k) if k >= 0 else -57.0) + boat.x
	if k >= 0 and boat.u < k * Soundings.SEA - 1.0: # over
		boat.k = k - 1
		boat.wave[k].visible = true
		f.talk.line = {}
		var i := Soundings.SEAS - 1 - k
		f.talk.aside(words.ran[i] if ran else words.lips[i])
		k -= 1
	var rest_: float = (Soundings.level(k) if k >= 0 else 0.0) + 0.95 + sin(boat.t * 3.1) * 0.10
	if boat.y > rest_ + 0.05:
		boat.fall += 13.0 * dt
		boat.y = maxf(boat.y - boat.fall * dt, rest_)
		if boat.y <= rest_:
			if boat.fall > 5.0:
				f.player.shake = 1.3
				Sfx.play("splash")
				f.soundscape.call_out("splash", f.player.position, 1.0, 120.0)
			boat.fall = 0.0
	else: boat.y = lerpf(boat.y, rest_, minf(dt * 6.0, 1.0))
	for q in boat.rocks: if not q.hit and absf(q.u - boat.u) < 2.6 and absf(q.v - v) < 2.5:
		q.hit = true
		boat.bumps += 1
		f.player.shake = 0.9
		Sfx.play("hit")
		f.talk.line = {}
		f.talk.aside(words.bumps[(boat.bumps - 1) % words.bumps.size()])
		var tw: Tween = f.create_tween()
		tw.tween_property(q.node, "position", q.node.position + Vector3(signf(q.v - v) * 6.0, 2.4, -3.0), 0.7).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(q.node, "rotation", Vector3(1.2, 2.0, 0.8), 0.7)
	if boat.said < 0 and boat.k == 2 and People.here(home(), "ineni") and f.talk.line.is_empty():
		boat.said = 1
		f.talk.aside(words.sick)
	var way := atan2(v0 - v, -(boat.u - u)) if absf(boat.u - u) > 0.0001 else 0.0 # which way she is going, from straight down the stair
	boat.yaw = lerp_angle(boat.yaw, way, minf(dt * 4.0, 1.0))
	boat.pitch = lerpf(boat.pitch, clampf(-boat.fall * 0.055, -0.6, 0.0) if boat.fall > 0.0 else sin(boat.t * 2.3) * 0.05, minf(dt * 5.0, 1.0))
	var b: Node3D = boat.node
	b.position = SevenSeas.p(boat.u, v, boat.y)
	b.rotation = Vector3(boat.pitch, PI + boat.yaw, clampf(turn * 0.12, -0.2, 0.2))
	f.player.position = node.to_global(b.position + b.basis * Vector3(0.35, 0.05, 3.6))
	f.player.rotation.y = node.rotation.y + b.rotation.y
	if not f.player.input_on() or f.player.script_input.has("follow"): f.player.yaw = lerp_angle(f.player.yaw, f.player.rotation.y, minf(dt * 3.0, 1.0))
	f.player.vel = Vector3.ZERO
	if k < 0 and boat.u < -58.0: _away()
func _away() -> void:
	f.player.carried = false
	var h := home()
	Tale.mark(h, "seven_seas")
	Soundings.go(h, "over")
	var bumps: int = boat.bumps
	for m in boat.wave: m.queue_free()
	for q in boat.rocks: if is_instance_valid(q.node): q.node.queue_free()
	boat.node.queue_free()
	boat = {}
	if bumps == 0: G.did_tell("seven_seas")
	Curtain.over(G.ui, "Fog, and then gulls that you know", G.voyage.bind(false))
