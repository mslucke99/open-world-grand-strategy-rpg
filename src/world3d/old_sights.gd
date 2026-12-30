class_name OldSights extends RefCounted
## What the eleven later destinies look like from the road: a hill with legs, counties that have gone pale, and the riders who come when there is no moon.
## What they do to the war is in OldTales, and what you can do about them is in OldDeeds.
const RIDERS := 7
const WET := 40.0         # seconds that water stops them, before they get down and take their boots off
const DRY := 150.0        # and how far away it works again
const STEPS := [230.0, 160.0, 112.0, 84.0] # how near it comes, on the night that you sit up
var f: Node3D
var hill: Node3D
var riders: Array = []
var _t := 0.0
var _haze := 0.0
var _went := 0.0          # how long the hill has been on this step
var _near := -1           # how many of STEPS it has taken
var _side := Vector2.RIGHT
var _out := 0.0           # it is going home
var _wet := 0.0
var _bank := Vector2.INF  # the water that they have learnt
var _held := 0.0
var _hoof := 0.0

func _init(field: Node3D) -> void: f = field

func tick(dt: float) -> void:
	_t -= dt
	_haze = lerpf(_haze, 0.0042 if not f.dungeon and OldTales.pale(f.world, f.flat(f.player.position)) else 0.0, minf(dt * 0.3, 1.0))
	if not riders.is_empty(): _chase(dt)
	if hill and is_instance_valid(hill): _walk(dt)
	if _t > 0.0: return
	_t = 0.5
	if f.dungeon or Shore.here(f.world): return
	_hills()
	_pale()
	_hunt()
func haze() -> float: return _haze

# ---------------------------------------------------------------- a county that is very well, thank you
func _pale() -> void:
	var pale := OldTales.pale(f.world, f.flat(f.player.position))
	for a in f.actors: if a.side == -1 and a.slot == 1 and not a in riders and a.has_meta("pale") != pale and not a.dead:
		for g in a.model.find_children("*", "GeometryInstance3D", true, false): g.transparency = 0.46 if pale else 0.0
		if pale: a.set_meta("pale", true)
		else: a.remove_meta("pale")

# ---------------------------------------------------------------- the size of the town
func _hills() -> void:
	var w: World = f.world
	var q := OldTales.on(w, "tenant")
	if q.is_empty() or not q.has("due") and not q.has("pos"): return _away()
	var o: Vector2 = OldTales.where(w, q)
	if o.distance_to(f.flat(f.player.position)) > 1700.0: return _away()
	if hill and is_instance_valid(hill): return
	hill = _build(hash([w.s.seed, "tenant"]))
	f.outdoors.add_child(hill)
	_stand(o)
func _away() -> void:
	if _out > 0.0 or _near >= 0: return
	if hill and is_instance_valid(hill): hill.queue_free()
	hill = null
func _stand(p: Vector2) -> void: hill.position = f.at(p) + Vector3.DOWN
func _walk(dt: float) -> void: # one step takes it some time
	var w: World = f.world
	_went += dt
	var q := OldTales.on(w, "tenant")
	var beat := fmod(_went, 7.0)
	hill.rotation.z = sin(_went * TAU / 14.0) * 0.035
	hill.get_node("pale").visible = not World.daylight(w.s.hour) # what light there is, there is on it
	if _near >= 2 and _out <= 0.0 and f.talk.on(): f.player.pitch = lerpf(f.player.pitch, 0.16, minf(dt * 0.8, 1.0)) # you look up
	for i in 2:
		var leg: Node3D = hill.get_node("leg%d" % i)
		leg.rotation.x = sin(_went * TAU / 14.0 + i * PI) * 0.16
		hill.get_node("arm%d" % i).rotation.x = -0.75 + sin(_went * TAU / 14.0 + (1 - i) * PI) * 0.18 # out in front of it
	if beat < dt and _near < 0: _thud(hill.position, 0.5)
	if _out > 0.0: # back up the valley
		_out += dt
		var home: Vector2 = f.occasion.here if f.occasion.on() else f.flat(hill.position)
		_stand(home + _side * (STEPS[-1] + _out * 9.0))
		if _out > 34.0:
			_out = 0.0
			_near = -1
			hill.queue_free()
			hill = null
		return
	if _near >= 0 and f.occasion.on():
		var to: Vector2 = f.occasion.here + _side * STEPS[mini(_near, STEPS.size() - 1)]
		var p := f.flat(hill.position).lerp(to, minf(dt * 0.9, 1.0)) as Vector2
		_stand(p)
		hill.rotation.y = atan2(_side.x, _side.y) + PI
		return
	_near = -1
	if q.is_empty(): return
	var at_ := OldTales.where(w, q)
	_stand(at_)
	var way: Vector2 = at_.direction_to(w.s.setts[q.at].pos)
	hill.rotation.y = atan2(way.x, way.y)
