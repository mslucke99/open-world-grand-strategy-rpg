extends RefCounted
## Battles with a reason, played.
var pt: Node

func _init(p: Node) -> void: pt = p

func _until(ok: Callable, most := 20.0) -> bool:
	var t := 0.0
	while t < most:
		if ok.call(): return true
		await pt.wait(0.1)
		t += 0.1
	return false

## Two hosts meet in the open with you between them, and it turns on one thing. The end of each is done with the feet.
func pushes(what: String) -> void:
	var stay := what.ends_with("-")
	what = what.trim_suffix("-")
	Hinge.sure = what
	G.new_game(4242, 0, 1, "knight", "Rowan")
	pt.prepare("knight", 14, 3)
	var f: Node3D = G.field
	var w: World = G.world
	w.s["sky"] = {"is": 0, "until": w.s.hour + 40.0}
	w.s.hour = floorf(w.s.hour / 24.0) * 24.0 + 10.0
	var foe := 1
	for n in w.s.nations: if w.at_war(0, n.id): foe = n.id
	var ours: Dictionary = w.s.armies.filter(func(x): return x.nation == 0 and not x.has("patrol") and x.state != "fight")[0]
	var theirs: Dictionary = w.s.armies.filter(func(x): return x.nation == foe and not x.has("patrol") and x.state != "fight")[0]
	ours.men = 640.0
	theirs.men = 600.0
	for a in [ours, theirs]: Companies.settle(w, a)
	var spot: Vector2 = w.s.setts[ours.loc].pos + Vector2(World.radius(w.s.setts[ours.loc]) + 190.0, 60.0)
	if what == "bridge":
		var br: Dictionary = w.land.bridges.filter(func(x): return not x.get("gone", false))[0]
		spot = br.pos - Vector2(br.dir).normalized() * (br.half + 34.0)
		print("  a bridge: ", br)
	f.place_player(spot + Vector2(4, 3))
	await pt.wait(0.6)
	for a in [ours, theirs]: a.pos = spot
	var b := w.field_battle(spot, foe, [theirs], ours)
	if what == "bridge": b.from = -Vector2(w.land.bridges.filter(func(x): return not x.get("gone", false))[0].dir).normalized()
	f.live = LiveBattle.new()
	f.live.start(f, b)
	var L: LiveBattle = f.live
	assert(L.pulse and L.my_side == 1, "a battle in the open has a pulse")
	print("  why: ", b.why.kind, ". ", Reason.says(w, b, 1), " / ", Reason.says(w, b, 0, true))
	for s in 2: print("  in front: ", L.pulse.lanes[s].map(func(x): return "%s %d" % [Companies.name_of(w, x.at), x.n0]))
	G.hero.hp = G.hero.st("max_hp")
	f.player.script_input = {"none": true}
	await pt.wait(3.2)
	await pt.shot("why-" + what)
	Pulse.brisk = 4.0
	var heard := []
	var ear := func() -> void: if not f.talk.line.is_empty() and (heard.is_empty() or heard.back() != f.talk.line.text): heard.append(f.talk.line.text)
	await _until(func():
		ear.call()
		G.hero.hp = G.hero.st("max_hp")
		return L.pulse.rest, 24.0)
	assert(L.pulse.rest, "nobody can fight for ever")
	Pulse.brisk = 1.0
	await pt.wait(2.8)
	ear.call()
	await pt.shot("lull-" + what)
	var close := 0
	for u in L.units[0]: for o in L.units[1]: if is_instance_valid(u) and is_instance_valid(o) and u.position.distance_to(o.position) < 3.0: close += 1
	print("  in the lull: %d and %d standing, %d pairs still close" % [L.units[0].size(), L.units[1].size(), close])
	match what:
		"gap":
			Pulse.brisk = 3.0
			await _until(func(): return L.hinge.kind == "gap" or L.ended, 14.0)
			assert(L.hinge.kind == "gap", "a gap opens")
			var q: Dictionary = L.hinge.q
			Pulse.brisk = 1.0
			f.player.position = f.at(f.flat(L.hinge.spot if not stay else q.b_at) + Vector2(1.5, 0.5))
			var to: Vector3 = L.hinge.spot - L._approach * -8.0 - f.player.position
			f.player.yaw = atan2(-to.x, -to.z)
			await pt.wait(4.4)
			await pt.shot("gap")
			Pulse.brisk = 2.5
		"shirt":
			assert(L.hinge.kind == "shirt", "a white shirt")
			f.player.position = f.at(f.flat(L.hinge.spot + L._approach * (-2.0 if not stay else -16.0)) + Vector2(3.0 if stay else 0.0, 0))
			var to: Vector3 = L.hinge.spot - f.player.position
			f.player.yaw = atan2(-to.x, -to.z)
			await pt.wait(6.0)
			await pt.shot("shirt")
			Pulse.brisk = 2.0
		"chase", "bridge":
			if what == "chase": f.player.set_mounted(true)
			if what == "chase": b.atk_men = b.atk0 * 0.5
			else: b.def_men = b.def0 * 0.5
			L.pulse.n = 2
			L.pulse.t = 0.2
			await _until(func(): return L.hinge.kind == what, 5.0)
			assert(L.hinge.kind == what, "it is %s, side %d going" % [L.hinge.kind, L.pulse.going])
			if what == "bridge":
				f.player.position = f.at(f.flat(L.hinge.q.axe.position + Vector3(1.4, 0, 0.6)))
				var to: Vector3 = f.at(L.hinge.q.br.pos) - f.player.position
				f.player.yaw = atan2(-to.x, -to.z)
			await pt.wait(5.0)
			await pt.shot(what)
			if what == "bridge" and not stay:
				var sp: Array = L.hinge.spots()
				assert(sp.size() == 1, "the one with the axe is waiting for a word")
				sp[0].do.call()
			Pulse.brisk = 3.0
	await _until(func():
		ear.call()
		G.hero.hp = G.hero.st("max_hp")
		return not L.hinge.past.is_empty(), 16.0)
	assert(not L.hinge.past.is_empty(), "it comes to an end one way or another")
	print("  it was %s: %s" % [L.hinge.past[0].kind, L.hinge.past[0].chose])
	assert(L.hinge.past[0].chose == {"gap": "pulled" if stay else "stood", "shirt": "away" if stay else "refused", "chase": "held", "bridge": "waited" if stay else "cut"}[what], L.hinge.past[0].chose)
	await pt.wait(0.8)
	await pt.shot(what + "-after")
	if what in ["chase", "bridge"]: await _until(func(): return L.ended, 9.0)
	else:
		b.atk_men = b.atk0 * 0.2
		await _until(func(): return L.ended, 4.0)
	assert(L.ended and w.s.days.size() == 1, "the day is over")
	print("  the day: ", w.s.days[0])
	for a in [ours, theirs]: print("  the %s now, %d: %s" % [a.name, a.men, ", ".join(a.companies.map(func(c): return "%s %d (%d fell)" % [Companies.name_of(w, c.at), c.n, c.fell]))])
	w.s.hour += 24.0 * 4.0
	var q: Dictionary = w.s.turns[0]
	for at in [q.a, q.b, q.foe]:
		var says := Turns.meet(w, at)
		if says != "": print("  later, in %s: %s" % [Companies.name_of(w, at), says])
	for x in heard: print("  | ", x)
	Hinge.sure = ""
	Pulse.brisk = 1.0
	print("pushes ok: ", what)

