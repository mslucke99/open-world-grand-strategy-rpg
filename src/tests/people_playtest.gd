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

## Before dawn. Yes, and there is a boot; and in another world, no.
func ford() -> void:
	G.new_game(4242, 0, 1, "ranger", "Rowan", false, 0, "ford")
	var f: Node3D = G.field
	var w: World = G.world
	assert(w.s.has("ford") and w.s.fair.stage == "fair" and is_equal_approx(w.s.fair.bell, 12.0), "it begins at the water")
	print("  ", w.s.ford, " ", w.s.setts[w.s.fair.sid].name)
	await pt.wait(1.0)
	for o in G.ui.get_children(): if o is Prelude: o.queue_free()
	await pt.wait(1.5)
	await pt.shot("ford-start")
	var dir: Vector2 = w.s.ford.dir
	for i in 80: # ride at the water
		f.player.vel = Vector3(dir.x, 0, dir.y) * 6.0
		await pt.wait(0.1)
		if f.talk.on() and i > 50: break
	assert(f.talk.on() and f.talk.id == "ford", "somebody speaks")
	assert(not f.in_water(f.player.position), "and the horse will not go in")
	f.player.vel = Vector3.ZERO
	await _until(func(): return f.talk.line.get("who", "") == "soldier", 16.0)
	await pt.wait(1.2)
	await pt.shot("ford-ask")
	await _until(func(): return not f.talk.options.is_empty(), 16.0)
	assert(f.talk.options.size() == 3)
	f.talk.pick(0)
	await _until(func(): return f.talk.held, 12.0)
	await pt.wait(2.2)
	await pt.shot("ford-stones")
	Talk.hasty = true
	await _until(func(): return f.ford.soldier and f.ford.soldier.hands == "pull", 22.0)
	Talk.hasty = false
	await pt.wait(1.5)
	await pt.shot("ford-knot")
	await _until(func(): return f.talk.line.get("text", "").begins_with("There is a boot"), 26.0)
	await pt.wait(0.4)
	await pt.shot("ford-boot")
	assert(G.hero.h.get("tag") == 277 and People.happened(w, "relief_yes"))
	Talk.hasty = true
	await _until(func(): return w.s.ford.stage == "over", 9.0)
	Talk.hasty = false
	assert(w.s.ford.stage == "over" and fmod(w.s.hour, 24.0) > 6.0 and w.s.hour < 7.5, "%f" % w.s.hour)
	for i in 60:
		f.player.vel = Vector3(dir.x, 0, dir.y) * 6.0
		await pt.wait(0.1)
		if w.s.ford.has("wet"): break
	assert(w.s.ford.has("wet"), "now it will")
	await pt.wait(0.7)
	await pt.shot("ford-wet")
	print("ford ok")

## The fair, those who are at it, and noon. HOW picks what you do with the pens.
func noon(how := 2) -> void:
	G.new_game(4242, 0, 1, "ranger", "Rowan", false, 0, "ford")
	var f: Node3D = G.field
	var w: World = G.world
	for o in G.ui.get_children(): if o is Prelude: o.queue_free()
	w.s.ford.stage = "over"
	w.s.ford["wet"] = true
	f.player.set_mounted(false)
	var t: Dictionary = w.s.setts[w.s.fair.sid]
	w.s["sky"] = {"is": 0, "until": 13.0}
	w.advance(10.2 - w.s.hour)
	f.place_player(t.pos + Vector2(0, 7))
	await _until(func(): return is_instance_valid(f.fairground.node) or f.towns.has(t.id) and f.towns[t.id].gates.size() > 0, 12.0)
	var g: Fairground = f.fairground
	await _until(func(): return g.sid >= 0, 6.0)
	assert(g.sid == t.id, "the fair is outside the gate")
	f.place_player(g.here(16, 1))
	await _until(func(): return is_instance_valid(f.fairground.node) and f.cast.there.size() >= 10, 9.0)
	print("  at the fair: ", f.cast.there.keys())
	assert(f.cast.there.size() >= 10, str(f.cast.there.keys()))
	var see := func(id: String, d := 2.3) -> void:
		var a: Actor = f.cast.body(id)
		var fr: Vector3 = -a.global_basis.z
		f.place_player(f.flat(a.position + fr * d + fr.cross(Vector3.UP) * 0.7))
		var to: Vector3 = a.position - f.player.position
		f.player.yaw = atan2(-to.x, -to.z)
		f.player.pitch = -0.12
	var out: Vector2 = g.out
	f.player.yaw = atan2(-out.x, -out.y)
	f.player.pitch = -0.10
	await pt.wait(1.2)
	await pt.shot("fair-lane")
	see.call("osric", 2.6)
	await _until(func(): return f.cast.body("osric") != null, 4.0)
	await pt.wait(1.0)
	see.call("osric", 2.6)
	f.cast.speak("osric")
	await pt.wait(2.8)
	await pt.shot("fair-pie")
	f.talk.stop("left")
	f.place_player(g.here(37.5, -5.2))
	var on: Vector2 = g.here(42, -6) - g.here(37.5, -5.2)
	f.player.yaw = atan2(-on.x, -on.y)
	await _until(func(): return f.cast.body("corwin") != null and f.cast.body("garrick") != null, 5.0)
	w.advance(11.5 - w.s.hour)
	await _until(func(): return f.talk.on() and f.talk.id == "eight_bells", 5.0)
	assert(f.talk.id == "eight_bells", "noon")
	await pt.wait(2.4)
	await pt.shot("noon-table")
	Talk.hasty = true
	await _until(func(): return w.s.has("hushed"), 12.0)
	Talk.hasty = false
	assert(w.s.has("hushed") and f.fairground.noon.dark, "everything goes out")
	await _until(func(): return f.soundscape.hush < 0.35, 22.0)
	await pt.shot("noon-silence")
	Talk.hasty = true
	await _until(func(): return f.talk.options.size() == 4, 14.0)
	Talk.hasty = false
	await pt.wait(0.5)
	await pt.shot("noon-pens")
	assert(f.talk.options.size() == 4 and not w.s.has("hushed"), str(f.talk.options))
	f.talk.pick(how)
	Talk.hasty = true
	await _until(func(): return w.s.fair.has("broke"), 12.0)
	Talk.hasty = false
	await pt.wait(1.5)
	print("  noon: ", w.s.fair.noon, ", stage ", w.s.fair.stage, ", bell ", w.s.fair.bell)
	if how == 0: assert(w.s.fair.stage == "fair" and w.s.fair.has("signed") and not w.at_war(w.s.fair.host, w.s.fair.foe))
	else: assert(w.s.fair.stage == "battle" and w.at_war(w.s.fair.host, w.s.fair.foe), w.s.fair.stage)
	if how == 0:
		w.advance(20.2 - fmod(w.s.hour, 24.0))
		await _until(func(): return G.ui.panel.visible, 6.0)
		await pt.shot("noon-evening")
		assert(w.s.fair.stage == "telling" and w.s.fair.dead.is_empty(), w.s.fair.stage)
	print("noon ok")

func reading() -> void: # a town with something to read in it, and each sort of page
	G.new_game(77, 0, 1, "knight", "Rowan")
	var f: Node3D = G.field
	var w: World = G.world
	w.s["sky"] = {"is": 0, "until": w.s.hour + 40.0}
	w.s.hour = floorf(w.s.hour / 24.0) * 24.0 + 11.0
	var t: Dictionary = w.s.setts.filter(func(x): return x.type == 2 and x.owner == 0)[0]
	Library.wait_for(w, G.hero.h, "mother")
	f.place_player(t.pos + Vector2(0, 14))
	for i in 60:
		await pt.wait(0.2)
		if f.papers.town and f.papers.list.size() > 4: break
	var kinds := {}
	for q in f.papers.list: kinds[q.label if not q.has("board") else "board"] = q
	print("  to read in %s: %s" % [t.name, kinds.keys()])
	assert(kinds.has("board") and kinds.has("Read the stone") and kinds.has("Read what is on the door"))
	for k in ["board", "Read the stone", "Read what is on the door", "Read what is on the wall", "Read what is on the gate"]:
		if not kinds.has(k): continue
		var p: Vector3 = kinds[k].pos
		var look := Vector3.ZERO
		f.player.position = p
		await pt.wait(0.3)
		var best := 0.0
		for a in 16: # look at it from where there is room
			var d := Vector3(sin(a * TAU / 16), 0, cos(a * TAU / 16))
			var free := 0.0
			for s in 9: if not f.solid(p + d * (s * 0.5) + Vector3.UP): free += 0.5 if free == s * 0.5 else 0.0
			if free > best:
				best = free
				look = d
		f.player.position = f.at(f.flat(p + look * minf(best, 1.5)))
		f.player.yaw = atan2(look.x, look.z)
		f.player.pitch = -0.08
		await pt.wait(0.5)
		assert(not f.papers.spots().is_empty(), k)
		await pt.shot("at_" + k.replace(" ", "_").to_lower())
	f.player.position = kinds.board.pos
	await pt.wait(0.2)
	assert(f.papers.label() == "There is a letter here for you", f.papers.label())
	f.papers.board()
	await pt.wait(0.4)
	var r: Reader = G.ui.get_children().filter(func(c): return c is Reader)[0]
	assert(pt.get_tree().paused and r.pages[0].text.begins_with("I hear there was"))
	await pt.shot("letter")
	while r.at < r.pages.size() - 1:
		r.turn(1)
		await pt.wait(0.35)
		if r.pages[r.at].kind == "sheet": await pt.shot("sheet_%d" % r.at)
	r.turn(1)
	await pt.wait(0.1)
	assert(not pt.get_tree().paused and not Reader.up(G.ui), "it is still in your hand")
	r = Reader.open(G.ui, Library.pages(w, t, "the_captains_girl"))
	for i in r.pages.size():
		await pt.wait(0.35)
		await pt.shot("girl_%02d" % (i + 1))
		r.turn(1)
	for id in ["ninth_letter", "college_paper", "stone_kind_face", "door_dusk", "wall_night", "teacher_1", "undersigned_view", "over_the_wall", "tole_2"]:
		r = Reader.open(G.ui, Library.pages(w, t, id))
		await pt.wait(0.4)
		await pt.shot("p_" + id)
		r.shut()
		await pt.wait(0.05)
	for i in Woodcut.STOCK.size():
		r = Reader.open(G.ui, [{"text": Woodcut.STOCK[i], "kind": "sheet", "hand": "print", "pic": Woodcut.STOCK[i], "title": ""}])
		await pt.wait(0.25)
		await pt.shot("w_" + Woodcut.STOCK[i])
		r.shut()
		await pt.wait(0.05)
	print("reading ok")

## The first night of the war: the list, the pledge, and who takes first watch. Cases: a, b, nobody, and off (you walk away).
func first_camp() -> void:
	var how: String = pt.case if pt.case != "" else "nobody"
	Talk.hasty = true
	G.new_game(4242, 1, 1, "ranger", "Rowan", false, 0, "ford" if how != "b" else "fair")
	await pt.wait(0.5)
	for c in G.ui.get_children(): if c is Prelude: c.queue_free()
	var f: Node3D = G.field
	var w: World = G.world
	var q: Dictionary = w.s.fair
	if f.talk.on(): f.talk.stop("cut")
	if w.s.has("ford"): w.s.ford.stage = "over"
	f.fairground.clear()
	f.place_player(G._beyond(w.s.setts[q.sid]))
	q["noon"] = {"a": "gates", "b": "between", "nobody": "sign", "off": "both"}[how]
	if how == "nobody": Fair.sign(w)
	q.acts = ["wagon"]
	w.advance(maxf(q.bell - w.s.hour, 0.0) + 1.0)
	for i in 200:
		if q.stage != "battle": break
		w.advance(0.5)
	f.after_time_skip()
	for i in 80:
		if q.stage == "night" and q.has("camp") and f.first_camp.node: break
		await pt.wait(0.1)
	assert(q.stage == "night", "There was no night: it is %s at %.1f" % [q.stage, fmod(w.s.hour, 24.0)])
	await pt.wait(1.2)
	await pt.shot("camp-%s-1" % how)
	f.place_player(q.camp + Vector2(1.0, 5.5))
	var said := []
	var shots := 1
	for i in 900:
		await pt.wait(0.05)
		if f.talk.on() and not f.talk.line.is_empty() and (said.is_empty() or said[-1] != f.talk.line.text):
			said.append(f.talk.line.text)
			if said.size() in [4, 9, 16, 24]:
				shots += 1
				await pt.shot("camp-%s-%d" % [how, shots])
		if how == "off" and said.size() == 8: f.player.position += Vector3(0, 0, 60)
		if not f.talk.options.is_empty():
			var o: Array = f.talk.options.map(func(x): return x.get("id", x.say))
			var want: Array = {"a": ["a", "I will."], "b": ["leave", "b", "Not me."], "nobody": ["nobody", "I will."], "off": ["nobody"]}[how]
			var hit: Array = want.filter(func(x): return x in o)
			f.talk.pick(o.find(hit[0]) if not hit.is_empty() else o.size() - 1)
		if q.stage == "telling": break
	print("\n".join(said))
	assert(q.stage == "telling", "The night never ended: %s" % q.stage)
	await pt.wait(1.5)
	await pt.shot("camp-%s-morning" % how)
	assert(G.ui.panel.visible)
	q.stage = "done"
	G.ui.close()
	if how in ["nobody", "off"]:
		assert(Unsworn.now(G.hero.h))
		var was := G.nation()
		var other: Dictionary = w.nearest_sett(f.flat(f.player.position), func(x): return x.owner != was)
		f.place_player(other.pos + Vector2(0, 7))
		await pt.wait(2.2)
		assert(G.nation() == other.owner, "Nobody noticed that you had crossed the border")
		G.pledge(other.owner)
		assert(not Unsworn.now(G.hero.h) and G.nation() == other.owner)
	else: assert(not Unsworn.now(G.hero.h) and G.nation() == Fair.offers(w)[0 if how == "a" else 1])
	await pt.wait(0.4)
	print("first camp ok, %s" % how)