func tread() -> void: # in the night that you sit up
	var w: World = f.world
	var q := OldTales.on(w, "tenant")
	if q.is_empty() and _near < 0: return
	if hill == null or not is_instance_valid(hill):
		hill = _build(hash([w.s.seed, "tenant"]))
		f.outdoors.add_child(hill)
	if _near < 0:
		_side = f.occasion.here.direction_to(q.pos) if q.pos.distance_to(f.occasion.here) > 5.0 else Vector2(sin(f.occasion.yaw), cos(f.occasion.yaw))
		var ahead := Vector2(sin(f.occasion.yaw), cos(f.occasion.yaw)) # where whoever is by the fire can see it come
		if _side.dot(-ahead) < 0.2: _side = (-ahead).rotated(0.25)
		_stand(f.occasion.here + _side * 300.0)
	_near += 1
	_thud(hill.position, 1.0)
func home() -> void: if hill and is_instance_valid(hill): _out = 0.01
func _thud(p: Vector3, loud: float) -> void:
	var far: float = p.distance_to(f.player.position)
	if far > 700.0: return
	f.soundscape.call_out("ram", p, loud, 900.0)
	f.player.shake = maxf(f.player.shake, loud * clampf(1.0 - far / 700.0, 0.0, 1.0) * 0.9)