## The other eight, each of them each way: turnings-KIND+WAY. Everything is done by standing somewhere, or not.
func turnings(both: String) -> void:
	var what := both.get_slice("+", 0)
	var way := both.get_slice("+", 1)
	Hinge.sure = what
	G.new_game(4242, 0, 1, "knight", "Rowan")
	pt.prepare("knight", 14, 3)
	var f: Node3D = G.field
	var w: World = G.world
	w.s["sky"] = {"is": 0, "until": w.s.hour + 40.0}
	w.s.hour = floorf(w.s.hour / 24.0) * 24.0 + 10.0
	var foe := 1
	for n in w.s.nations: if w.at_war(0, n.id): foe = n.id
	var ours: Dictionary = w.s.armies.filter(func(x): return x.nation == 0 and not x.has("patrol") and x.state != "fight")[0]
	var theirs: Dictionary = w.s.armies.filter(func(x): return x.nation == foe and not x.has("patrol") and x.state != "fight")[0]
	ours.men = 640.0
	theirs.men = 600.0
	theirs.supply = 70.0
	ours.supply = 40.0
	for a in [ours, theirs]: Companies.settle(w, a)
	var spot: Vector2 = w.s.setts[ours.loc].pos + Vector2(World.radius(w.s.setts[ours.loc]) + 190.0, 60.0)
	if what == "sluice": # somewhere with a river on one side and people on the other
		var best := INF
		for h in w.s.hamlets:
			for k in 24:
				var p: Vector2 = h.pos + Vector2.from_angle(k * TAU / 24.0) * (180.0 + 60.0 * (k % 3))
				var river: Dictionary = w.land.river_at(p, 75.0)
				if river.is_empty() or river.distance < river.width + 44.0 or absf(w.land.raw(p.x, p.y) - river.level) > 7.0: continue
				if p.distance_to(spot) < best:
					best = p.distance_to(spot)
					ours["_at"] = p
		spot = ours._at
		ours.erase("_at")
	f.place_player(spot + Vector2(4, 3))
	await pt.wait(0.6)
	for a in [ours, theirs]: a.pos = spot
	var b := w.field_battle(spot, foe, [theirs], ours)
	f.live = LiveBattle.new()
	f.live.start(f, b)
	var L: LiveBattle = f.live
	var T: Turning = L.hinge
	G.hero.hp = G.hero.st("max_hp")
	f.player.script_input = {"none": true}
	var heard := []
	var ear := func() -> void:
		G.hero.hp = G.hero.st("max_hp")
		if not f.talk.line.is_empty() and (heard.is_empty() or heard.back() != f.talk.line.name + f.talk.line.text): heard.append(f.talk.line.name + f.talk.line.text)
	if what == "face": # somebody you have done something for
		var at: int = L.pulse.lanes[0].filter(func(x): return x.at >= 0)[0].at
		var p: Dictionary = Folk.town(w, at).people.filter(func(o): return o.state == "here" and o.age > 20 and o.age < 58)[0]
		Folk.remember(w, p, "You sat up with ours all night.", 40.0)
	Pulse.brisk = 4.0
	if what in Turning.PUSHES:
		await _until(func():
			ear.call()
			return L.pulse.rest or T.busy(), 16.0)
		L.pulse.t = 0.3
	elif what != "captain":
		await pt.wait(4.0)
		L.pulse.t = 0.3
	else:
		await pt.wait(6.0)
		L._captain_out[0] = false
		L._send_captain(0)
		var c: Actor = L.units[0].filter(func(u): return not u.captain.is_empty())[0]
		f.player.position = f.at(f.flat(L.center + L._approach * -4.0))
		c.position = f.at(f.flat(L.center + L._approach * 3.0))
		await pt.wait(0.3)
		f.hit(null, c, 99999.0, "blade")
	await _until(func():
		ear.call()
		return T.busy() or L.ended, 16.0)
	assert(T.kind == what, "%s, and not %s" % [what, T.kind])
	Pulse.brisk = 1.0
	var q: Dictionary = T.q
	var side: Vector3 = T._way(1) # the way home
	var stand := func(p: Vector3) -> void: f.player.position = f.at(f.flat(p))
	var look := func(p: Vector3) -> void:
		var to: Vector3 = p - f.player.position
		f.player.yaw = atan2(-to.x, -to.z)
	var post: Vector3 = T.spot
	print("  it is %s, %.0f metres from the middle. q: %s" % [T.kind, T.spot.distance_to(L.center), q.keys()])
	var men := [L.men(0), L.men(1)]
	stand.call(post + side * 7.0 + T._across() * 2.0)
	look.call(post)
	for i in 14:
		await pt.wait(0.25)
		ear.call()
	await pt.shot(what)
	match both:
		"between+walked", "banner+reached", "quiet+asked", "store+took", "captain+took": stand.call(post + side * 2.6 + T._across() * 1.2)
		"face+turned": pass
		"face+struck": f.hit(f.player, q.who, 99999.0, "blade")
		"face+past": stand.call(post + side * 20.0 + T._across() * 18.0)
		"quiet+shamed": stand.call(post - side * 17.0)
		"captain+carried": stand.call(post + side * 3.0)
		"horn+blew", "sluice+opened": stand.call(post + side * 1.5)
		"store+burned": stand.call(q.who.position + side * 1.6)
		"sluice+warned": stand.call(post + side * 1.6)
		"banner+stone": f.hit(null, q.who, 99999.0, "blade")
		_: stand.call(post + side * 34.0)
	look.call(post)
	if way in ["blew", "opened", "burned"]:
		await pt.wait(0.6)
		var sp: Array = T.spots()
		assert(sp.size() == 1, "there is one thing here to put a hand on")
		sp[0].do.call()
	Pulse.brisk = 1.6 if not way in ["left", "shamed", "stayed", "past", "carried"] else 3.0
	var shot := [false]
	var ok: bool = await _until(func():
		ear.call()
		if what == "banner" and is_instance_valid(q.who) and Engine.get_process_frames() % 12 == 0: print("    she has %d of %d, dead %s, %.1f from it" % [q.who.hp, q.who.max_hp, q.who.dead, q.who.position.distance_to(T.spot)])
		if both == "face+turned" and T.busy() and is_instance_valid(q.who): stand.call(q.who.position + side * 2.4)
		if both == "captain+carried" and q.held: stand.call(post + side * 30.0)
		if both == "banner+alone" and T.busy() and is_instance_valid(q.who): q.who.hp = q.who.max_hp
		if both == "sluice+warned" and q.sent and T.t < 6.0 and T.busy(): T.spots()[0].do.call()
		if both == "between+walked" and q.met and T.t < 8.0 and not shot[0]:
			shot[0] = true
			pt.shot("between-met")
		return not T.past.is_empty() or L.ended, 34.0)
	assert(ok and not T.past.is_empty(), "it comes to an end")
	print("  it was %s: %s. Men before %d and %d, after %d and %d. Supply %d and %d" % [T.past[0].kind, T.past[0].chose, men[0], men[1], L.men(0), L.men(1), theirs.supply, ours.supply])
	assert(T.past[0].chose == way, "%s, and not %s" % [way, T.past[0].chose])
	for i in 8:
		await pt.wait(0.2)
		ear.call()
	await pt.shot(what + "-after")
	Pulse.brisk = 4.0
	L.age = maxf(L.age, 21.0)
	if way in ["blew", "opened"]: await _until(func(): return L.ended, 12.0)
	else:
		b.atk_men = b.atk0 * 0.2
		await _until(func(): return L.ended, 4.0)
	if L.age < 21.0: L.age = 21.0
	assert(L.ended, "the day is over")
	print("  it took ", L.age, " seconds")
	print("  the day: ", w.s.days[0].how, ". The hosts: ", [ours, theirs].map(func(a): return "%s %d %s" % [a.name, a.men, a.state]))
	if what == "captain": print("  captives: ", w.s.get("captives", []).map(func(c): return c.name), ", debt ", q.c.debt, ", leading now: ", theirs.captain.name, ". It was ", q.c.name)
	if what == "sluice" and way != "left":
		assert(w.s.meres.size() == 1, "there is a lake")
		await pt.wait(0.6)
		f.place_player(w.s.meres[0].pos + Vector2(26, 26))
		await pt.wait(0.8)
		f.player.yaw = atan2(26.0, 26.0)
		await pt.shot("mere")
		print("  wet underfoot here: ", f.meres.wet(w.s.meres[0].pos), ", houses ", q.h.houses, ", right ", q.h.right)
		w.s.meres[0].h -= 30.0 * 24.0
		await pt.wait(1.4)
		await pt.shot("mere-later")
	w.s.hour += 24.0 * 4.0
	var told := 0
	for at in [w.s.turns[0].a, w.s.turns[0].b, w.s.turns[0].foe]:
		var says := Turns.meet(w, at)
		if says != "":
			told += 1
			print("  later, in %s: %s" % [Companies.name_of(w, at), says])
	assert(told > 0, "it comes back through somebody")
	for x in heard: print("  | ", x)
	Hinge.sure = ""
	Pulse.brisk = 1.0
	print("turnings ok: ", both)

