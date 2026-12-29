extends RefCounted
## Doors, locks and what is behind them, done by a player who walks and presses the button. houses-SEED.CASE
var p                         # the playtest node: wait(), shot()
var f

func _init(node) -> void: p = node

func _spot(like: String) -> Dictionary:
	for s in f.spots if f.dungeon else f.prowl.spots(): if s.label.contains(like): return s
	return {}
func _go(to: Vector3, near := 0.5, walk := true, most := 30.0) -> bool:
	var t := 0.0
	f.player.walking = walk
	while t < most:
		var me: Vector3 = f.player.position
		if Vector2(to.x - me.x, to.z - me.z).length() < near:
			f.player.script_input = {"none": true}
			return true
		var v: Vector3 = f.waypoint(me, to) - me
		f.player.yaw = atan2(-v.x, -v.z)
		f.player.script_input = {"none": true, "forward": true}
		await p.wait(0.05)
		t += 0.05
	f.player.script_input = {"none": true}
	print("  stuck at %s going to %s" % [f.player.position, to])
	return false

func _stairs(d: Interior, to: int) -> void: # up or down one flight, on foot, by the button at the bottom of it
	var s := d._flight(d.isle(f.player.position), to)
	assert(await _go(d.waypoint(f.player.position, _there(d, to)), 0.7, true, 14.0), "cannot reach the stairs")
	d.climb(s)
	await p.wait(0.2)
func _there(d: Interior, to: int) -> Vector3:
	for i in d.hp.rooms.size(): if d.hp.rooms[i].floor == to: return HousePlan.mid(d.hp.rooms[i].rect)
	return Vector3.ZERO

func open_lock(most := 60.0) -> bool: # a patient hand, through the same overlay
	var lp: LockPick = G.ui.lockpick
	var t := 0.0
	lp.hold = false
	await p.wait(0.4)
	while lp.visible and t < most:
		var l := lp.lock
		var i := Locks.binding(l)
		if i < 0:
			await p.wait(0.1)
			t += 0.1
			continue
		if l.pin != i:
			lp._move(1)
			await p.wait(0.08)
			t += 0.08
			continue
		lp.hold = l.at[i] < l.need[i] - 0.012
		await p.get_tree().process_frame
		t += p.get_process_delta_time()
	return not lp.visible and Locks.open(lp.lock)

func pick_house(town: Town, ok: Callable) -> Dictionary:
	var all: Array = f.prowl.doors(town).duplicate()
	for k in 3: all.append({"i": Houses.FAR + k, "at": Vector2(3, 5)})
	for d in all:
		var h: Dictionary = f.prowl.of(town.t.id, d.i)
		if ok.call(h, d): return {"h": h, "at": town.position + Vector3(d.at.x, 0, d.at.y)}
	return {}
func look(yaw: float, pitch := -0.12) -> void:
	f.player.yaw = yaw
	f.player.pitch = pitch
func inside(town: Town, kind: String, hour: float, welcome := "") -> Interior:
	f.world.s.hour = 48.0 + hour
	var got := pick_house(town, func(h, _d): return h.kind == kind and h.trouble == "" if not kind in Interior.FOES and kind != "hiding" else h.trouble == kind)
	if got.is_empty(): return null
	f.player.position = f.resolve(got.at, 0.5)
	f.prowl.enter(town.t, got.h, welcome)
	return f.dungeon as Interior

func begin(seed_: int, type: int, foe := false) -> Town:
	G.new_game(seed_, 0, 1, "nightblade", "Test")
	f = G.field
	var w: World = f.world
	for n in w.s.nations: n.think = INF
	for a in w.s.armies: w._idle(a, 90000.0)
	G.hero.h.gold = 300
	var t: Dictionary = w.s.setts.filter(func(x): return x.type == type and (w.at_war(x.owner, G.nation()) if foe else x.owner == G.nation()))[0]
	f.place_player(t.pos + Vector2(3, 5))
	await p.wait(2.5)
	return f.towns[t.id]

func play(seed_: int, what: String) -> void:
	match what:
		"look": await _look_round(seed_, ["home", "tall", "hovel", "shop", "workshop", "temple"], 13.0, 2)
		"look2": await _look_round(seed_, ["exchange", "barracks", "warehouse", "keep", "hall", "school", "store"], 11.0, 2)
		"night": await _look_round(seed_, ["home", "shop", "tall", "barracks"], 1.0, 2)
		"trouble": await _look_round(seed_, ["squatters", "smugglers", "gang", "bones", "hiding"], 14.0, 2)
		_: await call("_" + what, seed_)