func sentry() -> void: # somebody in old mail, on a rise, after dark
	var how: String = pt.case if pt.case != "" else "bed"
	Talk.hasty = true
	G.new_game(4242, 1, 1, "ranger", "Rowan", true)
	await pt.wait(0.5)
	var f: Node3D = G.field
	var w: World = G.world
	w.advance(21.2 - fmod(w.s.hour, 24.0) + (24.0 if fmod(w.s.hour, 24.0) > 21.0 else 0.0))
	Roster.rec(w).night = -1
	Roster.tick(w)
	var posts: Array = Roster.rec(w).posts
	assert(posts.size() == 2)
	print("%s, %d left, %d nights" % [Almanac.said(w), Roster.left(w), Roster.nights(w)])
	var p: Dictionary = posts[-1]
	print("%s at %s, %s, asks after %s (%s)" % [Roster.person(p).name, p.pos, p.kind, p.home, w.s.setts[p.real].name])
	w.s.armies.map(func(a): if a.pos.distance_to(p.pos) < 900.0: a.pos += Vector2(4000, 0))
	f.place_player(p.pos + Vector2(0, 150))
	await pt.wait(1.6)
	assert(f.sentry._dog, "The dog did not look")
	f.player.yaw = 0.0
	await pt.wait(0.3)
	if how == "bed": await pt.shot("sentry-dog")
	f.place_player(p.pos + Vector2(3, 34))
	f.player.yaw = 0.0
	await pt.wait(1.4)
	assert(f.sentry.out.has(p.n), "Nobody is standing there")
	var a: Actor = f.sentry.out[p.n]
	f.player.yaw = atan2(f.player.position.x - a.position.x, f.player.position.z - a.position.z)
	await pt.shot("sentry-%s-far" % how)
	if how == "whistle":
		f.player.position = f.at(p.pos + Vector2(2, 18))
		await pt.wait(6.0)
		f.player.ride()
		assert(p.get("whistled", false), "They did not hear you whistle")
		await pt.wait(0.5)
		await pt.shot("sentry-whistled")
		f.player.position = f.at(p.pos + Vector2(1.5, 4.6))
	else: f.player.position = f.at(p.pos + Vector2(1.5, 4.6))
	a = f.sentry.out[p.n]
	f.player.yaw = atan2(f.player.position.x - a.position.x, f.player.position.z - a.position.z)
	for i in 120:
		await pt.wait(0.1)
		if f.talk.on(): break
	assert(f.talk.on(), "They did not ask")
	Talk.hasty = false
	await pt.wait(1.6)
	await pt.shot("sentry-%s-ask" % how)
	Talk.hasty = true
	var said := []
	var t0 := Time.get_ticks_msec()
	while f.talk.on() and Time.get_ticks_msec() - t0 < 40000:
		await pt.wait(0.05)
		if not f.talk.line.is_empty() and (said.is_empty() or said[-1] != f.talk.line.text): said.append(f.talk.line.text)
		if not f.talk.options.is_empty():
			var o: Array = f.talk.options.map(func(x): return x.get("id", x.say))
			var want: Array = {"bed": ["iam", "w3", "w4", "w5", "w6", "w7", "w8"], "yes": ["Yes.", "Yes. I am, now."], "who": ["Who are you?", "It's still there.", "It was burned.", "I don't know it.", "iam", "w3", "x4b"], "whistle": ["iam", "w3", "x4a"]}[how]
			var hit: Array = want.filter(func(x): return x in o)
			assert(not hit.is_empty(), str(o))
			if o.size() == 4 and said.size() > 2 and how == "bed" and "w8" not in o and "w6" in o: await pt.shot("sentry-bed-choose")
			f.talk.pick(o.find(hit[0]))
	print("\n".join(said))
	assert(p.how == ("bed" if how == "bed" else "yes"), p.how)
	await pt.wait(1.2)
	f.player.position = f.at(p.pos + Vector2(3.4, 2.6))
	f.player.yaw = 0.9
	await pt.wait(0.5)
	await pt.shot("sentry-%s-after" % how)
	assert(Eight.heard(G.hero.h, "relief") and not Eight.notes(G.hero.h).is_empty())
	var left := Roster.left(w)
	Roster.rec(w).night = Almanac.days(w)
	G.pass_time(30.0 - fmod(w.s.hour, 24.0) + 1.2)
	await pt.wait(1.0)
	assert(Roster.left(w) == left - (1 if how == "bed" else 2), "%d were left, and now %d" % [left, Roster.left(w)])
	await pt.wait(2.6)
	await pt.shot("sentry-%s-light" % how)
	assert(f.sentry.out.is_empty())
	if how == "bed": assert(w.s.nights[-1].who == "you" and Tale.rec(w).living == 1)
	print("sentry ok, %s" % how)

func day() -> void: # a day out of story.json, with the clock put to it
	var bits: PackedStringArray = pt.case.split("+")
	var q := Story.entry(bits[0])
	assert(not q.is_empty(), "There is no such day: %s" % bits[0])
	var want := Array(bits.slice(1))
	Talk.hasty = true
	G.new_game(4242, 1, 1, "ranger", "Rowan", true)
	await pt.wait(0.5)
	var f: Node3D = G.field
	var w: World = G.world
	for k in q.get("needs", []):
		if k in ["told_nobody", "told_everyone", "told_crowns", "told_mine", "told_sold"]: Tale.rec(w)["told"] = k.trim_prefix("told_")
		elif k.ends_with("_known"): People.rec(w, k.trim_suffix("_known"))["met"] = 1
		elif not k.ends_with("_here"): Tale.mark(w, k.get_slice("|", 0))
	for k in want.filter(func(x): return x.begins_with("went_")): # and what came before it
		Tale.mark(w, k)
		want.erase(k)
	if q.has("after") and String(q.after[0]).ends_with("_dead"): People.lose(w, String(q.after[0]).trim_suffix("_dead"))
	if q.has("after") and q.after[0] == "eight_over": w.s["eight"] = {"stage": "over", "end": String(q.needs[0]).trim_prefix("eight_"), "sid": People.stage(w).wall, "atk": w.s.setts[People.stage(w).fair].home, "def": w.s.setts[People.stage(w).wall].home}
	for x in Story.all(): # everything before it has been and gone
		if x.id == q.id: break
		Tale.rec(w).get_or_add("occ", {})[x.id] = {"state": "done", "pos": Vector2.ZERO, "sid": -1, "h": 0.0}
	if q.has("after"): Tale.rec(w).done[q.after[0]] = w.s.hour - q.after[1] * 24.0 - 1.0
	var four: bool = q.get("needs", []).has("four_ring") or q.id == "eve"
	var t: float = q.from[0] * 96.0 + q.from[1] + q.from[2] / 24.0 + 0.012 if q.has("from") else floorf(Story.now(w)) + (q.hours[0] + 0.3 if q.has("hours") else 12.0) / 24.0
	w.advance(fposmod(t * 24.0 - w.s.hour, 24.0))
	w.s["born"] = roundf(t - w.s.hour / 24.0)
	if four: FourBanners.arrange(w, 2)
	if q.get("needs", []).has("four_camp_ok"): # and you have come with somebody
		G.hero.h.nation = w.s.banners.foes[0]
		w.s.player_nation = w.s.banners.foes[0]
		f.player.side = w.s.player_nation
	elif four:
		w.s.player_nation = w.s.banners.def
		G.hero.h.nation = w.s.banners.def
		f.player.side = w.s.player_nation
	Roster.rec(w).left = maxi(276 - 2 * Almanac.days(w), 0)
	f.after_time_skip()
	await pt.wait(1.0)
	f.occasion._t = 0.0
	await pt.wait(0.8)
	var rec := Story.at(w, q.id)
	print("%s, %s: %s at %s, %s" % [q.id, Almanac.said(w), rec.get("state", "nothing"), rec.get("pos", ""), w.s.setts[rec.sid].name if rec.get("sid", -1) >= 0 else "in the open"])
	assert(rec.get("state", "") == "open", "Its day has come, and nothing has")
	if q.scene == "": return
	await _see(q, rec, want)

func olden() -> void: # one of the eleven later destinies, brought to where you can walk up to it: olden-quiet+argue. Before the answers: s4242 a seed, few not many threads, mother/owed/nobody.. who waits, page the page about it, chase the eighth night, sit the night the hill comes
	var bits: PackedStringArray = pt.case.split("+")
	var id := bits[0]
	var want := Array(bits.slice(1))
	var take := func(k: String) -> bool:
		if not k in want: return false
		want.erase(k)
		return true
	Talk.hasty = true
	G.new_game(77 if take.call("s77") else 4242, 1, 1, "ranger", "Rowan", true, 0, "", 10 if take.call("ten") else 3)
	await pt.wait(0.5)
	var f: Node3D = G.field
	var w: World = G.world
	var few: bool = take.call("few")
	var roll: bool = take.call("roll")
	w.s.fates = [{"id": id, "stage": "buried", "h": 0.0, "omens": w.s.hour + 24.0, "clues": [], "rival": -1, "ending": "", "acts": 0}]
	var q: Dictionary = w.s.fates[0]
	for k in OldTales.WAITING: if take.call(k): G.hero.h["waits"] = {"who": k, "sid": w.nearest_sett(f.flat(f.player.position)).id, "nat": w.s.player_nation}
	G.hero.h.gold = 900
	if Fate.ALL[id].kind == "aftermath":
		Congress.settle(w, {"kind": "balance"}, [])
		w.s["epilogue"] = true
		if id == "grudge" and not take.call("clean"):
			for n in [0, 3, 5, 8]: Folk.town(w, n).people[1].regard = -20.0
	for d in 110:
		w.advance(24.0)
		OldTales.note(w, G.hero.h)
		if Fate.active(q): break
	assert(Fate.active(q), "It never began")
	for d in {"quiet": 16, "prophet": 12, "ledger": 14, "hunt": 9}.get(id, 3): w.advance(24.0)
	for c in q.clues: c.found = not few
	if few: for c in q.clues.slice(0, 3): c.found = true
	G.hero.h.hp = 9999.0
	print("%s on day %d: %s" % [id, w.s.hour / 24.0, w.s.log.slice(-3).map(func(e): return e.get("text", e))])
	if take.call("chase"):
		await _eighth(q, "swim" in want)
		return
	if id == "hunt": q["caught"] = true
	if id == "hunt": q["put"] = true
	if id == "tenant":
		OldTales.did(w, q, "out", G.hero.h, q.at)
		w.advance(maxf(q.due - 3.4 - w.s.hour, 0.0))
	OldTales.note(w, G.hero.h)
	for h in 48:
		if OldTales.spots(w).any(func(s): return (s.scene == "old_roll") == roll): break
		w.advance(1.0)
	w.advance(0.6)
	var s: Dictionary = OldTales.spots(w).filter(func(x): return (x.scene == "old_roll") == roll)[0]
	f.after_time_skip()
	if Between.on(w): Between.settle(w).clear()
	print("at %05.2f, %s: %s. Next: %s" % [fmod(w.s.hour, 24.0), s.pos, s.text, Callers.goal(w, q).text])
	if id == "tenant":
		f.place_player(OldTales.where(w, q) + Vector2(0, 190))
		f.player.yaw = 0.0
		await pt.wait(2.0)
		await pt.shot("olden-tenant-walking")
	if take.call("page"):
		f.place_player(s.pos + Vector2(0, 20))
		await pt.wait(1.0)
		G.ui.open_fate(q)
		await pt.wait(0.8)
		await pt.shot("olden-%s-page" % id)
		for d in Destinies.deeds(q): print("  * %s | %s | %s" % [d.text, d.block, d.note])
		G.ui.close()
	await pt.wait(1.2)
	G.ui.close() # peace has a page of its own
	print("still %s: live %s, danger %s, talk %s, line %s, panel %s, mounted %s" % [f.occasion._still(), f.live, f.in_danger, f.talk.quiet(), f.talk.line, G.ui.panel.visible, f.player.mounted])
	await _see({"id": s.scene, "scene": s.scene, "at": "old", "script": true}, {"pos": s.pos}, want)
	if id == "tenant":
		for i in 3:
			await pt.wait(2.0)
			await pt.shot("olden-tenant-home%d" % i)
	await pt.wait(3.0)
	await pt.shot("olden-%s-end" % id)
	print("%s: %s | %s | %s" % [id, q.stage, q.ending, q.get("tale", "")])
	print("olden ok, %s" % pt.case)