## A drowned field, on the first morning and a month later.
func mere() -> void:
	G.new_game(4242, 0, 1, "knight", "Rowan")
	pt.prepare("knight", 14, 3)
	var f: Node3D = G.field
	var w: World = G.world
	w.s["sky"] = {"is": 0, "until": w.s.hour + 2400.0}
	w.s.hour = floorf(w.s.hour / 24.0) * 24.0 + 16.0
	var best := {}
	for h in w.s.hamlets: # beside a hamlet, on the flattest ground there is
		for k in 12:
			var p: Vector2 = h.pos + Vector2.from_angle(k * TAU / 12.0) * 80.0
			var lo := INF
			var hi := -INF
			for j in 8:
				var g: float = w.land.raw(p.x + cos(j * TAU / 8.0) * 26.0, p.y + sin(j * TAU / 8.0) * 26.0)
				lo = minf(lo, g)
				hi = maxf(hi, g)
			if lo > 2.0 and w.land.river_at(p, 50.0).is_empty() and (best.is_empty() or hi - lo < best.d): best = {"p": p, "d": hi - lo, "h": h}
	print("  by %s, the ground falls %.1f metres across it" % [best.h.name, best.d])
	var m := Mere.make(w, best.p, best.h.name)
	for age in 2:
		if age == 1: m.h -= 30.0 * 24.0
		for k in 2:
			var from := Vector2.from_angle(0.6 + k * 2.6) * 30.0
			f.place_player(best.p + from)
			await pt.wait(1.2)
			f.player.yaw = atan2(from.x, from.y)
			f.player.pitch = -0.42
			await pt.wait(0.6)
			await pt.shot("mere-%d%d" % [age, k])
	var wet := 0
	for i in 400: if f.meres.wet(best.p + Vector2.from_angle(i * 2.4) * Mere.ACROSS * sqrt(i / 400.0)): wet += 1
	print("  %d of a hundred steps are wet" % (wet / 4))
	assert(wet > 100, "it is a lake")
	f.place_player(best.p)
	await pt.wait(0.4)
	print("  walking at %.2f" % f.terrain_speed(f.player.position))
	w.s.hour = m.until + 1.0
	Mere.dawn(w)
	assert(w.s.meres.is_empty(), "three years later there is grass on it")
	print("mere ok")

