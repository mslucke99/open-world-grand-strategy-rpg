extends RefCounted
## People: faces that act, scenes you may walk out of, and those who are made by hand.
var pt: Node
func _init(p: Node) -> void: pt = p

func _lens(from: Vector3, to: Vector3, fov := 34.0) -> Camera3D:
	var c := Camera3D.new()
	G.field.add_child(c)
	c.fov = fov
	c.look_at_from_position(from, to)
	c.make_current()
	return c

func faces() -> void:
	G.new_game(4242, 0, 1, "ranger", "Rowan")
	var f: Node3D = G.field
	await pt.wait(0.5)
	G.pass_time(fposmod(16.8 - fmod(G.world.s.hour, 24.0), 24.0))
	var t: Dictionary = G.world.nearest_sett(f.flat(f.player.position))
	f.place_player(t.pos + Vector2.from_angle(1.0) * (World.radius(t) + 60.0))
	await pt.wait(0.8)
	G.ui.hud.visible = false
	var row := [{"skin": 0, "hair": 1, "cut": "braid", "coat": "#46505e", "trim": "#a5803f", "outfit": "wool", "hat": "kettle", "age": 27, "iris": "#4d6b52"},
		{"skin": 0, "hair": 0, "cut": "short", "coat": "#6f7378", "trim": "#30343a", "age": 38, "iris": "#5d6f80"}, {"skin": 1, "hair": 2, "cut": "long", "coat": "#7a3b34", "age": 33},
		{"skin": 2, "hair": 2, "cut": "beard", "coat": "#3f5a4c", "age": 45}, {"skin": 3, "hair": 0, "cut": "scarf", "coat": "#7d6a4a", "trim": "#a04b3a", "age": 66, "grey": 0.8}, {"skin": 0, "hair": 3, "cut": "short", "coat": "#8a7a55", "age": 9, "tall": 0.68, "iris": "#5a4a2c"},
		{"skin": 0, "hair": 0, "cut": "bald", "coat": "#4f4437", "age": 58, "grey": 0.9}]
	var mid: Vector3 = f.player.position + Vector3(6, 0, 0)
	var who := []
	for i in row.size():
		var a: Actor = f.spawn("militia", -1, f.at(f.flat(mid + Vector3((i - 3) * 1.0, 0, 0))))
		a.calm = true
		Cast.dress(a, row[i])
		a.post = a.position
		a.rotation.y = PI
		a.near_by = true
		a.hands = ["rub", "tuck", "wring", "hips", "mend", "hide", "lean"][i]
		who.append(a)
	var c := _lens(mid + Vector3(0, 1.55, 5.4), mid + Vector3(0, 1.0, 0), 62.0)
	await pt.wait(1.2)
	await pt.shot("faces-row")
	for k in ["", "glad", "sad", "cross", "afraid", "wry", "tired", "shut"]:
		for a in who:
			a.mien = k
			a._blink = 9.0
			a.gaze = c.global_position
			a.gazing = false
		c.look_at_from_position(who[0].position + Vector3(0.12, 1.66, 1.05), who[0].position + Vector3(0, 1.62, 0))
		await pt.wait(0.7)
		await pt.shot("face-" + (k if k != "" else "plain"))
	for i in range(1, who.size()):
		for a in who: a.mien = ["glad", "wry", "", "tired", "glad", "sad", "glad"][who.find(a)]
		var y: float = 1.63 * who[i].model.scale.y
		c.look_at_from_position(who[i].position + Vector3(-0.12, y + 0.02, 1.05), who[i].position + Vector3(0, y, 0))
		await pt.wait(0.5)
		await pt.shot("face-%d" % i)
	print("faces ok")

## Berta, on her gate, at night: hello, two questions, and then the nine minutes, down to the egg.
func berta() -> void:
	G.new_game(4242, 0, 1, "ranger", "Rowan")
	var f: Node3D = G.field
	var w: World = G.world
	var a := People.stage(w)
	print("  stage ", a)
	var u: Dictionary = w.s.setts[a.wall]
	w.s.player_nation = u.owner
	G.pass_time(fposmod(22.5 - fmod(w.s.hour, 24.0), 24.0))
	f.place_player(u.pos + Vector2(0, 7))
	for i in 60:
		await pt.wait(0.25)
		if f.towns.has(u.id) and f.towns[u.id].gates.size() > 0 and (f.cast.body("berta") != null): break
	assert((f.cast.body("berta") != null), "she is on her gate at half past ten")
	var b: Actor = f.cast.body("berta")
	var s: Dictionary = f.cast.spot("berta", "river_gate")
	f.place_player(f.flat(s.pos - s.dir * 2.0 - s.dir.cross(Vector3.UP) * 0.9))
	await pt.wait(2.6)
	b = f.cast.body("berta")
	var to: Vector3 = b.position - f.player.position
	f.player.yaw = atan2(-to.x, -to.z)
	await pt.wait(0.6)
	assert(f.cast.spots().size() > 0 and String(f.cast.spots()[0].label) == "Talk to the woman on the gate", str(f.cast.spots()))
	await pt.shot("berta-prompt")
	f.cast.speak("berta")
	await pt.wait(1.4)
	assert(f.talk.on() and f.talk.line.get("who", "") == "berta")
	await pt.shot("berta-hello")
	await _until(func(): return not f.talk.options.is_empty(), 14.0)
	await pt.wait(0.5)
	await pt.shot("berta-options")
	assert(f.talk.options.size() >= 2, str(f.talk.options))
	var had: int = f.talk.options.size()
	f.talk.pick(0)
	await _until(func(): return not f.talk.options.is_empty(), 24.0)
	assert(f.talk.options.size() <= had, "nobody is asked the same thing twice")
	f.place_player(f.flat(s.pos - s.dir * 14.0)) # and off you go, in the middle
	await _until(func(): return not f.talk.on(), 9.0)
	assert(not f.talk.on(), "she lets you go")
	print("berta ok")

