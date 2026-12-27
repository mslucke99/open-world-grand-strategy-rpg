class_name Boss extends RefCounted
## One fighter with a plan. Everything it does is shown on the ground first. Phases end with an event, never by a lucky blow:
## a hit that would skip one leaves it staggered open instead. The same trick, over and over, stops working.
const TELL := [1.5, 0.9, 0.7, 0.55]     # seconds between the sign and the blow, by difficulty
const FOLLOW := [0.0, 0.35, 0.7, 1.0]   # how often a second blow comes on the heels of the first
const HABIT := [0.0, 0.35, 0.7, 1.0]    # how fast it learns which way you jump
const BODY := 2600.0
const BODY_LV := 960.0
const BLOW := 30.0
const BLOW_LV := 2.6
const EASE := [[1.0, 1.0], [1.0, 1.0], [0.9, 0.87], [0.83, 0.8]] # life and blows by difficulty: the setting already counts once on each side
const MOVES := {
	"slam": {"shape": "self", "r": 6.0, "dmg": 1.5, "tell": 1.0, "stagger": 0.7, "near": 5.0},
	"swing": {"shape": "cone", "r": 6.5, "arc": 0.25, "dmg": 1.15, "tell": 0.85, "near": 6.0},
	"stab": {"shape": "line", "r": 7.0, "w": 1.3, "dmg": 1.25, "tell": 0.75, "near": 6.5},
	"charge": {"shape": "line", "r": 17.0, "w": 2.1, "dmg": 1.4, "tell": 1.15, "stagger": 0.8, "far": 7.0, "moves": true},
	"throw": {"shape": "spot", "r": 3.4, "dmg": 1.2, "tell": 1.1, "far": 6.0},
	"storm": {"shape": "spots", "r": 3.2, "n": 6, "dmg": 1.1, "tell": 1.25},
	"ring": {"shape": "ring", "r": 13.0, "inner": 4.5, "dmg": 1.3, "tell": 1.2},
	"pull": {"shape": "self", "r": 9.0, "dmg": 0.5, "tell": 1.1, "pull": true, "next": "slam"}}
const KINDS := {
	"toll": {"name": "Old Toll, the bridge king", "hp": 1.0, "dmg": 1.0, "phases": 3, "size": 1.35, "sets": [["swing", "slam"], ["swing", "slam", "throw"], ["charge", "slam", "swing", "throw"]],
		"turn": ["\"Sixty years!\" He pulls a beam out of his own bridge.", "He kicks the ground up. It does not come down again."], "weak": "He always stops to pick up a coin"},
	"captain": {"name": "", "hp": 1.25, "phases": 2, "size": 1.0, "sets": [["swing", "stab"], ["charge", "swing", "stab", "slam"]], "turn": ["They throw the helmet away. \"Now properly.\""], "weak": ""},
	"orsane": {"name": "Marshal Orsane of the Old Host", "hp": 1.2, "dmg": 1.0, "phases": 3, "size": 1.25, "sets": [["swing", "stab"], ["slam", "charge", "swing"], ["stab", "charge", "ring", "swing"]],
		"turn": ["The shields go down. Behind them, somebody is still beating a drum.", "The drum has stopped. The whole rank stands and watches. Nobody else moves."], "weak": "The last order Ysmere gave: \"Until relieved.\""},
	"magister": {"name": "The Hollow Magister", "hp": 0.95, "dmg": 1.0, "phases": 3, "size": 1.0, "sets": [["throw", "ring"], ["storm", "ring", "pull"], ["stab", "swing", "throw"]],
		"turn": ["\"You were a better pupil than I hoped. Stop.\" The weather comes in.", "There is not much left. There is a tired person with a knife."], "weak": ""},
	"tide": {"name": "The Tidemother", "hp": 1.1, "dmg": 1.0, "phases": 3, "size": 1.1, "sets": [["ring", "stab"], ["storm", "pull", "ring"], ["storm", "charge", "swing", "ring"]],
		"turn": ["She begins to sing. The sand under you is wet, and was not.", "The third verse has no words. The boats have stopped burning to listen."], "weak": "The missing line of the song"},
	"double": {"name": "Somebody with your face", "hp": 0.9, "dmg": 1.0, "phases": 2, "size": 1.0, "sets": [["swing", "stab", "charge"], ["stab", "charge", "throw", "slam"]], "turn": ["\"I had it first,\" they say. They know what you are about to do."], "weak": ""}}