func _talk_through(picks: Array, most := 16.0) -> Array: # plays a scene to its end, taking these answers in turn and then the first there is
	var f: Node3D = G.field
	var heard := []
	Talk.hasty = true
	var t := 0.0
	while f.talk.on() and t < most:
		if not f.talk.line.is_empty() and (heard.is_empty() or heard.back() != f.talk.line.text): heard.append(f.talk.line.text)
		if not f.talk.options.is_empty() and f.talk.line.is_empty():
			var want: int = picks.pop_front() if not picks.is_empty() else 0
			f.talk.pick(mini(want, f.talk.options.size() - 1))
			if not f.talk.line.is_empty(): heard.append("> " + f.talk.line.text)
		await pt.get_tree().process_frame
		t += pt.get_process_delta_time()
	Talk.hasty = false
	return heard

func fires() -> void:
	G.new_game(4242, 0, 1, "knight", "Rowan")
	var f: Node3D = G.field
	var w: World = G.world
	w.s["sky"] = {"is": 0, "until": w.s.hour + 40.0}
	w.s.hour = floorf(w.s.hour / 24.0) * 24.0 + 21.0
	var a: Dictionary = w.s.armies.filter(func(x): return x.nation == 0 and not x.has("patrol") and x.state == "idle")[0]
	a.men = 600.0
	a.state = "muster"
	a.order = "attack"
	a.until = w.s.hour + 30.0
	a.target = w.s.setts.filter(func(t): return w.at_war(t.owner, 0) and t.type > 0)[0].id
	Deeds.keep(w, G.hero.h, "road", a.pos)
	f.place_player(a.pos + Vector2(8, 5))
	for x in w.s.armies: if x != a and x.pos.distance_to(a.pos) < 300.0: x.pos = Vector2(9000, 9000)
	await _until(func(): return f.fires.host == a.id, 6.0)
	assert(f.fires.host == a.id and f.fires.seats.size() >= 3, "there are fires, %d" % f.fires.seats.size())
	print("  fires: ", f.fires.seats.map(func(q): return "%s (%s)" % [Companies.name_of(w, q.at), f.fires._due(a, q.at)]))
	a["heart"] = 0.5
	var before := Morale.heart(a)
	var q: Dictionary = f.fires.seats[0]
	f.player.position = f.at(f.flat(q.pos) + Vector2(2.6, 1.0))
	var to: Vector3 = q.pos - f.player.position
	f.player.yaw = atan2(-to.x, -to.z)
	await pt.wait(0.8)
	var sp: Array = f.fires.spots()
	assert(sp.size() >= 1, "you can sit down")
	print("  ", sp[0].label)
	sp[0].do.call()
	await pt.wait(2.4)
	await pt.shot("fire")
	for x in await _talk_through([]): print("  | ", x)
	assert(Companies.of(a, q.at).has("sat"))
	var seen := {}
	for i in range(1, f.fires.seats.size()):
		var o: Dictionary = f.fires.seats[i]
		seen[f.fires._due(a, o.at)] = true
		f.fires.sit(o)
		print("  %s: on %s, heart %.3f, danger %s" % [f.fires._due(a, o.at), f.talk.on(), Morale.heart(a), f.in_danger])
		await _talk_through([i % 3, 0])
	assert(Morale.heart(a) > before, "it does them good")
	var last: Dictionary = f.fires.seats[0]
	Companies.of(a, last.at).erase("sat")
	while not f.fires._due(a, last.at) in ["across", "age", "boots", "deed", "glove"]: w.s.hour += 24.0 # one of those where you can say that you will stand with them
	a.until = w.s.hour + 20.0
	f.fires.sit(last)
	var t0 := Time.get_ticks_msec()
	while f.talk.on() and Time.get_ticks_msec() - t0 < 15000:
		Talk.hasty = true
		await pt.get_tree().process_frame
		var with: Array = range(f.talk.options.size()).filter(func(i): return f.talk.options[i].get("to", "") == "with")
		if not f.talk.options.is_empty(): f.talk.pick(with[0] if not with.is_empty() else 0)
	Talk.hasty = false
	assert(Companies.of(a, last.at).has("beside"), "you have said whom you will stand with")
	for k in Fires.SCENES: # every one of the ten, there and then
		w.s.hour += 24.0 if fmod(w.s.hour, 24.0) > 23.0 else 0.0
		var o: Dictionary = f.fires.seats[1]
		var who := {"one": o.folk[0], "two": o.folk[1]}
		f.talk.begin("fire_" + k, Content.file("scenes/fire_" + k), who, o.pos, {}, Callable(), {"names": {"one": "Wat", "two": "Hal", "a": "Eldham", "deed": "I once walked a very long way.", "target": "Nordale", "flaw": "There's a drain."}, "facts": {"tomorrow": true, "deed": true, "been": true}})
		var h := await _talk_through([])
		assert(h.size() > 3 and not f.talk.on() and not h.any(func(x): return "{" in x), k + str(h))
	print("fires ok, heart %.2f to %.2f" % [before, Morale.heart(a)])

