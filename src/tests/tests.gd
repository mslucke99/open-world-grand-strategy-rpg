extends Node
var mode := "sim"
var shard := 0
var shards := 1
func _ready() -> void: # --test=name or --test=name:shard/shards
	get_tree().quit.call_deferred() # quits even if the test errors out
	if ":" in mode:
		shard = int(mode.get_slice(":", 1).get_slice("/", 0))
		shards = int(mode.get_slice("/", 1))
		mode = mode.get_slice(":", 0)
	call(mode)

func sim() -> void:
	var wins := {}
	for sd in 24:
		if sd % shards != shard: continue
		var t0 := Time.get_ticks_msec()
		var w := World.create(1000 + sd, 0, 1, true)
		var caps := [0]
		var flips := {}
		var kinds := [0, 0, 0]
		var clashes := [0]
		var dawns := [0]
		var count_events := func(k, _t, d):
			if k == "field" and d.has("battle"): clashes[0] += 1
			if k == "dawn": dawns[0] += 1
			if k == "capture":
				caps[0] += 1
				kinds[w.s.setts[d.sid].type] += 1
				flips[d.sid] = 1
		w.event.connect(count_events)
		var line := ""
		for day in 160:
			w.advance(24.0)
			if day % 20 == 19: line += "%.2f " % w.share(0)
			if w.s.winner >= 0:
				line += "END d%d" % day
				break
		wins[w.s.winner] = wins.get(w.s.winner, 0) + 1
		w.event.disconnect(count_events)
		print("seed %d setts %d edges %d pois %d caps %d (village,town,city %s) distinct %d field clashes %d dawn changes %d hosts %d/%d men %s (%d ms)" % [sd, w.s.setts.size(), w.s.edges.size(), w.s.pois.size(), caps[0], kinds, flips.size(), clashes[0], dawns[0], w.s.armies.filter(func(a): return a.nation == 0 and not a.has("patrol")).reduce(func(x, a): return x + a.men / 8.0, 0.0), w.s.armies.filter(func(a): return a.nation == 1 and not a.has("patrol")).reduce(func(x, a): return x + a.men / 8.0, 0.0), line, Time.get_ticks_msec() - t0])
	print("winners ", wins)

func sway() -> void:
	# Same seed with and without one petition: does the target get attacked and taken more often?
	var hits := [0, 0]
	var taken := [0, 0]
	var odds := 0.0
	var n := 0
	for sd in 40:
		if sd % shards != shard: continue
		for on in 2:
			var w := World.create(2000 + sd, 0, 1, true)
			var opts := w.options(0).filter(func(o): return o.kind == "attack")
			if opts.size() < 5: break
			var o: Dictionary = opts[opts.size() / 2] # a middling idea the council would usually pass over
			if on == 1:
				n += 1
				odds += w.petition_odds(0, "attack", o.sid, 8.0)
				w.petition(0, "attack", o.sid, 8.0)
			var seen := false
			for h in 288:
				w.advance(1.0)
				for a in w.s.armies:
					if a.nation == 0 and a.target == o.sid and a.order == "attack": seen = true
			if seen: hits[on] += 1
			if w.s.setts[o.sid].owner == 0: taken[on] += 1
	print("petition targets: %d. attacked without/with petition: %s  taken: %s  shown odds: %.2f" % [n, hits, taken, odds / n])