func _look_round(seed_: int, kinds: Array, hour: float, type: int) -> void:
	var town: Town = await begin(seed_, type)
	for k in kinds:
		var d := inside(town, k, hour, "guest")
		if d == null:
			print("no %s here" % k)
			continue
		G.ui.hud.toasts.clear()
		look(0.0)
		await p.wait(0.5)
		await p.shot("%s-0" % k)
		var n := 0
		for i in d.hp.rooms.size():
			var q: Dictionary = d.hp.rooms[i]
			if i == 0 or n > 3: continue
			n += 1
			f.player.position = d.resolve(d.hp.somewhere(i, G.rng), 0.45)
			var to: Vector3 = HousePlan.mid(q.rect) - f.player.position
			look(atan2(-to.x, -to.z), -0.22)
			await p.wait(0.35)
			await p.shot("%s-%d-%s" % [k, n, q.role])
		print("%s: %d rooms, %d people, %d lights, %d fps" % [k, d.hp.rooms.size(), d.people.size(), d.lights.size(), Engine.get_frames_per_second()])
		f.leave_house()
		await p.wait(0.3)

func _lock(seed_: int) -> void: # by night, through the door, to the chest, and out again
	var town: Town = await begin(seed_, 1)
	var w: World = f.world
	w.s.hour = 49.5
	f.after_time_skip()
	await p.wait(1.0)
	var got := pick_house(town, func(h, _d): return h.kind == "home" and h.trouble == "" and h.grade == 1)
	f.player.position = f.resolve(got.at, 0.5)
	await p.wait(0.5)
	var s := _spot("house")
	assert(not s.is_empty(), "no door to try")
	s.do.call()
	await p.wait(0.3)
	await p.shot("door")
	G.ui.close()
	f.prowl.pick(town.t, got.h)
	await p.wait(0.4)
	G.ui.lockpick.hold = true
	await p.wait(0.35)
	await p.shot("lock")
	assert(await open_lock(), "the lock would not open: %s" % G.ui.lockpick.lock)
	await p.wait(0.8)
	var d := f.dungeon as Interior
	assert(d != null, "the lock is open and nothing happened")
	await p.shot("in")
	print("inside: %s" % [d.people.map(func(x): return [x.who.name, x.asleep])])
	var gold: int = G.hero.h.gold
	var x: Dictionary = d.hp.things.filter(func(q): return q.act == "chest")[0]
	for k in 3: if d.isle(f.player.position) != d.isle(x.stand): await _stairs(d, d.isle(x.stand))
	assert(await _go(x.stand, 0.5, true, 14.0), "cannot reach the chest")
	await p.wait(0.3)
	s = _spot("chest")
	assert(not s.is_empty(), "no chest within reach: %s" % [f.spots.map(func(q): return q.label)])
	s.do.call()
	await p.wait(1.0)
	await p.shot("chest")
	await p.wait(3.0)
	print("took %s, gold %d to %d" % [d.took, gold, G.hero.h.gold])
	assert(d.took.n == 1 and G.hero.h.gold >= gold)
	for k in 3: if d.isle(f.player.position) != 0: await _stairs(d, 0)
	assert(await _go(d.entry, 0.6), "cannot get out")
	f.leave_house()
	await p.wait(0.5)
	assert(f.dungeon == null and Houses.rec(town.t, got.h.i).lock == 1)
	assert(f.flat(f.player.position).distance_to(f.flat(got.at)) < 4.0, "put down somewhere else")
	print("out again; the case: %s" % [w.s.cases.back()])

func _caught(seed_: int) -> void: # by day, in somebody's kitchen: the question, the shout, and the watch
	var town: Town = await begin(seed_, 1)
	var got := pick_house(town, func(h, _d):
		f.world.s.hour = 48.0 + 19.0
		return h.kind in ["home", "tall"] and h.trouble == "" and Houses.inside(f.world, town.t, h).any(func(q): return not q.asleep))
	f.world.s.hour = 48.0 + 19.0
	f.player.position = f.resolve(got.at, 0.5)
	f.prowl.enter(town.t, got.h, "")
	var d := f.dungeon as Interior
	var a: Actor = d.people.filter(func(q): return not q.asleep)[0].a
	f.player.position = d.resolve(a.position - a.basis.z * 2.5, 0.45)
	if d.isle(a.position) != d.isle(f.player.position) or not d.sees(a.position, f.player.position): f.player.position = d.resolve(a.position + Vector3(0.9, 0, 0.9), 0.45)
	look(atan2(-(a.position - f.player.position).x, -(a.position - f.player.position).z))
	var t := 0.0
	while not G.ui.panel.visible and t < 12.0:
		await p.wait(0.1)
		t += 0.1
		if absf(t - 0.6) < 0.05: await p.shot("eye")
	print("noticed after %.1f s, light %.2f" % [t, f.prowl.bright(f.player.position)])
	assert(G.ui.panel.visible, "nobody minds")
	await p.shot("caught")
	G.ui.close()
	await p.wait(0.5)
	assert(f.prowl.alarm > 0.0, "nobody shouted")
	await p.shot("alarm")
	f.prowl.alarm = 0.4
	await p.wait(1.0)
	assert(G.ui.panel.visible and f.dungeon == null, "the watch did not come")
	await p.shot("watch")

