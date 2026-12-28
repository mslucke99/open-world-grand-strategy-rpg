class_name Terrace extends RefCounted
## The hill above the siege, where a campaign may begin, and the three places below it where you can do something. What happens is in Breach; this is where you
## stand while it does. The wagon on the road is an ordinary convoy, held there by its wheel, and draws itself.
var f: Node3D
var nodes := []
var folk := {}
var leading := false
var _t := 0.0

func _init(field: Node3D) -> void: f = field
func _q() -> Dictionary: return Breach.rec(f.world)
func _town() -> Vector2: return Breach.town(f.world).pos
func here(o: float, s: float) -> Vector2: # o towards the town
	var d: Vector2 = (_town() - _q().at).normalized()
	return _q().at + d * o + d.orthogonal() * s

func tick(dt: float) -> void:
	_t -= dt
	if leading:
		var i := 0
		for k in folk: if k.begins_with("kin") and is_instance_valid(folk[k]):
			folk[k].post = f.player.position + Vector3(1.6 + i % 2, 0, 0).rotated(Vector3.UP, i * 1.9) + (folk[k].position - f.player.position).normalized() * 1.2
			i += 1
	if _t > 0.0: return
	_t = 0.4
	var q := _q()
	if q.is_empty() or f.dungeon: return
	var on := Breach.on(f.world)
	var near: bool = q.at.distance_to(f.flat(f.player.position)) < 420.0
	if nodes.any(func(n): return not is_instance_valid(n)) or folk.values().any(func(a): return not is_instance_valid(a)): clear() # the ground was swept while you were moved
	if on and near and nodes.is_empty(): _build()
	elif not nodes.is_empty() and not (on and near): clear()
	if nodes.is_empty(): return
	if not folk.has("wall") and f.world.s.hour > q.vote - 3.0: for k in ["bread", "wall", "law"]: _delegate(k)
	if q.families != "waiting" and not leading: for k in folk.keys(): if k.begins_with("kin") and folk[k].position.distance_to(f.player.position) > 60.0: _drop(k)
	if not q.missing and folk.has("deputy") and folk.deputy.position.distance_to(f.at(here(3, -5))) > 6.0: folk.deputy.post = f.at(here(3, -5))
	if leading and q.at.distance_to(f.flat(f.player.position)) < 16.0: _arrived()

func clear() -> void:
	for n in nodes: if is_instance_valid(n): n.queue_free()
	nodes = []
	for k in folk.keys(): _drop(k)
	leading = false
func _drop(k: String) -> void:
	if is_instance_valid(folk[k]) and not folk[k].dead: f.remove(folk[k])
	folk.erase(k)

func _stand(role: String, p: Vector2, who := {}, small := false) -> void:
	var a: Actor = f.spawn("militia", -1, f.at(p))
	a.calm = true
	a.model.free()
	a.model = Models.person("civ", Color.from_hsv(fposmod(hash(role) * 0.0001, 1.0), 0.32, 0.48), Color(0.5, 0.44, 0.34), "field", Models.anyone(posmod(hash([role, _q().sid]), 960)))
	if small: a.model.scale *= 0.72
	a.add_child(a.model)
	a.slot = 1
	a.stride = 2.4
	a.post = a.position
	if not who.is_empty(): a.title = who.name
	folk[role] = a
func _delegate(k: String) -> void: _stand(k, here({"cart": 2.5, "young": 4.5, "bread": 1.0, "wall": 5.5, "law": 3.0}[k], {"cart": 4.0, "young": 5.5, "bread": 6.0, "wall": 3.6, "law": 7.2}[k]), Folk.person(f.world, _q().folk[k]))

func _mesh(at_: Vector2, draw: Callable) -> void:
	var b := MB.new()
	var o: Vector3 = f.at(at_)
	draw.call(b, func(p: Vector2, h := 0.0) -> Vector3: return f.at(p) - o + Vector3.UP * h)
	var n: Node3D = b.node()
	n.position = o
	n.visibility_range_end = 500.0
	f.outdoors.add_child(n)
	nodes.append(n)