func morrow() -> void:
	G.new_game(4242, 0, 1, "knight", "Rowan")
	var f: Node3D = G.field
	var w: World = G.world
	w.s["sky"] = {"is": 0, "until": w.s.hour + 40.0}
	var foe := 1
	for n in w.s.nations: if w.at_war(0, n.id): foe = n.id
	var ours: Dictionary = w.s.armies.filter(func(x): return x.nation == 0 and not x.has("patrol") and x.state != "fight")[0]
	var theirs: Dictionary = w.s.armies.filter(func(x): return x.nation == foe and not x.has("patrol") and x.state != "fight")[0]
	var spot: Vector2 = w.s.setts[ours.loc].pos + Vector2(World.radius(w.s.setts[ours.loc]) + 190.0, 60.0)
	var b := w.field_battle(spot, foe, [theirs], ours)
	b.atk_men *= 0.4
	b.def_men *= 0.62
	w.end_battle(b, false)
	Morrow.after(w, b, [ours.id], [theirs.id], true, 0, foe)
	assert(w.s.has("morrow"), "there is a morning after")
	print("  ", w.s.morrow)
	for x in w.s.armies: if x != ours and x.pos.distance_to(spot) < 500.0: x.pos = Vector2(9000, 9000)
	w.s.hour = w.s.morrow.from + 0.6
	f.place_player(spot + Vector2(9, 14))
	await _until(func(): return is_instance_valid(f.morrow.node), 5.0)
	assert(is_instance_valid(f.morrow.node), "people are out on it")
	var look := func(k: String, d: float) -> void:
		var p: Vector2 = f.morrow.at_(w.s.morrow, k)
		var from: Vector2 = p + (p - w.s.morrow.pos).normalized().rotated(0.5) * d if k != "rows" else p + Vector2(d, d * 0.4)
		f.player.position = f.at(from)
		var to: Vector2 = p - from
		f.player.yaw = atan2(-to.x, -to.y)
		f.player.pitch = -0.16
	look.call("rows", 9.0)
	for x in f.actors.duplicate(): if x.side == Actor.MONSTER: f.remove(x)
	await pt.wait(1.4)
	print("  in danger: ", f.in_danger, f.actors.filter(func(x): return x.target != null and f.hostile(x, f.player)).map(func(x): return [x.type, x.side, x.title]))
	await pt.shot("rows")
	look.call("prisoners", 6.0)
	await pt.wait(0.8)
	await pt.shot("prisoners")
	look.call("surgeon", 7.0)
	await pt.wait(0.6)
	await pt.shot("surgeon")
	for k in ["rows", "letters", "dog"]:
		f.player.position = f.at(f.morrow.at_(w.s.morrow, k) + Vector2(1.6, 1.2)) if k != "dog" else f.morrow._dog.global_position + Vector3(1.8, 0, 1)
		await pt.wait(0.3)
		var sp: Array = f.morrow.spots().filter(func(s): return s.label == Morrow.DO[k].label)
		assert(sp.size() == 1, k)
		sp[0].do.call()
		if k == "letters":
			await pt.wait(1.5)
			await pt.shot("letters")
		for x in await _talk_through([0, 1 if k == "letters" else 0]): print("  | ", x)
	assert(w.s.morrow.did.size() == 3 and G.hero.h.names == 3, str(w.s.morrow.did))
	print("  the dog: ", G.hero.h.get("dog", "none"))
	await pt.wait(3.5)
	await pt.shot("dog")
	assert(not is_instance_valid(f.morrow.node) or f.morrow.node.is_queued_for_deletion(), "and then the drum goes")
	assert(w.s.hour < w.s.morrow.until + 0.5, "it is about noon: %.1f" % fmod(w.s.hour, 24.0))
	for k in Morrow.DO: # and all of the others can be said to the end
		w.s.morrow.did = []
		w.s.hour = w.s.morrow.from + 0.5
		f.morrow._build(w.s.morrow)
		if k == "dog": continue
		for first in 3:
			w.s.hour = w.s.morrow.from + 0.5
			w.s.morrow.did = []
			f.player.position = f.at(f.morrow.at_(w.s.morrow, k) + Vector2(1.6, 1.2))
			f.morrow.begin(k)
			var h := await _talk_through([first])
			assert(h.size() > 2 and not h.any(func(x): return "{" in x), k + str(h))
	print("morrow ok")