func nine_minutes() -> void:
	G.new_game(4242, 0, 1, "ranger", "Rowan")
	var f: Node3D = G.field
	var w: World = G.world
	var u: Dictionary = w.s.setts[People.stage(w).wall]
	w.s.player_nation = u.owner
	G.pass_time(fposmod(23.5 - fmod(w.s.hour, 24.0), 24.0))
	People.rec(w, "berta").met = 2
	f.place_player(u.pos + Vector2(0, 7))
	await _until(func(): return (f.cast.body("berta") != null), 15.0)
	var b: Actor = f.cast.body("berta")
	var s: Dictionary = f.cast.spot("berta", "river_gate")
	f.place_player(f.flat(s.pos - s.dir * 1.8 - s.dir.cross(Vector3.UP) * 0.7))
	await pt.wait(2.4)
	b = f.cast.body("berta")
	var to: Vector3 = b.position - f.player.position
	f.player.yaw = atan2(-to.x, -to.z)
	Talk.hasty = true
	f.cast.speak("berta")
	await _until(func(): return not f.talk.options.is_empty(), 9.0)
	var i: int = f.talk.options.find_custom(func(o): return String(o.say).begins_with("Mind if I sit"))
	assert(i >= 0, str(f.talk.options))
	f.talk.pick(i)
	await _until(func(): return f.talk.id == "nine_minutes" and not f.talk.options.is_empty(), 14.0)
	assert(f.talk.id == "nine_minutes" and f.talk.options.size() == 3, f.talk.id)
	Talk.hasty = false
	f.talk.pick(0)
	Talk.hasty = true
	await _until(func(): return f.talk.tale and f.talk.tale.beat == "watch" and not f.talk.options.is_empty() or f.talk.options.size() == 1, 9.0)
	await pt.shot("nine-choice")
	f.talk.pick(0)
	await _until(func(): return f.talk.tale and f.talk.tale.beat in ["watch", "lantern"] and not f.talk.options.is_empty(), 9.0)
	f.talk.pick(0)
	await _until(func(): return f.talk.tale and f.talk.tale.beat == "stair", 9.0)
	Talk.hasty = false
	await pt.wait(5.0)
	await pt.shot("nine-stair")
	Talk.hasty = true
	await _until(func(): return not f.talk.options.is_empty(), 20.0)
	await pt.wait(0.4)
	assert(f.talk.options.size() == 1 and not f.talk.options[0].aloud, str(f.talk.options))
	await pt.shot("nine-knock")
	f.talk.pick(0)
	await pt.wait(0.4)
	await pt.shot("nine-hen")
	await _until(func(): return f.talk.tale and f.talk.tale.beat == "dawn" and not f.talk.options.is_empty(), 20.0)
	assert(fmod(w.s.hour, 24.0) > 6.0 and fmod(w.s.hour, 24.0) < 8.0, "%f" % fmod(w.s.hour, 24.0))
	Talk.hasty = false
	await pt.wait(1.6)
	await pt.shot("nine-dawn")
	assert(f.talk.options.size() == 2 and b.visible, str(f.talk.options))
	f.talk.pick(0)
	Talk.hasty = true
	await _until(func(): return not f.talk.on(), 9.0)
	Talk.hasty = false
	assert(People.happened(w, "sat_gate") and People.happened(w, "opened_gate") and People.stand(w, "berta") == "for" and not G.hero.h.has("egg"), str(People.rec(w, "berta")))
	assert(People.rec(w, "berta").did.has("scene_nine_minutes"))
	print("nine_minutes ok, she thinks: ", People.rec(w, "berta").mem.map(func(m): return m.what))

func _until(what: Callable, secs: float) -> void:
	for i in int(secs * 10.0):
		if what.call(): return
		await pt.wait(0.1)
