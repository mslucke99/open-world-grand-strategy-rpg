class_name GreatLive extends RefCounted
## The great defence of a city, when you are there for it. See Great. `felt` is 1, or a good deal less if they had thought of something.
var L: LiveBattle
var f: Node3D
var t: Dictionary
var town: Town
var kind := ""
var felt := 1.0
var on := 0.0                # seconds since it woke
var gate: Vector3
var out: Vector3             # from the gate, away from the town
var node: Node3D
var hits := 0                # how often it did something, for the tests
var singing := true
var _next := 2.0
var _duel := {}              # who is being fought: actor id -> [who has them, until]
var _beam: Node3D
var _drop := Vector3.INF
var _said := false

func _init(live: LiveBattle) -> void:
	L = live
	f = L.f
	t = G.world.s.setts[L.b.sid]
	town = f.towns[t.id]
	kind = t.theme
	gate = town.gates[t.siege.front]
	out = (gate - town._org).slide(Vector3.UP).normalized()
	felt = 0.4 if Great.answered(t) else 1.0
	node = Node3D.new()
	f.outdoors.add_child(node)
	G.say("%s! %s" % [Posts.cap(Great.about(t).name), Great.about(t).live], Color("#f1c27a"))
	Sfx.play("boom")
	match kind:
		"fire": _coals()
		"frost": _glass()
		"storm": _next = 4.0

func clear() -> void:
	if is_instance_valid(node): node.queue_free()

func foes() -> Array: # everybody outside who can be got at
	var l: Array = L.units[0].filter(func(u): return is_instance_valid(u) and not u.dead)
	if L.my_side == 0 and not f.player.dead: l.append(f.player)
	return l
func _far(u: Actor) -> float: return Vector2(u.position.x - town._org.x, u.position.z - town._org.z).length() - town.wall_r # beyond the wall, or inside it
func _hurt(u: Actor, by: float, skill: String, o := {}) -> void:
	hits += 1
	f.hit(null, u, by * felt * (0.55 if u.is_player else 1.0), skill, o)

func tick(dt: float) -> void:
	on += dt
	_next -= dt
	if not _said and on > 5.0:
		_said = true
		var c: String = L._captain_army(0).get("commander", "")
		if felt < 1.0 and c != "": f.talk.remark(c, Great.about(t).answer)
		else: f.talk.aside(Great.about(t).about)
	match kind:
		"blade":
			if _next <= 0.0:
				_next = 1.6
				f.fx_ring(gate, 20.0, DB.COLORS.blade)
		"great": _swing(dt)
		"archery":
			f.player.veil = maxf(f.player.veil - dt * 3.0 * felt, 0.0) if L.my_side == 0 else f.player.veil
			if _next <= 0.0:
				_next = 3.5 / felt
				var l := foes()
				l.sort_custom(func(a, b): return a.position.distance_squared_to(gate) < b.position.distance_squared_to(gate))
				for u in l.slice(0, 4):
					u.status["mark"] = 5.0
					hits += 1
					f.fx_beam(town._org + town.ramparts.lamps[t.siege.front].pos, u.chest(), DB.COLORS.archery)
		"bulwark":
			if _next <= 0.0:
				_next = 7.0
				var q: int = t.siege.front
				var here: Vector3 = town._org + town.ramparts.spans[q].pos
				var kept: bool = foes().any(func(u): return u.position.distance_squared_to(here) < 40.0) # it will not shut on anybody
				if t.fort.walls[q] < 1.0 and not kept:
					t.fort.walls[q] = minf(t.fort.walls[q] + 0.09 * felt, 1.0)
					hits += 1
					f.sound("boom", here)
					f.fx_ball(here, 2.0, Color(0.6, 0.57, 0.5))
		"fire":
			if _next <= 0.0:
				_next = 0.5
				for u in foes(): if absf(_far(u) - 10.0) < 2.4 and _facing(u) and not _sanded(u.position): _hurt(u, 9.0, "fire", {"dot": true})
		"frost":
			if _next <= 0.0:
				_next = 0.4
				for u in foes(): if _far(u) > 0.5 and _far(u) < 17.0 and _facing(u):
					u.chill = maxf(u.chill, 4.0 * felt)
					hits += 1
		"storm":
			if _next <= 0.0: _thunder()
		"faith": _sing(dt)
		"shadow": _streets()
		"command":
			if _next <= 0.0:
				_next = 16.0
				Sfx.play("command")
				L._wave[1] = minf(L._wave[1], L.age) # the next squad is already on its way
				L.shock(1, gate, 90.0, 0.05 * felt)
				hits += 1

