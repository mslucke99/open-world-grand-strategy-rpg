class_name OldArts extends RefCounted
## What the crew could do before anybody was afraid of it. There is one for each book, and you learn it on the night the book was about: see TenNights.
## Most of them hurt nobody. They are ordinary abilities to everything else in the game: kind "old", and i = DB.OLD_ART.
const BREATH := 2.6          # how long everybody stops, for one bell
const AWAY := 13.0           # how far off you have to go before your coming back means anything
const NOBODY := ["bones", "skeleton", "wraith", "spider", "wolf", "troll"]
var f: Node3D
var struck := false          # the first blow out of nowhere has been dealt
var _floes: Array = []       # [{p, y, r, t, n}] ice that was not there a moment ago. p is on the map
var _held: Array = []        # who is waiting for you
var _went := false
var _glow: OmniLight3D
var _t := 0.0

func _init(field: Node3D) -> void: f = field

static func anybody(a: Actor) -> bool: return a.brain == null and not a.d.get("beast", false) and not a.type in NOBODY and not a.d.look in NOBODY

func use(id: String, a: Dictionary) -> void:
	var p: Player = f.player
	var col: Color = DB.COLORS[a.skill]
	var rad: float = a.get("radius", 0.0) * (1.0 + p.hero.st("aoe"))
	var yours: Array = f.near(p.position, rad).filter(func(e): return e != p and e.side == p.side and not e.calm)
	var them: Array = f.near(p.position, rad).filter(func(e): return e != p and f.hostile(p, e))
	f.fx_ring(p.position, maxf(rad, 2.5), col)
	match id:
		"carefulcut": _give([p], id, a, {"f_careful": 1, "dmg_all": 0.2})
		"takeweight":
			_give([p] + yours, id, a, {"f_weight": 1})
			_gate()
			p.shake = 0.6
		"longlook": _look_at(a)
		"standdoor":
			_give([p], id, a, {"f_door": 1, "armor": 120, "move": -0.85})
			p.taunt = a.dur
			p.vel = Vector3.ZERO
		"keepitin": _give([p], id, a, {"f_ember": 1, "f_ignite_blade": 1, "f_ignite_arrows": 1, "dmg_fire": 0.25})
		"safeice":
			_give([p], id, a, {"f_ice": 1})
			_lay(true)
		"answering":
			f.crossing._note(0, 0.6)
			for e in them: e.stagger = maxf(e.stagger, BREATH * (0.4 if e.boss else 1.0))
		"sayit":
			_give([p] + yours, id, a, {"f_brave": 1, "hp_regen": 5, "armor": 20})
			if f.live and f.live.my_side >= 0: for u in f.live.units[f.live.my_side]:
				if not is_instance_valid(u) or u.dead or u.position.distance_to(p.position) > rad: continue
				u.nerve = 0.95
				u.mood = Morale.mood(u.nerve)
				u.expires = -1.0 if u.leader == null else u.expires
		"nothere":
			struck = false
			p.veil = a.dur
			_give([p], id, a, {"f_unseen": 1, "move": 0.15})
			for e in f.actors: if e.target == p: e.target = null
		"waitforme":
			_give(yours, id, a, {"f_wait": 1, "armor": 60})
			_held = yours.duplicate()
			_went = false
			for e in yours: if e.leader == p: e.obey("hold", e.position)
			if yours.is_empty(): G.say("You say it. There is nobody here to wait.", Color.GRAY)
	p.hero.gain(a.skill, 9.0 + yours.size() * 1.5, G.world)

func _give(who: Array, id: String, a: Dictionary, mods: Dictionary) -> void:
	for e in who:
		e.buffs = e.buffs.filter(func(b): return b.get("id", "") != id)
		e.buffs.append({"mods": mods, "t": a.dur, "id": id})
func _look_at(a: Dictionary) -> void: # whoever is nearest to where you are looking, at any distance
	var o: Vector3 = f.player.cam.position
	var v: Vector3 = -f.player.cam.basis.z
	var best: Actor = null
	var bd := 0.12
	for e in f.actors:
		if e.dead or e.calm or not f.hostile(f.player, e) or e.position.distance_to(o) > a.range: continue
		var off := v.angle_to(e.chest() - o)
		if off < bd:
			bd = off
			best = e
	if best == null: return G.say("There is nobody there. You go on looking, to be sure of it.", Color.GRAY)
	best.status["mark"] = a.dur
	f.player.target = best
	f.fx_ring(best.position, 2.4, DB.COLORS.archery)
func _gate() -> void: # it is only another thing that somebody has to hold up
	var p: Player = f.player
	for sid in f.towns:
		var r: Ramparts = f.towns[sid].ramparts
		if r == null: continue
		var t: Dictionary = f.towns[sid].t
		for q in r.doors.size():
			var d: Dictionary = r.doors[q]
			if not d.shut or p.position.distance_to(f.towns[sid]._org + d.pos) > 9.0: continue
			if not f.world.at_war(p.side, t.owner): d.ajar = 9.0
			elif f.live and f.live.staged() and f.live.b.sid == sid and f.live.b.get("phase", 0) == 1 and f.live.my_side == 0:
				t.fort.gates[q] = maxf(t.fort.gates[q] - 0.5, 0.0)
				G.say("You get your back under the gate of %s, and stand up." % t.name, DB.COLORS.great)
				f.sound("boom", f.towns[sid]._org + d.pos)