func towers() -> void: # who keeps the wall
	G.new_game(4242, 0, 1, "knight", "Rowan")
	var f: Node3D = G.field
	var w: World = G.world
	w.s["sky"] = {"is": 0, "until": w.s.hour + 40.0}
	w.s.hour = floorf(w.s.hour / 24.0) * 24.0 + 10.0
	G.hero.h.grain = 40
	G.hero.h.influence = 20
	G.hero.h.gold = 200
	var shot := 0
	for type in [1, 2]:
		var t: Dictionary = w.s.setts.filter(func(x): return x.type == type and x.owner == 0)[0]
		f.place_player(t.pos + Vector2.from_angle(t.id + PI / 4.0) * (World.radius(t) - 14.0))
		await _until(func(): return f.towers.town != null and f.towers.town.t.id == t.id and not f.towers.folk.is_empty(), 20.0)
		assert(f.towers.town != null and f.towers.town.t.id == t.id, "the wall has people on it")
		print("  %s: %s" % [t.name, Posts.lines(w, t, 0)])
		for id in [1, 2]:
			var into: Vector3 = f.towers._inward(Posts.one(w, t, id))
			f.player.position = f.at(f.flat(f.towers.places[id] + into * 6.0 + into.cross(Vector3.UP) * 2.0))
			f.player.yaw = atan2(into.x, into.z)
			f.player.pitch = -0.12
			await _until(func(): return f.towers.folk.has(id), 6.0)
			await pt.wait(1.0)
			await pt.shot("post%d" % shot)
			shot += 1
		var id := 2
		var p := Posts.one(w, t, id)
		f.player.position = f.at(f.flat(f.towers.folk[id][0].position + f.towers._inward(p) * 1.8))
		await pt.wait(0.3)
		var sp: Array = f.towers.spots()
		assert(sp.size() >= 1, "you can talk to them")
		print("  ", sp[0].label)
		var was := Posts.mood(w, t, p)
		sp[0].do.call()
		await pt.wait(1.6)
		await pt.shot("talk%d" % type)
		var said := []
		Talk.hasty = true
		var n := 0.0
		while f.talk.on() and n < 14.0:
			if not f.talk.line.is_empty() and (said.is_empty() or said.back() != f.talk.line.text): said.append(f.talk.line.text)
			if not f.talk.options.is_empty() and f.talk.line.is_empty(): f.talk.pick(0) # everything there is to say, in order
			await pt.get_tree().process_frame
			n += pt.get_process_delta_time()
		Talk.hasty = false
		for x in said: print("  | ", x)
		assert(not said.any(func(x): return "{" in x), str(said))
		assert(Posts.mood(w, t, p) > was, "they thought better of it: %.2f, %.2f" % [was, Posts.mood(w, t, p)])
		await pt.wait(0.5)
	print("towers ok")