var a: Actor
var f: Node3D
var kind := ""
var def: Dictionary
var data := {}
var phase := 0
var phases := 1
var open := 0.0            # seconds left of being staggered open
var doing := {}            # the move under way: {k, t, at, dir, spots}
var rest := 1.5
var clock := 0.0
var tricks := {}           # what you have done to it lately -> [when, how often]
var habit := 0.0           # -1 you go left, 1 you go right
var mocked := 0.0          # seconds of being busy with something else
var immune := false
var heat := 0.0            # what it has taken in the last few seconds
var on_turn := Callable()  # (phase) when one ends
var on_end := Callable()   # (won) when it is beaten
var last := ""
var stats := {"moves": 0, "landed": 0}

static func raise(actor: Actor, what: String, more := {}) -> Boss:
	var b := Boss.new()
	b.a = actor
	b.f = actor.field
	b.kind = what
	b.def = KINDS[what]
	b.data = more
	actor.brain = b
	actor.boss = true
	var lv: float = G.hero.h.level
	if what == "captain": actor.max_hp *= b.def.hp # met in the middle of a battle: no time for a long one
	else:
		var ease: Array = EASE[G.world.s.diff]
		actor.max_hp = b.def.hp * (BODY + BODY_LV * lv) * ease[0]
		actor.dmg = b.def.dmg * (BLOW + BLOW_LV * lv) * ease[1]
	actor.hp = actor.max_hp
	if actor.title == "": actor.title = more.get("name", b.def.name)
	if b.def.size != 1.0: actor.scale_body(actor.model.scale.x * b.def.size)
	b.phases = maxi(int(b.def.phases) - (1 if G.world.s.diff == 0 else 0), 1)
	actor.aggro = 60.0
	return b

func diff() -> int: return clampi(G.world.s.diff, 0, 3)
func tell() -> float: return TELL[diff()]
func sets() -> Array: return def.sets[mini(phase, def.sets.size() - 1)]

## Called before a wound lands. Returns what is left of it.
func taken(amount: float, by: Actor, key: String) -> float:
	if immune: return 0.0
	if key != "": # the same trick again within twenty seconds
		var q: Array = tricks.get(key, [-99.0, 0])
		q = [clock, q[1] + 1 if clock - q[0] < 20.0 else 0]
		tricks[key] = q
		amount *= maxf(pow(0.85, q[1]), 0.4)
	amount /= 1.0 + heat / (a.max_hp * 0.05) # it is ready for a storm of blows: many hands and rich realms help less than they should
	if open > 0.0: amount *= 1.6
	if by and not by.is_player and by.leader and by.leader.is_player: amount *= 0.6 # a crowd changes the fight, it does not shorten it
	var floor_: float = a.max_hp * (1.0 - float(phase + 1) / phases)
	if phase < phases - 1 and a.hp - amount <= floor_:
		var over: float = amount - (a.hp - floor_)
		a.hp = floor_ + 1.0
		_turn(over)
		return 0.0
	heat += amount
	return amount

func _turn(over: float) -> void:
	phase += 1
	doing = {}
	open = 3.5
	heat = 0.0
	a.stagger = 0.0
	a.absorb = 0.0
	tricks.clear()
	f.fx_ring(a.position, 9.0, Color.GOLD)
	f.sound("boom", a.position)
	if phase - 1 < def.turn.size(): G.say(def.turn[phase - 1], Color.KHAKI)
	if on_turn.is_valid(): on_turn.call(phase)
	if over > 0.0: a.hp = maxf(a.hp - minf(over, a.max_hp * 0.06), 1.0) # what was left of the blow goes into the opening