func campaign() -> void:
	var w := World.create(77, 0, 1, false)
	for nation in w.s.nations: nation.think = INF
	var t: Dictionary = w.s.setts.filter(func(s): return s.type == 2 and s.owner == 1 and s.id != w.nation(1).capital)[0]
	var host: Dictionary = w.s.armies[0]
	t.garrison = 390.0
	host.men = 765.0
	host.target = t.id
	host.order = "attack"
	host.state = "march"
	host.pos = t.pos + World.camp_offset(t)
	w._arrive(host)
	assert(host.state == "siege" and host.until - w.s.hour == World.SIEGE_H[t.type])
	assert(w.prepare_siege(t.id, 0) and not w.prepare_siege(t.id, 0))
	assert(w.prepare_siege(t.id, 1) and not w.prepare_siege(t.id, 1))
	w.advance(World.SIEGE_H[t.type] - 1.0)
	assert(t.battle == -1 and t.garrison == 390.0)
	host.supply = 90.0
	w.advance(1.0)
	var b := w.battle(t.battle)
	assert(not b.is_empty() and b.pressure == 0.5 and b.garrison0 == 390.0 + World.RELIEF[t.type])
	var relief: Dictionary = w.s.armies.filter(func(a): return a.nation == 1 and a.state == "idle")[0]
	var before: float = b.def_men
	relief.order = "defend"
	relief.loc = t.id
	relief.state = "march"
	w._arrive(relief)
	assert(relief.state == "fight" and relief.id in b.defenders and b.def_men == before + relief.men)
	assert(not w.push_front(b, 0.5) and b.phase == 1 and t.owner == 1)
	assert(not w.push_front(b, 1.0) and b.phase == 2 and t.owner == 1)
	assert(not w.push_front(b, 1.0) and b.phase == 3 and t.owner == 1)
	var loaded := World.restore(bytes_to_var(var_to_bytes(w.to_save())))
	assert(loaded.objective(loaded.battle(t.battle)) == "Citadel square")
	assert(w.push_front(b, 1.0))
	w.end_battle(b, true)
	assert(t.owner == 0 and t.battle == -1 and host.rest > 72.0)
	var threatened: Dictionary = w.s.setts[w.nation(0).capital]
	var neighbor: int = w.links[threatened.id].filter(func(id): return w.s.setts[id].owner == 0)[0]
	var reinforcements: Dictionary = w.s.armies[1]
	w._idle(reinforcements, 0.0)
	reinforcements.loc = neighbor
	reinforcements.pos = w.s.setts[neighbor].pos
	relief.state = "siege"
	relief.target = threatened.id
	G.world = w
	G.hero = Hero.create("knight", "Tester", w.rng)
	var commissioned := G.relief_host(threatened)
	assert(not commissioned.is_empty())
	var influence: float = G.hero.h.influence
	G.commission_relief(threatened)
	assert(commissioned.state == "muster" and commissioned.order == "defend" and commissioned.target == threatened.id)
	assert(G.hero.h.influence == influence - G.petition_cost(threatened.id))
	G.world = null
	G.hero = null
	print("campaign ok: siege timer, preparations, reinforcement, staged capture, save/load")

func loop() -> void:
	var made := Time.get_ticks_msec()
	var w := World.create(77, 0, 1, false)
	print("create ms ", Time.get_ticks_msec() - made, " setts ", w.s.setts.size(), " cities ", w.s.setts.filter(func(t): return t.type == 2).size(), " towns ", w.s.setts.filter(func(t): return t.type == 1).size())
	var gaps: Array = w.s.setts.map(func(t): return w.nearest_sett(t.pos, func(x): return x.id != t.id).pos.distance_to(t.pos))
	gaps.sort()
	print("nearest neighbour: least %.0f median %.0f" % [gaps[0], gaps[gaps.size() / 2]])
	var c: Dictionary
	for x in w.s.counties:
		if w.county_holder(x.id) == 1: c = x
	var ab := DB.ability_of(c.theme, 3)
	print("before: doctrine listed ", w.boons(0).list.any(func(b): return b.tier == "county" and b.id == c.id))
	for sid in c.setts: w.set_owner(sid, 0)
	assert(w.boons(0).list.any(func(b): return b.tier == "county" and b.id == c.id))
	assert(w.boons(0).abilities.has(ab))
	var saved: Dictionary = bytes_to_var(var_to_bytes(w.to_save()))
	var w2 := World.restore(saved)
	assert(w2.boons(0).mods == w.boons(0).mods)
	for sid in c.setts: w.set_owner(sid, 1)
	assert(not w.boons(0).list.any(func(b): return b.tier == "county" and b.id == c.id))
	w2.advance(100)
	print("loop ok; prices own/enemy: %.2f %.2f" % [w.price_mult(w.s.nations[0].capital, 0), w.price_mult(w.s.nations[1].capital, 0)])
	var t0 := Time.get_ticks_msec()
	w.land.bake(w)
	print("bake ms ", Time.get_ticks_msec() - t0)

## A stand-in for a good player: every 30h they tip one battle their way. The war should be winnable, but not quickly.
func hero() -> void:
	for sd in 16:
		if sd % shards != shard: continue
		var w := World.create(3000 + sd, 0, sd % 4, true)
		var next := 0.0
		var day := 0.0
		while w.s.winner < 0 and day < 200.0:
			w.advance(1.0)
			day += 1.0 / 24.0
			if day * 24.0 < next: continue
			for b in w.s.battles:
				if b.atk == 0 or b.def == 0:
					if b.atk == 0: b.def_men *= 0.2
					else: b.atk_men *= 0.2
					w.end_battle(b, b.atk == 0)
					next = day * 24.0 + 30.0
					break
		print("hero seed %d diff %d: winner %d on day %d, share %.2f" % [sd, sd % 4, w.s.winner, int(day), w.share(0)])

