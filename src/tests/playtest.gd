extends Node
var mode := ""
var out := ""
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	G.SAVE = "user://playtest_%s.dat" % mode
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--case="): case = a.substr(7)
	get_tree().create_timer(75.0, true, false, true).timeout.connect(func():
		print("PLAYTEST TIMEOUT")
		get_tree().quit(1))
	await call(mode)
	print("done ", mode)
	get_tree().quit()

func wait(t: float) -> void: await get_tree().create_timer(t, true).timeout
func shot(nm: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, nm])
func key(k: int) -> void: # through the real input path
	for p in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = k
		e.keycode = k
		e.pressed = p
		Input.parse_input_event(e)
		await get_tree().process_frame

func towns() -> void:
	G.ui.show_title()
	await wait(0.3)
	await shot("title")
	G.ui.ng.seed = 4242
	G.ui.open(G.ui._new_panel, Vector2(1180, 800))
	await wait(0.4)
	await shot("newgame")
	G.new_game(4242, 0, 1, "ranger", "Tester")
	await wait(2.5)
	await shot("start")
	await key(KEY_M)
	await wait(0.4)
	G.ui._sel_sid = G.best_target()
	G.ui.refresh()
	await wait(0.3)
	await shot("map")
	await key(KEY_M)
	await key(KEY_C)
	await wait(0.3)
	await shot("char")
	await key(KEY_C)
	await key(KEY_B)
	await wait(0.3)
	await shot("realm")
	await key(KEY_ESCAPE)
	var cap: Dictionary = G.world.s.setts[G.world.s.nations[0].capital]
	G.travel(cap.id)
	await wait(2.0)
	await shot("city_out")
	G.field.place_player(cap.pos + Vector2(0, 11))
	await wait(1.5)
	await shot("city_in")
	for k in ["merchant", "tavern", "trainer", "hall", "site"]:
		G.ui.open_town(cap.id, k)
		await wait(0.25)
		await shot("town_" + k)
		G.ui.close()

func fight(bg: String, seed_: int, pic: String, diff := 1) -> void:
	G.new_game(seed_, 0, diff, bg, "Tester")
	for k in 3: G.hero.h.retinue.append({"type": "spearman", "name": "Pal", "hp": 1.0})
	var a: Dictionary = G.world.s.armies.filter(func(x): return x.nation == 0)[0]
	var t: Dictionary = G.world.nearest_sett(a.pos, func(x): return x.owner == 1 and x.type > 0 and x.battle < 0)
	a.target = t.id
	a.state = "siege"
	a.order = "attack"
	a.pos = t.pos + World.camp_offset(t)
	a.men = 260.0
	G.world.start_assault(a)
	var b: Dictionary = G.world.battle(t.battle)
	G.field.place_player(t.pos + b.from * (World.radius(t) + 60.0))
	var p: Player = G.field.player
	p.yaw = atan2(b.from.x, b.from.y)
	await wait(1.5)
	for i in 30:
		if G.field.live: break
		await wait(0.2)
	await shot(pic + "_a")
	var frames := Engine.get_process_frames()
	var t0 := Time.get_ticks_msec()
	var n := 0
	while G.field.live and Time.get_ticks_msec() - t0 < 48000:
		var foe: Actor = null
		for e in G.field.actors:
			if not e.dead and G.field.hostile(p, e) and (foe == null or e.position.distance_to(p.position) < foe.position.distance_to(p.position)): foe = e
		p.script_input = {"none": true}
		if foe:
			var v := foe.chest() - p.cam.position
			p.yaw = atan2(-v.x, -v.z)
			p.pitch = clampf(atan2(v.y, Vector2(v.x, v.z).length()), -1.0, 0.5)
			var d := foe.position.distance_to(p.position)
			var ranged: bool = p.using_bow or DB.BASES[G.hero.weapon().base].get("ranged", false)
			if d > (24.0 if ranged else 2.3): p.script_input["forward"] = true
			if d < 30.0: p.script_input["attack"] = not p.using_bow or p.draw < 0.95
		n += 1
		if n % 8 == 0: p.on_action("slot%d" % (randi() % 6 + 1))
		if G.hero.hp < 40: p.on_action("heal_potion")
		if n == 60: await shot(pic + "_b")
		if n == 150: await shot(pic + "_c")
		await wait(0.1)
	var secs := (Time.get_ticks_msec() - t0) / 1000.0
	print("%s: fps %.0f  battle %.0fs  finished %s  owner now %d  kills %d  deaths? %s  actors %d" % [bg, (Engine.get_process_frames() - frames) / secs, secs, G.field.live == null, t.owner, G.hero.h.kills, p.dead, G.field.actors.size()])
	var gains := []
	for k in DB.SKILLS:
		if G.hero.lvl(k) > DB.BACKGROUNDS[bg].skills.get(k, 5): gains.append("%s %d" % [k, G.hero.lvl(k)])
	print("  gained ", gains, " influence %.0f gold %d" % [G.hero.h.influence, G.hero.h.gold])
	await shot(pic + "_d")