func _foes(seed_: int) -> void: # an enemy barracks: the roster, and swords
	var town: Town = await begin(seed_, 2, true)
	f.world.s.hour = 49.0
	var got := pick_house(town, func(h, _d): return h.kind == "barracks")
	f.player.position = f.resolve(got.at, 0.5)
	f.prowl.enter(town.t, got.h, "")
	var d := f.dungeon as Interior
	for q in d.people: q.a.set_meta("settled", true)
	var was: float = town.t.garrison
	for act in ["roster", "strings", "coat"]:
		var x: Dictionary = d.hp.things.filter(func(q): return q.act == act)[0]
		f.player.position = d.resolve(x.stand, 0.45)
		await p.wait(0.4)
		var s := _spot(Houses.ACTS[act].text)
		assert(not s.is_empty(), "%s cannot be done: %s" % [act, f.spots.map(func(q): return q.label)])
		s.do.call()
		await p.wait(Houses.ACTS[act].secs + 0.4)
	assert(G.nation() in Siege.fort(f.world, town.t).known and town.t.garrison < was and G.hero.h.has("coat"))
	print("garrison %d to %d; %s" % [was, town.t.garrison, f.world.s.ledger.map(func(q): return q.text)])
	for q in d.people: q.a.remove_meta("settled")
	f.prowl._to_arms(d)
	await p.wait(4.0)
	await p.shot("swords")
	assert(f.actors.any(func(a): return a.side == town.t.owner and not a.calm and a.target == f.player), "nobody draws")
	f.leave_house()

func _street(seed_: int) -> void: # the night watch, a pocket, and a fence
	var town: Town = await begin(seed_, 2)
	f.world.s.hour = 49.0
	f.after_time_skip()
	await p.wait(2.5)
	assert(f.prowl.patrol.size() == 2, "nobody keeps watch")
	var a: Actor = f.prowl.patrol[0]
	f.player.position = f.resolve(a.position + a.basis.z * 6.0, 0.5)
	look(atan2(-(a.position - f.player.position).x, -(a.position - f.player.position).z))
	await p.wait(0.8)
	await p.shot("watch")
	var was: Vector3 = a.position
	await p.wait(3.0)
	print("the watch walked %.1f m" % a.position.distance_to(was))
	assert(a.position.distance_to(was) > 1.5)
	f.world.s.hour = 60.0
	f.after_time_skip()
	await p.wait(2.0)
	var who: Actor = null
	for x: Actor in f.actors: if x.calm and x.side < 0 and x != f.player: who = x
	f.player.walking = true
	f.player.position = who.position + who.basis.z * 1.2
	await p.wait(0.1)
	var s := _spot("pocket")
	print("behind %s: %s" % [who.title, s.get("label", "nothing")])
	if not s.is_empty(): s.do.call()
	await p.wait(1.8)
	G.ui.close()
	Swag.take(f.world, G.hero.h, {"name": "six silver spoons", "worth": 60.0, "sid": town.t.id, "nation": town.t.owner, "h": 0.0})
	G.ui.open_fence(town.t.id)
	await p.wait(0.3)
	await p.shot("fence")
	var gold: int = G.hero.h.gold
	for q in G.fence_deeds(town.t.id): if q.text.begins_with("Sell six"): q.do.call()
	assert(G.hero.h.gold > gold)
	var work: Array = G.fence_deeds(town.t.id).filter(func(q): return q.text.contains("I might know"))
	print("work: %s" % [work.map(func(q): return [q.text, q.note])])
	G.ui.close()