func distract(t: float) -> void:
	doing = {}
	mocked = t

func wants() -> bool: # a captain fights like anybody else until you come within reach
	return kind != "captain" or not doing.is_empty() or open > 0.0 or not f.player.dead and f.hostile(a, f.player) and f.player.position.distance_to(a.position) < 15.0

func tick(dt: float) -> Vector3:
	clock += dt
	heat *= exp(-dt / 8.0)
	if f.player.dodge_t > 0.38: # which way did you go?
		var to: Vector3 = (f.player.position - a.position).normalized()
		habit = lerpf(habit, signf(to.cross(Vector3.UP).dot(f.player.dodge_dir)), 0.5 * HABIT[diff()])
	if open > 0.0:
		open -= dt
		if fmod(clock, 0.5) < dt: f.fx_ring(a.position, 1.6, Color.GOLD)
		return Vector3.ZERO
	if mocked > 0.0:
		mocked -= dt
		return Vector3.ZERO
	if a.target == null or not is_instance_valid(a.target) or a.target.dead or not f.hostile(a, a.target):
		a.target = f.player if not f.player.dead and f.hostile(a, f.player) and f.player.position.distance_to(a.position) < 70.0 else null
		if a.target == null: return Vector3.ZERO
	if not doing.is_empty(): return _carry(dt)
	rest -= dt
	var to := a.target.position - a.position
	to.y = 0.0
	var d := to.length()
	a.face(to, dt)
	if rest <= 0.0:
		var can: Array = sets().filter(func(k): return d <= MOVES[k].get("near", 40.0) + a.target.radius and d >= MOVES[k].get("far", 0.0) and (k != last or sets().size() < 3))
		if not can.is_empty():
			begin(can[randi() % can.size()], false)
			return Vector3.ZERO
	var crowd: int = f.near(a.position, 6.0).filter(func(o): return f.hostile(a, o)).size()
	if crowd >= 4 and rest <= 0.4 and "slam" in sets(): begin("slam", false)
	var want := 3.0
	if def.sets[0].has("throw") and phase < 2: want = 10.0 # keeps you where it can see you
	if d < want and want > 5.0: return -to.normalized() * a.d.speed * 0.5
	if d < want: return Vector3.ZERO
	return (f.waypoint(a.position, a.target.position) - a.position).slide(Vector3.UP).normalized() * a.d.speed * a.speed_mult() * 1.15

func begin(k: String, follow: bool) -> void:
	var m: Dictionary = MOVES[k]
	last = k
	stats.moves += 1
	var to: Vector3 = (a.target.position - a.position).slide(Vector3.UP).normalized()
	var t: float = maxf(tell() * m.tell * (0.72 if follow else 1.0), 0.42)
	doing = {"k": k, "t": t, "t0": t, "dir": to, "follow": follow, "from": a.position}
	var at_: Vector3 = a.target.position
	if a.target.is_player and absf(habit) > 0.55 and m.shape in ["spot", "line"]: at_ += to.cross(Vector3.UP) * habit * 1.7 # it has seen you jump that way before
	match m.shape:
		"spot": doing["spots"] = [at_]
		"spots":
			doing["spots"] = [at_]
			for i in int(m.n) - 1: doing.spots.append(at_ + Vector3(randf_range(-9, 9), 0, randf_range(-9, 9)))
		"line": doing.dir = (at_ - a.position).slide(Vector3.UP).normalized()
	a.swing(t)
	f.sound("swing", a.position)
	_draw(m, t)