func melee() -> void: await fight("knight", 11, "melee")
func mage() -> void: await fight("pyromancer", 12, "mage")
func bow() -> void:
	await get_tree().process_frame
	var f := func():
		await wait(1.0)
		G.field.player.on_action("swap")
	f.call()
	await fight("ranger", 13, "bow")

func explore() -> void:
	G.new_game(77, 1, 2, "reaver", "Tester")
	await wait(1.0)
	var q: Dictionary = G.world.s.pois.filter(func(x): return x.kind == "barrow")[0]
	G.field.place_player(q.pos + Vector2(0, 16))
	await wait(1.2)
	await shot("poi")
	G.field.enter_dungeon(q)
	await wait(1.0)
	await shot("dungeon")
	var boss: Actor = G.field.dungeon.boss
	print("dungeon foes ", G.field.actors.size() - 1)
	G.field.player.position = boss.position + Vector3(0, 0, 3)
	await wait(0.6)
	await shot("boss")
	G.field.hit(G.field.player, boss, 99999.0, "great", {"true": true})
	print("cleared ", q.cleared > 0.0, " bag ", G.hero.h.bag.map(func(i): return i.name))
	for a in G.field.actors: if a.side == Actor.MONSTER: a.calm = true
	G.field.leave_dungeon()
	await wait(0.6)
	print("saved ", G.save_game())
	var gold: int = G.hero.h.gold
	var hour: float = G.world.s.hour
	print("loaded ", G.load_game(), " same ", G.hero.h.gold == gold and absf(G.world.s.hour - hour) < 1.0)
	await wait(0.8)
	await shot("loaded")
	# a camp, and an enemy column
	var a: Dictionary = G.world.s.armies.filter(func(x): return x.nation == 1 and x.state == "idle")[0]
	G.field.place_player(a.pos + Vector2(0, 20))
	await wait(1.0)
	await shot("camp")
	print("spot ", G.field.interact_spot().get("label"))
	G.ui.open_camp(a)
	await wait(0.3)
	await shot("camp_ui")
	G.ui.close()
	var e: Dictionary = G.world.s.armies.filter(func(x): return x.nation == 0 and x.state != "fight")[0]
	G.field.place_player(e.pos + Vector2(0, 38))
	await wait(1.5)
	print("skirmish live ", G.field.live != null)
	G.hero.hp = 1.0
	G.field._wound(G.field.player, 5.0, null)
	await wait(4.0)
	print("respawned ", not G.field.player.dead, " live ", G.field.live != null, " battles left ", G.world.s.battles.size())
	# riding
	G.field.player.on_action("horse")
	G.field.player.script_input = {"forward": true, "sprint": true}
	var p0: Vector3 = G.field.player.position
	await wait(2.0)
	await shot("ride")
	print("rode %.0fm" % G.field.player.position.distance_to(p0))

func hard() -> void: await fight("knight", 11, "hard", 3)
func perf() -> void: await fight("stormfrost", 12, "perf")

func press(a: String, on: bool) -> void:
	var src: InputEvent = InputMap.action_get_events(a)[0].duplicate()
	src.pressed = on
	Input.parse_input_event(src)

