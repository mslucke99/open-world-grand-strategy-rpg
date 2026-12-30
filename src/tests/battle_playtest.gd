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
		return L.pulse.rest, 16.0)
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
