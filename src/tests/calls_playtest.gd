extends RefCounted
## Destinies that come and find you: somebody walks up on the road, asks, and gets each kind of answer. Then the screen, the map, the journal, the fire and the end.
var pt: Node
func _init(p: Node) -> void: pt = p

func _press(like: String) -> bool:
	for b in G.ui.panel.find_children("*", "Button", true, false):
		if like in b.text and not b.disabled:
			b.pressed.emit()
			return true
	return false
func _words() -> String:
	var out := ""
	for l in G.ui.panel.find_children("*", "RichTextLabel", true, false): out += l.get_parsed_text() + "\n"
	return out
func _only(id: String, stage := "omens") -> Dictionary: # one story, ready to begin
	var w: World = G.world
	w.s.fates = [{"id": id, "stage": "buried", "h": 0.0, "omens": 0.0, "clues": [], "rival": 0, "ending": "", "acts": 0}]
	var f: Dictionary = w.s.fates[0]
	Fate.dawn(w)
	assert(f.stage == "omens" and f.clues.size() == 12, f.stage)
	if stage != "omens":
		for i in Fate.ENOUGH: Fate.find(w, f, f.clues[i])
		assert(f.stage == "named")
	if stage == "rising":
		f["asked"] = ["first", "named"]
		Fate._rise(w, f)
	G.hero.h.erase("called")
	return f
func _open_ground() -> void:
	var f: Node3D = G.field
	var t: Dictionary = G.world.nearest_sett(f.flat(f.player.position))
	for i in 24:
		f.place_player(t.pos + Vector2.from_angle(i * TAU / 24.0) * (World.radius(t) + 70.0))
		await pt.wait(0.3)
		if f.caller.quiet() and not f.in_danger: return
func _until(what: Callable, secs: float) -> bool:
	for i in int(secs * 5.0):
		if what.call(): return true
		await pt.wait(0.2)
	return false
func _met() -> bool: # they come up to you by themselves
	return await _until(func(): return G.ui.panel.visible and G.field.caller.open_, 30.0)

func run(part := 0) -> void:
	var w: World = G.world
	var h: Dictionary = G.hero.h
	var c: Caller = G.field.caller
	h.gold = 600
	h.influence = 60.0
	h.retinue = [Company.sign_on(w, {"type": "spearman", "name": "Edda Pike"}), Company.sign_on(w, {"type": "archer", "name": "Tam Oakes"})]
	G.hero.refresh(w)
	G.pass_time(fposmod(10.0 - fmod(w.s.hour, 24.0), 24.0))
	w.s.fates = []
	await _open_ground()
	if part == 1:
		await _others(w, h, c)
		return
	# taken up
	var f := _only("farsails")
	assert(await _until(func(): return is_instance_valid(c.who), 8.0), "Somebody has been sent to find you")
	await pt.wait(1.6)
	await pt.shot("calls-coming")
	assert(await _met())
	assert("kettle" in _words() and h.get("called", -1.0) < 0.0)
	await pt.shot("calls-asked")
	assert(_press("Take me through it"))
	assert(Callers.mine(f) and Fate.found(f).size() == 1)
	await pt.shot("calls-taken")
	assert(_press("Go on") and not G.ui.panel.visible)
	assert(await _until(func(): return not is_instance_valid(c.who), 25.0), "They have somewhere to be")
	var on := Callers.goal(w, f)
	assert(on.has("pos") and Callers.marks(w).size() == 1)
	await pt.shot("calls-screen")
	# you do what it says, and there is somebody else to ask
	for i in 5:
		var q := Callers.lead(w, f)
		for key in ["pid", "hamlet", "poi"]: if q.has(key): G.find_thread(Fate.clue_at(w, key, q[key]))
		assert(q.found and (Callers.lead(w, f).is_empty() or Callers.lead(w, f) != q))
	assert(f.stage == "named")
	G.ui.open_journal()
	await pt.shot("calls-journal")
	assert("It is yours" in _words() and _press("Look closely"))
	await pt.shot("calls-board")
	assert("Coal, one" in _words())
	G.ui.close()
	await pt.key(KEY_M)
	await pt.shot("calls-map")
	assert(_press("Show and mark"))
	await pt.shot("calls-map-near")
	G.ui.close()
	print("calls ok")

func _others(w: World, h: Dictionary, c: Caller) -> void:
	# put off three times, by closing the page and by saying so
	var f := _only("reavers")
	f.erase("again")
	await _open_ground()
	assert(await _met())
	var gold: int = h.gold
	G.ui.close()
	await pt.wait(0.4)
	assert(f.put_off == 1 and h.gold < gold, "Turning your back is an answer")
	for i in 2:
		c._drop()
		f["again"] = 0.0
		h.erase("called")
		await _open_ground()
		assert(await _met())
		assert(_press("Ships come and go"))
		if i == 1: await pt.shot("calls-refused")
		assert(_press("Go on"))
		await pt.wait(0.3)
	assert(f.put_off == 3 and f.get("forced", false) and Callers.mine(f) and Callers.beat(w, f) == "")
	for d in 2: G.pass_time(24.0)
	assert(Fate.active(f), "It has stopped asking: %s" % f.stage)
	# the ones that find you when you stop
	c._drop()
	f = _only("magister", "rising")
	assert(Callers.due(w, h).beat == "rising")
	await _open_ground()
	await pt.wait(2.0)
	assert(not is_instance_valid(c.who) and not G.ui.panel.visible, "Nobody walks up to you with this one")
	G.camp_rest(false)
	assert(await _met())
	await pt.shot("calls-nobody")
	assert(_press("Keep the spoon"))
	assert(_press("Go on"))
	# at night, on a hill
	f = _only("oldhost", "rising")
	G.pass_time(fposmod(23.0 - fmod(w.s.hour, 24.0), 24.0))
	h.erase("called")
	await _open_ground()
	assert(await _until(func(): return is_instance_valid(c.who) and c.who.position.distance_to(G.field.player.position) < 9.0, 20.0))
	await pt.shot("calls-rank")
	assert(await _met())
	assert(_press("Not yet"))
	assert(_press("Go on"))
	# left to somebody else, and how it ended
	G.pass_time(12.0)
	c._drop()
	f = _only("double", "named")
	h.erase("called")
	await _open_ground()
	assert(await _met())
	assert(_press("They are looking into it"))
	await pt.shot("calls-left")
	assert(f.stance == "theirs" and _press("Go on"))
	var q: Dictionary = Rivals.by_id(w, 0)
	Fate.rival_settles(w, f, q)
	h.erase("called")
	assert(f.stage == "resolved" and await _met())
	assert("It is over" in _words())
	await pt.shot("calls-over")
	assert(_press("Go on"))
	await pt.wait(1.5)
	assert(not G.ui.panel.visible and Callers.due(w, h).is_empty())
	print("calls ok")