func compile() -> void:
	var todo := ["res://src"]
	var n := 0
	while not todo.is_empty():
		var d: String = todo.pop_back()
		for s in DirAccess.get_directories_at(d): todo.append(d + "/" + s)
		for f in DirAccess.get_files_at(d):
			if f.ends_with(".gd"):
				n += 1
				if not load(d + "/" + f).can_instantiate(): print("BAD ", f)
	print("compiled ", n)

## How much does holding the right land matter at each difficulty? Damage dealt / taken, relative to an ordinary soldier.
func fit() -> void:
	for df in 4:
		var line := "%s: " % DB.DIFFS[df].name
		for held in [true, false]:
			var out := 0.0
			var ehp := 0.0
			for sd in 6:
				var w := World.create(500 + sd, 0, df, false)
				for t in w.s.setts:
					if t.theme == "fire" and t.id != w.s.nations[0].capital and t.id != w.s.nations[1].capital: w.s.setts[t.id].owner = 0 if held else 1
				for c in w.s.counties:
					if c.theme == "fire":
						for x in c.setts: w.s.setts[x].owner = 0 if held else 1
				w.s.version += 1
				var h := Hero.create("pyromancer", "x", w.rng)
				h.refresh(w)
				out += h.base_damage("fire") * h.power("fire") * w.diff().out * (1.0 - minf(w.boons(1).wards.fire * w.diff().ward, 0.6)) / 6.0
				ehp += h.st("max_hp") * (100.0 + h.st("armor")) / 100.0 / w.diff().in / 6.0
			line += "  %s fire land: %d per bolt, %d effective health" % ["with" if held else "without", out, ehp]
		print(line)

## What a tavern says must match what then happens.
func rumor() -> void:
	var n := 0
	var bad := 0
	for sd in 6:
		var w := World.create(700 + sd, 0, 1, true)
		G.world = w
		for k in 20:
			w.advance(9.0)
			for a in w.s.armies:
				if a.state == "siege":
					n += 1
					if absf(G.eta_hours(a) - (a.until - w.s.hour)) > 1.01: bad += 1
	G.world = null
	print("sieges heard of: %d, wrong hour: %d" % [n, bad])

## Can a determined player get a particular city taken? Petition every six days for 24 days, with no fighting.
func city() -> void:
	var res := [[0, 0], [0, 0]]
	var n := 0
	for sd in 24:
		if sd % shards != shard: continue
		var pick := -1
		for on in 2:
			var w := World.create(5000 + sd, 0, 1, true)
			var c: Array = w.s.setts.filter(func(t): return t.type == 2 and t.owner == 1 and w.links[t.id].any(func(q): return w.s.setts[q].owner == 0))
			if c.is_empty(): break
			pick = c[0].id
			n += on
			var hit := false
			for h in 576:
				if on == 1 and h % 144 == 0: w.petition(0, "attack", pick, 12.0)
				w.advance(1.0)
				if w.s.armies.any(func(a): return a.nation == 0 and a.target == pick and a.state in ["siege", "fight"]): hit = true
				if w.s.setts[pick].owner == 0: break
			if hit: res[on][0] += 1
			if w.s.setts[pick].owner == 0: res[on][1] += 1
	print("cities %d: besieged/taken without petitions %s, with %s" % [n, res[0], res[1]])

