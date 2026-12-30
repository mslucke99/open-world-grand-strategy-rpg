class_name Dog extends RefCounted
## A dog that has decided. hero.h.dog = {name, kind, from, h}. It keeps up, lies down by any fire, and will not be told. Nothing in this game can hurt it.
const NAMES := ["Button", "Turnip", "Sergeant", "Biscuit", "Moss", "Thursday's Dog", "Bramble", "Kettle", "Pepper", "Ditch", "Clogs", "Onion"]
var f: Node3D
var node: MeshInstance3D
var _step := 0.0
var _bob := 0.0
var _side := 1.0

func _init(field: Node3D) -> void: f = field
static func take(w: World, h: Dictionary, at: int) -> void:
	if h.has("dog"): return
	var i := posmod(hash([w.s.seed, w.s.hour]), 1000)
	h["dog"] = {"name": NAMES.filter(func(n): return not "Thursday" in n)[i % 11], "kind": i % 3, "from": at, "h": w.s.hour}
	G.say("There is a dog with you now. Somebody from %s says it is called %s." % [Companies.name_of(w, at), h.dog.name], Color.WHEAT)

func tick(dt: float) -> void:
	var q: Dictionary = G.hero.h.get("dog", {})
	if q.is_empty() or f.dungeon != null:
		if is_instance_valid(node): node.queue_free()
		return
	if not is_instance_valid(node):
		node = MeshInstance3D.new()
		node.mesh = Critters.mesh("dog", q.kind)
		f.outdoors.add_child(node)
		node.position = f.player.position + Vector3(1.6, 0, 1.2)
	var p: Player = f.player
	var back := Basis(Vector3.UP, p.rotation.y)
	var goal: Vector3 = p.position + back * Vector3(1.5 * _side, 0, 1.0 if p.moving > 0.5 else -0.3)
	if f.live or f.in_danger: goal = p.position + back * Vector3(2.4 * _side, 0, 7.0) # behind you. It is a sensible dog
	var way := (goal - node.position).slide(Vector3.UP)
	var far := way.length()
	if far > 45.0: node.position = f.at(f.flat(p.position + back * Vector3(_side * 2.0, 0, 5.0)))
	elif far > (0.5 if p.moving > 0.5 else 1.6):
		var pace := clampf(far * 1.7, 1.2, 15.0)
		node.position += way.normalized() * minf(pace * dt, far)
		node.rotation.y = lerp_angle(node.rotation.y, atan2(-way.x, -way.z), minf(dt * 8.0, 1.0))
		_step += dt * pace * 2.4
		_bob = absf(sin(_step)) * 0.05
	else:
		_bob = move_toward(_bob, 0.0, dt)
		if randf() < dt * 0.05: _side = -_side
	node.position.y = f.at(f.flat(node.position)).y + _bob
func spots() -> Array:
	if not is_instance_valid(node) or f.in_danger or f.player.mounted or node.position.distance_squared_to(f.player.position) > 3.2 or f.player.moving > 0.3: return []
	return [{"pos": node.position, "r": 1.0, "label": G.hero.h.dog.name, "do": func():
		var by: Dictionary = f.world.nearest_sett(f.flat(f.player.position))
		if by.pos.distance_to(f.flat(f.player.position)) < World.radius(by): Marks.again(f.world, "dog", by.id)
		G.hero.h.dog["pats"] = G.hero.h.dog.get("pats", 0) + 1
		f.talk.aside(["%s leans on you.", "%s has found something dead, and would like you to have it.", "%s looks at you, and then at the horse, and then at you.", "%s puts a paw on your boot, and leaves it there."][G.hero.h.dog.pats % 4] % G.hero.h.dog.name)}]