func _build() -> void:
	var q := _q()
	var d: Vector2 = (_town() - q.at).normalized()
	var yaw := atan2(-d.x, -d.y)
	var r := RandomNumberGenerator.new()
	r.seed = hash([f.world.s.seed, "terrace"])
	_mesh(q.at, func(b: MB, put: Callable) -> void: # a dry-stone edge, low enough to look over, with a gap where the lane goes down
		var stone := b.surface(RegionalArt.material(RegionalArt.Surface.STONE))
		for i in 17:
			var s := -12.0 + i * 1.5
			if absf(s) < 1.6: continue
			var p: Vector3 = put.call(here(9.0 - absf(s) * 0.14, s), 0.28)
			stone.box(p, Vector3(1.65, 0.75 + r.randf() * 0.22, 0.55), Color(0.56, 0.54, 0.5).darkened(r.randf() * 0.2), Vector3(0, yaw + r.randf_range(-0.09, 0.09), 0))
		Dressing.hay(b, put.call(here(-6, 9)), 1.0)
		Dressing.hay(b, put.call(here(-8, 11)), 0.8)
		Dressing.cart(b, put.call(here(-4, -9)), yaw + 0.7, 1)
		Dressing.sacks(b, put.call(here(-2.4, -7.4)), yaw)
		Dressing.barrel(b, put.call(here(-1.2, -8.8)))
		Dressing.woodpile(b, put.call(here(-7, 3)), yaw + PI / 2)
		Dressing.trough(b, put.call(here(-7.5, -3)), yaw)
		for i in 3: Dressing.fence(b, put.call(here(-10.0, -7.0 + i * 5.0)), put.call(here(-10.0, -2.0 + i * 5.0)))
		Sites.fire(b, put.call(here(1.5, 1.0)), true))
	f.ambience.flame(nodes.back(), f.at(here(1.5, 1.0)) - f.at(q.at))
	_mesh(q.hide, func(b: MB, put: Callable) -> void: # a cart on its side, and what fell out of it
		Dressing.wagon(b, put.call(q.hide, 0.5), Vector3(0.0, yaw + 1.1, 1.25), Color(0.36, 0.42, 0.36), "food", false)
		if q.missing: for k in 2: # boots
			b.box(put.call(q.hide - d * 1.9 + d.orthogonal() * (k * 0.34 - 0.2), 0.1), Vector3(0.2, 0.2, 0.62), Color(0.2, 0.14, 0.1), Vector3(0.0, yaw + 0.14 * k, 0.0))
			b.box(put.call(q.hide - d * 2.18 + d.orthogonal() * (k * 0.36 - 0.2), 0.2), Vector3(0.2, 0.34, 0.16), Color(0.24, 0.17, 0.12), Vector3(0.0, yaw + 0.14 * k, 0.0))
		Dressing.barrel(b, put.call(q.hide + Vector2(2.6, 1.0)))
		Dressing.sacks(b, put.call(q.hide + Vector2(-2.4, 1.4)), 0.6))
	if q.wagon == "stuck": _mesh(q.road, func(b: MB, put: Callable) -> void: # the wheel, a spare that does not fit, and the stones they have been using
		var along: Vector2 = (_town() - q.road).normalized()
		b.cyl(put.call(q.road + along.orthogonal() * 2.6, 0.12), 0.62, 0.62, 0.14, Color(0.3, 0.22, 0.14), 10)
		Dressing.wheel(b, put.call(q.road + along.orthogonal() * 3.6 + along * 1.4, 0.55), yaw + 0.5, 0.6)
		for i in 5: b.ball(put.call(q.road + along.orthogonal() * (1.7 + i % 2 * 0.5) + along * (i * 0.6 - 1.2), 0.12), 0.26 + i % 3 * 0.07, Color(0.5, 0.48, 0.45), 0.7, 6)
		Dressing.sacks(b, put.call(q.road - along.orthogonal() * 2.8 - along * 1.5), 0.4))
	_mesh(q.postern, func(b: MB, put: Callable) -> void:
		Dressing.sacks(b, put.call(q.postern + Vector2(1.6, 0.4)), 0.3)
		Dressing.crate(b, put.call(q.postern + Vector2(-1.8, 0.9)), 0.5))
	_delegate("cart")
	_delegate("young")
	if q.families == "waiting":
		for i in q.party.size():
			var p := Folk.person(f.world, q.party[i])
			_stand("kin%d" % i, q.postern + Vector2.from_angle(i * 1.3) * (1.4 + i * 0.25), p, p.age < 15)
	if not q.missing:
		_stand("deputy", here(3, -5))
		folk.deputy.title = q.deputy

func spots() -> Array:
	if nodes.is_empty(): return []
	var w: World = f.world
	var q := _q()
	var res := []
	var put := func(p: Vector2, r: float, label: String, do: Callable) -> void: res.append({"pos": f.at(p), "r": r, "label": label, "do": do})
	if q.stage in ["siege", "offer"]: put.call(here(2, 4), 7.0, "The five of them want your answer" if q.stage == "offer" else "Ask what is happening down there", G.ui.open_breach)
	elif q.stage == "after": put.call(here(2, 4), 7.0, "Ask how it stands", G.ui.open_breach)
	if q.wagon == "stuck": put.call(q.road, 14.0, "Put your shoulder under the wagon", _lift)
	if q.families == "waiting" and not leading and q.end == "": put.call(q.postern, 5.0, "\"This way. Hold on to the one in front.\"", func():
		leading = true
		G.say("%d people pick up their bedding. The terrace is up the drove lane, and none of them will ask how far" % q.party.size(), Color.WHEAT))
	if q.missing: put.call(q.hide, 4.6, "There is a boot sticking out from under the cart", func():
		Breach.found(w)
		_stand("deputy", q.hide - (_town() - q.at).normalized() * 3.0)
		folk.deputy.title = q.deputy
		G.hero.practice("trailcraft", 8)
		G.say("%s has been under there since midnight, and is furious. \"Is there a seal? Tell me nobody sat on the seal\"" % q.deputy, Color.LIGHT_GREEN))
	return res
func _lift() -> void:
	var w: World = f.world
	if Breach.lift(w):
		G.ui.track_convoy = _q().convoy
		G.hero.practice("trailcraft", 8)
		G.say("The wheel goes on. \"Walk with us,\" says the carter. \"They do not like it when somebody is walking with us\"", Color.LIGHT_GREEN)
	else:
		w.advance(0.2)
		G.say("It lifts, and slides, and somebody puts a stone under it. Again", Color.WHEAT)
func _arrived() -> void:
	leading = false
	Breach.guide(f.world)
	G.gain_influence(2.0)
	G.say("Somebody counts the children twice. There is soup. Down in the town, two chimneys are out", Color.LIGHT_GREEN)
	for k in folk: if k.begins_with("kin"): folk[k].post = f.at(here(-3.0 - randf() * 3.0, randf_range(-5, 7)))

func marks() -> Array: # what is worth walking to, for the compass
	var q := _q()
	if not Breach.on(f.world): return []
	var out := []
	if q.wagon == "stuck": out.append({"pos": q.road, "name": "The wagon"})
	if q.families == "waiting" and q.end == "": out.append({"pos": q.at if leading else q.postern, "name": "The terrace" if leading else "The postern"})
	if q.missing: out.append({"pos": q.hide, "name": "Tipped cart"})
	if q.stage == "offer": out.append({"pos": q.at, "name": "The five of them"})
	return out