func _job(seed_: int) -> void: # what a fence wants, from the asking to the paying
	var town: Town = await begin(seed_, 2)
	var c := {}
	G.ui.open_fence(town.t.id)
	for k in 8: # a week with work in it
		for q in G.fence_deeds(town.t.id): if q.text.contains("I might know"): q.do.call()
		if G.hero.h.contracts.any(func(x): return x.type == "lift"): break
		f.world.s.hour += 96.0
	c = G.hero.h.contracts.filter(func(x): return x.type == "lift")[0]
	print("asked to: %s" % c.text)
	assert(f.prowl.marks().size() == 1, "nothing shows which door")
	f.world.s.hour = floorf(f.world.s.hour / 24.0) * 24.0 + 26.0
	var h: Dictionary = f.prowl.of(town.t.id, c.i)
	for d in f.prowl.doors(town): if d.i == c.i: f.player.position = f.resolve(town.position + Vector3(d.at.x, 0, d.at.y), 0.5)
	await p.wait(0.6)
	G.ui.close()
	await p.shot("job-door")
	f.prowl.enter(town.t, h, "")
	var d := f.dungeon as Interior
	var s := {}
	for q in f.spots: if q.label.begins_with("Look for"): s = q
	assert(not s.is_empty(), "it is not here: %s" % [f.spots.map(func(q): return q.label)])
	f.player.position = d.resolve(s.pos, 0.45)
	s.do.call()
	await p.wait(4.6)
	assert(Swag.holds(G.hero.h, c), "it was not taken")
	f.leave_house()
	await p.wait(0.4)
	assert(f.prowl.marks().is_empty())
	G.ui.open_fence(town.t.id)
	var gold: int = G.hero.h.gold
	for q in G.fence_deeds(town.t.id): if q.text.begins_with("Hand over"): q.do.call()
	assert(G.hero.h.gold >= gold + c.gold and not c in G.hero.h.contracts and not Swag.holds(G.hero.h, c))
	print("paid %d" % (G.hero.h.gold - gold))

func _clear(seed_: int) -> void: # whoever has moved in is moved out, and what they kept is yours
	var town: Town = await begin(seed_, 2)
	var d := inside(town, "gang", 14.0)
	var i: int = d.h.i
	await p.wait(0.5)
	var foes: Array = f.actors.filter(func(a): return a != f.player and not a.dead and not a.calm and f.hostile(f.player, a))
	print("%d in the house" % foes.size())
	assert(foes.size() > 0)
	for a: Actor in foes: f.hit(f.player, a, 99999.0, "great", {"true": true})
	await p.wait(1.5)
	var x: Dictionary = d.hp.things.filter(func(q): return q.act == "cache")[0]
	f.player.position = d.resolve(x.stand, 0.45)
	await p.wait(0.4)
	await p.shot("cache")
	var gold: int = G.hero.h.gold
	var s := _spot("Open it")
	assert(not s.is_empty() and not s.label.contains(":"), "it will not open: %s" % [f.spots.map(func(q): return q.label)])
	s.do.call()
	await p.wait(2.6)
	assert(G.hero.h.gold > gold, "there was nothing in it")
	f.leave_house()
	await p.wait(0.4)
	assert(f.prowl.of(town.t.id, i).trouble == "quiet", "they are back: %s" % f.prowl.of(town.t.id, i).trouble)
	print("found %d gold; the house is quiet" % (G.hero.h.gold - gold))

