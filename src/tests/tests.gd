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
		w.event.connect(func(k, _t, d):
			if k == "capture":
				caps[0] += 1
				kinds[w.s.setts[d.sid].type] += 1
				flips[d.sid] = 1)
		var line := ""
		for day in 160:
			w.advance(24.0)
			if day % 20 == 19: line += "%.2f " % w.share(0)
			if w.s.winner >= 0:
				line += "END d%d" % day
				break
		wins[w.s.winner] = wins.get(w.s.winner, 0) + 1
		print("seed %d setts %d edges %d pois %d caps %d (village,town,city %s) distinct %d  %s (%d ms)" % [sd, w.s.setts.size(), w.s.edges.size(), w.s.pois.size(), caps[0], kinds, flips.size(), line, Time.get_ticks_msec() - t0])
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
			for h in 96:
				w.advance(1.0)
				for a in w.s.armies:
					if a.nation == 0 and a.target == o.sid and a.order == "attack": seen = true
			if seen: hits[on] += 1
			if w.s.setts[o.sid].owner == 0: taken[on] += 1
	print("petition targets: %d. attacked without/with petition: %s  taken: %s  shown odds: %.2f" % [n, hits, taken, odds / n])

func loop() -> void:
	var w := World.create(77, 0, 1, false)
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

## Can a determined player get a particular city taken? Petition for it every 60 hours for 12 days, with no fighting.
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
			for h in 288:
				if on == 1 and h % 60 == 0: w.petition(0, "attack", pick, 9.0)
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
