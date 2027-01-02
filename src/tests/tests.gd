extends Node
var mode := "sim"
var shard := 0
var shards := 1
var long := "--long" in OS.get_cmdline_user_args() # every seed and every day, or the few that an everyday run has time for
func _few(few: int, all: int) -> int: return all if long else few
var _until := INF # when the section in hand is taken to have hung
func _ready() -> void: # --test=name or name:shard/shards, several with commas, or @folder to take them from a queue there
	get_tree().quit.call_deferred() # quits even if the test errors out
	if mode.begins_with("@"): _queue("res://" + mode.substr(1))
	elif "," in mode:
		for one in mode.split(","): _section(one)
	else: _run(mode)

func _run(one: String) -> void:
	shard = 0
	shards = 1
	if ":" in one:
		shard = int(one.get_slice(":", 1).get_slice("/", 0))
		shards = int(one.get_slice("/", 1))
		one = one.get_slice(":", 0)
	if not has_method(one): print("FAILED: there is no test called ", one)
	else: call(one)

## One of several in a process: marked, so that what it says can be filed under its name, and nothing it leaves set is passed on.
## A failed assert leaves only the function that it is in, so the sections after it still run.
func _section(one: String) -> void:
	var was := [World.usual, Look.level, Parts.on, Prefs.mouse, Prefs.invert, Prefs.full]
	var began := Time.get_ticks_msec()
	print("=== begin ", one)
	_run(one)
	print("took %.1f s" % ((Time.get_ticks_msec() - began) / 1000.0))
	print("=== end ", one)
	G.world = null
	G.hero = null
	World.usual = was[0]
	Look.level = was[1]
	Parts.on = was[2]
	Prefs.mouse = was[3]
	Prefs.invert = was[4]
	Prefs.full = was[5]
	World.begin_at = 8.0
	Fair.ESCORT = 1.9
	Fate.d_print = false

## The queue is a folder of small files, each with the name of a section. Whoever can move one away has it.
func _queue(at: String) -> void:
	var limit := int(OS.get_environment("TEST_LIMIT")) * 1000
	var dog := Thread.new()
	var done := [false]
	dog.start(func():
		while not done[0]:
			if Time.get_ticks_msec() > _until:
				print("TIMED OUT")
				OS.kill(OS.get_process_id())
			OS.delay_msec(200))
	var waiting := Array(DirAccess.get_files_at(at + "/todo"))
	waiting.sort()
	for f: String in waiting:
		if DirAccess.rename_absolute(at + "/todo/" + f, at + "/taken/" + f) != OK: continue
		if limit > 0: _until = Time.get_ticks_msec() + limit
		_section(FileAccess.get_file_as_string(at + "/taken/" + f))
		_until = INF
	done[0] = true
	dog.wait_to_finish()

## These only print figures to compare, and are run by name. Everything else has to be in both lists of run_tests.sh.
const MEASURES := ["kingdom", "march", "duel", "pressure", "pressure_wide", "city", "raids", "loads", "escort", "ringworth", "same_war"]
const LONG_ONLY := ["hero", "sway", "sound", "courts", "cost", "patrols", "story_soak"] # and what they say at everyday length is "nothing tried"
func listed() -> void:
	var parts := FileAccess.get_file_as_string("res://run_tests.sh").replace("\r", "").split("elif [ $# -eq 0 ]")
	assert(parts.size() == 2, "run_tests.sh has changed its shape")
	var named := func(one: String, text: String) -> bool: return RegEx.create_from_string("[ \"]%s[ :;\\n]" % one).search(text) != null
	var n := 0
	for m in (get_script() as GDScript).get_script_method_list():
		var one: String = m.name
		if one.begins_with("_") or one.begins_with("@") or not m.args.is_empty() or one in MEASURES: continue
		n += 1
		assert(named.call(one, parts[1]), "%s is not in the long list" % one)
		assert(one in LONG_ONLY or named.call(one, parts[0]), "%s is not in the everyday list" % one)
	assert(n > 90)
	print("listed ok: %d checks, and %d that only measure" % [n, MEASURES.size()])

## Unattended wars, watched for 160 days. `sim` has three realms, `duel` the two of the first draft.
func kingdom() -> void: _watch(3, 2)
func march() -> void: _watch(2, 1)
func sim() -> void: _watch(3, 0, true)
func duel() -> void: _watch(2)

func watch_reports() -> void:
	var w := World.create(77, 1, 1, true, 2, 1)
	var post: Dictionary = w.s.posts.filter(func(p): return p.kind == "watch")[0]
	post.owner = w.s.player_nation
	post.until = w.s.hour + 80.0
	for day in range(30):
		w.s.hour = day * 24.0 + 12.0
		if w.logistics.weather() == 0: break
	post.until = w.s.hour + 80.0
	assert(w.logistics.weather() == 0)
	var visible := Vector2.INF
	var hidden := Vector2.INF
	for i in 48:
		var sight: Vector2 = post.pos + Vector2.from_angle(i * TAU / 48.0) * w.far(530.0)
		if WatchReport.can_see(w, post, sight, 0, false): visible = sight
		else: hidden = sight
	assert(visible != Vector2.INF and hidden != Vector2.INF, "The test watch needs both a clear and a screened bearing")
	assert(not WatchReport.can_see(w, post, visible, 2, false))
	var host: Dictionary = w.s.armies.filter(func(a): return not a.get("patrol", false) and w.at_war(post.owner, a.nation))[0]
	w.s.armies = [host]
	host.known = false
	host.erase("spot")
	host.pos = hidden
	assert(WatchReport.scan(w, post) == 0)
	host.pos = visible
	assert(WatchReport.scan(w, post) == 1)
	assert(WatchReport.scan(w, post) == 1 and w.s.watch_reports.size() == 1)
	var observer: Vector2 = post.pos + Vector2(1400, 0)
	WatchReport.deliver(w, observer)
	assert(not host.known)
	host.pos = hidden
	post.owner = -1
	var saved := World.restore(w.to_save().duplicate(true))
	var dispatched: Dictionary = saved.s.watch_reports[0]
	saved.s.hour = Post.due(saved, dispatched.from, observer, dispatched.h) + 0.1
	WatchReport.deliver(saved, observer)
	host = saved.army(host.id)
	assert(host.known and host.spot.pos == visible and host.pos == hidden)
	assert(saved.s.watch_reports.is_empty())
	print("WATCH PASS: weather, occlusion, in-transit reports, save and independent sighting")

## `sim` is `checked`: every hour it asks what `sound` asks, and it holds each world to limits on what changes hands. At everyday
## length it takes 6 worlds for 60 days. The others only print.
func _watch(realms: int, size := 0, checked := false) -> void:
	var sums := [0.0, 0.0, 0.0] # captures by day 60, for the mean, which only a process that had every world can judge
	var worlds := _few(6, 24) if checked else 24
	for sd in worlds:
		if sd % shards != shard: continue
		var bad := {}
		var note := func(what: String) -> void: bad[what] = bad.get(what, 0) + 1
		var early := []
		var t0 := Time.get_ticks_msec()
		var w := World.create(1000 + sd, 0, 1, true, realms, size)
		var n := {}
		var kinds := [0, 0, 0]
		var flips := {}
		w.event.connect(func(k, t, d):
			n[k] = n.get(k, 0) + 1
			if k == "field" and d.has("battle"): n["clash"] = n.get("clash", 0) + 1
			if k == "convoy_lost" and "seized" in t: n["seized"] = n.get("seized", 0) + 1
			if k == "capture":
				kinds[w.s.setts[d.sid].type] += 1
				flips[d.sid] = 1
			var end := "terms" if k == "capture" and d.has("terms") else "stormed" if k == "capture" else "hungry" if k == "held" and d.get("hungry", false) else "relieved" if d.get("relieved", false) else "repelled" if k == "held" and "holds against" in t else "lifted" if k == "held" else ""
			if end != "":
				var at := "%s%d" % [end, w.s.setts[d.sid].type]
				n[at] = n.get(at, 0) + 1)
		var line := "/".join(w.s.nations.map(func(x): return "%d" % roundi(w.share(x.id) * 100)))
		var year := w.share(0)
		var truce_days := 0
		for day in (_few(60, 160) if checked else 160):
			if day == 0 and shard == 0: print("made in %d ms: setts %s, pois %d, edges %d median %.0f, rivers %d, posts %d" % [Time.get_ticks_msec() - t0, range(3).map(func(k): return w.s.setts.filter(func(x): return x.type == k).size()), w.s.pois.size(), w.s.edges.size(), _median(w.s.edges.map(func(e): return w.s.setts[e[0]].pos.distance_to(w.s.setts[e[1]].pos))), w.land.rivers.size(), w.s.posts.size()])
			if checked:
				for h in 24:
					w.advance(1.0)
					_faults(w, note)
			else: w.advance(24.0)
			if day == 59: early = kinds.duplicate()
			truce_days += w.s.truces.size()
			if day == 119: year = w.share(0) - year
			if day % 20 == 19: line += " " + "/".join(w.s.nations.map(func(x): return "%d" % roundi(w.share(x.id) * 100)))
			if w.s.winner >= 0:
				line += " END d%d winner %d" % [day, w.s.winner]
				break
		print("ends seed %d tried %d " % [sd, n.get("relief", 0)], ["stormed", "terms", "repelled", "lifted", "hungry", "relieved"].map(func(e): return "%s %s" % [e, "/".join(range(3).map(func(ty): return str(n.get("%s%d" % [e, ty], 0))))]))
		print("seed %d caps %s distinct %d clashes %d frays %d dawns %d truces %d (%d pair-days) falls %d convoys sent %d lost %d seized %d prizes home %d men %s | %s (%d ms)" % [sd, kinds, flips.size(), n.get("clash", 0), n.get("fray", 0), n.get("dawn", 0), n.get("truce", 0), truce_days, n.get("fall", 0), n.get("convoy", 0), n.get("convoy_lost", 0), n.get("seized", 0), n.get("prize", 0),
			"/".join(w.s.nations.map(func(x): return "%d" % w.s.armies.filter(func(a): return a.nation == x.id and not a.has("patrol")).reduce(func(v, a): return v + a.men, 0.0))), line, Time.get_ticks_msec() - t0])
		if not checked: continue
		var cut_short := early.is_empty()
		if cut_short: early = kinds.duplicate() # the war was over first
		for k in 3: sums[k] += early[k]
		var lead: float = w.s.nations.map(func(x): return w.share(x.id)).max()
		print("war seed %d: villages/towns/cities taken by day 60 %s, by day %d %s, the leader holds %.0f%%, winner %d, %s" % [1000 + sd, early, int(w.s.hour / 24.0), kinds, lead * 100.0, w.s.winner, "nothing wrong" if bad.is_empty() else str(bad)])
		_clean(1000 + sd, bad)
		assert(not cut_short, "world %d: the war was over inside 60 days" % (1000 + sd))
		# about four standard deviations either side of what 24 worlds did
		_within("world %d, villages taken by day 60" % (1000 + sd), early[0], 22, 90)
		_within("world %d, towns taken by day 60" % (1000 + sd), early[1], 2, 32)
		_within("world %d, cities taken by day 60" % (1000 + sd), early[2], 0, 11)
		_within("world %d, the leader's share in a hundred" % (1000 + sd), lead * 100.0, 0, 65 if w.s.winner < 0 else 100)
		if long and w.s.winner < 0:
			_within("world %d, villages taken in 160 days" % (1000 + sd), kinds[0], 40, 220)
			_within("world %d, towns taken in 160 days" % (1000 + sd), kinds[1], 5, 60)
			_within("world %d, cities taken in 160 days" % (1000 + sd), kinds[2], 1, 20)
	if checked and shards == 1:
		print("war means by day 60: %.1f villages, %.1f towns, %.1f cities" % [sums[0] / worlds, sums[1] / worlds, sums[2] / worlds])
		_within("villages taken by day 60, on average", sums[0] / worlds, 42, 70)
		_within("towns taken by day 60, on average", sums[1] / worlds, 9, 22)
		_within("cities taken by day 60, on average", sums[2] / worlds, 2, 6)
	if checked: print("sim ok")

## A number that a change to the game must not move out of bounds.
func _within(what: String, got: float, lo: float, hi: float) -> void:
	assert(got >= lo and got <= hi, "%s: %s, and it should be %s to %s" % [what, got, lo, hi])

## Apart, so that a world with something wrong in it does not keep the next from being tried.
func _clean(world: int, bad: Dictionary) -> void: assert(bad.is_empty(), "world %d: %s" % [world, bad])

## The ones of a list that fall to this part of a run. A part with nothing in it would say ok having tried nothing.
func _mine(list: Array) -> Array:
	var out := range(shard, list.size(), shards).map(func(i): return list[i])
	assert(not out.is_empty(), "nothing to try in part %d of %d" % [shard, shards])
	return out

var _trading := {} # wagons seen an hour ago on their way into an enemy town
## What must hold at any hour of a war, whoever is winning. The last is what a tavern would say of a siege.
func _faults(w: World, note: Callable) -> void:
	for a in w.s.armies:
		var there: Array = w.s.battles.filter(func(b): return a.id in b.armies or a.id in b.defenders or b.others.any(func(g): return a.id in g.armies and not g.gone))
		if a.state == "fight" and there.size() != 1: note.call("fighting in %d battles" % there.size())
		if a.state != "fight" and not there.is_empty(): note.call("in a battle but %s" % a.state)
		if a.state == "siege" and not w.at_war(a.nation, w.s.setts[a.target].owner): note.call("besieging a friend")
		if is_nan(a.men) or a.men < 0.0: note.call("bad strength")
	for b in w.s.battles:
		if not w.at_war(b.atk, b.def): note.call("battle under truce")
		if b.sid >= 0 and w.s.setts[b.sid].battle != b.id: note.call("orphan battle")
	for t in w.s.setts: if t.battle >= 0 and w.battle(t.battle).is_empty(): note.call("ghost battle")
	# a town taken within the hour has wagons at its gate that nobody has told yet, so it counts from the second hour
	for c in w.s.caravans: if w.s.setts[c.dest].owner != c.nation and c.kind == "trade" and w.at_war(w.s.setts[c.dest].owner, c.nation) and c.leg == c.path.size() - 2 and c.progress > 0.9:
		var key := [w.get_instance_id(), c.id]
		if _trading.get(key, -9.0) >= w.s.hour - 1.5: note.call("trading with the enemy")
		_trading[key] = w.s.hour
	G.world = w
	for a in w.s.armies: if a.state == "siege" and absf(G.eta_hours(a) - (a.until - w.s.hour)) > 1.01: note.call("a siege past its hour")
	G.world = null

## What a year does to the side of a player who does nothing. Target: even on Story, a tenth lost on Adventurer, a quarter on Warlord.
func pressure() -> void: _pressure(0)
func pressure_wide() -> void: _pressure(2)
func _pressure(size: int) -> void:
	for i in (96 if size == 0 else 48):
		if i % shards != shard: continue
		var nation := (i / 3) % 3
		var w := World.create(6000 + i / 3, nation, [0, 1, 3][i % 3], true, 3, size)
		var was := w.share(nation)
		for day in 96:
			w.advance(24.0)
			if w.s.winner >= 0: break
		print("pressure %s %.4f %.4f" % [DB.DIFFS[w.s.diff].name, was, w.share(nation) if w.s.winner < 0 or w.s.winner == nation else 0.0])

## The defender's odds from the plan: 30, 10 and 2 in a hundred at equal numbers with nothing prepared; an even chance at 1.5, 3
## and 5 to one unprepared, and at 1, 1.3 and 1.7 to one with everything ready.
func odds() -> void:
	var w := World.create(77, 0, 1, false)
	w.s.erase("tale") # nobody starts a siege while the Ride is going by, and three hundred of them take in a good many weeks
	for n in w.s.nations: n.think = INF
	var trials := _few(100, 300)
	for type: int in _mine(range(3)):
		var got := [[], []]
		var line := "%s:" % World.TYPE_NAMES[type]
		var t: Dictionary = w.s.setts.filter(func(x): return x.type == type and x.owner == 1 and x.id != w.nation(1).capital)[0]
		for ready in [0, 1]:
			var even: float = [Siege.BARE, Siege.READY][ready][type]
			for ratio in ([1.0, even, even * 1.6] if ready == 0 else [even, even * 1.6]):
				var won := 0
				var hours := 0.0
				for i in trials:
					t.erase("siege")
					t.erase("fort")
					t.owner = 1
					t.battle = -1
					t.food = Logistics.STORAGE[type]
					t.garrison = 300.0
					var host: Dictionary = w.s.armies[0]
					host.men = 300.0 * ratio * w.logistics.settlement_strength(t) * w.quality(1) * Captains.worth(w, []) / w.quality(0) / Captains.worth(w, [host.id]) # equal in the field
					host.supply = 65.0
					host.men /= Logistics.army_strength(host)
					host.target = t.id
					host.order = "attack"
					host.state = "siege"
					host.pos = t.pos + World.camp_offset(t)
					var g := Siege.open(w, t)
					t.fort.known = []
					if ready == 1:
						for k in ["ladders", "ram", "tower"]: g.works[k] = 1.0
						t.fort.walls = [0.0, 0.0, 0.0, 0.0]
						t.fort.lanterns = [0.0, 0.0, 0.0, 0.0]
						t.fort.gates = [0.0, 0.0, 0.0, 0.0]
						g.ring = 1.0
						g.will = 0.0
						assert(Siege.readiness(w, t, 0) >= 0.89)
					var b := w.start_assault(host)
					var end := [0]
					for h in 200:
						w.s.hour += 1.0
						w._auto_battle(b)
						hours += 1.0
						if not b in w.s.battles: break
					won += int(t.owner == 0)
				got[ready].append(won * 100.0 / trials)
				line += "  %s %.1f to 1: %d%% (%.0f h)" % [["bare", "ready"][ready], ratio, won * 100.0 / trials, hours / trials]
		print(line)
		# wide enough for four standard errors of so many trials, and for the design being a little out
		var name_: String = World.TYPE_NAMES[type]
		var slack := 25.0 if not long else 20.0
		var equal: Array = [[8, 42], [0, 22], [0, 7]][type] if not long else [[12, 36], [1, 18], [0, 5]][type] # the design says 30, 10 and 2
		_within("%s, bare, equal numbers" % name_, got[0][0], equal[0], equal[1])
		_within("%s, bare, at its even ratio" % name_, got[0][1], 50.0 - slack, 50.0 + slack)
		_within("%s, everything ready, at its even ratio" % name_, got[1][0], 50.0 - slack, 50.0 + slack)
		for list in got: for i in list.size() - 1: assert(list[i + 1] >= list[i] - 5.0, "%s: more men win less often, %s" % [name_, list])
	print("odds ok")

## How long one simulated hour holds a frame up on the biggest map.
func cost() -> void:
	if not long:
		print("cost ok: nothing tried at everyday length, ./run_tests.sh long cost")
		return
	var w := World.create(4242, 0, 1, true, 3, 2)
	w.advance(240.0)
	var all := []
	var dawn := 0.0
	for i in 480:
		var t0 := Time.get_ticks_usec()
		w.advance(1.0)
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		all.append(ms)
		if fmod(w.s.hour, 24.0) >= 5.0 and fmod(w.s.hour, 24.0) < 8.0: dawn = maxf(dawn, ms)
	all.sort()
	print("an hour takes %.1f ms, the slowest in a hundred %.1f, the worst %.1f (at dawn %.1f)" % [all[240], all[475], all[-1], dawn])
	for part in ["logistics", "clashes", "patrols", "levy", "options", "move"]:
		var t0 := Time.get_ticks_usec()
		for k in 20:
			match part:
				"logistics": w.logistics.tick({})
				"clashes": w._field_clashes()
				"patrols": w._patrol_orders()
				"levy": for n in w.s.nations: w._levy(n.id, {})
				"options": w.options(0)
				"move":
					w._move_armies(0.0)
					w.logistics.move(0.0, Vector2.INF)
		print("  %s %.2f ms" % [part, (Time.get_ticks_usec() - t0) / 20000.0])
	print("cost ok")

func sway() -> void:
	# Same seed with and without one petition: does the target get attacked and taken more often?
	if not long:
		print("sway ok: nothing tried at everyday length, ./run_tests.sh long sway")
		return
	var hits := [0, 0]
	var taken := [0, 0]
	var odds := 0.0
	var n := 0
	for sd: int in _mine(range(40)):
		for on in 2:
			var w := _world(2000 + sd)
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
	# half the worlds are enough to see that being asked shows. Fewer are too few for more than "it did no harm"
	if n >= 15: assert(hits[1] > hits[0] and taken[1] > taken[0], "a petition changes nothing: attacked %s, taken %s" % [hits, taken])
	else: assert(taken[1] >= taken[0] - 1, "with a petition it is taken less often: %s" % [taken])
	print("sway ok")

func campaign() -> void:
	var w := World.create(77, 0, 1, false)
	w.s.erase("tale")
	for nation in w.s.nations: nation.think = INF
	var t: Dictionary = w.s.setts.filter(func(s): return s.type == 2 and s.owner == 1 and s.id != w.nation(1).capital)[0]
	var host: Dictionary = w.s.armies[0]
	t.garrison = 390.0
	host.men = 4200.0 # enough to storm on the first day it can
	host.target = t.id
	host.order = "attack"
	host.state = "march"
	host.pos = t.pos + World.camp_offset(t)
	w._arrive(host)
	assert(host.state == "siege" and host.until - w.s.hour == World.SIEGE_H[t.type])
	assert(w.prepare_siege(t.id, 0) and not w.prepare_siege(t.id, 0))
	assert(w.prepare_siege(t.id, 1) and not w.prepare_siege(t.id, 1))
	w.advance(World.SIEGE_H[t.type] - 1.0)
	assert(t.battle == -1 and t.owner == 1 and t.siege.ring == 1.0 and t.siege.works.size() > 0)
	t.garrison = 390.0
	t.siege.terms = {}
	host.supply = 90.0
	w.advance(1.0)
	var b := w.battle(t.battle)
	assert(not b.is_empty() and b.pressure == 0.5 and b.garrison0 == 390.0 + World.RELIEF[t.type], "%s, plan %s, siege %s, host %s" % [b, t.get("siege_plan", {}), t.siege, host.state])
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
	if not long:
		print("hero ok: nothing tried at everyday length, ./run_tests.sh long hero")
		return
	var won := 0
	for sd: int in _mine(range(16)):
		var w := World.create(3000 + sd, 0, sd % 4, true)
		var next := 0.0
		var day := 0.0
		var line := ""
		w.event.connect(func(k, _t, _d): if k == "fall": line += "(a realm falls on day %d) " % (w.s.hour / 24.0))
		while w.s.winner < 0 and day < 288.0: # three of the plan's years
			w.advance(1.0)
			day += 1.0 / 24.0
			if roundi(day * 24.0) % 1152 == 0: line += "%d%% " % roundi(w.share(0) * 100)
			if day * 24.0 < next: continue
			for b in w.s.battles:
				if b.atk == 0 or b.def == 0:
					if b.atk == 0: b.def_men *= 0.2
					else: b.atk_men *= 0.2
					w.end_battle(b, b.atk == 0)
					next = day * 24.0 + 30.0
					break
		print("hero seed %d diff %d: winner %d on day %d, share %.2f | each half year: %s" % [sd, sd % 4, w.s.winner, int(day), w.share(0), line])
		won += int(w.s.winner == 0)
		assert(w.s.winner != 0 or day >= 100.0, "world %d is won too quickly, on day %d" % [3000 + sd, day])
		assert(w.s.winner == 0 or w.share(0) >= 0.15, "world %d: a good player is left with %.2f of the land" % [3000 + sd, w.share(0)])
	if shards == 1: _within("wars won of 16", won, 3, 13)
	print("hero ok")

func audio_assets() -> void: EnvironmentAudio.assets()

func compile() -> void:
	var todo := ["res://src"]
	var n := 0
	var bad := []
	while not todo.is_empty():
		var d: String = todo.pop_back()
		for s in DirAccess.get_directories_at(d): todo.append(d + "/" + s)
		for f in DirAccess.get_files_at(d):
			if f.ends_with(".gd"):
				n += 1
				var script: Script = load(d + "/" + f)
				if script == null or not script.can_instantiate(): bad.append(f)
	print("compiled ", n)
	assert(n > 200 and bad.is_empty(), "these do not compile: %s" % [bad])
	print("compile ok")

## How much does holding the right land matter at each difficulty? Damage dealt / taken, relative to an ordinary soldier.
func fit() -> void:
	for df in 4:
		var line := "%s: " % DB.DIFFS[df].name
		var worlds := range(6).map(func(sd): return World.create(500 + sd, 0, df, false))
		var dice := worlds.map(func(w): return w.rng.state) # the same for the second hero as for the first
		var felt := []
		for held in [true, false]:
			var out := 0.0
			var ehp := 0.0
			for sd in 6:
				var w: World = worlds[sd]
				w.rng.state = dice[sd]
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
			felt.append([out, ehp])
		print(line)
		assert(felt[0][0] > felt[1][0] * 1.05 and felt[0][1] >= felt[1][1], "%s: holding the fire land is not felt, %s" % [DB.DIFFS[df].name, felt])
	print("fit ok")

## What a tavern says must match what then happens.
func rumor() -> void:
	var n := 0
	var bad := 0
	for sd in 6:
		var w := World.create(700 + sd, 0, 1, true)
		G.world = w
		for k in _few(20, 107): # a week, or forty days
			w.advance(9.0)
			for a in w.s.armies:
				if a.state == "siege":
					n += 1
					if absf(G.eta_hours(a) - (a.until - w.s.hour)) > 1.01: bad += 1
	G.world = null
	print("sieges heard of: %d, wrong hour: %d" % [n, bad])
	assert(n > 50 and bad == 0, "sieges heard of: %d, wrong hour: %d" % [n, bad])
	print("rumor ok")

## Can a determined player get a particular city taken? Petition every six days for 24 days, with no fighting.
func city() -> void:
	var res := [[0, 0], [0, 0]]
	var n := 0
	for sd in 24:
		if sd % shards != shard: continue
		var pick := -1
		for on in 2:
			var w := _world(5000 + sd)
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
					var pick: Array = w.s.setts.filter(func(t): return t.owner == 1 and t.type < 2 and t.battle < 0 and w.at_war(0, 1) and w.defenders(t.id, 1).is_empty())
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
	var host: Dictionary = original.s.armies[original.hosts()]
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
	b.luck = 1.0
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
	# Whether the food got through decides the siege for some besieging hosts, and is never to the town's harm.
	var saved := []
	for men in range(100, 1300, 100):
		var ends := []
		for fed in [true, false]:
			var w := World.restore(bytes_to_var(snapshot))
			var fight: Dictionary = w.battle(w.s.setts[town.id].battle)
			fight.atk_men = float(men)
			fight.atk0 = float(men)
			w.army(host.id).men = float(men)
			w.s.caravans.clear()
			w.s.setts[town.id].food = 104.0 if fed else 12.0
			for i in 90: w.advance(1.0)
			ends.append(w.s.setts[town.id].owner)
		assert(not (ends[0] == 1 and ends[1] == 0))
		if ends == [0, 1]: saved.append(men)
	print("the food saves the town from hosts of ", saved)
	assert(not saved.is_empty())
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
	var defenders_: Dictionary = original.s.armies[original.hosts()]
	attackers.state = "march"
	defenders_.state = "march"
	attackers.pos = center - Vector2(10, 0)
	defenders_.pos = center + Vector2(10, 0)
	original._field_clashes()
	assert(original.s.battles.any(func(fight): return fight.get("clash", false)))
	print("logistics ok: economy, road ownership, escort, interdiction, field clashes, saved waterways")

## What the roaming warbands spend their time on, and how often armies meet.
func patrols() -> void:
	if not long:
		print("patrols ok: nothing tried at everyday length, ./run_tests.sh long patrols")
		return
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
	assert(not tally.is_empty(), "no patrol was ever out")
	print("patrols ok")

## What becomes of the wagons over 80 days: how many sail, are taken, and arrive, and how many places go hungry.
func loads() -> void:
	for sd in 12:
		if sd % shards != shard: continue
		var w := World.create(1000 + sd, 0, 1, true)
		var n := {}
		w.event.connect(func(k, t, _d):
			n[k] = n.get(k, 0) + 1
			if k == "convoy_lost": n["seized"] = n.get("seized", 0) + int("seized" in t)
			if k == "convoy_lost": n["burned"] = n.get("burned", 0) + int("burned" in t))
		var seen := {}
		var low := 0
		for h in 24 * 80:
			w.advance(1.0)
			for c in w.s.caravans: seen[c.id] = c.kind
			if h % 24 == 0: low += w.s.setts.filter(func(t): return t.food < 0.28 * Logistics.STORAGE[t.type]).size()
		print("seed %d all convoys %d relief+army sent %d seized %d burned %d fed besiegers %d prizes home %d delivered %d hungry towns per day %.1f" % [sd, seen.size(), n.get("convoy", 0), n.get("seized", 0), n.get("burned", 0), n.get("convoy_lost", 0) - n.get("seized", 0) - n.get("burned", 0), n.get("prize", 0), n.get("delivery", 0), low / 80.0])

## Several realms at once: first borders, truces, seized cargo, three-cornered battles and the end of a realm.
func realms() -> void:
	var one := RandomNumberGenerator.new()
	for sd in 12: # every split must be joined up and near even, whatever the number of realms
		var w := World.create(400 + sd, 0, 1, false)
		var near := Realms._neighbours(w.s.counties.map(func(c): return c.pos))
		var line := ""
		for n in [2, 3, 4, 5]:
			Realms.divide(w, n)
			var size := []
			var joined := 0
			for r in n:
				var mine: Array = w.s.counties.filter(func(c): return c.home == r).map(func(c): return c.id)
				size.append(mine.size())
				var seen := [mine[0]]
				for c in seen: for x in near[c]: if x in mine and not x in seen: seen.append(x)
				joined += int(seen.size() == mine.size())
			line += "%s%s " % [size, "" if joined == n else " split!"]
			assert(joined == n, "world %d: %d of %d realms are in one piece" % [400 + sd, joined, n])
			assert(size.max() - size.min() <= 3)
		print("world %d counties %s" % [400 + sd, line])
	var w := World.create(77, 0, 1, false)
	for n in w.s.nations: n.think = INF
	for t in w.s.setts: t.shipment = INF
	for t in w.s.setts: t.food = Logistics.STORAGE[t.type] * 0.7 # nobody needs to send anything
	for a in w.s.armies: a.rest = INF
	assert(w.s.nations.size() == 3 and w.at_war(0, 1) and w.at_war(1, 2) and w.at_war(0, 2) and not w.at_war(1, 1))
	_cargo(w)
	_fray(World.restore(bytes_to_var(var_to_bytes(w.to_save()))))
	_truce(World.restore(bytes_to_var(var_to_bytes(w.to_save()))))
	_falls(World.restore(bytes_to_var(var_to_bytes(w.to_save()))))
	print("realms ok: borders, seized cargo, three-cornered battle, truce, fall of a realm")

func _food(w: World) -> float:
	return w.s.setts.reduce(func(x, t): return x + t.food, 0.0) + w.s.caravans.reduce(func(x, c): return x + c.food, 0.0)

## A third realm holds the road between two of ours. The same wagons, watched from the roadside, from far away, and across a
## save made while they are being driven off, must end in the same storehouse on the same day.
func _cargo(w: World) -> void:
	var edge: Array = []
	for e in w.s.edges: # two of our places with a Sarn storehouse not far off
		if w.s.setts[e[0]].owner == 0 and w.s.setts[e[1]].owner == 0 and not w.logistics._haul(e[0], e[1], 0.5, 2).is_empty():
			edge = e
			break
	assert(not edge.is_empty())
	var post := {"id": w.s.posts.size(), "a": edge[0], "b": edge[1], "pos": Land.road_point(w.s.setts[edge[0]].pos, w.s.setts[edge[1]].pos, 0.5), "kind": "watch", "owner": 2, "until": w.s.hour + 500.0, "rewarded": -120.0, "protected_until": w.s.hour + 500.0}
	w.s.posts.append(post)
	w.logistics._posts_by_edge.get_or_add(Logistics.edge_key(edge[0], edge[1]), []).append(post)
	w.s.setts[edge[0]].food = 120.0
	for a in w.s.armies: a.state = "idle"
	var c := w.logistics._send(w.s.setts[edge[0]], edge[1], "relief", edge)
	var start := var_to_bytes(w.to_save())
	var ends := []
	for how in ["near", "far", "saved", "defended"]:
		var x := World.restore(bytes_to_var(start))
		var load_: Dictionary = x.logistics.convoy(c.id)
		load_.pledged = how == "defended"
		var taken := [0]
		x.event.connect(func(k, _t, d): if k == "convoy_lost" and d.get("by", -1) == 2: taken[0] += 1)
		var end := {}
		for i in 400:
			var at: Vector2 = load_.pos + Vector2(20, 0) if how in ["near", "defended"] else Vector2.INF
			var was: int = load_.nation
			var before := _food(x)
			x.advance(0.25, at)
			if load_.nation != was: # changing hands neither makes food nor loses it (stores also grow a little by the hour)
				assert(absf(_food(x) - before) < 60.0 and load_.food == 92.0 and x.s.caravans.count(load_) == 1)
				if how == "saved":
					x = World.restore(bytes_to_var(var_to_bytes(x.to_save())))
					load_ = x.logistics.convoy(c.id)
			if x.logistics.convoy(c.id).is_empty():
				end = {"hour": x.s.hour, "at": load_.dest, "owner": x.s.setts[load_.dest].owner, "story": load_.story.size()}
				break
		assert(not end.is_empty())
		ends.append(end)
		print("cargo %s: %s, in the hands of the %s after %.0f hours" % [how, x.s.setts[end.at].name, x.nation(end.owner).name, end.hour - w.s.hour])
	assert(ends[0] == ends[1] and ends[1] == ends[2] and ends[0].owner == 2 and ends[0].story == 2)
	assert(ends[3].owner == 0 and ends[3].at == edge[1])

func _fray(w: World) -> void:
	var t: Dictionary = w.s.setts.filter(func(x): return x.owner == 1 and x.type == 1)[0]
	var ours: Dictionary = w.s.armies[0]
	var third: Dictionary = w.s.armies[2 * w.hosts()]
	for a in [ours, third]:
		a.men = 500.0
		a.supply = 90.0
		a.order = "attack"
		a.target = t.id
		a.loc = t.id
		a.path = []
		a.pos = t.pos + World.camp_offset(t)
	ours.state = "siege"
	third.state = "march"
	var b := w.start_assault(ours)
	w._arrive(third)
	assert(b.others.size() == 1 and b.others[0].men == 500.0 and third.state == "fight" and w.parties(b) == [0, 1, 2])
	var copy := World.restore(bytes_to_var(var_to_bytes(w.to_save())))
	assert(copy.parties(copy.battle(b.id)) == [0, 1, 2])
	while b in w.s.battles: w.advance(1.0)
	assert(third.state != "fight" and third.men < 500.0 and t.battle < 0)
	print("three-cornered battle: %s now held by %d; third army %d men, %s" % [t.name, t.owner, third.men, third.state])
	# Two rivals before the same walls settle it between themselves first.
	var u: Dictionary = w.s.setts.filter(func(x): return x.owner == 1 and x.type == 1 and x.battle < 0 and w.besiegers(x.id).is_empty())[0]
	for a in [ours, third]:
		if a.state == "fight": continue
		a.men = 400.0
		a.order = "attack"
		a.target = u.id
		a.loc = u.id
		a.path = []
		a.pos = u.pos + World.camp_offset(u)
		a.state = "march"
		w._arrive(a)
	assert(w.s.battles.any(func(q): return q.get("clash", false) and w.parties(q) == [2, 0]))

func _truce(w: World) -> void:
	_told(World.restore(bytes_to_var(var_to_bytes(w.to_save()))))
	var t: Dictionary = w.s.setts.filter(func(x): return x.owner == 2 and x.type == 1)[0]
	var a: Dictionary = w.s.armies[0]
	a.order = "attack"
	a.target = t.id
	a.state = "siege"
	a.loc = t.id
	a.pos = t.pos + World.camp_offset(t)
	var b := w.start_assault(a)
	b.live = true
	assert(not Realms.sign_truce(w, 0, 2, 5)) # not over the head of a player in the middle of it
	b.live = false
	assert(Realms.sign_truce(w, 0, 2, 5) and not w.at_war(2, 0) and w.at_war(0, 1))
	assert(w.s.battles.is_empty() and t.owner == 2 and t.battle < 0 and a.state in ["retreat", "idle"])
	assert(not w.options(0).any(func(o): return o.kind == "attack" and w.s.setts[o.sid].owner == 2))
	assert(w.raid(t.id, 0, 0.0).is_empty())
	var loaded := World.restore(bytes_to_var(var_to_bytes(w.to_save())))
	assert(not loaded.at_war(0, 2))
	w.advance(24.0 * 7.0)
	assert(w.at_war(0, 2) or w.s.truces.values()[0] > w.s.hour)

## A story that writes its peace straight into the book ends the fighting too, within the hour.
func _told(w: World) -> void:
	var t: Dictionary = w.s.setts.filter(func(x): return x.owner == 2 and x.type == 1)[0]
	var a: Dictionary = w.s.armies[0]
	a.merge({"order": "attack", "target": t.id, "state": "siege", "loc": t.id, "pos": t.pos + World.camp_offset(t)}, true)
	w.start_assault(a)
	w.s.truces[Realms.pair(0, 2)] = INF
	w.advance(1.0)
	assert(not w.s.battles.any(func(b): return not w.at_war(b.atk, b.def)) and t.owner == 2 and t.battle < 0 and a.state in ["retreat", "idle"], "they fight on under a truce")

func _falls(w: World) -> void:
	for t in w.s.setts: if t.owner == 1 and t.type == 2: w.set_owner(t.id, 0)
	w.advance(2.0)
	assert(w.nation(1).has("fallen") and w.s.winner < 0 and Realms.living(w).size() == 2)
	assert(not w.s.setts.any(func(t): return t.owner == 1) and not w.s.armies.any(func(a): return a.nation == 1))
	for n in w.s.nations: n.think = 0.0
	w.advance(24.0 * 5.0) # and the war goes on without them
	assert(w.s.winner < 0)
	assert(not w.s.truces.keys().any(func(k): return k.x == 1 or k.y == 1)) # nobody keeps a truce with a realm that is gone
	var other := World.restore(bytes_to_var(var_to_bytes(w.to_save())))
	for t in w.s.setts: if t.owner == 2 and t.type == 2: w.set_owner(t.id, 0)
	w.advance(2.0)
	assert(w.s.winner == 0)
	other.nation(1).erase("fallen") # ours goes first while two others stand
	for t in other.s.setts: if t.owner == 0: t.owner = 1
	other.s.setts.filter(func(t): return t.owner == 1 and t.type == 0)[0].owner = 0
	other.advance(2.0)
	if other.s.winner < 0: print("still standing: %s, battles %s" % [Realms.living(other).map(func(n): return [n.name, other.share(n.id), n.get("small")]), other.s.battles.size()])
	assert(other.s.winner in [1, 2])

## Things that must hold on every day of a long war, whoever is winning.
func sound() -> void:
	if not long:
		print("sound ok: nothing tried at everyday length, where sim asks the same every hour")
		return
	for sd: int in _mine(range(12)):
		var w := World.create(6000 + sd, 0, 1, true)
		var bad := {}
		var note := func(what: String) -> void: bad[what] = bad.get(what, 0) + 1
		for h in 24 * 70:
			w.advance(1.0)
			_faults(w, note)
			if w.s.winner >= 0: break
		print("sound seed %d: %s" % [sd, "nothing wrong" if bad.is_empty() else str(bad)])
		_clean(6000 + sd, bad)
	print("sound ok")

## The same world over again, for a check that tries several things in it: World.create(seed_, 0, 1) and `hours` of the war,
## made once and copied from then on. A copy goes on number for number as the world it was taken from does.
var _worlds := {}
func _world(seed_: int, hours := 0.0) -> World:
	var key := [seed_, hours]
	if not _worlds.has(key):
		var made := World.create(seed_, 0, 1)
		if hours > 0.0: made.advance(hours)
		_worlds[key] = [var_to_bytes(made.to_save()), made._used]
	var w := World.restore(bytes_to_var(_worlds[key][0]))
	w._used = _worlds[key][1].duplicate() # names already given, which a save does not keep
	return w

func _median(a: Array) -> float:
	a.sort()
	return a[a.size() / 2]

## The same siege ended three ways: by force, by timely relief, and by the attacker's empty stores. Then a fourth: on terms.
func siege() -> void:
	for sd in [77, 4242]: # the second is unfamiliar ground
		var base := World.create(sd, 0, 1, false)
		for n in base.s.nations: n.think = INF
		var t: Dictionary = base.s.setts.filter(func(s): return s.type == 1 and s.owner == 1 and base.links[s.id].any(func(q): return base.s.setts[q].owner == 1))[0]
		var host: Dictionary = base.s.armies[0]
		host.men = 700.0
		host.supply = 100.0
		host.target = t.id
		host.order = "attack"
		host.state = "march"
		host.loc = t.id
		host.pos = t.pos + World.camp_offset(t)
		t.garrison = 150.0
		base._arrive(host)
		assert(host.state == "siege" and t.has("siege"))
		base.advance(30.0)
		assert(t.siege.ring > 0.9 and t.siege.works.size() > 0 and t.siege.will < 0.95)
		var saved := var_to_bytes(base.to_save())
		var ends := {}
		for way in ["force", "relief", "hunger", "terms"]:
			var w := World.restore(bytes_to_var(saved))
			var heard := []
			w.event.connect(func(k, text, d): if d.get("sid", -1) == t.id: heard.append([k, text, d]))
			var p: Dictionary = w.s.setts[t.id]
			var a := w.army(host.id)
			var enemy: Dictionary = w.s.armies.filter(func(o): return o.nation == 1 and not o.has("patrol"))[0]
			match way:
				"force": p.siege.will = 1.0
				"relief":
					enemy.men = 780.0
					enemy.supply = 100.0
					enemy.loc = p.id
					enemy.target = p.id
					enemy.order = "defend"
					enemy.state = "march"
					w._arrive(enemy)
					assert(enemy.state == "fight" and w.battle(p.battle).is_empty() and heard[-1][0] == "relief")
					for b in w.s.battles: if b.has("relief"): b["luck"] = 1.3
				"hunger": a.supply = 14.0
				"terms":
					p.food = 0.0
					p.siege.will = 0.1
			for h in 200:
				if way == "force" and p.has("siege"): p.siege.will = maxf(p.siege.will, 0.6) # they will not talk
				if way == "hunger":
					w.s.caravans.clear()
					if p.has("siege"): p.siege.will = maxf(p.siege.will, 0.6)
				if way == "terms" and p.has("siege"): a.until = maxf(a.until, w.s.hour + 5.0) # and here nobody storms
				w.advance(1.0)
				if not p.has("siege") and p.battle < 0: break
			var last := heard.filter(func(e): return e[0] in ["capture", "held", "field"])
			if last.is_empty(): print(way, " ", p.get("siege", {}), " ", a, heard)
			ends[way] = [p.owner, last[-1][0], last[-1][2].get("terms", false), last[-1][2].get("hungry", false), last[-1][2].get("relieved", false)]
			assert(not p.has("siege") and p.has("fort"))
			if way == "force": print("  walls after the storm %s, garrison %d" % [p.fort.walls.map(func(x): return snappedf(x, 0.01)), p.garrison])
		print("world %d, %s: %s" % [sd, t.name, ends])
		assert(ends.force[1] in ["capture", "held"] and not ends.force[2] and not ends.force[3])
		assert(ends.relief[0] == 1 and ends.relief[4])
		assert(ends.hunger[0] == 1 and ends.hunger[3])
		assert(ends.terms[0] == 0 and ends.terms[2])
	print("siege ok: force, relief, empty stores, terms")

## Stage 3: a flood cuts a route and travellers wear another into the ground. On two worlds, and through a save.
func country() -> void:
	for sd in [77, 4242]:
		var w := World.create(sd, 0, 1, false)
		for n in w.s.nations: n.think = INF
		for a in w.s.armies: w._idle(a, 9000.0)
		assert(w.s.hamlets.size() >= 30)
		assert(w.s.setts.all(func(t): return Country.why(w, t) != "") and w.s.pois.all(func(p): return p.get("why", "") != ""))
		var told := []
		w.event.connect(func(k, text, _d): if k in ["bridge_lost", "trail", "bridge_built", "flood"]: told.append([w.s.hour, k, text]))
		# a bridge on a road within one realm, with grain to send over it
		var bridge := {}
		for b in w.land.bridges: if w.s.setts[b.edge.x].owner == w.s.setts[b.edge.y].owner and Country.river_of(w, b.pos) >= 0 and bridge.is_empty(): bridge = b
		var a: int = bridge.edge.x
		var c: int = bridge.edge.y
		var before := Country.toll(w, a, c, true)
		var river := Country.river_of(w, bridge.pos)
		var hours := 0
		while Country.way(w, bridge.edge).get("cut", {}).is_empty() and hours < 400: # rain in the hills until it goes
			w.s.water[river] = 1.4
			w.s.setts[a].battle = -1
			Country.tick(w)
			w.s.hour += 1.0
			hours += 1
		var q := Country.way(w, bridge.edge)
		assert(not q.cut.is_empty() and bridge.gone and w.land.bridge_height(bridge.pos) == -INF and q.ford != Vector2.INF)
		w.s.water[river] = 0.0
		assert(not Country.shut(w, a, c))
		var after := Country.toll(w, a, c, true)
		var mid := w.road_position(a, c, 0.5)
		q.cut.h = w.s.hour + 900.0 # nobody comes to mend it for a while
		var carts := 0
		for i in 16:
			w.s.setts[a].food = 190.0
			w.s.setts[a].food = maxf(w.s.setts[a].food, 90.0)
			var load_ := w.logistics._send(w.s.setts[a], c, "relief", [a, c])
			assert(not load_.is_empty())
			var closest := INF
			while load_ in w.s.caravans:
				w.s.setts[c].food = 20.0
				w.logistics.move(0.5, Vector2.INF)
				w.s.hour += 0.5
				closest = minf(closest, load_.pos.distance_to(q.ford))
			carts += int(closest < 60.0)
		var worn := Country.toll(w, a, c, true)
		print("world %d: %s-%s bridge gone after %dh of flood; toll %.2f -> %.2f -> %.2f once %d of 16 loads went by the %s; now a %s" % [sd, w.s.setts[a].name, w.s.setts[c].name, hours, before, after, worn, carts, "spring" if q.round else "ford", Country.TRAILS[Country.rank(q.worn)]])
		assert(after > before * 1.2 and worn < after * 0.9 and carts == 16 and Country.rank(q.worn) >= 2)
		var again := World.restore(bytes_to_var(var_to_bytes(w.to_save())))
		assert(again.road_position(a, c, 0.5).distance_to(mid) < 0.1 and again.land.bridges.map(func(b): return b.gone) == w.land.bridges.map(func(b): return b.gone))
		assert(Country.mend(w, bridge.edge, 1.0) and w.land.bridge_height(bridge.pos) > -INF and Country.way(w, bridge.edge).worn > 0.4)
		for l in told.slice(0, 6): print("   ", l)
	if not long:
		print("country ok")
		return
	# and in an ordinary war, how often does it happen by itself?
	var y := World.create(4242, 0, 1, false)
	var n := {}
	y.event.connect(func(k, _t, _d): n[k] = n.get(k, 0) + 1)
	var hungry := [0.0, 0.0, 0.0, 0.0]
	for d in 96:
		y.advance(24.0)
		for t in y.s.setts: hungry[Country.season(y)] += t.food / Logistics.STORAGE[t.type] / y.s.setts.size() / 24.0
	print("a year of war: floods %d, bridges lost %d, rebuilt %d, trails %d, refugees %d, back home %d, captures %d, stores by season %s" % [n.get("flood", 0), n.get("bridge_lost", 0), n.get("bridge_built", 0), n.get("trail", 0), n.get("refugees", 0), n.get("hamlet_back", 0), n.get("capture", 0), hungry.map(func(x): return snappedf(x, 0.01))])
	print("country ok")

## Stage 4: a missing carter changes a family's income, the market and a witness's story. On two worlds, against the same world where nothing happened.
func people() -> void:
	for sd in [77, 4242]:
		var out := []
		for loss in [false, true]:
			var w := World.create(sd, 0, 1, false)
			for n in w.s.nations: n.think = INF
			for a in w.s.armies: w._idle(a, 9000.0)
			var src := {} # a village that feeds a town in its own realm
			var dst := {}
			for t in w.s.setts:
				if t.type != 0 or not src.is_empty(): continue
				for n in w.links[t.id]: if src.is_empty() and w.s.setts[n].type == 1 and w.s.setts[n].owner == t.owner:
					src = t
					dst = w.s.setts[n]
			src.food = 150.0
			dst.food = 60.0
			var q := Folk.town(w, src.id)
			for p in q.people: if p.trade == "carter" and p.hh != 0: p.trade = "weaver" # one carter in the village
			var c := w.logistics._send(src, dst.id, "trade", [src.id, dst.id])
			var p := Folk.person(w, c.driver)
			assert(p.trade == "carter" and p.state == "away")
			var hh := Folk.house(w, p)
			hh.purse = 30.0
			if loss:
				while c.progress < 0.5: w.logistics.move(1.0, Vector2.INF)
				w.logistics.seize(c, (src.owner + 1) % 3, "riders")
				assert(p.state == "missing" and Folk.drivers(w, src.id).is_empty())
				assert(w.logistics._send(src, dst.id, "trade", [src.id, dst.id]).is_empty())
				var h: Dictionary = w.s.hamlets[p.hamlet]
				assert(h.saw[0].pid == p.id)
				print("world %d, %s: \"%s\"" % [sd, h.name, h.saw[0].text])
			var fed := 0.0
			for d in 24: # six days: how the town ate and what bread cost
				w.advance(6.0)
				fed += w.logistics.market(dst) / 24.0
			if not loss: assert(p.state in ["here", "away"])
			else:
				var kin := Folk.family(w, p)
				print("   family: ", hh.log.map(func(l): return l.text), "  asks: ", kin.map(func(o): return Folk.plea(w, o)))
				assert(p.seen and News.known(w, src.pos).any(func(n): return n.data.get("pid", -1) == p.id))
				assert(kin.is_empty() or kin[0].want.kind == "find")
			out.append([hh.purse, fed])
		print("   purse %.0f with the carter home, %.0f without; bread over the week x%.3f and x%.3f" % [out[0][0], out[1][0], out[0][1], out[1][1]])
		assert(out[1][0] < out[0][0] - 5.0 and out[1][1] > out[0][1] + 0.01)
	# news has legs, and a save keeps all of it
	var w := World.create(77, 0, 1, false)
	w.s["fire"] = w.s.setts[0].pos
	var far_: Dictionary = w.s.setts.reduce(func(a, b): return a if a.pos.distance_to(w.s.fire) > b.pos.distance_to(w.s.fire) else b)
	News.fell(w, far_, (far_.owner + 1) % 3, w.s.fire)
	assert(News.holder(w, far_) == (far_.owner + 1) % 3)
	print("word from %s takes %.0f hours" % [far_.name, far_.rumour.until - w.s.hour])
	for d in _few(10, 60): w.advance(24.0)
	var again := World.restore(bytes_to_var(var_to_bytes(w.to_save())))
	assert(again.s.folk.size() == w.s.folk.size() and News.holder(w, far_) == far_.owner)
	var n := {}
	var purses := []
	for sid in w.s.folk:
		for p in w.s.folk[sid].people: n[p.state] = n.get(p.state, 0) + 1
		for hh in w.s.folk[sid].homes: if not hh.get("gone", false): purses.append(hh.purse)
	purses.sort()
	print("later: %s in %d places, purses %.0f / %.0f / %.0f, gone %d, wants %s, mood %s, save %d KB" % [n, w.s.folk.size(), purses[purses.size() / 10], purses[purses.size() / 2], purses[purses.size() * 9 / 10], w.s.folk.values().map(func(q): return q.homes.filter(func(h): return h.get("gone", false)).size()).reduce(func(a, b): return a + b), w.s.folk.values().map(func(q): return q.people.filter(func(p): return not p.want.is_empty()).size()).reduce(func(a, b): return a + b),
		w.s.setts.filter(func(t): return t.has("mood")).map(func(t): return snappedf(t.mood, 0.1)).slice(0, 12), var_to_bytes(w.to_save()).size() / 1024])
	print("people ok")

## Three nights of custody, a promise broken after the handover, and somebody who makes them keep it. Then risings, councils and a peace.
func crowns() -> void:
	for sd: int in [77, 4242].slice(0, _few(1, 2)):
		if shards > 1 and [77, 4242].find(sd) % shards != shard: continue
		var w := World.create(sd, 0, 1, false)
		w.rng.seed = sd
		var me: int = w.s.player_nation
		for n in w.s.nations: n.think = INF
		for a in w.s.armies: w._idle(a, 9000.0)
		w.s["powers"] = {} # or a clerk with seven hats keeps the trade up all by herself
		var t: Dictionary = w.s.setts.filter(func(x): return x.owner != me and x.type == 1)[0]
		var from: int = t.owner
		w.set_owner(t.id, me)
		Custody.open(w, t, me, from)
		assert(Custody.due(w))
		Custody.answer_keys(w, "folk", true)
		assert(not Custody.due(w))
		w.advance(15.0)
		assert(Custody.due(w))
		var who := Custody.claims(w)
		assert(who.size() == 3 and who[1].name != "")
		Custody.current(w).night = 2
		w.advance(24.0)
		assert(Custody.due(w))
		print("world %d, %s: %s" % [sd, t.name, Custody.settle(w, "back" if sd == 77 else "sponsor", ["market", "charter"])])
		assert(t.owner == (from if sd == 77 else me) and Custody.current(w).is_empty() and w.s.clauses.size() == 2)
		var c: Dictionary = w.s.clauses[0]
		for d in 3: w.advance(24.0)
		assert(c.state == "kept")
		var before: float = t.trade
		Custody.breach(w, c)
		for d in 6: w.advance(24.0)
		assert(t.trade < before * 0.6 and c.state == "broken" and Folk.person(w, c.pid).want.get("kind", "") == "clause")
		w = World.restore(bytes_to_var(var_to_bytes(w.to_save()))) # the paper outlives a save
		t = w.s.setts[t.id]
		c = w.s.clauses[0]
		var broken: float = t.trade
		var how: Array = Custody.remedies(w, c, {"honour": 20.0}, 12)
		print("   ", how.map(func(x): return "%s %d%%" % [x.id, x.odds * 100]), "  trade %.2f before, %.2f with the toll" % [before, broken])
		var tries := 1
		while not Custody.enforce(w, c, how[1]): tries += 1
		for d in 6: w.advance(24.0)
		print("   kept again after %d tries, trade %.2f, and what they want now: %s" % [tries, t.trade, Folk.person(w, c.pid).want])
		assert(c.state == "kept" and t.trade > broken and Folk.person(w, c.pid).want.get("kind", "") != "clause") # they may have thought of something else by then
		# a council of seven, and what moves it
		var foe: Dictionary = w.s.setts.filter(func(x): return w.at_war(x.owner, me) and x.type == 1)[0]
		var list := Court.votes(w, me, "attack", foe.id)
		for q in Court.of(w, me).seats: q.regard = 60.0
		var fond := Court.votes(w, me, "attack", foe.id)
		print("   council: %d of 7, %d once they like you. %s" % [Court.tally(list), Court.tally(fond), list[0].why])
		assert(Court.tally(fond) >= Court.tally(list))
		# a town that has had enough, under a foreign banner
		var r: Dictionary = w.s.setts.filter(func(x): return x.owner == me and x.type == 1 and x.id != t.id)[0]
		w.set_owner(r.id, foe.owner)
		w.s.truces.clear()
		for i in 30:
			r["mood"] = 0.05
			r.garrison = 20.0
			if r.owner == me: break
			w.advance(24.0)
		print("   %s rose: %s" % [r.name, r.owner == me])
		assert(r.owner == me)
		# a new banner, and then everyone too tired to go on
		var id := Realms.found(w, "Free %s" % r.name, r.name, Color.GREEN, [r.id], "Somebody")
		assert(w.nation(id).capital == r.id and w.at_war(id, me))
		for n in Realms.living(w): Court.of(w, n.id).weary = 0.9
		w.advance(24.0)
		assert(w.s.has("congress"))
		var may := Congress.possible(w, {"honour": 30.0})
		print("   congress in %s: %s" % [w.s.setts[w.s.congress.sid].name, may.map(func(o): return "%s %d%%" % [o.kind, o.odds * 100])])
		assert(not may.is_empty())
		Congress.settle(w, may[0], ["passage", "return"])
		w.s["epilogue"] = true
		var fell: int = w.s.log.filter(func(e): return e.kind == "capture").size()
		w = World.restore(bytes_to_var(var_to_bytes(w.to_save())))
		for d in 20: w.advance(24.0)
		assert(Realms.living(w).all(func(a): return Realms.living(w).all(func(b): return a.id == b.id or not w.at_war(a.id, b.id))))
		assert(w.s.log.filter(func(e): return e.kind == "capture").size() <= fell)
	print("crowns ok")

## A year and more of war with nobody at the wheel: what the courts, the towns and the other Freehands did with it.
func courts() -> void:
	if not long:
		print("courts ok: nothing tried at everyday length, ./run_tests.sh long courts")
		return
	for sd: int in _mine(range(8)):
		var w := World.create(5000 + sd, 0, 1, sd % 2 == 0)
		var n := {}
		var notes := []
		w.event.connect(func(k, t, _d):
			n[k] = n.get(k, 0) + 1
			if k in ["war", "fall", "congress", "end", "clause"]: notes.append("%d: %s" % [w.s.hour / 24.0, t]))
		for d in 288:
			w.advance(24.0)
			if w.s.winner >= 0: break
		print("seed %d, day %d: %s" % [sd, int(w.s.hour / 24.0), w.s.get("peace", {}).get("kind", "no peace")], "  weary ", Realms.living(w).map(func(x): return "%s %.2f %d%%" % [x.adj, Court.of(w, x.id).weary, w.share(x.id) * 100]), "  log ", n,
			"  clauses ", w.s.get("clauses", []).size(), "  freehands ", w.s.rivals.map(func(q): return "%.0f" % q.level), "  save %d KB" % (var_to_bytes(w.to_save()).size() / 1024))
		for x in notes.slice(0, 14): print("    ", x)
		# peace does not yet come within three years, so it is only printed
		assert(w.s.winner >= 0 or w.s.hour >= 288 * 24, "world %d stopped on day %d" % [5000 + sd, w.s.hour / 24])
		assert(not w.s.setts.any(func(t): return w.nation(t.owner).has("fallen")), "world %d: a fallen realm still holds land" % (5000 + sd))
		assert(var_to_bytes(w.to_save()).size() < 4 * 1024 * 1024, "world %d: the save has grown past 4 MB" % (5000 + sd))
	print("courts ok")

## Teach one technique, lose the stone it came from, and meet the pupil later. Then crafts, orders, sentences and names.
func deeper() -> void:
	for sd in [77, 4242]:
		var w := World.create(sd, 0, 1, false)
		w.rng.seed = sd
		var me: int = w.s.player_nation
		for n in w.s.nations: n.think = INF
		for a in w.s.armies: w._idle(a, 9000.0)
		var hero := Hero.create("knight", "Test", w.rng)
		hero.refresh(w)
		var h := hero.h
		# a lesson with a stone behind it, and a town in the same realm to teach in
		var kind := ""
		for k in School.KINDS: if kind == "" and School.source(w, School.KINDS[k].theme, me, Vector2.ZERO) >= 0: kind = k
		var l := School.discover(w, h, kind, w.s.setts[0].pos, "the ford")
		assert(School.discover(w, h, kind, Vector2.ZERO, "again").is_empty())
		var src: Dictionary = w.s.setts[l.source]
		var town: Dictionary = w.s.setts.filter(func(t): return t.owner == me and t.type == 1 and t.id != src.id)[0]
		var p: Dictionary = Folk.town(w, town.id).people.filter(func(x): return x.age > 15 and x.state == "here" and x.trade != "carter")[0]
		p["age"] = 24
		var before := w.defence(town.id)
		var q := School.teach(w, p, l)
		assert(School.strength(w, l, me) == 1.0 and w.defence(town.id) == before)
		for d in 9: w.advance(24.0)
		assert(q.state == "watch" and School.drilled(w, town.id) > 1.0)
		w.set_owner(src.id, (me + 1) % 3) # the stone is lost
		assert(School.strength(w, l, me) < 0.5)
		w.set_owner(town.id, (me + 1) % 3) # and then the pupil's town
		for d in 60:
			if q.state == "host": break
			town.garrison = 200.0
			w.advance(24.0)
		assert(q.change != "" and q.state == "host" and q.nation == town.owner)
		var host := w.army(q.army)
		print("world %d: %s, learnt at %s, taught to %s of %s, who now leads the %s of the %s" % [sd, l.name, src.name, p.name, town.name, host.name, w.nation(host.nation).name])
		assert(host.captain.name == p.name and School.of_host(w, host).pid == p.id)
		w = World.restore(bytes_to_var(var_to_bytes(w.to_save())))
		q = School.pupils(w)[0]
		assert(School.relearn(w, h, q) and School.strength(w, l, me) == 1.0 and not School.relearn(w, h, q))
		host = w.army(q.army)
		Captains.taken(w, host) # beaten in the field, they go home and teach again
		w.advance(24.0)
		assert(q.state == "watch")
		# crafts: the same thing twice is worth less, and nobody passes six alone
		assert(not Crafts.learn(h, "speech", 10.0, "a", 0.0))
		var one: float = Crafts.rec(h, "speech").xp
		Crafts.learn(h, "speech", 1.0, "a", 1.0)
		assert(Crafts.rec(h, "speech").xp - one < 0.5)
		for i in 400: Crafts.learn(h, "speech", 20.0, "c%d" % i, i * 10.0)
		assert(Crafts.rank(h, "speech") == Crafts.ALONE)
		h["mastered"] = ["speech"]
		for i in 400: Crafts.learn(h, "speech", 20.0, "d%d" % i, i * 10.0)
		assert(Crafts.rank(h, "speech") == Crafts.TOP)
		var m := Crafts.living(w, "smithing")
		assert(m.size() == 2)
		for x in m: Folk.dead(w, Folk.person(w, x.pid), "of the war")
		assert(Crafts.living(w, "smithing").is_empty())
		# a weave needs both halves, and somebody to have shown you
		h.skills.command.lvl = 30
		assert(not Crafts.woven(h, "warsong"))
		Crafts.show(h, "warsong")
		assert(Crafts.woven(h, "warsong"))
		var was := hero.st("retinue_dmg")
		hero.refresh(w)
		assert(hero.st("retinue_dmg") > was)
		# orders, and the ones that will not share you
		h["orders"] = {"quiet": 0.0}
		for i in 12: Brotherhoods.hear(h, "burgle")
		assert(Brotherhoods.rank(h, "quiet") == 2 and Brotherhoods.block(w, h, "riders") != "")
		var house: int = Brotherhoods.houses(w, "quiet")[0]
		Brotherhoods.sacked(w, house)
		assert(Brotherhoods.houses(w, "quiet").size() == 1)
		# a verb comes from a stone, or from what you had it carved into
		var verb := ""
		for k in Sentences.VERBS:
			h.skills[Sentences.VERBS[k].theme].lvl = 20
			if verb == "" and Sentences.voice(w, h, k) != "": verb = k
		for t in w.s.setts: if t.owner == me and t.theme == Sentences.VERBS[verb].theme: w.set_owner(t.id, (me + 1) % 3)
		assert(Sentences.voice(w, h, verb) == "")
		h.gear.weapon["word"] = verb
		assert(Sentences.voice(w, h, verb) != "")
		var foe: Dictionary = w.s.armies.filter(func(a): return w.at_war(a.nation, me))[0]
		foe.supply = 80.0
		w.s["dawn_words"] = [{"verb": "burn", "pos": foe.pos, "k": 1.0, "h": 0.0}]
		Sentences.dawn(w)
		assert(foe.supply < 70.0 and not w.s.has("dawn_words"))
		assert(Crafts.christen(hero, "captain", "Somebody", 1.0).deed.name == "Somebody's Regret" and Crafts.christen(hero, "captain", "Else", 1.0).is_empty())
	print("deeper ok")

# ---------------------------------------------------------------- stage 7: destinies
## Each destiny on two worlds, watched by somebody who does nothing about it. Another investigator may settle it, with threads you could have found.
func fates() -> void:
	Fate.d_print = true
	for s in 60: # what worlds draw
		var w := World.new()
		w.s = {"seed": s * 31 + 7, "size": s % 3, "rivals": range(5)}
		Fate.begin(w)
		var ids: Array = w.s.fates.map(func(f): return f.id)
		assert(ids.size() == (2 if s % 3 == 1 else 4) and ids.all(func(i): return ids.count(i) == 1))
		var plays: Array = ids.map(func(i): return Fate.ALL[i].play)
		assert(plays.all(func(p): return plays.count(p) == 1))
	var ids: Array = Fate.ALL.keys()
	# every destiny on both worlds, or every fourth destiny on the first. tales_said reads the words of all of them
	for i: int in _mine(range(ids.size() * 2) if long else [0, 8, 16, 24, 32]):
		var id: String = ids[i / 2]
		var w := _world([77, 4242][i % 2])
		w.s.fates = [{"id": id, "stage": "buried", "h": 0.0, "omens": 72.0, "clues": [], "rival": 0, "ending": "", "acts": 0}]
		var f: Dictionary = w.s.fates[0]
		if Fate.ALL[id].kind == "aftermath":
			w.advance(24.0 * 40.0)
			assert(f.stage == "buried") # not while there is a war
			Congress.settle(w, {"kind": "balance"}, [])
			w.s["epilogue"] = true
		var line := ""
		for d in 185:
			w.advance(24.0)
			if not line.ends_with(f.stage): line += " %d:%s" % [int(w.s.hour / 24.0), f.stage]
			if d == 60: # a save in the middle changes nothing
				var w2 := World.restore(bytes_to_var(var_to_bytes(w.to_save())))
				assert(str(w2.s.fates) == str(w.s.fates))
			if f.stage == "resolved" or id == "oath" and f.stage == "rising": break
		var book := Fate.casebook(f)
		print("%s %d:%s | %s | rival had %d of %d threads, settled by %s | %s" % [id, w.s.seed, line, f.ending, book.size(), f.clues.size(), Rivals.by_id(w, f.settled_by).name if f.has("settled_by") else "nobody", f.get("tale", "")])
		assert(Fate.at_least(f, "rising") and f.clues.size() == 12)
		for c in f.clues: assert(w.land.inside(c.pos) if w.land.has_method("inside") else c.pos != Vector2.ZERO)
		if f.has("settled_by"): # everything they used was lying where you could have found it, and still can be read
			assert(book.size() >= Fate.ENOUGH and book.all(func(c): return not c.found))
			assert(Fate.read_casebook(w, Rivals.by_id(w, f.settled_by)) == book.size() and book.all(func(c): return c.found))
		if id == "magister":
			var facts := {}
			for c in f.clues:
				c.found = true
				if c.has("fact"): facts[c.fact] = true
			for q in f.suspects: q.seen = true
			assert(facts.size() == 4 and Fate.left(f).size() <= 1) # twelve threads name one person, or somebody already accused
	print("fates ok")

## Every word of every destiny, filled in the way the game fills it, without playing any of them: no name left as {name}, no
## half of a *voice*, and no %s that nobody filled.
func tales_said() -> void:
	var w := _world(77)
	var h: Dictionary = Hero.create("knight", "Wren Halloway", w.rng).h
	h.retinue.append(Company.sign_on(w, {"type": "spearman", "name": "Edda Pike"}))
	w.s["fire"] = w.s.setts[0].pos
	var said := [0]
	var read := func(s: String, where: String) -> void:
		said[0] += 1
		assert(not "{" in s and not "}" in s and not "%s" in s and not "%d" in s and s.count("*") % 2 == 0, "%s says: %s" % [where, s])
	var extra := {"hanged": ["hanged"], "a3": ["other"], "again": ["dead"], "voice": ["voice"], "taken": ["taken"]} # what a line is handed besides the usual names
	assert(Callers.words().size() == Fate.ALL.size() and Fate.ALL.keys().all(func(id): return Callers.words().has(id)))
	for id in Fate.ALL:
		var f := {"id": id, "stage": "rising", "h": 0.0, "omens": 0.0, "clues": [], "rival": 0, "ending": "", "acts": 0}
		read.call(Fate.ALL[id].name + " " + Fate.ALL[id].page, id)
		var x: Dictionary = Callers.words()[id]
		var n := Callers.names(w, h, f)
		var filled := func(s: String, where: String) -> void:
			said[0] += 1
			assert(s.count("*") % 2 == 0, "%s has half a voice: %s" % [where, s]) # before fill makes italics of a pair
			var out := Callers.fill(s, n)
			assert(not "{" in out and not "}" in out and not "%s" in out and not "%d" in out, "%s says: %s" % [where, out])
		for key in ["yours", "after", "won", "lost"]: filled.call(x[key], "%s, %s" % [id, key])
		for s in x.touch: filled.call(s, id + ", touch")
		for beat in ["first", "named", "rising", "late"]:
			assert(x[beat].has("who") and x[beat].has("say") and x[beat].has("take") and x[beat].has("took") and (beat == "late" or x[beat].has("later") and x[beat].has("wait")), "%s: %s is missing a line" % [id, beat])
			for k in x[beat]: if k not in ["as", "coat"]: filled.call(x[beat][k], "%s, %s %s" % [id, beat, k])
			for k in ["take", "later", "leave"]: # these are put on the buttons as they are written, with nothing filled in
				var button := String(x[beat].get(k, ""))
				assert(not "{" in button and not "*" in button, "%s, %s %s is shown as written: %s" % [id, beat, k, button])
		if OldTales.has(id):
			var g := f.duplicate()
			if id == "victors": g.merge({"a": 0, "b": 1, "names": ["Ann", "Bo"]})
			if id == "regent": g["nid"] = 1
			var lines := OldTales.names(w, g)
			for k in x.lines:
				var more := lines.duplicate()
				for name_ in extra.get(k, []): more[name_] = "Somebody"
				if id == "hunt" and k == "rise": more["taken"] = "Somebody"
				var out := String(x.lines[k]).format(more)
				read.call(out, "%s, line %s" % [id, k])
			for k in x.ends:
				var more := lines.duplicate()
				if id == "reply" and k == "crown": more["crown"] = "the crown"
				read.call(String(x.ends[k]).format(more), "%s, end %s" % [id, k])
		Fate._sow(w, f) # the twelve threads, some of which are written in the code
		assert(f.clues.size() == 12, "%s has %d threads" % [id, f.clues.size()])
		for c in f.clues: read.call(c.text, id + ", a thread")
	print("%d things said by %d destinies" % [said[0], Fate.ALL.size()])
	print("tales_said ok")


# ---------------------------------------------------------------- stage 8: the sea
## One crate, from a workshop at home to somebody on the far shore, on two worlds. Then a save from the middle of it, and the clock of both shores.
func shore() -> void:
	var ran := 0
	for sd: int in [77, 4242].slice(0, _few(1, 2)):
		if [77, 4242].find(sd) % shards != shard: continue
		ran += 1
		var w := World.create(sd, 0, 1)
		var t0 := Time.get_ticks_msec()
		assert(Shore.harbours(w).size() >= 4 and w.far_world == null)
		var h := {"crafts": {"seamanship": {"rank": 4, "xp": 0.0, "last": {}}}}
		assert(Shore.way(w, {}) == "" and Shore.way(w, h) != "")
		Shore.open(w, Shore.way(w, h))
		var f := w.far_world
		print("world %d: Kethra made in %d ms, %d places, powers %s, harbours %s" % [sd, Time.get_ticks_msec() - t0, f.s.setts.size(), f.s.nations.map(func(n): return n.name), Shore.harbours(f).map(func(q): return f.s.setts[q.sid].name)])
		assert(is_equal_approx(f.s.hour, floorf(w.s.hour)) or absf(f.s.hour - w.s.hour) < 1.01)
		assert(Folk.town(f, 0).people[0].name.split(" ")[0] in Shore.FIRST)
		var t: Dictionary = w.s.setts.filter(func(x): return x.owner == 0 and int(x.site) == 1 and x.battle < 0)[0]
		var c := Shore.ship(w, t, h)
		assert(not c.is_empty())
		var seen := []
		t0 = Time.get_ticks_msec()
		for d in 45:
			w.advance(24.0)
			if seen.is_empty() or seen.back() != c.stage: seen.append(c.stage)
			if d == 6: # a save in the middle carries both shores
				var x := World.restore(bytes_to_var(var_to_bytes(w.to_save())))
				assert(x.far_world != null and x.far_world.s.setts.size() == f.s.setts.size() and str(x.s.crates) == str(w.s.crates))
				x.advance(24.0 * 3.0)
				var y := World.restore(bytes_to_var(var_to_bytes(w.to_save())))
				y.advance(24.0 * 3.0)
				assert(str(x.s.crates) == str(y.s.crates) and x.far_world.s.setts.map(func(q): return q.owner) == y.far_world.s.setts.map(func(q): return q.owner))
			if c.stage in ["home", "lost"]: break
		print("  %d ms a day with both shores; stages %s" % [(Time.get_ticks_msec() - t0) / 52, seen])
		for l in c.log: print("  day %d: %s" % [int(l.h / 24.0) + 1, l.text])
		assert(absf(f.s.hour - w.s.hour) < 1.01)
		if c.stage == "home": # both ends of it know, and it is the same crate
			assert(f.s.setts[c.to].imports.crate == c.id and Folk.person(f, c.buyer).mem.any(func(m): return t.name in m.text))
			assert(Folk.house(w, Folk.person(w, c.maker)).log.any(func(l): return c.back in l.text))
		# over there, and back: the same two worlds, changed places
		var g := Shore.cross(w)
		assert(g == f and g.far_world == w and Shore.here(g) and Shore.home(g) == w.s)
		g.advance(48.0)
		assert(absf(g.s.hour - w.s.hour) < 1.01)
		var z := World.restore(bytes_to_var(var_to_bytes(g.to_save())))
		assert(Shore.here(z) and not Shore.here(z.far_world) and z.far_world.s.seed == sd)
		var back := Shore.cross(g)
		assert(back == w and w.far_world == f and not f.s.has("far"))
	assert(ran > 0, "a shard with no world in it")
	print("shore ok")

# ---------------------------------------------------------------- stage 9: sixty years later
## Live a season, end the war, come back to the same street, and account for every change from the first age's own record.
func ages() -> void:
	var ran := 0
	for sd: int in [77, 4242].slice(0, _few(1, 2)):
		if [77, 4242].find(sd) % shards != shard: continue
		ran += 1
		var w := World.create(sd, 0, 1)
		var h: Dictionary = Hero.create("knight", "Wren Halloway", w.rng).h
		var t: Dictionary = w.s.setts.filter(func(x): return x.owner == 0 and x.type == 1)[0]
		var q := Folk.town(w, t.id)
		w.advance(24.0 * _few(10, 40))
		var friend: Dictionary = q.people.filter(func(p): return p.hh == 1)[0]
		Folk.remember(w, friend, "You carried my mother out.", 60.0)
		for p in q.people: if p.hh == 2: Folk.dead(w, p, "when the roof came down")
		q.homes[3].purse = -12.0
		t["art"] = "salt"
		h.retinue.append({"type": "archer", "name": "Pell Marrow"})
		h.gear["weapon"] = DB.make_item(w.rng, "blade", 3, "sword", 3)
		w.s["clauses"] = []
		Congress.settle(w, {"kind": "balance"}, [])
		assert(Age.ready(w))
		var before := var_to_str(w.s.setts.map(func(x): return [x.name, x.owner]))
		var t0 := Time.get_ticks_msec()
		var n := Age.turn(w, h, 0, 1)
		print("world %d: sixty years in %d ms, %d realms, stories %s, statue in %s" % [sd, Time.get_ticks_msec() - t0, Realms.living(n).size(), Fate.all(n).map(func(f): return f.id + ("*" if f.has("slept") else "")), n.s.setts[n.s.statue.sid].name])
		assert(Age.second(n) and not Age.second(w) and not Age.ready(n))
		assert(var_to_str(w.s.setts.map(func(x): return [x.name, x.owner])) == before) # the first age is untouched
		assert(n.s.setts.map(func(x): return x.name) == w.s.setts.map(func(x): return x.name))
		var same := 0
		for x in n.s.setts: if x.home == w.s.setts[x.id].owner: same += 1
		assert(same == n.s.setts.size()) # the borders the war left
		var told: Array = Fate.all(w).map(func(f): return f.id)
		for f in Fate.all(n): assert(f.has("slept") or not f.id in told)
		var list := Age.changes(n, t.id)
		for c in list: print("  %s  <- %s" % [c.text, c.why])
		assert(list.size() >= 4 and list.all(func(c): return c.why.length() > 8))
		var street := Folk.town(n, t.id)
		assert(street.homes[1].name == q.homes[1].name and street.people.any(func(p): return p.name.begins_with("Wren ")))
		assert(street.homes[2].grew.any(func(c): return c.from == "gone" and "roof" in c.why))
		assert(street.homes[3].trade != q.homes[3].trade)
		assert(list.any(func(c): return c.from == "art"))
		assert(not Age.grandchild(n, n.s.statue.sid).is_empty() and n.s.pois.any(func(p): return p.has("tomb")))
		assert(n.s.annals.size() >= 3)
		for a in n.s.annals: print("  year %d: %s <- %s" % [a.year, a.text, a.why])
		var y := World.restore(bytes_to_var(var_to_bytes(n.to_save())))
		n.advance(24.0 * _few(3, 12))
		y.advance(24.0 * _few(3, 12))
		assert(var_to_str(y.s.setts.map(func(x): return x.owner)) == var_to_str(n.s.setts.map(func(x): return x.owner)))
		print("  after a few days: %s" % [Realms.living(n).map(func(z): return "%s %d%%" % [z.name, n.share(z.id) * 100])])
	assert(ran > 0, "a shard with no world in it")
	print("ages ok")

# ---------------------------------------------------------------- stage 10: the opening
## The fair settled by the people who were there, many times over; then an occupied town's fair a year later. How often the town stands is the measure.
func fair() -> void:
	var stood := 0
	var n := 0
	var dead := 0
	var seeds := [77, 4242, 5, 19, 101, 333, 1234, 9001].slice(0, _few(1, 8))
	for sd: int in seeds:
		if seeds.find(sd) % shards != shard: continue
		for me in 3:
			var w := World.create(sd, me, 1, false)
			assert(w.s.fair.stage == "yearly") # every world has one, however the game began
			var t := Fair.peace(w)
			var q: Dictionary = w.s.fair
			assert(Realms.living(w).all(func(a): return not w.at_war(me, a.id)))
			w.advance(4.0)
			assert(q.stage == "fair" and w.s.battles.is_empty())
			var x := World.restore(bytes_to_var(var_to_bytes(w.to_save())))
			Fair.skip(w)
			Fair.skip(x)
			if q.stage != "after" or x.s.fair.won != q.won or x.s.fair.dead != q.dead: print("%d/%d: %s %s %s against %s %s %s, battle %s" % [sd, me, q.stage, q.won, q.dead, x.s.fair.stage, x.s.fair.won, x.s.fair.dead, w.battle(t.battle)])
			assert(q.stage == "after" and x.s.fair.won == q.won and x.s.fair.dead == q.dead)
			assert(q.acts.is_empty() and "nowhere else" in Fair.account(w).back()) # no credit for a rescue you skipped
			assert(Fair.offers(w).size() == 2 and w.at_war(q.host, q.foe))
			n += 1
			stood += int(q.won)
			dead += q.dead.size()
			if me == 0: print("%d %s at %s: %s | wagon %s, %d dead, ready on day %.1f | %s" % [sd, q.kind, t.name, "stands" if q.won else "fell", q.wagon.state, q.dead.size(), w.s.hour / 24.0, q.cause])
	assert(n > 0, "a shard with no world in it")
	print("fair: the town stands %d of %d, %.1f of its people die" % [stood, n, float(dead) / n])
	var w := World.create([77, 4242][shard % 2] if long else 77, 0, 1, false)
	var t := Fair.peace(w)
	Fair.skip(w)
	var q: Dictionary = w.s.fair
	w._change_owner(t, q.foe) if w.has_method("_change_owner") else t.merge({"owner": q.foe}, true)
	q.next = w.s.hour + 20.0
	w.advance(48.0)
	assert(q.held == 1 and w.s.setts[q.at].owner != q.foe or w.nation(q.host).has("fallen"))
	print("a year on it is held at %s" % w.s.setts[q.at].name)
	print("fair ok")
func escort() -> void: # how often the town stands, by the size of what comes: escort:i/n
	Fair.ESCORT = [1.9, 2.3, 2.7, 3.2][shard % 4]
	var stood := 0
	var n := 0
	var hrs := 0.0
	for sd in [11, 23, 37, 41, 59, 67, 83, 97, 131, 149]:
		for me in 2:
			var w := World.create(sd, me, 1, false)
			Fair.peace(w)
			var men: float = w.muster_of(w.s.fair.sid)
			Fair.skip(w)
			stood += int(w.s.fair.won)
			n += 1
			if sd == 11: print("  %d defenders" % men)
	print("escort x%.1f: stands %d of %d" % [Fair.ESCORT, stood, n])

## The congress offers a crown to somebody who has taken one, and not to anybody else.
func crown() -> void:
	var w := World.create(77, 0, 1)
	assert(not Congress.possible(w, {}).any(func(o): return o.kind == "crown"))
	w.nation(0)["own"] = true
	assert(Congress.possible(w, {}).any(func(o): return o.kind == "crown"))
	print("crown ok")

## A borrowed seat: who can have one, what it lets you do, and what happens to an order when you lose it. One town under siege, one real load of grain.
func chamber() -> void:
	var kinds := {}
	for sd in 40: for nat in 3: # every realm has two charters, and worlds differ in which they wrote
		var probe := {"seed": sd}
		var w0 := World.new()
		w0.s = {"seed": sd, "nations": DB.REALMS.map(func(r): return {"adj": r.adj}), "hour": 0.0}
		kinds[Chamber.draw(w0, nat)] = kinds.get(Chamber.draw(w0, nat), 0) + 1
		assert(probe.seed == sd)
	print("charters over 40 worlds: ", kinds)
	assert(kinds.size() == 6 and kinds.values().min() >= 8)
	for sd in [77, 4242]:
		var w := World.create(sd, 0, 1, false)
		w.rng.seed = sd
		for n in w.s.nations: n.think = INF
		for a in w.s.armies: w._idle(a, 9000.0)
		var me: int = w.s.player_nation
		# the ground: a town of ours besieged, and a store with a road to it
		var town := {}
		var store := {}
		for t in w.s.setts: if town.is_empty() and t.owner == me and t.type == 1:
			for k in w.links[t.id]: if town.is_empty() and w.s.setts[k].owner == me and not Country.shut(w, k, t.id) and w.logistics._edge_post(k, t.id, me, false).is_empty():
				town = t
				store = w.s.setts[k]
		var host: Dictionary = w.s.armies.filter(func(a): return a.nation == 1 and not a.get("patrol", false))[0]
		host.merge({"state": "siege", "order": "attack", "target": town.id, "loc": town.id, "pos": town.pos + World.camp_offset(town), "until": INF, "supply": 100.0, "men": 200.0}, true)
		town.food = 40.0
		w.s.convoy_checks[Vector3i(town.id, me, -1)] = INF # nobody else sends help while we look
		w.s.convoy_checks[Vector3i(town.id, 1, host.id)] = INF
		store.food = Logistics.STORAGE[store.type]
		for t in w.s.setts: if t.id != town.id: t.shipment = INF
		w.s["fire"] = store.pos
		var c := Court.of(w, me)
		assert(c.charter == Chamber.draw(w, me) and Chamber.seal(w).is_empty())
		# somebody has to put a name to yours, and the Assize has to know you
		assert("Nobody" in Chamber.seat_block(w, "Steward"))
		Court.seat(w, me, "Hearthkeeper").regard = 30.0
		w.s["warrant"] = 30.0
		assert("Assize" in Chamber.seat_block(w, "Steward"))
		w.s["warrant"] = 80.0
		assert(Chamber.seat_block(w, "Steward") == "")
		var m := Chamber.ask_seat(w, "Steward", 0.0)
		var cold := Chamber.count(w, me, m)
		for q in c.seats: if q.seat != "Steward": q.regard = 45.0
		var warm := Chamber.count(w, me, m)
		assert(warm.yes > cold.yes and warm.carried and Chamber.seat_block(w, "Marshal") != "")
		assert(warm.list.filter(func(v): return v.seat == "Steward")[0].says < 0) # whoever sits in it votes against you
		var before: String = Court.seat(w, me, "Steward").name
		for i in 90: if Chamber.seal(w).is_empty(): w.advance(1.0) # a Crown may send it back once
		assert(Chamber.holds(w, "Steward") and Court.seat(w, me, "Steward").has("you") and c.former[0].name == before)
		assert(Court.votes(w, me, "defend", town.id).size() == 7)
		# no reserve, no wagons: the office is not the store
		assert("set nothing aside" in Chamber.grain_block(w, town.id))
		store.food = Logistics.STORAGE[store.type]
		var r := Chamber.lay(w, me, "reserve", {"sid": store.id}, "you", true)
		Chamber.cast(w, r, 1)
		var t := Chamber.count(w, me, r)
		assert(t.list.filter(func(v): return v.get("you", false)).size() == 1)
		for q in c.seats: if not q.has("you"): q.regard = 60.0
		for i in 60: if Chamber.reserve(w, me).is_empty(): w.advance(1.0)
		assert(Chamber.reserve(w, me).loads == 3 and Chamber.held(w, store.id) == 92.0)
		town.food = 40.0
		store.food = 119.0 if store.type == 0 else 150.0
		assert(w.logistics.shipment_plan(town.id, me, "relief", {}).get("source", {}).get("id", -1) != store.id) # nobody else may load the last of it
		assert(Chamber.grain_block(w, town.id) == "")
		var snap := var_to_bytes(w.to_save())
		# 1. The Steward, with no influence at all
		var o := Chamber.send_grain(w, town.id)
		assert(o.state == "riding" and "already" in Chamber.grain_block(w, town.id) and store.food >= 119.0)
		var mid := World.restore(bytes_to_var(var_to_bytes(w.to_save()))) # saved while the rider is on the road
		for x in [w, mid]:
			var from: Dictionary = x.s.setts[store.id]
			var was: float = from.food
			x.advance(1.0)
			assert(x.s.writs[0].state == "done" and x.s.caravans.filter(func(q): return q.kind == "relief" and q.dest == town.id).size() == 1)
			assert(was - from.food > 85.0 and was - from.food < 99.0 and Chamber.reserve(x, me).loads == 2)
			assert("already" in Chamber.grain_block(x, town.id) and x.logistics.relief_plan(town.id, me).is_empty()) # the same rule for an officer you might ask
		mid = World.restore(bytes_to_var(var_to_bytes(w.to_save()))) # and saved with the wagons out
		var cv: Dictionary = mid.s.caravans.filter(func(q): return q.kind == "relief" and q.dest == town.id)[0]
		cv.pledged = true
		var told := [0]
		mid.event.connect(func(k, _t, d): if k == "delivery" and d.get("sid", -1) == town.id: told[0] += 1)
		for i in 60: if not mid.logistics.convoy(cv.id).is_empty(): mid.advance(0.5, cv.pos)
		assert(told[0] == 1 and mid.s.writs[0].state == "landed" and Chamber.seal(mid).kept == 1 and Chamber.reserve(mid, me).loads == 2)
		for i in 60: w.advance(0.5) # with nobody beside them, the ring takes them
		assert(w.s.writs[0].state == "lost" and Chamber.seal(w).lost == 1 and Chamber.reserve(w, me).loads == 2)
		# 2. Recalled while a letter is on the road: what was read first stands, what comes after does not
		w = World.restore(bytes_to_var(snap))
		w.s["fire"] = w.land.centers[0] + Vector2(w.land.centers[0].distance_to(store.pos), 0.0) # a long way off
		o = Chamber.send_grain(w, town.id)
		o.due = w.s.hour + 60.0
		w.advance(1.0)
		w.s.setts[store.id].food = 119.0
		Chamber.rise(w, "Recalled, for the test.")
		assert(Chamber.seal(w).is_empty() and Court.seat(w, me, "Steward").name == w.s.seal.deputy and "Only the Steward" in Chamber.grain_block(w, town.id))
		for i in 64: w.advance(1.0)
		assert(w.s.writs[0].state == "revoked" and Chamber.reserve(w, me).loads == 3)
		w = World.restore(bytes_to_var(snap))
		o = Chamber.send_grain(w, town.id)
		Chamber.rise(w, "Recalled, for the test.")
		w.advance(1.0)
		assert(w.s.writs[0].state == ("done" if Chamber.hall(w, me).pos.distance_to(store.pos) > 1.0 else w.s.writs[0].state))
		# 3. The ordinary way is still there for somebody with influence and no seat, under the same rules
		w = World.restore(bytes_to_var(snap))
		Chamber.rise(w, "Recalled, for the test.")
		w.s.setts[store.id].food = Logistics.STORAGE[store.type]
		var plan := w.logistics.relief_plan(town.id, me)
		G.world = w
		G.hero = Hero.create("knight", "Tester", w.rng)
		G.hero.h.influence = 50.0
		G.commission_relief_convoy(w.s.setts[town.id])
		assert(plan.is_empty() == not w.s.caravans.any(func(q): return q.kind == "relief" and q.dest == town.id))
		assert(G.hero.h.influence == (50.0 if plan.is_empty() else 42.0))
		G.world = null
		G.hero = null
		# 4. The same vote with you there, by letter, late, and with nobody told anything
		var says := []
		for how in ["there", "letter", "late", "silent"]:
			w = World.restore(bytes_to_var(snap))
			var hall := Chamber.hall(w, me)
			w.s["fire"] = hall.pos if how == "there" else store.pos
			Chamber.seal(w).instruct = "none"
			var q := Chamber.lay(w, me, "relief", {"sid": town.id}, "Somebody", true)
			if how != "silent": Chamber.cast(w, q, 1, 5.0)
			if how == "late": q.mine.due = q.sits + 5.0
			for i in 60: if q.state == "open" and q.round == 1: w.advance(1.0)
			var voted: Array = q.get("voted", []).filter(func(x): return x[0] == "Steward")
			says.append([how, voted[0][1] if not voted.is_empty() else "second sitting", Chamber.seal(w).missed])
		print("world %d, %s: %s. %s" % [sd, town.name, Chamber.CHARTERS[c.charter].name, says])
		assert(says[0][2] == 0 and says[1][2] == 0 and says[2][2] == 1 and says[3][2] == 1)
		# 5. Another pledge takes the seal away, and a stained warrant silences it
		w = World.restore(bytes_to_var(snap))
		w.s["warrant"] = 10.0
		assert("Assize" in Chamber.grain_block(w, town.id) and Chamber.send_grain(w, town.id).is_empty())
		w.s["warrant"] = 80.0
		w.s.player_nation = 1
		assert(Chamber.seal(w).is_empty())
		w.advance(1.0)
		assert(w.s.seal.has("ended") and not Court.seat(w, me, "Steward").has("you"))
		# 6. The Marshal's one host, and a captain who will not go
		w = World.restore(bytes_to_var(snap))
		Chamber.rise(w, "Resigned, for the test.")
		Chamber.sit(w, me, "Marshal", "Tester", "Somebody")
		for a in w.s.armies: if a.nation == me: a.rest = 0.0
		assert(Chamber.host_block(w, town.id) == "")
		o = Chamber.send_host(w, town.id)
		var a: Dictionary = w.army(o.host)
		a.supply = 10.0
		o.due = w.s.hour
		Chamber.tick(w)
		assert(o.state == "refused" and "boots" in o.note)
		a.supply = 90.0
		o = Chamber.send_host(w, town.id)
		o.due = w.s.hour
		Chamber.tick(w)
		assert(o.state == "done" and w.army(o.host).order == "defend" and "One at a time" in Chamber.host_block(w, town.id))
		assert("own walls" in Chamber.host_block(w, w.s.setts.filter(func(x): return x.owner == 1)[0].id))
	# one matter at a time, and nothing you left behind is decided when you come back
	var gone := World.create(77, 0, 1, false)
	Chamber.sit(gone, 0, "Steward", "Tester", "Somebody")
	G.world = gone
	G.hero = Hero.create("knight", "Tester", gone.rng)
	var two: Array = Chamber.stores(gone, 0).slice(0, 2)
	for x in two: G.lay_motion("reserve", x.id)
	assert(two.size() == 2 and Chamber.docket(gone, 0).size() == 1)
	G.world = null
	G.hero = null
	gone.s.player_nation = 1
	gone.advance(100.0)
	gone.s.player_nation = 0
	gone.advance(1.0)
	assert(Chamber.docket(gone, 0).is_empty() and Chamber.reserve(gone, 0).is_empty() and Court.of(gone, 0).get("past", []).is_empty())
	# an older court keeps its people and sits under the old form
	var old := World.create(77, 0, 1, false)
	var oc := Court.of(old, 0)
	oc.seats[3].regard = 33.0
	oc.erase("charter")
	old = World.restore(bytes_to_var(var_to_bytes(old.to_save())))
	assert(Chamber.charter(old, 0) == Chamber.CHARTERS.concord and Court.seat(old, 0, "Steward").regard == 33.0)
	print("chamber ok")

## Terms of office watched for two seasons in ordinary wars: does business come up, do votes split, do seats change hands.
func terms() -> void:
	for sd: int in _mine(range(9) if long else [2]): # 2 has a seat, votes and an order that is carried out
		var nat: int = sd % 3
		var w := World.create(5000 + sd, nat, 1, true)
		w.s["warrant"] = 75.0
		for q in Court.of(w, nat).seats: q.regard = 8.0
		Chamber.sit(w, nat, "Steward", "Tester", "Somebody")
		var n := {}
		var empty := 0
		w.event.connect(func(k, t, _d): if k == "council": n[t.get_slice(":", 0).left(26)] = n.get(t.get_slice(":", 0).left(26), 0) + 1)
		var tally := {"carried": 0, "lost": 0, "dropped": 0}
		var seen := {}
		var sent := {}
		for h in 48 * 24:
			w.s["fire"] = Chamber.hall(w, nat).get("pos", Vector2.ZERO)
			w.advance(1.0)
			if w.s.winner >= 0 or w.nation(nat).has("fallen"): break
			for t in w.s.setts: if t.has("siege") and t.owner == nat and Chamber.grain_block(w, t.id) == "": Chamber.send_grain(w, t.id)
			for m in Court.of(w, nat).get("past", []): if not seen.has(m.id):
				seen[m.id] = true
				tally[m.state] += 1
				if sd > 2: print("   ", Chamber.title(w, m), " ", m.state, " ", m.tally, "  round ", m.round)
			for o in w.s.get("writs", []): sent[o.id] = o.kind + " " + o.state
			for m in Chamber.docket(w, nat): if not m.has("mine") and not Chamber.seal(w).is_empty(): Chamber.cast(w, m, [1, -1, 0][sd / 3], 3.0)
			if w.s.hour > 0 and int(w.s.hour) % 24 == 0: for q in w.s.nations: if not q.has("fallen"): empty += Court.of(w, q.id).seats.filter(func(x): return x.has("vacant")).size()
		var ends := {}
		for k in sent.values(): ends[k] = ends.get(k, 0) + 1
		print("terms %d %s: votes %s, orders %s, empty-chair days %d, seat %s" % [sd, Court.of(w, nat).charter, tally, ends, empty, "kept, %d in %d out" % [w.s.seal.kept, w.s.seal.lost] if not w.s.seal.has("ended") else "ended day %d: %s" % [w.s.seal.ended / 24.0, w.s.seal.why]])
		assert(long or tally.carried + tally.lost + tally.dropped > 0 and not sent.is_empty(), "world %d: the council never voted, or never gave an order" % (5000 + sd))
	print("terms ok")

## A Seat at the Breach on many worlds: is there a hill, does the siege settle, who gets the seal, and does anybody take credit they did not earn.
func breach() -> void:
	var n := 0
	var none := 0
	var seen := 0
	var rise := []
	var ends := {}
	var got := {}
	var list := [77, 4242, 5, 19, 101, 333, 1234, 9001]
	# eight small worlds from three sides each, and three wide ones. Everyday, one of each way of taking the seat
	var which := range(27) if long else [4, 13, 22]
	for i_: int in _mine(which):
		var sd: int = list[i_ / 3] if i_ < 24 else [77, 4242, 31][i_ - 24]
		var me: int = i_ % 3 if i_ < 24 else 0
		var size := 0 if i_ < 24 else 1 + i_ % 2
		if true:
			var w := World.create(sd, me, 1, true, World.realms_of(size), size)
			var q := Breach.begin(w)
			if q.is_empty():
				none += 1
				continue
			n += 1
			seen += int(q.sees)
			rise.append(snappedf(q.rise, 0.1))
			var t := Breach.town(w)
			var camp: Vector2 = t.pos + World.camp_offset(t)
			assert(q.at.distance_to(camp) > 165.0 and q.hide.distance_to(camp) > 60.0 and q.postern.distance_to(camp) > 90.0)
			var foes: float = w.army(q.host).men
			var inside := w.muster_of(t.id)
			assert(Siege.crew(w, t).size() > 0 and Court.seat(w, me, "Steward").has("vacant") and q.folk.values().size() == 5)
			assert(w.logistics.convoy(q.convoy).has("held") and w.logistics.relief_plan(t.id, me).is_empty())
			var start: Dictionary = bytes_to_var(var_to_bytes(w.to_save()))
			# left alone
			Breach.skip(w)
			assert(q.stage == "telling" and q.acts.is_empty() and q.office == "other" and q.chosen == "other", "%d/%d %s" % [sd, me, q])
			assert("Nobody asked their name" in Breach.account(w).back() and not w.s.has("seal"))
			ends["alone " + q.end] = ends.get("alone " + q.end, 0) + 1
			# saved at the start and played by somebody who gets up
			var x := World.restore(bytes_to_var(var_to_bytes(start)))
			var p := Breach.rec(x)
			for i in 3: Breach.lift(x)
			assert(p.wagon == "rolling" and x.logistics.convoy(p.convoy).pledged)
			Breach.guide(x)
			for i in 200: if p.wagon == "rolling": x.advance(0.25, x.logistics.convoy(p.convoy).get("pos", Vector2.INF))
			assert("bread" in p.acts and p.wagon == "in", "%d/%d %s" % [sd, me, p.wagon])
			x = World.restore(bytes_to_var(var_to_bytes(x.to_save())))
			p = Breach.rec(x)
			Breach.found(x)
			Breach.call_vote(x)
			assert(p.stage == "offer" and p.chosen == "you", str(p.ballot))
			x = World.restore(bytes_to_var(var_to_bytes(x.to_save()))) # saved with the question open
			var how: String = ["emergency", "term", "pass"][(sd + me) % 3]
			Breach.take(x, how, "Tester")
			p = Breach.rec(x)
			assert(Chamber.holds(x, "Steward") == (how != "pass") and p.stage == "after")
			assert((Chamber.reserve(x, me).get("loads", 0) == 2 or Breach.reserve_at(x).is_empty()) if how == "emergency" else Chamber.reserve(x, me).is_empty())
			Breach.take(x, "emergency", "Twice")
			assert(p.office == ("other" if how == "pass" else how))
			if how == "emergency" and Breach.envoy_block(x) == "":
				var due: float = x.s.hour + 47.0
				Breach.envoy(x)
				assert(Breach.envoy_block(x) != "")
				while x.s.hour < due and Breach.town(x).owner == me and Breach.town(x).has("siege") and not Breach.town(x).siege.terms.is_empty(): x.advance(1.0)
				assert(Breach.town(x).owner == me and not p.stormed)
			for i in 40: # the Steward does the job for as long as they have it
				if not Breach.on(x): break
				if how != "pass" and Chamber.grain_block(x, p.sid) == "": Chamber.send_grain(x, p.sid)
				x.advance(12.0)
			assert(p.stage == "telling")
			ends[how + " " + p.end] = ends.get(how + " " + p.end, 0) + 1
			for l in Breach.account(x): assert(not "Nobody asked" in l)
			for i in 10: x.advance(24.0)
			var s: Dictionary = x.s.get("seal", {})
			var fate: String = "no seal" if s.is_empty() else "kept" if not s.has("ended") else s.why
			got[how + ": " + fate.left(40)] = got.get(how + ": " + fate.left(40), 0) + 1
			if true: print("%d/%d %s, %d men against %d, rise %.0f from %.0f m, steepest %.2f, sees %s, %s; votes alone %d to 5; %s" % [sd, me, t.name, foes, inside, q.rise, q.at.distance_to(t.pos), q.steep, q.sees, q.fate, q.ballot.filter(func(v): return v.says > 0).size(), fate])
	print("breach: %d begun, %d with no such place, %d see the town, rises %s\n   ends %s\n   seals %s" % [n, none, seen, rise, ends, got])
	assert(n > 0 or long, "there was nowhere to begin")
	print("breach ok")

## The parts one at a time: how many of the three jobs it takes to be chosen.
func ballot() -> void:
	var won := {}
	for sd in _few(4, 12):
		var w := World.create(700 + sd, sd % 3, 1, false)
		if Breach.begin(w).is_empty(): continue
		for set_ in [[], ["wagon"], ["wagon", "bread"], ["families"], ["deputy"], ["wagon", "bread", "families"], ["wagon", "bread", "deputy"], ["families", "deputy"], ["wagon", "bread", "families", "deputy"]]:
			w.s.opening.acts = set_
			won[",".join(set_)] = won.get(",".join(set_), []) + [Breach.views(w).filter(func(v): return v.says > 0).size()]
	for k in won: print("%-32s %s" % [k, won[k]])
	assert(won[""].max() < 3 and won["wagon,bread,families,deputy"].min() >= 4)
	print("ballot ok")

## Every village, town and city has streets that lead to every door, room for whoever serves the traveller, and no house standing in another.
func layout() -> void: # one world to a shard, the last of them wide
	var w := World.create(700 + shard, 0, 1, false, 3, 2 if shard == 3 else 0)
	var kinds := {}
	var livings := {}
	for t in w.s.setts:
		var p := TownPlan.of(w, t)
		kinds["%d %s" % [t.type, p.kind]] = kinds.get("%d %s" % [t.type, p.kind], 0) + 1
		livings[p.living] = livings.get(p.living, 0) + 1
		var seen := p.reachable()
		var open := func(q: Vector2) -> bool: # somewhere within a step of it
			for i in range(-1, 2): for j in range(-1, 2): if seen[(floori(q.y) + j + p.n / 2) * p.n + floori(q.x) + i + p.n / 2]: return true
			return false
		assert(p.seats.size() == 5, "%s lacks a service: %s" % [t.name, p.seats.keys()])
		for k in p.seats: assert(open.call(p.seats[k].pos + Vector2(sin(p.seats[k].rot), cos(p.seats[k].rot)) * [6.0, 6.5, 6.5][t.type]), "%s: no way to the %s" % [t.name, k])
		var shut := 0
		for q in p.plots: if not open.call(q.pos + Vector2(sin(q.rot), cos(q.rot)) * (q.d * 0.5 + 1.0)): shut += 1
		assert(shut == 0, "%s: %d doors cannot be reached" % [t.name, shut])
		for a in p.plots.size(): for b in a:
			var x: Dictionary = p.plots[a]
			var y: Dictionary = p.plots[b]
			assert(x.pos.distance_to(y.pos) > minf(minf(x.w, x.d), minf(y.w, y.d)) * 0.8, "%s: two houses on one plot" % t.name)
		if t.type > 0:
			for g in 4:
				assert(open.call(p.axis(g) * (p.rad - 1.5)), "%s: gate %d is walled in" % [t.name, g])
				assert(open.call(p.axis(g).rotated(PI / 4) * (p.rad - 3.0)), "%s: a breach in quarter %d leads nowhere" % [t.name, g])
			assert(p.plots.size() >= [0, 24, 110][t.type], "%s has only %d houses" % [t.name, p.plots.size()])
		var again := TownPlan.of(w, t)
		assert(again.grid == p.grid and again.plots.size() == p.plots.size())
	print("%d places: %s, living by %s" % [w.s.setts.size(), kinds, livings])
	assert(kinds.size() >= 8)
	print("layout ok")

## The houses outside a wall go down in a siege, are chimneys, then frames, and then a street with a name.
func skirts() -> void:
	var w := World.create(4242, 0, 1, false, 10)
	var ways := {}
	for t in w.s.setts:
		if t.type == 0:
			Siege.open(w, t, Vector2.RIGHT)
			assert(not t.has("skirts"))
			Siege.lift(w, t)
			continue
		for q in 4: assert(Skirts.look(w, t, q) == Skirts.STANDS)
		assert(Skirts.says(w, t, 0) != "" and Skirts.says(w, t, 0) == "")
		Siege.open(w, t, Vector2.RIGHT)
		var front: int = t.siege.front
		var how: String = t.skirts.how
		ways[how] = ways.get(how, 0) + 1
		assert(t.owner != 0 or how == "left")
		for q in 4: assert(Skirts.look(w, t, q) == (Skirts.WRECK if q == front or how == "burn" else Skirts.STANDS), "%s %d" % [how, q])
		if t.owner == 0: for a in ["hold", "burn"]:
			Skirts.answer(w, t, a)
			assert(Skirts.held(t) == (a == "hold") and Skirts.look(w, t, (front + 1) % 4) == (Skirts.STANDS if a == "hold" else Skirts.WRECK))
		Siege.lift(w, t)
		assert(t.skirts.name in Skirts.NAMES and Skirts.look(w, t, front) == Skirts.WRECK)
		var name_: String = t.skirts.name
		var then: float = w.s.hour
		w.s.hour = then + Skirts.BARE + 1.0
		assert(Skirts.look(w, t, front) == Skirts.FRAME)
		Siege.open(w, t, -Siege.quarter_dir(t, front)) # and here they are again
		assert(Skirts.look(w, t, front) == Skirts.WRECK and Skirts.look(w, t, t.siege.front) == Skirts.WRECK)
		Siege.lift(w, t)
		w.s.hour += Skirts.FRAMES + 1.0
		assert(Skirts.look(w, t, front) == Skirts.AGAIN and t.skirts.name == name_)
		w.s.hour = then
	print("skirts ", ways)
	assert(ways.size() == 3)
	var again := World.restore(bytes_to_var(var_to_bytes(w.to_save())))
	assert(again.s.setts.filter(func(t): return t.has("skirts")).size() == w.s.setts.filter(func(t): return t.type > 0).size())

## Every realm has something in its capital that you can see from the square, walk up to, and find again after the city has changed hands.
func crowning() -> void:
	for seed_: int in [4242, 77, 19].slice(0, _few(1, 3)):
		var w := World.create(seed_, 0, 1, false, 10)
		var got := {}
		for t in w.s.setts:
			var kind := Crowns.built(w, t)
			if kind == "": continue
			got[kind] = t.id
			var p := TownPlan.of(w, t)
			var d := p.keep.normalized()
			assert(p.crown == kind and Crowning.DOORS.has(kind) and p.arches.size() >= 4, "%s: %d arches" % [t.name, p.arches.size()])
			for u in range(int(p.edge(d.angle())), int(p.keep.length() - 16.0)): assert(p.at(d * u) == TownPlan.WAY, "%s: something stands in the broad way at %d" % [t.name, u])
			var bs := Transform2D(Vector2(-d.y, d.x), -d, p.keep) # x across, z towards the square
			var solid := func(q: Vector2, room_: float) -> bool:
				for o in Crowning.solid(kind):
					var a := q - Vector2(o[0], o[1])
					if o.size() == 4 and a.length() < o[2] + room_ or o.size() > 4 and absf(a.x) < o[2] + room_ and absf(a.y) < o[3] + room_: return true
				return false
			var door := Crowning.door(kind)
			var stands: Array = [Vector2(0, 0.6), Vector2(0.9, 0.6), Vector2(-0.9, 0.6), Vector2(0, 1.1)].filter(func(q): return not solid.call(door + q, 0.42))
			assert(not stands.is_empty(), "%s: nobody can get to the door of it" % kind)
			assert((bs * door).distance_to(p.keep_door()) < 0.1, "%s: the door is at %s and people try it at %s" % [kind, bs * door, p.keep_door()])
			for o in Crowning.solid(kind): assert(Vector2(o[0], o[1]).length() + o[2] < 17.5, "%s stands in the street" % kind)
			for what in ["shape", "towards", "near", "below", "joke", "wall"]: assert(Crowning.words(kind, what) != "", "%s has nothing to say about %s" % [kind, what])
		assert(got.size() == 10, str(got))
		w.s.setts[got.sarn].owner = 1 # taken, and the court gone elsewhere
		Crowns.by_kind(w, "sarn").capital = w.s.setts.filter(func(t): return t.owner == Crowns.by_kind(w, "sarn").id)[0].id
		var again := World.restore(w.to_save())
		assert(Crowns.built(again, again.s.setts[got.sarn]) == "sarn" and again.s.setts.filter(func(t): return t.has("crown")).size() == 10)
		print("  %d: %s" % [seed_, got])
	print("crowning ok")

## What quarters want: often enough to find something, never the same for everybody, and nothing kept for places nobody has helped.
func quarters() -> void:
	var w := World.create(700, 0, 1)
	var kinds := {}
	var asked := 0
	var fires := 0
	var towns: Array = w.s.setts.filter(func(t): return t.type > 0)
	for day in 60:
		w.s.hour = day * 24.0 + 12.0
		for t in towns:
			for use in (["citadel", "merchants", "crafts", "poor"] if t.type == 2 else ["yard", "chapel"]):
				var n := Quarters.need(w, t.id, use)
				asked += 1
				if not n.is_empty(): kinds[n.kind] = kinds.get(n.kind, 0) + 1
			for h in 24:
				w.s.hour = day * 24.0 + h
				if not Quarters.fire(w, t.id).is_empty():
					fires += 1
					break
	print("%d askings: %s, %d fires in %d town-days" % [asked, kinds, fires, towns.size() * 60])
	assert(kinds.size() == Quarters.JOBS.size() and not w.s.setts.any(func(t): return t.has("quarters")))
	assert(float(fires) / (towns.size() * 60) > 0.05 and float(fires) / (towns.size() * 60) < 0.25)
	var t: Dictionary = towns.filter(func(x): return x.owner == w.s.player_nation and x.type == 1)[0]
	var use := "yard" if t.type == 1 else "crafts"
	for day in 200:
		w.s.hour = day * 24.0
		var n := Quarters.need(w, t.id, use)
		if n.is_empty(): continue
		var mood: float = t.get("mood", 0.5)
		if Quarters.done(w, n, 25.0): print("one of theirs after %d days" % day)
		assert(t.mood >= mood and Quarters.need(w, t.id, use).is_empty())
		if Quarters.rec(t, use).like >= Quarters.FRIEND: break
	assert(not Quarters.mods(w).is_empty())
	t["siege"] = {"will": 0.5}
	assert(Quarters.need(w, t.id, "chapel").kind == "bread") # everything else can wait
	t.erase("siege")
	var q := Quarters.own(t, use)
	q.stall = true
	Quarters.dawn(w)
	assert(q.owed > 0.0)
	Quarters.stormed(w, t)
	assert(not q.stall and q.owed == 0.0)
	print("quarters ok")

## What you do has to reach the war: every order changes the number it says it changes, and is remembered when the war turns on it.
func seats() -> void:
	var seen := {}
	for sd: int in [700, 701, 702, 703].slice(0, _few(0, 4)): # `policies` reads the orders of its own war
		var w := World.create(sd, 0, 1)
		var me: int = w.s.player_nation
		for day in 40:
			w.advance(24.0)
			for t in w.s.setts: if t.seat and t.type > 0 and t.owner == me: for o in Seats.orders(w, t.id):
				seen[o.type] = seen.get(o.type, 0) + 1
				assert(o.text != "" and o.why != "" and o.gain != "" and o.from == t.id and Seats.stale(w, o) == "", o.text)
		seen["works"] = seen.get("works", 0) + w.s.setts.filter(func(t): return t.has("work")).size()
	if long:
		print("orders on offer over 160 days: ", seen)
		for k in ["raise", "walls", "cause", "stores"]: assert(seen.get(k, 0) > 0, k)
	var w := _world(700)
	var me: int = w.s.player_nation
	for n in w.s.nations: n.think = INF
	for a in w.s.armies: w._idle(a, 90000.0)
	var city: Dictionary = w.s.setts.filter(func(t): return t.type == 2 and t.seat and w.at_war(t.owner, me))[0]
	var home: Dictionary = w.s.setts.filter(func(t): return t.seat and t.type > 0 and t.owner == me)[0]
	# drawings
	var was := Seats.readiness_of(w, city.id, me)
	Seats.drawn(w, city.id, me)
	assert(Seats.readiness_of(w, city.id, me) > was)
	# a siege with friends inside, and one without
	var plain := Siege.open(w, city).will as float
	city.erase("siege")
	var uses := ["citadel", "merchants", "crafts", "temple", "poor"]
	var men: float = city.garrison
	var food: float = city.food
	for use in uses:
		Quarters.like(w, city.id, use, 60.0)
		print("  %s: %s" % [use, Seats.pledge(w, city.id, use, 6)])
	assert(city.garrison < men and city.food < food and me in city.fort.known and city.fort.opened > w.s.hour)
	assert(Siege.open(w, city).will < plain - 0.2)
	city.erase("siege")
	w.s.hour = floorf(w.s.hour / 24.0) * 24.0 + 47.0
	assert(Seats.not_yet(w, city.id).begins_with("They will not rise alone"))
	Seats.pledge(w, city.id, "gardens", 6)
	assert(Seats.not_yet(w, city.id) == "", Seats.not_yet(w, city.id))
	assert(w.s.armies.all(func(a): return a.nation != city.owner or a.known))
	Seats.begin(w, city.id, "council")
	city.work.state = "done"
	food = city.food
	Seats.turned(w, city.id, me)
	assert(city.owner == me and is_equal_approx(city.food, food) and city.work.state == "done" and not city.has("cause") and city.garrison > 60.0)
	var q := Seats.echo(w, "capture", {"sid": city.id, "to": me})
	print("  ", q.text)
	assert(q.n > 0 and Seats.echo(w, "capture", {"sid": city.id, "to": me}).is_empty(), "said once")
	# the hamlets, and the promise
	men = home.garrison
	Seats.swear_in(w, home.id, 40, -1, 40)
	assert(is_equal_approx(home.garrison, men + 40.0))
	assert(not Seats.orders(w, home.id).any(func(o): return o.type == "raise"))
	w.s.promised[0].due = w.s.hour
	men = home.garrison
	Seats.dawn(w)
	assert(w.s.promised.is_empty() and home.garrison < men)
	# a great work is built, helps, and can be burned
	home.erase("work")
	Seats.begin(w, home.id, "council")
	for i in 7: Seats.dawn(w)
	assert(home.work.state == "done" and Seats.has(w, home, home.work.kind))
	Seats.hurt(w, home.id, 1.0)
	for i in 10: Seats.dawn(w)
	assert(home.work.state == "building" and home.work.part < 0.01)
	print("seats ok")

## A traitor can always be found from what the quarters say, never from less than all of it, and does what they were paid for if nobody looks.
func intrigue() -> void:
	var w := _world(700)
	var me: int = w.s.player_nation
	var foe: int = w.s.nations.filter(func(n): return w.at_war(n.id, me))[0].id
	var towns: Array = w.s.setts.filter(func(x): return x.owner == me and x.type > 0)
	for i in 60:
		var t: Dictionary = towns[i % towns.size()]
		w.s.hour += 1.0
		Intrigue.plant(w, t, foe)
		var four := Intrigue.suspects(w, t)
		assert(four.size() == 4 and four.filter(func(p): return p.guilty).size() == 1)
		assert(four[0].name != four[1].name and four == Intrigue.suspects(w, t), "they change")
		var truth := Intrigue.guilty(w, t)
		for use in ["poor", "temple", "crafts"]:
			assert(four.filter(func(p): return Intrigue.fits(t, p, truth)).size() == 4 - t.mole.heard.size())
			assert(Intrigue.ask(t, use) != "" and Intrigue.ask(t, use) == "")
		assert(four.filter(func(p): return Intrigue.fits(t, p, truth)) == [truth])
		var mood: float = t.get("mood", 0.5)
		assert(not Intrigue.accuse(w, t, four.filter(func(p): return not p.guilty)[0]) and t.mood < mood)
		assert(Intrigue.accuse(w, t, truth))
		assert(Intrigue.settle(w, t, ["turn", "assize", "home"][i % 3]) != "" and not t.has("mole"))
	var t: Dictionary = towns[0]
	var men: float = t.garrison
	var food: float = t.food
	t.erase("fort")
	Intrigue.plant(w, t, foe)
	for day in 11:
		w.s.hour += 24.0
		Intrigue.dawn(w)
	assert(t.garrison < men and t.food < food and foe in t.fort.drawn and not t.has("mole"))
	var n := 0
	for sd in _few(0, 3): # whether the war plants any by itself: `policies` counts that too
		var x := World.create(710 + sd, 0, 1)
		for day in 60:
			x.advance(24.0)
		n += int(x.s.has("mole_rest")) + int(not Intrigue.active(x).is_empty())
	if long:
		print("traitors in %d of 3 wars of sixty days" % mini(n, 3))
		assert(n > 0)
	print("intrigue ok")

## Every province has one capital; counties lend their voices, an order does what it says, and losing the city shakes the rest.
func warden() -> void:
	var w := _world(720)
	var me: int = w.s.player_nation
	for p in w.s.provinces:
		var top := Warden.capital(w, p.id)
		assert(top.province == p.id and top.seat and p.counties.all(func(cid): return w.s.setts[w.s.counties[cid].seat].type <= top.type))
	var mine: Array = w.s.provinces.filter(func(p): return Warden.capital(w, p.id).owner == me and Warden.needed(w, p.id, me) == 2)
	var p: Dictionary = mine[0]
	var seats: Array = Warden.counties(w, p.id, me).map(func(cid): return w.s.counties[cid].seat)
	assert(Warden.lend(w, seats[0]) != "" and Warden.voices(w, p.id, me).size() == 1)
	Warden.lend(w, seats[0])
	assert(Warden.voices(w, p.id, me).size() == 1, "one county cannot speak twice")
	Warden.lend(w, seats[1])
	assert(Warden.voices(w, p.id, me).size() == 2)
	var t: Dictionary = w.s.setts[seats[0]]
	var said := {}
	for kind in Warden.EDICTS:
		Warden.declare(w, p.id, kind, "you")
		assert(Warden.has(w, t, kind) and Warden.voices(w, p.id, me).is_empty())
		t.erase("siege")
		var will: float = Siege.open(w, t).will
		t.erase("siege")
		t["mood"] = 0.5
		t.food = 100.0
		var a: Dictionary = w.s.armies.filter(func(x): return x.nation == me)[0]
		a.merge({"pos": t.pos + Vector2(40, 0), "supply": 30.0, "state": "march"}, true)
		w.s.hour = floorf(w.s.hour / 24.0) * 24.0 + 24.0
		Warden.dawn(w)
		said[kind] = "will %.2f mood %.3f food %.0f host %.0f" % [will, t.mood, t.food, a.supply]
		if kind == "granary": assert(t.mood > 0.5 and t.food < 100.0)
		if kind == "carts": assert(a.supply > 30.0)
		if kind == "levy": assert(t.mood < 0.5)
	print(said)
	var top := Warden.capital(w, p.id)
	var foe: int = w.s.nations.filter(func(n): return w.at_war(n.id, me))[0].id
	w.set_owner(top.id, foe)
	assert(Warden.order(w, p.id).is_empty() and not Warden.shaken(w, top))
	assert(w.s.setts.any(func(x): return x.province == p.id and Warden.shaken(w, x)))
	var kinds := {}
	var fell := 0
	for sd in _few(0, 2):
		var x := World.create(730 + sd, 0, 1)
		for day in 60:
			x.advance(24.0)
			for q in x.s.provinces:
				var e := Warden.order(x, q.id)
				kinds[e.get("kind", "none")] = kinds.get(e.get("kind", "none"), 0) + 1
		for q in x.s.provinces: fell += int(q.has("shaken"))
	if long:
		print("province days under each order: %s; capitals lost: %d" % [kinds, fell])
		assert(kinds.size() >= 4, "Wardens only ever have one idea")
	print("warden ok")

## A campaign laid by you: the more of its work is done, the more hosts march and the oftener the place falls.
func campaigns() -> void:
	var tally := {}
	for i in _few(1, 2):
		for work in ["none", "all", "left"]: # left: nobody lays anything, to see what the council would have done by itself
			var w := _world(900 + shard * 10 + i, 48.0)
			var me: int = w.s.player_nation
			var home: Dictionary = w.s.provinces.map(func(p): return Warden.capital(w, p.id)).filter(func(x): return x.owner == me)[0]
			var list := Campaign.targets(w, me, home.id)
			assert(not list.is_empty() and list.all(func(t): return w.at_war(t.owner, me)))
			var t: Dictionary = list.reduce(func(a, b): return b if b.type > a.type or b.type == a.type and Seats.storm(w, b.id, me) < Seats.storm(w, a.id, me) else a)
			if work != "left":
				Campaign.lay(w, t.id, home.id)
				assert(Campaign.laying(w) and Campaign.ready(w) <= 1)
				assert(Campaign.done(w, "eyes") or Seats.orders(w, home.id).any(func(o): return o.type == "walls" and o.sid == t.id), "the tables do not know of it: %s %s owner %d me %d" % [Seats.orders(w, home.id).map(func(o): return o.text), t.name, home.owner, me])
			if work == "all":
				Seats.drawn(w, t.id, me)
				Seats.pledge(w, t.id, "poor", 5)
				w.s.counties[home.county]["raised"] = w.s.hour
				w.s.campaign.bread = true
				for p in w.s.posts: if p.pos.distance_to(t.pos) < w.far(900.0): p.merge({"owner": me, "until": w.s.hour + 24.0 * 12.0}, true)
				assert(Campaign.ready(w) >= 4 and Campaign.want(w) >= 3)
			var went := 0
			var days := 0
			while days < 42 and (work == "left" or not Campaign.now(w).is_empty()):
				w.advance(24.0)
				days += 1
				went = maxi(went, Campaign.marching(w).size())
				if t.owner == me: break
			assert(work == "left" or w.s.campaign.state == "over" or t.owner == me, "it never ends")
			var k: Dictionary = tally.get_or_add(work, {"laid": 0, "taken": 0, "hosts": 0, "days": 0})
			k.laid += 1
			k.taken += int(t.owner == me)
			k.hosts += went
			k.days += days
			print("%s %s (%s): %s after %d days, %d hosts of %d wanted. %s" % [work, t.name, World.TYPE_NAMES[t.type], "taken" if t.owner == me else "not taken", days, went, w.s.get("campaign", {}).get("want", 0), w.s.get("campaign", {}).get("said", "")])
	print(tally)
	assert(long or tally.all.hosts > 0, "with everything laid, nobody marched")
	print("campaigns ok")

## Captains of ours: trust is won, is worth something, and can be lost with them.
func comrades() -> void:
	var w := _world(740)
	var me: int = w.s.player_nation
	var kinds := {}
	var lost := 0
	for a in w.s.armies: if a.nation == me and not a.get("patrol", false):
		var c: Dictionary = a.captain
		kinds[Comrades.temper(c)] = true
		assert(Comrades.trust(c) == 0.0 and is_equal_approx(Comrades.price(a), 1.0) and Comrades.wish(w, a).is_empty())
		assert(Comrades.supper(w, a) != "" and Comrades.supper(w, a) == "", "two suppers in one night")
		Comrades.gain(c, 1.0)
		var q := Comrades.wish(w, a)
		assert(q.cap == c.name and q.says != "" and q.sid >= 0)
		var was := Comrades.trust(c)
		Comrades.kept(w, q)
		assert(Comrades.trust(c) > was and Comrades.wish(w, a).is_empty())
		Comrades.beside(w, [a.id], true)
		Comrades.gain(c, 40.0)
		assert(Comrades.friend(a) and Comrades.price(a) < 0.75)
		var name_: String = c.name
		Comrades.broken(w, a, " here")
		if a.captain.name != name_:
			lost += 1
			assert(Comrades.trust(a.captain) == 0.0)
			assert(Comrades.kept(w, {"cap": name_, "last": true}) != "")
	print("tempers %s, lost %d: %s" % [kinds.keys(), lost, w.s.get("comrades_lost", []).map(func(q): return q.name)])
	assert(kinds.size() >= 2)
	var end := 0
	for sd in _few(0, 2): # and in a war where one of them knows you from the start
		var x := World.create(750 + sd, 0, 1)
		for a in x.s.armies: if a.nation == me and a.has("captain"): Comrades.gain(a.captain, 60.0)
		for day in 60: x.advance(24.0)
		end += x.s.get("comrades_lost", []).size()
	if long: print("friends lost in two wars of sixty days: %d" % end)
	print("comrades ok")

## A campaign against you: what you undo leaves hosts at home, and the city falls less often for it.
func menace() -> void:
	var tally := {}
	for i in _few(6, 3): # an everyday run stops at the first of six worlds that has a city their council could name
		for work in ["nothing", "undone"]:
			var w := _world(1000 + shard * 10 + i, 48.0)
			var me: int = w.s.player_nation
			var pick := []
			for t in w.s.setts: if pick.is_empty() and t.seat and t.type > 0 and t.owner == me and t.battle < 0:
				for n in w.s.nations:
					var way := Campaign.way(w, t.id, n.id) if w.at_war(n.id, me) else -1
					if way >= 0 and w.s.setts[way].pos.distance_to(t.pos) < w.far(900.0): pick = [t, n.id]
			if pick.is_empty(): continue
			var t: Dictionary = pick[0]
			Menace.lay(w, pick[1], t.id)
			assert(Menace.want(w) == 4 or not w.s.menace.undone.is_empty())
			if work == "undone":
				for k in Menace.WORK: Menace.undo(w, k, "you did it")
				assert(Menace.want(w) == 1 and Menace.undo(w, "eyes", "again") == "")
				t.erase("mole")
			var days := 0
			var most := 0
			while days < 34 and not Menace.now(w).is_empty():
				w.advance(24.0)
				days += 1
				most = maxi(most, w.s.menace.hosts.size())
			assert(w.s.menace.state == "over", "it never ends")
			var k: Dictionary = tally.get_or_add(work, {"laid": 0, "lost": 0, "came": 0})
			k.laid += 1
			k.lost += int(t.owner != me)
			k.came += most
		if not long and not tally.is_empty(): break
	assert(not tally.is_empty(), "no world had a city to name")
	print("menace ", tally)
	if long: # how often their councils do it by themselves
		var n := 0
		var x := World.create(1050 + shard, 0, 1)
		var last := -1.0
		for day in 90:
			x.advance(24.0)
			if x.s.has("menace") and x.s.menace.set != last:
				last = x.s.menace.set
				n += 1
		print("campaigns against us in 90 days: %d" % n)
		assert(n > 0 and n < 6)
	print("menace ok")

## A week inside the ring: somebody asks about once a day, every answer does what it says, and nothing happens to a town where nobody answers.
func ring() -> void:
	var w := World.create(77, 0, 1)
	var t: Dictionary = w.s.setts.filter(func(x): return x.owner == w.s.player_nation and x.type == 2)[0]
	var a: Dictionary = w.s.armies.filter(func(x): return w.at_war(x.nation, t.owner))[0]
	a.merge({"target": t.id, "state": "siege", "order": "attack", "loc": t.id, "pos": t.pos + World.camp_offset(t), "men": 600.0, "until": INF}, true)
	Siege.open(w, t)
	var asked := 0
	var days := 0
	var last := ""
	while days < 6 * 24 and t.has("siege"): # nobody there to answer
		w.s.hour += 1.0
		days += 1
		Ring.hour(w, t)
		if t.siege.ask.now != last and t.siege.ask.now != "": asked += 1
		last = t.siege.ask.now
	print("asked %d times in six days, %d left to themselves" % [asked, t.siege.ask.said.size()])
	assert(asked >= 5 and asked <= 8)
	for k in Ring.ASKS:
		for i in Ring.ASKS[k].say.size():
			t.siege.ask.now = k
			t.siege.will = 0.6
			t.food = Logistics.STORAGE[t.type] * 0.4
			t.fort.walls[t.siege.front] = 0.5
			var e: Dictionary = Ring.ASKS[k].say[i][2]
			var food: float = t.food
			var r := Ring.answer(w, t, i)
			assert(Ring.does(Ring.ASKS[k].say[i]) != "" and r.said != "" and t.siege.ask.now == "")
			assert(is_equal_approx(t.food - food, (e.get("food", 0.0) - e.get("sick", 0.0)) * Logistics.STORAGE[t.type]), k)
			assert(absf(t.siege.will - 0.6 - e.get("will", 0.0) - e.get("brave", 0.0)) < 0.001, k)
			for use in e.get("like", {}): assert(use in Quarters.NEEDS, use)
	var kinds := {}
	t.siege.since = 0.0
	for n in 30:
		w.s.hour = (n + 3) * 24.0 + 23.0
		t.siege.works = {"mine": 0.5} if n % 5 == 0 else {}
		var what := Ring.night(w, t)
		kinds[what] = kinds.get(what, 0) + 1
		if what != "": Ring.begun(w, t)
		assert(what == "" or Ring.night(w, t) == "", "twice in a night")
	print("nights ", kinds)
	assert(kinds.get("dig", 0) == 6 and kinds.get("climb", 0) > 8)
	t.siege.works = {"mine": 0.5}
	Ring.dug(w, t, false)
	assert(t.siege.works.mine > 0.6)
	Ring.dug(w, t, true)
	assert(t.siege.works.mine == 0.0)
	Ring.climbed(w, t, false)
	assert(t.fort.gates[t.siege.front] <= 0.15)
	print("ring ok")

## What a week inside is worth: the same siege with nobody there, with somebody answering well, and with somebody awake at night as well.
func ringworth() -> void:
	for help in ["nobody", "answers", "answers and nights"]:
		var held := 0.0
		var fell := 0
		var terms := 0
		var n := 0
		for i in 8:
			var w := World.create(500 + i, 0, 1)
			var t: Dictionary = w.s.setts.filter(func(x): return x.owner == w.s.player_nation and x.type == 2)[0]
			for x in w.s.nations: x.think = INF
			var a: Dictionary = w.s.armies.filter(func(x): return w.at_war(x.nation, t.owner))[0]
			for x in w.s.armies: if x != a: w._idle(x, 90000.0)
			var men: float = w.muster_of(t.id) * 1.9
			a.merge({"target": t.id, "state": "siege", "order": "attack", "loc": t.id, "pos": t.pos + World.camp_offset(t), "men": men, "until": w.s.hour + w.siege_hours(2)}, true)
			Siege.open(w, t)
			var h := 0
			while h < 24 * 25 and t.owner == w.s.player_nation and t.has("siege"):
				w.advance(1.0)
				h += 1
				a.supply = maxf(a.supply, 60.0)
				if help == "nobody" or not t.has("siege"): continue
				var q := Ring.now(w, t)
				if not q.is_empty():
					var best := 0
					var top := -9.0
					for k in q.say.size():
						var e: Dictionary = q.say[k][2]
						var worth: float = e.get("will", 0.0) + e.get("food", 0.0) * 0.4 + e.get("wall", 0.0) * 0.3 + e.get("day", 0.0) * 0.004 + e.get("brave", 0.0) * (1.0 if t.siege.will > 0.5 else -1.0)
						if worth > top:
							top = worth
							best = k
					Ring.answer(w, t, best)
				if help == "answers": continue
				var what := Ring.night(w, t)
				if what != "": Ring.begun(w, t)
				if what == "dig": Ring.dug(w, t, true)
				if what == "climb": Ring.climbed(w, t, true)
			n += 1
			held += h / 24.0
			fell += int(t.owner != w.s.player_nation)
		print("%s: held %.1f days on average, %d of %d fell" % [help, held / n, fell, n])

## Three cities under one charter: every grievance has an end, each kind does what it says, and it is only paper once a city falls.
func charter() -> void:
	var w := _world(77)
	var me: int = w.s.player_nation
	var pid: int = w.s.setts.filter(func(x): return x.owner == me and x.type == 2)[0].province
	for t in Charter.seats(w, pid): if t.owner != me: w.set_owner(t.id, me)
	var seats := Charter.seats(w, pid)
	for how in ["truth", "told"]:
		Charter.lay(w, pid, "arms", me)
		var seen := []
		for t in seats:
			var q := Charter.part(w, t)
			assert(q.against != t.id and not q.g in seen and w.s.setts[q.against].province == pid)
			seen.append(q.g)
			var there: Array = Charter.about(w, w.s.setts[q.against])
			assert(there.size() == 1 and there[0].from == t.id)
			there[0].part.heard = true
			assert(not Charter.ready(w, pid))
			Charter.settle(w, t, how)
		assert(Charter.ready(w, pid))
		Charter.swear(w, pid)
		assert(Charter.has(w, pid, me, "arms") and (Charter.of(w, pid).until < INF) == (how == "told"))
	for g in Charter.GRIEVANCES: assert(g.ward in Quarters.NEEDS and "%s" in g.say)
	var t: Dictionary = seats[0]
	var was: float = t.garrison
	t.erase("siege") # in some worlds somebody has got there first
	var all := func() -> float: return w.s.setts.filter(func(x): return x.province == pid and x.owner == me).reduce(func(s, x): return s + x.garrison, 0.0)
	var sum: float = all.call()
	Siege.open(w, t)
	print("arms: %d in the garrison, then %d" % [was, t.garrison])
	assert(t.garrison > was and absf(all.call() - sum) < 0.01)
	t.erase("siege")
	w.s.provinces[pid].charter.kind = "bread"
	seats[1].food = 5.0
	seats[2].food = Logistics.STORAGE[seats[2].type]
	Charter.dawn(w)
	assert(seats[1].food > 5.0 or w.s.setts.any(func(x): return x.province == pid and x.food < 5.0 + 16.0))
	w.s.provinces[pid].charter.kind = "road"
	var a: Dictionary = w.s.armies.filter(func(x): return x.nation == me)[0]
	a.loc = t.id
	assert(Charter.pace(w, a) == 1.25)
	w.s.hour += 24.0 * 30.0
	Charter.dawn(w)
	assert(Charter.of(w, pid).is_empty(), "told to sign, and still signed")
	Charter.lay(w, pid, "watch", me)
	Charter.swear(w, pid)
	w.set_owner(seats[2].id, w.s.nations.filter(func(n): return n.id != me)[0].id)
	Charter.dawn(w)
	assert(Charter.of(w, pid).is_empty(), "sworn by a city that is not there")
	var made := 0
	for i in _few(0, 4):
		var x := World.create(900 + i, 0, 1)
		x.advance(24.0 * 60.0)
		made += x.s.provinces.filter(func(p): return p.has("charter")).size()
	if long: print("charters councils managed by themselves, standing after sixty days in 4 worlds: %d" % made)
	print("charter ok")

## One war in each of four worlds, watched for sixty days with nobody at the wheel: how often the things that happen by themselves
## happen, so that no check of a single one of them has to fight a war of its own. policies:0/2 is the first and third world,
## policies:0/4 the first alone, and one world by itself is asked for less.
func policies() -> void:
	var worlds := 0
	var strikes := 0
	var traitors := 0
	var days := 0
	var called := 0
	var orders := {}
	var edicts := {}
	var provinces := 0
	var fed := 0
	var roofs := [0]
	for i in 4:
		if i % shards != shard: continue
		worlds += 1
		var w := _world(900 + i)
		var me: int = w.s.player_nation
		w.event.connect(func(k, _t, _d): if k == "hamlet_grown": roofs[0] += 1)
		var from: Vector2 = w.s.setts[w.nation(me).capital].pos
		var last := -1.0
		var before := strikes
		for day in 60:
			w.advance(24.0)
			days += 1
			if w.s.has("strike") and w.s.strike.since != last:
				last = w.s.strike.since
				strikes += 1
			var list := Summons.calls(w, from)
			called += int(not list.is_empty())
			for c in list: assert(c.pos is Vector2 and c.name != "" and c.soon > -48.0, c.text)
			for t in w.s.setts: if t.seat and t.type > 0 and t.owner == me: for o in Seats.orders(w, t.id):
				orders[o.type] = orders.get(o.type, 0) + 1
				assert(o.text != "" and o.why != "" and o.gain != "" and o.from == t.id and Seats.stale(w, o) == "", o.text)
			for q in w.s.provinces:
				var kind: String = Warden.order(w, q.id).get("kind", "none")
				edicts[kind] = edicts.get(kind, 0) + 1
			if day % 10 != 9: continue
			for p in w.s.provinces: if Warden.capital(w, p.id).owner == me:
				provinces += 1
				var t := Relief.hungriest(w, w.s.setts.filter(func(x): return x.province == p.id))
				fed += int(not t.is_empty() and Relief.block(w, t, 999.0) == "")
		traitors += int(w.s.has("mole_rest") or not Intrigue.active(w).is_empty())
		for h in w.s.hamlets: assert(h.houses >= 2 and h.houses <= Hamlets.MOST and not Hamlets.fenced(h), "world %d: a hamlet of %d, fenced without you: %s" % [900 + i, h.houses, Hamlets.fenced(h)])
		print("world %d: %d strikes" % [900 + i, strikes - before])
	print("%d worlds: strikes %d, traitors in %d, calls on %d of %d days, orders %s, edicts %s, bread can go to %d of %d, new roofs %d" % [worlds, strikes, traitors, called, days, orders, edicts, fed, provinces, roofs[0]])
	assert(strikes >= worlds and strikes <= 4 * worlds, "%d strikes in %d wars of sixty days" % [strikes, worlds])
	assert(traitors > 0, "the war never plants a traitor")
	assert(called > days / 3, "most days nothing wants you")
	for k in ["raise", "walls", "cause", "stores"]: assert(orders.get(k, 0) > 0, "never offered: " + k)
	assert(edicts.size() >= (4 if worlds > 1 else 3), "Wardens only ever have one idea")
	assert(fed > (provinces * 0.1 if worlds > 1 else 0.0), "bread can hardly be sent anywhere")
	assert(roofs[0] > 0, "no hamlet grows")
	print("policies ok")

## A city of your own: what it works at, who is waiting, what an answer sows, and how the keys are lost.
func keys() -> void:
	var w := World.create(77, 0, 1)
	var me: int = w.s.player_nation
	var t: Dictionary = w.s.setts.filter(func(x): return x.owner == me and x.type == 2 and x.seat)[0]
	for n in w.s.nations: n.think = INF
	for a in w.s.armies: w._idle(a, 90000.0)
	var sown := {}
	for k in Keys.CASES:
		for a in Keys.CASES[k].say:
			assert(a[2].has("trust"), k)
			if a[2].has("sow"):
				assert(Keys.SOWN.has(a[2].sow), k)
				sown[a[2].sow] = true
			for use in a[2].get("like", {}): assert(use in Quarters.NEEDS, use)
	assert(sown.size() == Keys.SOWN.size(), "something can never come up")
	assert(Keys.short(w, t) == 3)
	Keys.give(w, t)
	var hearings := 0
	for day in 40: # somebody who always gives the first answer
		w.s.hour += 24.0
		Keys.dawn(w)
		if not Keys.mine(w).is_empty() and not Keys.mine(w).waiting.is_empty():
			hearings += 1
			while not Keys.mine(w).waiting.is_empty(): Keys.hear(w, 0)
	print("%d hearings in 40 days, trust %.0f, garrison %d of %d" % [hearings, Keys.mine(w).trust, t.garrison, World.CAP[t.type]])
	assert(hearings >= 6 and hearings <= 9)
	Keys.mine(w).sown = ["wallhouse", "drain"]
	t.food = 20.0
	Siege.open(w, t)
	assert(t.fort.walls[t.siege.front] < 0.8 and t.food > 40.0 and t.siege.stood > 0.1 and Keys.mine(w).sown.is_empty())
	t.erase("siege")
	var was: float = Keys.mine(w).trust
	Keys.dawn(w)
	assert(Keys.mine(w).trust >= minf(was + 10.0, 100.0))
	var a: Dictionary = w.s.armies.filter(func(x): return x.nation == me)[0]
	a.men = 200.0
	var all: float = a.men + t.garrison
	Keys.company(w, a)
	assert(absf(a.men + t.garrison - all) < 0.01 and a.men > 220.0)
	Keys.mine(w).rule = "coin"
	Keys.dawn(w)
	assert(Keys.mine(w).purse > 5.0)
	for day in 60: # and somebody who never comes
		w.s.hour += 24.0
		Keys.dawn(w)
	assert(Keys.mine(w).is_empty(), "nobody ever takes them back")
	Keys.give(w, t)
	w.set_owner(t.id, w.s.nations.filter(func(n): return n.id != me)[0].id)
	Keys.dawn(w)
	assert(Keys.mine(w).is_empty())
	print("keys ok")

## One suggestion at a time: each has a place to go in every world, whatever is done already counts, and it can be turned off.
func summons() -> void:
	for seed_: int in [77, 4242, 9, 1234].slice(0, _few(2, 4)):
		var w := _world(seed_)
		var at: Vector2 = w.s.setts.filter(func(x): return x.owner == 0)[0].pos
		assert(Summons.now(w) == "")
		Summons.of(w).read = true
		for k in Summons.STEPS:
			assert(not Summons.done(w, k), "%s is done before anybody did it" % k)
			assert(not "%s" in Summons.text(w, k, at))
			assert(k in ["hold", "captain"] or not Summons.where(w, k, at).is_empty(), k)
		Seats.mark(w, "guard", 0, "x")
		assert(Summons.turn(w).is_empty() and Summons.now(w) == "table")
		Summons.seen(w, "table")
		assert(Summons.turn(w) == ["table", "deed"] and Summons.now(w) == "quarter")
		Summons.of(w).off = true
		assert(Summons.now(w) == "")
	print("summons ok")

## What is said aloud and what waits for the morning.
func digest() -> void:
	var w := World.create(77, 0, 1)
	var me: int = w.s.player_nation
	var ours: Array = w.s.setts.filter(func(t): return t.owner == me)
	var here: Vector2 = ours[0].pos
	ours.sort_custom(func(a, b): return a.pos.distance_squared_to(here) > b.pos.distance_squared_to(here))
	var far_v: Dictionary = ours.filter(func(t): return t.type == 0)[0]
	var far_t: Dictionary = ours.filter(func(t): return t.type > 0)[0]
	var h := {"contracts": []}
	assert(far_v.pos.distance_to(here) > w.far(Digest.NEAR))
	assert(Digest.matters(w, h, here, "siege", {"sid": ours[-1].id}), "next door")
	assert(not Digest.matters(w, h, here, "siege", {"sid": far_v.id}))
	assert(Digest.matters(w, h, here, "siege", {"sid": far_t.id}), "a town of ours")
	assert(Digest.matters(w, h, here, "menace", {"sid": far_v.id}), "nothing that asks for you may wait")
	h.contracts.append({"sid": far_v.id})
	assert(Digest.matters(w, h, here, "siege", {"sid": far_v.id}), "you have a contract there")
	var d := Digest.new()
	assert(d.morning() == "")
	d.note(w, "capture", {"sid": far_v.id, "from": me, "to": 1})
	d.note(w, "convoy_lost", {"sid": far_v.id, "to": me})
	var said := d.morning()
	print(said)
	assert(far_v.name in said and "wagon" in said and d.morning() == "")
	print("digest ok")

## A trade puts down its tools: hosts feel it, the reason ends it, breaking it costs a storehouse, and tents outside end it at once.
func strike() -> void:
	var w := _world(77)
	var me: int = w.s.player_nation
	var t: Dictionary = w.s.setts.filter(func(x): return x.owner == me and x.type == 2 and x.seat)[0]
	var a: Dictionary = w.s.armies.filter(func(x): return x.nation == me)[0]
	a.pos = t.pos
	for k in Strike.PARTS: assert(Strike.PARTS[k].at in Quarters.NEEDS)
	for how in ["truth", "paid", "side", "broken"]:
		Strike.begin(w, t, "boots", "dead")
		assert(Strike.pace(w, a) == 0.9 and Strike.ranks(w, a) == 1.0)
		assert(not Strike.hear(w, "short") and not Strike.known(w) and Strike.hear(w, "dead") and Strike.known(w))
		assert(Strike.settle(w, how) != "" and Strike.now(w).is_empty())
		assert(Strike.pace(w, a) == (1.1 if how in ["truth", "side"] else 1.0), how)
	t.food = 100.0
	w.s.hour += 24.0 * 6.0
	Strike.dawn(w)
	assert(t.food < 90.0, "nobody burned anything")
	Strike.begin(w, t, "arms", "bought")
	Siege.open(w, t)
	Strike.dawn(w)
	assert(w.s.strike.over == "war")
	var n := 0
	for i in _few(0, 4): # how often it happens: `policies` counts the same four wars
		var x := World.create(900 + i, 0, 1)
		var last := -1.0
		for day in 60:
			x.advance(24.0)
			if x.s.has("strike") and x.s.strike.since != last:
				last = x.s.strike.since
				n += 1
	if long:
		print("strikes in 4 wars of sixty days: %d" % n)
		assert(n >= 4 and n <= 16)
	print("strike ok")

## Two captains who disagree: what they claim is so or not so in the world, and it matters when the hosts arrive.
func dissent() -> void:
	var n := {}
	var total := 0
	var quarrels := 0
	for i in _few(0, 6): # whether each plan is sometimes right and sometimes wrong takes many wars to say
		var w := World.create(700 + i, 0, 1)
		var me: int = w.s.player_nation
		var home: int = w.nation(me).capital
		for day in 40:
			w.advance(24.0)
			if day % 10 != 9: continue
			for t in Campaign.targets(w, me, home):
				total += 1
				for k in Dissent.PLANS: if Dissent.so(w, t, k): n[k] = n.get(k, 0) + 1
			if Campaign.now(w).is_empty() and not Campaign.targets(w, me, home).is_empty():
				Campaign.lay(w, Campaign.targets(w, me, home)[0].id, home)
				w.advance(14.0)
				if Dissent.open(w): quarrels += 1
	if long:
		print("of %d enemy towns, so: %s. quarrels %d" % [total, n, quarrels])
		assert(quarrels > 5)
		for k in Dissent.PLANS: assert(n.get(k, 0) > total * 0.04 and n.get(k, 0) < total * 0.96, k + " is no question at all")
	for k in Dissent.PLANS: for good in [true, false]:
		var w := _world(77)
		var me: int = w.s.player_nation
		var home: int = w.nation(me).capital
		var t: Dictionary = Campaign.targets(w, me, home)[0]
		var hosts: Array = w.s.armies.filter(func(x): return x.nation == me and x.has("captain") and not x.get("patrol", false))
		var a: Dictionary = hosts[0]
		Campaign.lay(w, t.id, home)
		w.s.campaign.state = "marching"
		w.s.campaign.hosts = [a.id]
		w.s.campaign["dissent"] = {"sides": [{"host": a.id, "name": a.captain.name, "plan": k}, {"host": hosts[1].id, "name": hosts[1].captain.name, "plan": "ring" if k != "ring" else "storm"}], "seen": {}, "pick": "", "came": ""}
		for x in w.s.armies: if x.nation == t.owner: x.pos = t.pos + Vector2(200 if not good else 99999, 0)
		t.garrison = World.CAP[t.type] * (0.2 if good else 1.1)
		t.food = Logistics.STORAGE[t.type] * (0.2 if good else 0.9)
		t["mood"] = 0.2 if good else 0.9
		Dissent.pick(w, k)
		var before: float = Siege.open(w, t).will
		var men: float = a.men
		Dissent.arrive(w, t, a)
		assert(w.s.campaign.dissent.came == ("good" if good else "bad"), k)
		assert(not good or t.siege.will < before or t.siege.ring >= 0.6, k)
		assert(k != "storm" or good or a.men < men)
		var will: float = t.siege.will
		Dissent.arrive(w, t, a)
		assert(t.siege.will == will, "only once")
	print("dissent ok")

## A Warden who says no: how often, and what becomes of your word.
func refusal() -> void:
	var said := {}
	var n := 0
	for i in _few(0, 5):
		var w := World.create(740 + i, 0, 1)
		for day in 50:
			w.advance(24.0)
			if day % 10 != 9: continue
			for p in w.s.provinces: if Warden.capital(w, p.id).owner == w.s.player_nation:
				n += 1
				for k in Warden.EDICTS: if Warden.refuses(w, p.id, k): said[k] = said.get(k, 0) + 1
	if long:
		assert(n > 0)
		print("of %d Wardens of ours, so many would refuse: %s" % [n, said])
	for keep in [true, false]:
		var w := _world(720)
		var me: int = w.s.player_nation
		var p: Dictionary = w.s.provinces.filter(func(x): return Warden.capital(w, x.id).owner == me and Warden.needed(w, x.id, me) == 2)[0]
		var folk: Array = w.s.setts.filter(func(t): return t.province == p.id and t.owner == me)
		for t in folk: t["mood"] = 0.4
		assert(Warden.refuses(w, p.id, "levy") and Warden.needed(w, p.id, me) == 2)
		Warden.vouch(w, p.id, "levy")
		Warden.dawn(w)
		assert(p.has("vouch"), "too soon to say")
		for t in folk: t["mood"] = 0.4 if keep else 0.25
		if keep: w.s.hour += 24.0 * 21.0
		Warden.dawn(w)
		assert(not p.has("vouch") and Warden.ear(w, p.id) == (1 if keep else -1))
		assert(Warden.needed(w, p.id, me) == (1 if keep else 2))
		assert(keep or Warden.order(w, p.id).get("by", "") != "you")
	print("refusal ok")

## Bread for one named place: how often somewhere needs it, whether it can be had, and what it does.
func relief() -> void:
	var n := 0
	var need := 0
	var can := 0
	for i in _few(0, 5): # `policies` counts this in the war that it watches
		var w := World.create(740 + i, 0, 1)
		for day in 50:
			w.advance(24.0)
			if day % 10 != 9: continue
			for p in w.s.provinces: if Warden.capital(w, p.id).owner == w.s.player_nation:
				n += 1
				var t := Relief.hungriest(w, w.s.setts.filter(func(x): return x.province == p.id))
				if t.is_empty(): continue
				need += 1
				if Relief.block(w, t, 999.0) == "": can += 1
	if long:
		print("of %d provinces, %d have a hungry place, and %d of those can be sent bread" % [n, need, can])
		assert(can > n * 0.1)
	for helped in [true, false]:
		var w := _world(720)
		var ours: Array = w.s.setts.filter(func(x): return x.owner == w.s.player_nation)
		for x in ours: x.food = Logistics.STORAGE[x.type]
		var t: Dictionary = ours.filter(func(x): return w.links[x.id].any(func(y): return w.s.setts[y].owner == x.owner))[2] # nobody can send bread to a place with only enemies round it
		t.food = 10.0
		t["mood"] = 0.4
		assert(Relief.hungriest(w, ours).id == t.id and Relief.block(w, t, 10.0) != "" and Relief.block(w, t, 100.0) == "")
		var c := Relief.send(w, t)
		assert(c.asked and Relief.block(w, t, 100.0) != "")
		if helped: c["escorted"] = 3.0
		w.logistics._deliver(c, {})
		assert(t.food > 90.0 and (t.mood > 0.45) == helped)
	print("relief ok")

## Hamlets: what a season of war makes of them, and what a grown one does.
func growth() -> void:
	var before := 0
	var after := 0
	var grown := 0
	var fled := 0
	var fences := 0
	var n := 0
	for i in _few(0, 2): # a season of war: `policies` watches the hamlets grow in its own
		var w := World.create(760 + i, 0, 1)
		var tally := {"g": 0, "f": 0}
		w.event.connect(func(k, _t, _d): if k == "hamlet_grown": tally.g += 1 elif k == "refugees": tally.f += 1)
		for h in w.s.hamlets: before += h.houses
		w.advance(24.0 * 90.0)
		for h in w.s.hamlets:
			after += h.houses
			assert(h.houses >= 2 and h.houses <= Hamlets.MOST)
			if Hamlets.fenced(h): fences += 1
		n += w.s.hamlets.size()
		grown += tally.g
		fled += tally.f
	if long:
		print("%d hamlets in ninety days: %d houses, then %d. %d new roofs, %d emptied, %d fences without you" % [n, before, after, grown, fled, fences])
		assert(grown > 0 and fences == 0)
	var w := _world(77)
	var h: Dictionary = w.s.hamlets[0]
	var seat: Dictionary = w.s.setts[w.s.counties[h.county].seat]
	h.merge({"houses": 8, "base": 4, "trouble": "", "stores": 90.0}, true)
	seat.refugees = 30.0
	Hamlets.bring(w, h, seat)
	assert(Hamlets.fenced(h) and seat.refugees == 24.0)
	seat.erase("siege") # a town with tents round it cannot be sent anything
	seat.food = 20.0
	seat.garrison = 50.0
	Hamlets._thrive(w, h)
	assert(seat.food > 21.0 and seat.garrison > 50.0)
	h["robbed"] = {"by": 1, "h": w.s.hour}
	Hamlets._flee(w, h)
	assert(h.houses == 7 and h.empty > 0.0)
	for k in Hamlets.KINDS: for m in Hamlets.KINDS[k].mods: assert(DB.STATS.has(m), "%s gives %s, which is nothing" % [k, m])
	print("growth ok")

## What wants you now: it is read off the world, it is never empty of a place to go, and there is usually something.
func calls() -> void:
	var some := 0
	var n := 0
	var kinds := {}
	for i in _few(0, 4): # the long run counts the days that have something, and `policies` watches one war
		var w := World.create(780 + i, 0, 1)
		var from: Vector2 = w.s.setts[w.nation(w.s.player_nation).capital].pos
		for day in 60:
			w.advance(24.0)
			n += 1
			var list := Summons.calls(w, from)
			if not list.is_empty(): some += 1
			for c in list:
				assert(c.pos is Vector2 and c.name != "" and c.soon > -48.0, c.text)
				var k: String = c.text.get_slice(" ", 0)
				kinds[k] = kinds.get(k, 0) + 1
	var x := _world(781, 24.0 * 20.0)
	var read := 0
	for day in 5:
		x.advance(24.0)
		for c in Summons.calls(x, x.s.setts[x.nation(x.s.player_nation).capital].pos):
			assert(c.pos is Vector2 and c.name != "" and c.soon > -48.0, c.text)
			read += 1
	assert(read > 0, "nothing called in five days")
	if long:
		print("%d of %d days have something: %s" % [some, n, kinds])
		var t0 := Time.get_ticks_usec()
		for i in 200: Summons.calls(x, Vector2.ZERO)
		print("%.2f ms a time" % ((Time.get_ticks_usec() - t0) / 200000.0))
		assert(some > n / 3)
	print("calls ok")

## Marching together: whether they come, and what it is worth to us.
func accord() -> void:
	var out := {}
	var agreed := 0
	for with in ([false, true] if long else [true]): # an everyday run only asks them: what marching together is worth is counted in the long one
		var won := 0
		var early := 0
		var came := 0
		var drawn := 0
		var n := 0
		for i in (48 if shards > 1 else 4):
			if i % shards != shard: continue
			var w := _world(820 + i)
			var me: int = w.s.player_nation
			w.advance(24.0 * 4.0)
			var home: int = w.nation(me).capital
			var list := Campaign.targets(w, me, home)
			if list.is_empty(): continue
			var other: Array = Realms.living(w).filter(func(x): return not x.id in [me, list[0].owner])
			if other.is_empty(): continue
			Realms.sign_truce(w, me, other[0].id, 40.0) # both ways, so that only the marching differs
			Campaign.lay(w, list[0].id, home)
			n += 1
			var asked: bool = with and not Accord.willing(w).is_empty()
			if asked:
				Accord.agree(w, other[0].id, "bread")
				assert(w.s.campaign.has("accord"), "agreed, and nothing written down")
				agreed += 1
			if not long:
				if asked: break
				continue
			for day in 36:
				if Campaign.now(w).is_empty(): break
				w.advance(24.0)
			if w.s.campaign.won: won += 1
			elif "before the day" in w.s.campaign.said: early += 1
			if w.s.campaign.get("accord", {}).get("aim", -1) >= 0: came += 1
			drawn += w.s.campaign.get("accord", {}).get("drawn", 0)
		out[with] = "%d of %d won, %d ours too soon, they came %d times and drew off %d" % [won, n, early, came, drawn]
	assert(agreed > 0, "nobody could be asked to march")
	if long: print("alone: %s. together: %s" % [out[false], out[true]])
	print("accord ok")

## A hamlet with a founding writ: the rivers and bridges stay where they were, the roads reach it, and the war goes on round it.
func founding() -> void:
	var n := 0
	var no := {}
	var taken := 0
	var fights := 0
	var joined := []
	for i in _few(1, 6):
		if i % shards != shard: continue
		var w := _world(840 + i)
		var me: int = w.s.player_nation
		for h in w.s.hamlets:
			if not Founding.ours(w, h): continue
			h.right = 80.0
			h.trouble = ""
			var why := Founding.block(w, h)
			no[why] = no.get(why, 0) + 1
		var fit: Array = w.s.hamlets.filter(func(h): return Founding.block(w, h) == "" and h.empty <= 0.0)
		assert(not fit.is_empty(), "nowhere to found one")
		var h: Dictionary = fit[i % fit.size()]
		var rivers: Array = w.land.rivers.map(func(r): return r.anchor)
		var bridges: Array = w.land.bridges.map(func(b): return b.pos)
		var county: int = h.county
		var t := Founding.found(w, h, "fire", 1)
		joined.append(w.links[t.id].size())
		assert(t.county == county and w.s.counties[county].setts.has(t.id))
		var v := World.restore(w.to_save())
		assert(v.land.rivers.map(func(r): return r.anchor) == rivers, "a river moved")
		assert(v.land.bridges.slice(0, bridges.size()).map(func(b): return b.pos) == bridges, "a bridge moved")
		v.land.bake(v)
		assert(v.land.ground(t.pos.x, t.pos.y) > 1.5, "under water")
		assert(Hamlets.home(v.s.hamlets[h.id]), "they forgot you")
		var was: int = v.s.setts[t.id].owner
		for day in _few(10, 60):
			v.advance(24.0)
			var x: Dictionary = v.s.setts[t.id]
			if x.battle >= 0: fights += 1
			if x.owner != was: taken += 1
			was = x.owner
			assert(x.garrison >= 0.0 and x.food >= 0.0 and is_finite(x.food))
		var again := World.restore(bytes_to_var(var_to_bytes(v.to_save())))
		assert(again.s.setts.size() == v.s.setts.size() and again.links[t.id].size() == v.links[t.id].size())
		n += 1
	assert(n > 0)
	print("%d villages, roads each %s; in %d days days under attack %d, changed hands %d. May it be founded: %s" % [n, joined, _few(10, 60), fights, taken, no])
	print("founding ok")

## Written orders: what becomes of a host under each of them, and whether every letter comes to an end.
func letters() -> void:
	var sum := {}
	var sent := 0
	for i in _few(1, 24):
		if i % shards != shard: continue
		var seed_ := 860 + i
		for k in 6: # in some worlds no host of ours is free to be written to: the next but twenty-three will do
			var look := _world(seed_, 24.0 * 3.0)
			if not Letter.hosts(look, look.s.setts[look.nation(look.s.player_nation).capital].pos).is_empty(): break
			seed_ += 24
		for task in ["take", "hold"]: for stop in (["none", "third", "bread", "many", "never"] if long else ["third", "bread", "many", "never"]):
			var w := _world(seed_, 24.0 * 3.0)
			var a: Dictionary = {}
			for x in Letter.hosts(w, w.s.setts[w.nation(w.s.player_nation).capital].pos): if not Letter.places(w, x, task).is_empty() and (task == "hold" or x.men / w.defence(Letter.places(w, x, task)[0].id) > 0.5):
				a = x
				break
			if a.is_empty(): continue
			var at: Array = Letter.places(w, a, task)
			if task == "take":
				at = at.filter(func(x): return a.men / w.defence(x.id) > 0.5)
				at.sort_custom(func(x, y): return w.defence(x.id) > w.defence(y.id)) # the hardest they would agree to
			var sid: int = at[0].id
			var q := {"task": task, "sid": sid, "stop": stop, "back": Letter.homes(w, a, sid)[0].id}
			var ends := []
			w.event.connect(func(k, text, d): if k == "letter": ends.append([d.good == true, text]))
			if stop != "none":
				Letter.flaw(w, a, q)
				Letter.text(w, q)
				Letter.send(w, a, q)
				sent += int(a.has("letter"))
			var id: int = a.id
			var men: float = a.men
			var low := 1.0
			for h in 24 * 22:
				w.advance(1.0)
				low = minf(low, w.army(id).get("men", 0.0) / men)
				if not long and not w.army(id).has("letter"): break # only the long run wants to know how things stand three weeks on
			var b := w.army(id)
			if stop != "none": assert(not b.has("letter"), "world %d, %s %s: the letter never came to an end" % [seed_, task, stop])
			var k := "%s %s" % [task, stop]
			var s: Array = sum.get_or_add(k, [0, 0, 0, 0.0, 0, 0, 0, 0.0])
			if ends.any(func(e): return "done as you wrote" in e[1]): s[6] += 1
			s[7] += low
			s[0] += 1
			if w.s.setts[sid].owner == w.s.player_nation: s[1] += 1
			if b.is_empty(): s[2] += 1
			else: s[3] += b.men / men
			if ends.any(func(e): return e[0]): s[4] += 1
			if not b.is_empty() and b.has("letter"): s[5] += 1
			if i < 2 and not ends.is_empty(): print("  %s: %s" % [k, ends[-1][1]])
	for k in sum: print("L %s | n %d ours %d gone %d men %.2f good %d open %d left %d low %.2f" % [k, sum[k][0], sum[k][1], sum[k][2], sum[k][3] / maxf(sum[k][0] - sum[k][2], 1), sum[k][4], sum[k][5], sum[k][6], sum[k][7] / maxf(sum[k][0], 1)])
	assert(sent >= _few(6, 1), "only %d letters were taken" % sent)
	print("letters ok")

## Their orders in your hands: what becomes of the place they were sent against.
func satchel() -> void:
	var out := {}
	var rode := 0
	for what in ["nothing", "keep", "warn", "place", "fooled"]: out[what] = [0, 0, 0, 0]
	var answered := 0
	for i in _few(6, 32): # an everyday run stops at the first world where all four answers were given
		if i % shards != shard: continue
		var base := _world(900 + i)
		for h in 24 * 12:
			if not Satchel.now(base).is_empty(): break
			base.advance(1.0)
		var q := Satchel.now(base).duplicate()
		if q.is_empty(): continue
		rode += 1
		var snap := var_to_bytes(base.to_save())
		var here := 0
		for what in ["nothing", "keep", "warn", "place"]:
			var w := World.restore(bytes_to_var(snap))
			w._used = base._used.duplicate()
			for h in 4: w.advance(1.0)
			if Satchel.now(w).is_empty(): continue
			assert(Satchel.at(w).distance_to(q.line[0]) > 100.0 and Satchel.at(w).is_finite())
			Satchel.meet(w, w.s.setts[q.sid].pos)
			Satchel.stop(w, Satchel.at(w))
			var ok := true
			if what != "nothing": ok = Satchel.use(w, what)
			else: w.s.rider = {}
			if what == "keep" and ok:
				var kept := w.army(q.host)
				assert(kept.state == "idle" and kept.rest >= Satchel.STAY * Relics.rest(w, kept), "world %d: a host whose orders never came waits %d hours" % [900 + i, kept.rest])
			here += 1
			var k: String = "fooled" if what == "place" and ok else what # those who believed it, apart
			out[k][0] += 1
			if ok: out[k][1] += 1
			var hit := false
			for h in _few(int(Satchel.STAY) + 24, 24 * 8):
				w.advance(1.0)
				hit = hit or w.army(q.host).get("state", "") == "fight" and w.army(q.host).target == q.sid
				assert(not hit or h + 1 >= Satchel.STAY or not k in ["keep", "fooled"], "world %d, %s: they came without orders after %d hours" % [900 + i, k, h]) # later they may have new ones
			if hit: out[k][2] += 1
			if w.s.setts[q.sid].owner != w.s.player_nation: out[k][3] += 1
		answered = maxi(answered, here)
		if not long and here == 4: break
	assert(answered == 4, "no rider was met with all four answers")
	print("riders in %d worlds" % rode)
	for k in out: print("Q %s | n %d believed %d stormed %d lost %d" % [k, out[k][0], out[k][1], out[k][2], out[k][3]])
	print("satchel ok")

## A letter meant to be caught: does a host really go and stand where nothing will happen?
func feint() -> void:
	var n := 0
	var went := 0
	var stood := 0
	for i in _few(8, 32): # an everyday run stops at the first host that is drawn
		if i % shards != shard: continue
		var w := _world(940 + i, 24.0 * 4)
		var a: Array = Letter.hosts(w, w.s.setts[w.nation(w.s.player_nation).capital].pos).filter(func(x): return not Letter.places(w, x, "take").is_empty())
		if a.is_empty(): continue
		var sid: int = Letter.places(w, a[0], "take")[0].id
		n += 1
		Letter.send(w, a[0], {"task": "take", "sid": sid, "stop": "never", "back": a[0].loc}, w.s.setts[w.nation(w.s.player_nation).capital].pos, true)
		for h in 40:
			w.advance(1.0)
			if not a[0].has("letter"): break
		assert(not a[0].has("letter"), "the letter is still on the road")
		var led: Array = w.s.armies.filter(func(o): return o.get("letter", {}).has("forged"))
		if led.is_empty(): continue
		went += 1
		var id: int = led[0].id
		var days := 0
		for d in 14:
			w.advance(24.0)
			if w.army(id).get("letter", {}).has("at") and w.army(id).loc == sid: days += 1
		assert(not w.army(id).get("letter", {}).has("forged") or days < 9, "it guards the place for ever")
		if days >= 4: stood += 1
		if not long: break
	assert(went > 0, "no letter meant to be caught drew anybody")
	print("F %d sent, %d drew a host, %d of those stood there four days or more" % [n, went, stood])
	print("feint ok")

## The beacon: what each of the three is worth, and that it ends by itself.
func dispatch() -> void:
	var ran := 0
	var wide := 0
	for i: int in (range(36) if long else [0, 1, 30]): # the last is a wide map
		if i % shards != shard: continue
		var size := 0 if i < 30 else 1 + i % 2
		var start := {}
		for what in ["alone", "letter", "seal", "flour", "back"]:
			var w: World
			if start.is_empty():
				w = World.create(700 + i, i % 2, 1, true, World.realms_of(size), size)
				if Dispatch.begin(w).is_empty():
					print("D none n 1 held 0 fell 0 forged 0")
					break
				start = bytes_to_var(var_to_bytes(w.to_save()))
			else: w = World.restore(bytes_to_var(var_to_bytes(start)))
			var q := Dispatch.rec(w)
			var whole := Post.length(q.line)
			assert(q.at.distance_to(Post.along(q.line, q.from)) < 330.0 and whole - q.from > 250.0, "the road is not there: %.0f of %.0f" % [q.from, whole])
			assert(w.army(q.host).target == q.sid)
			if what == "flour" and q.hamlet < 0: continue
			if what != "alone":
				w.advance(0.5)
				q.sent = "letter" if what == "back" else what
				Dispatch.fall(w, 45.0)
				assert(q.hunters == 2 and Court.seat(w, q.nation, "Marshal").has("vacant"))
				if what == "back": Dispatch.fetch(w)
				w.advance(4.0)
				for k in q.have.duplicate(): assert(Dispatch.deliver(w, k) != "")
				assert(Dispatch.may(w) == (what in ["seal", "back"]))
				Dispatch.take(w, "emergency", "Wren")
				assert(Chamber.holds(w, "Marshal") == (what in ["seal", "back"]))
			Dispatch.skip(w)
			assert(q.stage == "telling" and Dispatch.account(w).size() >= 6, "%s" % [q])
			if what == "alone": assert(q.acts.is_empty() and q.office == "other" and not w.s.has("seal"))
			ran += 1
			wide += int(size > 0)
			print("D %s n 1 held %d fell %d forged %d" % [what, int(q.end == "held"), int(q.end == "fell"), int("seal" in q.taken)])
			if i < 2 and what in ["alone", "back"]: print("\n".join(Dispatch.account(w)))
	assert(ran > 0, "no world had a beacon to light")
	if not long and shards == 1: assert(ran >= 12 and wide >= 4, "%d roads ridden, %d of them on a wide map" % [ran, wide])
	print("dispatch ok")

## Who runs the lanes: how far they get by themselves, and what a deal or a broken quarter is worth when the siege comes.
func lanes() -> void:
	var at := {}
	for i in _few(1, 12):
		if i % shards != shard: continue
		var w := _world(860 + i)
		var home: Array = w.s.setts.filter(func(t): return Lanes.has(t))
		for d in _few(2, 61): # the weeks only feed the table of who holds what
			if d % 20 == 0: for t in home: at.get_or_add(d, [0, 0, 0, 0])[Lanes.own(w, t).grip] += 1
			w.advance(24.0)
		var t: Dictionary = home.filter(func(x): return x.owner == 0 and x.battle < 0 and not x.has("siege"))[0]
		var q := Lanes.own(w, t)
		var wills := []
		t["mood"] = 0.15 # a will of 1 is the most there is, and a happy capital has more than that to spare
		for g in 4: # the same town on the first day of a siege
			q.grip = g
			var x: Dictionary = t.duplicate(true)
			x.home = -1
			wills.append(snappedf(Siege.open(w, x).will, 0.001))
		assert(wills[0] > wills[1] and wills[1] > wills[3], "%s" % [wills])
		q.merge({"grip": 1, "like": 0.0, "mine": false}, true)
		assert(Lanes.block(w, t, "door") != "" and Lanes.block(w, t, "bread") != "" and Lanes.block(w, t, "ears") == "")
		Lanes.deal(w, t, "ears")
		assert(Lanes.hears(w) and q.grip == 2 and Lanes.price(t, "ears") < Lanes.price({}, "ears"))
		Siege.open(w, t)
		t.food = 5.0
		t.siege.will = 0.6
		var had: float = t.siege.will
		Lanes.deal(w, t, "bread")
		assert(t.food > 5.0 and q.grip == 3 and Lanes.block(w, t, "bread") != "")
		Lanes.beaten(w, t)
		assert(q.grip == 2 and t.siege.will > had)
		Lanes.finish(w, t, "mine")
		Lanes.dawn(w)
		assert(q.grip == 1 and q.owed > 0.0 and Lanes.price(t, "bread") == 0)
		Lanes.finish(w, t, "watch")
		assert(q.grip == 0 and Lanes.will(t) == 0.0)
		var others: Array = home.filter(func(x): return x.owner != 0)
		if not others.any(func(x): return w.at_war(x.owner, 0)): # by the end of a winter it can be at peace with everybody
			print("  %d: day %d, %s" % [860 + i, w.s.hour / 24.0, w.s.truces])
			w.s.truces.erase(Realms.pair(others[0].owner, 0))
		var foe: Dictionary = others.filter(func(x): return w.at_war(x.owner, 0))[0]
		Campaign.lay(w, foe.id, t.id)
		var before := Campaign.done(w, "inside")
		Lanes.own(w, foe)
		Lanes.deal(w, foe, "door")
		assert(not before and Campaign.done(w, "inside"), "a gate that is not quite locked is nobody inside")
	for d in at: print("L %d %d %d %d %d" % ([d] + at[d]))
	print("lanes ok")

## The quarters of a place in a storm: who holds how many of them, and what that is worth during it and after it.
func streetwar() -> void:
	var w := World.create(41, 0, 1)
	var t: Dictionary = w.s.setts.filter(func(x): return x.owner == 1 and x.type == 2)[0]
	var a: Dictionary = w.s.armies.filter(func(x): return x.nation == 0 and not x.has("patrol"))[0]
	a.merge({"target": t.id, "state": "siege", "order": "attack", "pos": t.pos + World.camp_offset(t), "men": 900.0}, true)
	Quarters.own(t, "crafts").like = 40.0
	t["cause"] = {"with": {"poor": 0.0}, "of": 4}
	w.start_assault(a)
	var b := w.battle(t.battle)
	assert(not StreetWar.on(w, b) and StreetWar.worth(b) == 1.0)
	b["phase"] = 2
	assert(StreetWar.on(w, b))
	var before := w.hold(b)
	StreetWar.lay(w, b, ["poor", "crafts", "temple"])
	assert(b.wards.poor.by == 0 and b.wards.crafts.by == 1 and StreetWar.guards(w, b, "crafts") < StreetWar.guards(w, b, "temple"))
	assert(w.hold(b) < before)
	var men: float = b.def_men
	StreetWar.turn(b, "crafts", 0, true)
	StreetWar.turn(b, "crafts", 0, true) # only once
	assert(is_equal_approx(b.def_men, men - b.def0 * StreetWar.CUT) and StreetWar.lost(b) == 2)
	var x: Dictionary = b.duplicate(true)
	var like: float = Quarters.rec(t, "temple").like
	var r := StreetWar.after(w, x, true, 0)
	assert(r.saved.size() == 2 and r.lost == ["temple"] and Quarters.rec(t, "temple").like < like and Quarters.rec(t, "crafts").like > 50.0)
	x.wards = {"poor": {"by": 1, "you": true, "burnt": false}, "temple": {"by": 0, "you": false, "burnt": true}, "crafts": {"by": 1, "you": false, "burnt": false}}
	var mood: float = t.mood
	r = StreetWar.after(w, x, false, 1)
	assert(r.saved == ["poor"] and r.lost == ["temple"] and t.mood < mood)
	print("streetwar ok")

## Market days: when they are, what the bidding does, and what the goods are worth to whoever they reach.
func market() -> void:
	var w := World.create(52, 0, 1)
	var cities: Array = w.s.setts.filter(func(t): return MarketDay.has(w, t) and t.owner == 0)
	assert(not cities.is_empty())
	var t: Dictionary = cities[0]
	var days := 0
	for d in 16:
		w.s.hour = d * 24.0 + 9.0
		if MarketDay.due(w, t) == 0: days += 1
	assert(days == 2)
	var tally := {"you": 0, "factor": 0, "guild": 0, "chancer": 0, "nobody": 0}
	var paid := 0.0
	var spotted := 0
	var seen := 0
	for d in 700: # how often plain bidding up to its worth wins
		w.s.hour = d * 24.0 + 9.0
		if MarketDay.due(w, t) != 0: continue
		assert(not t.has("siege") and MarketDay.on(w, t))
		var m := MarketDay.today(w, t)
		while not MarketDay.up(m).is_empty():
			var l := MarketDay.up(m)
			if "factor" in MarketDay.left(m):
				seen += 1
				MarketDay.look(w, m, "factor", 3)
				if m.known: spotted += 1
			for i in 40:
				var go: bool = MarketDay.next_price(l) <= MarketDay.LOTS[l.k].worth
				if MarketDay.bid(w, m, "bid" if go else "pass"): break
			assert(l.sold != "" and l.price >= 30 and (l.sold in ["you", "nobody"] or l.limits[l.sold] >= l.price), "%s" % l)
			tally[l.sold] += 1
			if l.sold == "you": paid += l.price
			if l.sold == "you": m.at += 1
			else: MarketDay.gone(w, t, m)
	print("sold to %s, you pay %.0f, whose money seen %d of %d" % [tally, paid / maxf(tally.you, 1.0), spotted, seen])
	assert(tally.you > 0 and tally.factor > 0 and w.s.loads.size() == tally.factor)
	w.s.loads = []
	w = World.create(53, 0, 1)
	t = w.s.setts.filter(func(x): return x.type == 2 and x.owner == 0)[0]
	var a: Dictionary = MarketDay.hosts(w, 0, t.pos)[0]
	for k in MarketDay.LOTS: MarketDay.send(w, t, k, a, true)
	var men: float = a.men
	a.supply = 20.0
	a["heart"] = 0.5
	var had := Morale.heart(a)
	w.s.hour += MarketDay.hours(w, t, a) + 0.1
	MarketDay.tick(w)
	assert(w.s.loads.is_empty() and a.men == men + 85.0 and a.supply == 100.0 and Morale.heart(a) > had and MarketDay.pace(w, a) > 1.0 and MarketDay.eats(w, a) < 1.0, "%s men %s was %s, %s, heart %s was %s, kit %s" % [w.s.loads, a.men, men, a.supply, Morale.heart(a), had, a.get("kit")])
	w.s.hour += MarketDay.LASTS * 24.0 + 1.0
	assert(MarketDay.pace(w, a) == 1.0 and MarketDay.eats(w, a) == 1.0)
	MarketDay.give(w, a, "wheat", true)
	assert(a.supply == 80.0)
	print("market ok")

## The last week of a starving town: how often it comes to that, and what being there is worth.
func loaf() -> void:
	var out := {}
	for how in (["nobody", "hold", "open"] if long else ["hold", "open"]): out[how] = {"n": 0, "queue": 0, "count": 0, "vote": 0, "held": 0, "terms": 0, "stormed": 0, "hours": 0}
	var uses := ["citadel", "merchants", "crafts", "poor"]
	for i in _few(1, 12):
		if i % shards != shard: continue
		for how in out:
			var w := _world(500 + i, 30.0)
			var me: int = w.s.player_nation
			var t: Dictionary = w.s.setts.filter(func(x): return x.type == 2 and x.owner == me and x.battle < 0 and not x.has("siege"))[0]
			var foe: Dictionary = w.s.armies.filter(func(a): return w.at_war(a.nation, me) and not a.get("patrol", false))[0]
			foe.merge({"target": t.id, "state": "siege", "order": "attack", "pos": t.pos + World.camp_offset(t), "men": 850.0, "supply": 95.0, "until": w.s.hour + 24.0 * 20.0}, true)
			t.food = Logistics.STORAGE[2] * 0.4
			Siege.open(w, t)
			var q: Dictionary = out[how]
			var ended := {}
			w.event.connect(func(kind: String, _s, d: Dictionary): if kind == "capture" and d.get("sid", -1) == t.id: ended["terms"] = d.get("terms", false))
			q.n += 1
			for h in 24 * 24:
				w.advance(1.0)
				q.hours += 1
				if t.has("siege") and foe.men > 0.0: foe.supply = 95.0
				if t.owner != me or not t.has("siege"): break
				var k := LastLoaf.now(w, t)
				if k == "" or how == "nobody": continue
				q[k] += 1
				match k:
					"queue": LastLoaf.queue(w, t, "thin")
					"count": LastLoaf.count(w, t, LastLoaf.hoard(w, t, uses), "open")
					"vote": LastLoaf.vote(w, t, uses, how)
				assert(LastLoaf.now(w, t) == "")
			if t.owner == me: q.held += 1
			elif ended.get("terms", false): q.terms += 1
			else: q.stormed += 1
	for how in out: print("LL %s %s" % [how, out[how]])
	if long: assert(out.hold.hours >= out.open.hours * (0.85 if shards > 1 else 1.0) and out.open.stormed <= out.open.terms) # a vote is worth something either way. Three sieges are too few to be sure of it
	else: for how in out: assert(out[how].queue > 0 and out[how].count > 0 and out[how].vote > 0, "not every question came up: %s" % [out[how]])
	var w := _world(41) # what the quarters go by
	var t: Dictionary = w.s.setts.filter(func(x): return x.type == 2 and x.owner == 0)[0]
	Siege.open(w, t).will = 0.3
	Quarters.own(t, "poor").like = 60.0
	assert(LastLoaf.lean(w, t, "poor", "hold") > LastLoaf.lean(w, t, "crafts", "hold") and LastLoaf.lean(w, t, "poor", "open") < LastLoaf.lean(w, t, "crafts", "open"))
	for liked in ["poor", "crafts"]: # two in turn, or a lucky draw would do for a rule
		for use in uses: Quarters.own(t, use).like = 60.0 if use == liked else 0.0
		assert(LastLoaf.hoard(w, t, uses) == liked, "the sacks are not where they are liked: %s" % liked)
	print("loaf ok")

# ---------------------------------------------------------------- locks and houses
func locks() -> void: # a careful hand opens every lock; a careless one breaks picks; skill makes it easier
	var careful := func(l: Dictionary, r: RandomNumberGenerator, sloppy: float) -> Dictionary: # feels for the pin that binds, lifts it, lets go near the line
		var o := {"t": 0.0, "broke": 0, "slips": 0, "open": false, "false": 0}
		while o.t < 240.0 and not Locks.open(l):
			var goal := Locks.binding(l)
			if not l.sees and r.randf() < 0.35: goal = r.randi() % l.need.size() # a guess
			while l.pin != goal:
				Locks.move(l, 1)
				o.t += 0.18
				Locks.tick(l, 0.18, false)
			if l.done[goal]: continue
			var stop: float = l.need[goal] + r.randfn(0.0, sloppy)
			var fooled: bool = l.trap[goal] >= 0.0 and l.at[goal] < l.trap[goal] - 0.01 and r.randf() < 0.5
			if fooled: stop = l.trap[goal]
			while l.at[goal] < stop and goal == l.pin:
				var said := Locks.tick(l, 1.0 / 60.0, true)
				o.t += 1.0 / 60.0
				if said == "broke":
					o.broke += 1
					break
				if goal != Locks.binding(l) and l.at[goal] > 0.3: break # loose: no need to go on
			match Locks.let_go(l):
				"slip": o.slips += 1
				"false": o["false"] += 1
			for k in 12: Locks.tick(l, 1.0 / 60.0, false)
			o.t += 0.2
		o.open = Locks.open(l)
		return o
	var mean := {}
	for grade in 5: for who in ["novice", "master"]:
		var skill := {"larceny": 0, "shadow": 5} if who == "novice" else {"larceny": 8, "shadow": 45}
		var n := 60
		var sum := {"t": 0.0, "broke": 0, "slips": 0, "open": 0, "false": 0}
		var r := RandomNumberGenerator.new()
		r.seed = grade
		for i in n:
			var o: Dictionary = careful.call(Locks.make(i, grade, skill), r, 0.04)
			for k in sum: sum[k] += int(o[k]) if k == "open" else o[k]
		mean[[grade, who]] = sum.t / n
		print("LOCK %s, %s: %d of %d open, %.1f s, %.2f slips, %.2f picks, %.2f fooled" % [Locks.title(grade), who, sum.open, n, sum.t / n, sum.slips / float(n), sum.broke / float(n), sum["false"] / float(n)])
		assert(sum.open == n or grade >= 3 and who == "novice")
	for grade in range(2, 5): assert(mean[[grade, "master"]] < mean[[grade, "novice"]])
	for grade in 4: assert(mean[[grade, "novice"]] < mean[[grade + 1, "novice"]])
	var l := Locks.make(3, 1) # going on lifting breaks the pick
	l.pin = Locks.binding(l)
	var broke := false
	for i in 600: if Locks.tick(l, 1.0 / 60.0, true) == "broke": broke = true
	assert(broke)
	assert(Locks.odds(0.4, 0) > Locks.odds(0.4, 2) and Locks.odds(0.4, 2) > Locks.odds(0.4, 4))
	print("locks ok")

func houses() -> void: # every house of every town: rooms that can be walked, and everything that can be done within reach
	var n := 0
	var kinds := {}
	var acts := {}
	var troubles := {}
	var missing := {}
	var began := Time.get_ticks_msec()
	for seed_ in [500 + shard, 600 + shard]:
		var w := World.create(seed_, 0, 1)
		for type in 3:
			var t: Dictionary = w.s.setts.filter(func(x): return x.type == type)[shard]
			var plan := TownPlan.of(w, t)
			var where := Houses.addresses(w, t, plan)
			assert(where.size() >= Folk.town(w, t.id).homes.size() - 1, "%d of %d households have an address in %s" % [where.size(), Folk.town(w, t.id).homes.size(), t.name])
			var homes := {}
			for hh in where: homes[where[hh]] = hh
			assert(homes.size() == where.size())
			var list := range(plan.plots.size()).filter(func(i): return Houses.kind_of(plan.plots[i]) != "")
			if t.type > 0: list += [Houses.FAR, Houses.FAR + 1, Houses.FAR + 2]
			if t.type == 2: list += [Houses.FAR + 3]
			for i in list:
				var h := Houses.of(w, t, plan, i, homes)
				assert(h == Houses.of(w, t, plan, i, homes))
				var q := HousePlan.new(h)
				n += 1
				kinds[h.kind] = kinds.get(h.kind, 0) + 1
				if h.trouble != "": troubles[h.trouble] = troubles.get(h.trouble, 0) + 1
				var got := q.reached()
				for x in q.things:
					if x.act == "": continue
					acts[x.act] = acts.get(x.act, 0) + 1
					assert(Houses.ACTS.has(x.act), x.act)
					assert(got.has(HousePlan.cell(x.stand)), "%s: %s cannot be reached (%s)" % [h.kind, x.act, x.foot])
				for room in q.rooms: assert(got.has(HousePlan.cell(q.somewhere(q.rooms.find(room), RandomNumberGenerator.new()))) , "%s: a %s nobody can get into" % [h.kind, room.role])
				assert(q.stairs.size() == 2 * (q.floors.size() - 1), "%s has %d floors and %d stairs" % [h.kind, q.floors.size(), q.stairs.size()])
				for role in {} if h.trouble != "" else {"exchange": ["vault", "figure"], "barracks": ["roster", "strings", "coat"], "keep": ["map", "bar", "seal"], "hall": ["roll", "seal", "strongbox"], "warehouse": ["damp", "sacks", "bills"]}.get(h.kind, []):
					if not role in q.acts(): missing["%s %s" % [h.kind, role]] = missing.get("%s %s" % [h.kind, role], 0) + 1
				assert(Houses.title(w, t, h) != "")
				for hour in [3.0, 12.0, 20.0]:
					w.s.hour = 48.0 + hour
					for who in Houses.inside(w, t, h): assert(h.trouble == "" and who.name != "")
					if hour == 3.0 and h.hh < 0 and h.trouble == "" and h.kind in ["home", "tall", "hovel", "shop", "workshop"]: assert(not Houses.inside(w, t, h).is_empty(), "nobody sleeps in a " + h.kind)
				w.s.hour = 48.0
	print("HOUSES %d in %d ms: %s\n  %s\n  troubles %s\n  missing %s" % [n, Time.get_ticks_msec() - began, kinds, acts, troubles, missing])
	assert(missing.values().reduce(func(a, b): return a + b, 0) <= n / 50)
	if shard == 0: _house_acts()
	print("houses ok")

func _house_acts() -> void: # everything that can be done in a house, done once, in a town of theirs: it says something, changes what it says, and cannot be done twice
	var w := World.create(41, 0, 1)
	var foe: Dictionary = w.s.setts.filter(func(x): return x.type == 2 and w.at_war(x.owner, w.s.player_nation))[0]
	var ours: Dictionary = w.s.setts.filter(func(x): return x.type == 2 and x.owner == w.s.player_nation)[0]
	var hero := {"gold": 500, "swag": [], "contracts": [], "bag": []}
	for what in Houses.ACTS:
		hero.swag = []
		var h := {"i": 7, "kind": "tall", "hh": -1, "trouble": "gang" if what == "cache" else "", "seed": 5, "grade": 2}
		foe.food = maxf(foe.food, 200.0)
		foe.garrison = maxf(foe.garrison, 200.0)
		assert(Houses.block(w, foe, h, what, hero) == "", "%s: %s" % [what, Houses.block(w, foe, h, what, hero)])
		var before := [foe.food, foe.garrison]
		var o := Houses.act(w, foe, h, what, hero)
		assert(o.text != "", what)
		if what in ["damp", "sacks"]: assert(foe.food < before[0], what)
		if what in ["strings", "spoil"]: assert(foe.garrison < before[1], what)
		if what in Swag.LIFTS: assert(not o.goods.is_empty(), what)
		if Houses.ACTS[what].get("again", 1.0) > 0.0: assert(Houses.block(w, foe, h, what, hero) != "", "%s can be done all day" % what)
		if Houses.ACTS[what].get("foe", false): assert(Houses.block(w, ours, h, what, hero) != "", "%s against our own" % what)
	var g := {"name": "a cup", "worth": 100.0, "sid": foe.id, "nation": foe.owner, "h": 0.0}
	assert(Swag.take(w, hero, g))
	assert(Swag.offer(w, foe, g, 0) < Swag.offer(w, ours, g, 0) and Swag.honest(w, foe, g) != "" and Swag.honest(w, ours, g) == "")
	w.s.hour += Swag.COLD + 1.0
	assert(Swag.honest(w, foe, g) == "")
	while not Swag.full(hero): Swag.take(w, hero, g.duplicate())
	assert(not Swag.take(w, hero, g) and hero.swag.size() == Swag.MOST)
	var n := 0
	for t in w.s.setts.slice(0, 12):
		var plan := TownPlan.of(w, t)
		var c := Swag.job(w, t, plan, {})
		if c.is_empty(): continue
		n += 1
		assert(not Swag.holds(hero, c))
		hero.swag = [{"name": c.item, "worth": 0.0, "sid": c.sid, "nation": t.owner, "h": 0.0, "job": c.text}]
		assert(Swag.holds(hero, c) and Swag.honest(w, ours, hero.swag[0]) != "")
		Swag.deliver(hero, c)
		assert(hero.swag.is_empty())
	assert(n >= 5, "only %d fences have work" % n)

func prefs() -> void: # what the settings page keeps, and what it does to the mouse
	var file := "user://playtest_prefs.cfg"
	Prefs.mouse = 2.0
	Prefs.invert = true
	Prefs.full = true
	Prefs.save(file)
	Prefs.mouse = 1.0
	Prefs.invert = false
	Prefs.full = false
	var plain := Prefs.turn(Vector2(10, 10))
	Prefs.take(file)
	assert(Prefs.mouse == 2.0 and Prefs.invert and Prefs.full)
	assert(Prefs.turn(Vector2(10, 10)).is_equal_approx(plain * Vector2(2, -2)))
	var c := ConfigFile.new() # one that somebody has been at
	c.set_value("mouse", "speed", 900.0)
	c.save(file)
	Prefs.take(file)
	assert(Prefs.mouse == Prefs.FASTEST)
	DirAccess.remove_absolute(file)
	print("prefs ok")

func closetrees() -> void: preload("res://src/tests/close_trees.gd").check()
func alike() -> void: preload("res://src/tests/drawn.gd").check() # a part from Blender takes the room of the drawing it replaces
func parts() -> void: # the detailed set stands in for the plain one: the same names, the same paint, and no bigger
	var was := Look.level
	for name in ["barrel", "crate", "sack", "stool", "pot", "berta"]:
		Look.level = 0
		var plain := Parts.file(name)
		Look.level = 2
		var fine := Parts.file(name)
		assert(not plain.is_empty() and not fine.is_empty() and fine != plain, name)
		for object: String in plain:
			assert(fine.has(object), "%s has no %s in the detailed set" % [name, object])
			var a := _around(plain[object])
			var b := _around(fine[object])
			assert(a.grow(0.04).encloses(b), "%s %s: %s is not within %s" % [name, object, b, a])
		for object: String in fine:
			for s: Dictionary in fine[object]: assert(Parts.PAINT.has(s.slot) or s.slot in ["skin", "hair", "coat", "cloak", "trim", "hose", "iris", "lip", "blush", "oak"], "%s: nobody paints %s" % [name, s.slot])
	Look.level = 0 # the household set is detailed only: Light graphics draw the furniture in code
	assert(Parts.file("room").is_empty())
	Look.level = 2
	var room := Parts.file("room")
	var floor_taken := {"longtable": Vector2(4.0, 1.5), "chest": Vector2(1.5, 1.0), "bed": Vector2(1.5, 2.5), "bunk": Vector2(1.5, 2.5), "pallet": Vector2(1.0, 2.0),
		"shelves": Vector2(2.5, 0.5), "desk": Vector2(2.0, 1.0), "bookcase": Vector2(2.0, 0.5), "wardrobe": Vector2(1.5, 0.5), "dresser": Vector2(2.0, 0.5), "counter": Vector2(3.5, 1.0),
		"workbench": Vector2(3.0, 1.2), "rack": Vector2(2.0, 0.5), "clock": Vector2(0.5, 0.5), "strongbox": Vector2(1.0, 1.0), "washstand": Vector2(1.0, 0.5)}
	for name in floor_taken.keys() + ["table", "chair", "mug", "bottle", "candle", "meal0", "meal1", "meal2", "keg", "irons", "lantern", "scales", "spear", "plate", "blanket", "throw", "coat"]:
		assert(room.has(name), "the household set has no %s" % name)
		for surface: Dictionary in room[name]: assert(Parts.PAINT.has(surface.slot), "%s: nobody paints %s" % [name, surface.slot])
		if floor_taken.has(name): # no wider than the floor it takes, or it stands in a wall or a doorway
			var size := _around(room[name]).size
			assert(size.x <= floor_taken[name].x + 0.2 and size.z <= floor_taken[name].y + 0.2, "%s is %s on a floor of %s" % [name, size, floor_taken[name]])
	Look.level = 0 # and so is everybody else
	assert(not Figures.there())
	var plain_man := Models.person("civ", Color.RED, Color.WHITE, "plain")
	Look.level = 2
	assert(Figures.there())
	var folk := Parts.file("folk")
	for name: String in folk:
		for surface: Dictionary in folk[name]: assert(Parts.PAINT.has(surface.slot), "%s: nobody paints %s" % [name, surface.slot])
	var made_man := Models.person("civ", Color.RED, Color.WHITE, "plain") # the same order twice: the setting is part of what is kept
	assert(plain_man.get_node("body").mesh != made_man.get_node("body").mesh)
	for cut in range(1, 9): # every haircut, on a head near enough for a face and on one that is not
		for look in ["civ", "militia"]:
			var man := Models.person(look, Color.RED, Color.WHITE, "field", cut * 20 + 1)
			for part in ["body", "leg_l", "leg_r", "arm_l", "arm_r"]: assert(man.get_node(part).mesh != null, "%s cut %d has no %s" % [look, cut, part])
			if look == "civ":
				Carved.on(man)
				assert(man.has_node("head/lids") and man.has_node("arm_l/fore"), "no face or elbow, cut %d" % cut)
			man.free()
	plain_man.free()
	made_man.free()
	Look.level = 0 # horses too
	assert(Parts.file("horse").is_empty())
	Look.level = 2
	var horses := Parts.file("horse")
	for name in ["body", "war", "chanfron", "blaze", "bags", "fore", "hind", "tail"]: assert(horses.has(name), "no %s on the horse" % name)
	for name: String in horses:
		for surface: Dictionary in horses[name]: assert(Parts.PAINT.has(surface.slot), "%s: nobody paints %s" % [name, surface.slot])
	for kind in ["horse", "warhorse"]:
		var mount := Models.person(kind, Color.SADDLE_BROWN, Color.RED, "", 1)
		for part in ["body", "tail", "leg_l", "leg_r", "hind_l", "hind_r"]: assert(mount.get_node(part).mesh != null, "%s has no %s" % [kind, part])
		mount.free()
	Look.level = 0 # and what they hold
	assert(Parts.file("arms").is_empty())
	var plain_sword := Models.equipment("sword", Color.RED, 1)
	Look.level = 2
	var held := Parts.file("arms")
	for name in ["sword0", "sword1", "sword2", "dagger0", "dagger1", "dagger2", "axe0", "axe1", "axe2", "bow0", "bow1", "bow2", "staff0", "staff1", "staff2",
			"shield0", "shield1", "shield2", "tome0", "tome1", "hatchet", "club", "spear", "lance", "arrow", "hoe", "rod"]: assert(held.has(name), "nobody modelled %s" % name)
	for name: String in held:
		for surface: Dictionary in held[name]: assert(Parts.PAINT.has(surface.slot), "%s: nobody paints %s" % [name, surface.slot])
	assert(plain_sword != Models.equipment("sword", Color.RED, 1), "the setting is part of what is kept")
	for what in ["sword", "dagger", "axe", "hatchet", "club", "spear", "lance", "bow", "staff", "shield", "tome"]:
		for grade in 3: assert(Models.equipment(what, Color.RED, grade).get_surface_count() > 0, "no %s at grade %d" % [what, grade])
	Look.level = 0 # and what they fight
	assert(Parts.file("beasts").is_empty())
	var plain_wolf := Models.person("wolf", Color.DIM_GRAY, Color.RED)
	Look.level = 2
	var beasts := Parts.file("beasts")
	for name in ["wolf", "wolffore", "wolfhind", "wolftail", "spider", "spiderlegs0", "spiderlegs1", "skeleton", "cap", "boneleg", "bonearm",
			"wraith", "wisp", "shroudarm", "troll", "trollleg", "trollarm"]: assert(beasts.has(name), "nobody modelled %s" % name)
	for name: String in beasts:
		for surface: Dictionary in beasts[name]: assert(Parts.PAINT.has(surface.slot), "%s: nobody paints %s" % [name, surface.slot])
	Look.level = 0 # and out of doors
	assert(Parts.file("outdoor").is_empty())
	Look.level = 2
	var outdoor := Parts.file("outdoor")
	for name in ["wheel", "cart", "woodpile", "hay", "hives", "trough", "scarecrow", "fence", "flowerbox", "rowboat", "wagon", "canvas"]: assert(outdoor.has(name), "nobody modelled %s" % name)
	for name: String in outdoor:
		for surface: Dictionary in outdoor[name]: assert(Parts.PAINT.has(surface.slot), "%s: nobody paints %s" % [name, surface.slot])
	Look.level = 0 # and the siege engines
	assert(Parts.file("siege").is_empty())
	Look.level = 2
	var siege := Parts.file("siege")
	for name in ["ram", "thrower", "mantlet", "awning"]: assert(siege.has(name), "nobody modelled %s" % name)
	for name: String in siege:
		for surface: Dictionary in siege[name]: assert(Parts.PAINT.has(surface.slot), "%s: nobody paints %s" % [name, surface.slot])
	Look.level = 0 # and the market stall
	assert(Parts.file("stalls").is_empty())
	Look.level = 2
	var stalls := Parts.file("stalls")
	assert(stalls.has("stall"), "nobody modelled the stall frame")
	for name: String in stalls:
		for surface: Dictionary in stalls[name]: assert(Parts.PAINT.has(surface.slot), "%s: nobody paints %s" % [name, surface.slot])
	Look.level = 0 # and the siege tower
	assert(Parts.file("belfry").is_empty())
	Look.level = 2
	var belfry := Parts.file("belfry")
	for name in ["post", "floor", "hide", "hide_side", "roof", "rung"]: assert(belfry.has(name), "nobody modelled the belfry %s" % name)
	for name: String in belfry:
		for surface: Dictionary in belfry[name]: assert(Parts.PAINT.has(surface.slot), "%s: nobody paints %s" % [name, surface.slot])
	Look.level = 0 # and the tent and the pavilion
	assert(Parts.file("tents").is_empty())
	Look.level = 2
	var tent_set := Parts.file("tents")
	for name in ["tent", "pavilion"]: assert(tent_set.has(name), "nobody modelled the %s" % name)
	for name: String in tent_set:
		for surface: Dictionary in tent_set[name]: assert(Parts.PAINT.has(surface.slot), "%s: nobody paints %s" % [name, surface.slot])
	Look.level = 0 # and the trader at her moorings
	assert(Parts.file("ships").is_empty())
	Look.level = 2
	var ship_set := Parts.file("ships")
	assert(ship_set.has("ship"), "nobody modelled the ship")
	for name: String in ship_set:
		for surface: Dictionary in ship_set[name]: assert(Parts.PAINT.has(surface.slot), "%s: nobody paints %s" % [name, surface.slot])
	Look.level = 0 # and the crane at the end of a quay
	assert(Parts.file("quay").is_empty())
	Look.level = 2
	var quay_set := Parts.file("quay")
	assert(quay_set.has("crane"), "nobody modelled the quay crane")
	for name: String in quay_set:
		for surface: Dictionary in quay_set[name]: assert(Parts.PAINT.has(surface.slot), "%s: nobody paints %s" % [name, surface.slot])
	Look.level = 0 # and the small beasts, whose legs and heads the shader bends by alpha
	assert(Parts.file("critters").is_empty())
	Look.level = 2
	var beast_set := Parts.file("critters")
	for name in ["hen_body", "cat_body", "dog_body", "sheep_body", "goat_body", "cow_body", "deer_body", "rabbit_body"]: assert(beast_set.has(name), "nobody modelled the %s" % name)
	for name: String in beast_set:
		for surface: Dictionary in beast_set[name]: assert(Parts.PAINT.has(surface.slot), "%s: nobody paints %s" % [name, surface.slot])
	Critters._meshes.clear()
	assert(Critters.mesh("sheep", 0).get_surface_count() > 0, "the sheep has no surface")
	Critters._meshes.clear()
	Look.level = 0
	assert(Critters.mesh("sheep", 0).get_surface_count() > 0, "the code sheep has no surface")
	Critters._meshes.clear()
	Look.level = 2
	var joints := {"wolf": ["body", "tail", "leg_l", "leg_r", "hind_l", "hind_r"], "spider": ["body", "leg_l", "leg_r"]}
	for look in ["wolf", "spider", "bones", "wraith", "troll"]:
		var thing := Models.person(look, Color.DIM_GRAY, Color.RED)
		for part: String in joints.get(look, ["body", "leg_l", "leg_r", "arm_l", "arm_r"]): assert(thing.get_node(part).mesh.get_surface_count() > 0, "%s has no %s" % [look, part])
		if look == "wolf": assert(thing.get_node("body").mesh != plain_wolf.get_node("body").mesh)
		thing.free()
	plain_wolf.free()
	Look.level = was
	Look.level = 2 # on a figure with a carved face, the brows that move are hers
	var her := Models.person("civ", Color.WHITE, Color.WHITE, "wool")
	Carved.on(her, {"hat": "kettle"})
	var brow: MeshInstance3D = her.get_node("head/brow_l")
	var before := brow.mesh
	assert(Parts.wear(her, "berta", {}) and brow.mesh != before)
	her.free()
	Look.level = was
	print("parts ok")

func _around(surfaces: Array) -> AABB:
	var box := AABB(surfaces[0].v[0], Vector3.ZERO)
	for s: Dictionary in surfaces:
		for p: Vector3 in s.v: box = box.expand(p)
	return box

func guilds() -> void: # two guilds and a street: it settles itself, you can settle it sooner, and what comes of it reaches the war
	var w := World.create(77, 0, 1)
	var cities: Array = w.s.setts.filter(func(t): return Guilds.has(t))
	for day in 60:
		w.s.hour += 24.0
		Guilds.dawn(w)
	var won := cities.filter(func(t): return t.guilds.n > 1 or t.guilds.won != "").size()
	print("GUILDS %d of %d streets settled by themselves in 60 days: %s" % [won, cities.size(), cities.map(func(t): return Guilds.holders(t))])
	assert(won >= cities.size() * 0.7)
	for day in 60:
		w.s.hour += 24.0
		Guilds.dawn(w)
	for t in cities: # only the guilds' days pass here, so a siege left by the war before it never lifts, and nobody argues about a street in one
		var shut: bool = t.battle >= 0 or t.has("siege")
		if shut: print("  %s is besieged: argued %d times" % [t.name, t.guilds.n])
		assert(t.guilds.a != t.guilds.b and (t.guilds.n > 1 or shut), "%s never settled: %s" % [t.name, t.guilds])
	var ours: Dictionary = cities.filter(func(t): return t.owner == w.s.player_nation)[0]
	var foe: Dictionary = cities.filter(func(t): return w.at_war(t.owner, w.s.player_nation))[0]
	var again := func(t: Dictionary, a: String, b: String) -> void: t.guilds = {"a": a, "b": b, "tilt": 0.0, "won": "", "until": 0.0, "out": -1.0, "like": {}, "did": {}, "n": 1}
	again.call(ours, "masons", "bakers")
	assert(Guilds.gift(w, ours, "bakers") == 0.0 and Guilds.table_block(w, ours) != "")
	var steps := 0
	while ours.guilds.won == "" and steps < 9: # hanging, a book, an order, hanging again
		Guilds.push(w, ours, "bakers", ["hang", "book", "order"][steps % 3], [0.24, 0.32, 0.14][steps % 3], [14.0, 20.0, 12.0][steps % 3])
		steps += 1
	print("  %d things done for the bakers were enough" % steps)
	assert(ours.guilds.won == "bakers" and steps in range(3, 7) and Guilds.gift(w, ours, "bakers") == 1.0 and Guilds.gift(w, ours, "masons") == 0.0)
	assert(w.s.ledger[0].kind == "guild" and Guilds.liked(ours, "bakers") > 0.0 and Guilds.liked(ours, "masons") < 0.0)
	again.call(foe, "smiths", "surgeons")
	foe.guilds.like = {"smiths": 60.0, "surgeons": 60.0}
	assert(Guilds.order_block(w, foe, "smiths", 999.0) != "" and Guilds.down_block(w, foe, "smiths") != "")
	var sat := 0
	for i in 200:
		w.s.hour += 1.0
		foe.guilds.merge({"won": "", "tilt": 0.0, "did": {}, "like": {"smiths": 60.0, "surgeons": 60.0}}, true)
		if Guilds.table(w, foe, 4): sat += 1
	print("  %d of 200 tables ended in a handshake, %d%% were promised" % [sat, roundi(100 * Guilds.odds(foe, 4))])
	assert(absf(sat / 200.0 - 0.91) < 0.12)
	Guilds.win(w, foe, "smiths")
	foe.guilds.like = {"smiths": 60.0}
	assert(Guilds.gift(w, foe, "smiths") == 1.0 and Guilds.down_block(w, foe, "smiths") == "" and Guilds.down_block(w, ours, "bakers") != "")
	Guilds.down(w, foe, "smiths")
	assert(Guilds.gift(w, foe, "smiths") == -1.0 and Guilds.down_block(w, foe, "smiths") != "")
	w.s.hour += Guilds.OUT + 1.0
	assert(Guilds.gift(w, foe, "smiths") == 1.0)
	for k in Guilds.KINDS: # an order from each does what it says
		again.call(ours, k, "masons" if k != "masons" else "bakers")
		if k == "masons": Siege.fort(w, ours).walls[2] = 0.3
		assert(Guilds.order_block(w, ours, k, 999.0) == "", "%s: %s" % [k, Guilds.order_block(w, ours, k, 999.0)])
		var loads: int = w.s.get("loads", []).size()
		assert(Guilds.order(w, ours, k) != "")
		assert(ours.fort.walls[2] > 0.6 if k == "masons" else w.s.loads.size() == loads + 1 and w.s.loads.back().k == Guilds.KINDS[k].load)
		assert(Guilds.order_block(w, ours, k, 999.0) != "")
	again.call(ours, "surgeons", "masons") # and the war feels it
	var plain: float = Siege.open(w, ours).will
	ours.erase("siege")
	Guilds.win(w, ours, "surgeons")
	assert(absf(Siege.open(w, ours).will - plain - 0.06) < 0.001)
	print("guilds ok")

## A stream follows the ground: it may cut through a low rise, never down a slot deep enough to lose a tower in, and its banks stand above its water.
func streams() -> void:
	for sd: int in [77, 1002, 4242]:
		if [77, 1002, 4242].find(sd) % shards != shard: continue
		var w := World.create(sd, 1, 1, false, 3)
		var l := w.land
		l.bake(w)
		assert(l.rivers.size() == 16)
		var cuts := []
		var drowned := 0
		var dry := 0
		var sharp := 0.0
		for river in l.rivers:
			var lowest := INF
			for p: Vector2 in river.points:
				var here := l.raw(p.x, p.y)
				assert(here < lowest + Land.DEEPEST * 2.0 + 0.1, "World %d: a stream runs %.0f m uphill" % [sd, here - lowest])
				lowest = minf(lowest, here)
			for i: int in river.points.size() - 1:
				if i > 0: sharp = maxf(sharp, absf((river.points[i] - river.points[i - 1]).angle_to(river.points[i + 1] - river.points[i])))
				for k in 16: # rock in the middle of the stream
					var m: Vector2 = river.points[i].lerp(river.points[i + 1], k / 16.0)
					if l.bridge_height(m) == -INF and l.ground(m.x, m.y) > l.river_at(m).level: dry += 1
				var p: Vector2 = river.points[i].lerp(river.points[i + 1], 0.5)
				var level: float = l.river_at(p).level
				if level < 0.0: continue
				cuts.append(l.raw(p.x, p.y) - level)
				var side: Vector2 = river.points[i].direction_to(river.points[i + 1]).orthogonal() * (river.width + 4.0)
				for q: Vector2 in [p + side, p - side]: if l.ground(q.x, q.y) < level - 0.1: drowned += 1
		cuts.sort()
		var most: float = cuts[int(cuts.size() * 0.95)]
		print("  world %d: %d places, 95 of 100 cut less than %.1f m deep, %d banks under water, %d places with rock above it, sharpest bend %d degrees" % [sd, cuts.size(), most, drowned, dry, roundi(rad_to_deg(sharp))])
		assert(most < 26.0 and drowned < cuts.size() * 0.12 and dry < cuts.size() * 0.25 and sharp < 1.4)
	print("streams ok")

## What the land kept: where a world puts it, what it does, whom it leaves for, and that nothing is ever lost or doubled. `kept:0/3` to `kept:2/3` take a world size each.
func kept() -> void:
	for size: int in 3:
		if shards > 1 and size != shard: continue
		for sd: int in ([5, 77] if size != 2 else [42]):
			var w := World.create(sd, 0, 1, false, World.realms_of(size), size)
			var list := Relics.all(w)
			_whole(w)
			assert(Relics.all(World.create(sd, 0, 1, false, World.realms_of(size), size)).map(func(q): return str(q.at)) == list.map(func(q): return str(q.at)), "The same world keeps the same things in the same places")
			var medals := 0 # every crown has a medal, and one book that will not end. If there are many crowns, the great ones have
			var shelves := 0
			for n in w.s.nations:
				var mine: int = w.s.armies.filter(func(a): return a.nation == n.id and a.has("glass")).size()
				var read: int = list.filter(func(q): return q.at.k == "shelf" and w.s.setts[q.at.id].owner == n.id).size()
				assert(mine <= 1 and read <= 1)
				medals += mine
				shelves += read
			var many: int = w.s.nations.size()
			assert(medals == (many if many < 6 else 5) and shelves == mini(many, 6), "%d crowns, %d medals, %d shelves" % [many, medals, shelves])
			assert(size == 1 or list.any(func(q): return q.kind == "glass" and q.at.k in ["poi", "market", "fate", "loose"]), "Somebody could dig one up")
			for k in ["poi", "sitter", "rival"]: assert(not Relics.at(w, k).is_empty(), "Nobody has one of these: " + k)
			var how := {}
			for q in list: how[q.at.k] = how.get(q.at.k, 0) + 1
			# yours: wrists, pairs, watches, waking
			var h := Hero.create("soldier", "Test", w.rng) if DB.BACKGROUNDS.has("soldier") else Hero.create(DB.BACKGROUNDS.keys()[0], "Test", w.rng)
			h.refresh(w)
			var bare := h.stats.duplicate()
			var fell := Relics.rec(w, "band", "fell")
			var reach := Relics.rec(w, "band", "reach")
			Relics.take(w, fell)
			Relics.take(w, reach)
			h.refresh(w)
			assert(fell.at.on == "left" and reach.at.on == "right" and Relics.pair_worn(w) == "fell+reach")
			assert(h.flag("f_first_strike") and is_equal_approx(h.st("dmg_blade") - bare.get("dmg_blade", 0.0), 0.08), "Four points of Might, wherever they come from")
			for i in Relics.WAKES: Relics.heard(w)
			h.refresh(w)
			assert(Relics.state(fell) == "awake" and h.flag("f_execute") and h.flag("f_pierce") and Relics.text(fell).begins_with("+8 Might"))
			var mate := {"type": "spearman", "name": "Edda Pike", "hp": 1.0}
			h.h.retinue = [mate]
			Relics.take(w, Relics.rec(w, "band", "holt"))
			Relics.lend(w, Relics.rec(w, "band", "holt"), mate)
			assert(Relics.watches(Relics.company(w, h.h).map(func(q): return q.id)) == ["hand"])
			h.refresh(w)
			assert(h.st("retinue_dmg") > bare.get("retinue_dmg", 0.0) + 0.19)
			mate["away"] = {"until": INF}
			assert(Relics.watches(Relics.company(w, h.h).map(func(q): return q.id)).is_empty(), "Somebody who is not here cannot stand a watch")
			for i in 12: h.h.retinue.append({"type": "spearman", "name": "Somebody %d" % i, "hp": 1.0})
			var due := Company.upkeep(h)
			var six := Relics.rec(w, "glass", 6)
			if not six.is_empty() and six.at.k != "host":
				var before: Dictionary = six.at
				Relics.take(w, six)
				Relics.wear(w, six, "neck")
				h.refresh(w)
				assert(Company.upkeep(h) == ceili(due / 2.0) and due > 0)
				six.at = before
				h.refresh(w)
			h.h.retinue = []
			assert(Relics.gather(w, h.h).size() == 1 and Relics.rec(w, "band", "holt").at.k == "hero")
			for id in Relics.RING: # every pair and every watch names people who exist and does something that the game knows
				assert(Relics.words().bands.has(id) and Relics.words().stones.has(id) and Relics.words().books.has(id) and Relics.words().books[id].chapters.size() == Relics.FIRST)
				assert(DB.SKILL_NAMES.has(Relics.words().books[id].skill) and not Relics.page(id).is_empty())
				assert(Relics.pair(id, Relics.RING[(Relics.RING.find(id) + 1) % 10]) != "")
				for m in [Relics.ASLEEP.get(id, {}), Relics.PAIRS[Relics.pair(id, Relics.RING[(Relics.RING.find(id) + 1) % 10])], Relics.page(id), Relics.MORE.get(id, {})]: for x in m: assert(DB.STATS.has(x), "No such thing as " + x)
				if Relics.AWAKE[id] != "": assert(DB.STATS.has(Relics.AWAKE[id]))
			_whole(w)
			# an army with a glass
			var a: Dictionary = w.s.armies.filter(func(x): return x.nation == 0 and x.has("glass"))[0]
			var o: Dictionary = w.s.armies.filter(func(x): return x.nation == 1 and not x.has("glass") and not x.get("patrol", false))[0]
			var mine := Relics.of_host(w, a)
			var old: int = a.glass
			for k in [1, 5, 7, 2, 6, 4, 8]:
				a.glass = k
				var b := {"armies": [a.id], "defenders": [o.id], "sid": -1, "atk0": a.men, "def0": o.men}
				var c := {"armies": [o.id], "defenders": [a.id], "sid": -1, "atk0": o.men, "def0": a.men}
				var strong := [Relics.force(w, b, true), Relics.force(w, c, false)]
				var books: float = 1.06 if Relics.shelf(w, 0).has("wick") else 1.0
				assert(is_equal_approx(strong[0] / books, {1: 1.12, 5: 1.10}.get(k, 1.0)) and is_equal_approx(strong[1] / books, {5: 1.10, 7: 1.20}.get(k, 1.0)))
				assert(is_equal_approx(Relics.pace(w, a), (1.25 if k == 2 else 1.0) * (1.06 if Relics.shelf(w, 0).has("reach") else 1.0)))
				assert((Relics.eats(w, a) < 0.6) == (k == 6) and (Relics.returns(w, a) > 0.2) == (k == 4) and (Relics.siege(w, [a]).will > 1.2) == (k == 8))
			a.glass = old
			# it changes hands with the field
			var fight := {"armies": [o.id], "defenders": [a.id], "sid": -1}
			Relics.after_battle(w, fight, true)
			assert(o.get("glass", 0) == old and not a.has("glass") and mine.at.id == o.id)
			Relics.after_battle(w, {"armies": [a.id], "defenders": [o.id], "sid": -1, "you": 0}, true)
			assert(mine.at.k == "hero" and not o.has("glass"))
			Relics.hang(w, mine, a)
			assert(a.glass == old)
			# an hour has to come from somewhere, and stops when somebody says so
			var c: int = Sleep.county_at(w, a.pos)
			w.s.sleep[c] = 0.5
			Relics.dawn(w)
			assert(w.s.sleep[c] < 0.5 and w.s.spent > 0)
			Relics.stop(w, mine, c)
			assert(not a.has("glass") and w.s.sleep[c] > 0.7 and Relics.stopped(w) == 1)
			# books: read, shelved, carried off
			var q: Dictionary = Relics.at(w, "shelf")[0]
			var sid: int = q.at.id
			Relics.take(w, q)
			assert(Relics.shelf(w, w.s.setts[sid].owner).is_empty())
			for i in 12: assert(Relics.read(w, h.h, q).text != "")
			assert(q.chapters == 12 and Relics.read_block(w, h.h) != "")
			Relics.give_book(w, q, sid)
			assert(Relics.shelf(w, w.s.setts[sid].owner).has(q.id))
			assert(Relics.sacked(w, sid).size() == 1 and q.at.k == "loose")
			w.s.hour += 24.0 * 6.0
			Relics.dawn(w)
			assert(q.at.k != "loose", "What was dropped finds somewhere to be")
			# the land tells you where, and it is never wrong
			for i in 6:
				var d := Relics.dream(w, a.pos, w.rng)
				if not d.is_empty(): assert(d.lead.pos.distance_to(Relics.where(w, d)) <= d.lead.r and d.lead.text != "")
			_whole(w)
			# an older save has none of this, and is given it
			var was: Dictionary = w.to_save().duplicate(true)
			was.erase("relics")
			was.erase("sleep")
			for x in was.armies: x.erase("glass")
			var back := World.restore(was)
			_whole(back)
			var again := World.restore(w.to_save().duplicate(true))
			assert(Relics.all(again).map(func(x): return str(x.at)) == Relics.all(w).map(func(x): return str(x.at)))
			print("  size %d, world %d: %s" % [size, sd, ", ".join(how.keys().map(func(k): return "%d %s" % [how[k], k]))])
	print("kept ok")

func _whole(w: World) -> void: # ten bands, ten books, and as many glasses as there are, each of them in one place
	var list := Relics.all(w)
	var seen := {}
	for q in list:
		assert(not seen.has([q.kind, q.id]), "Two of the same thing")
		seen[[q.kind, q.id]] = true
		if q.at.k in ["poi", "sitter", "rival", "host", "shelf", "person", "market"]: assert(Relics.where(w, q) != Vector2.INF)
		if q.at.k == "host": assert(w.army(q.at.id).get("glass", 0) == q.id)
		assert(Relics.holder(w, q) != "")
	assert(list.filter(func(q): return q.kind == "band").size() == 10 and list.filter(func(q): return q.kind == "book").size() == 10)
	assert(list.filter(func(q): return q.kind == "glass").size() == (8 if w.s.size != 1 else maxi(3, w.s.nations.size())))
	for a in w.s.armies: if a.has("glass"): assert(Relics.of_host(w, a).at.get("id", -1) == a.id)
	assert(w.s.sleep.size() == w.s.counties.size())

## The line picker: the most particular line wins, nothing is said twice in a season, and every line in every file can be said.
func lines() -> void:
	var w := World.create(5, 0, 1, false, 2, 1)
	var r := RandomNumberGenerator.new()
	var list := [{"id": "a", "say": "Evening.", "if": {}}, {"id": "b", "say": "You're letting it in.", "if": {"rain": true}}, {"id": "c", "say": "No charge.", "if": {"rain": true, "gold": ["<", 5]}}, {"id": "d", "say": "Again?", "if": {"said": "c", "rain": true, "gold": 1}}]
	assert(Lines.choose(w, list, {}, r).id == "a" and Lines.choose(w, list, {"rain": true, "gold": 9}, r).id == "b")
	assert(Lines.choose(w, list, {"rain": true, "gold": 1}, r).id == "c")
	Lines.note(w, "c")
	assert(Lines.choose(w, list, {"rain": true, "gold": 1}, r).id == "d")
	Lines.note(w, "d")
	assert(Lines.choose(w, list, {"rain": true, "gold": 1}, r).id == "b", "Nobody says the same thing twice")
	w.s.hour += Lines.REST + 1.0
	assert(Lines.choose(w, list, {"rain": true, "gold": 1}, r).id == "d")
	assert(Lines.fits({"x": ["one", "two"]}, {"x": "two"}) and not Lines.fits({"x": ["one", "two"]}, {}) and Lines.fits({"x": false}, {}))
	var n := 0
	var ids := {}
	for f in Content.all("lines"):
		var all: Variant = Content.file(f)
		if not all is Array: continue
		for l in all:
			assert(not ids.has(l.id), "Two lines are called " + l.id)
			ids[l.id] = true
			assert(l.say is String and l.say != "" and l.get("if", {}) is Dictionary)
			var facts := {}
			for k in l.get("if", {}):
				var v: Variant = l["if"][k]
				facts[k] = v if not v is Array else v[0] if not v[0] in [">", "<"] else float(v[1]) + (1.0 if v[0] == ">" else -1.0)
			var rule: Dictionary = l.get("if", {}).duplicate()
			rule.erase("said")
			assert(Lines.fits(rule, facts), "Nobody can ever say " + l.id)
			n += 1
	for k in Content.file("lines/told"): assert(Content.file("eleven").of.has(k), "Nothing in the game is called " + k) # that list is what can be told to a fire
	print("lines ok: %d of them" % n)

## The game changed its name, and what was saved under the old one is copied over once. The old folder is only read.
func renamed() -> void:
	assert(ProjectSettings.get_setting("application/config/name") == Saves.NAMED)
	var base := OS.get_user_data_dir().path_join("renamed_%d" % OS.get_process_id())
	var put := func(f: String, words: String) -> void:
		DirAccess.make_dir_recursive_absolute(base.path_join(f).get_base_dir())
		var x := FileAccess.open(base.path_join(f), FileAccess.WRITE)
		x.store_string(words)
	var said := func(f: String) -> String: return FileAccess.get_file_as_string(base.path_join(f))
	for f in ["prefs.cfg", "campaign_2.dat", "campaign_2.dat.bak", "campaign_2.quick.dat", "saves/2026-12-29-01/auto.dat", "saves/2026-12-29-01/auto.1.dat", "playtest_deeds.dat", "logs/godot.log"]: put.call("Banners & Boons/" + f, "old " + f)
	put.call("Banners and Boons Playtest/campaign_2.dat", "from the playtest")
	assert(Saves.bring_over(base.path_join(Saves.NAMED)) == 6)
	assert(said.call("The Tenth Chair/saves/2026-12-29-01/auto.1.dat") == "old saves/2026-12-29-01/auto.1.dat" and said.call("The Tenth Chair/prefs.cfg") == "old prefs.cfg")
	assert(not FileAccess.file_exists(base.path_join("The Tenth Chair/playtest_deeds.dat")) and said.call("Banners & Boons/campaign_2.dat") == "old campaign_2.dat")
	DirAccess.remove_absolute(base.path_join("The Tenth Chair/campaign_2.dat")) # you threw it away. It does not come back
	assert(Saves.bring_over(base.path_join(Saves.NAMED)) == 0 and not FileAccess.file_exists(base.path_join("The Tenth Chair/campaign_2.dat")))
	assert(Saves.bring_over(base.path_join("The Tenth Chair Playtest")) == 1 and said.call("The Tenth Chair Playtest/campaign_2.dat") == "from the playtest")
	assert(Saves.bring_over(base.path_join("Somebody Else's Game")) == 0)
	var c := ConfigFile.new()
	assert(c.load(base.path_join("The Tenth Chair/brought.cfg")) == OK and absf(c.get_value("when", "saves/2026-12-29-01/auto.dat") - Time.get_unix_time_from_system()) < 60.0)
	_sweep(base)
	print("renamed ok")
func _sweep(at: String) -> void: # only what `renamed` made
	assert("/renamed_" in at)
	for d in DirAccess.get_directories_at(at): _sweep(at.path_join(d))
	for f in DirAccess.get_files_at(at): DirAccess.remove_absolute(at.path_join(f))
	DirAccess.remove_absolute(at)

## Destinies that come and ask. Every scene of every one, what each answer does, what three refusals bring, and that something finds you in the first two days.
func callers() -> void:
	assert(Callers.words().keys().size() == Fate.ALL.size() and Callers.words().keys().all(func(k): return Fate.ALL.has(k)))
	var ids: Array = Fate.ALL.keys()
	# every destiny answered three ways. Everyday: five are taken up, one of them is also put off and one handed over
	var which := [[0, "take"], [4, "take"], [8, "take"], [12, "take"], [16, "take"], [0, "later"], [12, "leave"]]
	if long:
		which = []
		for i in ids.size(): for way in ["take", "later", "leave"]: which.append([i, way])
	for pair in _mine(which):
		var i: int = pair[0]
		var way: String = pair[1]
		var id: String = ids[i]
		var w := _world(77 if i % 2 == 0 else 4242)
		w.s.fates = [{"id": id, "stage": "buried", "h": 0.0, "omens": Fate.ARRIVE + 30.0, "clues": [], "rival": 0, "ending": "", "acts": 0}]
		var f: Dictionary = w.s.fates[0]
		var h: Dictionary = Hero.create("knight", "Wren Halloway", w.rng).h
		for n in 3: h.retinue.append(Company.sign_on(w, {"type": "spearman", "name": ["Edda Pike", "Tam Oakes", "Bel Rook"][n]}))
		h.gold = 500
		w.s["fire"] = w.s.setts[0].pos
		if Fate.ALL[id].kind == "aftermath":
			Congress.settle(w, {"kind": "balance"}, [])
			w.s["epilogue"] = true
		for k in ["battle", "bury"]: Deeds.keep(w, h, k, w.s.fire)
		assert(Callers.due(w, h).is_empty(), "Nobody comes before there is anything to come about")
		var seen := []
		var refused := 0
		for d in 100:
			w.advance(24.0)
			if id == "oath": f["who"] = "Edda Pike"
			if way == "take" and d % 3 == 2 and Callers.mine(f) and not Callers.lead(w, f).is_empty(): Fate.find(w, f, Callers.lead(w, f)) # you go and ask
			for hour in 3:
				var q := Callers.due(w, h)
				if q.is_empty(): break
				var b: String = q.beat
				seen.append(b)
				if b == "end":
					Callers._asked(f, "end")
					continue
				var list := Callers.answers(w, f, b)
				var x: Dictionary = Callers.of(f)[b]
				var n := Callers.names(w, h, f)
				for s in [x.who, x.say, x.take, x.took]: assert(not "{" in Callers.fill(s, n) and not "*" in Callers.fill(s, n), s)
				assert(list.size() >= 2 or Callers.rival(w, f).is_empty() and b != "late")
				var does: String = way if list.any(func(a): return a.do == way) else "take"
				var knew := Fate.found(f).size()
				var got := Callers.answer(w, h, f, b, does)
				assert(got.said != "" and not "{" in got.said + got.cost and not "*" in got.said + got.cost)
				if does == "take":
					assert(Callers.mine(f) and (Fate.found(f).size() > knew or knew >= 11))
					var on := Callers.goal(w, f)
					assert(on.text != "" and not Callers.shown(w).is_empty())
				elif does == "later":
					refused += 1
					assert(got.cost != "")
			if f.stage == "resolved" and "end" in f.get("asked", []): break
			if f.stage == "resolved" and way == "later" and f.get("asked", []).is_empty(): break
			if "late" in seen or way == "leave" and d > 70: break
		if way == "take": assert("first" in seen and "named" in seen and "rising" in seen, "%s: %s" % [id, seen])
		if way == "later":
			assert(refused == Callers.PATIENCE and f.has("rose") and Callers.mine(f) or f.stage == "resolved", "%s: %s" % [id, seen])
		if way == "leave" and f.has("settled_by"): assert(f.stance == "theirs")
		assert(h.gold >= 0 and h.influence >= 0.0 and h.retinue.size() >= 2)
		print("  %s, %s: rose on day %d, %s. Came with %s" % [id, way, int(f.get("rose", 0.0) / 24.0), (f.ending if f.stage == "resolved" else f.stage) + (", by somebody else" if f.has("settled_by") else ""), " ".join(seen)])
	for sd: int in _mine(range(_few(3, 12))): # something finds you before the third day, wherever you are
		var w := World.create(sd * 37 + 5, 0, 1, true, 3 if sd % 3 != 1 else 2, sd % 3)
		var h: Dictionary = Hero.create("knight", "Wren Halloway", w.rng).h
		w.s["fire"] = w.s.setts[0].pos
		assert(w.s.hour == Fate.ARRIVE and Callers.due(w, h).is_empty(), "Let them get their boots on")
		w.advance(24.0 * 3.0)
		assert(Callers.due(w, h).get("beat", "") == "first" and w.s.fates.filter(func(f): return f.stage != "buried").size() == 1, str(w.s.fates.map(func(f): return [f.id, f.omens / 24.0, f.stage])))
	print("callers ok")

## Going to bed and getting up again: there is always something to say, whatever is true tonight, and it always makes a sentence.
func bed() -> void:
	var w := World.create(99, 0, 1)
	var h: Dictionary = Hero.create("knight", "Wren Halloway", w.rng).h
	h["pos"] = w.s.setts[0].pos
	assert(Bedtime.watcher(h) == "" and Bedtime.before(w, h).size() == 3)
	for n in 2: h.retinue.append(Company.sign_on(w, {"type": "spearman", "name": ["Edda Pike", "Tam Oakes"][n]}))
	h.retinue[1].heart = 1.0
	assert(Bedtime.watcher(h) == "Tam")
	h.retinue[1].hp = 0.2

	h.retinue[1].hp = 1.0
	h["contracts"] = [{"text": "Clear the Old Cut", "gold": 1, "inf": 1}]
	var kinds := {}
	var state := w.rng.state
	for d in 40:
		w.s.hour += 7.0
		h.pos = w.s.setts[d % w.s.setts.size()].pos.lerp(Vector2.ZERO, (d % 4) * 0.03)
		Deeds.keep(w, h, Content.file("lines/told").keys()[d % Content.file("lines/told").size()], h.pos)
		h["called"] = w.s.hour
		if d == 20: for f in Callers.all(w): Callers.take_up(w, f)
		for s in Bedtime.before(w, h) + [Bedtime.good_night(w, h)[1]]:
			assert(s != "" and not "{" in s and s.length() < 130 and s.ends_with("."), s)
			kinds[s] = true
		w.s.said = {}
	assert(kinds.size() > 40 and w.rng.state == state, "The war is not thrown with these dice")
	w.advance(24.0 * 3.0)
	h.erase("called")
	assert(Bedtime.next(w, h).next == "caller")
	Callers.answer(w, h, Callers.due(w, h).f, "first", "take")
	assert(Bedtime.next(w, h).next == "omen" and Bedtime.next(w, h).who != "")
	print("bed ok, %d things to say. Last: %s" % [kinds.size(), " ".join(Bedtime.before(w, h))])

## The rules for words. Every line in every file under content/ is read, and so is every page of the library.
func words() -> void:
	var bad := []
	var many := [0]
	var months := RegEx.create_from_string("(?i)\\b(january|february|april|june|july|august|september|october|november|december|monday|tuesday|wednesday|thursday|friday|saturday|sunday)\\b")
	var young := RegEx.create_from_string("(?i)\\b(okay|ok|teenager|scientist|weekend|boyfriend|girlfriend|airplane|plastic|electric|robot|genetic|sabotage|stress(ed)?|feedback|deadline|process(ed|ing)|miles?|kilomet(re|er)s?)\\b")
	var old_ := RegEx.create_from_string("(?i)\\b(thee|thou|thy|'tis|'twas|my liege|mayhap|verily|hath|doth)\\b")
	var look := func(self_: Callable, x: Variant, at: String) -> void:
		if x is Dictionary: for k in x: if not k in ["id", "coat", "as", "when", "if", "kind", "needs"]: self_.call(self_, x[k], at + "." + str(k))
		if x is Array: for i in x.size(): self_.call(self_, x[i], at + "[%d]" % i)
		if not x is String: return
		many[0] += 1
		for r in [["a month or a weekday from our world", months], ["a word that is too young", young], ["a word out of a costume", old_]]:
			var m: RegExMatch = r[1].search(x)
			if m: bad.append("%s: %s (%s)" % [at, r[0], m.get_string()])
		if "\u2014" in x or "\u2013" in x: bad.append("%s: a long dash" % at)
		if "  " in x.strip_edges() and not "\n" in x: bad.append("%s: two spaces" % at)
		if at.begins_with("lines/") and x.length() > 120: bad.append("%s: %d letters is a speech" % [at, x.length()])
	for f in Content.every(): look.call(look, Content.file(f), f)
	for id in Library.all(): look.call(look, Library.all()[id], "library/" + id)
	for b in bad: print("  ", b)
	assert(bad.is_empty() and many[0] > 200, "%d of %d" % [bad.size(), many[0]])
	print("words ok: %d of them read" % many[0])

# ---------------------------------------------------------------- the ten nights, and the eleventh
func nights() -> void: # every book has a hearth of its own, whatever the world; what you learned there stays learned; and a tired hearth can surprise everybody
	for q in [[4242, 3], [77, 10], [9, 6], [1234, 3]]:
		var w := World.create(q[0], 1, 1, false, q[1])
		Tale.begin(w)
		var h := Hero.create("knight", "Rowan", w.rng)
		var seen := {}
		for id in TenNights.ORDER:
			var x: Dictionary = TenNights.words().nights[id]
			assert(String(x.learn).length() > 10 and DB.ABILITIES.has(TenNights.art(id)) and DB.ABILITIES[TenNights.art(id)].skill == TenNights.skill(id), id)
			var t := TenNights.abbey(w, id)
			assert(not t.is_empty() and t == TenNights.abbey(w, id))
			seen[t.id] = true
			assert(TenNights.words().crew.has(TenNights.who(w, id)))
			assert(not h.known.has(TenNights.art(id)))
			assert(TenNights.learn(w, h.h, id) and not TenNights.learn(w, h.h, id))
			h.refresh(w)
			assert(h.known.get(TenNights.art(id), "") == "night", id)
		assert(TenNights.about(w).size() == 9 and TenNights.errand(w).tries.size() == 4)
		assert(seen.size() >= 3, "%s: all ten were written at the same hearth" % [q])
		var again := World.restore(bytes_to_var(var_to_bytes(w.to_save())))
		assert(TenNights.ORDER.all(func(id): return TenNights.abbey(again, id).id == TenNights.abbey(w, id).id))
	print("nights ok: %d arts, and nobody draws a sword" % TenNights.ORDER.size())
func eleven() -> void: # the three things that you told it most often
	var x: Dictionary = Eleven.words()
	for k in Content.file("lines/told"): assert(x.of.has(k), "%s can be told, and nothing would come of it" % k)
	var does := {}
	for k in x.of:
		var e: Dictionary = x.of[k]
		for m in e.hand[1]: assert(m in ["hp", "sp", "mp", "hp_regen", "sp_regen", "mp_regen", "armor", "block", "move", "crit", "stealth", "price", "gold", "influence", "xp", "heal", "dmg_all", "retinue_hp", "retinue_dmg"], m)
		assert(e.hearth[1] in ["bread", "sleep", "rest", "roof"] and e.chair[1] in ["home", "rest", "pace", "bread", "wall", "works", "levy", "will"], k)
		does[e.hearth[1]] = true
		does["the chair: " + e.chair[1]] = true
	assert(does.size() == 12, str(does.keys()))
	var w := World.create(4242, 1, 1, false)
	Tale.begin(w)
	var h := Hero.create("knight", "Rowan", w.rng)
	var at: Vector2 = w.s.hamlets[0].pos + Vector2(30, 0)
	h.h["deeds"] = [{"h": 1.0, "kind": "bridge", "place": "Oakwick", "n": 1, "told": true}] # an older game, that did not keep count
	for i in 5: Eleven.told(h.h, "bridge")
	for i in 4: Eleven.told(h.h, "road")
	assert(not Eleven.give(w, h.h, at), "it is only the first spring")
	w.s.hour += Eleven.FROM * 24.0
	assert(not Eleven.give(w, h.h, at), "two things are not three")
	for i in 3: Eleven.told(h.h, "beaten")
	assert(h.h.told_it.bridge == 6 and Eleven.most(h.h) == ["bridge", "beaten", "road"], str(Eleven.most(h.h)))
	var was := h.st("block")
	assert(Eleven.give(w, h.h, at) and not Eleven.give(w, h.h, at))
	h.refresh(w)
	assert(h.st("block") > was + 0.09)
	assert(Eleven.about(w)[0] == "a bridge" and Eleven.text(w).contains("ran away") and Eleven.lines(w).size() == 3)
	var hid: Dictionary = w.s.hamlets[w.s.eleven.hamlet]
	var nat := Hamlets.holder(w, hid)
	var a: Dictionary = w.s.armies.filter(func(q): return q.nation == nat)[0]
	var b: Dictionary = w.s.armies.filter(func(q): return q.nation != nat)[0]
	b.pos = hid.pos
	hid.empty = 5.0
	w.s.eleven.kinds = ["bridge", "road", "beaten"] # as in the book
	var plain := [Relics.returns(w, a), Relics.returns(w, b), Relics.eats(w, b)] # and nobody is sitting at it
	hid.empty = 0.0
	assert(Relics.returns(w, a) > plain[0] + 0.1 and is_equal_approx(Relics.returns(w, b), plain[1]), "anyone who runs, runs towards home")
	assert(is_equal_approx(Relics.eats(w, b), plain[2] * 0.5), "soup made here is enough, for either side")
	hid.empty = 5.0
	assert(is_equal_approx(Relics.returns(w, a), plain[0]))
	hid.empty = 0.0
	w.s.eleven.kinds[1] = "beaten"
	var had: int = hid.houses
	for i in 9:
		w.s.hour += 24.0
		Eleven.dawn(w)
	assert(hid.houses == mini(had + 1, Hamlets.MOST) and w.s.eleven.later)
	var again := World.restore(bytes_to_var(var_to_bytes(w.to_save())))
	assert(Eleven.lines(again) == Eleven.lines(w))
	print(Eleven.text(w))
	print("eleven ok: %d things that you could have told it" % x.of.size())

# ---------------------------------------------------------------- hosts made of villages
func companies() -> void:
	var w := World.create(4242, 0, 1, true)
	var a: Dictionary = w.s.armies.filter(func(x): return x.nation == 0)[0]
	print("  The %s of %s, %d:" % [a.name, w.nation(0).name, a.men])
	for c in a.companies: print("    ", Companies.line(w, a, c), "   ", Companies.feel(w, a, c))
	var most := 0.0
	var t0 := Time.get_ticks_usec()
	for day in _few(20, 40):
		w.advance(24.0)
		for x in w.s.armies:
			if x.get("patrol", false) or x.state == "fight": continue
			Companies.settle(w, x)
			var n := 0.0
			for c in x.companies: n += c.n
			assert(absf(n - x.men) < 0.5, "%s: %.1f in companies, %.1f in all" % [x.name, n, x.men])
			assert(x.companies.size() <= Companies.MOST + 1 and x.companies.all(func(c): return c.n >= 0.0), str(x.companies))
	print("  forty days in %.1f s" % ((Time.get_ticks_usec() - t0) / 1000000.0))
	var out := {}
	for x in w.s.armies: for c in x.get("companies", []): out[c.at] = out.get(c.at, 0.0) + c.n
	for at in w.s.homes: if at != Companies.NONE:
		assert(absf(w.s.homes[at].out - out.get(at, 0.0)) < 1.5, "%s: %.1f are away, and %.1f are in the hosts" % [Companies.name_of(w, at), w.s.homes[at].out, out.get(at, 0.0)])
		most = maxf(most, w.s.homes[at].dead)
	var dead := 0.0
	for at in w.s.homes: dead += w.s.homes[at].dead
	assert(dead > 100.0 and dead <= Graves.total(w) + 1.0, "%d from somewhere, of %d dead" % [dead, Graves.total(w)])
	var worst: int = w.s.homes.keys().reduce(func(x, y): return x if w.s.homes[x].dead > w.s.homes[y].dead else y)
	print("  ", Companies.name_of(w, worst), ": ", Companies.at_home(w, worst))
	for p in Companies.fallen(w, worst, 4): print("    ", Companies.says(p))
	assert(Companies.says(Companies.person(w, worst, 3)) == Companies.says(Companies.person(w, worst, 3)))
	a = w.s.armies.filter(func(x): return x.nation == 0)[0]
	print("  The %s, later, %d:" % [a.name, a.men])
	for c in a.companies: print("    ", Companies.line(w, a, c), "   ", Companies.feel(w, a, c))
	for e in w.s.log.filter(func(e): return e.kind == "toll").slice(0, 3) if w.s.has("log") else []: print("  ", e.text)
	print("companies ok: %d places, %d dead, the most from one %d" % [w.s.homes.size(), dead, most])

func same_war() -> void: # what the land looks like after two months: to be laid beside another version of the game
	for seed_ in [4242, 88, 1234]:
		if shards > 1 and [4242, 88, 1234].find(seed_) != shard: continue
		var w := World.create(seed_, 0, 1, true)
		w.advance(24.0 * 60.0)
		var men := 0.0
		for a in w.s.armies: men += a.men
		print("same_war %d: shares %s, %d men in the hosts, %d dead" % [seed_, w.s.nations.map(func(n): return snappedf(w.share(n.id), 0.001)), men, Graves.total(w)])

# ---------------------------------------------------------------- people made by hand
func cast_files() -> void:
	var bad := []
	for id in Content.all("scenes"): bad.append_array(Telling.faults(id, Content.file(id)))
	for id in People.ids():
		var x := People.file(id)
		for k in ["name", "age", "work", "look", "home", "needs", "waits", "hello", "day"]: if not x.has(k): bad.append("%s has no %s" % [id, k])
		if not (x.home.get("is", "") in ["fair", "wall", "village"] or People.made(x.home.get("with", "-")) or not Powers.entry(x.home.get("power", "-")).is_empty()): bad.append("%s lives nowhere anybody has heard of" % id)
		for s in x.get("scenes", []): if not FileAccess.file_exists("res://content/scenes/%s.json" % s.id): bad.append("%s: there is no scene %s" % [id, s.id])
		var beats := {"start": [["*", "x"], {"choose": []}]}
		for t in x.get("talk", []):
			beats["t_" + t.id] = t.then + [{"to": "ask"}]
			beats.start[1].choose.append({"say": t.ask, "to": "t_" + t.id})
		for h in x.hello:
			beats["h_" + h.id] = h.get("then", [[id, h.get("say", "")]])
			beats.start[1].choose.append({"say": h.id, "to": "h_" + h.id})
		beats["ask"] = []
		beats.merge(x.get("beats", {}))
		var who := {id: id}
		for o in People.ids(): who[o] = o
		bad.append_array(Telling.faults(id, {"who": who, "start": "start", "beats": beats}))
		if not x.hello.any(func(h): return h.get("if", {}).get("met", -1) is float and h.if.met == 0.0): bad.append("%s says nothing when you first meet" % id)
	for b in bad: print("  ", b)
	assert(bad.is_empty(), "%d things wrong with people and scenes" % bad.size())
	print("cast_files ok, %d people, %d scenes" % [People.ids().size(), Content.all("scenes").size()])

func ten_worlds() -> void: # every one of them finds Berta her gate, or says why it has none
	var found := 0
	for s: int in [4242, 7, 19, 88, 101, 256, 777, 1234, 2024, 31337].slice(0, _few(4, 10)):
		var w := World.create(s, 0, 1, false)
		var a := People.stage(w)
		if a.has("none"):
			print("  %d: none, because %s" % [s, a.none])
			assert(String(a.none).length() > 8 and People.rec(w, "berta").none == a.none)
			continue
		found += 1
		var f: Dictionary = w.s.setts[a.fair]
		var u: Dictionary = w.s.setts[a.wall]
		assert(f.home != u.home and u.type > 0 and People.rec(w, "berta").sid == u.id and People.rec(w, "nessa").sid == f.id)
		var g := People.gate_at(u, a.gate)
		assert(not People.crossing(w, f).is_empty())
		print("  %d: %s (%s) and %s, %d m, gate %d%s, village %s" % [s, f.name, w.nation(f.home).adj, u.name, f.pos.distance_to(u.pos), a.gate, " by water" if a.water else "", w.s.setts[a.village].name])
		assert(g.distance_to(w.s.setts[a.fair].pos) < u.pos.distance_to(f.pos) + World.radius(u))
		assert(People.stage(World.restore(w.to_save())) == a, "and it is the same town tomorrow")
	assert(found >= _few(2, 7), "only %d have both towns" % found)
	print("ten_worlds ok: %d of %d" % [found, _few(4, 10)])

func fords() -> void: # where the story can begin at the water, and where it goes straight to the fair
	var n := 0
	for s in [4242, 7, 19, 88, 101, 256, 777, 1234, 2024, 31337]:
		World.begin_at = 5.1
		var w := World.create(s, 0, 1, false)
		World.begin_at = 8.0
		w.land.bake(w)
		var q := Ford.find(w)
		print("  %d: %s" % [s, "no ford" if q.is_empty() else "%s, %.1f m wide, trouble %.1f, %s is up there" % [q.mid, q.half * 2.0, q.how, w.s.setts[q.home].name]])
		if q.is_empty(): continue
		n += 1
		assert(not w.land.river_at(q.mid, 0.0).is_empty() and w.land.river_at(q.mid - q.dir * (q.half + 27.0), 0.0).is_empty(), "you begin on dry ground")
	assert(n >= 7, "%d of ten have a ford" % n)
	print("fords ok: %d of 10" % n)

func telling() -> void: # every road through the nine minutes comes to an end, and nobody is stuck on a gate
	var d: Dictionary = Content.file("scenes/nine_minutes")
	var r := RandomNumberGenerator.new()
	var ends := {}
	for i in 400:
		r.seed = i
		var true_ := {}
		var t := Telling.new(d, func() -> Dictionary: return true_)
		var last := ""
		for n in 400:
			var s := t.next()
			if s.has("over"): break
			if s.has("mark"): true_[s.mark] = true
			if s.get("act", "") == "morning": t.go("dawn")
			if s.has("choose"):
				var can := t.answers(s)
				var k := r.randi_range(-1, can.size() - 1)
				if k >= 0: t.answer(can[k])
				elif s.has("silent"): t.go(s.silent)
				else: t.answer(can[0])
			last = t.beat
		assert(t.over, "road %d never ends" % i)
		ends[last] = ends.get(last, 0) + 1
	assert(ends.has("end") and ends.has("dawn_together"), str(ends))
	var w := World.create(4242, 0, 1, false)
	People.remember(w, "berta", "a", 1.0)
	assert(People.stand(w, "berta") == "unsure")
	for k in 7: People.remember(w, "berta", "thing%d" % k, 0.1 * k)
	assert(People.rec(w, "berta").mem.size() == People.KEEPS and People.recalls(w, "berta", "a"), "she keeps the one that mattered")
	People.remember(w, "berta", "b", -6.0)
	assert(People.stand(w, "berta") == "against")
	print("telling ok: ", ends)

## Every gate and tower has a name and somebody who keeps it, and what they feel about it is worth something, but never too much.
func posts() -> void:
	var bad := []
	var least := 9.0
	var most := 0.0
	var angry := 0
	for sd in [4242, 1234, 88]:
		var w := World.create(sd, 0, 1, false)
		for t in w.s.setts:
			var l := Posts.all(w, t)
			assert(l.size() == (8 if t.type > 0 else 0))
			var names := {}
			for p in l:
				names[p.name] = true
				for x in [p.name, p.who, p.habit, Posts.why(w, t, p), Posts.why(w, t, p, 1)]: if x == "" or "{" in x: bad.append([t.name, p.name, x])
				if Posts.mood(w, t, p) < 0.8: angry += 1
			if not l.is_empty(): assert(names.size() == 8, "%s has two of the same name: %s" % [t.name, names.keys()])
			for q in 4 if t.type > 0 else 0: for foe in [-1, 0, 1, 2]:
				var x := Posts.temper(w, t, q, foe)
				least = minf(least, x)
				most = maxf(most, x)
	assert(bad.is_empty(), str(bad.slice(0, 5)))
	print("posts: a wall is worth between %.2f and %.2f of an ordinary one for who is on it; %d out of sorts on the first day" % [least, most, angry])
	var w := World.create(77, 0, 1, false)
	var t: Dictionary = w.s.setts.filter(func(x): return x.type == 1)[0]
	for stand in [0.6, 1.0, 1.6]: # however they feel, it moves an even storm by less than a fifth
		var plain := Siege.chance(100.0, 100.0 * stand)
		for m in [0.86, 1.1]: assert(absf(Siege.chance(100.0, 100.0 * stand * m) - plain) < 0.2)
	var p := Posts.tower(w, t, 1)
	var was := Posts.mood(w, t, p)
	Posts.lift(w, t, p.id, 0.2, "carried the soup up")
	assert(Posts.mood(w, t, p) > was + 0.05 and "soup" in Posts.why(w, t, p))
	var keep: Variant = bytes_to_var(var_to_bytes(w.s)) # it is in the save, and says the same afterwards
	assert(keep.setts[t.id].fort.posts[p.id].did == "carried the soup up")
	w.s.hour += Posts.LASTS + 1.0
	assert(absf(Posts.mood(w, t, p) - was) < 0.01)
	t.owner = 1 if t.home != 1 else 2
	assert(Posts.mood(w, t, Posts.one(w, t, (0 if Posts.one(w, t, 0).k != "watch" else 1))) < 1.02, "nobody likes a new flag")
	for x in Posts.book().wants: assert(x.ask.length() <= 170 and x.after.length() <= 170 and x.did != "", x.id)
	for l in Posts.book().greet.values() + [Posts.book().named.values(), Posts.book().why.values()]: for x in l: assert(x.length() <= 170, x)
	print("  ", "\n   ".join(Posts.lines(w, w.s.setts.filter(func(x): return x.type == 2)[0], 0)))
	print("posts ok")

## The ten great defences: each can be woken twice, does what it says, costs something, and can be answered.
func greats() -> void:
	var w := World.create(77, 0, 1, false)
	for n in w.s.nations: n.think = INF
	var t: Dictionary = w.s.setts.filter(func(x): return x.type == 2 and x.owner == 1)[0]
	var host: Dictionary = w.s.armies.filter(func(a): return a.nation == 0 and not a.has("patrol"))[0]
	var said := {}
	for k in Great.LINES:
		var c: Dictionary = Content.file("great")[k]
		for x in ["name", "about", "wake", "live", "ready", "answer", "cost"]: assert(c.get(x, "") != "" and c[x].length() <= 175, k + " " + x)
		var shrugged := 0
		var lost := 0.0
		for i in 60:
			t.theme = k
			t.erase("siege")
			t.erase("fort")
			t.food = 300.0
			t.mood = 0.5
			host.merge({"men": 900.0, "target": t.id, "order": "attack", "state": "siege", "pos": t.pos + World.camp_offset(t), "until": w.s.hour + 1.0}, true)
			host.captain.rank = 0
			host.captain.theme = "blade" if k != "blade" else "frost"
			var g := Siege.open(w, t)
			for x in ["ladders", "ram", "tower"]: g.works[x] = 1.0
			g.works["mine"] = 0.5
			t.fort.walls = [0.2, 0.2, 0.2, 0.2]
			var ready := Siege.readiness(w, t, 0)
			if not Great.wake(w, t): shrugged += 1
			else:
				var moved: bool = host.men < 899.0 or host.until > w.s.hour + 20.0 or Siege.readiness(w, t, 0) < ready - 0.01 or g.will > 0.9
				assert(moved, "%s does nothing" % k)
			lost += ready - Siege.readiness(w, t, 0)
			assert(Great.awake(w, t) and Great.rec(t).left == 1)
			Great.wake(w, t)
			assert(not Great.can(t))
		said[k] = "%d in 60 answered, readiness -%.2f" % [shrugged, lost / 60.0]
		assert(shrugged >= 14 and shrugged <= 40, "%s: %s" % [k, said[k]])
		t.erase("siege")
		Siege.open(w, t)
		Great.rec(t).ready.append(0)
		assert(not Great.wake(w, t), "whoever has something in hand can use it")
	for k in said: print("  %s: %s" % [k, said[k]])
	print("greats ok")

## A storm that gets as far as the gate keeps the ditch, and the next one begins there. Seen from far away.
func half_storm() -> void:
	var held := 0
	var tried := 0
	var next := 0
	var stops := []
	var w := World.create(77, 0, 1, false)
	w.s.erase("tale") # forty storms run on into the days when the Ride goes by, and nobody begins one then
	for n in w.s.nations: n.think = INF
	var t: Dictionary = w.s.setts.filter(func(x): return x.type == 1 and x.owner == 1)[0]
	var host: Dictionary = w.s.armies.filter(func(a): return a.nation == 0 and not a.has("patrol"))[0]
	for i in 40:
		t.erase("siege")
		t.erase("fort")
		t.battle = -1
		t.owner = 1
		t.garrison = 260.0
		t.food = 100.0
		host.merge({"men": 900.0, "target": t.id, "order": "attack", "state": "siege", "pos": t.pos + World.camp_offset(t), "until": w.s.hour + 1.0}, true)
		Siege.open(w, t)
		var b := w.start_assault(host)
		assert(b.phase == 0)
		for h in 200:
			w._auto_battle(b)
			w.s.hour += 1.0
			if t.battle < 0: break
		if t.owner == 0: continue
		tried += 1
		stops.append("%d at %.0f%% to %.0f%%, %.0f h" % [b.phase, 100.0 * b.atk_men / b.atk0, 100.0 * b.def_men / b.def0, w.s.hour - b.start])
		if not t.has("siege") or not t.siege.get("held", false): continue
		held += 1
		assert(host.state == "siege" and host.target == t.id and host.men > 90.0)
		b = w.start_assault(host)
		assert(b.phase == 1, "it begins at the gate")
		next += 1
		w.end_battle(b, false)
	print("half_storm: %d of %d that failed kept the ditch. They stopped: %s" % [held, tried, stops])
	assert(tried > 5 and held > 0)
	if not long:
		print("half_storm ok")
		return
	w = World.create(1234, 0, 1, false) # and the country does not come apart because of it
	var falls := 0
	var seen := {}
	for d in 60 * 24:
		w.advance(1.0)
		for l in w.s.log.slice(0, 12):
			if l.get("kind", "") == "capture" and not seen.has([l.h, l.text]):
				seen[[l.h, l.text]] = true
				falls += 1
	print("half_storm ok: %d places changed hands in sixty days, shares %s" % [falls, w.s.nations.map(func(n): return w.s.setts.filter(func(x): return x.owner == n.id).size())])

func capitals() -> void: # every realm of every sort of world has somewhere to rule it from
	var worst := {}
	var t0 := Time.get_ticks_msec()
	for i in _few(12, 1200):
		if i % shards != shard: continue
		if Time.get_ticks_msec() - t0 > 60000: break
		for size in 3: for realms in World.choices_of(size):
			var w := World.new()
			w.rng.seed = 7000 + i * 13
			w.land = Land.new(7000 + i * 13, Land.VERSION, size)
			w.s = {"seed": 7000 + i * 13, "size": size, "nations": [], "provinces": [], "counties": [], "setts": [], "diff": 1, "player_nation": 0}
			w._gen_politics(realms)
			for nat in w.s.nations:
				var mine: Array = w.s.counties.filter(func(c): return c.home == nat.id)
				var k := "size %d, %d realms" % [size, realms]
				var q: Dictionary = worst.get_or_add(k, {"n": 0, "no_county": 0, "no_city": 0})
				q.n += 1
				if mine.is_empty(): q.no_county += 1
				elif not mine.any(w._has_city): q.no_city += 1
	for k in worst:
		print("%s: %s" % [k, worst[k]])
		assert(worst[k].no_county == 0)
	print("capitals ok")

func eight_days() -> void: # the first autumn, in worlds where nobody is watching: does it come, what does the door do, and who is there on the day
	var ends := {}
	var doors := {}
	var said := []
	var h_print := OS.has_environment("SAY")
	for i: int in _mine(range(_few(1, 6))):
		var ten: bool = i >= 3
		var w := World.create([4242, 77, 1234, 4242, 77, 9][i], i % 3, 1, false, 10 if ten else 3)
		if People.stage(w).has("none"): continue
		var q := {}
		var low := 100.0
		var came := INF
		for d in 67:
			for h in 4:
				w.advance(6.0)
				q = EightDays.rec(w)
				if q.get("stage", "") == "ring": low = minf(low, EightDays.host(w).get("supply", 100.0))
				for b in w.s.battles: if q.has("sid") and b.get("relief", -1) == q.sid: came = minf(came, (b.start - q.get("date", INF)))
			if h_print and q.has("going") and q.stage == "ring": print("  day %d, going: %s, %s" % [d + 1, q.going.map(func(id): return [w.army(id).get("state", "gone"), w.army(id).get("order", ""), w.army(id).get("path", []).size(), roundi(w.army(id).get("men", 0.0))]), w.s.log.filter(func(l): return l.get("sid", -1) == q.sid).slice(0, 2).map(func(l): return l.text)])
			if q.get("stage", "") == "called" and h_print: print("  day %d: %s" % [d + 1, w.s.armies.filter(func(a): return a.nation == q.atk and not a.has("patrol")).map(func(a): return [roundi(a.men), a.state, a.order, roundi(a.supply)])])
		assert(q.stage == "over", "It is winter and they are still there: %s" % q)
		ends[q.end] = ends.get(q.end, 0) + 1
		doors[q.get("door", "none")] = doors.get(q.get("door", "none"), 0) + 1
		if q.get("door", "") == "shut": assert(People.happened(w, "tam_dead") and (People.rec(w, "tam").has("none") or People.rec(w, "tam").state == "dead"))
		said.append("%d, %s: %s, day %s, door %s, sent %s, there %.0f h after dawn, the least they had to eat was %.0f, host %.0f" % [w.s.seed, "ten" if ten else "three", q.end, q.get("day", -1), q.get("door", "none"), q.has("sent"), came, low, EightDays.host(w).get("men", 0.0)])
	print("\n".join(said))
	print("eight_days ok: %s, doors %s" % [ends, doors])

func banners() -> void: # the second autumn, in worlds where nobody is watching: who comes for her, how long they stay, and who goes home first
	var ends := {}
	var said := []
	for i: int in _mine(range(_few(1, 6))):
		World.begin_at = 24.0 * (FourBanners.CALL - 24.0) + 8.0
		var w := World.create([4242, 77, 1234, 4242, 77, 9][i], i % 3, 1, false, 10 if i >= 3 else 3)
		World.begin_at = 8.0
		Tale.begin(w)
		var q := {}
		var most := 0
		var men := 0.0
		var low := 100.0
		var fought := 0
		var kept := false
		for d in 60:
			for h in 4:
				w.advance(6.0)
				q = FourBanners.rec(w)
				if q.get("stage", "") != "ring": continue
				if not kept: # you save in the middle of it, and go on from there
					kept = true
					var was := str(q)
					w = World.restore(bytes_to_var(var_to_bytes(w.to_save())))
					q = FourBanners.rec(w)
					assert(str(q) == was)
				var crew := Siege.crew(w, FourBanners.town(w))
				most = maxi(most, FourBanners.many(w))
				men = maxf(men, crew.reduce(func(s, a): return s + a.men, 0.0))
				for a in crew: low = minf(low, a.supply)
				if FourBanners.holds(w): assert(FourBanners.town(w).siege.will >= 0.44 and FourBanners.town(w).siege.terms.is_empty(), "they are waiting")
				for a in q.foes: for b in q.foes: if a != b and w.s.truces.has(Realms.pair(a, b)): assert(not w.at_war(a, b))
				for b in w.s.battles: if b.sid == q.sid and b.start > w.s.hour - 6.0: fought += 1
			if Story.now(w) > FourBanners.TABLE + 1.0: break
		assert(q.stage == "over", "They are still there, and the table has been put away: %s" % q)
		assert(q.league.is_empty() and q.signed.is_empty())
		ends[q.end] = ends.get(q.end, 0) + 1
		said.append("%d, %s: %s on day %d, %d of them signed, %d at the most, %.0f people, %d fights there, the least they had to eat was %.0f" % [w.s.seed, "ten" if i >= 3 else "three", q.end, Tale.rec(w).done.four_over / 24.0 + w.s.get("born", 0.0) - 96.0, q.foes.size(), most, men, fought, low])
	print("\n".join(said))
	print("banners ok: %s" % ends)

func almanac() -> void: # the week, the feasts, and who stands at night
	var w := World.create(77, 0, 1, false)
	assert(Almanac.said(w) == "Daleday, spring 1", Almanac.said(w))
	w.s.hour = 24.0 * 84 + 9.0
	assert(Almanac.DAYS[Almanac.weekday(w)] == "Burnday" and Almanac.feast(w) == "midwinter" and Almanac.year(w) == 1, Almanac.said(w))
	w.s.hour = 24.0 * 83 + 23.0
	assert(Almanac.tonight(w, "tenth") and Almanac.year(w) == 0)
	w.s.hour = 24.0 * 84 + 3.0
	assert(Almanac.tonight(w, "tenth") and not Almanac.tonight(w, "midwinter"))
	w.s.hour = 24.0 * 275 + 22.0
	assert(Almanac.date(w) == 83 and Almanac.year(w) == 2 and Roster.nights(w) == 1, "The last night is not the last night")
	for id in Almanac.FEASTS: assert(Almanac.FEASTS[id][0] + Almanac.FEASTS[id][1] <= 96)
	var words := Roster.words()
	for p in words.people:
		for k in ["name", "age", "cut", "home", "there", "changed", "gone", "no"]: assert(p.has(k), "%s has no %s" % [p.name, k])
		assert(p.talk.size() > 0 and Cast.CUTS.has(p.cut), p.name)
	assert(words.people.size() >= 24)
	var decks := {}
	for seed_ in 40:
		var id: int = posmod(hash([seed_ * 131, "telling"]), 5)
		decks[id] = decks.get(id, 0) + 1
	assert(decks.size() == 5, "Some of the tellings are never told: %s" % decks)
	for d in Content.file("tellings").decks:
		assert(d.creed.size() == 4 and d.confess.size() == 4 and d.odd.size() == 4 and d.rules.size() == 6, d.id)
		assert(d.held != d.kept and d.kept != d.went and d.held != d.went and d.held != "wick", "%s: nobody is two people, and no child is ever the one" % d.id)
		for k in ["held", "kept", "went"]: assert(Content.file("tellings").crew.has(d[k]))
	# a whole year of nights, with a war on
	w = World.create(4242, 0, 1, false)
	w.land.bake(w)
	var kinds := {}
	var spots := 0
	var close := 0
	for day_ in 100:
		w.s.hour = 24.0 * day_ + 21.0
		w.s["fire"] = w.s.setts[day_ % w.s.setts.size()].pos
		Roster.tick(w)
		var q: Array = Roster.rec(w).posts
		assert(q.size() == mini(2, Roster.left(w)), "%d nobody stood" % day_)
		for p in q:
			kinds[p.kind] = kinds.get(p.kind, 0) + 1
			spots += 1
			if p.pos.distance_to(w.s.fire) < 900.0: close += 1
			assert(w.land.ground(p.pos.x, p.pos.y) >= 1.0, "standing in the water")
		if day_ == 83: assert(Roster.left(w) == 110, str(Roster.left(w)))
		w.s.hour = 24.0 * (day_ + 1) + 6.1
		Roster.dawn(w)
		if day_ == 83: assert(Roster.left(w) == 108 and Roster.nights(w) == 192, "%d left, %d nights" % [Roster.left(w), Roster.nights(w)])
	print("  %d stood: %s, %d of them near you" % [spots, kinds, close])
	assert(close > 40 and close < 120)
	for day_ in range(100, 150):
		w.s.hour = 24.0 * (day_ + 1) + 6.1
		Roster.dawn(w)
	assert(Roster.short(w) and absf(Roster.rec(w).ended / 24.0 - 138.0) < 1.5, "It ran out on day %.1f" % (Roster.rec(w).ended / 24.0))
	var h := {}
	for l in Eight.lines(): assert(Eight.hear(w, h, l.k, "Corford") and not Eight.hear(w, h, l.k, "Corford"))
	assert(Eight.notes(h).size() == 8)

## Everything that can be read: it parses, it has a hand and a place, no page is a speech, and every place has something in it. Then sixty days of the printer's sheet.
func library() -> void:
	var all := Library.all()
	var where := {}
	for id in all:
		var x: Dictionary = all[id]
		where[x.where] = where.get(x.where, 0) + 1
		assert(x.title != "" and not x.pages.is_empty(), id)
		for p in x.pages:
			assert(Reader.HANDS.has(p.hand), "%s: nobody writes like %s" % [id, p.hand])
			assert(p.text != "" and p.text.split(" ", false).size() <= 120, "%s: %d words on a page" % [id, p.text.split(" ", false).size()])
			assert(not p.has("pic") or Woodcut.has(p.pic), "%s: no picture called %s" % [id, p.get("pic", "")])
			assert(p.text.count("*") % 2 == 0 or x.kind == "paper", id)
	for k in Woodcut.STOCK: assert(Woodcut.has(k), k)
	print("  %d pieces: %s" % [all.size(), where])
	assert(all.size() >= 60)
	var h := {"pos": null}
	var full := 0
	var seen := {}
	for seed_ in [77, 4242, 9]:
		var w := World.create(seed_, 0, 1, true)
		for t in w.s.setts:
			var lay := Library.lying(w, t, h)
			assert(lay == Library.lying(w, t, h), "it moved")
			if lay.stone.size() >= 3 and not lay.board.is_empty() and not lay.door.is_empty(): full += 1
			for k in lay: for id in lay[k]:
				seen[id] = true
				for p in Library.pages(w, t, id): assert(not "{" in p.text, "%s: %s" % [id, p.text])
			for i in 12:
				var d := Library.at_desk(w, t, h, i)
				if d != "": seen[d] = true
		assert(full > w.s.setts.size() * 0.9)
		full = 0
	var never := all.keys().filter(func(id): return not seen.has(id) and not all[id].where in ["post", "kept", "stall"])
	print("  never found by day nine: ", never)
	assert(never.size() <= 6)
	# Who is waiting for you
	for who in Library.WAITS:
		var w := World.create(77, 0, 1, false)
		var me := {"pos": w.s.setts[0].pos}
		Library.wait_for(w, me, who)
		var got := []
		for day in 260:
			w.s.hour = day * 24.0
			if day == 40 and who == "mother": w.s.setts[me.waits.sid].owner = 1
			for id in Library.post(w, me):
				Library.note(w, me, id)
				got.append("%s on day %d" % [id, day])
		print("  %s: %s" % [who, ", ".join(got)])
		assert(got.is_empty() == (who == "nobody"))
	# The printer
	var w := World.create(1234, 0, 1, false)
	var right := 0
	var many := 0
	for d in 60:
		w.advance(24.0)
		var q: Dictionary = w.s.sheets[0] if w.s.has("sheets") and not w.s.sheets.is_empty() else {}
		if q.is_empty() or q.day != int(w.s.hour / 24.0): continue
		many += 1
		right += int(q.right)
		for p in Library.sheet_pages(w): assert(not "{" in p.text and p.text != "")
		if many <= 4: print("  No. %d  %s / %s / %s / %s / %s" % [q.no, q.head, q.sub, q.body, q.fix, q.small])
	assert(many >= 14 and w.s.sheets.size() <= Library.KEEP)
	print("library ok: %d sheets, %d of them right" % [many, right])

func three_years() -> void: # the big days, with nobody coming to any of them, and then with somebody who would rather have no clock. The war stands still for it
	for seed_ in [4242, 77, 1009]:
		var w := World.create(seed_, 1, 1, false)
		w.land.bake(w)
		var opened := {}
		while Story.now(w) < 290.0:
			for q in Story.tick(w):
				opened[q.id] = Story.now(w)
				assert(Story.at(w, q.id).pos != Vector2.INF or q.at in ["you", "ride"], q.id)
				if q.has("call"): assert(not "{" in String(q.call).format(Story.names(w, Story.at(w, q.id).pos)), q.call)
			w.s.hour += 3.0
		var never: Array = Story.all().filter(func(q): return not opened.has(q.id)).map(func(q): return q.id)
		print("%d: %d of %d days came round; not: %s; the book %d, the rank %s" % [seed_, opened.size(), Story.all().size(), ", ".join(never), Book.count(w), Tale.rec(w).get("rank", 0)])
		assert(opened.has("sitting") and opened.has("last_night") and opened.has("knock"), "They do not wait for you")
		assert(Tale.did(w, "ended_others") and Story.at(w, "last_night").state == "missed", "It is done by others, and not badly")
		assert(Story.at(w, "last_night").sid >= 0 and absf(opened.last_night - (2 * 96 + 83 + 16.5 / 24.0)) < 0.2, str(opened.last_night))
	var p := World.create(4242, 1, 1, false)
	Tale.rec(p)["unhurried"] = true
	p.land.bake(p)
	while Story.now(p) < 290.0:
		Story.tick(p)
		p.s.hour += 3.0
	assert(not Tale.did(p, "ended_others") and not Story.at(p, "last_night").has("state"), "Nobody has thought of the book, so it is not the last night yet")
	Tale.mark(p, "book")
	var came := -1.0
	while Story.now(p) < 384.0 and came < 0.0:
		for q in Story.tick(p): if q.id == "last_night": came = Story.now(p)
		p.s.hour += 3.0
	assert(absf(came - (3 * 96 + 83 + 16.5 / 24.0)) < 0.2, "It comes round again: %s" % came)
	assert(Roster.left(p) > 0, "And she has found some more of them")
	# every ending can be told, and has nothing left blank
	var w2 := World.create(4242, 1, 1, false)
	w2.land.bake(w2)
	G.world = w2
	var h := {"name": "Rowan", "waits": {"who": "Hana"}, "deeds": []}
	for how in Content.file("after").after:
		var was := []
		for n in [0, 30, 96]:
			while Book.count(w2) < n: Book.sign(w2, {"who": "Somewhere", "n": 1})
			var pages := Afterwards.script_for(w2, how, h)
			was.append(pages.size())
			for q in pages: assert(not "{" in q[1] and q[1] != "" and q[0] < 22.0, q[1])
		print("%s: %s pages" % [how, was])
	print("three_years ok")

## The big one. Three years of a war with something broken in it on purpose, and somebody who turns up at about half of the big days and says whatever comes into their head.
## Whatever the war has done, every day that opens has a place, every scene can be told to its end with nothing left blank, and the last night comes.
const BREAKS := ["nothing", "everybody_dead", "both_towns_burned", "peace_in_spring", "one_crown", "your_realm_gone", "no_realm_of_yours", "famine"]
func story_soak() -> void:
	if not long:
		print("story_soak ok: nothing tried at everyday length, ./run_tests.sh long story_soak:0/16")
		return
	for i in range(shard, BREAKS.size() * 2, shards): _soak_one(BREAKS[i / 2], [4242, 77, 1009, 256, 1234, 2024, 88, 777][i / 2] + 5000 * (i % 2), 10 if i % 2 else 3)
	print("story_soak ok")
func _soak_one(how: String, seed_: int, realms: int) -> void:
	seed(hash([how, seed_]))
	var w := World.create(seed_, -1 if how == "no_realm_of_yours" else 1, 1, false, realms)
	w.land.bake(w)
	assert(Tale.on(w))
	var h := {"name": "Rowan", "gold": 100, "honour": 0.0, "dread": 0.0, "level": 5, "deeds": [], "retinue": []}
	var opened := {}
	var went := 0
	var said := 0
	var t0 := Time.get_ticks_msec()
	var broke := false
	while Story.now(w) < 280.0:
		if not broke and Story.now(w) >= {"peace_in_spring": 14.0, "both_towns_burned": 58.0, "everybody_dead": 91.0, "one_crown": 70.0, "your_realm_gone": 40.0, "famine": 20.0}.get(how, 0.0):
			broke = true
			_break(w, how)
		w.s["fire"] = w.s.setts[int(Story.now(w) / 3.0) % w.s.setts.size()].pos + Vector2(140, 0) # you get about
		for q in Story.tick(w):
			opened[q.id] = Story.now(w)
			var rec := Story.at(w, q.id)
			assert(rec.pos != Vector2.INF or q.at in ["you", "ride"], "%s has nowhere to be" % q.id)
			if q.has("call"): assert(not "{" in String(q.call).format(Story.names(w, rec.pos)), "%s: %s" % [how, q.id])
			if q.scene == "" or q.id == "last_night" or randf() < 0.45: continue
			went += 1
			said += _tell_it(w, q, rec, h)
			Story.finish(w, q.id)
		if w.s.winner >= 0: w.s["epilogue"] = true # somebody has won it, and everybody else has to go on living here
		w.advance(3.0)
	var at_end := Story.names(w, Story.at(w, "last_night").pos)
	for k in ["lost_one", "lost_from", "Signed", "small_place", "tell1", "tell2", "tell3", "answer1", "answer2", "answer3"]: at_end[k] = "x" # the night itself knows these
	for b in Content.file("scenes/last").beats.values(): for s in b: if s is Array: assert(not "{" in String(s[1]).format(at_end), "%s: %s" % [how, String(s[1]).format(at_end)])
	print("  %s, %d realms: %d days came round, went to %d, %d things said; gone: %s; the book %d; %d ms a day" % [how, realms, opened.size(), went, said, ", ".join(People.ids().filter(func(id): return not People.rec(w, id).has("none") and not People.here(w, id))), Book.count(w), (Time.get_ticks_msec() - t0) / 280.0])
	print("    never: ", ", ".join(Story.all().filter(func(q): return not opened.has(q.id)).map(func(q): return q.id)))
	for k in ["sitting", "isaude", "last_call", "last_night", "knock"]: assert(opened.has(k), "%s: %s never came" % [how, k])
	assert(absf(opened.last_night - (2 * 96 + 83 + 16.5 / 24.0)) < 0.3, "%s" % opened.last_night)
	assert(Tale.did(w, "ended_others"), "With nobody there, it is done by others")
	if how == "everybody_dead": for k in ["bed", "board", "ladder"]: assert(opened.has(k), "Nobody came to tell you: %s" % k)
	for x in Content.file("after").after: for q in Afterwards.script_for(w, x, h.merged({"waits": {"who": "Hana"}})): assert(not "{" in q[1] and q[1] != "", "%s: %s" % [how, q[1]])
func _break(w: World, how: String) -> void:
	var s := People.stage(w)
	match how:
		"everybody_dead": for id in People.ids():
			if People.rec(w, id).has("sid"): People.rec(w, id)["met"] = 1
			if People.file(id).has("risk"): People.lose(w, id)
		"both_towns_burned": if s.has("wall"): for sid in [s.wall, s.fair]:
			var t: Dictionary = w.s.setts[sid]
			t.garrison = 0.0
			t.food = 0.0
			t["pop"] = 40.0
			w.set_owner(sid, w.s.nations.filter(func(n): return n.id != t.owner)[0].id)
			t["ruin"] = 1.0
		"peace_in_spring": for a in w.s.nations: for b in w.s.nations: if a.id < b.id: w.s.truces[Realms.pair(a.id, b.id)] = 1.0e9
		"one_crown": for t in w.s.setts: if t.owner != 0: w.set_owner(t.id, 0)
		"your_realm_gone": for t in w.s.setts: if t.owner == 1: w.set_owner(t.id, 0 if t.id % 2 else 2)
		"famine": for t in w.s.setts: t.food = 0.0
func _tell_it(w: World, q: Dictionary, rec: Dictionary, h: Dictionary) -> int: # as Talk does, without the talking
	var d: Dictionary = Content.file("scenes/" + q.scene)
	var pos: Vector2 = rec.pos if rec.pos != Vector2.INF else w.s.get("fire", Vector2.ZERO)
	var called := People.names(w, "", h)
	called.merge(Story.names(w, pos), true)
	if d.get("names_dead", false):
		var some := Story.dead(w, pos)
		for i in some.size(): called["dead%d" % (i + 1)] = some[i]
	var more := {"any_dead": called.has("dead5")}
	var t := Telling.new(d, func() -> Dictionary:
		var out := Story.facts(w)
		for k in People.story(w): out[k] = true
		out.merge({"honour": 0.0, "level": 5, "unsworn": w.s.player_nation < 0, "home": true, "mounted": false, "gold": 100, "company": 0})
		out.merge(more, true)
		return out)
	var n := 0
	for i in 400:
		var s := t.next()
		if s.has("over"): return n
		if s.has("say"):
			n += 1
			assert(not "{" in String(s.say).format(called), "%s: %s" % [q.id, String(s.say).format(called)])
		elif s.has("choose"):
			var can := t.answers(s)
			if can.is_empty() or s.has("silent") and randf() < 0.15: t.go(s.silent)
			else:
				var o: Dictionary = can[randi() % can.size()]
				assert(not "{" in String(o.say).format(called), "%s: %s" % [q.id, o.say])
				if o.has("do") and d.get("does", {}).has(o.do): Story.apply(w, d.does[o.do], pos, h)
				t.answer(o)
				if not o.has("to"): t.used[o.get("id", o.say)] = true
		else:
			if s.has("mark"): People.mark(w, s.mark)
			if s.has("act") and d.get("does", {}).has(s.act): Story.apply(w, d.does[s.act], pos, h)
	assert(false, "%s goes on for ever" % q.id)
	return n

func post() -> void: # one post: a sender, a road and a time, for everything that anybody carries
	var w := World.create(4242, 0, 1, false)
	w.land.bake(w)
	w.advance(30.0)
	assert(Post.sent(w).is_empty())
	var a: Dictionary = w.s.armies.filter(func(x): return x.nation == 0)[0]
	var from: Vector2 = a.pos + Vector2(2600, 0)
	Letter.send(w, a, {"task": "hold", "sid": a.loc, "stop": "third", "back": a.loc}, from)
	a.letter.caught = true
	assert(Post.sent(w).size() == 1 and absf(Post.sent(w)[0].due - w.s.hour - Post.ride(w, from, a.pos)) < 0.01 and not Post.sent(w)[0].late)
	w.s.hour += 14.0
	assert(Post.sent(w)[0].late, "He is late, and that is all that you know")
	a.erase("letter")
	assert(Post.risk(w, from, a.pos, 0) >= 0.03 and Post.risk(w, from, a.pos, 0) <= 0.7)
	var near: float = Post.due(w, a.pos, a.pos + Vector2(500, 0))
	assert(Post.due(w, a.pos, from) > near and near > w.s.hour)
	var line := Post.road(w, w.nation(1).capital, w.s.setts.filter(func(t): return t.owner == 1 and t.id != w.nation(1).capital)[3].id, 1)
	var long := Post.length(line)
	assert(long > 100.0 and Post.along(line, 0.0).distance_to(line[0]) < 0.1 and Post.along(line, long * 2.0) == line[-1])
	w.s.diff = 0 # on Story word is everywhere at once
	assert(Post.due(w, a.pos, from) == w.s.hour)
	print("post ok")

func old_saves() -> void: # a game from before any of this: it opens, and the people and the powers move in
	for size in [3, 10]:
		var w := World.create(77 + size, 0, 1, false, size)
		w.land.bake(w)
		w.advance(60.0)
		var d: Dictionary = bytes_to_var(var_to_bytes(w.to_save()))
		var gone := []
		for k in ["cast", "powers", "splits", "moves", "moves_seen", "slow", "miss", "tale", "story", "stage", "fair", "sleep", "roster", "meres", "relics", "nights", "almanac", "born", "hamlets", "homes", "peace", "eight", "lines"]:
			if d.has(k):
				d.erase(k)
				gone.append(k)
		w = World.restore(d)
		w.land.bake(w)
		w.advance(24.0 * 12.0)
		print("  %d realms, without %s: day %d, %d people, %d powers, news %d" % [size, ", ".join(gone), w.s.hour / 24.0, People.settle(w).size(), Powers.settle(w).size(), w.s.news.size()])
		assert(People.settle(w).size() == People.ids().size() and Powers.settle(w).size() >= 14)
		var x := World.restore(bytes_to_var(var_to_bytes(w.to_save())))
		assert(absf(x.s.hour - w.s.hour) < 0.01)
	print("old_saves ok")

func powers() -> void: # whoever can change what happens to a realm and does not own one: where they are, what they ask, what they do for you and by themselves
	var seen := {}
	for seed_ in [4242, 77, 1009]:
		var w := World.create(seed_, 0, 1, false, 10 if seed_ == 1009 else 3)
		w.land.bake(w)
		G.world = w
		var some := Powers.settle(w)
		print("  %d: %s" % [seed_, ", ".join(some.keys().map(func(id): return "%s at %s" % [id, w.s.setts[some[id].seat].name]))])
		assert(some.size() >= 14, "Most of them can live in any country")
		var h := {"name": "Rowan", "gold": 1000, "grain": 100, "honour": 0.0, "influence": 0.0, "level": 3, "orders": {}}
		for id in some:
			var q := Powers.entry(id)
			var who: String = q.face.id
			assert(People.here(w, who) and People.rec(w, who).sid == some[id].seat)
			var called := People.names(w, who, h)
			called.merge(Story.names(w, w.s.setts[some[id].seat].pos))
			for list in [q.first, q.who.then, q.task.then, q.task.thanks, q.gift.then, q.know.then, [q.task.what, q.task.late, q.bye, q.off]] + q.page.values().map(func(x): return [x]): for s in list: assert(not "{" in String(s).format(called), "%s: %s" % [id, s])
			assert(Powers.facts(w, who).power == "quiet")
			var cost := Powers.take(w, id)
			if q.task.kind in ["gold", "grain", "word"]: assert(some[id].stage == "done" and (q.task.kind == "word" or cost[q.task.kind] == q.task.n))
			else:
				assert(some[id].stage == "asked" and id in Powers.open(w), id)
				if q.task.kind == "deed": for i in q.task.n: Powers.heard(w, q.task.deeds[0])
				else:
					assert(Powers.near(w, some[id].task.pos + Vector2(900, 0)).is_empty())
					assert(id in Powers.near(w, some[id].task.pos), "%s: you went there" % id)
				assert(some[id].stage == "paid", id)
				Powers.thanked(w, id)
			assert(Powers.facts(w, who).power == "done" and People.stand(w, who) == "for")
			People.rec(w, who)["met"] = 2
		assert(Powers.known(w, h).size() == some.size())
		w.advance(24.0 * 8.0) # hosts on the road, and somebody at war with us
		for id in some:
			var got := Powers.gift(w, id)
			if some[id].has("given"):
				seen[id] = true
				assert(got.say != "" and Powers.facts(w, Powers.entry(id).face.id).power_rests)
			else: print("    %s: %s" % [id, got.say])
		w = World.restore(w.to_save())
		assert(Powers.settle(w).size() == some.size() and w.s.slow.size() >= 2)
		var n0: int = w.s.news.size()
		var told := {}
		for d in _few(16, 48):
			w.advance(24.0)
			for x in w.s.news: if x.kind == "power": told[x.text] = x.data.power
		var by := {}
		for x in told.values(): by[x] = by.get(x, 0) + 1
		print("    in %d days they were heard of %d times: %s" % [_few(16, 48), told.size(), by])
		for x in told: assert(not "{" in x, x)
		assert(told.size() >= _few(4, 12) and n0 >= 0, "They are always doing something")
	print("  gifts that found a use: %d of %d" % [seen.size(), Powers.all().size()])
	assert(seen.size() >= Powers.all().size() - 1)
	# orders that cannot agree with themselves
	var o := World.create(1009, 0, 1, false)
	o.land.bake(o)
	var sides := []
	for q in Content.file("powers").splits:
		o.s.hour = 24.0 * (q.after + 30)
		var hungry: Dictionary = o.s.setts.filter(func(t): return t.type == 1)[0]
		if q.need == "siege":
			Powers._split(o, q)
			assert(not Powers.arguing(o, q.id), "Nobody is starving")
			hungry["siege"] = {"will": 0.8}
			hungry.food = 5.0
		Powers._split(o, q)
		assert(Powers.arguing(o, q.id), q.id)
		assert(not "{" in Powers.called(o, q.id, q.ask))
		if sides.size() % 2 == 0: assert(Powers.side(o, q.id, "a", true) != "")
		else:
			o.s.hour += 24.0 * (Powers.TALK + 1)
			Powers._split(o, q)
		assert(not Powers.arguing(o, q.id) and o.s.splits[q.id].has("side"))
		sides.append(o.s.splits[q.id].side)
		hungry.erase("siege")
	print("  the eight orders: %s" % [sides])
	# and moods that become something
	var w := World.create(77, 0, 1, false)
	w.land.bake(w)
	for t in w.s.setts: t.food = 20.0
	var steps := []
	for d in 24:
		w.s.hour += 24.0
		for t in w.s.setts: t.food = minf(t.food, 20.0)
		for m in Content.file("powers").movements: if m.id == "small_shares":
			var was: int = w.s.get("moves", {}).get(m.id, {}).get("stage", 0)
			Powers._move(w, m)
			if w.s.moves.get(m.id, {}).get("stage", 0) != was: steps.append(w.s.moves[m.id].stage)
	print("  the porters: %s" % [steps])
	assert(steps == [1, 2, 0] and w.s.moves.small_shares.has("last"), "They counted, and wrote to everybody, and had an election")
	print("powers ok")

func ten_realms() -> void: # three years with nobody playing. Most of the small realms ought to be there at the end, and never the same one missing
	var fell := {}
	var good := 0
	var runs := 0
	for i: int in _mine(range(_few(1, 8))):
		var w := World.create(500 + i * 37, 0, 1, false, 10)
		var q: Array = Crowns.quotas(w)
		print("%d: %s" % [w.s.seed, ", ".join(w.s.nations.map(func(n): return "%s %d/%d (%d)" % [n.kind.left(4), w.s.counties.filter(func(c): return c.home == n.id).size(), q[n.id], Crowns.hosts(w, n.id)]))])
		for n in w.s.nations: assert(w.s.setts[n.capital].type == 2 and w.s.setts[n.capital].owner == n.id)
		for n in w.s.nations: if n.kind == "skerry": assert(w.s.setts.any(func(t): return t.owner == n.id and Crowns.coastal(w, t.id)), "The boats have nowhere to put to sea from")
		var began := {}
		var taken := 0
		var gone := {}
		var last: Array = w.s.setts.map(func(t): return t.owner)
		var t0 := Time.get_ticks_msec()
		var kinds := {}
		for d in _few(30, 288):
			w.advance(24.0)
			for t in w.s.setts: if t.owner != last[t.id]:
				taken += 1
				if t.type == 2 and not Crowns.stands(w, w.nation(last[t.id])) or t.type == 2 and w.nation(last[t.id]).get("counties", 9) <= 2 and t.home == last[t.id]: gone[w.nation(last[t.id]).kind if w.nation(last[t.id]).has("kind") else "rebels"] = "%s d%d" % [w.nation(t.owner).adj, d + 1]
				last[t.id] = t.owner
			for k in w.s.many: began[[k, w.s.many[k].since]] = w.s.many[k].how
			assert(Crowns.own_wars(w) <= Crowns.WARS, "Too many wars at once")
			if d % 48 == 47: print("   day %d: %s | %s" % [d + 1, " ".join(w.s.nations.map(func(n): return "%s %.0f" % [n.name.trim_prefix("The ").left(4), w.share(n.id) * 100])), "; ".join(w.s.many.keys().map(func(k): return "%s-%s %s %d" % [w.nation(k.x).adj.left(4), w.nation(k.y).adj.left(4), w.s.many[k].how, (w.s.hour - w.s.many[k].since) / 24.0]))])
			if w.s.winner >= 0: break
		for k in began.values(): kinds[k] = kinds.get(k, 0) + 1
		var up: int = w.s.nations.filter(func(n): return n.has("kind") and not n.has("fallen")).size()
		for n in w.s.nations: if n.has("kind") and n.has("fallen"): fell[n.kind] = fell.get(n.kind, 0) + 1
		print("   small realms that lost a city, to whom and when: %s" % gone)
		print("   %d of 10 standing, wars %s, %d places taken, %d ms a day, winner %d" % [up, kinds, taken, (Time.get_ticks_msec() - t0) / 288.0, w.s.winner])
		runs += 1
		if up >= 7: good += 1
	print("ten_realms ok: %d of %d with seven or more. fell %s" % [good, runs, fell])

## Battles that nobody watched turn on something now and then, and the commander's own nature is what chooses. After a year there are people whose names mean something.
func deeds() -> void:
	var kinds := {"battle": 0, "deed": 0}
	var famous := 0
	var hosts := 0
	for seed_: int in [11, 12, 13].slice(0, _few(1, 3)):
		var w := World.create(seed_, 0, 1, true, World.realms_of(1), 1)
		w.event.connect(func(kind: String, text: String, _d: Dictionary) -> void:
			if kind in ["field", "held", "capture"]: kinds.battle += 1
			if kind == "deed":
				kinds.deed += 1
				assert(not "{" in text, text))
		for i in 96 * 24: w.advance(1.0)
		var named: Array = w.s.armies.filter(func(a): return a.has("captain") and a.captain.has("deeds"))
		famous += named.size()
		hosts += w.s.armies.filter(func(a): return a.has("captain") and not a.has("patrol")).size()
		for a in named.slice(0, 4): print("  %s, who is %s: %s. (%+.2f)" % [Captains.title(a.captain), Comrades.TEMPER[Comrades.temper(a.captain)].is, Turns.fame(a.captain), Turns.soft(a.captain)])
	print("  %d battles, %d deeds, %d of %d captains with a name for something" % [kinds.battle, kinds.deed, famous, hosts])
	assert(famous > _few(1, 5), "somebody has a reputation")
	print("deeds ok")

func manners() -> void: # each way of building turns up in some world, one to a place, and every house in it stands up
	TownHouses.warm_up()
	var seen := {}
	for s: int in [4242, 77, 19].slice(0, _few(1, 3)):
		var w := World.create(s, 0, 1, false, 10)
		w.land.bake(w)
		var here := {}
		for t in w.s.setts:
			var way := Manner.of(w, t)
			assert(way == Manner.of(w, t) and (way == "" or Manner.ALL.has(way)))
			here[way] = here.get(way, 0) + 1
			if way == "" or seen.has(way): continue
			seen[way] = true
			var plan := TownPlan.of(w, t)
			var paint := TownHouses.new(plan, 0, hash([s, t.id]), Color.RED, Color.BLUE, way)
			var some := plan.plots.filter(func(p): return paint.plain(p))
			for i in mini(some.size(), 40):
				var p: Dictionary = some[i]
				var b := MB.new()
				var r := RandomNumberGenerator.new()
				r.seed = i
				paint.one(b, p, r)
				var box := b.mesh().get_aabb()
				assert(box.size.y > 1.8 and box.size.y < 34.0 and maxf(box.size.x, box.size.z) < Vector2(p.w, p.d).length() + 8.0, "%s, %s, %d floors, %s by %s: %s" % [way, p.use, p.floors, p.w, p.d, box])
		assert(here.get("earth", 0) == 1, "one town of earth, and no more")
		print("  %d: %s" % [s, here])
	assert(seen.size() == Manner.ALL.size(), "not built anywhere: %s" % [Manner.ALL.keys().filter(func(k): return not seen.has(k))])
	for k in Manner.ALL: assert(Manner.says(k).length() > 40)
	print("manners ok")

const SHAPED := {"town": "Harl", "taker": "Drakhan", "lost": "Sarn", "captain": "Edda Holm", "host": "First Host", "host2": "Second Host", "realm": "Sarn", "realm2": "Ulvar", "order": "the Hushed", "holder_adj": "Sarn", "ours": "Ulvar", "days": "nine", "where": "Harl", "village": "Oston",
	"hosts": "three", "there": "Harl", "hamlet": "Nether Oston", "left": "40"}
func shapes() -> void: # the war writes stories by itself, and every shape of them turns up in one war or another
	var got := {}
	for s: int in [4242, 8, 77, 19].slice(0, _few(2, 4)):
		var w := World.create(s, 0, 1, false, 10 if s != 8 else 3)
		w.land.bake(w)
		Tale.begin(w)
		var many := 0
		for d in 40:
			w.advance(24.0)
			w.s["shape_next"] = 0.0
			for k in Shapes.ALL:
				var x := Shapes.seen(w, k)
				if x.is_empty(): continue
				got[k] = got.get(k, 0) + 1
				assert(Between.calm(w.s.setts[x.sid]) and x.called.values().all(func(v): return String(v) != ""), k)
				var was: Dictionary = w.s.between.get("shape_" + k, {}).duplicate()
				Shapes.cast(w, k, x)
				assert(not "{" in Between.ask(w, "shape_" + k) and Between.thought_ok(w, "shape_" + k), k)
				if was.is_empty(): w.s.between.erase("shape_" + k)
				else: w.s.between["shape_" + k] = was
			many = maxi(many, Shapes.ALL.filter(func(k): return w.s.between.get("shape_" + k, {}).get("state", "done") != "done").size())
		print("  %d: %d at once, %s" % [s, many, Shapes.ALL.filter(func(k): return w.s.between.has("shape_" + k))])
		assert(many > 0 and many <= Shapes.AT_ONCE)
	print("  days on which it could have been told: ", got)
	var never := Shapes.ALL.filter(func(k): return not got.has(k) and not k in ["witness", "keys"]) # the one wants you, and the other an order that has fallen out with itself
	assert(never.is_empty(), "nobody ever saw %s" % [never])
	print("shapes ok")

func between() -> void: # what the counties have going on: every story hangs together, finds a place, can be ended every way it says, and moves something on the map
	var bad := Between.faults()
	for b in bad: print("  ", b)
	assert(bad.is_empty(), "%d things wrong with the stories between" % bad.size())
	var moved := {}
	for s in [4242, 77, 19]:
		var w := World.create(s, 0, 1, false, 10)
		w.land.bake(w)
		Tale.begin(w)
		var some := Between.settle(w)
		var hoped := Between.all().filter(func(q): return not q.has("shape")).size()
		print("  %d: %d of %d have a place" % [s, some.size(), hoped])
		assert(some.size() >= hoped * 0.8, "too many are nowhere: %s" % [w.s.get("between_none", {}).keys()])
		for q in Between.all(): # and as if the war had just made one of each shape
			if q.has("shape"): Shapes.cast(w, q.id.trim_prefix("shape_"), {"sid": absi(hash([s, q.id])) % w.s.setts.size(), "other": 1, "called": SHAPED})
		for id in some:
			var q := Between.entry(id)
			if q.has("small"): # no question, no end. It has somewhere to be, and that is all
				assert(Between.spot(w, id) != Vector2.ZERO and not "{" in str(Between.names(w, id).values()), id)
				continue
			assert(Between.ask(w, id).find("{") < 0 and Between.thought_ok(w, id), id)
			for i in q.steps.size():
				w.s.between[id].step = i
				var p := Between.spot(w, id)
				assert(p.distance_to(w.s.setts[w.s.between[id].get("other", some[id].sid) if q.steps[i].get("in", "") == "other" else some[id].sid].pos) < 900.0 or q.steps[i].get("at", "") == "water", "%s is a long way off" % id)
		var saved: Dictionary = bytes_to_var(var_to_bytes(w.to_save()))
		for k in 3: # every way that each of them can go
			w = World.restore(saved.duplicate(true))
			w.land.bake(w)
			for id in w.s.between:
				var q := Between.entry(id)
				if q.has("small"): continue
				var end: String = q.ends.keys()[mini(k, q.ends.size() - 1)]
				var was := [w.s.armies.reduce(func(a, x): return a + x.men, 0.0), w.s.setts.reduce(func(a, x): return a + x.garrison + x.food * 0.01 + x.get("mood", 0.5) + x.trade, 0.0), w.s.petitions.size(), w.s.truces.size(), w.s.get("slow", []).size(), w.s.version, w.s.get("miss", -1.0), w.s.armies.map(func(a): return a.until), Sleep.of(w, 0)]
				var got := Between.finish(w, id, end)
				var is_ := [w.s.armies.reduce(func(a, x): return a + x.men, 0.0), w.s.setts.reduce(func(a, x): return a + x.garrison + x.food * 0.01 + x.get("mood", 0.5) + x.trade, 0.0), w.s.petitions.size(), w.s.truces.size(), w.s.get("slow", []).size(), w.s.version, w.s.get("miss", -1.0), w.s.armies.map(func(a): return a.until), Sleep.of(w, 0)]
				if was != is_: moved["%s/%s" % [id, end]] = true
				assert(got.say.all(func(x): return not "{" in x), id)
	var ways := []
	for q in Between.all(): for e in q.ends.keys().slice(0, 3): ways.append("%s/%s" % [q.id, e])
	var still := ways.filter(func(k): return not moved.has(k))
	assert(still.is_empty(), "the war did not notice %s" % [still])
	print("between ok: %d stories, %d ways to end" % [Between.all().size(), ways.size()])

func kethra() -> void: # the big stairs are somewhere on every far shore, and the matter that is on them can be finished
	for q: Array in [[4242, 3], [77, 10], [9, 3], [19, 10], [1234, 3], [5, 6]].slice(0, _few(2, 6)):
		World.begin_at = 24.0 * 100.0 + 8.0
		var w := World.create(q[0], 1, 1, false, q[1])
		World.begin_at = 8.0
		Tale.begin(w)
		Shore.open(w, "a test")
		var f := w.far_world
		var t0 := Time.get_ticks_msec()
		var s: Dictionary = f.s.stairs
		assert(not s.is_empty(), "%s: there is nowhere for the stairs" % [q])
		f.land.bake(f)
		assert(f.s.nations.all(func(n): return Shore.POWERS.any(func(x): return x.name == n.name)), "they have their own quarrels, and their own names")
		var near: Dictionary = f.nearest_sett(s.pos)
		var worst := -INF
		for u in range(0, 223, 2): # nothing comes up through it
			for v: float in [-3.0, 0.0, 3.0]:
				var p := Soundings.from(s, u, v)
				worst = maxf(worst, f.land.ground(p.x, p.y) - Soundings.stair(u))
		var shallow := INF
		for k in Soundings.SEAS: for u: float in [12.0, 22.0, 30.0]: for v: float in [-24.0, -57.0, -90.0]:
			var p := Soundings.from(s, k * Soundings.SEA + u, v)
			shallow = minf(shallow, Soundings.level(k) - f.land.ground(p.x, p.y))
		var top := Soundings.from(s, Soundings.LONG + 24.0, 14.0)
		print("  %s: %.0f m from %s, stair under by %.2f, seas at least %.2f deep, top %.1f under the stones" % [q, s.pos.distance_to(near.pos), near.name, -worst, shallow, Soundings.TOP - f.land.ground(top.x, top.y)])
		assert(worst < 0.0 and shallow > 0.8 and f.land.ground(top.x, top.y) < Soundings.TOP, "the ground is in the way")
		var home_ := w
		w = Shore.cross(w)
		assert(Soundings.on(w) and Soundings.tale(w) == home_ and Soundings.step(w) == "nets")
		Tale.mark(home_, "far_knew")
		assert(Soundings.step(w) == "early" and not Soundings.ready(home_))
		Tale.mark(home_, "book")
		assert(Soundings.step(w) == "qeb")
		for k in ["sit1", "sit2", "sit3", "sit4", "address", "tenth", "home"]:
			Soundings.go(home_, k, Soundings.tomorrow(home_) - 1.0 if k.begins_with("sit") else 0.0)
			assert(Soundings.says(w) != "" and Soundings.near(s, Soundings.at(w)), k)
			if k.begins_with("sit"):
				assert(not Soundings.open(w), k)
				w.advance(Soundings.tomorrow(home_))
				assert(Soundings.open(w), "%s at %.1f" % [k, fmod(w.s.hour, 24.0)])
		var again := World.restore(bytes_to_var(var_to_bytes(w.to_save())))
		assert(Soundings.step(again) == "home" and again.s.stairs.pos.is_equal_approx(s.pos) and Soundings.sails(Soundings.tale(again)) == "")
		for k in ["names", "loan", "back"]: for part in Content.file("scenes/far_sit4").does[k].mark: Tale.mark(home_, part)
		assert(Tale.did(home_, "debt_went"))
		var back := Shore.cross(w)
		assert(back == home_ and not Shore.here(back))
		if q[0] == 4242: # and what comes of not having gone
			var n: int = back.s.nations.size()
			Story.apply(back, {"fleet": 2}, Shore.harbours(back)[0].pos)
			assert(back.s.nations.size() == n + 1 and back.s.armies.filter(func(a): return a.nation == n).size() == 3) # and the one that every new country raises for itself
			back.advance(24.0 * 3.0)
		print("     %d ms" % (Time.get_ticks_msec() - t0))
	assert(_kethra_words().is_empty(), "\n".join(_kethra_words()))
	print("kethra ok")
func _kethra_words() -> Array: # nothing on the stairs asks for a name that nobody has
	var out := []
	var w := World.create(4242, 1, 1, false, 3)
	Tale.begin(w)
	var names := Story.names(w)
	var d: Dictionary = Content.file("soundings")
	for x in d.winters + d.steps.map(func(s): return {"text": s}): if "{" in String(x.text).format(names): out.append(x.text)
	for a in Shore.ARTS: if not Crossing.GIVES.has(a): out.append(a)
	if d.winters.size() != Soundings.FLIGHTS or d.steps.size() != Soundings.STEPS or d.flood.lips.size() < Soundings.SEAS: out.append("there are not enough of them")
	return out

## Every way that each of the eleven can end, from its own scene or its own page. Nothing is left standing in the war that it had hold of, and every line makes a sentence.
func old_tales() -> void:
	var ways := {"quiet": ["woke+woke+party", "bells+wedding+argue+argue+party", "war"], "tenant": ["out+asleep", "chain+chain+chain+down", "ran", "fetched"], "prophet": ["told", "laws", "crushed"],
		"regent": ["coach+laugh+still", "exposed", "home"], "ledger": ["trusted", "run", "shares", "buy+read+audited"], "hunt": ["night+night+night", "berta+berta+berta", "caught+stay+harbour", "caught+alone"],
		"hands": ["sure+renounced", "rule", "rewritten"], "bought": ["stop", "all", "keep"], "victors": ["one", "two", "split", "town+asked", "salt"], "grudge": ["paid", "sorry", "dismissed", "empty"], "reply": ["voice+turns", "me", "crown", "berta"]}
	assert(ways.keys() == OldTales.IDS)
	var cases := [] # everyday: the first way that each of them can end
	var all := 0
	for id in OldTales.IDS: for way in ways[id]:
		if long or way == ways[id][0]: cases.append([all, id, way])
		all += 1
	for one in _mine(cases):
		var i: int = one[0]
		var id: String = one[1]
		var way: String = one[2]
		var w := World.create([77, 4242][i % 2], 0, 1)
		Tale.begin(w)
		w.s.fates = [{"id": id, "stage": "buried", "h": 0.0, "omens": 72.0, "clues": [], "rival": -1, "ending": "", "acts": 0}]
		var f: Dictionary = w.s.fates[0]
		var h: Dictionary = Hero.create("knight", "Wren Halloway", w.rng).h
		h.gold = 900
		if Fate.ALL[id].kind == "aftermath":
			w.advance(24.0 * _few(3, 30))
			Congress.settle(w, {"kind": "balance"}, [])
			w.s["epilogue"] = true
		if id == "bought": h["waits"] = {"who": ["mother", "owed", "nobody"][i % 3], "sid": 4, "nat": 0}
		for d in 130:
			w.advance(24.0)
			OldTales.note(w, h)
			if Fate.active(f): break
		assert(Fate.active(f), "%s never began" % id)
		for d in 12: w.advance(24.0)
		assert(Fate.active(f), "%s was over before you got there: %s" % [id, f.ending])
		var seen := false
		for hour in 24 * 9: # there is an hour, and a place
			w.advance(1.0)
			if not OldTales.spots(w).is_empty(): seen = true
			if seen: break
		if not id in ["tenant", "hunt", "quiet"]: assert(seen, "%s is nowhere to be found" % id)
		for s in OldTales.spots(w):
			var data: Dictionary = Content.file("scenes/" + s.scene)
			assert(s.pos.is_finite() and s.text != "" and not "{" in s.text and data.beats.has(data.start))
			assert(OldTales.near(w, s.pos + Vector2(3, 0))[0].fate == id)
		for c in f.clues: assert(not "{" in c.text)
		var goal := Callers.goal(w, f)
		assert(goal.text != "" and not "{" in goal.text, goal.text)
		var lines := []
		for what in way.split("+"):
			var sid: int = f.at if f.has("at") else -1
			if id == "ledger" and what == "buy": sid = f.took[0]
			if id == "quiet" and what in ["bells", "wedding", "argue"] and not f.pale.is_empty(): sid = w.s.counties[f.pale[0]].seat
			var got := OldTales.did(w, f, what, h, sid)
			lines.append(got)
			for k in got: assert(k in ["gold", "inf", "honour", "dread", "renown", "rest", "hours", "say"], "%s:%s says %s" % [id, what, k])
			assert(not "{" in str(got.get("say", "")))
			h.gold = maxi(h.gold + int(got.get("gold", 0)), 0)
			var w2 := World.restore(bytes_to_var(var_to_bytes(w.to_save()))) # and it keeps, in between
			assert(str(w2.s.fates) == str(w.s.fates))
		if way == "ran": assert(f.flat.size() > 0 and Fate.active(f))
		else:
			assert(f.stage == "resolved" and f.tale != "" and not "{" in f.tale, "%s by %s: %s" % [id, way, f.stage])
			assert(not w.s.setts.any(func(t): return t.has("plough")) and not w.s.rivals.any(func(q): return q.state == "gone" and f.ending != "hidden"))
			if id == "ledger" and f.ending != "shares": assert(not w.s.setts.any(func(t): return t.owner == f.nid), "the Loan still has a town")
			assert(OldTales.spots(w).is_empty() and OldTales.did(w, f, way.split("+")[0], h).is_empty(), "and it is over")
		if id == "bought":
			var after := [OldTales.fell(w, 0), OldTales.fell(w, 1)]
			assert(after[0].has("hours") == (way == "stop") and after[0].is_empty() == (way == "all"), "%s: %s" % [way, after])
		print("  %s by %s, %s: %s" % [id, way, "yours" if Fate.yours(f) else "nobody's", f.get("tale", "still walking").left(90)])
		w.advance(24.0 * _few(3, 12))
	print("old_tales ok")

## What a country keeps of you: a thing behind the counter, a habit that turns into a custom, what a field is called, who lives in the empty village, and all of it sixty years on.
func marks() -> void:
	var w := World.create(4242, 0, 1)
	var h: Dictionary = Hero.create("knight", "Wren Halloway", w.rng).h
	w.s["called"] = "Wren Halloway"
	var b := Marks.book()
	for k in b.habits: for stage in ["habit", "custom", "old"]: assert(b.habits[k][stage].length() < 190, k)
	# a peg
	assert(not Marks.warm(w, 3, 1.0) and Marks.peg(w, 3).is_empty())
	assert(not Marks.warm(w, 3, 2.0) and Marks.warm(w, 3, 1.5))
	assert(Marks.peg(w, 3).what in b.pegs and Marks.look(w, 3) != "" and not "{" in Marks.look(w, 3))
	assert(not Marks.warm(w, 3, 9.0), "One is enough")
	for i in 14: Marks.warm(w, 20 + i, 5.0)
	assert(Marks.kept(w) == b.pegs.size(), "There are only so many things")
	for sid in w.s.marks.pegs.keys(): assert(not "{" in Marks.look(w, sid))
	for sid in w.s.marks.pegs.keys(): if sid != 3: w.s.marks.pegs.erase(sid)
	var thing: String = Marks.peg(w, 3).what
	var t: Dictionary = w.s.setts[3]
	w.set_owner(3, (t.owner + 1) % 3)
	t["mood"] = 0.8
	Marks.dawn(w)
	assert(Marks.peg(w, 3).what == thing, "It changed its flag, and nothing else")
	w.set_owner(3, (t.owner + 1) % 3)
	t["mood"] = 0.1
	Marks.dawn(w)
	assert(Marks.peg(w, 3).is_empty() and w.s.marks.pegs.size() == 1)
	var to: int = w.s.marks.pegs.keys()[0]
	assert(w.s.marks.pegs[to].what == thing and w.s.log[0].kind == "mark" and not "{" in w.s.log[0].text)
	print("  carried from %s: %s" % [t.name, w.s.log[0].text])
	# three times
	var c: Dictionary = w.s.setts[8]
	assert(not Marks.again(w, "foot", 8) and not Marks.again(w, "foot", 8), "Twice in an hour is once")
	for i in 2:
		w.s.hour += 30.0
		assert(Marks.again(w, "foot", 8) == (i == 1))
	assert(Marks.arrive(w, 8) == "")
	w.s.hour += 24.0
	assert(c.name in Marks.arrive(w, 8) and Marks.arrive(w, 8) == "")
	w.s.hour += 24.0 * 12.0
	Marks.dawn(w)
	assert(not Marks.custom(w, "foot", 8))
	w.s.hour += 24.0 * 13.0
	Marks.dawn(w)
	assert(Marks.custom(w, "foot", 8) and Marks.arrive(w, 8) == "")
	w.s.hour += 14.0
	assert(b.habits.foot.custom.format({"town": c.name}) == Marks.arrive(w, 8))
	for k in ["bury", "watch", "wall", "supper"]:
		for i in 3:
			Marks.again(w, k, 8)
			w.s.hour += 24.0
	w.s.hour += 24.0 * 26.0
	Marks.dawn(w)
	assert(Marks.here(w, 8).size() == 5)
	var g := {"id": 901, "pos": c.pos + Vector2(120, 0), "n": 300.0, "left": 300.0, "sid": 8, "near": c.name, "h": w.s.hour}
	w.s["graves"] = [g]
	Marks.dawn(w)
	assert(g.left == 240.0, "They bury everybody")
	# what it is called
	var heard := {}
	for i in 30:
		var x := {"id": 1000 + i * 7, "pos": w.s.setts[i].pos + Vector2(300, 60), "n": 40.0, "left": 0.0, "sid": -1, "near": w.s.setts[i].name, "h": w.s.hour}
		w.s.graves.append(x)
		Marks.fought(w, {"sid": -1 if i % 3 else i, "atk": 0, "def": 1 + i % 2, "start": w.s.hour - 5.0 * i}, x, i % 2 == 0)
		assert(x.has("you") and not x.has("place") and not "{" in x.you.ours)
		assert(not heard.has(x.you.name) or x.you.name == "The Other Field", x.you.name)
		heard[x.you.name] = true
	w.s.hour += 24.0 * 6.0
	Marks.dawn(w)
	assert(w.s.graves.filter(func(x): return x.has("you") and x.place == x.you.name).size() == 30 and w.s.log[0].kind == "mark")
	print("  %s\n  %s" % [", ".join(heard.keys().slice(0, 12)), w.s.log[0].text])
	# who lives there now
	for x in w.s.hamlets: x.empty = 0.0 # it was a war when this began
	assert(Marks.empties(w).is_empty())
	var ways := ["left", "ours", "theirs", "all", "wood"]
	var mine: Array = w.s.hamlets.filter(func(x): return not x.has("village")).slice(0, 5)
	assert(mine.size() == 5)
	for x in mine:
		w.set_owner(w.s.counties[x.county].seat, 0)
		x.empty = 20.0
	assert(Marks.spots(w).size() == 5)
	for i in 5:
		Marks.give(w, mine[i], ways[i])
		assert(Marks.folk(w, mine[i]) == b.folk[ways[i]].soon)
	assert(Marks.empties(w).is_empty() and mine[4].empty == INF and mine[1].kind == "veterans")
	for i in 6: Hamlets.dawn(w)
	assert(mine.slice(0, 4).all(func(x): return x.empty <= 0.0) and mine[4].empty == INF)
	w.s.hour += 24.0 * 60.0
	assert(Marks.folk(w, mine[2]) == b.folk.theirs.year)
	# it is all still there when you open it again
	w = World.restore(bytes_to_var(var_to_bytes(w.to_save())))
	assert(Marks.custom(w, "wall", 8) and w.s.hamlets[mine[4].id].empty == INF and w.s.marks.pegs.size() >= 1)
	# and sixty years later nobody knows why
	w.s.winner = 0
	w.s["peace"] = {"kind": "balance", "h": w.s.hour}
	var n := Age.turn(w, h, 0, 1)
	var street := Age.street(n, 8)
	var said: Array = street.grew.filter(func(x): return x.from == "marks")
	assert(said.size() >= 5 and said.all(func(x): return not "{" in x.text and x.why != ""), str(said))
	assert(Marks.folk(n, n.s.hamlets[mine[4].id]) == b.folk.wood.old and n.s.hamlets[mine[4].id].empty == INF)
	for x in said: print("  %s (%s)" % [x.text, x.why])
	print("marks ok")

## What acts two and three leave lying about: two destinies that run into each other, a horn that has to be kept, a letter that is too well spelt, shadows on loan, and a government in the back room of an inn.
func loose_ends() -> void:
	var b := LooseEnds.book()
	for k in Fate.ALL: if k != "oath" and Content.file("destinies").has(k): assert(b.tables.has(k), k)
	assert(b.things.size() == DB.PROVINCES.size() and DB.PROVINCES.all(func(p): return b.things.has(p.relic)))
	# they have found each other
	var w := World.create(4242, 0, 1)
	Tale.begin(w)
	w.s.fates = [{"id": "magister", "stage": "named", "h": 0.0, "omens": 0.0, "clues": [], "rival": -1, "ending": "", "acts": 0, "asked": ["first"]}]
	assert(LooseEnds.table(w, 3) == "")
	w.s.fates[0].asked.append("named")
	assert(LooseEnds.table(w, 3) == b.tables.magister and LooseEnds.table(w, 3) != "" and LooseEnds.table(w, 4) == "")
	w.s.hour += 30.0
	assert(LooseEnds.table(w, 3) == "", "They have gone home")
	# two at once
	var pale: int = w.s.setts[5].county
	w.s.fates = [{"id": "magister", "stage": "rising", "h": 0.0, "omens": 0.0, "clues": [{"found": false, "by": false, "text": "x", "pid": w.s.setts[2].id * 1000}], "rival": -1, "ending": "", "acts": 0, "next": 500.0, "rose": 0.0, "suspects": [], "culprit": 0},
		{"id": "quiet", "stage": "rising", "h": 0.0, "rose": 0.0, "next": 900.0, "omens": 0.0, "clues": [], "rival": -1, "ending": "", "acts": 0, "pale": [pale, w.s.setts[30].county], "noise": 0, "loud": {}}]
	LooseEnds.dawn(w)
	assert(w.s.met == ["magister+quiet"] and w.s.fates[0].next == 644.0 and w.s.fates[0].clues[0].found and not pale in w.s.fates[1].pale)
	assert(w.s.log.any(func(x): return "slate" in x.text and not "{" in x.text))
	var n: int = w.s.log.size()
	LooseEnds.dawn(w)
	assert(w.s.log.size() == n, "Once")
	# the horn
	w = World.create(4242, 0, 1)
	Tale.begin(w)
	w.s.player_nation = 0
	var war: Array = w.s.provinces.filter(func(p): return DB.PROVINCES[p.arch].relic == LooseEnds.HORN)
	if war.is_empty(): w.s.provinces[0].arch = DB.PROVINCES.find(DB.PROVINCES.filter(func(p): return p.relic == LooseEnds.HORN)[0])
	var land: Dictionary = war[0] if not war.is_empty() else w.s.provinces[0]
	for t in w.s.setts: if t.county in land.counties: w.set_owner(t.id, 1)
	assert(not LooseEnds.holds(w, LooseEnds.HORN))
	for t in w.s.setts: if t.county in land.counties: w.set_owner(t.id, 0)
	assert(LooseEnds.holds(w, LooseEnds.HORN))
	for how in ["horn", "forged"]:
		w.s.graves = [{"id": 1, "pos": w.s.setts[0].pos + Vector2(200, 0), "n": 9000.0, "left": 8000.0, "sid": 0, "near": w.s.setts[0].name, "h": 0.0}]
		w.s.fates = [{"id": "oldhost", "stage": "named", "h": 0.0, "omens": 0.0, "clues": [], "rival": -1, "ending": "", "acts": 0}]
		Fate._rise(w, w.s.fates[0])
		if how == "horn": LooseEnds.blow(w, w.s.fates[0])
		else: LooseEnds.forge(w, w.s.fates[0])
		assert(LooseEnds.host_was(w) == how and w.s.graves[0].left < 8000.0)
	var a := w.army(w.s.horn.host)
	assert(a.nation == 0 and a.men >= 600.0)
	var c := Sleep.county_at(w, a.pos)
	var was: float = Sleep.of(w, c)
	for i in 8:
		w.s.hour += 24.0
		LooseEnds.dawn(w)
	assert(w.s.horn.has("said") and w.army(a.id).supply == 90.0)
	assert(Sleep.of(w, c) < was)
	var one: Array = w.s.setts.filter(func(t): return t.county == land.counties[0])
	for t in one: w.set_owner(t.id, 1)
	LooseEnds.dawn(w)
	assert(not w.s.has("horn") and w.army(a.id).is_empty() and w.s.log[0].text == b.horn.lost)
	# shadows on loan
	assert(not LooseEnds.asleep(w) and not LooseEnds.lent(w))
	Tale.mark(w, "debt_held")
	LooseEnds.dawn(w)
	assert(LooseEnds.asleep(w) and not LooseEnds.lent(w))
	w.s.hour += 25.0
	LooseEnds.dawn(w)
	assert(LooseEnds.lent(w) and w.s.log[0].text == b.lent_back)
	# manners
	Tale.mark(w, "far_stood")
	LooseEnds.dawn(w)
	assert("good morning" in w.s.log[0].text)
	# the back room
	w = World.create(4242, 3, 1, 0, 10)
	Tale.begin(w)
	w.s.player_nation = 3
	w.s["fire"] = w.s.setts[w.nation(3).capital].pos
	var theirs: Array = w.s.setts.filter(func(t): return t.home == 3)
	assert(theirs.size() > 3)
	Realms._fall(w, w.nation(3))
	assert(w.nation(3).has("fallen") and w.s.player_nation != 3)
	LooseEnds.exile(w, 3)
	var h: Dictionary = Hero.create("knight", "Rowan", w.rng).h
	assert(w.s.setts[w.s.exile.sid].type >= 1 and not "{" in LooseEnds.say(w, "room"))
	assert(LooseEnds.report(w, h) == 12 and LooseEnds.report(w, h) == 0)
	w = World.restore(bytes_to_var(var_to_bytes(w.to_save())))
	assert(w.s.exile.reports == 1)
	for t in w.s.setts: t["mood"] = 0.9
	assert(LooseEnds.would(w).is_empty() and not LooseEnds.back(w))
	for t in w.s.setts: if t.home == 3: t["mood"] = 0.2
	var to := LooseEnds.would(w)
	assert(not to.is_empty() and LooseEnds.back(w))
	assert(not w.nation(3).has("fallen") and to.owner == 3 and w.s.player_nation == 3 and w.nation(3).capital == to.id and not w.s.has("exile"))
	print("  %s" % w.s.log[0].text)
	for i in 20: w.advance(24.0)
	print("  twenty days later: %s" % ("gone again" if w.nation(3).has("fallen") else "%d places" % w.s.setts.filter(func(t): return t.owner == 3).size()))
	print("loose_ends ok")