## A raider who takes the weakest enemy village or town every N days: how long are raids held, and does it run away?
func raids() -> void:
	for sd in 12:
		if sd % shards != shard: continue
		var line := "seed %d: " % sd
		for every in [0, 6, 2]:
			var w := World.create(1000 + sd, 0, 1, true)
			var held := []
			var mine := {}
			w.event.connect(func(k, _t, d):
				if k == "capture" and d.to == 1 and mine.has(d.sid):
					held.append(w.s.hour / 24.0 - mine[d.sid])
					mine.erase(d.sid))
			for day in 80:
				w.advance(24.0)
				if w.s.winner >= 0: break
				if every > 0 and day % every == 0:
					var pick: Array = w.s.setts.filter(func(t): return t.owner == 1 and t.type < 2 and t.battle < 0 and w.defenders(t.id, 1).is_empty())
					pick.sort_custom(func(a, b): return a.garrison < b.garrison)
					if pick.is_empty(): continue
					var b := w.raid(pick[0].id, 0, 0.2)
					b.def_men = b.def0 * 0.25
					b["hold"] = 28.0
					w.end_battle(b, true)
					mine[pick[0].id] = w.s.hour / 24.0
			held.sort()
			line += "| every %d d: share %.2f day %d, retaken %d (median %.0f d), kept %d " % [every, w.share(0), w.s.hour / 24.0, held.size(), held[held.size() / 2] if held.size() else 0.0, mine.size()]
		print(line)