static func _build(sd: int) -> Node3D: # a hill, with a wood in its hair. It has slept in its clothes
	var r := RandomNumberGenerator.new()
	r.seed = sd
	var grass := Color("#5d6b41")
	var earth := Color("#6a5a45")
	var rock := Color("#79746a")
	var root := Node3D.new()
	var b := MB.new()
	b.ball(Vector3(0, 33, 0), 21.0, grass, 0.78, 13) # the ridge of its back
	b.ball(Vector3(0, 26, 1.5), 17.5, earth, 0.72, 11)
	b.ball(Vector3(-9, 41, -2), 10.5, grass.darkened(0.08), 0.7, 9)
	b.ball(Vector3(9, 41, -2), 10.5, grass.lightened(0.04), 0.7, 9)
	b.ball(Vector3(0, 52, 5), 8.6, grass.darkened(0.04), 0.95, 11) # what it is feeling its way with
	b.ball(Vector3(0, 49.5, 9.4), 5.4, earth.lightened(0.05), 0.75, 9)
	for x: float in [-2.7, 2.7]: b.ball(Vector3(x, 52.6, 12.2), 1.15, Color("#1d1a16"), 0.5, 7) # shut, or nearly
	for i in 26: # stones that have worked their way out
		var a := r.randf() * TAU
		var k := r.randf_range(0.2, 1.0)
		b.ball(Vector3(cos(a) * 19.0 * k, 33 + 15.0 * sqrt(maxf(1.0 - k * k, 0.0)), sin(a) * 19.0 * k), r.randf_range(0.9, 2.6), rock.darkened(r.randf() * 0.15), 0.7, 5)
	for i in 74: # and the wood
		var a := r.randf() * TAU
		var on_head := i < 30
		var k := sqrt(r.randf()) * (0.86 if on_head else 0.9)
		var o := Vector3(0, 52, 5) if on_head else Vector3(0, 33, 0)
		var wide := 8.6 if on_head else 21.0
		var p := o + Vector3(cos(a) * wide * k, wide * (0.95 if on_head else 0.78) * sqrt(1.0 - k * k) - 0.8, sin(a) * wide * k)
		if p.z > 11.0 and on_head: continue
		var tall := r.randf_range(4.0, 7.4)
		b.cyl(p, 0.28, 0.2, tall * 0.4, Color("#5a4632"), 5)
		for n in 3: b.cyl(p + Vector3.UP * tall * (0.24 + n * 0.22), (1.75 - n * 0.42) * tall / 6.0, 0.1, tall * 0.36, Color("#39502f").lightened(r.randf() * 0.1), 7)
	for i in 9: b.cyl(Vector3(r.randf_range(-12, 12), 16.5 - r.randf() * 4.0, r.randf_range(-8, 9)), 0.12, 0.35, r.randf_range(4.0, 9.0), earth.darkened(0.3), 4) # roots
	root.add_child(b.node())
	var moon := OmniLight3D.new()
	moon.name = "pale"
	moon.position = Vector3(-22, 74, 52)
	moon.omni_range = 105.0
	moon.omni_attenuation = 0.6
	moon.light_color = Color("#a9c2d6")
	moon.light_energy = 2.6
	root.add_child(moon)
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var leg := MB.new()
		leg.cyl(Vector3(0, -21, 0), 6.4, 7.6, 22.0, earth.darkened(0.05), 9)
		leg.ball(Vector3(0, -19.6, 2.6), 7.4, rock, 0.42, 9)
		for k in 6: leg.ball(Vector3(sin(k * 1.1) * 6.4, -17.0 + k * 2.7, cos(k * 1.1) * 6.4), 1.5, rock.darkened(0.1), 0.8, 5)
		var n := Node3D.new()
		n.name = "leg%d" % i
		n.position = Vector3(8.8 * s, 23, 0)
		n.add_child(leg.node())
		root.add_child(n)
		var arm := MB.new()
		arm.cyl(Vector3(0, -24, 0), 3.4, 5.4, 24.0, grass.darkened(0.12), 8)
		arm.ball(Vector3(0, -25.5, 0), 5.0, earth, 0.8, 8)
		for k in 4: arm.cyl(Vector3(-3.0 + k * 2.0, -33.0, 0.6), 0.9, 1.3, 6.5, earth.darkened(0.08), 6)
		var m := Node3D.new()
		m.name = "arm%d" % i
		m.position = Vector3(18.0 * s, 40, 3)
		m.rotation.z = 0.10 * s
		m.add_child(arm.node())
		root.add_child(m)
	return root

# ---------------------------------------------------------------- the eighth night
func _hunt() -> void:
	var w: World = f.world
	var q := OldTales.on(w, "hunt")
	if q.is_empty(): return _gone()
	if q.get("caught", false):
		if not q.get("put", false) and f.live == null and not f.player.dead and not f.talk.on():
			q["put"] = true
			_carry_off(q)
		return _gone()
	if not q.get("yours", false) or not OldTales.dark_night(w, q): return _gone()
	if w.s.hour > q.next - 0.7:
		if not riders.is_empty(): _dawn(q)
		return
	if q.get("heard", -1.0) != q.next:
		q["heard"] = q.next
		G.say("There is no moon tonight. A long way off, somebody is saddling up. *Find a river.*", Color.THISTLE)
	if riders.is_empty() and q.get("ridden", -1.0) != q.next and w.s.hour > q.next - 7.0 and f.live == null and not f.player.dead: _ride(q)
func _gone() -> void:
	for a in riders: if is_instance_valid(a) and not a.dead: f.remove(a)
	riders = []