func input() -> void: # nothing here calls the player directly: only real input events
	G.new_game(4242, 0, 1, "knight", "Tester")
	await wait(1.0)
	var p: Player = G.field.player
	print("captured ", Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
	var a := p.position
	var yaw := p.yaw
	press("forward", true)
	await wait(0.8)
	press("forward", false)
	print("walked %.1f" % a.distance_to(p.position))
	var mm := InputEventMouseMotion.new()
	mm.relative = Vector2(200, 0)
	Input.parse_input_event(mm)
	await wait(0.1)
	print("turned %.2f" % (p.yaw - yaw))
	await key(KEY_SPACE)
	await wait(0.15)
	print("jumped ", p.airborne)
	await wait(0.8)
	var spot: Dictionary = {}
	for id in G.field.towns:
		for s in G.field.towns[id].services:
			if s.kind == "merchant" and s.pos.distance_to(p.position) < 80.0: spot = s
	p.position = spot.pos
	await wait(0.3)
	await key(KEY_E)
	await wait(0.2)
	print("shop opened ", G.ui.panel.visible, " kind ", G.ui._kind, " paused ", get_tree().paused)
	await key(KEY_ESCAPE)
	print("closed ", not G.ui.panel.visible)
	var here := G.world.nearest_sett(Vector2(p.position.x, p.position.z))
	G.field.place_player(here.pos + Vector2(World.radius(here) + 150.0, 0))
	var w: Actor = G.field.spawn("bandit", Actor.MONSTER, p.position + Vector3(0, 0, -2.2))
	p.yaw = 0.0
	press("attack", true)
	await wait(2.0)
	press("attack", false)
	print("bandit hp %.0f of %.0f" % [w.hp if is_instance_valid(w) else 0.0, w.max_hp if is_instance_valid(w) else 0.0])
	for x in G.field.actors.duplicate(): if x.side == Actor.MONSTER: G.field.remove(x)
	var foe: Actor = G.field.spawn("troll", Actor.MONSTER, p.position + Vector3(0, 0, -2.6))
	p.yaw = 0.0
	press("block", true)
	await wait(3.5)
	press("block", false)
	print("blocked: hp %.0f/%.0f bulwark xp %.0f" % [G.hero.hp, G.hero.st("max_hp"), G.hero.h.skills.bulwark.xp])
	await shot("block")
	await key(KEY_1)
	await wait(0.4)
	print("ability on cooldown ", p.cds.keys())
	await key(KEY_H)
	await wait(0.2)
	print("mounted ", p.mounted, " foe ", is_instance_valid(foe))

## Land -> ability -> soldiers -> loss of land, through the live game.
func theloop() -> void:
	G.new_game(12, 0, 1, "pyromancer", "Tester")
	var w: World = G.world
	var had := G.hero.known.has("meteor")
	var before := G.hero.power("fire")
	for c in w.s.counties:
		if c.theme == "fire": for sid in c.setts: w.set_owner(sid, 1)
	await wait(0.3)
	print("meteor: start %s, after losing fire counties %s; fire power %.2f -> %.2f" % [had, G.hero.known.has("meteor"), before, G.hero.power("fire")])
	var u := Actor.new()
	u.setup(G.field, "t_fire", 0)
	var weak := u.dmg
	u.free()
	for c in w.s.counties:
		if c.theme == "fire": for sid in c.setts: w.set_owner(sid, 0)
	await wait(0.3)
	u = Actor.new()
	u.setup(G.field, "t_fire", 0)
	print("regained meteor %s in slot %d; our Ember Adept damage %.1f -> %.1f" % [G.hero.known.has("meteor"), G.hero.h.hotbar.find("meteor"), weak, u.dmg])
	u.free()

func deeds() -> void: # every panel and action, at home and among the enemy
	G.new_game(99, 1, 2, "nightblade", "Tester")
	G.hero.h.gold = 9000
	G.hero.h.influence = 300.0
	for mine in [true, false]:
		for ty in 3:
			var c: Array = G.world.s.setts.filter(func(t): return (t.owner == 1) == mine and t.type == ty and t.battle < 0)
			if c.is_empty(): continue
			var t: Dictionary = c[0]
			G.travel(t.id)
			await wait(0.1)
			for k in ["merchant", "tavern", "trainer", "hall", "site"]:
				G.ui.open_town(t.id, k)
				await wait(0.03)
			for it in G.stock(t.id).slice(0, 2): G.buy(t.id, it)
			G.train(t.id)
			for r in G.recruits(t.id): G.hire(t.id, r)
			for o in G.offers(t.id): G.accept(o)
			if mine: for k in ["supply", "heal", "drill"]: G.aid(t.id, k)
			else: for i in 3:
				t.erase("sab")
				G.sabotage(t.id)
			G.ui.close()
	for f in [G.ui.open_map, G.ui.open_character, G.ui.open_inventory, G.ui.open_realm, G.ui.open_journal, G.ui.open_help, G.ui.pause_panel, G.ui.show_end]:
		if f == G.ui.show_end: G.world.s.winner = 0
		if f == G.ui.pause_panel: G.ui.open(f)
		else: f.call()
		await wait(0.05)
	G.world.s.winner = -1
	for it in G.hero.h.bag.duplicate(): G.hero.equip(it)
	G.hero.refresh(G.world)
	for q in G.hero.open_perks(): G.hero.h.perks.append("%s:%d:0" % q)
	G.hero.refresh(G.world)
	G.ui.close()
	print("bag %d retinue %d/%d contracts %d gold %d influence %.0f shadow %d" % [G.hero.h.bag.size(), G.hero.h.retinue.size(), G.hero.retinue_cap(), G.hero.h.contracts.size(), G.hero.h.gold, G.hero.h.influence, G.hero.lvl("shadow")])

func soak() -> void: # a restless wanderer with every ability and perk effect switched on
	var who := [randi() % 9999, randi() % 2, randi() % 4, DB.BACKGROUNDS.keys()[randi() % 8]]
	G.new_game(who[0], who[1], who[2], who[3], "Soak")
	for k in DB.SKILLS: G.hero.h.skills[k].lvl = 40
	for s in DB.STATS: if s.begins_with("f_"): G.hero.h.blessings[s] = 1.0
	var t0 := Time.get_ticks_msec()
	var n := 0
	var fights := 0
	var last := false
	while Time.get_ticks_msec() - t0 < 50000:
		n += 1
		G.hero.refresh(G.world)
		G.hero.hp = maxf(G.hero.hp, 60.0) if randf() < 0.97 else G.hero.hp
		G.hero.mp = 200.0
		G.hero.sp = 200.0
		var p: Player = G.field.player
		if G.field.live and not last: fights += 1
		last = G.field.live != null
		if n % 100 == 0: print("  n%d kills %d pos %s foes %d hp %d" % [n, G.hero.h.kills, p.position.round(), G.field.actors.filter(func(e): return G.field.hostile(p, e)).size(), G.hero.hp])
		if n % 30 == 0 and G.field.live == null:
			if G.field.dungeon: G.field.leave_dungeon()
			elif randf() < 0.3: G.field.enter_dungeon(G.world.s.pois[randi() % 6])
			elif not G.world.s.battles.is_empty(): G.travel(G.world.s.battles[0].sid if G.world.s.battles[0].sid >= 0 else 0)
			elif randf() < 0.4:
				var a: Dictionary = G.world.s.armies[randi() % 8]
				G.field.place_player(a.pos + Vector2(0, 30))
			elif randf() < 0.4: G.field.place_player(G.world.s.pois[randi() % 54].pos + Vector2(0, 14))
			else: G.travel(randi() % G.world.s.setts.size())
		var foe: Actor = null
		for e in G.field.actors:
			if not e.dead and G.field.hostile(p, e) and (foe == null or e.position.distance_to(p.position) < foe.position.distance_to(p.position)): foe = e
		p.script_input = {"none": true, "attack": randf() < 0.7, "block": randf() < 0.15}
		if foe:
			var v := foe.chest() - p.position
			p.yaw = atan2(-v.x, -v.z)
			p.script_input["forward"] = v.length() > 2.4
		p.cds.clear()
		if randf() < 0.6: p.cast(DB.ABILITIES.keys()[randi() % 40])
		if randf() < 0.05: p.on_action(["dodge", "swap", "arrow", "jump", "horse", "heal_potion"][randi() % 6])
		await wait(0.1)
	print("%s dead %s paused %s dungeon %s live %s mounted %s disabled %s ui %s where %s n %d" % [who, G.field.player.dead, get_tree().paused, G.field.dungeon != null, G.field.live != null, G.field.player.mounted, G.field.player.disabled(), G.ui.panel.visible, G.field.player.position, n])
	print("soak: battles %d kills %d level %d day %d share %.2f deaths ok" % [fights, G.hero.h.kills, G.hero.h.level, int(G.world.s.hour / 24), G.world.share(G.nation())])

func wake() -> void: # die many times while the front moves; quit mid-battle and underground
	G.new_game(321, 1, 1, "reaver", "Tester")
	var foreign := 0
	for i in 25:
		var t: Dictionary = G.world.s.setts.filter(func(x): return x.owner == 1 and G.world.links[x.id].any(func(q): return G.world.s.setts[q].owner == 0)).pick_random()
		G.field.place_player(t.pos + Vector2(0, World.radius(t) + 20.0))
		G.hero.hp = 0.0
		G.field._player_dies()
		G.field._respawn()
		var at := G.world.nearest_sett(Vector2(G.field.player.position.x, G.field.player.position.z))
		if at.owner != 1: foreign += 1
	print("woke in enemy towns: %d of 25" % foreign)
	G.hero.h.gold = 777
	G.field.enter_dungeon(G.world.s.pois.filter(func(x): return x.kind == "cave")[0])
	await wait(0.2)
	G.save_and_leave()
	G.hero.h.gold = 1
	print("quit underground keeps progress: ", G.load_game() and G.hero.h.gold == 777, " outdoors ", G.field.dungeon == null)
	var e: Dictionary = G.world.s.armies.filter(func(x): return x.nation == 0 and x.state != "fight")[0]
	G.field.place_player(e.pos + Vector2(0, 30))
	await wait(1.0)
	var was: bool = G.field.live != null
	G.hero.h.gold = 888
	G.save_and_leave()
	G.hero.h.gold = 1
	print("quit mid-battle (%s) keeps progress: " % was, G.load_game() and G.hero.h.gold == 888)

var case := "0"
var _was := Vector3.INF
var _side := 0
## Fights the way a plain player would: face the nearest foe, close in or shoot, use abilities, drink when hurt.
func bot(n: int) -> void:
	var p: Player = G.field.player
	var foe: Actor = null
	for e in G.field.actors:
		if not e.dead and G.field.hostile(p, e) and (foe == null or e.position.distance_to(p.position) < foe.position.distance_to(p.position)): foe = e
	p.script_input = {"none": true}
	if foe:
		var way: Vector3 = G.field.waypoint(p.position, foe.position)
		var v := foe.chest() - p.cam.position
		var d := foe.position.distance_to(p.position)
		var ranged: bool = p.using_bow or DB.BASES[G.hero.weapon().base].get("ranged", false)
		var near: bool = d < (24.0 if ranged else 2.6) and way == foe.position
		if not near: v = way - p.position
		p.yaw = atan2(-v.x, -v.z)
		p.pitch = clampf(atan2(v.y, Vector2(v.x, v.z).length()), -1.0, 0.5) if near else -0.1
		p.script_input["forward"] = not near
		if not near and p.position.distance_to(_was) < 0.15: _side = 8 # snagged: step round it
		_was = p.position
		if _side > 0:
			_side -= 1
			p.yaw += 1.3 if n % 60 < 30 else -1.3
		p.script_input["attack"] = near and (not p.using_bow or p.draw < 0.95)
	if n % 8 == 0: p.on_action("slot%d" % (randi() % 6 + 1))
	if G.hero.hp < G.hero.st("max_hp") * 0.4: p.on_action("heal_potion")

## raid-TYPE.BAND.LEVEL.MEN.CLASS  e.g. raid-0.5.4.30.knight: a village of 30, five followers, a level 4 hero
func raid() -> void:
	var c := case.split(".")
	var bgs: Array = [c[4]]
	for bg in bgs:
		G.new_game(20 + int(c[0]), 0, 1, bg, "Tester")
		Engine.time_scale = 3.0
		var lv := int(c[2])
		G.hero.h.level = lv
		for a in ["vigor", "might" if bg == "knight" else "intellect" if bg == "pyromancer" else "agility"]: G.hero.h.attrs[a] += lv - 1
		for k in DB.BACKGROUNDS[bg].skills: G.hero.h.skills[k].lvl += lv
		G.hero.refresh(G.world)
		G.hero.hp = G.hero.st("max_hp")
		for i in int(c[1]): G.hero.h.retinue.append({"type": ["spearman", "militia", "archer", "spearman", "c_rider"][i % 5], "name": "Pal", "hp": 1.0})
		var t: Dictionary = G.world.s.setts.filter(func(x): return x.owner == 1 and x.type == int(c[0]) and G.world.defenders(x.id, 1).is_empty())[0]
		t.garrison = float(c[3])
		G.field.place_player(t.pos + Vector2(0, World.radius(t) * 0.4))
		await wait(0.5)
		var ok := G.raid(t.id)
		if not ok:
			print("%s refused: %s" % [bg, G.raid_block(t.id)])
			continue
		var t0: LiveBattle = G.field.live
		var secs := 0.0
		var n := 0
		var most := 0
		var wall := Time.get_ticks_msec()
		var low := 9999.0
		while G.field.live == t0 and Time.get_ticks_msec() - wall < 45000 and not G.field.player.dead:
			low = minf(low, G.hero.hp)
			bot(n)
			n += 1
			await get_tree().create_timer(0.1, true, false, false).timeout
			secs += 0.1
			most = maxi(most, t0.units[1].size())
		var res := "WON" if t.owner == 0 else "lost" if G.field.player.dead else "timeout"
		if res == "timeout":
			print("  stalled: men %.0f of %.0f, me at %s" % [t0.b.def_men, t0.b.def0, G.field.player.position - G.field.at(t.pos)])
			for u in t0.units[1]: print("    %s %s at %s hp %.0f perched %s target %s mounted %s way %s" % [u.type, u.d.ai, (u.position - G.field.at(t.pos)).round(), u.hp, not u.perch.is_empty(), u.target.type if u.target else "-", u.mounted, (G.field.waypoint(G.field.player.position, u.position) - G.field.at(t.pos)).round()])
		G.field.player.script_input = {}
		await wait(1.0)
		print("  lowest hp %.0f, level %d" % [low, G.hero.h.level])
		print("%s: %s in %.0fs  kills %d  followers left %d/%s  hp %.0f/%.0f  most foes %d  garrison now %d  battles left %d  live %s  alert %s" % [bg, res, secs, t0.my_kills, G.hero.h.retinue.size(), c[1], G.hero.hp, G.hero.st("max_hp"), most, t.garrison, G.world.s.battles.filter(func(b): return b.sid == t.id).size(), G.field.live != null, G.world.s.hour < t.alert])
		Engine.time_scale = 1.0

## The ways out of a raid other than winning it.
func raidend() -> void:
	G.new_game(20, 0, 1, "knight", "Tester")
	var vs: Array = G.world.s.setts.filter(func(x): return x.owner == 1 and x.type == 0)
	for how in ["walk", "quit", "die", "city"]:
		var t: Dictionary = vs.pop_back()
		if how == "city": t = G.world.s.setts.filter(func(x): return x.owner == 1 and x.type == 2)[0]
		var g0: float = t.garrison
		G.field.place_player(t.pos + Vector2(0, World.radius(t) * 0.4))
		await wait(0.6)
		var ok := G.raid(t.id)
		await wait(1.0)
		match how:
			"walk": G.field.player.position = G.field.at(t.pos + Vector2(World.radius(t) + 130.0, 0))
			"quit":
				G.save_and_leave()
				print("  loaded ", G.load_game())
				t = G.world.s.setts[t.id]
			"die": G.field._player_dies()
		await wait(4.0 if how == "die" else 1.0)
		print("%s: started %s owner %d garrison %.0f->%.0f battle %d live %s stray battles %d dead %s" % [how, ok, t.owner, g0, t.garrison, t.battle, G.field.live != null, G.world.s.battles.filter(func(b): return b.get("raid", false)).size(), G.field.player.dead])

func aim(at_: Vector3) -> void:
	var p: Player = G.field.player
	var v := at_ - (p.position + Vector3(0, 1.6, 0))
	p.yaw = atan2(-v.x, -v.z)
	p.pitch = clampf(atan2(v.y, Vector2(v.x, v.z).length()), -1.2, 0.6)

func hold(a: String, t: float) -> void:
	press(a, true)
	await wait(t)
	press(a, false)

## Real key and mouse events only, apart from where we stand and look.
func ride() -> void:
	G.new_game(4242, 0, 1, "pyromancer", "Tester")
	G.world.s.hour = 10.0
	await wait(1.0)
	var p: Player = G.field.player
	var f = G.field
	# into a shop on foot, through the door
	var home: Dictionary = G.world.s.setts[G.world.s.nations[0].capital]
	f.place_player(home.pos + Vector2(0, 8))
	await wait(1.0)
	for kind in ["merchant", "tavern"]:
		var srv: Dictionary = f.towns[home.id].services.filter(func(s): return s.kind == kind)[0]
		p.position = srv.out + (srv.out - srv.pos).normalized() * 3.0
		aim(srv.pos + Vector3(0, 1.2, 0))
		await wait(0.5)
		await shot("shop_%s_out" % kind)
		press("forward", true)
		for i in 40:
			await wait(0.05)
			if p.position.distance_to(srv.pos) < 0.8: break
		press("forward", false)
		await wait(0.4)
		await shot("shop_%s_in" % kind)
		await key(KEY_E)
		await wait(0.2)
		print("%s: indoors %s, panel %s %s, can save %s" % [kind, f.in_room(p.position), G.ui.panel.visible, G.ui._kind, G.can_save()])
		await key(KEY_ESCAPE)
		aim(srv.out + Vector3(0, 1.2, 0))
		await hold("forward", 1.3)
		print("  back outside ", not f.in_room(p.position))
	# saddle
	f.place_player(home.pos + Vector2(World.radius(home) + 120.0, 0))
	await wait(0.8)
	await key(KEY_H)
	await wait(0.2)
	print("mounted ", p.mounted)
	await key(KEY_H)
	await wait(0.2)
	var left := p.steed.position
	print("dismounted ", not p.mounted, " horse stands %.1f m away" % left.distance_to(p.position))
	p.position += Vector3(0, 0, -30)
	await key(KEY_H)
	await wait(3.5)
	print("whistled: mounted ", p.mounted)
	for nm in [["bolt on foot", false, false], ["bow", false, true], ["bolt mounted", true, false], ["bow mounted", true, true]]:
		if p.mounted != nm[1]: await key(KEY_H)
		await wait(1.5)
		if p.using_bow != nm[2]: await key(KEY_X)
		var foe: Actor = f.spawn("troll", Actor.MONSTER, p.position + Vector3(0, 0, -16.0))
		foe.stagger = 60.0
		aim(foe.chest())
		await wait(0.3)
		for i in 3:
			aim(foe.chest())
			await hold("attack", 0.9)
			await wait(0.4)
		print("%s: mounted %s, troll lost %.0f" % [nm[0], p.mounted, foe.max_hp - foe.hp])
		if nm[0] == "bow mounted": await shot("ride_bow")
		f.remove(foe)
	# loadouts: a second one with sword, then back to the staff
	var sword := DB.make_item(G.rng, "blade", 0, "sword", 0)
	G.hero.h.bag.append(sword)
	G.ui.open_inventory()
	await wait(0.2)
	await shot("inventory")
	G.ui._switch(1)
	G.hero.equip(sword)
	G.hero.refresh(G.world)
	G.ui.close()
	print("second loadout holds ", G.hero.weapon().base)
	await key(KEY_V)
	print("[V] ", G.hero.weapon().base, " bar ", G.hero.h.hotbar)
	await wait(0.3)
	await key(KEY_V)
	print("[V] ", G.hero.weapon().base, " bow out ", p.using_bow, " mounted ", p.mounted)
	# charge: same blow standing and at the gallop
	if p.using_bow: await key(KEY_X)
	for gallop in [false, true]:
		if not p.mounted: await key(KEY_H)
		await wait(1.0)
		var foe: Actor = f.spawn("troll", Actor.MONSTER, p.position + Vector3(0, 0, -34.0 if gallop else -3.0))
		foe.stagger = 60.0
		foe.crit = 0.0
		var blow := 0.0
		var hp := foe.hp
		aim(foe.chest())
		press("sprint", gallop)
		press("forward", gallop)
		for i in 110:
			await wait(0.03)
			aim(foe.chest())
			press("attack", foe.position.distance_to(p.position) < 8.0)
			if foe.hp < hp and blow == 0.0:
				blow = hp - foe.hp
				break
		for a in ["sprint", "forward", "attack"]: press(a, false)
		print("sword from the saddle, gallop %s: first blow %.0f" % [gallop, blow])
		f.remove(foe)
	# ride into a battle, fight mounted, climb a tower in the middle of it
	for a in f.actors.duplicate(): if a != p: f.remove(a)
	var w: World = G.world
	var a: Dictionary = w.s.armies.filter(func(x): return x.nation == 0)[0]
	var e: Dictionary = w.s.armies.filter(func(x): return x.nation == 1)[0]
	e.pos = Vector2(p.position.x + 60.0, p.position.z)
	a.pos = e.pos
	a.men = 300.0
	e.men = 300.0
	w.field_battle(e.pos, 0, [a], e)
	if not p.mounted: await key(KEY_H)
	await wait(1.5)
	print("live ", f.live != null, " still mounted ", p.mounted, " works ", f.works.filter(func(x): return x.owner == f.FIELD_OWNER).map(func(x): return x.kind))
	await wait(1.0)
	await shot("battle_mounted")
	var tw: Dictionary = f.works.filter(func(x): return x.owner == f.FIELD_OWNER and x.kind == "tower")[0]
	p.position = tw.base
	G.hero.hp = G.hero.st("max_hp")
	await wait(0.3)
	print("spot: ", G.ui.hud._spot.get("label", "none"))
	await key(KEY_E)
	await wait(0.3)
	print("perched ", not p.perch.is_empty(), " mounted ", p.mounted, " height %.1f" % (p.position.y - f.ground(p.position.x, p.position.z)))
	if not p.using_bow: await key(KEY_X)
	var k0: int = G.hero.h.kills
	var hp0: float = G.hero.h.skills.archery.xp + G.hero.h.skills.archery.lvl * 1000
	for i in 9:
		var foe: Actor = null
		for q in f.actors: if not q.dead and f.hostile(p, q) and (foe == null or q.position.distance_to(p.position) < foe.position.distance_to(p.position)): foe = q
		if foe: aim(foe.chest())
		await hold("attack", 0.8)
		await wait(0.2)
		if i == 2: await shot("tower_top")
	print("from the tower: kills %d, archery xp gained %s, hp %.0f" % [G.hero.h.kills - k0, G.hero.h.skills.archery.xp + G.hero.h.skills.archery.lvl * 1000 > hp0, G.hero.hp])
	await key(KEY_SPACE)
	await wait(1.2)
	print("leapt down ", p.perch.is_empty(), " height %.1f" % (p.position.y - f.ground(p.position.x, p.position.z)))

## Portraits of the new things.
func look() -> void:
	G.new_game(4242, 0, 1, "stormfrost", "Tester")
	G.world.s.hour = 10.0
	await wait(1.0)
	var p: Player = G.field.player
	var f = G.field
	for ty in 3:
		var t: Dictionary = G.world.s.setts.filter(func(x): return x.owner == 0 and x.type == ty)[0]
		f.place_player(t.pos + Vector2(0, 6))
		await wait(1.2)
		for kind in (["hall", "trainer", "site"] if ty == 1 else ["tavern"]):
			var srv: Dictionary = f.towns[t.id].services.filter(func(s): return s.kind == kind)[0]
			p.position = f.at(t.pos).lerp(srv.get("out", srv.pos), 0.45)
			aim(srv.get("out", srv.pos) + Vector3(0, 2.2, 0))
			await wait(0.4)
			await shot("sign_%d_%s" % [ty, kind])
		for kind in ["tower", "ley"]:
			var w: Dictionary = f.works.filter(func(x): return x.owner == t.id and x.kind == kind)[0]
			p.position = w.pos + Vector3(w.dir.x, 0, w.dir.y) * (13.0 if kind == "tower" else 0.0) + (f.at(t.pos) - w.pos).normalized() * (0.0 if kind == "tower" else 7.0)
			aim(w.pos + Vector3(0, 3.0 if kind == "tower" else 0.0, 0))
			await wait(0.4)
			await shot("%s_%d" % [kind, ty])
	f.place_player(G.world.s.setts[0].pos + Vector2(World.radius(G.world.s.setts[0]) + 90.0, 0))
	await wait(0.5)
	var i := 0
	for k in DB.TROOPS:
		if not DB.TROOPS[k].get("mounted", false): continue
		var u: Actor = f.spawn(k, 0, p.position + Vector3((i % 6 - 2.5) * 3.2, 0, -8.0 - (i / 6) * 5.0))
		u.calm = true
		u.rotation.y = PI * 0.8
		i += 1
	p.yaw = 0.0
	p.pitch = -0.15
	await wait(0.6)
	await shot("cavalry")
	for u in f.actors: u.rotation.y = PI * 0.7
	for k in 2:
		p.position = f.at(Vector2(p.position.x, p.position.z)) + Vector3(-5.0 if k == 0 else 11.0, 0, -4.5 if k == 0 else 0.0)
		p.yaw = -0.35 if k == 0 else 0.0
		await wait(0.4)
		await shot("cavalry_%d" % k)

## Who beats whom, and do soldiers use good ground? Even groups on open land, then a full field battle.
func cav() -> void:
	G.new_game(20, 0, 1, "knight", "Tester")
	await wait(0.5)
	Engine.time_scale = 3.0
	var f = G.field
	var t: Dictionary = G.world.s.setts[3]
	f.place_player(t.pos + Vector2(World.radius(t) + 140.0, 0))
	await wait(0.5)
	f.player.position += Vector3(0, 0, 60)
	for m in [["c_command", "archer"], ["c_command", "spearman"], ["c_rider", "archer"], ["c_rider", "spearman"], ["c_archery", "spearman"], ["c_archery", "c_command"], ["c_fire", "spearman"]]:
		var tally := [0, 0]
		for round_ in 2:
			var sides := [[], []]
			var c: Vector3 = f.player.position + Vector3(0, 0, -60)
			for s in 2:
				for i in 6:
					var u: Actor = f.spawn(m[s], s, c + Vector3(i * 2.5 - 6.0, 0, -18.0 if s == 0 else 18.0))
					u.aggro = 200.0
					sides[s].append(u)
			f.player.veil = 60.0
			var t0 := Time.get_ticks_msec()
			while Time.get_ticks_msec() - t0 < 4500 and sides.all(func(l): return l.any(func(u): return is_instance_valid(u) and not u.dead)): await wait(0.1)
			for s in 2:
				for u in sides[s]:
					if is_instance_valid(u) and not u.dead:
						tally[s] += 1
						f.remove(u)
		print("%s v %s: left standing %d : %d of 12" % [m[0], m[1], tally[0], tally[1]])
	# arrows rained from a gallop must not count as riding onto the spears below
	var p: Player = f.player
	p.veil = 0.0
	p.set_mounted(true)
	p.pace = 14.0
	G.hero.hp = G.hero.st("max_hp")
	var line := []
	for i in 6:
		var u: Actor = f.spawn("spearman", 1, p.position + Vector3(i - 3.0, 0, -30.0))
		u.stagger = 30.0
		line.append(u)
	f.rain(p, p.position + Vector3(0, 0, -30), 6.0, 30.0, 3, 0.6, {"skill": "archery", "ability": true})
	for i in 10:
		p.pace = 14.0
		await wait(0.1)
	print("arrow rain from the saddle: spearmen hurt %s, rider hp %.0f/%.0f, still mounted %s" % [line.any(func(u): return not is_instance_valid(u) or u.hp < u.max_hp), G.hero.hp, G.hero.st("max_hp"), p.mounted])
	for u in line: if is_instance_valid(u): f.remove(u)
	var a: Dictionary = G.world.s.armies.filter(func(x): return x.nation == 0)[0]
	var e: Dictionary = G.world.s.armies.filter(func(x): return x.nation == 1)[0]
	e.pos = Vector2(f.player.position.x, f.player.position.z - 80.0)
	a.pos = e.pos
	a.men = 700.0
	e.men = 700.0
	G.world.field_battle(e.pos, 0, [a], e)
	var seen := {"tower": 0, "ley": 0, "cover": 0, "banner": 0, "riders": 0, "all": 0}
	for i in 260:
		await wait(0.1)
		f.player.veil = 60.0
		for u in f.actors:
			if u.dead or not u.in_battle: continue
			seen.all += 1
			if not u.perch.is_empty(): seen.tower += 1
			if u.ley != "": seen.ley += 1
			if u.cover: seen.cover += 1
			if u.banner: seen.banner += 1
			if u.mounted: seen.riders += 1
	seen["casters"] = f.actors.filter(func(u): return u.in_battle and not u.mounted and u.d.skill in DB.MAGIC).size()
	print("field battle, unit samples on each kind of ground: ", seen)

## The raid window and the first moments of a raid.
func assault() -> void:
	G.new_game(21, 0, 1, "ranger", "Tester")
	G.world.s.hour = 9.0
	for i in 4: G.hero.h.retinue.append({"type": ["spearman", "c_command", "c_fire", "c_rider"][i], "name": "Pal", "hp": 1.0})
	var t: Dictionary = G.world.s.setts.filter(func(x): return x.owner == 1 and x.type == 1 and G.world.defenders(x.id, 1).is_empty())[0]
	t.garrison = 45.0
	G.field.place_player(t.pos + Vector2(3, 8))
	await wait(1.2)
	await key(KEY_R)
	await wait(0.3)
	await shot("raid_panel")
	G.ui.close()
	print("raid ", G.raid(t.id))
	await wait(3.0)
	for i in 3:
		var foe: Actor = G.field.live.units[1].filter(func(u): return u.perch.is_empty() == (i != 0))[0]
		aim(foe.chest())
		await wait(1.0)
		await shot("raid_%d" % i)