func logistics() -> void:
	var original := World.create(77, 0, 1, false)
	for n in original.s.nations: n.think = INF
	for t in original.s.setts: t.shipment = INF
	assert(original.land.rivers.size() >= 4 and original.land.bridges.size() >= 4)
	assert(original.s.posts.any(func(p): return p.kind == "watch") and original.s.posts.any(func(p): return p.kind == "wood"))
	var edge: Array = original.s.edges.filter(func(e): return original.s.setts[e[0]].owner == 0 and original.s.setts[e[1]].owner == 0 and original.s.setts[e[0]].type == 0 and original.s.setts[e[0]].pos.distance_to(original.s.setts[e[1]].pos) < 380.0)[0]
	var farm: Dictionary = original.s.setts[edge[0]]
	var town: Dictionary = original.s.setts[edge[1]]
	var host: Dictionary = original.s.armies[World.ARMIES]
	host.target = town.id
	host.order = "attack"
	host.loc = town.id
	host.pos = town.pos + World.camp_offset(town)
	host.state = "siege"
	host.supply = 100.0
	host.until = INF
	town.food = 12.0
	town.garrison = 145.0
	host.men = 100.0
	farm.food = 120.0
	original.s.convoy_checks[Vector3i(town.id, 0, -1)] = original.s.hour + 200.0
	original.s.convoy_checks[Vector3i(town.id, 1, host.id)] = original.s.hour + 200.0
	var c := original.logistics._send(farm, town.id, "relief", edge)
	assert(not c.is_empty() and farm.food == 28.0)
	var b := original.start_assault(host)
	assert(not b.is_empty())
	var snapshot := var_to_bytes(original.to_save())
	var guarded := World.restore(bytes_to_var(snapshot))
	var cut := World.restore(bytes_to_var(snapshot))
	var ignored := World.restore(bytes_to_var(snapshot))
	assert(guarded.land.bridges == original.land.bridges)
	var escorted: Dictionary = guarded.logistics.convoy(c.id)
	escorted.pledged = true
	var deliveries := [0]
	guarded.event.connect(func(k, _text, data):
		if k == "delivery" and data.escorted: deliveries[0] += 1)
	assert(cut.logistics.raid(cut.logistics.convoy(c.id), 1))
	for i in 26:
		guarded.advance(0.5, escorted.pos)
		cut.advance(0.5)
		ignored.advance(0.5)
	var supplied: Dictionary = guarded.s.setts[town.id]
	var cut_off: Dictionary = cut.s.setts[town.id]
	assert(deliveries[0] == 1 and guarded.logistics.convoy(c.id).is_empty())
	assert(supplied.food > cut_off.food + 50.0 and guarded.defence(town.id) > cut.defence(town.id) * 1.3)
	assert(cut.price_mult(town.id, 0) > guarded.price_mult(town.id, 0))
	for i in 60:
		guarded.advance(1.0)
		cut.advance(1.0)
		ignored.advance(1.0)
	assert(ignored.logistics.convoy(c.id).is_empty())
	print("logistics siege outcome (escort/intercept/unattended) ", [supplied.owner, cut_off.owner, ignored.s.setts[town.id].owner])
	assert(supplied.owner == 0 and cut_off.owner == 1 and ignored.s.setts[town.id].owner == 1)
	var ordered := World.restore(bytes_to_var(snapshot))
	assert(ordered.logistics.raid(ordered.logistics.convoy(c.id), 1))
	ordered.s.setts[farm.id].food = 120.0
	G.world = ordered
	G.hero = Hero.create("knight", "Tester", ordered.rng)
	var influence: float = G.hero.h.influence
	G.commission_relief_convoy(ordered.s.setts[town.id])
	assert(ordered.s.caravans.any(func(q): return q.kind == "relief" and q.dest == town.id and q.nation == 0))
	assert(G.hero.h.influence == influence - 8.0)
	G.world = null
	G.hero = null
	var siege_train := World.restore(bytes_to_var(snapshot))
	var besieger := siege_train.army(host.id)
	var depot: Dictionary = siege_train.s.setts[farm.id]
	siege_train.set_owner(depot.id, besieger.nation)
	depot.food = 118.0
	besieger.supply = 10.0
	var train := siege_train.logistics._send(depot, town.id, "army", edge, besieger.id)
	assert(not train.is_empty())
	var raided_train := World.restore(bytes_to_var(var_to_bytes(siege_train.to_save())))
	assert(raided_train.logistics.raid(raided_train.logistics.convoy(train.id), 0))
	# Hold the two assaults at the same stage while testing the effect of the cargo.
	for i in 21: siege_train.logistics.move(1.0, Vector2.INF)
	assert(siege_train.logistics.convoy(train.id).is_empty() and besieger.supply > 75.0)
	var supplied_attack := siege_train.logistics.battle_strength(siege_train.battle(b.id), true)
	var starved_attack := raided_train.logistics.battle_strength(raided_train.battle(b.id), true)
	assert(supplied_attack > starved_attack * 2.0)
	var weather := {}
	for i in 48:
		original.s.hour = i * 18.0
		weather[original.logistics.weather()] = true
	assert(weather.size() == Logistics.WEATHER.size())
	var posts: Dictionary = original.s.posts[0]
	assert(original.logistics.claim(posts, 0) and not original.logistics.claim(posts, 0))
	assert(not original.logistics._edge_post(posts.a, posts.b, 1, false).is_empty())
	assert(not original.logistics._edge_post(posts.a, posts.b, 0, true).is_empty())
	var triplet: Array
	for s in original.s.setts:
		var legs: Array = original.links[s.id]
		for a in legs:
			for d in legs:
				if a != d and not d in original.links[a]: triplet = [a, s.id, d]
			if not triplet.is_empty(): break
		if not triplet.is_empty(): break
	for s in original.s.setts: s.owner = 1
	for sid in triplet: original.s.setts[sid].owner = 0
	assert(original.logistics.route(triplet[0], triplet[2], 0, false) == triplet)
	original.set_owner(triplet[1], 1)
	assert(original.logistics.route(triplet[0], triplet[2], 0, false).is_empty())
	var center := Vector2.ZERO
	for s in original.s.setts:
		var p: Vector2 = s.pos + Vector2(96.0, 28.0)
		if original.nearest_sett(p).pos.distance_to(p) > 96.0 and original.land.river_at(p).is_empty():
			center = p
			break
	assert(center != Vector2.ZERO)
	var attackers: Dictionary = original.s.armies[0]
	var defenders_: Dictionary = original.s.armies[World.ARMIES]
	attackers.state = "march"
	defenders_.state = "march"
	attackers.pos = center - Vector2(10, 0)
	defenders_.pos = center + Vector2(10, 0)
	original._field_clashes()
	assert(original.s.battles.any(func(fight): return fight.get("clash", false)))
	print("logistics ok: economy, road ownership, escort, interdiction, field clashes, saved waterways")

## What the roaming warbands spend their time on, and how often armies meet.
func patrols() -> void:
	var w := World.create(1003 + shard, 0, 1, true)
	var met := [0]
	w.event.connect(func(k, _t, d): if k == "field" and d.has("battle"): met[0] += 1)
	var tally := {}
	for h in 24 * 30:
		w.advance(1.0)
		for a in w.s.armies:
			if not a.has("patrol"): continue
			var k: String = a.state + (" chasing" if a.has("chase") else "") + (" thin" if a.men < 60.0 else "") + (" hungry" if a.supply < 35.0 else "") + (" abroad" if a.state == "idle" and w.s.setts[a.loc].owner != a.nation else "")
			tally[k] = tally.get(k, 0) + 1
	var near: Array = []
	for a in w.s.armies: if a.has("patrol") and a.nation == 0: near.append(roundi(w.s.armies.filter(func(e): return e.nation == 1 and e.has("patrol")).map(func(e): return e.pos.distance_to(a.pos)).min()))
	print("clashes in 30 days %d; patrol hours %s; nearest enemy patrol %s" % [met[0], tally, near])
