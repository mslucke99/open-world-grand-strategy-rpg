extends Node
var mode := ""
var out := ""
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	G.SAVE = "user://playtest_%s.dat" % mode
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--case="): case = a.substr(7)
	get_tree().create_timer(1e6 if mode in ["battle", "raid", "oldfight", "tactics"] else 75.0, true, false, true).timeout.connect(func(): # those two watch the wall clock themselves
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

func regional_route() -> void:
	G.SAVE = "res://.godot/playtest_regional_route.dat"
	G.new_game(G.ROUTE_SEED, G.ROUTE_NATION, 1, "ranger", "Rowan", true)
	var f := G.field
	var w := G.world
	var route: Dictionary = w.s.regional_route
	var market: Dictionary = w.s.setts[route.market]
	var village: Dictionary = w.s.setts[route.village]
	var bridge: Dictionary = w.land.bridges.filter(func(q): return q.pos == route.crossing)[0]
	var post: Dictionary = w.s.posts.filter(func(p): return p.kind == "bridge" and p.a == bridge.edge.x and p.b == bridge.edge.y)[0]
	var p: Player = f.player
	assert(market.owner == G.nation() and village.owner == G.nation())
	assert(market.type == 1 and village.type == 0 and route.village in w.links[route.market])
	var day := 0.0
	for candidate in range(0, 30):
		w.s.hour = candidate * 24.0 + 12.0
		if w.logistics.weather() == 0:
			day = w.s.hour
			break
	assert(day > 0.0 or w.logistics.weather() == 0)
	for n in w.s.nations: n.think = INF
	for a in w.s.armies: w._idle(a, 500.0)
	await wait(0.6)
	var town: Town = f.towns[market.id]
	assert(town.style == RegionalArt.Style.LOWLAND)
	await key(KEY_M)
	assert(G.ui.panel.visible)
	if out != "": await shot("regional-map")
	G.ui.close()
	var room: Dictionary = town.rooms.filter(func(x): return x.id.ends_with("merchant"))[0]
	f.place_player(f.flat(room.dout))
	var reached: bool = await _follow_regional_road(f, f.flat(room.din), 0.7)
	assert(reached and f.room_at(p.position).id == room.id and not room.roof.visible)
	reached = await _follow_regional_road(f, f.flat(room.dout), 0.8)
	assert(reached and room.roof.visible)
	f.place_player(market.pos + market.pos.direction_to(route.crossing) * 7.0)
	p.yaw = atan2(market.pos.x - route.crossing.x, market.pos.y - route.crossing.y) + 0.43
	p.pitch = -0.07
	await wait(0.35)
	if out != "": await shot("regional-market")
	var gate := town.closest_gate_to(route.crossing)
	var gate_dir: Vector2 = market.pos.direction_to(f.flat(gate))
	p.set_mounted(true)
	Engine.time_scale = 2.5
	reached = await _follow_regional_road(f, f.flat(gate) - gate_dir * 9.0, 2.0)
	assert(reached)
	reached = await _follow_regional_road(f, f.flat(gate) + gate_dir * 10.0, 1.7)
	assert(reached)
	var bridge_dir: Vector2 = bridge.dir
	if bridge_dir.dot(village.pos - market.pos) < 0.0: bridge_dir = -bridge_dir
	var near_bank: Vector2 = bridge.pos - bridge_dir * (bridge.half + 4.0)
	reached = await _follow_regional_road(f, near_bank, 1.9)
	assert(reached)
	p.yaw = atan2(-bridge_dir.x, -bridge_dir.y)
	await wait(0.3)
	assert(f._post_nodes.has(post.id))
	if out != "": await shot("regional-bridge")
	reached = await _follow_regional_road(f, bridge.pos, 1.5)
	assert(reached and route.stage == 1 and not f.in_water(p.position))
	reached = await _follow_regional_road(f, bridge.pos + bridge_dir * (bridge.half + 6.0), 1.6)
	assert(reached)
	var a: Vector2 = w.s.setts[bridge.edge.x].pos
	var b: Vector2 = w.s.setts[bridge.edge.y].pos
	for i in [5, 6, 7, 8, 9]:
		var t: float = i / 10.0
		if bridge.edge.x == village.id: t = 1.0 - t
		var step := Land.road_point(a, b, t)
		if (step - bridge.pos).dot(bridge_dir) <= bridge.half + 8.0: continue
		reached = await _follow_regional_road(f, step, 2.0)
		assert(reached)
	reached = await _follow_regional_road(f, village.pos, 21.5)
	Engine.time_scale = 1.0
	assert(reached and route.stage == 2 and f.towns[village.id].style == RegionalArt.Style.HIGHLAND)
	p.yaw -= 0.46
	p.pitch = -0.06
	await wait(0.5)
	if out != "": await shot("regional-village")
	assert(G.save_game() and G.load_game())
	await wait(0.5)
	assert(G.world.s.regional_route.stage == 2 and G.field.towns[village.id].style == RegionalArt.Style.HIGHLAND)
	for i in range(1, 40):
		G.world.s.hour = day + i * 24.0
		if G.world.logistics.weather() in [1, 3]: break
	await wait(0.4)
	assert(float(G.field._terrain_mat.get_shader_parameter("wet_ground")) > 0.5)
	print("regional route ok: market shop, town gate, bridge watch, mounted crossing, highland arrival, rain, save and load")

func _follow_regional_road(f: Node3D, target: Vector2, reach: float) -> bool:
	var p: Player = f.player
	p.script_input = {"forward": true}
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < 10000:
		var heading: Vector2 = target - f.flat(p.position)
		if heading.length() < reach: break
		p.yaw = atan2(-heading.x, -heading.y)
		await get_tree().process_frame
	p.script_input.clear()
	var distance: float = f.flat(p.position).distance_to(target)
	if distance >= reach: print("Route obstruction at ", f.flat(p.position), " moving toward ", target)
	return distance < reach

func journey() -> void:
	G.SAVE = "res://.godot/playtest_journey.dat"
	G.new_game(77, 0, 1, "knight", "Rowan")
	var land := G.world.land
	var biomes := {}
	for j in range(0, Land.CGZ, 3):
		for i in range(0, Land.CGX, 3):
			var biome := land.biome_at(i * land.cg - land.hx, j * land.cg - land.hz)
			biomes[biome] = biomes.get(biome, 0) + 1
	assert(biomes.size() == Land.BIOME_NAMES.size())
	var old_world: Dictionary = G.world.to_save().duplicate(true)
	old_world.erase("terrain_version")
	assert(World.restore(old_world).land.terrain_version == 0)
	assert(World.restore(G.world.to_save()).land.terrain_version == land.terrain_version)
	var old_hero := Hero.new()
	old_hero.h = G.hero.h.duplicate(true)
	old_hero.h.erase("minor_skills")
	old_hero.h.erase("herbs")
	old_hero.h.erase("harvested")
	old_hero.migrate()
	assert(old_hero.minor_rank("trailcraft") == 1 and old_hero.h.herbs == 0)
	var first_speed := old_hero.terrain_speed(Land.Biome.MARSH)
	old_hero.practice("trailcraft", 20)
	assert(old_hero.terrain_speed(Land.Biome.MARSH) > first_speed)
	assert(old_hero.terrain_speed(Land.Biome.WATER) == G.hero.terrain_speed(Land.Biome.WATER))

	var patch := {}
	for candidate in G.field._near_herbs:
		var p: Vector2 = G.field.flat(candidate.pos)
		var t := G.world.nearest_sett(p)
		if t.pos.distance_to(p) < World.radius(t) + 42.0: continue
		if G.world.s.pois.any(func(q): return q.pos.distance_to(p) < 170.0): continue
		if G.world.s.battles.any(func(b): return b.pos.distance_to(p) < 310.0): continue
		patch = candidate
		break
	assert(not patch.is_empty())
	G.field.place_player(G.field.flat(patch.pos))
	await wait(0.25)
	assert(G.field.interact_spot().get("label", "").begins_with("Gather"))
	if out != "": await shot("journey-foraging")
	await key(KEY_E)
	assert(G.hero.h.herbs == 1 and G.hero.h.minor_skills.foraging.xp == 10)
	assert(not G.hero.harvest(patch.id, G.world.s.hour))
	G.hero.hp *= 0.35
	var hp := G.hero.hp
	var hour: float = G.world.s.hour
	await key(KEY_K)
	assert(G.ui.panel.visible)
	if out != "": await shot("journey-camp")
	var rested := false
	for child in G.ui.body.get_children():
		if child is Button and child.text.begins_with("Rest with an herb"):
			child.pressed.emit()
			rested = true
			break
	assert(rested and not G.ui.panel.visible)
	assert(absf(G.world.s.hour - hour - G.CAMP_HOURS) < 0.03)
	assert(G.hero.hp > hp and G.hero.h.herbs == 0 and G.hero.h.minor_skills.camping.xp == 10)
	assert(G.save_game())
	var regrowth: float = G.hero.h.harvested[patch.id]
	assert(G.load_game())
	assert(G.hero.h.harvested[patch.id] == regrowth and G.hero.h.minor_skills.camping.xp == 10)
	assert(G.hero.harvest(patch.id, regrowth))
	assert(G.hero.minor_rank("foraging") == 2)
	await key(KEY_C)
	assert(G.ui.panel.visible)
	if out != "": await shot("journey-skills")
	G.ui.close()
	G.ui._map_mode = 3
	await key(KEY_M)
	assert(G.ui.panel.visible)
	if out != "": await shot("journey-terrain")
	G.ui.close()
	print("journey ok: biome coverage ", biomes, ", herb interaction, camp, and save/load")

func siege() -> void:
	G.SAVE = "res://.godot/playtest_siege.dat"
	G.new_game(77, 0, 1, "knight", "Rowan")
	var w: World = G.world
	var f: Node3D = G.field
	for n in w.s.nations: n.think = INF
	if f.live: f.live.release(false)
	for pending in w.s.battles.duplicate(): w.end_battle(pending, false)
	var town: Dictionary = w.s.setts.filter(func(t): return t.type == 1 and t.owner == 1)[0]
	var host: Dictionary = w.s.armies[0]
	var home: Dictionary = w.s.setts[w.nation(0).capital]
	host.men = 250.0
	host.order = "attack"
	host.target = town.id
	host.pos = town.pos + World.camp_offset(town)
	host.state = "march"
	w._arrive(host)
	town.garrison = 110.0
	f.place_player(host.pos)
	await wait(0.3)
	G.ui._sel_sid = town.id
	await key(KEY_M)
	var scouted := false
	for child in G.ui.body.find_children("*", "Button", true, false):
		if child.text.begins_with("Scout the approach"):
			assert(not child.disabled)
			child.pressed.emit()
			scouted = true
			break
	assert(scouted and town.siege_plan.scouted)
	if out != "":
		await wait(0.2)
		var panel: Control = G.ui.panel
		var viewport := get_viewport().get_visible_rect().size
		assert(panel.position.x + panel.size.x <= viewport.x + 1.0 and panel.position.y + panel.size.y <= viewport.y + 1.0)
		await shot("siege-planning")
	G.ui.close()
	var b := w.start_assault(host)
	assert(b.pressure == 0.5 and not f.live)
	f.join_siege(b.id)
	await wait(0.6)
	var live: LiveBattle = f.live
	assert(live and live.b == b and live.staged())
	assert(live.objective_pos.distance_to(live.center) > World.radius(town))
	if out != "": await shot("siege-outworks")
	for side in live.units:
		for u in side: u.position = live.center + Vector3(0, 0, -150.0)
	f.player.position = live.objective_pos
	b.pressure = 0.999
	live._contest_front(0.25)
	assert(b.phase == 1 and w.objective(b) == "Town gate")
	assert(f.towns[town.id].gates.any(func(g): return f.flat(g).distance_to(f.flat(live.objective_pos)) < 0.5))
	if out != "": await shot("siege-gate")
	live.release(false)
	f.place_player(home.pos)
	assert(G.save_game() and G.load_game())
	assert(G.world.battle(b.id).phase == 1)
	G.field.place_player(host.pos)
	await wait(0.5)
	G.field.join_siege(b.id)
	assert(G.field.live and G.field.live.b.id == b.id and G.field.live.b.phase == 1)
	G.field.live.release(false)
	print("siege ok: map scouting, live objective control, withdrawal, save/load and rejoining")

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
	await wait(1.0)
	G.field.join_siege(b.id)
	assert(G.field.live != null)
	await wait(1.5)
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
		if G.field.live == null and G.field.dungeon == null and not p.dead:
			for b in G.world.s.battles.duplicate(): if G.field.live == null and G.field.siege_join_block(b).is_empty(): G.field.join_siege(b.id)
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
		var near: bool = d < (24.0 if ranged else 2.6) and way == foe.position and (not ranged or G.field.clear_line(p.chest(), foe.chest()))
		if not near: v = way - p.position
		p.yaw = atan2(-v.x, -v.z)
		p.pitch = clampf(atan2(v.y, Vector2(v.x, v.z).length()), -1.0, 0.5) if near else -0.1
		p.script_input["forward"] = not near
		if ranged and d < 10.0 and not foe.d.ai in ["ranged", "heal"]: # give ground, as anyone with a staff or bow would
			p.script_input["back"] = true
			p.script_input["left" if n % 80 < 40 else "right"] = true
		if not near and p.position.distance_to(_was) < 0.15: _side = 8 # snagged: step round it
		_was = p.position
		if _side > 0:
			_side -= 1
			p.yaw += 1.3 if n % 60 < 30 else -1.3
		p.script_input["attack"] = near and (not p.using_bow or p.draw < 0.95)
	if n % 4 == 0 and foe: # a ready ability that makes sense from here
		var gap := foe.position.distance_to(p.position)
		var ready := []
		for i in 6:
			var id: String = G.hero.h.hotbar[i]
			if id == "" or p.cds.has(id): continue
			var ab: Dictionary = DB.ABILITIES[id]
			if (G.hero.mp if ab.res == "mp" else G.hero.sp) < p.ability_cost(id): continue
			if ab.kind in ["nova", "cone"] and gap > ab.radius: continue
			if ab.kind == "dash" and (ab.dmg <= 0.0 or gap > ab.range): continue
			if ab.kind == "heal" and G.hero.hp > G.hero.st("max_hp") * 0.75: continue
			if gap > 34.0: continue
			ready.append("slot%d" % (i + 1))
		if not ready.is_empty(): p.on_action(ready.pick_random())
	if G.hero.hp < G.hero.st("max_hp") * 0.4: p.on_action("heal_potion")
	if G.hero.st("max_mp") > 100.0 and G.hero.mp < G.hero.st("max_mp") * 0.15: p.on_action("mana_potion")

func prepare(bg: String, lv: int, band: int) -> void: # a hero of this level with points spent, and followers
	G.hero.h.level = lv
	for a in ["vigor", "intellect" if bg in ["pyromancer", "stormfrost", "warpriest"] else "agility" if bg in ["ranger", "nightblade"] else "might"]: G.hero.h.attrs[a] += lv - 1
	for k in DB.BACKGROUNDS[bg].skills: G.hero.h.skills[k].lvl += lv
	for t in G.hero.open_perks(): G.hero.h.perks.append("%s:%d:%d" % [t[0], t[1], 0 if t[0] != "fire" else 1])
	G.hero.refresh(G.world)
	G.hero.hp = G.hero.st("max_hp")
	G.hero.mp = G.hero.st("max_mp")
	if bg == "warpriest" and G.hero.known.has("smite") and not "smite" in G.hero.h.hotbar: G.hero.h.hotbar[0] = "smite" # land abilities can crowd it out
	G.hero.h.potions = {"health": 5, "mana": 5}
	if bg == "ranger" and not G.field.player.using_bow: G.field.player.on_action("swap")
	for i in band: G.hero.h.retinue.append({"type": G.COMPANY[i % 12], "name": "Pal", "hp": 1.0})

## battle-TYPE.SIDE.LEVEL.BAND.CLASS  a full siege. SIDE 0 attacks, 1 defends, 2 only watches from outside.
func battle() -> void:
	var c := case.split(".")
	G.new_game(20 + int(c[0]), 0, 1, c[4], "Tester")
	prepare(c[4], int(c[2]), int(c[3]))
	var me := int(c[1])
	var t: Dictionary = G.world.s.setts.filter(func(x): return x.owner == (0 if me == 1 else 1) and x.type == int(c[0]) and x.battle < 0)[0]
	await besiege(t, me)

## The same on a save from before the island grew. oldfight-TYPE.PATH
func oldfight() -> void:
	G.SAVE = case.substr(2)
	print("loaded ", G.load_game())
	G.SAVE = "user://playtest_oldfight.dat"
	prepare("knight", 8, 3)
	var ty := int(case.left(1))
	var t: Dictionary = G.world.s.setts.filter(func(x): return x.owner != G.nation() and x.type == ty and x.battle < 0)[0]
	print("radius %.0f, objectives %s" % [World.radius(t), range(ty + 2).map(func(i): return G.world.objective({"sid": t.id, "phase": i}))])
	await besiege(t, 0)

## What can be hired through the tavern alone, and does it open the gates of a town and a city?
func hire() -> void:
	for lv in [9, 10, 16, 20]:
		G.new_game(4242, 0, 1, "knight", "Tester")
		prepare("knight", lv, 0)
		G.hero.h.gold = 20000
		var home: Dictionary = G.world.s.setts.filter(func(x): return x.owner == 0 and x.type == 2)[0]
		G.field.place_player(home.pos + Vector2(0, 7))
		G.hire_band(home.id, true)
		var paid: int = 20000 - G.hero.h.gold
		var company: int = G.hero.h.retinue.size()
		for i in 20: G.hire(home.id, "spearman")
		var size: int = G.hero.h.retinue.size()
		var blocks := []
		for ty in [1, 2]:
			var t: Dictionary = G.world.s.setts.filter(func(x): return x.owner == 1 and x.type == ty and x.battle < 0)[0]
			G.field.place_player(t.pos + Vector2(0, 7))
			await wait(0.3)
			blocks.append(G.raid_block(t.id))
		print("level %d: company of %d for %d gold, retinue cap %d, in all %d; town %s; city %s" % [lv, company, paid, G.hero.retinue_cap(), size, blocks[0] if blocks[0] else "open", blocks[1] if blocks[1] else "open"])

func besiege(t: Dictionary, me: int) -> void:
	var hosts: Array = G.world.s.armies.filter(func(x): return x.nation == 1 - t.owner and not x.has("patrol") and x.state != "fight").slice(0, 1 if t.type < 2 else 2)
	for a in hosts:
		a.target = t.id
		a.state = "siege"
		a.order = "attack"
		a.pos = t.pos + World.camp_offset(t)
		a.men = 600.0
		a.supply = 80.0
	t.garrison = World.CAP[t.type] * 0.9
	G.world.start_assault(hosts[0])
	var b: Dictionary = G.world.battle(t.battle)
	G.field.place_player(t.pos + b.from * (World.radius(t) + 40.0))
	await wait(0.2)
	G.field.join_siege(b.id)
	var L: LiveBattle = G.field.live
	var p: Player = G.field.player
	var wall := Time.get_ticks_msec()
	var n := 0
	var k0 := 0
	var burst := 0
	var deaths := 0
	var stages := []
	var most := 0
	var men0 := [L.men(0), L.men(1)]
	while not L.ended and Time.get_ticks_msec() - wall < 72000:
		if me == 2: # watch, unseen and out of the way
			p.veil = 60.0
			p.script_input = {"none": true}
		else: bot(n)
		if p.dead: # keep the fight going to see how it ends without us
			deaths += 1
			p.dead = false
			G.hero.hp = G.hero.st("max_hp")
		n += 1
		await wait(0.1)
		most = maxi(most, L.units[0].size() + L.units[1].size())
		if stages.size() < b.get("phase", 0): stages.append("%ds" % L.age)
		if n % 15 == 0:
			burst = maxi(burst, L.my_kills - k0)
			k0 = L.my_kills
		if n % 600 == 0: print("  %ds: %d v %d men, %s %d%%, on field %d/%d, kills %d" % [L.age, L.men(0), L.men(1), G.world.objective(b), b.get("pressure", 0) * 100, L.units[0].size(), L.units[1].size(), L.my_kills])
	print("%s: %s after %ds. men %d v %d -> %d v %d, stages %s, my kills %d (best 1.5s: %d), fell %d times, most bodies %d, captives %d, %d ms" % [case, ("attackers won" if t.owner == b.atk else "defenders held") if L.ended else "UNFINISHED", L.age, men0[0], men0[1], L.men(0), L.men(1), stages, L.my_kills, burst, deaths, most, G.world.s.get("captives", []).size(), Time.get_ticks_msec() - wall])

## A save from before the island grew must still open and play. Case: path to the file.
func oldsave() -> void:
	G.SAVE = case
	print("loaded ", G.load_game())
	G.SAVE = "user://playtest_oldsave.dat"
	var w: World = G.world
	print("version %d size %.0f setts %d armies %d battles %d men %s radius %s" % [w.land.terrain_version, w.land.hx, w.s.setts.size(), w.s.armies.size(), w.s.battles.size(), w.s.armies.slice(0, 5).map(func(a): return int(a.men)), World.radius(w.s.setts[0])])
	await wait(1.0)
	for i in 40: w.advance(12.0)
	for sid in [0, 5, 9]:
		G.travel(sid)
		await wait(0.5)
	print("20 days on: setts held %d, hosts %s, in a fight %s, saved %s, reloaded %s" % [w.s.setts.filter(func(t): return t.owner == 0).size(), w.s.armies.slice(0, 5).map(func(a): return int(a.men)), G.field.live != null, G.save_game(), G.load_game()])

## The rhythm of a town: work, evening, night, and what they do when the horns blow.
func people() -> void:
	G.new_game(4242, 0, 1, "ranger", "Tester")
	var w: World = G.world
	for n in w.s.nations: n.think = INF
	for ty in ([int(case)] if case.is_valid_int() else [0, 1, 2]):
		var t: Dictionary = w.s.setts.filter(func(x): return x.owner == 0 and x.type == ty and x.battle < 0)[0]
		var day := floorf(w.s.hour / 24.0) * 24.0 + 24.0
		w.s.hour = day + 10.0
		G.field.place_player(t.pos + Vector2(0, 14))
		await wait(0.6)
		var town: Town = G.field.towns[t.id]
		var count := func() -> Dictionary:
			var d := {}
			for q in town._folk: if is_instance_valid(q.actor) and not q.actor.dead: d[q.role] = d.get(q.role, 0) + 1
			d["guards"] = town._guards.size()
			return d
		print("type %d: homes %d fields %d ponds %d gates %d; 10:00 %s" % [ty, town.homes.size(), town.fields.size(), town.ponds.size(), town.gates.size(), count.call()])
		if out != "":
			await shot("people_%d_day" % ty)
			for q in town.fields.slice(0, 1) + town.ponds.slice(0, 1):
				var away: Vector3 = (q.c - G.field.at(t.pos)).normalized()
				G.field.player.position = q.c + away * 13.0
				aim(q.c + Vector3(0, 1.0, 0))
				await wait(0.5)
				await shot("people_%d_%s" % [ty, "field" if q in town.fields else "pond"])
			G.field.player.position = G.field.at(t.pos + Vector2(World.radius(t) + 62.0, 0))
			aim(G.field.at(t.pos) + Vector3(0, 6.0, 0))
			await wait(0.4)
			await shot("people_%d_out" % ty)
			G.field.player.position = G.field.at(t.pos + Vector2(0, 14))
		w.s.hour = day + 19.5
		Engine.time_scale = 3.0
		await wait(24.0)
		w.s.hour = day + 19.6
		print("  evening %s; merchant '%s' tavern '%s'" % [count.call(), Town.closed("merchant", w.s.hour), Town.closed("tavern", w.s.hour)])
		w.s.hour = day + 22.6
		await wait(60.0 if ty == 2 else 42.0)
		print("  night %s" % count.call())
		w.s.hour = day + 32.6
		await wait(20.0)
		print("  morning %s" % count.call())
		t.battle = 99999
		var secs := 0.0
		while secs < 35.0 and town._folk.any(func(q): return is_instance_valid(q.actor) and not q.actor.dead):
			await wait(0.5)
			secs += 0.5
		print("  battle: all indoors after %.0fs %s" % [secs, count.call()])
		t.battle = -1
		await wait(6.0)
		print("  after: %s" % count.call())
		Engine.time_scale = 1.0

## Walk, run, flat out; a sleeping camp; a captain taken; what can be done with them.
func newways() -> void:
	G.new_game(77, 0, 1, "nightblade", "Tester")
	var w: World = G.world
	for n in w.s.nations: n.think = INF
	var p: Player = G.field.player
	if G.field.live: G.field.live.release(false)
	for b in w.s.battles.duplicate(): w.end_battle(b, false)
	var e: Dictionary = w.s.armies.filter(func(a): return a.nation == 1 and not a.has("patrol"))[0]
	var road: Array = w.s.edges.filter(func(q): return w.s.setts[q[0]].owner == 1 and w.s.setts[q[1]].owner == 1)[0]
	w._idle(e, 0.0)
	e.loc = road[0]
	e.pos = w.s.setts[road[0]].pos.lerp(w.s.setts[road[1]].pos, 0.5)
	e.state = "march"
	e.order = "defend"
	e.target = road[1]
	e.path = [road[1]]
	e.erase("road_leg")
	for a in w.s.armies: if a != e: w._idle(a, 500.0)
	w.s.hour = floorf(w.s.hour / 24.0) * 24.0 + 23.0
	print("camped ", w.camped(e), " marching ", w.marching(e))
	var at0: Vector2 = e.pos
	w.advance(3.0)
	print("moved in the night %.0f m" % at0.distance_to(e.pos))
	var spot: Vector2 = e.pos + Vector2(0, 90)
	G.field.place_player(spot)
	for s in [["walk", true, false], ["run", false, false], ["fast", false, true]]:
		G.hero.sp = 200.0
		p.walking = s[1]
		p.position = G.field.at(spot)
		p.yaw = -PI / 2
		p.script_input = {"forward": true, "sprint": s[2]}
		await wait(0.5)
		var a := p.position
		await wait(1.0)
		print("%s: %.1f m/s" % [s[0], a.distance_to(p.position)])
	p.script_input = {"none": true}
	p.walking = true
	G.field.player.position = G.field.at(e.pos + Vector2(0, 20))
	aim(G.field.at(e.pos) + Vector3(0, 1.0, 0))
	await wait(1.0)
	print("20 m away on foot, walking: fight ", G.field.live != null, " prompt ", G.field.interact_spot().get("label"))
	if out != "": await shot("night_camp")
	var food: float = e.supply
	G.field.interact_spot()["do"].call()
	print("stores %.0f -> %.0f, alarm %s" % [food, e.supply, G.field.live != null])
	if G.field.live == null: G.field.begin_skirmish(e)
	var L: LiveBattle = G.field.live
	print("night fight ", L.b.get("night", false), " men ", int(L.b.def_men), " of ", int(e.men))
	G.hero.hp = 9999.0
	L._send_captain(1)
	await wait(0.6)
	var cap: Actor = L.units[1].filter(func(u): return not u.captain.is_empty())[0]
	cap.position = p.position + Vector3(0, 0, -5)
	aim(cap.chest())
	await wait(0.2)
	if out != "": await shot("captain")
	var nm := cap.title
	G.field.hit(p, cap, 99999.0, "great", {"true": true})
	L.b.def_men = 1.0
	await wait(0.6)
	print("captain ", nm, " captives ", w.s.captives.size(), " panel ", G.ui.panel.visible, " new commander ", e.captain.name)
	if out != "": await shot("captives")
	var c: Dictionary = w.s.captives[0]
	G.captive_choice(c, "release")
	G.ui.close()
	print("owes a debt ", c.debt, " exiles ", w.s.exiles.size())
	w.advance(90.0)
	print("back in command ", w.s.armies.any(func(a): return a.captain == c), " exiles ", w.s.exiles.size())
	G.ui.open_journal()
	await wait(0.2)
	if out != "": await shot("journal")

## raid-TYPE.BAND.LEVEL.MEN.CLASS  e.g. raid-0.5.4.30.knight: a village of 30, five followers, a level 4 hero
func raid() -> void:
	var c := case.split(".")
	var bgs: Array = [c[4]]
	for bg in bgs:
		G.new_game(20 + int(c[0]) + (int(c[5]) * 10 if c.size() > 5 else 0), 0, 1, bg, "Tester")
		prepare(bg, int(c[2]), int(c[1]))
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
		var dry := 0
		var took := 0.0
		var last: float = G.hero.hp
		while G.field.live == t0 and Time.get_ticks_msec() - wall < 66000 and not G.field.player.dead:
			low = minf(low, G.hero.hp)
			if G.hero.mp < 20.0: dry += 1
			if G.hero.hp < last: took += last - G.hero.hp
			last = G.hero.hp
			bot(n)
			n += 1
			await wait(0.1)
			secs = t0.age
			most = maxi(most, t0.units[1].size())
		var res := "WON" if t.owner == 0 else "lost" if G.field.player.dead else "timeout"
		if res == "timeout":
			print("  stalled: men %.0f of %.0f, me at %s" % [t0.b.def_men, t0.b.def0, G.field.player.position - G.field.at(t.pos)])
			for u in t0.units[1]: print("    %s %s at %s hp %.0f perched %s target %s mounted %s way %s" % [u.type, u.d.ai, (u.position - G.field.at(t.pos)).round(), u.hp, not u.perch.is_empty(), u.target.type if u.target else "-", u.mounted, (G.field.waypoint(G.field.player.position, u.position) - G.field.at(t.pos)).round()])
		G.field.player.script_input = {}
		await wait(1.0)
		print("  lowest hp %.0f, level %d" % [low, G.hero.h.level])
		print("RESULT %s %s %s secs %.0f kills %d took %.0f hp %.0f armor %.0f dry %d%% left %.0f" % [bg, case, res, secs, t0.my_kills, took, G.hero.st("max_hp"), G.hero.st("armor"), 100 * dry / maxi(n, 1), t0.men(1) / t0.men0(1) * 100.0])
		print("%s: %s in %.0fs  kills %d  followers left %d/%s  hp %.0f/%.0f  most foes %d  garrison now %d  battles left %d  live %s  alert %s" % [bg, res, secs, t0.my_kills, G.hero.h.retinue.size(), c[1], G.hero.hp, G.hero.st("max_hp"), most, t.garrison, G.world.s.battles.filter(func(b): return b.sid == t.id).size(), G.field.live != null, G.world.s.hour < t.alert])

## The ways out of a raid other than winning it.
func raidend() -> void:
	G.new_game(20, 0, 1, "knight", "Tester")
	var vs: Array = G.world.s.setts.filter(func(x): return x.owner == 1 and x.type == 0)
	for how in ["novice", "walk", "quit", "die", "city"]:
		var t: Dictionary = vs.pop_back()
		if how == "walk": prepare("knight", 20, 16)
		if how == "city": t = G.world.s.setts.filter(func(x): return x.owner == 1 and x.type == 2)[0]
		var g0: float = t.garrison
		G.field.place_player(t.pos + Vector2(0, World.radius(t) * 0.4))
		await wait(0.6)
		var ok := G.raid(t.id)
		await wait(1.0)
		if how == "novice": print("  ", G.raid_block(t.id))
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
			while Time.get_ticks_msec() - t0 < 3600 and sides.all(func(l): return l.any(func(u): return is_instance_valid(u) and not u.dead)): await wait(0.1)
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
	prepare("ranger", 12, 12)
	var t: Dictionary = G.world.s.setts.filter(func(x): return x.owner == 1 and x.type == 1 and G.world.defenders(x.id, 1).is_empty())[0]
	t.garrison = 200.0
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

func supply_road() -> void:
	G.SAVE = "res://.godot/playtest_supply_road.dat"
	G.new_game(77, 0, 1, "knight", "Rowan")
	var w := G.world
	var f := G.field
	for n in w.s.nations: n.think = INF
	if f.live: f.live.release(false)
	for b in w.s.battles.duplicate(): w.end_battle(b, false)
	for a in w.s.armies: w._idle(a, 500.0)
	w.s.caravans.clear()
	var bridge: Dictionary = w.land.bridges.filter(func(q): return w.s.setts[q.edge.x].owner == 0 and w.s.setts[q.edge.y].owner == 0)[0]
	var post: Dictionary = w.s.posts.filter(func(p): return p.kind == "bridge" and p.a == bridge.edge.x and p.b == bridge.edge.y)[0]
	f.place_player(post.pos)
	await wait(0.5)
	var prompt: Dictionary = f.interact_spot()
	assert(prompt.label.begins_with("Secure"))
	await key(KEY_E)
	assert(post.owner == 0)
	var farm: Dictionary = w.s.setts[bridge.edge.x]
	var dest: Dictionary = w.s.setts[bridge.edge.y]
	farm.food = 115.0
	dest.food = 15.0
	var c := w.logistics._send(farm, dest.id, "trade", [farm.id, dest.id])
	assert(not c.is_empty())
	w.logistics.move(4.0, Vector2.INF)
	f.place_player(c.pos)
	await wait(0.65)
	assert(f._wagons.has(c.id))
	await key(KEY_E)
	var pledged := false
	for child in G.ui.body.find_children("*", "Button", true, false):
		if child.text == "Pledge escort":
			assert(not child.disabled)
			child.pressed.emit()
			pledged = true
			break
	assert(pledged and c.pledged and G.ui.track_convoy == c.id)
	await key(KEY_M)
	for child in G.ui.body.find_children("*", "Button", true, false):
		if child.text == "Logistics":
			child.pressed.emit()
			break
	assert(G.ui._map_mode == 4)
	await wait(0.4)
	assert(G.ui.panel.position.x + G.ui.panel.size.x <= get_viewport().size.x + 1.0)
	assert(G.ui.panel.position.y + G.ui.panel.size.y <= get_viewport().size.y + 1.0)
	if out != "": await shot("logistics-map")
	G.ui.close()
	var before: float = G.hero.h.gold
	for i in 8:
		if w.logistics.convoy(c.id).is_empty(): break
		G.ride_with_convoy(c.id)
	assert(w.logistics.convoy(c.id).is_empty() and dest.food > 40.0 and G.hero.h.gold > before)
	assert(f.live == null)
	f.place_player(bridge.pos - bridge.dir * (bridge.half + 3.0))
	f.player.yaw = atan2(-bridge.dir.x, -bridge.dir.y)
	f.player.pitch = -0.17
	for i in 8:
		w.s.hour = floorf(w.s.hour / 24.0) * 24.0 + 13.0
		if w.logistics.weather() == 0: break
		w.s.hour += 24.0
	await wait(1.1)
	assert(f.ground(bridge.pos.x, bridge.pos.y) == bridge.height and not f.in_water(f.at(bridge.pos)))
	if out != "": await shot("bridge-watch")
	var falls := Vector2.INF
	var downstream := Vector2.ZERO
	var greatest_drop := 0.0
	for river in w.land.rivers:
		for i in river.points.size() - 1:
			var drop: float = river.levels[i] - river.levels[i + 1]
			if drop <= greatest_drop: continue
			greatest_drop = drop
			falls = river.points[i].lerp(river.points[i + 1], 0.57)
			downstream = (river.points[i + 1] - river.points[i]).normalized()
	assert(greatest_drop >= 3.7 and not w.land.river_at(falls).is_empty())
	if out != "":
		var bank := falls + downstream * 20.0 + downstream.orthogonal() * 26.0
		f.place_player(bank)
		var heading := (falls - bank).normalized()
		f.player.yaw = atan2(-heading.x, -heading.y)
		f.player.pitch = -0.24
		await wait(0.6)
		await shot("river-cascade")
	print("supply road ok: claimed bridge post, found wagon, pledged escort, logistics map, escorted delivery, bridge deck")

## Gallop across country through a sunrise and report the frames that took too long.
func hitch() -> void:
	G.new_game(4242, 0, 1, "ranger", "Tester")
	var w: World = G.world
	var slow := {"hour": 0.0, "dawn": 0.0}
	for i in 48: # what the simulation itself costs, hour by hour
		var h := fmod(w.s.hour, 24.0)
		var t0 := Time.get_ticks_usec()
		w.advance(1.0)
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		var k := "dawn" if h >= 5.0 and h < 7.0 else "hour"
		slow[k] = maxf(slow[k], ms)
	print("worst simulated hour %.0f ms, worst dawn hour %.0f ms" % [slow.hour, slow.dawn])
	w.s.hour = floorf(w.s.hour / 24.0) * 24.0 + 29.5
	var p: Player = G.field.player
	var from: Dictionary = w.s.setts[w.nation(0).capital]
	G.field.place_player(from.pos + Vector2(World.radius(from) + 60.0, 0))
	await wait(3.0)
	p.set_mounted(true)
	var frames := []
	var last := Time.get_ticks_usec()
	var t := 0.0
	var start := p.position
	while t < 32.0:
		G.hero.sp = 200.0
		G.hero.hp = G.hero.st("max_hp")
		p.yaw = -PI / 2 + sin(t * 0.4) * 0.6
		p.script_input = {"forward": true, "sprint": true}
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		frames.append([(now - last) / 1000.0, snappedf(t, 0.1), G.field.towns.size()])
		t += (now - last) / 1e6
		last = now
	frames.sort_custom(func(a, b): return a[0] > b[0])
	print("rode %.0f m; %d frames, median %.1f ms, 99th %.1f ms, worst %s" % [start.distance_to(p.position), frames.size(), frames[frames.size() / 2][0], frames[frames.size() / 100][0], frames.slice(0, 6)])

## What a traveller sees in the first moments after arriving far away.
func arrive() -> void:
	G.new_game(21, 0, 1, "ranger", "Tester")
	prepare("ranger", 12, 12)
	G.world.s.hour = 9.0
	await wait(2.0)
	var f: Node3D = G.field
	var cs: Array = G.world.s.setts.filter(func(x): return x.type == 2 and x.owner == 0)
	for i in 3:
		var t0 := Time.get_ticks_usec()
		f.place_player(cs[-1 - i].pos + Vector2(3, 8))
		print("arrival %d took %.0f ms, chunks %d, waiting %d" % [i, (Time.get_ticks_usec() - t0) / 1000.0, f._chunks.size(), f._todo.size()])
		for k in 3:
			await get_tree().process_frame
		await shot("arrive_%d_now" % i)
		await wait(1.2)
		print("  after 1.2 s: chunks %d, waiting %d, height above ground %.1f" % [f._chunks.size(), f._todo.size(), f.player.position.y - G.world.land.ground(f.player.position.x, f.player.position.z)])
		await shot("arrive_%d_later" % i)

## What each class finds on its ability bar when the game begins, in a few worlds.
func bars() -> void:
	for bg in ["warpriest", "pyromancer", "stormfrost"]:
		for sd in [20, 21, 22, 4242]:
			for nat in 2:
				G.new_game(sd, nat, 1, bg, "Tester")
				print("%s world %d side %d: %s" % [bg, sd, nat, G.hero.h.hotbar])
				await get_tree().process_frame

## Open ground well away from any settlement.
func _empty_ground() -> Vector2:
	for i in 4000:
		var at_ := Vector2.from_angle(i * 2.4) * (i * 2.0)
		var flat := true
		for k in 9:
			var q := at_ + Vector2(k % 3 - 1, k / 3 - 1) * 45.0
			if G.world.land.ground(q.x, q.y) < 2.0 or absf(G.world.land.ground(q.x, q.y) - G.world.land.ground(at_.x, at_.y)) > 7.0: flat = false
		if flat and G.world.nearest_sett(at_).pos.distance_to(at_) > 450.0: return at_
	return Vector2.ZERO

const LINE := ["militia", "militia", "militia", "spearman", "spearman", "spearman", "spearman", "t_bulwark", "t_blade", "c_rider", "c_rider", "t_shadow", "archer", "archer", "archer", "archer", "t_fire", "t_faith"]

## tactics-SEEDS  equal companies meet in the open, one side with its wits and one without. Sides and ends swap by seed.
func tactics() -> void:
	G.new_game(31, 0, 1, "knight", "Tester")
	var at_ := _empty_ground()
	G.field.place_player(at_ + Vector2(0, 150))
	var p: Player = G.field.player
	p.calm = true # a bystander nobody can touch
	var won := 0
	var alive := [0.0, 0.0]
	var n := 0
	for sd in Array(case.split(",")).map(func(s): return int(s)):
		seed(sd)
		var sharp: int = sd % 2
		var end: int = 1 if (sd / 2) % 2 == 0 else -1
		var units := [[], []]
		for s in 2:
			for i in LINE.size():
				var row: int = 1 if DB.TROOPS[LINE[i]].ai == "melee" else 2
				var u: Actor = G.field.spawn(LINE[i], s, G.field.at(at_ + Vector2((i % 9 - 4) * 2.4 + randf(), (s * 2 - 1) * end * (14.0 + row * 4.0 + (i / 9) * 2.0))))
				u.smart = s == sharp
				u.aggro = 200.0
				u.in_battle = true
				units[s].append(u)
		var t := 0.0
		while t < 90.0 and units.all(func(side): return side.any(func(u): return is_instance_valid(u) and not u.dead)):
			await wait(1.0)
			t += 1.0
		var left: Array = units.map(func(side): return side.filter(func(u): return is_instance_valid(u) and not u.dead))
		var hp: Array = left.map(func(side): return side.reduce(func(x, u): return x + u.hp / u.max_hp, 0.0))
		n += 1
		if hp[sharp] > hp[1 - sharp]: won += 1
		alive[0] += hp[sharp]
		alive[1] += hp[1 - sharp]
		print("TACTICS seed %d sharp side %d %ds standing %d v %d strength %.1f v %.1f" % [sd, sharp, t, left[sharp].size(), left[1 - sharp].size(), hp[sharp], hp[1 - sharp]])
		for side in units:
			for u in side:
				if is_instance_valid(u) and u in G.field.actors: G.field.remove(u)
		for s in G.field._shots: s.node.queue_free()
		G.field._shots.clear()
		G.field._rains.clear()
	print("TACTICS total won %d of %d, strength left %.1f v %.1f" % [won, n, alive[0], alive[1]])

## Each piece of battle sense on its own.
func wits() -> void:
	G.new_game(31, 0, 1, "knight", "Tester")
	var at_ := _empty_ground()
	G.field.place_player(at_)
	var f: Node3D = G.field
	var p: Player = f.player
	p.veil = 9999.0
	var make := func(t: String, s: int, off: Vector2) -> Actor:
		var u: Actor = f.spawn(t, s, f.at(at_ + off))
		u.aggro = 60.0
		return u
	var clear := func():
		for a in f.actors.duplicate():
			if a != p: f.remove(a)
		f._rains.clear()
		for s in f._shots: s.node.queue_free()
		f._shots.clear()
	# a falling spell is noticed and left
	var caster: Actor = make.call("t_fire", 1, Vector2(0, 80))
	caster.stagger = 999.0
	var men := []
	for i in 8: men.append(make.call("spearman", 0, Vector2(i - 4, 20)))
	await wait(0.1)
	f.rain(caster, f.at(at_ + Vector2(0, 20)), 6.0, 1.0, 20, 6.0, {"skill": "fire"})
	f.remove(caster) # nobody to march at, so only dodging moves them
	await wait(2.5)
	var out_: int = men.filter(func(u): return Vector2(u.position.x, u.position.z).distance_to(at_ + Vector2(0, 20)) > 6.0).size()
	print("WITS rain: %d of 8 stepped out, %d quick enough to" % [out_, men.filter(func(u): return u._alert).size()])
	clear.call()
	# followers go for what their captain strikes
	var near_: Actor = make.call("militia", 1, Vector2(-6, 12))
	var chosen: Actor = make.call("militia", 1, Vector2(9, 16))
	near_.stagger = 999.0
	chosen.stagger = 999.0
	var pal: Actor = make.call("spearman", 0, Vector2(0, 2))
	pal.leader = p
	await wait(0.1)
	f.hit(p, chosen, 1.0, "blade")
	await wait(1.0)
	print("WITS focus: follower after the struck one %s" % [pal.target == chosen])
	clear.call()
	# one who is shot calls friends who would not have seen the shooter
	var bow: Actor = make.call("archer", 0, Vector2(0, -20))
	bow.stagger = 999.0
	var a: Actor = make.call("militia", 1, Vector2(0, 45))
	var b: Actor = make.call("militia", 1, Vector2(3, 45))
	a.aggro = 10.0
	b.aggro = 10.0
	await wait(1.0)
	var before := b.target
	f.hit(bow, a, 1.0, "archery", {"shot": true})
	await wait(1.0)
	print("WITS alarm: idle before %s, friend joins %s" % [before == null, b.target == bow])
	clear.call()
	# a badly hurt follower falls back to the healer
	var hurt: Actor = make.call("militia", 0, Vector2(0, 0))
	var medic: Actor = make.call("t_faith", 0, Vector2(0, -24))
	medic.stagger = 999.0
	hurt.leader = p
	var foe: Actor = make.call("militia", 1, Vector2(0, 14))
	foe.stagger = 999.0
	hurt.hp = hurt.max_hp * 0.2
	var from := hurt.position.distance_to(medic.position)
	await wait(2.0)
	print("WITS fall back: %.0f m from the healer, was %.0f" % [hurt.position.distance_to(medic.position), from])
	clear.call()

## Quest pins: one contract of every kind, on the map, the compass and through the journal; gone when done or dropped.
func quests() -> void:
	G.new_game(20, 0, 1, "knight", "Tester")
	var home: Dictionary = G.world.s.setts.filter(func(x): return x.owner == 0 and x.type == 2)[0]
	G.field.place_player(home.pos + Vector2(0, 7))
	await wait(0.6)
	for o in G.offers(home.id):
		if G.hero.h.contracts.all(func(c): return c.type != o.type): G.accept(o)
	if G.hero.h.contracts.all(func(c): return c.type != "scout"):
		var foe: Dictionary = G.world.s.setts.filter(func(x): return x.owner != 0)[0]
		G.accept({"type": "scout", "sid": foe.id, "gold": 80, "inf": 10, "text": "Count the garrison of %s" % foe.name, "from": home.id})
	var spots := G.quest_spots()
	print("contracts %s, on the map %s" % [G.hero.h.contracts.map(func(c): return c.type), spots.map(func(q): return "%d %s%s" % [q.n, q.name, " (rough)" if q.get("rough", false) else ""])])
	await wait(0.3)
	await shot("quest_hud")
	G.ui.open_map()
	await wait(0.4)
	await shot("quest_map")
	var mv: MapView = G.ui._mv
	for q in mv.quest_pins(): print("  pin %d at %s off-view %s, click finds it %s" % [q.n, q.pin.round(), q.off, mv.quest_at(q.pin).get("n", 0) == q.n])
	G.ui.close()
	G.ui.show_quest(G.hero.h.contracts.back())
	await wait(0.4)
	await shot("quest_shown")
	print("marker on it %s, zoom %.1f" % [G.ui.marker == G.quest_spot(G.hero.h.contracts.back()).pos, G.ui._mv.zoom])
	G.ui.close()
	var n := G.quest_spots().size()
	var c: Dictionary = G.hero.h.contracts.filter(func(x): return x.has("sid"))[0]
	G.progress(c.type, c.sid)
	G.hero.h.contracts.pop_back()
	print("pins %d -> %d after one done and one dropped" % [n, G.quest_spots().size()])