func _eighth(q: Dictionary, swim: bool) -> void: # there is no moon
	var f: Node3D = G.field
	var w: World = G.world
	q["yours"] = true
	w.s["fame"] = 900.0
	w.advance(q.next - 6.9 - w.s.hour)
	var at: Vector2 = w.s.setts[3].pos + Vector2(420, 60)
	if swim: for b in w.land.bridges: at = b.pos + b.dir * (b.half + 34.0)
	f.place_player(at)
	f.after_time_skip()
	for i in 60:
		await pt.wait(0.1)
		if not f.sights.riders.is_empty(): break
	assert(not f.sights.riders.is_empty(), "Nobody came: %s %s" % [w.s.hour, q])
	print("%d of them, at %.0f m" % [f.sights.riders.size(), f.sights.riders[0].position.distance_to(f.player.position)])
	for i in 5:
		var near: Array = f.sights.riders.filter(func(a): return is_instance_valid(a))
		if near.is_empty(): break
		near.sort_custom(func(a, b): return a.position.distance_to(f.player.position) < b.position.distance_to(f.player.position))
		var to: Vector2 = f.flat(near[0].position) - f.flat(f.player.position)
		f.player.yaw = atan2(-to.x, -to.y)
		f.player.pitch = -0.05
		await pt.shot("olden-chase%d" % i)
		print("  the nearest is %.1f m away, wet %.0f, held %.1f, hour %.2f" % [to.length(), f.sights._wet, f.sights._held, fmod(w.s.hour, 24.0)])
		if swim and i == 1: for b in w.land.bridges: if b.pos.distance_to(at) < 80.0: f.player.position = f.at(b.pos + b.dir.orthogonal() * 16.0)
		await pt.wait(4.0)
	for i in 200:
		await pt.wait(0.2)
		if q.get("caught", false) and q.get("put", false) or q.stage == "resolved" or swim and i > 60: break
	await pt.wait(3.5)
	print("caught %s, put %s, at %s, bay %s, nights %d" % [q.get("caught", false), q.get("put", false), f.flat(f.player.position), q.bay, q.nights])
	await pt.shot("olden-chase-after")
	print("olden ok, chase")

func eight() -> void: # one of the eight days: eight-door+taken. Whoever is on the other side of the wall starts over there
	var bits: PackedStringArray = pt.case.split("+")
	var q := Story.entry("eight_" + bits[0])
	var want := Array(bits.slice(1))
	var out: bool = bits[0] in ["camp", "sixth", "passage"]
	Talk.hasty = true
	G.new_game(4242, 1, 1, "ranger", "Rowan", true)
	await pt.wait(0.5)
	var f: Node3D = G.field
	var w: World = G.world
	var t0: float = q.eight[1] if q.has("eight") else 17.5 if q.has("from") else 21.0
	if q.has("hours"): t0 = maxf(t0, q.hours[0])
	w.advance(fposmod(t0 + 0.25 - w.s.hour, 24.0))
	var today := int(w.s.hour / 24.0)
	var off: int = q.eight[0] if q.has("eight") else 4
	w.s["born"] = 55.0 + off - today
	var side: int = w.s.setts[People.stage(w)["fair" if out else "wall"]].home
	w.s.player_nation = side
	G.hero.h.nation = side
	f.player.side = side
	var e := EightDays.arrange(w)
	e.day = today - off
	e.date = (e.day + 7) * 24.0 + 6.0
	for x in Story.all():
		if x.id == q.id: break
		Tale.rec(w).get_or_add("occ", {})[x.id] = {"state": "done", "pos": Vector2.ZERO, "sid": -1, "h": 0.0}
	People.mark(w, "met_brothers")
	People.rec(w, "berta").met = 2
	if bits[0] == "passage":
		e["with"] = true
		e["told"] = true
	if bits[0] in ["face", "asks"]:
		EightDays.door(w, "shut" if bits[0] == "face" else "taken", "you")
		Tale.rec(w).done["eight_door"] = w.s.hour - 8.0 * 24.0 - 1.0
	if bits[0] == "dust" and "army" in want: # they are over the hill
		want.erase("army")
		var a: Dictionary = w.s.armies.filter(func(x): return x.nation == e.def and not x.get("patrol", false))[0]
		a.merge({"state": "march", "order": "defend", "target": e.sid, "path": [e.sid], "pos": w.s.setts[e.sid].pos + Vector2(420, 0), "errand": 1, "loc": e.sid, "until": w.s.hour + 30.0}, true)
	f.after_time_skip()
	await pt.wait(1.0)
	f.occasion._t = 0.0
	await pt.wait(0.8)
	var rec := Story.at(w, q.id)
	print("%s, %s: %s at %s, %s" % [q.id, Almanac.said(w), rec.get("state", "nothing"), rec.get("pos", ""), Story.names(w).get("wall", "")])
	assert(rec.get("state", "") == "open", "Its day has come, and nothing has: %s" % [Story.window(w, q) + [Story.now(w), Story.ready(w, q)]])
	var men: float = EightDays.host(w).men
	await _see(q, rec, want)
	print("eight: door %s by %s, over %s, light %s, told %s, host %.0f to %.0f, will %.2f, tam %s, dead %s" % [e.get("door", ""), e.get("by", ""), e.get("over", ""), e.get("light", ""), e.get("told", false), men, EightDays.host(w).men, EightDays.wall(w).get("siege", {}).get("will", -1.0), People.rec(w, "tam").get("state", "none"), People.happened(w, "tam_dead")])
	print("eight ok, %s" % pt.case)

func _see(q: Dictionary, rec: Dictionary, want: Array) -> void:
	var f: Node3D = G.field
	var w: World = G.world
	w.s.armies.map(func(a): if a.pos.distance_to(rec.pos) < 1200.0 and not a.state in ["siege"] and not a.has("errand"): a.pos += Vector2(5000, 0))
	var at: Vector2 = rec.pos if q.get("at", "") != "you" else Vector2(w.s.setts[People.stage(w).get("fair", 0)].pos + Vector2(260, 40))
	if q.get("at", "") == "you": # somewhere with room for it
		var r: float = Content.file("scenes/" + q.scene).get("set", {}).get("r", 5.0)
		for i in 60: # and no town in sight of it
			var p: Vector2 = f.occasion._room(at + Vector2.from_angle(i * 2.4) * (60.0 + i * 14.0), r, 60, 0.8)
			if p == Vector2.INF or not f.occasion._open_ground(p) or not f.occasion._open_ground(p + Vector2(0, r + 7.0)): continue
			at = p + Vector2(0, r + 7.0)
			break
		f.player.yaw = 0.0
	f.place_player(at + Vector2(0, 90.0 if q.get("at", "") != "you" else 0.0))
	for i in 80:
		await pt.wait(0.1)
		if f.occasion.on() and (f.occasion.rest.is_empty() or is_instance_valid(f.occasion.rest[0])): break
	assert(f.occasion.on(), "Nobody has put anything up: me %s, still %s, open ground %s, room %s, danger %s, looked %s, ready %s" % [f.flat(f.player.position), f.occasion._still(), f.occasion._open_ground(f.flat(f.player.position)), f.occasion._room(f.flat(f.player.position), 8.0, 40, 3.0), f.in_danger, rec.get("looked", 0), Story.ready(w, q)])
	var o: Occasion = f.occasion
	print("%d people, %d of them somebody, yaw %.2f, middle %s, first of the rest at %s" % [o.rest.size() + o.folk.size(), o.folk.size(), o.yaw, o.here, f.flat(o.rest[0].position) if not o.rest.is_empty() else ""])
	var side := Vector2(sin(o.yaw), cos(o.yaw))
	var stand: Vector2 = o.here + side * (o.data.get("near", 6.5) + 3.0)
	f.player.position = f.at(stand)
	f.player.yaw = atan2(f.flat(f.player.position).x - o.here.x, f.flat(f.player.position).y - o.here.y)
	f.player.pitch = -0.12
	await pt.wait(1.2)
	if not o.on(): await pt.wait(1.5)
	await pt.shot("day-%s-set" % q.id)
	f.player.position = f.at(o.here + side * (minf(o.data.get("near", 6.5), 7.0) - 1.6))
	for i in 160:
		await pt.wait(0.1)
		if G.ui.panel.visible and not f.talk.on():
			print("a panel at %.1f: %s" % [f.flat(f.player.position).distance_to(o.here), " / ".join(G.ui.panel.find_children("*", "Label", true, false).map(func(l): return l.text)).left(400)])
			await pt.shot("day-%s-panel" % q.id)
			break
		if f.talk.on(): break

	assert(f.talk.on(), "Nobody says anything: on %s, said %s, far %.1f, still %s, danger %s, line %s, live %s, panel %s" % [o.on(), o.said, f.flat(f.player.position).distance_to(o.here), o._still(), f.in_danger, f.talk.line, f.live != null, G.ui.panel.visible])
	Talk.hasty = false
	await pt.wait(1.2)
	await pt.shot("day-%s-first" % q.id)
	Talk.hasty = true
	var said := []
	var t0 := Time.get_ticks_msec()
	var shots := 0
	while is_instance_valid(f) and f.talk.on() and Time.get_ticks_msec() - t0 < 60000:
		await pt.get_tree().process_frame
		if not is_instance_valid(f): break # it was a boat
		if not f.talk.line.is_empty() and (said.is_empty() or said[-1] != f.talk.line.text): said.append(f.talk.line.text)
		if not f.talk.options.is_empty():
			var ids: Array = f.talk.options.map(func(x): return x.get("id", x.get("to", x.say)))
			var hit: Array = want.filter(func(x): return x in ids)
			if shots < 2:
				shots += 1
				await pt.shot("day-%s-choose%d" % [q.id, shots])
				if f.talk.options.is_empty(): continue
			var i: int = ids.find(hit[0]) if not hit.is_empty() else 0
			said.append("  > " + String(f.talk.options[i].say))
			want.erase(ids[i])
			f.talk.pick(i)
	print("\n".join(said))
	if q.id == "row":
		await pt.wait(3.0)
		assert(Shore.here(G.world) and G.field.crossing.node and Tale.did(Soundings.tale(G.world), "rowed"), "we never left")
		await pt.shot("day-row-after")
		return print("day ok, over the sea, %s" % Almanac.said(Soundings.tale(G.world)))
	assert(not f.talk.on(), "It never ended")
	assert(want.is_empty(), "Nobody asked: %s" % [want])
	await pt.wait(1.0)
	await pt.shot("day-%s-after" % q.id)
	if q.has("script"): return
	assert(Story.at(w, q.id).state == "done")
	print("done: %s, nights %d, rank %s, told %s" % [Tale.rec(w).done.keys(), Book.count(w), Tale.rec(w).get("rank", 0), Tale.rec(w).get("told", "")])
	print("day ok, %s" % pt.case)

func old_face() -> void: # somebody who sat down in the chair, in the game before this one
	G.new_game(77, 0, 1, "knight", "Marrow", true)
	await pt.wait(0.3)
	Afterwards.keep_face(G.hero.h)
	G.end_session()
	await pt.wait(0.3)
	G.new_game(4242, 1, 1, "ranger", "Rowan", false, 0, "ford")
	for o in G.ui.get_children(): if o is Prelude: o.queue_free()
	await pt.wait(1.0)
	var f: Node3D = G.field
	var q: Dictionary = G.world.s.ford
	f.player.position = f.at(f.ford.near_bank(1.4))
	Talk.hasty = true
	var said := []
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 25000 and q.stage != "over":
		await pt.get_tree().process_frame
		if not f.talk.line.is_empty() and (said.is_empty() or said[-1] != f.talk.line.text): said.append(f.talk.line.text)
		if f.talk.options.is_empty(): continue
		if said.size() < 4: await pt.shot("old_face")
		if f.talk.options.is_empty(): continue
		var i: int = f.talk.options.map(func(x): return x.to).find("who")
		f.talk.pick(maxi(i, 0))
	print("\n".join(said))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Afterwards.path()))
	assert(said.any(func(x): return "Marrow" in x), "They have a name")
	print("old_face ok")