# ---------------------------------------------------------------- while they last
func tick(dt: float) -> void:
	var p: Player = f.player
	_t -= dt
	if p.mod("f_door") > 0.0: for e in f.near(p.position, 3.6): if e != p and not e.calm and not e.mounted and f.hostile(p, e): # nothing comes past
		var out: Vector3 = (e.position - p.position) * Vector3(1, 0, 1)
		out = out.normalized() * 2.1 if out.length() > 0.05 else Vector3.BACK
		if e.position.distance_to(p.position) < 2.1: e.position = f.resolve(Vector3(p.position.x + out.x, e.position.y, p.position.z + out.z), e.radius)
	_ember(p.mod("f_ember") > 0.0)
	if _t <= 0.0:
		_t = 0.2
		if p.mod("f_ice") > 0.0: _lay(false)
		_waiting()
		for e in f.actors: if not e.dead and e.mod("f_weight") > 0.0: e.stagger = 0.0
	for q in _floes: q.t -= dt
	for q in _floes.filter(func(k): return k.t <= 0.0): if is_instance_valid(q.n): q.n.queue_free()
	_floes = _floes.filter(func(k): return k.t > 0.0)
	for q in _floes: if is_instance_valid(q.n):
		q.n.position = f.scene(q.p, q.y)
		q.n.scale = Vector3.ONE * minf(q.t, 1.0)

func _ember(on_: bool) -> void:
	if on_ and not is_instance_valid(_glow):
		_glow = OmniLight3D.new()
		_glow.light_color = Color(1.0, 0.58, 0.26)
		_glow.omni_range = 11.0
		_glow.light_energy = 2.4
		f.player.add_child(_glow)
		_glow.position = Vector3(0.45, 1.1, -0.4)
	elif not on_ and is_instance_valid(_glow): _glow.queue_free()
	if on_: f.player.chill = 0.0
func _waiting() -> void:
	_held = _held.filter(func(e): return is_instance_valid(e) and not e.dead and e.mod("f_wait") > 0.0)
	if _held.is_empty(): return
	for e in _held: if e.in_battle: e.nerve = maxf(e.nerve, 0.7)
	var gap: float = _held.map(func(e): return e.position.distance_to(f.player.position)).min()
	if gap > AWAY: _went = true
	elif _went and gap < 5.0: # and there you are
		for e in _held:
			f.heal(e, e.max_hp * 0.4)
			e.buffs = e.buffs.filter(func(b): return b.get("id", "") != "waitforme")
			if e.leader == f.player: e.obey("with", e.position)
		f.fx_ring(f.player.position, 9.0, DB.COLORS.command)
		G.say("They held. Nobody says anything about it.", DB.COLORS.command)
		_held = []

# ---------------------------------------------------------------- ice
const SEA := 0.03
func icy(p: Vector2) -> bool: return _floes.any(func(q): return q.p.distance_to(p) < q.r)
func top(p: Vector2) -> float: # how high the ice is there
	for q in _floes: if q.p.distance_to(p) < q.r: return q.y
	return -INF
func _water(p: Vector2) -> float: # where the top of the water is, if there is any
	var stream: Dictionary = f.land.water_at(p)
	if not stream.is_empty(): return stream.level
	var ground: float = f.land.ground(p.x, p.y)
	return SEA if ground < -0.05 else -INF
func _lay(first: bool) -> void:
	if f.dungeon or f.live and f.player.mounted: return
	var me: Vector2 = f.flat(f.player.position)
	var ahead := Vector2(f.player.vel.x, f.player.vel.z).limit_length(4.0) * 0.55
	for p in [me, me + ahead, me + ahead * 2.0] if first or ahead.length() > 0.3 else [me]:
		var y := _water(p)
		if y == -INF or _floes.any(func(q): return q.p.distance_to(p) < 1.5): 
			for q in _floes: if q.p.distance_to(p) < 1.5: q.t = maxf(q.t, 14.0)
			continue
		var m := MB.new()
		m.cyl(Vector3(0, -0.10, 0), 2.7, 2.6, 0.10, Color("#cfe4ee"), 9, Vector3(0, randf() * 3.0, 0))
		for k in 3: m.box(Vector3(0, 0.005, 0), Vector3(randf_range(2.0, 4.2), 0.01, 0.04), Color("#8fb2c4"), Vector3(0, randf() * PI, 0))
		var n := m.node()
		f.outdoors.add_child(n)
		_floes.append({"p": p, "y": y, "r": 2.7, "t": 14.0, "n": n})
		if _floes.size() % 3 == 1: f.sound("frost", f.player.position)

# ---------------------------------------------------------------- the careful cut
func sit_out(a: Actor, dt: float) -> void: # they have had enough, and they are quite all right
	a.dead_t += dt * 0.12
	a.moving = 0.0
	a.near_by = true
	a.hands = "sit"
	a.mien = "tired"
	a.gaze = Vector3.INF
	a.position.y = f.ground(a.position.x, a.position.z)
	a.animate(dt)