func _draw(m: Dictionary, t: float) -> void: # the shape of what is coming, on the ground
	var node := Node3D.new()
	f.add_child(node)
	var col := Color(1.0, 0.35, 0.2)
	var put := func(p: Vector3, r: float, inner: float) -> void:
		var n := MeshInstance3D.new()
		var mesh: Mesh
		if inner > 0.0:
			mesh = TorusMesh.new()
			mesh.inner_radius = inner
			mesh.outer_radius = r
			mesh.rings = 24
			mesh.ring_segments = 3
			n.scale.y = 0.02
		else:
			mesh = CylinderMesh.new()
			mesh.top_radius = r
			mesh.bottom_radius = r
			mesh.height = 0.06
			mesh.radial_segments = 20
			mesh.rings = 0
		n.mesh = mesh
		n.material_override = f.glow(col, 0.3)
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(n)
		n.position = Vector3(p.x, f.ground(p.x, p.z) + 0.22, p.z)
	match m.shape:
		"self": put.call(a.position, m.r, 0.0)
		"ring": put.call(a.position, m.r, m.inner)
		"spot", "spots": for p in doing.spots: put.call(p, m.r, 0.0)
		"line": for i in int(m.r / (m.w * 1.6)): put.call(a.position + doing.dir * (i + 0.5) * m.w * 1.6, m.w, 0.0)
		"cone": for i in 5: put.call(a.position + doing.dir.rotated(Vector3.UP, (i - 2) * 0.42) * m.r * 0.6, m.r * 0.3, 0.0)
	doing["node"] = node
	node.create_tween().tween_callback(node.queue_free).set_delay(t)

func _carry(dt: float) -> Vector3:
	var m: Dictionary = MOVES[doing.k]
	a.face(doing.dir, dt)
	doing.t -= dt
	if doing.t > 0.0: return Vector3.ZERO
	var k: String = doing.k
	var was: Dictionary = doing
	doing = {}
	_land(m, was)
	rest = randf_range(0.5, 1.1) * (1.6 if diff() == 0 else 1.0) * (1.25 if a.target and is_instance_valid(a.target) and a.target.position.distance_to(a.position) < 6.0 else 0.7)
	if m.has("next"): begin(m.next, true)
	elif not was.follow and randf() < FOLLOW[diff()] and a.target and not a.target.dead:
		var near: float = a.target.position.distance_to(a.position)
		var more: Array = sets().filter(func(x): return x != k and near <= MOVES[x].get("near", 40.0) + 1.0 and near >= MOVES[x].get("far", 0.0) and not MOVES[x].has("next"))
		if not more.is_empty(): begin(more[randi() % more.size()], true)
	return Vector3.ZERO

func _land(m: Dictionary, was: Dictionary) -> void:
	var out: float = a.dmg * m.dmg * (1.6 if a.target and is_instance_valid(a.target) and a.target.position.distance_to(a.position) > 8.0 else 0.8) # the ones who will not come near are who it is angry with
	var o := {"stagger": m.get("stagger", 0.0), "melee": true}
	var hit_ := func(e: Actor) -> void:
		stats.landed += int(e.is_player and f.player.dodge_t <= 0.0)
		f.hit(a, e, out, a.d.skill, o.duplicate())
		if m.has("pull"): e.position = a.position + (e.position - a.position).normalized() * 3.0
	for e in f.actors.duplicate():
		if e.dead or not f.hostile(a, e): continue
		var rel: Vector3 = (e.position - a.position).slide(Vector3.UP)
		var struck := false
		match m.shape:
			"self": struck = rel.length() < m.r + e.radius
			"ring": struck = rel.length() < m.r and rel.length() > m.inner
			"cone": struck = rel.length() < m.r + e.radius and rel.normalized().dot(was.dir) > m.arc
			"line":
				var along: float = rel.dot(was.dir)
				struck = along > -0.5 and along < m.r and (rel - was.dir * along).length() < m.w + e.radius
			"spot", "spots": struck = was.spots.any(func(p): return p.distance_to(e.position) < m.r + e.radius)
		if struck: hit_.call(e)
	match m.shape:
		"self", "ring": f.fx_ring(a.position, m.r, Color.ORANGE_RED)
		"spot", "spots": for p in was.spots: f.fx_ring(p, m.r, Color.ORANGE_RED)
	f.sound("boom" if m.shape != "cone" else "hit", a.position)
	if m.has("moves"): a.position = f.resolve(a.position + was.dir * m.r * 0.8, a.radius)