func _facing(u: Actor) -> bool: return (u.position - town._org).slide(Vector3.UP).normalized().dot(out) > 0.5

## A blow at the gate, in the Narrow Place: only the one who has them can strike them.
func blow(att: Actor, tgt: Actor) -> float:
	if kind != "blade" or tgt.position.distance_squared_to(gate) > 400.0 or att.position.distance_squared_to(tgt.position) > 60.0: return 1.0
	var now := Time.get_ticks_msec() * 0.001
	var q: Array = _duel.get(tgt.get_instance_id(), [0, 0.0])
	if q[1] < now or q[0] == att.get_instance_id():
		_duel[tgt.get_instance_id()] = [att.get_instance_id(), now + 3.0]
		return 1.0
	hits += 1
	return 1.0 - felt

# ---------------------------------------------------------------- what they look like
func _coals() -> void:
	var b := MB.new()
	var r := RandomNumberGenerator.new()
	r.seed = t.id
	var from := atan2(out.z, out.x)
	for i in 260:
		var a := from + r.randf_range(-1.05, 1.05)
		var p: Vector3 = town._org + Vector3(cos(a), 0, sin(a)) * (town.wall_r + 10.0 + r.randf_range(-2.2, 2.2))
		if _sanded(p): continue
		var at: Vector3 = f.at(f.flat(p))
		b.surface(Dressing.pane()).ball(at + Vector3.UP * 0.05, r.randf_range(0.18, 0.55), Color("#d8541c").lerp(Color("#f2a13a"), r.randf()), 0.45, 5)
	node.add_child(b.node())
	for i in 11:
		var a := from + (i - 5) * 0.2
		var p: Vector3 = town._org + Vector3(cos(a), 0, sin(a)) * (town.wall_r + 10.0)
		if _sanded(p): continue
		f.ambience.flame(node, f.at(f.flat(p)), 1.5)
		if i % 3 == 0:
			var l := OmniLight3D.new()
			l.position = f.at(f.flat(p)) + Vector3.UP * 2.0
			l.light_color = Color(1.0, 0.45, 0.18)
			l.omni_range = 20.0
			l.light_energy = 2.2
			node.add_child(l)
func _sanded(p: Vector3) -> bool: # where somebody has emptied their sacks
	return felt < 1.0 and absf((p - gate).slide(Vector3.UP).dot(out.cross(Vector3.UP))) < 5.0

func _glass() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var from := atan2(out.z, out.x)
	var at := func(i: int, k: int) -> Vector3:
		var a := from + (i - 20) * 0.052
		var p: Vector3 = town._org + Vector3(cos(a), 0, sin(a)) * (town.wall_r + 1.2 + k * 4.0)
		return f.at(f.flat(p)) + Vector3.UP * 0.12
	for i in 40: for k in 4:
		for v in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
			st.set_normal(Vector3.UP)
			st.add_vertex(at.call(i + v[0], k + v[1]))
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.72, 0.88, 0.96, 0.62)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.04
	mat.metallic = 0.35
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.material_override = mat
	node.add_child(m)
	if felt == 1.0: t.siege.works["ladders"] = 0.0 # off they go

func _thunder() -> void: # the most iron, in the highest place
	_next = randf_range(5.0, 8.0) / felt
	Sfx.play("thunder")
	var all: Array = f.near(gate, 55.0).filter(func(u): return not u.dead and not u.calm)
	if all.is_empty(): return
	var u: Actor = all[0] # it does not ask whose side they are on
	var most := -INF
	for x in all:
		var iron: float = x.armor + x.position.y * 6.0 + randf() * 25.0
		if iron > most:
			most = iron
			u = x
	if randf() < 0.12:
		Siege.quench(G.world, t, t.siege.front, 0.25)
		f.fx_beam(town._org + town.ramparts.lamps[t.siege.front].pos + Vector3.UP * 60.0, town._org + town.ramparts.lamps[t.siege.front].pos, Color("#cfe4ff"))
		return
	f.fx_beam(u.position + Vector3.UP * 70.0, u.position, Color("#cfe4ff"))
	f.fx_ring(u.position, 3.0, Color("#cfe4ff"))
	for x in f.near(u.position, 3.0): if not x.dead and not x.calm: _hurt(x, 55.0, "storm", {"stagger": 0.6})