func great() -> void: # the great defence of a city, from the wrong side of it
	var kind: String = pt.case if pt.case in Great.LINES else "fire"
	G.new_game(77, 0, 1, "knight", "Rowan")
	var f: Node3D = G.field
	var w: World = G.world
	for n in w.s.nations: n.think = INF
	w.s["sky"] = {"is": 0, "until": w.s.hour + 40.0}
	w.s.hour = floorf(w.s.hour / 24.0) * 24.0 + (20.0 if kind in ["fire", "storm"] else 11.0)
	var t: Dictionary = w.s.setts.filter(func(x): return x.type == 2 and x.owner == 1)[0]
	t.theme = kind
	t.garrison = 320.0
	var host: Dictionary = w.s.armies.filter(func(a): return a.nation == 0 and not a.has("patrol"))[0]
	host.merge({"men": 900.0, "target": t.id, "order": "attack", "state": "siege", "pos": t.pos + World.camp_offset(t), "until": w.s.hour + 60.0}, true)
	host.captain.rank = 0
	var g := Siege.open(w, t)
	for x in ["ladders", "tower"]: g.works[x] = 1.0
	if kind == "bulwark": t.fort.walls[g.front] = 0.0
	w.rng.seed = 5
	f.place_player(host.pos)
	await pt.wait(0.5)
	var b := w.start_assault(host)
	b.phase = 2 if kind == "shadow" else 0 if kind in ["fire", "frost", "archery", "storm", "bulwark"] else 1
	if kind in ["faith", "command", "shadow"]: t.fort.gates[g.front] = 0.0
	b.pressure = 0.32
	f.join_siege(b.id)
	await pt.wait(0.5)
	var L: LiveBattle = f.live
	assert(L and L.b == b)
	L.age = 14.0
	await _until(func(): return L.great != null, 6.0)
	assert(L.great != null, "it wakes")
	L.great.felt = maxf(L.great.felt, 1.0) if not Great.answered(t) else L.great.felt
	var here: Vector3 = L.great.gate
	var out: Vector3 = L.great.out
	f.player.position = f.at(f.flat(here + out * (30.0 if kind != "shadow" else -22.0) + out.cross(Vector3.UP) * 9.0))
	f.player.yaw = atan2(out.x, out.z)
	f.player.pitch = -0.12
	var n := 0.0
	var taken := false
	while n < 24.0 and is_instance_valid(f) and f.live == L and L.great and (L.great.hits < 6 or n < 7.0):
		G.hero.hp = G.hero.st("max_hp")
		var i := 0
		for u in L.units[0]: # up to where it can reach them
			if is_instance_valid(u) and not u.dead and i < 8 and n < 1.0: u.position = f.at(f.flat(here + out * ({"fire": 11.0, "frost": 8.0, "faith": 1.0, "great": 7.0, "blade": 5.0, "shadow": -20.0, "bulwark": 24.0}.get(kind, 14.0)) + out.cross(Vector3.UP) * (i - 4) * 1.5))
			i += 1
		if not taken and n > 5.0:
			taken = true
			await pt.shot("great_" + kind)
		await pt.get_tree().process_frame
		n += pt.get_process_delta_time()
	if not taken: await pt.shot("great_" + kind)
	print("  %s: %d times in %.0f seconds, %s" % [Great.about(t).name, L.great.hits if L.great else -1, n, "answered" if Great.answered(t) else "in full"])
	assert(L.great == null or L.great.hits > 0, "and does something")
	if f.live: f.live.release(false)
	print("great ok")