func third() -> void: # asking a town and a hamlet for a night, asking the land, and what is written down about any of it
	Talk.hasty = true
	G.new_game(4242, 1, 1, "ranger", "Rowan", true)
	await pt.wait(0.5)
	var f: Node3D = G.field
	var w: World = G.world
	for x in Story.all(): if x.get("year", 0) < 2: Tale.rec(w).get_or_add("occ", {})[x.id] = {"state": "done", "pos": Vector2.ZERO, "sid": -1, "h": 0.0}
	w.s["born"] = 2 * 96 + 60 - floorf(w.s.hour / 24.0)
	Tale.mark(w, "book")
	Tale.mark(w, "word")
	for i in 40: Book.sign(w, {"who": w.s.setts[(i * 7) % w.s.setts.size()].name, "sid": (i * 7) % w.s.setts.size(), "note": Book.note(w, i)})
	w.advance(fposmod(14.0 - w.s.hour, 24.0))
	f.after_time_skip()
	var town: Dictionary = w.s.setts.filter(func(t): return t.owner == G.nation() and t.battle < 0 and not Book.has(w, t.id))[0]
	town["mood"] = 0.9
	for i in 4: Deeds.keep(w, G.hero.h, "heal", town.pos)
	f.place_player(town.pos + Vector2(0, 4))
	await pt.wait(1.5)
	var talk := func(name_: String, want: Array) -> void:
		var said := []
		var shot := false
		var t0 := Time.get_ticks_msec()
		while f.talk.on() and Time.get_ticks_msec() - t0 < 25000:
			await pt.get_tree().process_frame
			if not f.talk.line.is_empty() and (said.is_empty() or said[-1] != f.talk.line.text): said.append(f.talk.line.text)
			if not f.talk.options.is_empty():
				if not shot:
					shot = true
					await pt.shot("third-" + name_)
				if f.talk.options.is_empty(): continue
				var ids: Array = f.talk.options.map(func(x): return x.get("id", x.get("to", x.say)))
				var hit: Array = want.filter(func(x): return x in ids)
				var i: int = ids.find(hit[0]) if not hit.is_empty() else 0
				said.append("  > " + String(f.talk.options[i].say).format(f.talk.names))
				f.talk.pick(i)
		print("--- %s\n%s" % [name_, "\n".join(said)])
		assert(not f.talk.on(), "It never ended")
	var spots: Array = f.third.spots()
	print("spots: %s" % [spots.map(func(s): return s.label)])
	assert(not spots.is_empty(), "You could ask here")
	spots[0].do.call()
	assert(f.talk.on(), "They talk about it")
	await talk.call("ask", [pt.case])
	print("the book %d, %s" % [Book.count(w), Book.has(w, town.id)])
	G.ui.open_journal()
	await pt.wait(0.8)
	await pt.shot("third-journal")
	G.ui.open(G.ui._book_panel, Vector2(1100, 800))
	await pt.wait(0.8)
	await pt.shot("third-book")
	G.ui.close()
	G.ui.open_map()
	await pt.wait(1.2)
	await pt.shot("third-map")
	G.ui.close()
	for k in ["debt_held", "debt_kept", "debt_host"]: Tale.mark(w, k)
	w.advance(fposmod(23.0 - fmod(w.s.hour, 24.0), 24.0))
	f.place_player(f.occasion._room(town.pos + Vector2(260, 40), 6.0, 300, 1.0))
	await pt.wait(1.0)
	f.third.low_fire()
	await pt.wait(0.4)
	assert(f.talk.on(), "The fire is low")
	await talk.call("land", ["ask"])
	print(Tale.rec(w).done.keys())
	assert(Tale.did(w, "debt_land"))
	print("third ok")
func last() -> void: # the last night: last-ENDING+what was done before it+answers. "fight" fights the debts
	var bits: PackedStringArray = pt.case.split("+")
	var how := bits[0]
	var fight := "fight" in bits
	Talk.hasty = true
	G.new_game(4242, 1, 1, "ranger", "Rowan", true)
	await pt.wait(0.5)
	var f: Node3D = G.field
	var w: World = G.world
	for k in ["book", "word"]: Tale.mark(w, k)
	for k in bits: if k.begins_with("debt_") or k.begins_with("sails_") or k in ["long_table", "emmeran_will", "promised_isaude"]: Tale.mark(w, k)
	if "sold" in bits: Tale.rec(w)["told"] = "sold"
	if "crowned" in bits: G.hero.h["influence"] = 1000.0
	if "things" in bits or "things2" in bits: # most of the country is ours, so five of the things that came off the ship are here
		var ours: Array = w.s.provinces.filter(func(p): return not w.s.nations.any(func(x): return x.id != G.nation() and w.s.counties[w.s.setts[x.capital].county].province == p.id)).slice(0, 5)
		for i in ours.size():
			ours[i].arch = i + (5 if "things2" in bits else 0)
			for t0_ in w.s.setts: if t0_.county in ours[i].counties: w.set_owner(t0_.id, G.nation())
		print("ours: %s" % [ours.map(func(p): return DB.PROVINCES[p.arch].relic)])
		w.s.fates = [{"id": "oldhost", "stage": "resolved", "h": 0.0, "omens": 0.0, "clues": [], "rival": -1, "ending": "forged", "acts": 0}]
	var n := 75 if "full" in bits else 34 if "half" in bits else 5
	for i in n: Book.sign(w, {"who": w.s.setts[i % w.s.setts.size()].name, "sid": i % w.s.setts.size()})
	for x in [["bury", 2], ["bridge", 5], ["heal", 7], ["burgle", 9], ["marvel", 11]]: Deeds.keep(w, G.hero.h, x[0], w.s.setts[x[1]].pos)
	for x in Story.all(): if x.id not in ["last_night", "knock"]: Tale.rec(w).get_or_add("occ", {})[x.id] = {"state": "done", "pos": Vector2.ZERO, "sid": -1, "h": 0.0}
	var knock := how == "knock"
	var t: float = 2 * 96.0 + 83 + (19.2 if knock else 16.7) / 24.0
	w.advance(fposmod(t * 24.0 - w.s.hour, 24.0))
	w.s["born"] = roundf(t - w.s.hour / 24.0)
	Roster.rec(w).left = 2
	f.after_time_skip()
	await pt.wait(1.0)
	var spot: Vector2 = Story.place(w, "last").pos
	w.s.armies.map(func(a): if a.pos.distance_to(spot) < 1200.0 and not a.state in ["siege"]: a.pos += Vector2(5000, 0))
	if knock: f.place_player(f.occasion._room(Vector2(w.s.setts[People.stage(w).get("fair", 0)].pos + Vector2(260, 40)), 6.0, 400, 0.7))
	else: f.place_player(f.occasion._room(spot + Vector2(0, 60), 2.0))
	for i in 120:
		await pt.wait(0.1)
		if f.occasion.on(): break
	assert(f.occasion.on(), "Nobody has put anything up")
	var said := []
	var shots := {}
	var t0 := Time.get_ticks_msec()
	var note := func() -> void:
		if not f.talk.line.is_empty() and (said.is_empty() or said[-1] != f.talk.line.text): said.append(f.talk.line.text)
	if knock:
		f.player.position = f.at(f.occasion.here + Vector2(sin(f.occasion.yaw), cos(f.occasion.yaw)) * 4.0)
		while Time.get_ticks_msec() - t0 < 12000 and f.occasion.day.get("id", "") != "last_night":
			await pt.get_tree().process_frame
			note.call()
			if not f.talk.options.is_empty(): f.talk.pick(0)
			if not shots.has("k") and f.talk.on():
				shots["k"] = true
				await pt.shot("last-knock")
		print("\n".join(said))
		assert(f.occasion.day.get("id", "") == "last_night", "You are there")
		await pt.shot("last-knock-there")
		return print("last ok, knock")
	var o: Occasion = f.occasion
	print("%d people and %d by name at %s, %.0f m from the water's edge; %d wanted" % [o.rest.size(), o.folk.size(), o.here, 0.0, 0])
	var side := Vector2(sin(o.yaw), cos(o.yaw))
	f.player.position = f.at(o.here + side * 15.0)
	f.player.yaw = o.yaw
	f.player.pitch = -0.14
	await pt.wait(1.4)
	await pt.shot("last-%s-set" % how)
	f.player.position = f.at(o.here + side * 6.0)
	var waves := 0
	var had := 0
	var fell := false
	while Time.get_ticks_msec() - t0 < 66000 and not Story.at(w, "last_night").get("state", "") == "done":
		await pt.get_tree().process_frame
		note.call()
		var bell: int = f.last.rec().bell
		if f.talk.on() and not shots.has(bell) and bell >= 2:
			shots[bell] = true
			await pt.shot("last-%s-bell%d" % [how, bell])
		if f.last.lost != null and is_instance_valid(f.last.lost):
			if not shots.has("lost"):
				shots["lost"] = true
				for u in f.last.foes: u.calm = true
				f.player.position = f.last.lost.position + Vector3(2.2, 0, 5.4)
				f.player.yaw = atan2(2.2, 5.4)
				await pt.wait(1.0)
				await pt.shot("last-%s-lost" % how)
				for u in f.last.foes: if is_instance_valid(u): f.hit(f.player, u, 9999.0, "blade")
				f.player.position = f.last.lost.position + Vector3(1.5, 0, 3.0)
			elif f.last.guide != null:
				f.last.lost.position = f.at(o.here + side * 9.0)
				f.player.position = f.at(o.here + side * 6.0)
		if not f.last.foes.is_empty() and f.last.lost == null:
			if had == 0:
				waves += 1
				had = f.last.foes.size()
				await pt.wait(1.6)
				await pt.shot("last-%s-wave%d" % [how, waves])
				if waves == 1 and "fall" in bits:
					f.player.hero.hp = 0.0
					f._player_dies()
					await pt.wait(3.6)
					fell = not f.player.dead
				print("wave %d: %d of them, %d of us" % [waves, had, f.ranks(f.player.side).size()])
			for u in f.last.foes: if is_instance_valid(u) and not u.dead: f.hit(f.player, u, 9999.0, "blade")
		elif f.last.foes.is_empty(): had = 0
		if not f.talk.options.is_empty():
			var ids: Array = f.talk.options.map(func(x): return x.get("id", x.get("to", x.say)))
			var hit := ids.find(how)
			if hit < 0 and how in ["isaude", "tam"]: hit = ids.find("other" if "other" in ids else "other_" + how)
			if hit < 0 and "fight" in ids: hit = ids.find("fight" if fight else "sorry")
			if hit < 0: for k in bits: if hit < 0: hit = ids.find(k)
			hit = maxi(hit, 0)
			if f.talk.tale.beat == "choose7" and not shots.has("c7"):
				shots["c7"] = true
				await pt.shot("last-%s-choice" % how)
			said.append("  > " + String(f.talk.options[hit].say).format(f.talk.names))
			f.talk.pick(hit)
	print("\n".join(said))
	assert(Story.at(w, "last_night").get("state", "") == "done", "It never ended: bell %d, pending %s, foes %d, beat %s, hour %.1f" % [f.last.rec().bell, f.last.pending, f.last.foes.size(), f.occasion.beat, fmod(w.s.hour, 24.0)])
	assert(Tale.rec(w).ended == how, Tale.rec(w).ended)
	assert(not "fall" in bits or fell, "Somebody had you under the arms")
	print("%s: waves %d, paid %s, told %s, hour %.1f" % [how, waves, f.last.rec().paid, Tale.rec(w).get("told_it", []), fmod(w.s.hour, 24.0)])
	await pt.wait(3.2)
	var a: Afterwards = null
	for c in G.ui.get_children(): if c is Afterwards: a = c
	assert(a != null, "And then the year goes by")
	print("--- after\n" + "\n".join(a.pages.map(func(x): return x[1])))
	await pt.get_tree().create_timer(1.2, true).timeout
	await pt.shot("last-%s-after" % how)
	for x in [["hills", "line"], ["hearth", "voice"]]:
		for i in a.pages.size(): if a.pages[i][3] == x[0] and (a.pages[i][2] == x[1] or x[0] == "hills" and how not in ["rota", "no", "land"]):
			a.at_ = i
			a._t = 0.0
			break
		await pt.get_tree().create_timer(1.0, true).timeout
		await pt.shot("last-%s-%s" % [how, x[0]])
	a.at_ = a.pages.size() - 1
	a._turn()
	await pt.get_tree().create_timer(0.4, true).timeout
	await pt.shot("last-%s-turn" % how)
	assert(a._end)
	if how not in ["sit", "crown"]:
		a._stay()
		await pt.wait(0.6)
		assert(not pt.get_tree().paused, "It is that morning")
	print("last ok, %s" % pt.case)