func _ride(_q: Dictionary) -> void: # in one straight line
	var me: Vector2 = f.flat(f.player.position)
	var from := Vector2.from_angle(randf() * TAU)
	for i in RIDERS:
		var p := me + from * 135.0 + from.orthogonal() * (i - RIDERS / 2) * 9.0
		var a: Actor = f.spawn("militia", -1, f.at(p))
		Cast.dress(a, {"age": 45, "cut": "short", "coat": "#c9d2da", "trim": "#8d98a4", "hat": ["hood", "old", "hood"][i % 3]})
		a.saddle(Models.person("horse", Color("#dfe5ea"), Color("#aab6c2"), "", i % 2))
		a.calm = true
		a.slot = 1
		a.stride = 12.6 + (i % 3) * 0.7
		a.set_meta("rides", true)
		for g in a.find_children("*", "GeometryInstance3D", true, false): g.transparency = 0.34
		riders.append(a)
	_wet = 0.0
	_held = 0.0
	_bank = Vector2.INF
	f.soundscape.call_out("recall", f.at(me + from * 130.0), 0.9, 500.0)
	G.say("They have come over the hill. They are not hurrying. *Run.*", Color.ORANGE_RED)
func _chase(dt: float) -> void:
	riders = riders.filter(func(a): return is_instance_valid(a) and not a.dead)
	if riders.is_empty() or f.dungeon or f.player.dead: return _gone()
	var w: World = f.world
	var me: Vector2 = f.flat(f.player.position)
	var by_water: bool = not f.land.river_at(me, 5.0).is_empty()
	if by_water and (_bank == Vector2.INF or _bank.distance_to(me) > DRY):
		_wet += dt
		if _wet > WET:
			_bank = me
			_wet = 0.0
			G.say("They have got down, and are taking off their boots. *Somewhere else. Quickly.*", Color.ORANGE_RED)
	elif not by_water: _wet = maxf(_wet - dt * 0.25, 0.0)
	var safe: bool = by_water and _bank == Vector2.INF or by_water and _bank.distance_to(me) > DRY
	var bare: bool = Relics.worn(w).is_empty() # nothing for them to hear
	var close := 0
	for i in riders.size():
		var a: Actor = riders[i]
		var p: Vector2 = f.flat(a.position)
		var far := p.distance_to(me)
		var to := me + Vector2.from_angle(i * TAU / RIDERS) * (1.2 if far < 26.0 else 7.0)
		if safe: to = me + (p - me).normalized().rotated(0.12) * 15.0 # up and down the bank
		elif bare and far > 42.0: to = p + (me - p).rotated(sin(w.s.hour * 9.0 + i) * 1.3).normalized() * 30.0
		a.post = f.at(to)
		if far < 2.9 and not safe: close += 1
		if far > 260.0: # there is always one in front of you
			a.position = f.at(me + (p - me).normalized().rotated(1.1) * 150.0)
	_hoof -= dt
	if _hoof <= 0.0:
		_hoof = 0.22
		var a: Actor = riders[randi() % riders.size()]
		f.soundscape.call_out("hoof", a.position, 0.8, 160.0)
	_held = maxf(_held + dt * (1.0 if close > 0 else -0.6), 0.0)
	if close > 0 and _held > 1.6:
		_gone()
		Destinies.did(OldTales.on(w, "hunt"), "caught")
func _dawn(q: Dictionary) -> void:
	for a in riders: if is_instance_valid(a): a.hands = "wave"
	q["ridden"] = q.next
	Destinies.did(q, "night")
	var them := riders
	riders = []
	f.get_tree().create_timer(3.0).timeout.connect(func() -> void: for a in them: if is_instance_valid(a) and is_instance_valid(f): f.remove(a))
func _carry_off(q: Dictionary) -> void: # you do not remember the road
	Curtain.over(G.ui, "Somebody has taken your boots off, quite gently", func() -> void:
		G.pass_time(fposmod(9.0 - fmod(f.world.s.hour, 24.0), 24.0))
		f.place_player(q.bay + Vector2(9.0, 0.0))
		G.hero.hp = G.hero.st("max_hp")
		G.say("There is a village with a small harbour, and no name. You can smell onions.", Color.WHEAT))

# ---------------------------------------------------------------- things that are only in these
func acts(o: Occasion) -> Dictionary:
	return {"tread": tread, "rise": func() -> void: for a in o.rest: if is_instance_valid(a) and a.hands == "kneel": a.hands = "",
		"home": home}