func bells() -> void: # three bells, from inside
	G.new_game(77, 0, 1, "knight", "Rowan")
	var f: Node3D = G.field
	var w: World = G.world
	for n in w.s.nations: n.think = INF
	w.s["sky"] = {"is": 0, "until": w.s.hour + 40.0}
	w.s.hour = floorf(w.s.hour / 24.0) * 24.0 + 11.0
	var t: Dictionary = w.s.setts.filter(func(x): return x.type == 2 and x.owner == 0)[0]
	t.garrison = 320.0
	var host: Dictionary = w.s.armies.filter(func(a): return w.at_war(a.nation, 0) and not a.has("patrol"))[0]
	host.merge({"men": 900.0, "target": t.id, "order": "attack", "state": "siege", "pos": t.pos + World.camp_offset(t), "until": w.s.hour + 60.0}, true)
	Siege.open(w, t)
	f.place_player(t.pos + World.camp_offset(t).normalized() * (World.radius(t) - 20.0))
	await pt.wait(0.5)
	var b := w.start_assault(host)
	f.join_siege(b.id)
	await pt.wait(1.0)
	var L: LiveBattle = f.live
	assert(L and L.b == b and L.my_side == 1 and L.bells != null)
	for go in [["early", 0.1], ["good", 0.5], ["late", 0.9]]:
		var ph: int = b.phase
		b.pressure = go[1]
		var men: float = b.def_men
		f.player.position = L.bells.pos + L._approach * -1.6
		f.player.yaw = atan2(-L._approach.x, -L._approach.z)
		f.player.pitch = -0.05
		await pt.wait(0.3)
		b.pressure = go[1]
		var sp: Array = L.bells.spots()
		assert(sp.size() == 1, "there is a rope")
		print("  ", sp[0].label)
		if ph == 0: await pt.shot("rope")
		b.def_men = men
		sp[0].do.call()
		assert(b.phase == ph + 1 and L.bells.rung.has(ph), "it is given up")
		assert((b.def_men < men - 1.0) == (go[0] == "late"), "late is dear: %s" % go[0])
		await pt.wait(1.3)
		if ph == 0: await pt.shot("bells")
	assert(L.bells.spots().is_empty(), "nobody rings eight")
	if f.live: f.live.release(false)
	print("bells ok")