func realms() -> void: # the page where you choose, the map with ten colours on it, and what there is to know about one of them
	var ui: Node = G.ui
	ui.ng.seed = 4242
	ui.ng["start"] = ""
	ui.show_title()
	ui.open(ui._new_panel, Vector2(1100, 800))
	await pt.wait(1.5)
	await pt.shot("realms_new")
	G.new_game(4242, 3, 1, "knight", "Rowan", false, 0, "", 10)
	var w: World = G.world
	assert(Crowns.on(w) and w.s.nations.size() == 10 and G.nation() == 3)
	await pt.wait(2.0)
	await pt.shot("realms_home")
	ui.open_map()
	await pt.wait(1.5)
	await pt.shot("realms_map")
	ui.open_crown(4)
	await pt.wait(0.6)
	await pt.shot("realms_about")
	# your side can go under without you
	for t in w.s.setts: if t.owner == 3: t.owner = 1
	Realms.reckon(w)
	assert(w.nation(3).has("fallen") and w.s.winner < 0 and Unsworn.now(G.hero.h) and G.nation() != 3)
	ui.close()
	await pt.wait(1.0)
	await pt.shot("realms_after")
	print("realms ok")

func power() -> void: # somebody who speaks for one of the powers, met twice: power-nan. The first time you say yes, and then it is done
	G.new_game(4242, 0, 1, "ranger", "Rowan")
	var f: Node3D = G.field
	var w: World = G.world
	var who: String = pt.case
	var q := Powers.of_face(who)
	assert(not q.is_empty(), who)
	var t: Dictionary = w.s.setts[Powers.seat(w, q.id)]
	G.hero.h.gold = 900
	G.hero.h.grain = 60
	w.s.player_nation = t.owner
	var d: Array = q.day[0]
	G.pass_time(fposmod((d[0] + 1.0) - fmod(w.s.hour, 24.0), 24.0))
	print("  %s at %s, at %s, %s" % [who, t.name, d[2], People.where(w, who)])
	f.place_player(t.pos + Vector2(0, 7))
	await _until(func(): return f.cast.body(who) != null, 20.0)
	if f.cast.body(who) == null: # it is further off than you can see
		var s: Dictionary = f.cast.spot(who, d[2])
		assert(not s.is_empty(), "%s has nowhere to stand" % who)
		f.place_player(f.flat(s.pos) + Vector2(3, 3))
		await _until(func(): return f.cast.body(who) != null, 14.0)
	assert(f.cast.body(who) != null, "%s is at work" % who)
	for turn in 2:
		var s: Dictionary = f.cast.spot(who, d[2])
		f.place_player(f.flat(s.pos + s.face * 2.3 + s.face.cross(Vector3.UP) * 0.7))
		await _until(func(): return f.cast.body(who) != null, 14.0)
		await pt.wait(1.6)
		var b: Actor = f.cast.body(who)
		var to: Vector3 = b.position - f.player.position
		f.player.yaw = atan2(-to.x, -to.z)
		f.player.pitch = -0.05
		await pt.wait(0.5)
		await pt.shot("power-%s-%d-set" % [who, turn])
		Talk.hasty = false
		f.cast.speak(who)
		await pt.wait(1.5)
		await pt.shot("power-%s-%d-first" % [who, turn])
		Talk.hasty = true
		await _through(who, ["task", "yes", "who"] if turn == 0 else ["gift", "know"], turn)
		if turn > 0: break
		var r := Powers.rec(w, q.id)
		print("  after the first: %s" % r)
		if r.stage == "asked":
			G.ui.open_journal()
			await pt.wait(0.5)
			await pt.shot("power-%s-journal" % who)
			G.ui.close()
			if r.task.has("pos"): for id in Powers.near(w, r.task.pos): G.power_done(id)
			else: for i in q.task.n: G.did_tell(q.task.deeds[0])
			assert(r.stage == "paid", str(r))
		w.advance(26.0)
		G.pass_time(fposmod((d[0] + 1.0) - fmod(w.s.hour, 24.0), 24.0))
	G.ui.open(G.ui._known_panel, Vector2(860, 760))
	await pt.wait(0.5)
	await pt.shot("power-%s-known" % who)
	print("power ok, %s: %s" % [who, Powers.known(w, G.hero.h).map(func(x): return x.name + ": " + x.text)])

func _through(who: String, want: Array, turn: int) -> void:
	var f: Node3D = G.field
	var said := []
	var t0 := Time.get_ticks_msec()
	var shots := 0
	while f.talk.on() and Time.get_ticks_msec() - t0 < 24000:
		await pt.get_tree().process_frame
		if not f.talk.line.is_empty() and (said.is_empty() or said[-1] != f.talk.line.text): said.append(f.talk.line.text)
		if f.talk.options.is_empty(): continue
		if shots < 1:
			shots += 1
			await pt.wait(0.3)
			await pt.shot("power-%s-%d-choose" % [who, turn])
			if f.talk.options.is_empty(): continue
		var ids: Array = f.talk.options.map(func(x): return x.get("id", x.get("to", x.say)))
		var hit: Array = want.filter(func(x): return x in ids)
		if hit.is_empty(): # nothing left that you came for
			f.place_player(f.flat(f.player.position) + Vector2(16, 16))
			break
		said.append("  > " + String(f.talk.options[ids.find(hit[0])].say))
		want.erase(hit[0])
		f.talk.pick(ids.find(hit[0]))
	print("\n".join(said))
	await _until(func(): return not f.talk.on(), 9.0)
	print("  not said: ", want)

func quarrel() -> void: # an order that cannot agree with itself, and one of them is you: quarrel-red
	G.new_game(4242, 0, 1, "ranger", "Rowan")
	var w: World = G.world
	var id: String = pt.case if Powers.split(pt.case).size() > 0 else "red"
	G.hero.h["orders"] = {id: 20.0}
	w.s["splits"] = {id: {"h": w.s.hour, "sid": Brotherhoods.houses(w, id)[0]}}
	var t: Dictionary = w.s.setts[w.s.splits[id].sid]
	G.field.place_player(t.pos + Vector2(0, 7))
	Letter.send(w, w.s.armies.filter(func(x): return x.nation == G.nation())[0], {"task": "hold", "sid": 3, "stop": "third", "back": 3}, t.pos)
	await pt.wait(1.5)
	G.ui.open_journal()
	await pt.wait(0.4)
	await pt.shot("quarrel-journal")
	G.ui.open(func():
		G.ui.head("In %s" % t.name)
		G.ui._houses(G.ui.scroll(), t), Vector2(860, 640))
	await pt.wait(0.4)
	await pt.shot("quarrel-house")
	G.order_side(id, "a")
	assert(not Powers.arguing(w, id) and w.s.splits[id].you)
	await pt.wait(1.0)
	G.ui.close()
	await pt.wait(0.6)
	await pt.shot("quarrel-after")
	print("quarrel ok")

func manner() -> void: # how they build: manner-keel. From above the roofs, and from the street
	var way: String = pt.case
	var found := {}
	for seed_ in [4242, 77, 19]:
		G.new_game(seed_, 0, 1, "ranger", "Rowan")
		for t in G.world.s.setts: if Manner.of(G.world, t) == way and (found.is_empty() or t.type > found.type) and (way in ["steep", "turf", "stilts"] or t.type > 0): found = t
		if not found.is_empty(): break
	assert(not found.is_empty(), "Nobody builds like that: %s" % way)
	var f: Node3D = G.field
	var w: World = G.world
	print("  %s: %s, type %d, %d places like it" % [way, found.name, found.type, w.s.setts.filter(func(t): return Manner.of(w, t) == way).size()])
	G.pass_time(fposmod(10.5 - fmod(w.s.hour, 24.0), 24.0))
	f.place_player(found.pos + Vector2(0, 9))
	await pt.wait(4.0)
	await _until(func(): return f.towns.has(found.id) and f.towns[found.id]._jobs.is_empty(), 20.0)
	G.ui.hide()
	var town: Node3D = f.towns[found.id]
	var plots: Array = town.plan.plots.filter(func(p): return town.paint.plain(p))
	var p: Dictionary = plots[plots.size() / 3]
	var o: Vector3 = town.position
	var cam := _lens(o + Vector3(World.radius(found) * 0.55, 26, World.radius(found) * 0.55), o + Vector3(-6, 0, -6), 52.0)
	await pt.wait(0.8)
	await pt.shot("manner-%s-above" % way)
	for i in 2:
		p = plots[plots.size() * (i + 1) / 4]
		var face := Vector3(sin(p.rot), 0, cos(p.rot))
		var at := o + Vector3(p.pos.x, 0, p.pos.y)
		cam.queue_free()
		cam = _lens(at + face * (p.d * 0.5 + 10.5) + face.cross(Vector3.UP) * 5.0 + Vector3.UP * 3.4, at + Vector3.UP * 3.0, 62.0)
		await pt.wait(0.5)
		await pt.shot("manner-%s-street%d" % [way, i])
	print("manner ok")

func story() -> void: # something that a county has going on: story-spoon+both. Every scene of it, one after another, and what the journal makes of it
	var bits: PackedStringArray = pt.case.split("+")
	var id: String = bits[0]
	var want := Array(bits.slice(1))
	Talk.hasty = true
	G.new_game(4242, 1, 1, "ranger", "Rowan")
	await pt.wait(0.5)
	var f: Node3D = G.field
	var w: World = G.world
	Between.settle(w)
	if id.begins_with("shape_"): # the war has to write it first
		var got := {}
		for d in 40:
			got = Shapes.seen(w, id.trim_prefix("shape_"))
			if not got.is_empty(): break
			w.advance(24.0)
		assert(not got.is_empty(), "The war did not write one")
		Shapes.cast(w, id.trim_prefix("shape_"), got)
		f.after_time_skip()
	assert(w.s.between.has(id), "It is nowhere in this country: %s" % [w.s.get("between_none", {}).keys()])
	if id.begins_with("small_"):
		var x := Between.step(w, id)
		if x.has("hours"): w.advance(fposmod(x.hours[0] + 0.7 - w.s.hour, 24.0))
		f.after_time_skip()
		await _see({"id": "btw_%s0" % id, "script": Between.script(id, 0)}, {"pos": Between.spot(w, id)}, want)
		assert(Between.rec(w, id).state == "done" and Between.open(w).is_empty())
		print("it ended like this: it was only a small one")
		return
	print("%s, at %s: %s" % [id, w.s.setts[Between.rec(w, id).sid].name, Between.ask(w, id)])
	for n in 5:
		var r := Between.rec(w, id)
		if r.state != "asked": break
		var x := Between.step(w, id)
		w.advance(maxf(r.next - w.s.hour, 0.0) + 0.1)
		if x.has("hours"): w.advance(fposmod(x.hours[0] + 0.7 - w.s.hour, 24.0))
		for t in w.s.setts: if t.id in [r.sid, r.get("other", r.sid)]:
			t.erase("siege")
			t.battle = -1
		f.after_time_skip()
		if f.occasion.on(): # you walk off, and come back
			f.occasion.clear()
			f.occasion._t = 3.0
		var at_: int = r.step
		var ids := []
		for b in x.beats: for s in x.beats[b]: if s is Dictionary: for o in s.get("choose", []): ids.append(o.get("id", o.get("to", o.say)))
		await _see({"id": "btw_%s%d" % [id, at_], "script": Between.script(id, at_)}, {"pos": Between.spot(w, id)}, want.filter(func(k): return k in ids))
		assert(r.step != at_ or r.state == "done", "It went nowhere")
	assert(Between.rec(w, id).state == "done")
	print("it ended like this: %s. %s" % [Between.rec(w, id).end, Between.thought(w, id)])
	G.ui.open_journal()
	await pt.wait(0.5)
	await pt.shot("btw_%s-journal" % id)
	print("story ok")

