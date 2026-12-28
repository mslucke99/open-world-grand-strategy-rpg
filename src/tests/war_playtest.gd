extends "res://src/tests/city_playtest.gd"
## The war table and what it sends you to do, on foot, with the button.
func _press(like: String) -> bool:
	for s in f.wartable.spots() + cw.spots():
		if s.label.begins_with(like) and s.pos.distance_to(f.player.position) < s.r:
			s.do.call()
			return true
	return false
func _press_at(list: Array, like: String) -> bool:
	for s in list: if s.label.begins_with(like) and s.pos.distance_to(f.player.position) < s.r:
		s.do.call()
		return true
	return false
func _pick(like: String) -> bool: # from the panel that is open
	for d in G.ui._deeds.list.call(): if like in d.text:
		assert(d.block == "", "%s: %s" % [d.text, d.block])
		d.do.call()
		return true
	return false
func _enter(t: Dictionary) -> void:
	f.place_player(t.pos + Vector2(3, 5))
	for i in 60:
		await p.wait(0.1)
		if cw.town != null and cw.town.t.id == t.id and f.wartable.town == cw.town and cw.folk.size() > 0: break
	assert(cw.town != null and cw.town.t.id == t.id, "never arrived in " + t.name)
	await p.wait(0.8)
func _foes() -> int: return f.wartable.fight.get("foes", []).filter(func(u): return is_instance_valid(u) and not u.dead).size()