static func prop(b: MB, x: Array, p: Vector3, y: float) -> bool:
	var t := Basis(Vector3.UP, y)
	match x[0]:
		"pot": # iron, and round, with a handle at each side
			var q: Vector3 = p + Vector3.UP * float(x[4] if x.size() > 4 else 0.36)
			b.cyl(q, 0.15, 0.24, 0.12, Color("#3a3b3d"), 11)
			b.cyl(q + Vector3.UP * 0.12, 0.24, 0.21, 0.16, Color("#434548"), 11)
			b.cyl(q + Vector3.UP * 0.275, 0.18, 0.18, 0.015, Color("#8a6a42"), 11)
			for s: float in [-1.0, 1.0]: b.box(q + t * Vector3(0.27 * s, 0.17, 0), Vector3(0.09, 0.03, 0.14), Color("#303133"), Vector3(0, y, 0))
			if x.size() <= 4: for k in 3: b.cyl(p + Vector3(sin(k * TAU / 3.0) * 0.42, 0, cos(k * TAU / 3.0) * 0.42), 0.02, 0.02, 1.15, Color("#3a3b3d"), 4, Vector3(-cos(k * TAU / 3.0) * 0.36, 0, sin(k * TAU / 3.0) * 0.36))
		"net": # over two poles, to dry
			for s: float in [-1.0, 1.0]: b.cyl(p + t * Vector3(1.5 * s, 0, 0), 0.05, 0.04, 1.8, Color("#6b563c"), 6)
			for i in 11: b.box(p + t * Vector3(-1.4 + i * 0.28, 1.05 + absf(i - 5) * 0.035, 0.0), Vector3(0.018, 1.15, 0.018), Color("#a59873"), Vector3(0.10, y, 0.0))
			for i in 6: b.box(p + t * Vector3(0, 0.52 + i * 0.21, 0.0), Vector3(2.9, 0.018, 0.018), Color("#a59873"), Vector3(0, y, 0))
			for i in 5: b.ball(p + t * Vector3(-1.2 + i * 0.6, 0.46, 0.03), 0.07, Color("#b97f4a"), 0.0, 6)
		"raft": # logs, and she goes up a little, and down a little
			for i in 13: b.cyl(p + t * Vector3(-4.4, 0.05, -3.0 + i * 0.5), 0.22, 0.2, 8.8, Color("#7d6343").darkened((i % 3) * 0.06), 7, Vector3(0, 0, -PI * 0.5).rotated(Vector3.UP, 0.0) if y == 0.0 else Vector3(0, y, -PI * 0.5))
			for s: float in [-1.0, 1.0]: b.box(p + t * Vector3(3.4 * s, 0.27, 0), Vector3(0.24, 0.10, 6.2), Color("#5a4632"), Vector3(0, y, 0))
			b.cyl(p + t * Vector3(-3.9, 0.2, -2.7), 0.07, 0.06, 1.0, Color("#5a4632"), 6)
			b.cyl(p + t * Vector3(3.9, 0.2, 2.7), 0.07, 0.06, 1.0, Color("#5a4632"), 6)
		"badchair": # it is a very bad chair
			b.box(p + Vector3.UP * 0.44, Vector3(0.52, 0.05, 0.44), Color("#9a7a50"), Vector3(0.0, y, 0.10))
			for q: Array in [[-0.2, -0.17, 0.42, 0.10], [0.22, -0.15, 0.46, -0.14], [-0.17, 0.19, 0.45, 0.0], [0.2, 0.17, 0.36, 0.22]]: b.box(p + t * Vector3(q[0], q[2] * 0.5, q[1]), Vector3(0.055, q[2], 0.05), Color("#7d5f3c"), Vector3(0, y, q[3]))
			b.box(p + t * Vector3(-0.17, 0.78, 0.2), Vector3(0.05, 0.72, 0.05), Color("#7d5f3c"), Vector3(0.12, y, 0.12))
			b.box(p + t * Vector3(0.2, 0.70, 0.2), Vector3(0.05, 0.56, 0.05), Color("#7d5f3c"), Vector3(0.05, y, -0.06))
			b.box(p + t * Vector3(0.0, 0.98, 0.22), Vector3(0.56, 0.12, 0.04), Color("#9a7a50"), Vector3(0, y, -0.18))
		_: return false
	return true