## The far shore: kethra-view for pictures; kethra-matter+answers for the whole case; kethra-night; kethra-ride.
func kethra() -> void:
	var bits: PackedStringArray = pt.case.split("+")
	var want := Array(bits.slice(1))
	G.new_game(4242 if not "77" in want else 77, 1, 1, "ranger", "Rowan", true)
	want.erase("77")
	await pt.wait(0.5)
	var h: World = G.world
	for k in ["book", "sum", "word"]: Tale.mark(h, k)
	for i in 9: Book.sign(h, {"night": i * 7, "who": "Somebody", "note": "Yes."})
	Fate.all(h).clear()
	G.voyage(true)
	await pt.wait(2.5)
	var f: Node3D = G.field
	var w: World = G.world
	var s: Dictionary = w.s.stairs
	assert(Shore.here(w) and f.crossing.node, "we are not there")
	var at := func(u: float, v: float, up := 0.0) -> Vector3: return f.at(Soundings.from(s, u, v)) + Vector3.UP * up
	match bits[0]:
		"view":
			G.pass_time(fposmod(10.0 - fmod(w.s.hour, 24.0), 24.0))
			await pt.wait(2.0)
			await pt.shot("kethra-land")
			for x in [["far", -150.0, -40.0, 34.0, 110.0, -30.0, 30.0, 52.0], ["foot", -40.0, 14.0, 5.0, 20.0, -6.0, 9.0, 60.0], ["low", 12.0, -9.0, 3.0, 20.0, -60.0, -1.0, 60.0], ["mid", 88.0, 0.5, 2.4, 130.0, -14.0, 3.0, 62.0], ["quay", 95.0, -8.0, 2.0, 86.0, -60.0, 1.0, 60.0],
				["dam", 60.0, -57.0, 9.0, 76.0, -57.0, 7.0, 64.0], ["harbour", 109.0, 5.0, 2.0, 113.0, 13.5, 0.6, 60.0], ["top", 226.0, 0.0, 2.6, 246.0, 12.0, 1.6, 64.0], ["down", 226.0, 1.0, 2.5, 100.0, -30.0, 0.0, 62.0], ["gate", 200.0, -40.0, 11.0, 224.0, -57.0, 10.0, 66.0], ["orchard", -8.0, -6.0, 3.0, -26.0, -24.0, 2.0, 56.0]]:
				var c := _lens(at.call(x[1], x[2], x[3]), at.call(x[4], x[5], x[6]), x[7])
				f.player.position = at.call(clampf(x[1], -30.0, 225.0), 2.0)
				await pt.wait(0.7)
				await pt.shot("kethra-" + x[0])
				c.queue_free()
			f.player.cam.make_current()
			print("fps %d" % Engine.get_frames_per_second())
		"matter":
			Talk.hasty = true
			G.pass_time(fposmod(8.5 - fmod(w.s.hour, 24.0), 24.0))
			for id in ["nets", "qeb", "sit1", "sit2", "sit3", "sit4", "address", "home"]:
				if id == "address" and Tale.did(h, "went_run"): continue
				await pt.wait(0.6)
				var guard := 0
				while not Soundings.open(w) or Soundings.step(w) != id:
					guard += 1
					assert(guard < 40, "%s never comes: it is %s, %.1f" % [id, Soundings.step(w), fmod(w.s.hour, 24.0)])
					if Soundings.step(w) == "tenth": Soundings.go(h, "home")
					else: G.pass_time(1.0)
				var o: Occasion = f.occasion
				var there := Soundings.at(w)
				var side := -Vector2(s.dir)
				f.player.position = f.at(there + side * 9.0)
				f.player.yaw = atan2(-s.dir.x, -s.dir.y)
				f.player.pitch = -0.1
				for i in 60:
					await pt.wait(0.1)
					if o.on() and o.day.id == "far_" + id and not f.talk.on(): break
				assert(o.on() and o.day.id == "far_" + id, "%s: %s" % [id, o.day.get("id", "nothing")])
				await pt.wait(0.8)
				await pt.shot("kethra-%s" % id)
				f.player.position = f.at(o.here + side * (o.data.get("near", 6.5) - 1.5))
				await _until(func(): return f.talk.on(), 12.0)
				assert(f.talk.on(), "%s: nobody says anything" % id)
				var said := []
				var t0 := Time.get_ticks_msec()
				while f.talk.on() and Time.get_ticks_msec() - t0 < 30000:
					await pt.get_tree().process_frame
					if not f.talk.line.is_empty() and (said.is_empty() or said[-1] != f.talk.line.text): said.append(f.talk.line.text)
					if id == "sit4" and not f.talk.line.is_empty() and "gust" in f.talk.line.text and not "gust" in want:
						want.append("gust")
						await pt.shot("kethra-wind")
					if f.talk.options.is_empty(): continue
					var ids: Array = f.talk.options.map(func(x): return x.get("id", x.get("to", x.say)))
					var hit: Array = want.filter(func(x): return x in ids)
					var i: int = ids.find(hit[0]) if not hit.is_empty() else 0
					if ids[i] in ["stay", "sit"]: i = ids.find("go") # we come back in the morning by ourselves
					if id == "home" and "go" in ids: # that is another play
						f.talk.stop("cut")
						break
					said.append("  > " + String(f.talk.options[i].say))
					f.talk.pick(maxi(i, 0))
				print("== %s, %s\n%s" % [id, Almanac.said(h), "\n".join(said)])
				assert(not f.talk.on(), "It never ended")
			print("done: %s" % [Tale.rec(h).done.keys()])
			assert(Tale.did(h, "went_run") or Tale.did(h, "debt_went") and Tale.did(h, "letters"))
		"places": # a kite, a song with nothing missing, and a wheel that you really should not
			Talk.hasty = true
			for x in [["kite", -4.4, 18.6, "Look up"], ["lock", -4.2, 14.2, "Listen"], ["wheel", 225.0, -5.4, "Talk to the woman at the wheel"]]:
				var u: float = Soundings.LONG + 4.0 if x[0] == "wheel" else x[1]
				f.player.position = at.call(u, x[2])
				await pt.wait(1.0)
				var c := _lens(at.call(u + (9.0 if x[0] == "kite" else 5.0), x[2] + 5.0, 2.4), at.call(-9.0 if x[0] == "kite" else u - 2.0, 24.0 if x[0] == "kite" else x[2] - 2.5, 7.0 if x[0] == "kite" else 1.0), 66.0)
				await pt.wait(0.5)
				await pt.shot("kethra-" + x[0])
				c.queue_free()
				f.player.cam.make_current()
				var some: Array = f.crossing.spots().filter(func(q): return q.label == x[3])
				assert(some.size() == 1, "%s: %s" % [x[0], f.crossing.spots()])
				some[0].do.call()
				if x[0] != "wheel":
					print(f.talk.line.text)
					f.talk.stop("")
					continue
				var t1 := Time.get_ticks_msec()
				var order := ["what", "below", "far", "turn"]
				while f.talk.on() and Time.get_ticks_msec() - t1 < 25000:
					await pt.get_tree().process_frame
					if f.talk.options.is_empty(): continue
					var next: String = order.pop_front()
					for i in f.talk.options.size(): if f.talk.options[i].get("id", "") == next:
						f.talk.pick(i)
						break
				assert(not f.talk.on() and Tale.did(h, "turned_gate") and Soundings.rec(h).wind)
			print("places ok")
		"bowls": # one at each quay, and the orchard called Later
			Talk.hasty = true
			var n := 0
			for k in Soundings.SEAS:
				f.player.position = at.call(k * Soundings.SEA + 14.0, -7.0)
				f.player.yaw = atan2(-s.dir.x, -s.dir.y)
				await pt.wait(0.4)
				assert(f.crossing.spots().size() == 1, "%d: %s" % [k, f.crossing.spots()])
				if k == 2: G.hero.hp = 40.0
				f.crossing.bowl(k)
				var said := []
				var t0 := Time.get_ticks_msec()
				while f.talk.on() and Time.get_ticks_msec() - t0 < 20000:
					await pt.get_tree().process_frame
					if not f.talk.line.is_empty() and (said.is_empty() or said[-1] != f.talk.line.text): said.append(f.talk.line.text)
					if f.talk.options.is_empty(): continue
					var says: Array = f.talk.options.map(func(x): return x.say)
					if k == 0 and n == 0: await pt.shot("kethra-bowl")
					n += 1
					said.append("  > " + String(says[0]))
					f.talk.pick(0)
				print("== bowl %d\n%s" % [k, "\n".join(said)])
				assert(not f.talk.on())
			print("bowls: %s %s, hp %d" % [Soundings.rec(h), Tale.rec(h).done.keys(), G.hero.hp])
			f.player.position = at.call(-3.0, -7.0)
			await pt.wait(0.6)
			assert(f.crossing.spots().size() >= 1)
			f.crossing.later()
			await pt.wait(0.5)
			await pt.shot("kethra-later1")
			var said2 := []
			var t3 := Time.get_ticks_msec()
			while f.talk.on() and Time.get_ticks_msec() - t3 < 20000:
				await pt.get_tree().process_frame
				if not f.talk.line.is_empty() and (said2.is_empty() or said2[-1] != f.talk.line.text): said2.append(f.talk.line.text)
				if f.talk.options.is_empty(): continue
				said2.append("  > " + String(f.talk.options[0].say))
				f.talk.pick(0)
			print("\n".join(said2))
			await pt.wait(4.0)
			await pt.shot("kethra-later2")
			assert(Tale.did(h, "later_afloat"))
		"night":
			Tale.mark(h, "far_knew")
			Soundings.go(h, "tenth")
			f.crossing.shut()
			await pt.wait(2.5)
			assert(not f.crossing.night.is_empty())
			await pt.shot("kethra-night1")
			pt.press("forward", true)
			var last_ := -1
			var t1 := Time.get_ticks_msec()
			var fast: bool = "fast" in want
			while f.crossing.night.get("nine", 9) < 0 and Time.get_ticks_msec() - t1 < 400000:
				await pt.wait(0.1)
				if fast: f.crossing.night.t = minf(f.crossing.night.t, 0.1)
				if fast: f.player.position += Vector3(s.dir.x, 0, s.dir.y) * 0.55
				if f.crossing.night.i != last_:
					last_ = f.crossing.night.i
					if last_ % 7 == 3: await pt.shot("kethra-night-%d" % last_)
					print("%d at %.0f s: %s" % [last_, (Time.get_ticks_msec() - t1) / 1000.0, f.talk.line.get("text", "")])
			for i in 9:
				await _until(func(): return not f.crossing.spots().is_empty(), 12.0)
				assert(not f.crossing.spots().is_empty(), "no step %d: %s" % [i, Soundings.to(s, f.flat(f.player.position))])
				f.crossing.spots()[0].do.call()
				await pt.wait(0.7)
				print("  step: %s" % f.talk.line.get("text", ""))
			await pt.shot("kethra-night-top")
			await _until(func(): return not f.crossing.spots().is_empty() and f.crossing.night.get("end", 0) == 2, 14.0)
			assert(f.crossing.spots()[0].label == "Knock")
			pt.press("forward", false)
			f.crossing.spots()[0].do.call()
			await _until(func(): return f.crossing.night.is_empty(), 25.0)
			assert(Tale.did(h, "night_hallow") and Soundings.step(w) == "home")
		"ride":
			for k in ["far_knew", "debt_went", "went_names"]: Tale.mark(h, k)
			if "ran" in want: Tale.mark(h, "went_run")
			Soundings.go(h, "home")
			f.crossing.start_boat()
			f.player.script_input = {"follow": true}
			f.player.yaw = atan2(s.dir.x, s.dir.y)
			f.player.pitch = -0.28
			var n := 0
			var t2 := Time.get_ticks_msec()
			while is_instance_valid(f) and not f.crossing.boat.is_empty() and n < 220:
				n += 1
				if n % 9 == 4: await pt.shot("kethra-ride-%02d" % (n / 9))
				if n % 9 == 0: print("  %.0f s: sea %d, u %.0f, y %.1f, bumps %d: %s" % [(Time.get_ticks_msec() - t2) / 1000.0, f.crossing.boat.k, f.crossing.boat.u, f.crossing.boat.y, f.crossing.boat.bumps, f.talk.line.get("text", "")])
				await pt.wait(0.25)
			await _until(func(): return not Shore.here(G.world), 15.0)
			assert(not Shore.here(G.world) and Tale.did(G.world, "seven_seas") and not G.field.player.carried)
			print("home: %s" % Almanac.said(G.world))
			await pt.shot("kethra-home")
	print("kethra ok, %s" % pt.case)

# ---------------------------------------------------------------- the ten nights
var _said3: Array = []
func _heard() -> void: # what is being said, once each
	var f: Node3D = G.field
	if not f.talk.line.is_empty() and (_said3.is_empty() or _said3[-1] != f.talk.line.text):
		_said3.append(f.talk.line.text)
		print("  %s%s" % [f.talk.line.name + ": " if f.talk.line.name != "" else "", f.talk.line.text])
func _quiet(secs := 40.0) -> void: # until everybody has finished
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < secs * 1000.0:
		_heard()
		var n: Nights = G.field.dungeon as Nights
		if n == null or not n.reading() and not G.field.talk.on() and G.field.talk.line.is_empty(): return
		await pt.wait(0.05)