func play(seed_: int, only: String) -> void:
	G.SAVE = "user://playtest_war_%d_%s.dat" % [seed_, only] # plays run side by side
	G.new_game(seed_, 0, 1, "knight", "Test")
	p.prepare("knight", 14, 4)
	f = G.field
	cw = f.citywork
	var w: World = f.world
	var wt: WarTable = f.wartable
	for n in w.s.nations: n.think = INF
	for a in w.s.armies: w._idle(a, 90000.0)
	G.hero.h.gold = 2000
	G.hero.h.influence = 60.0
	w.s.hour = 34.0
	var home: Dictionary = w.s.setts.filter(func(x): return x.owner == G.nation() and x.type == 2 and x.seat)[0]
	var foe: Dictionary = {}
	match only:
		"table":
			await _enter(home)
			assert(wt.table != Vector2.INF and is_instance_valid(wt.officer), "no table")
			assert(await _go(func(): return cw.at(wt.table), 3.0, true, 60.0), "cannot reach the table")
			p.aim(cw.at(wt.table) + Vector3.UP * 0.9)
			await p.wait(0.4)
			await p.shot("war-table")
			assert(_press("The war table"))
			await p.wait(0.3)
			await p.shot("war-orders")
			for d in wt.deeds(): print("  ", d.text)
			assert(_pick("Raise the county"))
			var c: Dictionary = wt.orders_of("raise", home.id)
			for i in 6: # ask each of them in a different way
				var q := G.quest_spot(c)
				if not q.has("name") or q.has("sid"): break
				var h: Dictionary = w.s.hamlets.filter(func(x): return x.name == q.name)[0]
				var d: Dictionary = G.hamlet_deeds(h)[i % 3]
				assert(d.block == "")
				if i == 0:
					G.ui.open_hamlet(h)
					await p.wait(0.2)
					await p.shot("war-levy")
				d.do.call()
			print("raised ", c.men, " of them promised to be home: ", c.home)
			assert(c.men > 0)
			var men: float = home.garrison
			wt.open()
			assert(_pick("on these walls"))
			assert(home.garrison > men and not c in G.hero.h.contracts)
			G.ui.open_journal()
			await p.wait(0.2)
			await p.shot("war-journal")
			G.ui.close()
			# the great work
			home.erase("work")
			wt.open()
			assert(_pick("Build the"))
			G.ui.close()
			var m: Dictionary = wt.orders_of_seat(home.id)
			await _enter(w.s.setts[m.sid])
			assert(await _go(func(): return cw.at(cw.town.plan.well), 4.0, true, 60.0), "cannot reach the well")
			assert(_press("Ask for the master"))
			await p.wait(0.2)
			await p.shot("war-master")
			assert(_pick("Sixty gold"))
			assert(home.work.state == "building")
		"raid":
			Seats.begin(w, home.id, "you")
			home.work.part = 0.5
			home.work.night = 0
			await _enter(home)
			p.aim(cw.at(wt.site) + Vector3.UP * 2.0)
			f.player.position = f.resolve(cw.at(wt.site) + Vector3(7, 0, 7), 0.5)
			p.aim(cw.at(wt.site) + Vector3.UP * 2.0)
			await p.wait(0.4)
			await p.shot("war-work-half")
			home.work.night = -1
			w.s.hour = floorf(w.s.hour / 24.0) * 24.0 + 22.5
			for i in 30:
				await p.wait(0.1)
				if not wt.fight.is_empty(): break
			assert(wt.fight.get("why", "") == "raid", "nobody came")
			await _fight(50.0)
			assert(wt.fight.is_empty() and home.work.part >= 0.5, "the work burned")
			for i in 5: Seats.dawn(w)
			w.s.hour += 12.0
			await p.wait(1.2)
			assert(home.work.state == "done")
			p.aim(cw.at(wt.site) + Vector3.UP * 2.5)
			await p.wait(0.4)
			await p.shot("war-work-done-" + home.work.kind)
		"mole":
			Intrigue.plant(w, home, w.s.nations.filter(func(n): return w.at_war(n.id, G.nation()))[0].id)
			var o: Dictionary = Seats.orders(w, home.id).filter(func(x): return x.type == "mole")[0]
			print(o.gain)
			G.accept(o)
			await _enter(home)
			for use in cw.folk.keys().slice(0, 3):
				cw.speak(use)
				await p.wait(0.15)
				if use == cw.folk.keys()[0]: await p.shot("war-mole-ask")
				assert(_pick("Who has been out"))
				G.ui.close()
			for i in 20:
				if f.molehunt.cast.size() == 4: break
				await p.wait(0.1)
			assert(f.molehunt.cast.size() == 4, "nobody to look at")
			var truth := Intrigue.guilty(w, home)
			var c: Dictionary = f.molehunt.cast.filter(func(x): return x.who.name == truth.name)[0]
			f.player.position = f.resolve(c.a.position + Vector3(10, 0, 3), 0.5)
			assert(await _go(func(): return c.a.position, 2.4, true, 30.0), "cannot reach them")
			var s: Array = f.molehunt.spots().filter(func(x): return truth.name in x.label)
			s[0].do.call()
			await p.wait(0.2)
			await p.shot("war-mole-look")
			assert(_pick("It was you"))
			await p.wait(0.2)
			await p.shot("war-mole-caught")
			assert(_pick("keep writing"))
			assert(not home.has("mole") and not o in G.hero.h.contracts and G.hero.h.contracts.all(func(x): return x.type != "mole"))
		"moot":
			var pid: int = home.province
			var top := Warden.capital(w, pid)
			for cid in w.s.provinces[pid].counties: # the province is ours for the length of this
				var x: Dictionary = w.s.setts[w.s.counties[cid].seat]
				if x.owner != G.nation(): w.set_owner(x.id, G.nation())
			await _enter(top)
			for i in 20:
				if is_instance_valid(f.moot.warden): break
				await p.wait(0.1)
			assert(is_instance_valid(f.moot.warden), "there is no Warden")
			var at2: Vector2 = f.moot._at()
			f.player.position = f.resolve(cw.at(at2 + f.moot._toward() * 5.5), 0.5)
			await p.wait(0.4)
			await p.shot("war-moot")
			f.moot.open()
			await p.wait(0.2)
			assert(f.moot.deeds().slice(-Warden.EDICTS.size()).all(func(d): return d.block != ""), "the Warden listens to anybody")
			await p.shot("war-warden")
			G.ui.close()
			for cid in w.s.provinces[pid].counties.slice(0, 2):
				var c := {"type": "raise", "sid": w.s.counties[cid].seat, "from": w.s.counties[cid].seat, "gold": 10, "inf": 1, "asked": [], "men": 5, "text": "Raise %d" % cid}
				G.hero.h.contracts.append(c)
				G.finish(c, "Done.")
			await p.wait(0.8)
			await p.shot("war-moot-lit")
			assert(await _go(func(): return f.moot.warden.position, 2.6, true, 20.0), "cannot reach the Warden")
			f.moot.open()
			await p.wait(0.2)
			for x in w.s.setts: if x.province == pid: x.food = Logistics.STORAGE[x.type] # or the Warden would say no
			assert(_pick("Every cart"))
			var e := Warden.order(w, pid)
			assert(e.kind == "carts" and e.by == "you" and Warden.voices(w, pid, G.nation()).is_empty())
			await p.wait(0.8)
			await p.shot("war-moot-order")
			G.ui.open_map()
			G.ui.focus_sett(top.id) if G.ui.has_method("focus_sett") else null
			await p.wait(0.3)
			await p.shot("war-moot-map")
			G.ui.close()
		"plan":
			var top := Warden.capital(w, w.s.setts[w.nation(G.nation()).capital].province)
			G.hero.h.influence = 80.0
			await _enter(top)
			f.moot.open()
			await p.wait(0.2)
			assert(_pick("I want to talk about a campaign"))
			await p.wait(0.2)
			await p.shot("war-plan-choose")
			f.moot.plan_deeds()[0].do.call()
			await p.wait(0.2)
			assert(Campaign.laying(w) and _pick("Pay for the bread") and Campaign.done(w, "bread"))
			await p.wait(0.2)
			await p.shot("war-plan-laid")
			G.ui.close()
			var t: Dictionary = w.s.setts[w.s.campaign.sid]
			Seats.drawn(w, t.id, G.nation())
			Seats.pledge(w, t.id, "gardens", 5)
			w.s.campaign.day = w.s.hour + 30.0
			G.pass_time(3.0)
			assert(not w.s.campaign.hosts.is_empty(), "nobody is kept back")
			G.ui.open_map()
			await p.wait(0.4)
			await p.shot("war-plan-map")
			G.ui.close()
			G.pass_time(30.0)
			assert(w.s.campaign.state == "marching" and Campaign.marching(w).size() >= 2, "too few set out")
			G.ui.open_journal()
			await p.wait(0.3)
			await p.shot("war-plan-journal")
			G.ui.close()
			w.set_owner(t.id, G.nation())
			var inf: float = G.hero.h.influence
			G.pass_time(1.0)
			await p.wait(0.2)
			assert(w.s.campaign.won and G.hero.h.influence > inf)
		"menace":
			Menace.lay(w, w.s.nations.filter(func(n): return w.at_war(n.id, G.nation()))[0].id, home.id)
			await _enter(home)
			for i in 30:
				if is_instance_valid(f.surveyor.who): break
				await p.wait(0.1)
			var who: Actor = f.surveyor.who
			assert(is_instance_valid(who), "nobody is drawing")
			f.player.position = f.resolve(who.position + Vector3(6, 0, 3), 0.5)
			assert(await _go(func(): return who.position, 2.4, true, 30.0), "cannot reach them")
			await p.shot("war-surveyor")
			f.surveyor.spots()[0].do.call()
			await p.wait(0.2)
			await p.shot("war-surveyor-talk")
			assert(_pick("Take the book"))
			assert(w.s.menace.undone.has("eyes") and Menace.want(w) < 5)
			G.stores_burned(w.s.armies.filter(func(a): return a.nation == w.s.menace.nation)[0])
			assert(w.s.menace.undone.has("bread"))
			Intrigue.settle(w, home, "assize")
			G.spoil("inside", "you found the one they had bought")
			G.ui.open_map()
			await p.wait(0.4)
			await p.shot("war-menace-map")
			G.ui.close()
			w.s.menace.day = w.s.hour + 2.0
			G.pass_time(3.0)
			assert(w.s.menace.state in ["marching", "over"])
			print("they came with %d of %d" % [w.s.menace.hosts.size(), w.s.menace.want])
		"ring", "dig", "climb":
			var them: Dictionary = w.s.nations.filter(func(n): return w.at_war(n.id, G.nation()))[0]
			var a: Dictionary = w.s.armies.filter(func(x): return x.nation == them.id and not x.has("patrol"))[0]
			a.merge({"target": home.id, "state": "siege", "order": "attack", "loc": home.id, "pos": home.pos + World.camp_offset(home), "men": 600.0, "until": w.s.hour + 900.0}, true)
			Siege.open(w, home)
			w.s.hour = 32.0
			home.siege.since = w.s.hour
			w.advance(8.0)
			assert(not Ring.now(w, home).is_empty(), "nobody asks")
			await _enter(home)
			for i in 40:
				if is_instance_valid(f.ringwork.who) or only != "ring": break
				await p.wait(0.1)
			if only == "ring":
				f.player.position = f.resolve(f.ringwork.who.position + Vector3(5, 0, 5), 0.5)
				assert(await _go(func(): return f.ringwork.who.position, 2.6, true, 25.0), "cannot reach the quartermaster")
				await p.shot("war-ring")
				assert(f.ringwork.spots().size() == 1)
				f.ringwork.hear()
				await p.wait(0.2)
				await p.shot("war-ring-ask")
				f.ringwork.reply(0)
				assert(Ring.now(w, home).is_empty() and home.siege.ask.said.size() == 1)
				G.ui.open_siege(home)
				await p.wait(0.2)
				await p.shot("war-ring-siege")
			elif only == "dig":
				home.siege.works["mine"] = 0.5
				home.siege.erase("night")
				w.s.hour = 48.0 - 2.0
				await p.wait(1.2)
				assert(f.ringwork.job.get("kind", "") == "dig", "no bowls")
				var best: Dictionary = f.ringwork.job.bowls.reduce(func(x, y): return y if y.far < x.far else x)
				f.player.position = f.resolve(f.citywork.at(f.ringwork.job.bowls[0].q * 0.8), 0.5) # the big cities are a long walk
				for b in f.ringwork.job.bowls:
					var goal: Vector3 = f.citywork.at(b.q)
					assert(await _go(func(): return goal, 1.9, true, 30.0), "cannot reach a bowl")
					f.ringwork.listen(b)
					if b == best: await p.shot("war-bowl")
				var back: Vector3 = f.citywork.at(best.q)
				assert(await _go(func(): return back, 1.9, true, 30.0))
				f.ringwork.dig(best)
				assert(not f.ringwork.job.foes.is_empty())
				await p.wait(0.8)
				await p.shot("war-dig")
				await _hold(70.0)
				assert(home.siege.works.mine == 0.0, "the tunnel is still there")
			else:
				home.siege.erase("night")
				for i in 12:
					w.s.hour = 24.0 * (2 + i) - 2.0
					if Ring.night(w, home) == "climb": break
				await p.wait(1.2)
				assert(f.ringwork.job.get("kind", "") == "climb", "nobody climbs")
				var gate: Vector3 = f.citywork.at(f.ringwork.job.at)
				print("the gate is %.0f m away" % f.player.position.distance_to(gate))
				await _go(func(): return gate, 7.0, true, 40.0)
				await p.shot("war-climb")
				print("the bar is %.0f%% off when we get there" % (f.ringwork.job.get("bar", 1.0) * 100))
				await _hold(70.0)
				print("gate %.2f, %s" % [home.fort.gates[home.siege.front], home.siege.log[0].text])
				assert(home.fort.gates[home.siege.front] > 0.3, "they got it open")
		"charter":
			var pid: int = home.province
			for t in Charter.seats(w, pid): if t.owner != G.nation(): w.set_owner(t.id, G.nation())
			G.on_control_changed()
			G.hero.h.influence = 200.0
			var top := Warden.capital(w, pid)
			await _enter(top)
			f.moot._t = 0.0
			await p.wait(0.8)
			f.moot.open()
			assert(_pick("Has anybody ever"))
			await p.wait(0.2)
			await p.shot("war-charter-kinds")
			assert(_pick("The Common Road"))
			var q := Charter.of(w, pid)
			assert(q.state == "talking" and q.parts.size() == 3)
			var how := ["truth", "paid", "truth"]
			var n := 0
			for t in Charter.seats(w, pid):
				var part := Charter.part(w, t)
				if how[n] == "truth":
					await _enter(w.s.setts[part.against])
					await p.wait(1.0)
					var k: Dictionary = f.chartering.knows.filter(func(x): return x.from == t.id)[0]
					f.player.position = f.resolve(k.a.position + Vector3(6, 0, 4), 0.5)
					assert(await _go(func(): return k.a.position, 2.4, true, 20.0), "cannot reach whoever knows")
					f.chartering.ask(k)
					await p.wait(0.2)
					await p.shot("war-charter-knows")
					assert(_pick("May I tell"))
				await _enter(t)
				await p.wait(1.0)
				assert(is_instance_valid(f.chartering.delegate), "nobody by the hall of " + t.name)
				f.player.position = f.resolve(f.chartering.delegate.position + Vector3(4, 0, 5), 0.5)
				assert(await _go(func(): return f.chartering.delegate.position, 2.6, true, 20.0), "cannot reach the delegate")
				f.chartering.speak()
				await p.wait(0.2)
				if n == 0: await p.shot("war-charter-delegate")
				assert(_pick("Tell them what" if how[n] == "truth" else "What would it cost"))
				n += 1
				print("%s: %s, %d gold left" % [t.name, part.how, G.hero.h.gold])
			assert(Charter.ready(w, pid))
			await _enter(top)
			f.moot.open()
			assert(_pick("They will sign"))
			assert(Charter.has(w, pid, G.nation(), "road"))
			await p.wait(1.0)
			var at: Vector3 = f.citywork.at(f.moot._at())
			f.player.position = f.resolve(at + Vector3(f.moot._toward().x, 0, f.moot._toward().y) * 7.0, 0.5)
			f.player.yaw = atan2(f.moot._toward().x, f.moot._toward().y)
			await p.wait(0.5)
			await p.shot("war-charter-sworn")
			G.ui.open_map()
			await p.wait(0.4)
			await p.shot("war-charter-map")
		"keys":
			await _enter(home)
			wt.open()
			assert(wt.deeds().filter(func(d): return "Who has the keys" in d.text)[0].block != "", "given to a stranger")
			for i in 3: Seats.mark(w, "guard", home.id, "you did something")
			assert(_pick("Who has the keys"))
			assert(Keys.holds(w, home.id))
			w.s.hour = 24.0 * 3.0 - 1.0
			w.advance(12.0)
			await p.wait(1.6)
			assert(f.bench.line.size() == 3, "nobody is waiting: %d" % f.bench.line.size())
			var chair: Vector3 = f.citywork.at(f.bench.at)
			f.player.position = f.resolve(f.bench.line[2].position + Vector3(3, 0, 4), 0.5)
			await _go(func(): return chair, 3.2, true, 20.0)
			f.player.yaw = atan2(f.player.position.x - chair.x, f.player.position.z - chair.z)
			await p.wait(0.4)
			await p.shot("war-keys")
			f.bench.sit()
			await p.wait(0.2)
			await p.shot("war-keys-case")
			for i in 3:
				var c: Dictionary = Keys.CASES[Keys.mine(w).waiting[0]]
				assert(_pick(c.say[0][0]))
				print("%s: %s" % [c.who, c.say[0][1]])
			assert(Keys.mine(w).waiting.is_empty())
			await p.wait(0.8)
			assert(f.bench.line.is_empty())
			Keys.trust(w, 50.0)
			f.bench.sit()
			await p.wait(0.2)
			await p.shot("war-keys-city")
			assert(_pick("Send the city's own company"))
			assert(_pick("Have it work at stone"))
			G.ui.open_map()
			await p.wait(0.4)
			await p.shot("war-keys-map")
		"letter":
			await _enter(home)
			for i in 200:
				if is_instance_valid(f.runner.who) and f.runner.who.position.distance_to(f.player.position) < 3.2: break
				await p.wait(0.1)
			assert(not f.runner.spots().is_empty(), "nobody comes")
			assert(f.runner.who.position.distance_to(f.player.position) < 3.4, "they never catch up: %.1f" % f.runner.who.position.distance_to(f.player.position))
			f.player.yaw += PI
			await p.wait(0.3)
			await p.shot("war-letter")
			f.runner.read()
			await p.wait(0.2)
			await p.shot("war-letter-read")
			assert(_pick("Tell them I will come"))
			assert(Summons.now(w) == "table" and G.ui.marker != Vector2.INF)
			G.ui.open_journal()
			await p.wait(0.3)
			await p.shot("war-letter-journal")
			G.ui.close()
			wt.open()
			G.ui.close()
			await p.wait(0.8)
			assert(Summons.now(w) == "deed", Summons.now(w))
			Seats.mark(w, "guard", home.id, "something")
			Quarters.like(w, home.id, "citadel", 5.0)
			await p.wait(0.8)
			assert(Summons.now(w) == "warden", Summons.now(w))
		"chatter": # how much the game says to somebody who only waits, day by day
			for n in w.s.nations: n.think = w.s.hour + 6.0
			for a in w.s.armies: w._idle(a, 20.0)
			await _enter(home)
			Seats.mark(w, "guard", home.id, "x")
			Keys.give(w, home)
			var heard := []
			G.toast.connect(func(text, _c): heard.append(text))
			var days := 24
			for i in days * 4:
				G.pass_time(6.0)
				await p.wait(0.05)
			print("%d messages in %d days, %.1f a day" % [heard.size(), days, float(heard.size()) / days])
			var kinds := {}
			for x in heard:
				var k := " ".join(Array(x.split(" ")).slice(-3))
				kinds[k] = kinds.get(k, 0) + 1
			for x in heard.slice(0, 60): print("   ", x.left(150))
		"strike":
			Strike.begin(w, home, "boots", "dead")
			await _enter(home)
			await p.wait(1.0)
			var pk: Picket = f.picket
			assert(pk.crowd.size() == 5 and pk.cast.size() == 4, "nobody on strike")
			for k in ["bought", "short", "dead"]:
				f.player.position = f.resolve(pk.cast[k].position + Vector3(5, 0, 3), 0.5)
				assert(await _go(func(): return pk.cast[k].position, 2.4, true, 20.0), "cannot reach: " + k)
				if k == "bought":
					var to: Vector3 = pk.cast[k].position - f.player.position
					f.player.yaw = atan2(-to.x, -to.z)
					await p.wait(0.3)
					await p.shot("war-strike")
				pk.ask(k)
				await p.wait(0.2)
				if k == "dead": await p.shot("war-strike-told")
				G.ui.close()
			assert(Strike.known(w))
			Summons.of(w).read = true
			await p.wait(1.2)
			assert("strike" in f.runner.line, "nobody says so: " + f.runner.line)
			G.ui.open_journal()
			await p.wait(0.2)
			await p.shot("war-strike-journal")
			G.ui.close()
			f.player.position = f.resolve(pk.cast.house.position + Vector3(4, 0, 4), 0.5)
			assert(await _go(func(): return pk.cast.house.position, 2.6, true, 20.0), "cannot reach the steps")
			pk.steps()
			await p.wait(0.2)
			await p.shot("war-strike-steps")
			assert(_pick("Say out loud"))
			assert(Strike.now(w).is_empty() and w.s.strike.work > w.s.hour)
			await p.wait(1.0)
			assert(pk.cast.is_empty(), "they are still there")
		"dissent":
			var top := Warden.capital(w, w.s.setts[w.nation(G.nation()).capital].province)
			var to: Dictionary = Campaign.targets(w, G.nation(), top.id)[0]
			Campaign.lay(w, to.id, top.id)
			w.s.campaign.set = w.s.hour - 24.0
			Dissent.begin(w)
			var d := Dissent.now(w)
			assert(d.get("sides", []).size() == 2, "they all agree")
			print("%s says %s, %s says %s" % [d.sides[0].name, d.sides[0].plan, d.sides[1].name, d.sides[1].plan])
			await _enter(top)
			await p.wait(1.2)
			assert(f.council.cast.size() == 2, "nobody is arguing")
			f.player.position = f.resolve(cw.at(f.moot._at() + f.moot._toward() * 10.0), 0.5)
			var mid := func(): return (f.council.cast[0].position + f.council.cast[1].position) * 0.5
			assert(await _go(mid, 2.6, true, 20.0), "cannot reach the captains")
			await p.shot("war-dissent")
			f.council.hear()
			await p.wait(0.2)
			await p.shot("war-dissent-words")
			G.ui.close()
			var spot := Council.place(w, to)
			f.place_player(spot + (spot - to.pos).normalized() * 6.0)
			await p.wait(2.0)
			assert(is_instance_valid(f.council._node), "no hollow")
			var there: Vector3 = f.council._node.position - f.player.position
			f.player.yaw = atan2(-there.x, -there.z)
			await p.wait(0.4)
			await p.shot("war-dissent-hollow")
			for h in [12.0, 23.0]:
				w.s.hour = floorf(w.s.hour / 24.0) * 24.0 + h
				f.council.watch()
				await p.wait(0.2)
				if h < 13.0: await p.shot("war-dissent-seen")
				G.ui.close()
			d = Dissent.now(w)
			assert(d.seen.size() == 2, "saw %d of 2" % d.seen.size())
			for s in d.sides: print("  %s: %s" % [s.plan, d.seen[s.plan].so])
			f.council.settle(d.sides[0].plan)
			assert(not Dissent.open(w))
			G.ui.open_journal()
			await p.wait(0.3)
			await p.shot("war-dissent-journal")
			G.ui.close()
		"refuse":
			var pid: int = home.province
			var top := Warden.capital(w, pid)
			for cid in w.s.provinces[pid].counties:
				var x: Dictionary = w.s.setts[w.s.counties[cid].seat]
				if x.owner != G.nation(): w.set_owner(x.id, G.nation())
			for x in w.s.setts: if x.province == pid: x["mood"] = 0.35
			await _enter(top)
			for i in 20:
				if is_instance_valid(f.moot.warden): break
				await p.wait(0.1)
			f.player.position = f.resolve(cw.at(f.moot._at() + f.moot._toward() * 4.0), 0.5)
			for cid in w.s.provinces[pid].counties: w.s.provinces[pid].get_or_add("voices", {})[cid] = w.s.hour + 99.0
			f.moot.open()
			await p.wait(0.2)
			assert(_pick("One from every house"))
			await p.wait(0.2)
			await p.shot("war-refuse")
			assert(Warden.order(w, pid).get("by", "") != "you", "they did it anyway")
			assert(_pick("You have my word"))
			assert(Warden.order(w, pid).kind == "levy" and w.s.provinces[pid].has("vouch"))
			G.ui.open_journal()
			await p.wait(0.3)
			await p.shot("war-refuse-journal")
			G.ui.close()
			for x in w.s.setts: if x.province == pid: x["mood"] = 0.2
			G.pass_time(25.0)
			assert(Warden.ear(w, pid) == -1 and Warden.order(w, pid).get("by", "") != "you", "they forgot")
		"bread":
			var list: Array = w.s.counties[home.county].setts.map(func(s): return w.s.setts[s]).filter(func(t): return t.owner == G.nation() and t.id != home.id)
			var thin: Dictionary = list[0]
			for t in w.s.setts: if t.owner == G.nation(): t.food = Logistics.STORAGE[t.type]
			thin.food = 12.0
			thin["mood"] = 0.4
			await _enter(home)
			f.wartable.open()
			await p.wait(0.2)
			await p.shot("war-bread")
			assert(_pick("Ask for bread wagons to " + thin.name))
			var c := Relief.coming(w, thin.id)
			assert(not c.is_empty() and c.pledged and G.ui.track_convoy == c.id)
			G.pass_time(0.5)
			f.place_player(c.pos + Vector2(12, 0))
			await p.wait(1.5)
			await p.shot("war-bread-road")
			for i in 90:
				if w.logistics.convoy(c.id).is_empty(): break
				w.advance(0.5, c.pos)
			await p.wait(0.3)
			var left: Dictionary = w.logistics.convoy(c.id)
			print("bread %.0f, heart %.2f, day %.1f %s" % [thin.food, thin.mood, w.s.hour / 24.0, [left.get("leg"), left.get("progress"), left.get("wait"), left.get("path")] if not left.is_empty() else c.story.map(func(x): return x.text)])
			assert(thin.food > 60.0 and thin.mood > 0.48, "nobody noticed")
			await p.shot("war-bread-in")
		"growth":
			var h: Dictionary = w.s.hamlets.filter(func(x): return Hamlets.holder(w, x) == G.nation() and x.empty <= 0.0).reduce(func(a, b): return b if b.pos.distance_to(home.pos) < a.pos.distance_to(home.pos) else a)
			home.refugees = 60.0
			h.merge({"trouble": "", "right": 40.0, "stores": 90.0, "houses": 4, "base": 4}, true)
			f.place_player(h.pos + Vector2(0, 46))
			await p.wait(2.0)
			var see := func(nm: String) -> void:
				var to: Vector3 = f.at(h.pos) - f.player.position
				f.player.yaw = atan2(-to.x, -to.z)
				await p.wait(0.6)
				await p.shot(nm)
			await see.call("war-growth-four")
			assert(Hamlets.roofless(w, h).size() > 0, "nobody needs a roof")
			G.ui.open_hamlet(h)
			await p.wait(0.2)
			await p.shot("war-growth-ask")
			G.ui.close()
			for i in 6:
				w.s.hour = floorf(w.s.hour / 24.0) * 24.0 + 9.0
				h["came"] = -999.0
				h.stores = 90.0
				h.trouble = ""
				home.refugees = 60.0
				var d: Array = G.hamlet_deeds(h).filter(func(x): return "sleeping in the street" in x.text)
				assert(d.size() == 1 and d[0].block == "", "cannot ask")
				var was: int = h.houses
				d[0].do.call()
				await p.wait(0.2)
				assert(h.houses == was + 1, "no roof")
			w.s.hour = floorf(w.s.hour / 24.0) * 24.0 + 11.0
			f.place_player(h.pos + Vector2(0, 58))
			await p.wait(1.5)
			await see.call("war-growth-ten")
			assert(Hamlets.fenced(h) and f.wayside.hamlets[h.id].houses == 10)
			for way in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN]: # in by either gap, and not through the logs
				var at: Vector3 = f.at(h.pos + way * 47.0)
				for i in 50:
					var on: Vector3 = f.resolve(at - Vector3(way.x, 0, way.y) * 0.25, 0.45)
					at = on
				var left: float = f.flat(at).distance_to(h.pos)
				assert(left < 37.0 if way.y == 0.0 else left > 40.0, "%s: %.1f m from the well" % [way, left])
		"loaf":
			var t: Dictionary = w.s.setts.filter(func(x): return x.type == 2 and x.owner == G.nation() and x.battle < 0 and not x.has("siege"))[0]
			var ringers: Dictionary = w.s.armies.filter(func(a): return w.at_war(a.nation, G.nation()) and not a.get("patrol", false))[0]
			ringers.merge({"target": t.id, "state": "siege", "order": "attack", "pos": t.pos + World.camp_offset(t), "men": 900.0, "supply": 90.0}, true)
			Siege.open(w, t)
			w.s.hour += fposmod(9.0 - w.s.hour, 24.0)
			t.siege.next = INF # nobody storms, digs or asks anything today
			t.siege["ask"] = {"n": 0, "next": INF, "now": "", "since": 0.0, "seen": [], "said": []}
			t.siege["night"] = Ring._eve(w)
			t.siege.will = 0.5
			t.food = Logistics.STORAGE[2] * 0.3
			Quarters.own(t, "crafts").like = 45.0
			var bl: Breadline = f.breadline
			var wait_for := func(k: String) -> void:
				for i in 60: if bl.kind != k: await p.wait(0.2)
				assert(bl.kind == k, "%s instead of %s: %s, food %.2f, open %s" % [bl.kind, k, LastLoaf.now(w, t), LastLoaf.share(t), Ring.open(w, t)])
				await p.wait(0.6)
			var near := func(a: Vector3, off: Vector3) -> void:
				f.player.position = f.resolve(a + off, 0.5)
				f.player.yaw = atan2(off.x, off.z)
				await p.wait(0.6)
			f.place_player(t.pos + Vector2(0, 7))
			await wait_for.call("queue")
			var d := bl.town.plan.hall_dir()
			var out := Vector3(d.x, 0, d.y)
			await near.call(bl.who.position, out * 7.0)
			await p.shot("war-loaf-queue")
			await near.call(bl.who.position, out * 2.0)
			assert(bl.spots().size() == 1 and bl.spots()[0].pos.distance_to(f.player.position) < bl.spots()[0].r)
			bl.open()
			await p.wait(0.3)
			await p.shot("war-loaf-words")
			assert(_pick("see the floor") and LastLoaf.eats(t) < 1.0 and bl.kind == "")
			w.s.hour += 24.0
			t.food = Logistics.STORAGE[2] * 0.2
			await wait_for.call("count")
			bl.open()
			assert(_pick("go for a walk") and bl.doors.size() >= 2 and bl.doors.filter(func(x): return x.it).size() == 1 and bl.marks().size() == bl.doors.size())
			var had: float = t.food
			for x in bl.doors.duplicate(): if not x.it:
				await near.call(cw.at(x.q), Vector3(1.2, 0, 1.2))
				assert(_press_at(bl.spots(), "Listen"))
			for x in bl.doors.duplicate(): if x.it:
				await near.call(cw.at(x.q), Vector3(1.2, 0, 1.2))
				assert(_press_at(bl.spots(), "Listen"))
			await p.wait(0.3)
			await p.shot("war-loaf-cellar")
			assert(_pick("By the front") and t.food > had)
			w.s.hour += 24.0 + fposmod(20.0 - w.s.hour, 24.0)
			t.food = Logistics.STORAGE[2] * 0.08
			t.siege.will = 0.45 if w.s.seed != 9 else 0.05
			t.siege["night"] = Ring._eve(w)
			await wait_for.call("vote")
			await near.call(bl.who.position, out * 11.0)
			await p.shot("war-loaf-fires")
			await near.call(bl.who.position, out * 2.0)
			bl.open()
			await p.wait(0.3)
			await p.shot("war-loaf-vote")
			assert(_pick("Hold. I am" if w.s.seed != 9 else "Open them"))
			await p.wait(0.3)
			await p.shot("war-loaf-voted")
			print("they %s: %s" % ["hold" if bl._result.stands else "open", bl._result])
			assert(bl._result.stands != (w.s.seed == 9) and LastLoaf.held(w, t) == bl._result.stands and t.siege.terms.is_empty() == bl._result.stands)
			G.ui.close()
			await p.wait(1.0)
			assert(bl.kind == "" and G.save_game(true) and G.load_game())
		"market":
			var t: Dictionary = w.s.setts.filter(func(x): return x.type == 2 and x.owner == G.nation() and x.battle < 0 and not x.has("siege"))[0]
			w.advance(MarketDay.due(w, t) * 24.0 + fposmod(9.0 - w.s.hour, 24.0))
			if MarketDay.due(w, t) > 0: w.advance(MarketDay.due(w, t) * 24.0)
			assert(MarketDay.on(w, t), "no market: due %d at %.1f, siege %s" % [MarketDay.due(w, t), fmod(w.s.hour, 24.0), t.has("siege")])
			assert(Summons.calls(w, t.pos).any(func(c): return "buyers" in c.text), "nobody says it is market day")
			var m := MarketDay.today(w, t)
			if not "factor" in m.who: # today there has to be one
				m.who.append("factor")
				m.factor = MarketDay.foe(w, t)
				for l in m.lots: l.limits["factor"] = 120
			f.place_player(t.pos + Vector2(0, 7))
			for i in 60: if f.auction.cast.is_empty(): await p.wait(0.2)
			assert(f.auction.cast.has("crier") and f.auction.cast.has("factor"))
			await p.wait(1.5)
			var town: Town = f.auction.town
			var to: Vector2 = f.auction.here - cw.ward("merchants").dir * 8.5 if not cw.ward("merchants").is_empty() else f.auction.here
			f.player.position = f.resolve(town._org + Vector3(to.x, 0, to.y), 0.5)
			var way: Vector2 = to - f.auction.here
			f.player.yaw = atan2(way.x, way.y)
			await p.wait(0.8)
			await p.shot("war-market-crowd")
			f.player.position = f.resolve(town._org + Vector3(f.auction.here.x, 0, f.auction.here.y) + Vector3(way.x, 0, way.y).normalized() * 2.4, 0.5)
			await p.wait(0.6)
			await p.shot("war-market-crier")
			f.player.position = f.resolve(town._org + Vector3(f.auction.here.x, 0, f.auction.here.y) + Vector3(way.x, 0, way.y).normalized() * 4.4, 0.5)
			await p.wait(0.5)
			assert(f.auction.spots().any(func(s): return s.pos.distance_to(f.player.position) < s.r), "nowhere to stand")
			f.auction.open()
			await p.wait(0.3)
			await p.shot("war-market-first")
			assert(_pick("Bid "))
			await p.wait(0.2)
			await p.shot("war-market-bid")
			for i in 30: if MarketDay.up(m).sold == "": assert(_pick("Bid "))
			assert(MarketDay.up(m).sold == "you")
			await p.wait(0.2)
			await p.shot("war-market-won")
			var id: int = MarketDay.hosts(w, G.nation(), t.pos)[0].id
			assert(_pick("To the ") and w.s.loads.size() == 1 and w.s.loads[0].host == id)
			for i in 12: if not m.known and "factor" in MarketDay.left(m): f.auction._look("factor")
			if not m.known: m.known = true
			t["lanes"].merge({"grip": 1, "like": 20.0}, true)
			assert(_pick("changed for sand") and m.sand)
			MarketDay.up(m).limits["factor"] = 400
			assert(_pick("Shake") and MarketDay.up(m).sold == "factor")
			assert(_pick("Next lot") and w.s.loads.size() == 2 and w.s.loads[1].sand)
			assert(_pick("Say out loud") and not f.auction.cast.has("factor"))
			await p.wait(0.2)
			await p.shot("war-market-exposed")
			G.ui.close()
			for h in 90: w.advance(1.0)
			print("arrived: ", w.s.loads.is_empty(), ", kit ", w.army(id).get("kit", {}))
			assert(w.s.loads.is_empty())
			await p.wait(1.0)
			for i in 20: if not f.auction.cast.is_empty(): await p.wait(0.2)
			assert(f.auction.cast.is_empty(), "still there: due %d, siege %s, live %s, panel %s" % [MarketDay.due(w, t), t.has("siege"), f.live, G.ui.panel.visible])
			assert(G.save_game(true) and G.load_game(), "cannot save: danger %s" % f.in_danger)
		"lanes":
			var t: Dictionary = w.s.setts.filter(func(x): return x.type == 2 and x.owner == G.nation() and x.battle < 0 and not x.has("siege"))[0]
			Lanes.own(w, t).merge({"grip": 2, "like": 0.0, "mine": false}, true)
			w.advance(fposmod(21.0 - w.s.hour, 24.0))
			f.place_player(t.pos + Vector2(0, 7))
			for i in 60: if f.alley.men.is_empty(): await p.wait(0.2)
			assert(f.alley.state == "out" and is_instance_valid(f.alley.boss) and f.alley.men.size() == 4, "%s, %d of them" % [f.alley.state, f.alley.men.size()])
			var look := func(a: Node3D, off: Vector3) -> void:
				f.player.position = f.resolve(a.position + off, 0.5) # on foot: a journey would sweep them off the street
				f.player.yaw = atan2(off.x, off.z)
				await p.wait(0.5)
			await look.call(f.alley.boss, Vector3(2.6, 0, 1.0))
			await p.shot("war-lanes-boss")
			assert(f.alley.spots().any(func(s): return "Speak with" in s.label and s.pos.distance_to(f.player.position) < s.r + 1.0), "nobody to speak with")
			f.alley.speak()
			await p.wait(0.3)
			await p.shot("war-lanes-words")
			assert(G.ui._deeds.list.call().filter(func(d): return d.block == "").size() == 1, "%s" % [G.ui._deeds.list.call().map(func(d): return [d.text, d.block])]) # an ear is all you can buy here
			var gold: float = G.hero.h.gold
			assert(_pick("Who rides") and Lanes.hears(w) and Lanes.grip(t) == 3 and G.hero.h.gold < gold)
			G.ui.close()
			for round_ in 2: # back to one quarter
				f.alley.clear()
				f.alley._night = -1
				for i in 60: if f.alley.men.is_empty(): await p.wait(0.2)
				await look.call(f.alley.men[0], Vector3(3.0, 0, 1.5))
				if round_ == 0: await p.shot("war-lanes-round")
				f.alley.fight()
				await p.wait(1.0)
				if round_ == 0: await p.shot("war-lanes-fight")
				assert(f.alley.men.size() >= 2, "%d of them" % f.alley.men.size())
				for a in f.alley.men.duplicate(): f.hit(f.player, a, a.max_hp * 0.8, "blade")
				await p.wait(0.4)
				for a in f.alley.men.duplicate(): if is_instance_valid(a) and not a.dead: f.hit(f.player, a, a.max_hp * 3.0, "blade")
				await p.wait(0.8)
				assert(Lanes.grip(t) == 2 - round_, "round %d: %d quarters, %s" % [round_, Lanes.grip(t), f.alley.state])
			for i in 60: if not is_instance_valid(f.alley.boss): await p.wait(0.2)
			await look.call(f.alley.boss, Vector3(2.6, 0, 1.0))
			f.alley.fight(true)
			await p.wait(0.6)
			for a in f.alley.men.duplicate(): if a.d.look == "axe": a.hp = a.max_hp * 0.2
			await p.wait(0.4)
			await p.shot("war-lanes-knee")
			assert(f.alley.state == "knee" and _pick("Then it is mine" if w.s.seed == 9 else "to the watch"))
			await p.wait(0.6)
			assert(Lanes.rec(t).mine == (w.s.seed == 9) and Lanes.grip(t) == int(w.s.seed == 9))
			assert(G.save_game(true) and G.load_game(), "cannot save it")
		"satchel":
			for a in w.s.armies: # nobody in these scenes thinks for themselves
				if not Satchel.now(w).is_empty(): break
				if a.nation == G.nation() or a.get("patrol", false) or a.state != "idle": continue
				for t in w.s.setts:
					if t.owner != G.nation() or not w.at_war(a.nation, t.owner) or t.battle >= 0 or not w._order(a, "attack", t.id): continue
					Satchel.tick(w)
					if not Satchel.now(w).is_empty(): break
					w._idle(a, 0.0)
			assert(not Satchel.now(w).is_empty(), "nobody rides")
			w.advance(2.0)
			var q := Satchel.now(w)
			var ahead := Satchel.along(q.line, (w.s.hour - q.left) * Satchel.pace(w) + 110.0)
			f.place_player(ahead)
			await p.wait(0.6)
			print("calls: %s" % [Summons.calls(w, ahead).map(func(c): return c.text)])
			for i in 40:
				if is_instance_valid(f.courier.a): break
				await p.wait(0.1)
			assert(is_instance_valid(f.courier.a), "no rider: gap %.0f, live %s" % [Satchel.at(w).distance_to(f.flat(f.player.position)), f.live])
			var to: Vector3 = f.courier.a.position - f.player.position
			f.player.yaw = atan2(-to.x, -to.z)
			await p.wait(1.0)
			var was: Vector3 = f.courier.a.position
			await p.wait(1.5)
			var fast: float = f.courier.a.position.distance_to(was) / 1.5
			await p.shot("war-satchel-rider")
			assert(fast > 5.0 and fast < 16.0, "he rides at %.1f m/s" % fast)
			print("he rides at %.1f m/s, %d with me" % [fast, f.courier._pals()])
			for i in 160: # stand in the road, wherever that is now
				if q.get("stopped", false): break
				f.player.position = f.at(Satchel.along(q.line, (w.s.hour - q.left) * Satchel.pace(w) + 7.0))
				if i > 60 and is_instance_valid(f.courier.a): f.courier.a.hp = f.courier.a.max_hp * 0.3 # too few of us: bring him down
				await p.wait(0.1)
			assert(q.get("stopped", false), "he never stopped")
			print("stopped, alive %s" % (is_instance_valid(f.courier.a) and not f.courier.a.dead))
			assert(f.courier.spots().size() == 1)
			await p.wait(0.4)
			var look: Vector3 = f.at(q.at) - f.player.position
			f.player.yaw = atan2(-look.x, -look.z)
			await p.wait(0.5)
			await p.shot("war-satchel-stopped")
			f.courier.open()
			await p.wait(0.2)
			await p.shot("war-satchel-words")
			var host: Dictionary = Satchel.host(w)
			var pick: String = {77: "Change the name", 9: "Seal it again"}.get(w.s.seed, "Keep it")
			var sid: int = q.sid
			var back: Dictionary = bytes_to_var(var_to_bytes(w.to_save()))
			assert(back.rider.line == q.line and back.rider.stopped, "the rider is not in the save")
			assert(not host.is_empty() and _pick(pick), "no such choice: " + pick)
			await p.wait(0.3)
			await p.shot("war-satchel-%d" % w.s.seed)
			print("%s: host %s, target %d (was %d), letter %s" % [pick, host.state, host.target, sid, host.get("letter", {})])
			assert(Satchel.now(w).is_empty() and f.courier.spots().is_empty())
			if pick == "Keep it": assert(host.state == "idle", "it marches all the same")
			elif pick == "Seal it again": assert(host.target == sid and host.state == "muster")
			else: assert(host.has("letter") != (host.target == sid), "neither fooled nor marching")
			f.writing.start({}, w.s.setts[w.nation(G.nation()).capital].pos) # and one of ours, for them to find
			var one: Dictionary = {}
			for x in Letter.hosts(w, f.writing.from): if one.is_empty() and not Letter.places(w, x, "take").is_empty(): one = x
			assert(not one.is_empty(), "nobody to write to")
			for o in w.s.armies: if w.at_war(o.nation, G.nation()) and o.state == "idle" and not o.get("patrol", false): o.pos = one.pos + Vector2(30, 0) # so that somebody is there to catch it
			f.writing._host(one)
			f.writing._put("task", "take")
			f.writing._put("sid", Letter.places(w, one, "take")[0].id)
			f.writing._put("stop", "never")
			await p.wait(0.2)
			await p.shot("war-feint")
			var had: float = G.hero.h.influence
			assert(_pick("Send it by the road they watch"), "no such road")
			assert(one.letter.has("feint") and one.state == "idle" and G.hero.h.influence < had)
		"writing":
			var cap: Dictionary = w.s.setts[w.nation(G.nation()).capital]
			var pick := func(i: int) -> void:
				var d: Array = f.writing.deeds()
				assert(d.size() > i and d[i].block == "", "cannot choose %d of %s" % [i, d.map(func(x): return [x.text, x.block])])
				d[i].do.call()
				await p.wait(0.15)
			var open_ := func() -> int: # the first one that can be chosen
				var d: Array = f.writing.deeds()
				for i in d.size(): if d[i].block == "": return i
				return -1
			var a: Dictionary = Letter.hosts(w, cap.pos).filter(func(x): return Letter.near(w, x.pos, G.nation()) <= 0.0)[0] # nobody is about to attack this camp
			f.place_player(a.pos + Vector2(0, 5))
			await p.wait(1.5)
			G.ui.open_camp(a)
			await p.wait(0.2)
			await p.shot("war-writing-camp")
			G.ui.close()
			f.writing.start(a)
			await pick.call(1)
			await p.shot("war-writing-where")
			await pick.call(open_.call())
			await p.shot("war-writing-stop")
			await pick.call(2)
			await pick.call(0)
			await p.shot("war-writing-said")
			await pick.call(0)
			assert(Letter.bound(a) and a.letter.task == "hold" and a.letter.stop == "many", "not read: %s" % [a.get("letter")])
			var b: Dictionary = Letter.hosts(w, cap.pos)[0]
			assert(b.id != a.id)
			f.writing.start({}, cap.pos)
			await p.wait(0.2)
			await p.shot("war-writing-who")
			await pick.call(0)
			await pick.call(0)
			await pick.call(open_.call())
			await pick.call(0)
			await pick.call(0)
			await p.shot("war-writing-rider")
			var had: float = G.hero.h.influence
			await pick.call(0)
			var sent: Array = Letter.out(w).filter(func(x): return x.id != a.id)
			assert(sent.size() == 1 and not Letter.bound(sent[0]) and G.hero.h.influence < had, "no rider")
			sent[0].letter.caught = false
			G.ui.open_journal()
			await p.wait(0.2)
			await p.shot("war-writing-journal")
			G.ui.close()
			G.pass_time(ceilf(sent[0].letter.due - w.s.hour) + 1.0)
			await p.wait(0.3)
			assert(Letter.bound(sent[0]) and sent[0].order == "attack", "the rider got there and nothing happened: %s" % [sent[0].get("letter")])
			assert(G.save_game(true) and G.load_game(), "cannot save it")
			await p.wait(1.0)
			assert(Letter.out(G.world).size() == 2, "the letters were lost")
		"founding":
			var me := G.nation()
			var h: Dictionary = w.s.hamlets.filter(func(x): return Hamlets.holder(w, x) == me and x.empty <= 0.0 and Founding.block(w, x) in ["", "They have trouble enough for the moment", "They would want it from one of their own. You have not got hearthright here"])[0]
			h.merge({"trouble": "", "right": 85.0, "stores": 90.0, "houses": 12, "base": 5, "secret": "", "told": true}, true)
			assert(Founding.block(w, h) == "", Founding.block(w, h))
			f.place_player(h.pos + Vector2(0, 58))
			await p.wait(1.5)
			await p.shot("war-found-before")
			G.ui.open_hamlet(h)
			await p.wait(0.2)
			await p.shot("war-found-hamlet")
			var d: Array = G.hamlet_deeds(h).filter(func(x): return "This is a village" in x.text)
			assert(d.size() == 1 and d[0].block == "", "cannot ask: %s" % [d])
			d[0].do.call()
			await p.wait(0.2)
			await p.shot("war-found-tradition")
			G.ui._writ_deeds(h)[0].do.call()
			await p.wait(0.2)
			await p.shot("war-found-building")
			var hour: float = w.s.hour
			var gold: int = G.hero.h.gold
			G.ui._writ_deeds(h)[2].do.call()
			await p.wait(3.0)
			var v: World = G.world
			var t: Dictionary = v.s.setts[-1]
			assert(t.get("founded", -1.0) > hour and t.owner == me and t.site == 2 and gold - G.hero.h.gold == Founding.COST, "not founded")
			assert(not is_same(G.field, f) and G.field.player.position.is_finite())
			v.s.hour = floorf(v.s.hour / 24.0) * 24.0 + 34.0
			G.field.place_player(t.pos + Vector2(0, World.radius(t) + 26.0))
			await p.wait(3.0)
			var to: Vector3 = G.field.at(t.pos) - G.field.player.position
			G.field.player.yaw = atan2(-to.x, -to.z)
			await p.wait(0.6)
			await p.shot("war-found-village")
			assert(G.field.towns.has(t.id), "no village stands there")
			G.ui.open_map()
			await p.wait(0.5)
			await p.shot("war-found-map")
			G.ui.close()
			assert(G.save_game(true), "cannot save")
			assert(G.load_game(), "cannot load")
			await p.wait(2.0)
			assert(G.world.s.setts[-1].name == t.name and G.world.links[t.id].size() > 0)
			print("%s, roads to %s" % [t.name, G.world.links[t.id].map(func(i): return G.world.s.setts[i].name)])
		"accord":
			var top := Warden.capital(w, w.s.setts[w.nation(G.nation()).capital].province)
			var to: Dictionary = Campaign.targets(w, G.nation(), top.id)[0]
			var other: Array = Realms.living(w).filter(func(n): return not n.id in [G.nation(), to.owner])
			assert(not other.is_empty(), "only two realms")
			Realms.sign_truce(w, G.nation(), other[0].id, 12.0)
			Campaign.lay(w, to.id, top.id)
			assert(Accord.willing(w).size() == 1, "nobody to ask")
			G.ui.open_journal()
			await p.wait(0.2)
			await p.shot("war-accord-journal")
			G.ui.close()
			await _enter(w.s.setts[other[0].capital])
			for i in 30:
				if is_instance_valid(f.envoy.who): break
				await p.wait(0.1)
			assert(is_instance_valid(f.envoy.who), "nobody receives you")
			f.player.position = f.resolve(f.envoy.who.position + Vector3(5, 0, 4), 0.5)
			assert(await _go(func(): return f.envoy.who.position, 2.5, true, 20.0), "cannot reach the marshal")
			await p.shot("war-accord")
			f.envoy.open()
			await p.wait(0.2)
			await p.shot("war-accord-words")
			assert(_pick("Bread for the road"))
			assert(Accord.now(w).nation == other[0].id and Accord.willing(w).is_empty())
			w.s.campaign.day = w.s.hour + 1.0
			G.pass_time(3.0)
			await p.wait(0.2)
			print("state %s, theirs %s on %s" % [w.s.campaign.state, w.s.campaign.accord.hosts, w.s.campaign.accord.aim])
		"others":
			# a host outside one of ours, its wagons, and why it went home
			var ours: Dictionary = w.s.setts.filter(func(x): return x.owner == G.nation() and x.id != home.id and x.type > 0 and x.pos.distance_to(home.pos) < w.far(2400.0))[0]
			var a: Dictionary = w.s.armies.filter(func(x): return w.at_war(x.nation, G.nation()) and not x.get("patrol", false))[0]
			a.merge({"pos": ours.pos + World.camp_offset(ours), "state": "siege", "order": "attack", "target": ours.id, "supply": 50.0, "until": w.s.hour + 900.0}, true)
			Siege.open(w, ours)
			var o: Dictionary = Seats.orders(w, home.id).filter(func(x): return x.type == "stores")[0]
			print(o.gain)
			G.accept(o)
			assert(G.quest_spot(o).army == a.id)
			await _enter(home)
			f.burn_stores(a)

			assert(not o in G.hero.h.contracts and a.supply < 11.0)
			var inf: float = G.hero.h.influence
			G._on_event("held", "They lift the siege.", {"sid": ours.id, "hungry": true})
			await p.wait(0.2)
			assert(G.hero.h.influence > inf and w.s.ledger[0].came != "", "nobody said why")
			print(w.s.ledger[0])
			# a road post in the wrong hands
			var post: Dictionary = w.s.posts.filter(func(x): return x.pos.distance_to(home.pos) < w.far(1700.0))[0]
			post.owner = a.nation
			post.until = w.s.hour + 90.0
			var q: Dictionary = Seats.orders(w, home.id).filter(func(x): return x.type == "post")[0]
			G.accept(q)
			assert(G.quest_spot(q).has("pos"))
			q = G.hero.h.contracts.back()
			post = w.s.posts[q.post]
			for x in w.s.armies: if w.at_war(x.nation, G.nation()): x.pos = Vector2(90000, 90000)
			f.place_player(post.pos + Vector2(2, 1))
			await p.wait(1.0)
			G.claim_road_post(post)
			assert(not q in G.hero.h.contracts and post.owner == G.nation(), "the road is not ours")
			# their great work, after dark
			foe = w.s.setts.filter(func(x): return x.type == 2 and x.seat and w.at_war(x.owner, G.nation()))[0]
			Seats.begin(w, foe.id, "council")
			foe.work.state = "done"
			foe.work.part = 1.0
			G.accept({"type": "wreck", "sid": foe.id, "gold": 140, "inf": 14, "from": home.id, "text": "Wreck it"})
			w.s.hour = floorf(w.s.hour / 24.0) * 24.0 + 46.0
			await _enter(foe)
			f.player.position = f.resolve(cw.at(wt.site) + Vector3(4.5, 0, 0), 0.5)
			await p.wait(0.3)
			await p.shot("war-wreck")
			assert(_press("Set fire"))
			assert(foe.work.state == "building" and foe.work.part < 0.01)
			Seats.pledge(w, foe.id, "poor", 5)
			Seats.pledge(w, foe.id, "gardens", 5)
			Seats.begin(w, home.id, "council")
			home.work.state = "done"
			G.ui.open_map()
			await p.wait(0.4)
			await p.shot("war-map")
			G.ui.close()
		"walls", "rise", "lost":
			await _enter(home)
			var o: Array = Seats.orders(w, home.id)
			for x in o: if x.type in ["walls", "cause"]: G.accept(x)
			foe = w.s.setts[G.hero.h.contracts.filter(func(x): return x.type == ("walls" if only == "walls" else "cause"))[0].sid]
			await _enter(foe)
			if only == "walls":
				var was := Seats.storm(w, foe.id, G.nation())
				for g in 4:
					if g > 0: f.player.position = f.resolve(cw.at(cw.town.plan.axis(g) * (cw.town.plan.rad - 30.0)), 0.5)
					assert(await _go(func(): return wt.gate(g), 4.0, true, 60.0), "cannot reach the gate")
					if g == 0: await p.shot("war-walls")
					assert(_press("Draw this"))
					await p.wait(0.2)
					for u in f.actors.duplicate(): if u.side == foe.owner and not u.calm: f.remove(u)
					await p.wait(0.3)
				assert(G.nation() in foe.fort.drawn and wt.orders_of("walls", foe.id).is_empty())
				print("storm: %s, then %s" % [Seats.pct(was), Seats.pct(Seats.storm(w, foe.id, G.nation()))])
				return
			w.s.hour = floorf(w.s.hour / 24.0) * 24.0 + 21.0
			for a in w.s.armies: if a.nation == G.nation() and not a.get("patrol", false): # one of ours outside
				a.pos = foe.pos + World.camp_offset(foe)
				a.state = "siege"
				a.order = "attack"
				a.target = foe.id
				a.until = w.s.hour + 900.0
				break
			for q in cw.town.plan.wards:
				Quarters.like(w, foe.id, q.use, 50.0)
				if not q.use in Seats.with_us(foe) and Seats.with_us(foe).size() < Seats.enough(cw.town.plan.wards.size()):
					cw.speak(q.use)
					cw._pledge(q.use)
			G.ui.close()
			await p.wait(0.8)
			var use: String = Seats.with_us(foe)[0]
			f.player.position = f.resolve(cw.folk[use].position + Vector3(9, 0, 4), 0.5)
			assert(await _go(func(): return cw.folk[use].position, 2.4, true, 30.0), "cannot reach " + use)
			assert(_press("Speak with"))
			await p.wait(0.2)
			await p.shot("war-cause")
			assert(_pick("Tonight"))
			assert(wt.fight.get("why", "") == "rise")
			print("%d of theirs, %d of ours" % [_foes() + wt.fight.rest, wt.fight.ours.size()])
			await p.wait(1.2)
			await p.shot("war-rising")
			if only == "lost":
				f.place_player(home.pos + Vector2(3, 5))
				await p.wait(1.0)
				assert(wt.fight.is_empty() and foe.owner != G.nation() and Seats.with_us(foe).size() < Seats.enough(foe.cause.of))
				print("lost, and one quarter with it")
				return
			var food: float = foe.food
			await _fight(66.0)
			assert(foe.owner == G.nation(), "it did not turn: %s" % wt.fight)
			assert(foe.food > food * 0.95 and G.hero.h.contracts.all(func(x): return x.type != "cause"))
			await p.wait(0.6)
			await p.shot("war-turned")

func _hold(most: float) -> void: # the same, for whatever the night brought
	var t := 0.0
	while t < most and not f.ringwork.job.is_empty() and not f.player.dead:
		p.bot(int(t * 10.0))
		await p.wait(0.1)
		t += 0.1
	f.player.script_input = {"none": true}
	print("  over after %.0f s, health %.0f%%" % [t, 100.0 * G.hero.hp / G.hero.st("max_hp")])
	await p.wait(0.4)

func _fight(most: float) -> void: # as the raid tests play it: no better than somebody holding the button
	var t := 0.0
	var n := 0
	while t < most and not f.wartable.fight.is_empty() and not f.player.dead:
		p.bot(n)
		n += 1
		if n % 10 == 1: print("  %.0f s: %d against us, %d with us" % [t, _foes(), f.wartable.fight.ours.filter(func(u): return is_instance_valid(u) and not u.dead).size()])
		if n == 60: await p.shot("war-fight")
		await p.wait(0.1)
		t += 0.1
	f.player.script_input = {"none": true}
	print("the fight took %.0f s; health %d of %d%s" % [t, G.hero.hp, G.hero.st("max_hp"), ", dead" if f.player.dead else ""])