func _swing(dt: float) -> void: # a beam the size of a ship
	if _drop == Vector3.INF:
		if _next > 0.0 or hits >= (2 if felt == 1.0 else 1): return
		var l := foes().filter(func(u): return _far(u) > -1.0 and _far(u) < 16.0)
		if l.is_empty():
			_next = 1.0
			return
		_drop = l[randi() % l.size()].position
		for x in town.ramparts.ladders: if x.kind == "tower": _drop = f.at(f.flat(town._org + x.foot))
		_next = 3.2
		f.sound("clang", _drop)
		f.fx_ring(_drop, 6.0, Color("#e0a040"))
		var way := (_drop - town._org).slide(Vector3.UP).normalized()
		var b := MB.new()
		b.box(Vector3(0, 0, -9.0), Vector3(1.5, 1.5, 20.0), Models.WOOD.darkened(0.1))
		for i in 6: b.box(Vector3(0, 0, -1.0 - i * 3.2), Vector3(1.66, 1.66, 0.35), Models.STEEL.darkened(0.4))
		b.box(Vector3(0, -0.6, -18.6), Vector3(2.6, 2.8, 2.8), Color("#7d786c"))
		_beam = b.node()
		node.add_child(_beam)
		_beam.position = town._org + way * (town.wall_r - 1.0) + Vector3.UP * (town.ramparts.h + 5.0)
		_beam.rotation = Vector3(1.15, atan2(-way.x, -way.z), 0)
		return
	var k := 1.0 - _next / 3.2
	if is_instance_valid(_beam): _beam.rotation.x = lerpf(1.15, 1.3, minf(k * 1.4, 1.0)) if k < 0.86 else lerpf(1.3, -0.42, (k - 0.86) / 0.14)
	if _next <= 0.0:
		f.sound("boom", _drop)
		f.fx_ring(_drop, 7.0, Color("#c8b48a"))
		for u in f.near(_drop, 6.0): if not u.dead and f.foes(u.side, t.owner): f.hit(null, u, 130.0 * (0.5 if u.is_player else 1.0), "great", {"stagger": 1.2})
		for x in ["tower", "ladders", "ram"]: if L.b.get("phase", 0) <= 1 and t.siege.works.get(x, 0.0) > 0.0 and felt == 1.0:
			t.siege.works[x] = 0.0
			break
		hits += 1
		_drop = Vector3.INF
		_next = 34.0 # it has to be wound back
		var old := _beam
		f.get_tree().create_timer(4.0).timeout.connect(func(): if is_instance_valid(old): old.queue_free())

func _sing(_dt: float) -> void: # the sill, while there is breath
	if _next <= 0.0:
		singing = not singing
		_next = (20.0 if singing else 7.0) if felt == 1.0 else (12.0 if singing else 12.0)
		if singing:
			Sfx.play("faith")
			f.fx_ring(gate, 6.0, DB.COLORS.faith)
		else: f.talk.aside("They stop, for breath.")
	for d in town.ramparts.doors: d.ajar = 2.0 # all of them, wide open
	if not singing: return
	for u in foes():
		var far := _far(u)
		if far > 1.5 or far < -7.0: continue
		var way: Vector3 = (u.position - town._org).slide(Vector3.UP).normalized()
		u.position += way * minf(1.7 - far, 0.35)
		u.position.y = f.ground(u.position.x, u.position.z)
		hits += 1

func _streets() -> void:
	if _next > 0.0: return
	_next = 9.0 / felt
	var l := foes().filter(func(u): return _far(u) < -12.0 and not u.is_player)
	l.shuffle()
	for u in l.slice(0, 3): # they turned left
		var g: Vector3 = town.gates[(t.siege.front + 1 + randi() % 3) % 4]
		u.position = f.at(f.flat(g + (town._org - g).slide(Vector3.UP).normalized() * 9.0))
		u.target = null
		hits += 1
	var p: Player = f.player
	if L.my_side == 0 and not p.dead and _far(p) < -14.0 and f.near(p.position, 11.0).filter(func(u): return not u.dead and not u.calm and f.foes(u.side, p.side)).is_empty() and randf() < 0.5 * felt:
		p.position = f.at(f.flat(gate - out * 9.0))
		f.talk.aside("You turn left. You have come out by the gate you came in at.")