func _to(p: Vector3, near := 1.3, secs := 14.0) -> void: # on foot
	var f: Node3D = G.field
	var t := Time.get_ticks_msec()
	var best := INF
	var stuck := 0
	while Time.get_ticks_msec() - t < secs * 1000.0 and f.dungeon is Nights:
		_heard()
		var gap: Vector3 = (p - f.player.position) * Vector3(1, 0, 1)
		if gap.length() < near: break
		stuck = stuck + 1 if gap.length() > best - 0.02 else maxi(stuck - 2, 0)
		best = minf(best, gap.length()) if stuck < 60 else INF
		f.player.yaw = lerp_angle(f.player.yaw, atan2(-gap.x, -gap.z) + (1.3 if stuck > 8 else 0.0), 0.3) # round whatever it is
		f.player.script_input = {"forward": true, "sprint": gap.length() > 9.0}
		await pt.wait(0.03)
	f.player.script_input = {"none": true}
	if f.dungeon is Nights and Vector2(p.x - f.player.position.x, p.z - f.player.position.z).length() > near + 0.1:
		print("  (put down at %s, having got to %s)" % [p, f.player.position])
		f.player.position = Vector3(p.x, f.player.position.y, p.z)
func _use(part := "") -> bool: # whatever is under your hand, if that is what it is
	var f: Node3D = G.field
	await _until(func(): return not f.interact_spot().is_empty() and (part == "" or part in f.interact_spot().label), 9.0)
	var s: Dictionary = f.interact_spot()
	if s.is_empty() or part != "" and not part in s.label:
		push_error("Nothing says \"%s\" here: %s" % [part, s.get("label", "nothing at all")])
		return false
	print("  [E] " + s.label)
	s["do"].call()
	return true
func _answer(part: String) -> void: # whatever they ask, this is what you say
	var f: Node3D = G.field
	await _until(func():
		_heard()
		return not f.talk.options.is_empty(), 20.0)
	for i in f.talk.options.size(): if part == "" or part in f.talk.options[i].say:
		print("  > " + f.talk.options[i].say)
		return f.talk.pick(i)
	push_error("Nobody can say \"%s\": %s" % [part, f.talk.options.map(func(o): return o.say)])
func nights() -> void: # nights-ID, nights-ID+wrong: read it aloud, do the job, and see what you come back with
	var want: PackedStringArray = pt.case.split("+")
	var id := want[0]
	var no := "wrong" in want
	G.new_game(int(want[1]) if want.size() > 1 and want[1].is_valid_int() else 4242, 1, 1, "knight", "Rowan")
	var w: World = G.world
	Tale.rec(w).erase("quiet")
	var f: Node3D = G.field
	var book: Dictionary = Relics.all(w).filter(func(q): return q.kind == "book" and q.id == id)[0]
	book.at = {"k": "hero", "on": ""}
	book.chapters = 1
	var t := TenNights.abbey(w, id)
	print("%s, at %s, by %s" % [id, t.name, TenNights.who(w, id)])
	w.s.hour += fposmod(4.2 - fmod(w.s.hour, 24.0), 24.0)
	f.place_player(t.pos + Vector2(4, 5))
	await pt.wait(1.2)
	var first: Dictionary = f.interact_spot()
	print("under your hand: %s" % first.get("label", "nothing"))
	assert(not TenNights.book_here(w, f.flat(f.player.position)).is_empty())
	var hour: float = w.s.hour
	Keepsakes.aloud(book)["do"].call()
	await _until(func(): return f.dungeon is Nights, 6.0)
	await pt.wait(1.4)
	var N: Nights = f.dungeon
	assert(N != null)
	await pt.shot("night-%s-0" % id)
	f.player.script_input = {"none": true}
	if id != "reach": await _quiet()
	match id:
		"dale":
			await _to(N._set.bed + Vector3(0, 0, 1.9))
			await _use("Kneel")
			await pt.wait(1.0)
			var n := 0
			while N.stage == "cut" and n < 3000:
				n += 1
				_heard()
				N.held = no or N.breathing() > 0.1
				if N._set.cut > 2.5 and not N._set.has("seen"):
					N._set["seen"] = true
					await pt.shot("night-dale-1")
				await pt.wait(0.03)
			N.held = false
			if not no:
				await _use("Wash")
				await pt.wait(0.6)
				await pt.shot("night-dale-2")
		"fell":
			await _to(Vector3(0.4, 0, 10.6))
			await _use("Take hold")
			var n := 0
			while N.stage != "end" and n < 6000:
				n += 1
				_heard()
				if N.stage == "hold":
					if N.t > 3.0 and not N._set.has("seen"):
						N._set["seen"] = true
						await pt.shot("night-fell-1")
					N.held = true
				else: N.held = N.stage == "count" and N.t > 0.85 * 2.0 + 0.15
				await pt.wait(0.02)
			N.held = false
			await pt.shot("night-fell-2")
		"reach":
			var n := 0
			while N.stage in ["", "watch"] and n < 6000 and is_instance_valid(N):
				n += 1
				_heard()
				var to: Vector3 = N._set.sail.position + Vector3.UP * 3.0 - f.player.cam.position
				f.player.yaw = atan2(-to.x, -to.z) + (1.2 if no and N.t > 8.0 else 0.0)
				f.player.pitch = atan2(to.y, Vector2(to.x, to.z).length())
				for k in 3: if N.stage == "watch" and N.t > 6.0 + k * 16.0 and not N._set.has("seen%d" % k):
					N._set["seen%d" % k] = true
					await pt.shot("night-reach-%d" % (k + 1))
				await pt.wait(0.03)
			if not no:
				await _quiet()
				await _use("Go down")
				await _until(func(): return f.talk.on(), 8.0)
				await pt.wait(1.6)
				print("on %s, gone %.1f, at %s, me %s, wick %s, carried %s" % [f.talk.on(), f.talk._gone, f.talk.at, f.player.position, N.crew.wick.position, f.player.carried])
				await pt.shot("night-reach-soup")
				await _answer("still see" if not "gone" in want else "gone")
		"holt":
			for i in 9:
				if N.stage == "end": break
				await _to(Vector3(9.0, 0, 7.6), 1.9)
				await _use("Take a board")
				if i == 0:
					await pt.wait(0.5)
					await pt.shot("night-holt-1")
				var at_: Vector3 = f.spots[0].pos
				await _to(at_, 1.9, 20.0)
				await _use()
				await pt.wait(0.4)
				if i in [2, 3]: await pt.shot("night-holt-%d" % i)
				if i in [2, 3]: await _quiet()
			await _quiet()
			await pt.shot("night-holt-4")
			await _to(Vector3(10.8, 0, 1.6), 1.6, 20.0)
			await _use("Stand in the door")
			await pt.wait(0.8)
			await pt.shot("night-holt-5")
		"burn":
			var list: Array = N.crew.keys()
			for i in list.size():

				await _to(Vector3(0, 0, 2.6), 0.8)
				await _use("Half")
				if N._set.left - (list.size() - i - 1) > 0 and i % 2 == 0 and not "eat" in want: await _use("Fill")
				var a: Actor = N.crew[list.filter(func(k): return not N._set.had.has(k))[0]]
				await _to(a.position + (Vector3(0, 0, 0.6) - a.position).normalized() * 0.4 + Vector3(0, 0, 0.5), 1.0)
				await _use("Give")
				await pt.wait(0.3)
				if i == 2: await pt.shot("night-burn-1")
			await _to(Vector3(0, 0, 2.8), 0.9)
			if "eat" in want: await _to(Vector3(0, 0, -1.4), 0.6)
			await _use("Hold up" if not "eat" in want else "Eat")
			await pt.wait(0.8)
			await pt.shot("night-burn-2")
		"mere":
			for i in N.ROWS:
				var lane: int = N._set.safe[i] if not no else (N._set.safe[i] + 1) % 3
				if i == 1:
					await _use("Tap")
					await pt.shot("night-mere-1")
				var from: Vector3 = f.player.position
				if N._set.row >= 0: await _to(Vector3((lane - 1) * N.CELL, 0, from.z), 0.5) # along the ice that you know
				await _to(Vector3((lane - 1) * N.CELL, 0, N._row(i)), 0.6)
				if no and N.stage == "end": break
				if i == 5: await pt.shot("night-mere-2")
			if not no:
				await _to(Vector3(0, 0, N._row(N.ROWS) + 1.0), 0.8)
				await _use("ear")
				await pt.wait(1.5)
				await pt.shot("night-mere-3")
		"crest":
			for i in 8:
				if N.stage == "end": break
				await _to(N.BELL + Vector3(0.2, 0, 1.6), 0.9)
				await _until(func():
					_heard()
					return N.stage == "ring", 14.0)
				for k in i + 1: 
					await _use("Ring")
					await pt.wait(0.35)
				if i == 1: await pt.shot("night-crest-1")
				if i != 3: continue
				await _quiet()
				await _use("Take the lamp")
				await _to(N._set.mere + Vector3(0, 0, 1.9), 0.8)
				await _use("Stand over")
				await _quiet()
				await pt.shot("night-crest-2")
				if no: 
					await _use("Say her name")
					break
				await _to(Vector3(N.BELL.x - 1.6, 0, 4.4), 0.9)
				await _quiet()
			await pt.shot("night-crest-3")
		"haven":
			for i in 5:
				await _to(Vector3(0, 0, -8.6 if i > 3 else N.PATH[i] + 1.0), 1.0, 20.0)
				await _until(func(): 
					_heard()
					return not f.talk.options.is_empty(), 12.0)
				await pt.shot("night-haven-%d" % (i + 1))
				await _answer("")
				await pt.wait(0.4)
		"wick":
			var where: int = 1
			await _to(N.HOLES[where] + Vector3(0, 0, -0.4), 1.6, 20.0)
			await _use("Under")
			await pt.wait(1.0)
			await pt.shot("night-wick-1")
			for i in 3:
				await _until(func():
					_heard()
					return not f.talk.options.is_empty() or N.stage == "bread", 20.0)
				if i < 2: await pt.shot("night-wick-%d" % (i + 2))
				var k: String = N._set.parade[N.n]
				var it: String = Tale.crew(k)[0]
				if no:
					it = f.talk.options.filter(func(o): return o.say != it)[0].say
				await _answer(it)
				await pt.wait(0.5)
				if no: break
			if no:
				await _quiet()
				print("  counting again: %s" % N.stage)
				assert(N.stage == "count")
				return print("nights ok, %s" % pt.case)
			await _until(func():
				_heard()
				return not f.spots.is_empty(), 20.0)
			await pt.shot("night-wick-4")
			await _use("Eat")
	await _until(func():
		_heard()
		return f.dungeon == null, 45.0)
	await pt.wait(1.5)
	_heard()
	assert(f.dungeon == null)
	await pt.shot("night-%s-home" % id)
	print("home at %s; learned %s; knows %s" % [Almanac.said(w), TenNights.learned(G.hero.h).keys(), G.hero.known.get(TenNights.art(id), "nothing of it")])
	assert(TenNights.learned(G.hero.h).has(id) == not (no or "gone" in want or "eat" in want))
	assert(TenNights.learned(G.hero.h).is_empty() or G.hero.known.has(TenNights.art(id)))
	assert(f.flat(f.player.position).distance_to(t.pos) < 30.0 and not f.player.posing and f.player.weapon_node.mesh != null)
	assert(f.env.background_mode == Environment.BG_SKY and w.s.hour >= hour)
	print("nights ok, %s" % pt.case)

