class_name Bells extends RefCounted
## Falling back. Three bells: come in. Five: off the wall. Seven: the last door. Ring early, and they have your ditch for nothing. Ring late, and you hear from inside who you left.
## Somebody always has to be the one to ring, and if you are on the wall it can be you. If nobody rings, whoever holds the place when it falls is cut off in it.
const EARLY := 0.32
const LATE := 0.78
const LOST := 0.03           # of the men they began with, when it is rung late
const CUT := 0.055           # and when it is not rung at all
var L: LiveBattle
var f: Node3D
var node: Node3D
var pos := Vector3.INF
var bell: Node3D
var rung := {}               # phase -> how full the scales were
var _will := 0.0             # when they would ring it themselves
var _swing := 0.0
var _strokes := 0
var _next := 0.0

func _init(live: LiveBattle) -> void:
	L = live
	f = L.f
	_will = randf_range(0.45, 1.15) # some captains never do

func last() -> int: return World.OBJECTIVES[L._type()].size() - 1
func phase() -> int: return L.b.get("phase", 0)
func words() -> Dictionary: return Content.file("bells")
func clear() -> void: if is_instance_valid(node): node.queue_free()

func build() -> void: # two posts, a bell and a rope, a little way inside the gate
	clear()
	node = Node3D.new()
	f.outdoors.add_child(node)
	var side: Vector3 = L._approach.cross(Vector3.UP)
	pos = f.at(f.flat(L._gate - L._approach * 11.0 + side * 6.5))
	for d in [6.5, -6.5, 9.0, -9.0, 4.5]:
		var q: Vector3 = L._gate - L._approach * 11.0 + side * d
		if not f.solid(q + Vector3.UP * 0.6) and not f.solid(q + side + Vector3.UP * 0.6) and not f.solid(q - side + Vector3.UP * 0.6):
			pos = f.at(f.flat(q))
			break
	var b := MB.new()
	for s in [-1, 1]: b.cyl(side * s * 0.8, 0.10, 0.08, 3.1, Dressing.WOOD, 6)
	b.box(Vector3.UP * 3.1, Vector3(1.9, 0.16, 0.2), Dressing.WOOD.darkened(0.15), Vector3(0, atan2(side.x, side.z) + PI / 2, 0))
	node.add_child(b.node())
	node.position = pos
	bell = Node3D.new()
	bell.position = Vector3.UP * 3.0
	node.add_child(bell)
	var m := MB.new()
	m.cyl(Vector3(0, -0.72, 0), 0.40, 0.30, 0.22, Color("#a8803a"), 12).cyl(Vector3(0, -0.5, 0), 0.30, 0.20, 0.34, Color("#b48c42"), 12).cyl(Vector3(0, -0.16, 0), 0.20, 0.07, 0.12, Color("#b48c42"), 12)
	m.cyl(Vector3(0, -2.0, 0), 0.018, 0.018, 1.3, Color("#cbb98a"), 4).cyl(Vector3(0, -1.75, 0), 0.05, 0.05, 0.3, Color("#8a4038"), 6)
	bell.add_child(m.node())

func tick(dt: float) -> void:
	if node == null: build()
	if _strokes > 0:
		_next -= dt
		if _next <= 0.0:
			_next = 0.85
			_strokes -= 1
			_swing = 1.0
			f.sound("clang", pos)
			Sfx.play("command")
	_swing = move_toward(_swing, 0.0, dt * 0.9)
	bell.rotation.x = sin(Time.get_ticks_msec() * 0.009) * _swing * 0.7
	if L.my_side != 1 and phase() < last() and L.age > 20.0 and L.b.get("pressure", 0.0) >= _will: ring(false)

func spots() -> Array:
	if L.my_side != 1 or phase() >= last() or pos == Vector3.INF or f.player.position.distance_squared_to(pos) > 9.0: return []
	var w := words()
	return [{"pos": pos, "r": 3.0, "label": "Ring %s bells: %s. (%s)" % [w.count[phase()], w["for"][mini(phase() + (3 - last()) * int(phase() > 0), 2)], _state()], "do": ring.bind(true)}]
func _state() -> String: # what the one with the rope can see from there
	var p: float = L.b.get("pressure", 0.0)
	return "they could hold for a while yet" if p < EARLY else "it will not hold much longer" if p < LATE else "it is going now"

## The place is given up, on purpose, while there is still somebody to give it up.
func ring(you: bool) -> void:
	var w := words()
	var was := phase()
	if was >= last() or rung.has(was): return
	var p: float = L.b.get("pressure", 0.0)
	rung[was] = p
	_strokes = [3, 5, 7][was]
	_next = 0.0
	_will = randf_range(0.45, 1.15)
	var how := "early" if p < EARLY else "late" if p >= LATE else "good"
	if how == "late": L.b.def_men = maxf(L.b.def_men - L.b.def0 * LOST, 1.0)
	if L.my_side == 1: f.talk.aside(w[how][randi() % w[how].size()])
	elif L.my_side == 0: f.talk.remark("Somebody beside you", w.heard[randi() % w.heard.size()])
	if you:
		Ring.stand(G.world.s.setts[L.b.sid], 0.04 if how == "good" else 0.0)
		G.hero.gain("command", 15.0, G.world)
	L.shock(1, L._gate, 120.0, {"early": 0.0, "good": 0.09, "late": 0.02}[how])
	L.shock(0, L._gate, 120.0, {"early": 0.08, "good": 0.0, "late": 0.03}[how])
	L.b["rang"] = L.b.get("rang", 0) + 1
	L.push(1.0) # and it is theirs

## The position has changed hands. Called with the one that was lost.
func fell(was: int) -> void:
	if rung.has(was): return
	rung[was] = 1.0
	L.b.def_men = maxf(L.b.def_men - L.b.def0 * CUT, 1.0)
	_will = randf_range(0.45, 1.15)
	if L.my_side == 1: f.talk.aside(words().none[randi() % words().none.size()])