func _guild(seed_: int) -> void: # the street two guilds want: two masters, colours over the doors, a book, and what comes of it
	var town: Town = await begin(seed_, 2)
	var gw: Guildwork = f.guildwork
	f.world.s.hour = 58.0
	town.t.guilds = {"a": "smiths", "b": "weavers", "tilt": -0.2, "won": "", "until": 0.0, "out": -1.0, "like": {}, "did": {}, "n": 1}
	f.after_time_skip()
	await p.wait(2.0)
	assert(gw.masters.size() == 2, "nobody stands in the street: %s" % [gw.masters])
	var m: Actor = gw.masters.weavers
	var w: Dictionary = town.plan.wards[gw.ward()]
	f.player.position = f.resolve(f.citywork.at(f.citywork.court(w) - w.dir * 9.0), 0.5)
	look(atan2(-w.dir.x, -w.dir.y), -0.05)
	await p.wait(0.6)
	await p.shot("street")
	var sp: Actor = f.citywork.folk[w.use]
	f.player.position = f.resolve(sp.position + Vector3(2.2, 0, 1.0), 0.5)
	look(atan2(-(sp.position - f.player.position).x, -(sp.position - f.player.position).z))
	await p.wait(0.4)
	f.citywork.speak(w.use)
	G.ui.close()
	assert((-sp.basis.z).dot((f.player.position - sp.position).slide(Vector3.UP).normalized()) > 0.9, "they talk to you with their back turned")
	var cam: Camera3D = f.player.cam
	var own := Camera3D.new()
	f.add_child(own)
	own.global_position = sp.position - sp.basis.z * 2.6 + Vector3.UP * 1.7
	own.look_at(sp.position + Vector3.UP * 1.3)
	own.make_current()
	await p.wait(0.3)
	await p.shot("speaker")
	cam.make_current()
	own.queue_free()
	f.player.position = f.resolve(m.position + Vector3(2.0, 0, 1.0), 0.5)
	look(atan2(-(m.position - f.player.position).x, -(m.position - f.player.position).z))
	await p.wait(0.3)
	var s := _spot2(gw.spots(), "Speak with")
	assert(not s.is_empty(), "the master will not talk")
	gw.speak("weavers")
	await p.wait(0.3)
	await p.shot("master")
	for q in gw.deeds("weavers"): print("  %s | %s | %s" % [q.text, q.note, q.block])
	G.ui.close()
	gw.hang("weavers")
	var need: int = gw.job.need
	assert(gw.lads.size() == 2 and gw.marks().size() >= need)
	var n := 0
	while not gw.job.is_empty() and n < 14:
		n += 1
		var i: int = gw.job.left[0]
		f.player.position = f.resolve(f.citywork.at(gw.signs()[i].at), 0.45)
		await p.wait(0.2)
		s = _spot2(gw.spots(), "Take that down")
		assert(not s.is_empty(), "no door within reach")
		if n == 1: await p.shot("hang")
		var hold := 0.0 # somebody patient: not while one of them is near and looking this way
		while hold < 12.0 and gw.lads.any(func(a): return a.position.distance_to(f.player.position) < 13.0 and (-a.basis.z).dot((f.player.position - a.position).slide(Vector3.UP).normalized()) > 0.0):
			await p.wait(0.2)
			hold += 0.2
		gw._hang(i)
		var t := 0.0
		while not f.prowl.busy.is_empty() and t < 4.0:
			await p.wait(0.1)
			t += 0.1
	print("hung after %d tries; the balance is %.2f" % [n, town.t.guilds.tilt])
	assert(town.t.guilds.tilt > -0.2, "a patient hand is caught all the same")
	await p.wait(0.8)
	f.player.position = f.resolve(f.citywork.at(f.citywork.court(w) - w.dir * 9.0), 0.5)
	look(atan2(-w.dir.x, -w.dir.y), -0.05)
	await p.wait(0.6)
	await p.shot("street2")
	var c := gw.book("weavers")
	print("the book: %s" % c.text)
	G.accept(c)
	Swag.take(f.world, G.hero.h, {"name": c.item, "worth": 0.0, "sid": c.sid, "nation": town.t.owner, "h": 0.0, "job": c.text})
	gw.speak("weavers")
	for q in gw.deeds("weavers"): if q.text.begins_with("Put "): q.do.call()
	G.ui.close()
	assert(not c in G.hero.h.contracts)
	Guilds.push(f.world, town.t, "weavers", "hang", 1.0, 5.0)
	assert(town.t.guilds.won == "weavers")
	await p.wait(1.2)
	assert(gw.masters.keys() == ["weavers"], "the other one is still here: %s" % [gw.masters.keys()])
	await p.shot("won")

func _spot2(list: Array, like: String) -> Dictionary:
	for s in list: if s.label.contains(like) and Vector2(s.pos.x - f.player.position.x, s.pos.z - f.player.position.z).length() < s.r: return s
	return {}

func _guildfoe(seed_: int) -> void: # the same in a city of theirs: no orders, but a cold that lasts a fortnight
	var town: Town = await begin(seed_, 2, true)
	var gw: Guildwork = f.guildwork
	f.world.s.hour = 58.0
	town.t.guilds = {"a": "smiths", "b": "weavers", "tilt": -1.0, "won": "smiths", "until": 2000.0, "out": -1.0, "like": {"smiths": 55.0}, "did": {}, "n": 1}
	f.after_time_skip()
	await p.wait(2.0)
	assert(gw.masters.keys() == ["smiths"], "wrong people in the street: %s" % [gw.masters.keys()])
	gw.speak("smiths")
	await p.wait(0.3)
	await p.shot("foe")
	for q in gw.deeds("smiths"): print("  %s | %s | %s" % [q.text, q.note, q.block])
	for q in gw.deeds("smiths"): if q.text.contains("had a cold"): q.do.call()
	assert(Guilds.gift(f.world, town.t, "smiths") == -1.0)
	assert(gw.deeds("smiths").filter(func(q): return q.text.contains("had a cold"))[0].block != "")
	await p.shot("foe2")
	print("%s" % [f.world.s.ledger[0].text])
	G.ui.close()