func arts() -> void: # the ten old arts, each on a small crowd that means it
	G.new_game(4242, 1, 1, "knight", "Rowan")
	var w: World = G.world
	var f: Node3D = G.field
	var p: Player = f.player
	var h: Hero = G.hero
	for k in TenNights.ORDER: TenNights.learn(w, h.h, k)
	h.refresh(w)
	assert(TenNights.ORDER.all(func(k): return h.known.get(TenNights.art(k), "") == "night"))
	h.h.level = 20
	h.refresh(w)
	var spot: Vector2 = w.s.setts[0].pos + Vector2(260, 40)
	for i in 60: if w.land.ground(spot.x, spot.y) < 2.0 or w.land.biome_at(spot.x, spot.y) == Land.Biome.WATER or not w.land.water_at(spot).is_empty(): spot += Vector2(30, 17)
	w.s.hour += fposmod(12.0 - fmod(w.s.hour, 24.0), 24.0)
	var foes := func(n: int, r := 5.0) -> Array:
		for a in f.actors.duplicate(): if a != p: f.remove(a)
		p.buffs = []
		p.cds = {}
		p.veil = 0.0
		p.taunt = 0.0
		h.hp = h.st("max_hp")
		h.mp = h.st("max_mp")
		h.sp = h.st("max_sp")
		f.place_player(spot)
		p.script_input = {"none": true}
		var out := []
		for i in n:
			var a: Actor = f.spawn("bandit", Actor.MONSTER, p.position + Vector3(cos(i * TAU / n), 0, sin(i * TAU / n)) * r)
			a.aggro = 60.0
			out.append(a)
		return out
	var them: Array = foes.call(4)
	await pt.wait(0.5)
	# the careful cut
	p.cast("carefulcut")
	var kills: int = h.h.kills
	f.hit(p, them[0], 9999.0, "blade")
	await pt.wait(0.6)
	print("careful cut: down %s, spared %s, kills +%d, tilt %.2f" % [them[0].dead, them[0].spared, h.h.kills - kills, them[0].model.rotation.x])
	assert(them[0].dead and them[0].spared and h.h.kills == kills)
	await pt.shot("arts-carefulcut")
	p.buffs = []
	f.hit(p, them[1], 9999.0, "blade")
	assert(them[1].dead and not them[1].spared and h.h.kills == kills + 1)
	# the weight
	them = foes.call(4)
	var mate: Actor = f.spawn("spearman", G.nation(), p.position + Vector3(1.5, 0, 0))
	p.cast("takeweight")

	f._wound(p, 99999.0, them[0]) # and not a real blow: one that size also teaches you armour, and you level, and are well again
	f.hit(them[0], mate, 99999.0, "blade")
	print("weight: you %.0f, them %.0f" % [h.hp, mate.hp])
	assert(h.hp >= 0.9 and h.hp < 40.0 and not p.dead and not mate.dead and mate.hp >= 0.9)
	# the long look
	them = foes.call(1, 6.0)
	them[0].position = p.position + Vector3(0, 0, -110)
	p.yaw = 0.0
	p._camera(1.0)
	p.pitch = atan2(them[0].chest().y - p.cam.position.y, 110.0)
	p._camera(1.0)
	p.cast("longlook")
	print("long look: %s" % them[0].status)
	assert(them[0].status.get("mark", 0.0) > 25.0)
	# the door
	them = foes.call(6, 4.0)
	p.cast("standdoor")
	var nearest := INF
	for i in 30:
		await pt.wait(0.1)
		for a in them: nearest = minf(nearest, a.position.distance_to(p.position))
	print("door: nearest %.2f, moved %.2f, armour %.0f" % [nearest, f.flat(p.position).distance_to(spot), p.armor])
	assert(nearest > 1.6 and p.armor >= 120.0)
	await pt.shot("arts-standdoor")
	# the fire
	them = foes.call(2)
	p.cast("keepitin")
	f.hit(p, them[0], 1.0, "blade")
	print("keep it in: %s" % them[0].status)
	assert(them[0].status.has("burn"))
	await pt.wait(0.3)
	assert(is_instance_valid(f.arts._glow))
	# the bell
	them = foes.call(5, 9.0)
	p.cast("answering")
	assert(them.all(func(a): return a.stagger > 2.0))
	print("bell: %s" % [them.map(func(a): return snappedf(a.stagger, 0.1))])
	# say it
	them = foes.call(1, 20.0)
	mate = f.spawn("spearman", G.nation(), p.position + Vector3(1.5, 0, 0))
	p.cast("sayit")
	assert(mate.mod("f_brave") > 0.0 and p.mod("f_brave") > 0.0)
	# not here
	them = foes.call(4)
	await pt.wait(0.8)
	var seen_by: int = them.filter(func(a): return a.target == p).size()
	p.cast("nothere")
	f.hit(p, them[0], 5.0, "blade")
	await pt.wait(1.2)
	print("not here: %d had seen you, now %d; veil %.1f" % [seen_by, them.filter(func(a): return is_instance_valid(a) and not a.dead and a.target == p).size(), p.veil])
	assert(seen_by > 0 and p.veil > 3.0 and them.all(func(a): return a.dead or a.target != p))
	# wait for me
	them = foes.call(0)
	mate = f.spawn("spearman", G.nation(), p.position + Vector3(1.5, 0, 0))
	mate.leader = p
	mate.hp = mate.max_hp * 0.3
	p.cast("waitforme")
	assert(mate.order == "hold" and mate.mod("f_wait") > 0.0)
	p.position += Vector3(0, 0, 30)
	await pt.wait(0.6)
	p.position = mate.position + Vector3(2, 0, 0)
	await pt.wait(0.6)
	print("wait for me: %.0f of %.0f, order %s" % [mate.hp, mate.max_hp, mate.order])
	assert(mate.hp > mate.max_hp * 0.6 and mate.order == "with")
	# and the ice, which wants the sea
	for a in f.actors.duplicate(): if a != p: f.remove(a)
	var shore: Vector2 = spot
	var way := Vector2.RIGHT
	for k in 720:
		var d := Vector2.from_angle(k * TAU / 24.0)
		var q: Vector2 = spot + d * (40.0 * (1 + k / 24))
		if w.land.ground(q.x, q.y) < -1.2:
			shore = q
			way = d
			break
	while w.land.ground(shore.x, shore.y) < 0.3: shore -= way
	f.place_player(shore)
	p.cds = {}
	h.mp = h.st("max_mp")
	p.yaw = atan2(-way.x, -way.y)
	p.rotation.y = p.yaw
	await pt.wait(1.5)
	p.cast("safeice")
	p.script_input = {"forward": true}
	var wet := 0
	for i in 40:
		await pt.wait(0.1)
		if f.in_water(p.position): wet += 1
	p.script_input = {"none": true}
	print("safe ice: %.0f paces out over %.1f of water, at %.2f, wet %d of 40, %d floes" % [f.flat(p.position).distance_to(shore), -w.land.ground(f.flat(p.position).x, f.flat(p.position).y), p.position.y, wet, f.arts._floes.size()])
	await pt.shot("arts-safeice")
	assert(wet <= 4 and p.position.y > -0.1 and f.flat(p.position).distance_to(shore) > 8.0)
	print("arts ok")

func marks() -> void: # marks-mug, -peg, -boots, -cushion ...: what they keep for you, the fire in the square, the box by the last stone, and an empty village: marks-empty+left
	var bits: PackedStringArray = pt.case.split("+")
	Talk.hasty = true
	G.new_game(4242, 0, 1, "ranger", "Rowan", true)
	await pt.wait(0.5)
	var f: Node3D = G.field
	var w: World = G.world
	w.s.player_nation = 0
	if bits[0] == "empty":
		var h: Dictionary = w.s.hamlets.filter(func(x): return not x.has("village"))[0]
		w.set_owner(w.s.counties[h.county].seat, G.nation())
		h.empty = 20.0
		w.s.hour = floorf(w.s.hour / 24.0) * 24.0 + 34.0
		var q: Dictionary = Marks.spots(w).filter(func(x): return x.hamlet == h.id)[0]
		await _see({"id": "who_lives", "scene": "who_lives", "script": true}, {"pos": q.pos}, Array(bits.slice(1)))
		print("%s: %s" % [h.name, Marks.folk(w, h)])
		return print("marks ok, empty")
	var t: Dictionary = w.s.setts.filter(func(x): return x.type == 1 and x.owner == G.nation())[0]
	Marks.warm(w, t.id, 9.0)
	w.s.marks.pegs[t.id].what = bits[0]
	for i in 3:
		w.s.hour += 24.0
		for k in ["foot", "bury", "watch"]: Marks.again(w, k, t.id, t.pos + Vector2(0, World.radius(t) + 14.0))
	w.s.hour = floorf(w.s.hour / 24.0) * 24.0 + 24.0 + 22.5
	f.place_player(t.pos + Vector2(0, World.radius(t) + 18.0))
	await pt.wait(3.0)
	f.player.yaw = 0.3
	await pt.shot("marks-%s-stone" % bits[0])
	f.place_player(t.pos + Vector2(0, World.radius(t) - 6.0))
	await pt.wait(2.0)
	var k: Keeping = f.keeping
	assert(k.town and k.fire != Vector3.INF and k.shelf != Vector3.INF, "fire %s, shelf %s" % [k.fire, k.shelf])
	var fire: Vector3 = k.fire + k.town._org
	var from: Vector3 = fire + (k.town._org - fire).normalized() * 3.2
	f.player.position = f.at(f.flat(from))
	f.player.yaw = atan2(f.player.position.x - fire.x, f.player.position.z - fire.z)
	f.player.pitch = -0.15
	await pt.wait(1.5)
	await pt.shot("marks-%s-fire" % bits[0])
	print(f.interact_spot().get("label", "nothing here"))
	var room: Dictionary = k.town.rooms.filter(func(q): return q.id.ends_with("tavern"))[0]
	var shelf: Vector3 = k.shelf + k.town._org
	f.player.position = room.c.lerp(Vector3(shelf.x, room.c.y, shelf.z), 0.45)
	f.player.yaw = atan2(f.player.position.x - shelf.x, f.player.position.z - shelf.z)
	f.player.pitch = -0.2
	await pt.wait(1.5)
	var looks: Array = f.keeping.spots()
	await pt.shot("marks-%s-inn" % bits[0])
	assert(not looks.is_empty(), "far %.1f" % f.player.position.distance_to(shelf))
	looks[0].do.call()
	await pt.wait(0.8)
	await pt.shot("marks-%s-look" % bits[0])
	print(f.talk.line.text)
	var was: float = w.s.hour
	Keepsakes.by_a_hearth(t)
	await pt.wait(0.4)
	await pt.shot("marks-%s-sit" % bits[0])
	Keepsakes.told(Deeds.small(w), false)
	await pt.wait(1.0)
	assert(absf(fmod(w.s.hour, 24.0) - 6.0) < 0.6 and w.s.hour > was and w.s.nights[-1].who == "you")
	print("marks ok, ", bits[0])

func loose() -> void: # loose-room: the government in the back of an inn, and two callers at one table. loose-host+horn, loose-host+letter: the marshal, and a quick way out
	var bits: PackedStringArray = pt.case.split("+")
	G.new_game(4242, 1, 1, "ranger", "Rowan", true, 0, "", 10 if bits[0] == "room" else 3)
	await pt.wait(0.5)
	var f: Node3D = G.field
	var w: World = G.world
	G.hero.h.gold = 500
	G.hero.h.influence = 80.0
	if bits[0] == "room":
		var was: int = w.s.player_nation
		w.s["fire"] = f.flat(f.player.position)
		Realms._fall(w, w.nation(was))
		w.s.fates = [{"id": "magister", "stage": "named", "h": 0.0, "omens": 0.0, "clues": [], "rival": -1, "ending": "", "acts": 0, "asked": ["first", "named"]}]
		var sid: int = w.s.exile.sid
		for t in w.s.setts: if t.home == was: t["mood"] = 0.2
		f.place_player(w.s.setts[sid].pos)
		await pt.wait(2.0)
		G.ui.open_town(sid, "tavern")
		await pt.wait(0.6)
		await pt.shot("loose-room")
		var press := func(what: String) -> void:
			for b in G.ui.find_children("*", "Button", true, false): if b.is_visible_in_tree() and b.text.begins_with(what) and not b.disabled:
				b.pressed.emit()
				return
			assert(false, "no button: " + what)
		press.call("Report")
		await pt.wait(0.3)
		press.call("Pay the rent")
		await pt.wait(0.3)
		await pt.shot("loose-room-2")
		press.call("\"There's a place")
		await pt.wait(0.8)
		assert(not w.nation(was).has("fallen") and G.nation() == was and not Unsworn.now(G.hero.h), "nobody went home")
		print(w.s.log.filter(func(x): return x.kind == "story")[0].text)
		return print("loose ok, room")
	w.s.graves = [{"id": 1, "pos": f.flat(f.player.position) + Vector2(300, 0), "n": 9000.0, "left": 8000.0, "sid": 0, "near": w.s.setts[0].name, "h": 0.0}]
	w.s.fates = [{"id": "oldhost", "stage": "named", "h": 0.0, "omens": 0.0, "clues": [], "rival": -1, "ending": "", "acts": 0}]
	Fate._rise(w, w.s.fates[0])
	if "horn" in bits:
		var p: Dictionary = w.s.provinces.filter(func(x): return not w.s.nations.any(func(n): return n.id != G.nation() and w.s.counties[w.s.setts[n.capital].county].province == x.id))[0]
		p.arch = DB.PROVINCES.find(DB.PROVINCES.filter(func(x): return x.relic == LooseEnds.HORN)[0])
		for t in w.s.setts: if t.county in p.counties: w.set_owner(t.id, G.nation())
	f.place_player(w.s.pois[w.s.fates[0].poi].pos + Vector2(30, 0))
	await pt.wait(1.5)
	var list: Array = Destinies.deeds(w.s.fates[0])
	for d in list: print("%s | %s | %s" % [d.text, d.block, d.note])
	var mine: Array = list.filter(func(d): return d.text.begins_with("Sound" if "horn" in bits else "Give her"))
	assert(mine.size() == 1 and mine[0].block == "", str(mine))
	mine[0].do.call()
	await pt.wait(1.0)
	assert(LooseEnds.host_was(w) == ("horn" if "horn" in bits else "forged"))
	await pt.shot("loose-host")
	print("%s\nloose ok, host" % w.s.fates[0].tale)
