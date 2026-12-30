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
		if k == "told_nobody": Tale.rec(w)["told"] = "nobody"
		elif not k.ends_with("_here"): Tale.mark(w, k.get_slice("|", 0))
	for x in Story.all(): # everything before it has been and gone
		if x.id == q.id: break
		Tale.rec(w).get_or_add("occ", {})[x.id] = {"state": "done", "pos": Vector2.ZERO, "sid": -1, "h": 0.0}
	if q.has("after"): Tale.rec(w).done[q.after[0]] = w.s.hour - q.after[1] * 24.0 - 1.0
	var t: float = q.from[0] * 96.0 + q.from[1] + q.from[2] / 24.0 + 0.012 if q.has("from") else floorf(Story.now(w)) + (q.hours[0] + 0.3 if q.has("hours") else 12.0) / 24.0
	w.advance(fposmod(t * 24.0 - w.s.hour, 24.0))
	w.s["born"] = roundf(t - w.s.hour / 24.0)
	Roster.rec(w).left = maxi(276 - 2 * Almanac.days(w), 0)
	f.after_time_skip()
	await pt.wait(1.0)
	f.occasion._t = 0.0
	await pt.wait(0.8)
	var rec := Story.at(w, q.id)
	print("%s, %s: %s at %s, %s" % [q.id, Almanac.said(w), rec.get("state", "nothing"), rec.get("pos", ""), w.s.setts[rec.sid].name if rec.get("sid", -1) >= 0 else "in the open"])
	assert(rec.get("state", "") == "open", "Its day has come, and nothing has")
	if q.scene == "": return
	w.s.armies.map(func(a): if a.pos.distance_to(rec.pos) < 1200.0 and not a.state in ["siege"]: a.pos += Vector2(5000, 0))
	var at: Vector2 = rec.pos if q.get("at", "") != "you" else Vector2(w.s.setts[People.stage(w).get("fair", 0)].pos + Vector2(260, 40))
	if q.get("at", "") == "you": # somewhere with room for it
		var r: float = Content.file("scenes/" + q.scene).get("set", {}).get("r", 5.0)
		at = f.occasion._room(at, r, 400, 0.7) + Vector2(0, r + 7.0)
		f.player.yaw = 0.0
	f.place_player(at + Vector2(0, 90.0 if q.get("at", "") != "you" else 0.0))
	for i in 80:
		await pt.wait(0.1)
		if f.occasion.on() and (f.occasion.rest.is_empty() or is_instance_valid(f.occasion.rest[0])): break
	assert(f.occasion.on(), "Nobody has put anything up")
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
		if f.talk.on(): break
	assert(f.talk.on(), "Nobody says anything")
	Talk.hasty = false
	await pt.wait(1.2)
	await pt.shot("day-%s-first" % q.id)
	Talk.hasty = true
	var said := []
	var t0 := Time.get_ticks_msec()
	var shots := 0
	while f.talk.on() and Time.get_ticks_msec() - t0 < 60000:
		await pt.get_tree().process_frame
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
	assert(not f.talk.on(), "It never ended")
	assert(want.is_empty(), "Nobody asked: %s" % [want])
	await pt.wait(1.0)
	await pt.shot("day-%s-after" % q.id)
	assert(Story.at(w, q.id).state == "done")
	print("done: %s, nights %d, rank %s, told %s" % [Tale.rec(w).done.keys(), Book.count(w), Tale.rec(w).get("rank", 0), Tale.rec(w).get("told", "")])
	print("day ok, %s" % pt.case)
