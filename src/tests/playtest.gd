extends Node
var mode := ""
var out := ""
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	G.SAVE = "user://playtest_%s.dat" % mode
	Saves.root = "user://playtest_saves_" + mode # and never the player's own
	Saves.old = []
	Caller.off = not mode in ["calls", "calls_late"] # they would walk into the middle of somebody else's test
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--case="): case = a.substr(7)
		if a == "--say": G.toast.connect(func(said, _c = null, _d = null): print("  \"%s\"" % said))
	var limit := 1e6 if mode in ["trees", "plants", "battle", "raid", "oldfight", "tactics", "boss", "regional_route"] else 180.0 if mode in ["tracks", "sounds", "citywork", "kethra", "nights", "olden"] else 75.0
	get_tree().create_timer(limit, true, false, true).timeout.connect(func(): # long battle runs watch the wall clock themselves
		print("PLAYTEST TIMEOUT")
		get_tree().quit(1))
	await call(mode)
	print("done ", mode)
	get_tree().quit()

func wait(t: float) -> void: await get_tree().create_timer(t, true).timeout
func shot(nm: String) -> void:
	if DisplayServer.get_name() == "headless": return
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
	G.new_game(G.ROUTE_SEED, G.route_nation(), 1, "ranger", "Rowan", true)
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
	for a in w.s.armies: # this is about the road: nobody is camped across it today
		if w.at_war(a.nation, G.nation()): a.pos = w.s.setts[w.nation(a.nation).capital].pos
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
	if out != "":
		var approach: Vector2 = village.pos.lerp(route.crossing, 0.21)
		f.place_player(approach)
		var uphill := approach.direction_to(village.pos)
		p.yaw = atan2(-uphill.x, -uphill.y)
		p.pitch = -0.05
		await wait(0.35)
		await shot("regional-village")
		p.yaw += PI
		await wait(0.25)
		await shot("regional-valley")
		f.place_player(village.pos)
	assert(G.save_game(true) and G.load_game())
	await wait(0.5)
	assert(G.world.s.regional_route.stage == 2 and G.field.towns[village.id].style == RegionalArt.Style.HIGHLAND)
	for i in range(1, 40):
		G.world.s.hour = day + i * 24.0
		if G.world.logistics.weather() in [1, 3]: break
	await wait(0.4)
	assert(float(G.field._terrain_mat.get_shader_parameter("wet_ground")) > 0.5)
	if out != "":
		var dusk: float = floorf(G.world.s.hour / 24.0) * 24.0 + 17.55
		for i in 30:
			G.world.s.hour = dusk + 24.0 * i
			if G.world.logistics.weather() in [1, 3]: break
		f = G.field
		p = f.player
		var from_watch: Vector2 = post.pos.direction_to(route.crossing)
		var watch_view: Vector2 = post.pos + from_watch * 9.0 + from_watch.orthogonal() * 11.0
		f.place_player(watch_view)
		var toward_watch := watch_view.direction_to(post.pos.lerp(route.crossing, 0.17))
		p.yaw = atan2(-toward_watch.x, -toward_watch.y)
		p.pitch = -0.08
		await wait(1.0)
		await shot("regional-watch-rain")
	print("regional route ok: market shop, town gate, bridge watch, mounted crossing, highland arrival, rain, save and load")

func _follow_regional_road(f: Node3D, target: Vector2, reach: float) -> bool:
	var p: Player = f.player
	p.script_input = {"forward": true}
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < 24000:
		var heading: Vector2 = target - f.flat(p.position)
		if heading.length() < reach: break
		p.yaw = atan2(-heading.x, -heading.y)
		await get_tree().process_frame
	p.script_input.clear()
	var distance: float = f.flat(p.position).distance_to(target)
	if distance >= reach:
		var q: Vector2 = f.flat(p.position)
		print("Route obstruction at ", q, " moving toward ", target, " mounted ", p.mounted, " fighting ", f.live != null, " panel ", G.ui.panel.visible, " after ", Time.get_ticks_msec() - started)
		for o in f._obst.get(Vector2i(floori(q.x / 16.0), floori(q.y / 16.0)), []): if q.distance_to(Vector2(o[0], o[1])) < 8.0: print("  beside ", o)
		for a in f.actors: if a != p and a.position.distance_to(p.position) < 4.0: print("  by ", a.name, a.side, a.d.get("name", ""))
	return distance < reach

## Exercise the visual kit in an ordinary world using geography, never the menu route.
func visual_world() -> void:
	var kingdom := case == "kingdom"
	G.SAVE = "res://.godot/playtest_visual_%s.dat" % ("kingdom" if kingdom else "march")
	G.new_game(313 if kingdom else 77, 0, 1, "ranger", "Rowan", false, int(kingdom))
	var w := G.world
	var f := G.field
	assert(not w.s.has("regional_route"))
	for n in w.s.nations: n.think = INF
	for a in w.s.armies: w._idle(a, 500.0)
	for style in [RegionalArt.Style.LOWLAND, RegionalArt.Style.HIGHLAND]:
		var places: Array = w.s.setts.filter(func(t):
			return t.type == (1 if style == RegionalArt.Style.LOWLAND else 0) and RegionalArt.style_at(w.land, t.pos) == style)
		assert(not places.is_empty())
		var t: Dictionary = places[0]
		f.place_player(t.pos)
		await wait(0.6)
		var town: Town = f.towns[t.id]
		assert(town.style == style)
		var wall := RegionalArt.material(RegionalArt.WALL_SURFACES[style])
		var roof := RegionalArt.material(RegionalArt.ROOF_SURFACES[style])
		assert(wall.normal_enabled and roof.normal_enabled)
		assert(_has_art_material(town, wall) and _has_art_material(town, roof))
		assert(not town.services.is_empty() and not town.rooms.is_empty())
		if out != "":
			var focus: Vector2 = f.flat(town.services[1].pos)
			var heading: Vector2 = t.pos.direction_to(focus)
			f.player.yaw = atan2(-heading.x, -heading.y)
			await wait(0.25)
			await shot("generated-%s-%s" % ["kingdom" if kingdom else "march", "market" if style == 0 else "village"])
	var bridge: Dictionary = w.land.bridges[0]
	var edge: Vector2i = bridge.edge
	var post: Dictionary = w.s.posts.filter(func(p):
		return p.kind == "bridge" and p.a == edge.x and p.b == edge.y)[0]
	var center: Vector2 = bridge.pos
	var dir: Vector2 = bridge.dir
	f.place_player(center - dir * (bridge.half + 5.0))
	f.player.set_mounted(true)
	await wait(0.4)
	var old_watch: Node3D = f._post_nodes[post.id].node
	assert(_has_art_material(old_watch, RegionalArt.material(RegionalArt.Surface.STONE)))
	post.owner = 0 if post.owner != 0 else 1
	f._update_supply_scenery(f.flat(f.player.position))
	assert(f._post_nodes[post.id].owner == post.owner)
	assert(f._post_nodes[post.id].node != old_watch and old_watch.is_queued_for_deletion())
	assert(await _follow_regional_road(f, center, 1.25))
	assert(not f.in_water(f.player.position))
	assert(await _follow_regional_road(f, center + dir * (bridge.half + 5.0), 1.6))
	var dry := RegionalArt.material(RegionalArt.Surface.SLATE)
	RegionalArt.set_wetness(0.0)
	var dry_roughness := dry.roughness
	for i in 60:
		w.s.hour = i * 24.0 + 17.5
		if w.logistics.weather() in [1, 3]: break
	f._terrain_weather = -1
	f._update_sky()
	assert(f._weather_rain.emitting and dry.roughness < dry_roughness)
	assert(f.sky.get_shader_parameter("cloud_cover") >= 0.62)
	if out != "":
		f.player.yaw = atan2(dir.x, dir.y)
		await wait(0.65)
		await shot("generated-%s-wet-crossing" % ("kingdom" if kingdom else "march"))
	print("visual world ok: seed %d, lowland and highland kits, watch ownership, mounted crossing and wet materials" % w.s.seed)

func _has_art_material(root: Node, wanted: Material) -> bool:
	for child in root.get_children():
		if child is MeshInstance3D and child.mesh:
			for i in child.mesh.get_surface_count():
				if child.mesh.surface_get_material(i) == wanted: return true
		if _has_art_material(child, wanted): return true
	return false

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
	assert(G.save_game(true) and G.load_game())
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
	Curtain.over(G.ui, "Kingdom of Valmere", func(): pass)
	await wait(0.25)
	await shot("curtain")
	await wait(1.5)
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

func delves() -> void:
	await preload("res://src/tests/delve_playtest.gd").run(self)

func tracks() -> void:
	await preload("res://src/tests/tracks_playtest.gd").run(self)

func waterfall() -> void:
	await preload("res://src/tests/waterfall_playtest.gd").run(self)

func saves() -> void: await preload("res://src/tests/saves_playtest.gd").new(self).run()
func trees() -> void: await preload("res://src/tests/tree_playtest.gd").new(self).run() # what they cost to draw
func plants() -> void: await preload("res://src/tests/plant_playtest.gd").new(self).run() # pictures of what grows
func title() -> void:
	G.ui.show_title()
	await wait(2.5)
	await shot("title")
func ford() -> void: # the first thing in the game
	await preload("res://src/tests/people_playtest.gd").new(self).ford()
func noon() -> void: # eight bells. --case=0 signs, 2 shouts for the gates
	await preload("res://src/tests/people_playtest.gd").new(self).noon(int(case) if case.is_valid_int() else 2)
func pushes() -> void: # a battle in the open, with a lull in it and something to decide. --case=gap, shirt, chase or bridge
	await preload("res://src/tests/battle_playtest.gd").new(self).pushes(case if case != "" else "gap")
func mere() -> void: await preload("res://src/tests/battle_playtest.gd").new(self).mere()
func turnings() -> void:
	await preload("res://src/tests/battle_playtest.gd").new(self).turnings(case)
func fires() -> void: # the night before, in a host of ours
	await preload("res://src/tests/battle_playtest.gd").new(self).fires()
func olden() -> void: await preload("res://src/tests/people_playtest.gd").new(self).olden() # one of the eleven later destinies, where you can walk up to it: olden-quiet+argue
func loose() -> void: await preload("res://src/tests/people_playtest.gd").new(self).loose() # loose-room, loose-host+horn, loose-host+letter
func marks() -> void: await preload("res://src/tests/people_playtest.gd").new(self).marks() # what a place keeps of you: marks-mug, marks-empty+give+left
func day() -> void: await preload("res://src/tests/people_playtest.gd").new(self).day() # one of the big days, by its name in story.json, and what to answer: day-easy_1+sit+told
func eight() -> void: await preload("res://src/tests/people_playtest.gd").new(self).eight() # the eight days in the first autumn: eight-door+taken
func story() -> void: await preload("res://src/tests/people_playtest.gd").new(self).story() # what a county has going on: story-spoon+both
func manner() -> void: await preload("res://src/tests/people_playtest.gd").new(self).manner() # how they build: manner-keel
func quarrel() -> void: await preload("res://src/tests/people_playtest.gd").new(self).quarrel() # an order that cannot agree with itself: quarrel-red
func power() -> void: await preload("res://src/tests/people_playtest.gd").new(self).power() # somebody who speaks for one of the powers: power-nan
func old_face() -> void: await preload("res://src/tests/people_playtest.gd").new(self).old_face() # whoever sat down in the last game is at the ford in this one
func third() -> void: await preload("res://src/tests/people_playtest.gd").new(self).third() # asking for a night, and the page it is written on
func last() -> void: await preload("res://src/tests/people_playtest.gd").new(self).last() # and the last night, by how it ends
func sentry() -> void: await preload("res://src/tests/people_playtest.gd").new(self).sentry()
func first_camp() -> void: # the night after the fair
	await preload("res://src/tests/people_playtest.gd").new(self).first_camp()
func reading() -> void: # everything there is to read
	await preload("res://src/tests/people_playtest.gd").new(self).reading()
func bells() -> void: # falling back
	await preload("res://src/tests/battle_playtest.gd").new(self).bells()
func great() -> void: # what a city has under it: great-fire, great-faith...
	await preload("res://src/tests/battle_playtest.gd").new(self).great()
func towers() -> void: # who keeps the wall
	await preload("res://src/tests/battle_playtest.gd").new(self).towers()
func morrow() -> void: # and the morning after
	await preload("res://src/tests/battle_playtest.gd").new(self).morrow()
func berta() -> void: # hello on the gate, and walking off in the middle
	await preload("res://src/tests/people_playtest.gd").new(self).berta()
func nine_minutes() -> void: # the scene everything else is for
	await preload("res://src/tests/people_playtest.gd").new(self).nine_minutes()
func faces() -> void: # a row of people, near enough to look at
	await preload("res://src/tests/people_playtest.gd").new(self).faces()
func calls() -> void:
	G.new_game(99, 1, 2, "knight", "Mira")
	await wait(1.0)
	await preload("res://src/tests/calls_playtest.gd").new(self).run()
func calls_late() -> void: # the ones who come later, are sent away, or are not quite there
	G.new_game(99, 1, 2, "knight", "Mira")
	await wait(1.0)
	await preload("res://src/tests/calls_playtest.gd").new(self).run(1)

func screen() -> void: # nothing on it unless it has just changed or you have just asked
	G.new_game(99, 1, 2, "knight", "Mira")
	await wait(1.0)
	var hud: Hud = G.ui.hud
	var p: Player = G.field.player
	G.hero.h.contracts = [{"type": "clear", "poi": G.world.s.pois[3].id, "gold": 90, "inf": 8, "text": "Clear %s" % G.world.s.pois[3].name}]
	for i in 24:
		G.field.place_player(G.world.s.setts[4].pos + Vector2.from_angle(i * TAU / 24.0) * (World.radius(G.world.s.setts[4]) + 90.0))
		await wait(0.25)
		if G.camp_blocker() == "": break
	await wait(0.6)
	assert(hud.shown("body") and hud.shown("sky") and hud.shown("jobs"), "When you arrive you may look at all of it")
	await shot("screen-arrive")
	hud.toasts.clear()
	for k in hud._up: hud._up[k] = 0.0
	await wait(1.8)
	var up := hud.STAY.keys().filter(func(k): return hud.sheets[k].visible)
	print("still up when nothing happens: ", up)
	assert(up.is_empty(), str(up))
	await shot("screen-quiet")
	for i in 12:
		p.yaw += 0.12
		await wait(0.03)
	await wait(0.3)
	assert(hud.shown("way") and not hud.shown("body"), "Somebody who turns round is looking for something")
	await shot("screen-turn")
	G.hero.hp -= 30.0
	await wait(0.4)
	assert(hud.shown("body"))
	await shot("screen-hurt")
	Input.action_press("look")
	for n in 3:
		p.yaw += 1.3
		await wait(0.5)
		await shot("screen-look-%d" % n)
	assert(hud.STAY.keys().all(func(k): return hud.shown(k)))
	Input.action_release("look")
	G.hero.hp = G.hero.st("max_hp")
	await wait(1.0)
	Prefs.quiet = false
	for k in hud._up: hud._up[k] = 0.0
	await wait(1.2)
	assert(hud.STAY.keys().all(func(k): return hud.shown(k)), "Or all of it, always")
	Prefs.quiet = true
	print("screen ok")

func night() -> void:
	G.new_game(99, 1, 2, "knight", "Mira")
	await wait(1.0)
	await preload("res://src/tests/night_playtest.gd").new(self).run()

func quiet() -> void: # F9 in a release: nothing is written until it is pressed, and then what came before is there too
	var at := ProjectSettings.globalize_path("user://playtest_quiet/report")
	if DirAccess.dir_exists_absolute(at):
		for file in DirAccess.get_files_at(at): DirAccess.remove_absolute(at.path_join(file))
		DirAccess.remove_absolute(at)
	var rec: Node = load("res://src/core/playtest_recorder.gd").new(at, "", true)
	G.root.add_child(rec)
	G.new_game(77, 0, 1, "ranger", "Tester")
	G.say("Something was said before anybody pressed a key")
	rec.capture_left = 0.0
	rec.sample_left = 0.0
	await wait(1.0)
	assert(Prefs.notes and not DirAccess.dir_exists_absolute(at))
	G.ui.open_settings()
	await wait(0.4)
	await shot("settings")
	G.ui.close()
	await key(KEY_F9)
	await wait(1.0)
	assert(rec.note != null)
	await shot("quiet-note")
	rec.note.text = "a wall is missing"
	rec._finish_note(rec.note.text)
	var said := FileAccess.get_file_as_string(at.path_join("events.jsonl"))
	assert("before anybody pressed" in said and "a wall is missing" in said and said.count("\"session_started\"") == 1)
	var files := Array(DirAccess.get_files_at(at))
	assert(files.filter(func(n): return n.ends_with(".save.dat")).size() == 1 and not files.any(func(n): return "interval" in n))
	assert(not Saves.about(at.path_join(files.filter(func(n): return n.ends_with(".save.dat"))[0])).is_empty())
	print("quiet ok: ", files)

func diagnostics() -> void:
	G.new_game(G.ROUTE_SEED, G.route_nation(), 1, "ranger", "Tester", true)
	await wait(0.8)
	await key(KEY_F8)
	await wait(0.8)
	var rec: Node = get_tree().root.find_children("*", "", true, false).filter(func(n): return n.get_script() != null and n.get_script().resource_path.ends_with("playtest_recorder.gd"))[0]
	var f: Node3D = G.field
	var w: World = G.world
	var marks := func(ext: String) -> int: return Array(DirAccess.get_files_at(rec.directory)).filter(func(n): return n.ends_with(ext)).size()
	var typed := func(s: String) -> void:
		for c in s:
			var e := InputEventKey.new()
			e.unicode = c.unicode_at(0)
			e.keycode = OS.find_keycode_from_string(c.to_upper())
			e.physical_keycode = e.keycode
			for down in [true, false]: # and let go again, or the hero walks off when the note closes
				e = e.duplicate()
				e.pressed = down
				Input.parse_input_event(e)
			await get_tree().process_frame
	await key(KEY_F9) # a note, written with letters that are also keys of the game
	await wait(0.8)
	assert(rec.note != null and get_tree().paused and marks.call(".save.dat") == 1)
	await typed.call("the map is wrong")
	if out != "": await shot("diagnostics-note")
	assert(rec.note.text == "the map is wrong" and not G.ui.panel.visible)
	await key(KEY_ENTER)
	await wait(0.3)
	assert(rec.note == null and not get_tree().paused and not G.ui.panel.visible)
	await key(KEY_F9) # and one without, over an open panel
	await wait(0.5)
	await key(KEY_ESCAPE)
	await wait(0.2)
	assert(rec.note == null and not G.ui.panel.visible and marks.call(".save.dat") == 2)
	G.ui.open_journal()
	await key(KEY_F9)
	await wait(0.5)
	await key(KEY_ESCAPE)
	await wait(0.2)
	assert(G.ui.panel.visible and get_tree().paused and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	G.ui.close()
	var table: WarTable = f.wartable # up to the war table, look at it, take nothing
	for i in 40: if table.table == Vector2.INF: await wait(0.2)
	f.player.position = f.resolve(table.cw.at(table.table) + Vector3(1.6, 0, 1.6), 0.5)
	for i in 40: if not G.ui.hud._spot.get("label", "").begins_with("The war table"): await wait(0.2)
	await wait(2.0)
	print("at the table: \"%s\", %.1f m, danger %s, dead %s" % [G.ui.hud._spot.get("label", ""), f.player.position.distance_to(table.cw.at(table.table)), f.in_danger, f.player.dead])
	if out != "": await shot("diagnostics-table")
	await key(KEY_E)
	await wait(0.4)
	assert(G.ui.panel.visible)
	G.ui.close()
	await wait(0.4)
	var town: Dictionary = w.nearest_sett(f.flat(f.player.position))
	f.place_player(town.pos + Vector2(World.radius(town) + 90.0, 0)) # and away
	await wait(4.0)
	rec.events.flush()
	var rows := {}
	for line in FileAccess.get_file_as_string(rec.directory.path_join("events.jsonl")).split("\n", false):
		var d: Dictionary = JSON.parse_string(line)
		rows.get_or_add(d.kind, []).append(d)
	assert(rows.note.map(func(d): return d.text) == ["the map is wrong", "", ""] and rows.moment_kept.size() == 3 and rows.moment_kept[0].mark == rows.note[0].mark)
	assert(rows.used.any(func(d): return d.label.begins_with("The war table")) and rows.has("panel_left_unanswered"))
	assert(rows.arrived[0].place == town.name and rows.left[0].place == town.name and rows.left[0].used.any(func(k): return k.begins_with("The war table")) and not rows.left[0].never_near.is_empty())
	print("left: ", rows.left[0])
	await wait(4.0)
	print("diagnostics smoke test: both hotkeys, notes, kept moments, the trail and the automatic capture")

func moments() -> void: # kept in a battle, underground and in defeat, where an ordinary save cannot be made
	var path := "user://playtest_moments_kept.dat"
	for way in ["battle", "cave", "defeat"]:
		G.new_game(22, 0, 1, "knight", "Tester")
		await wait(0.5)
		var w := G.world
		var f: Node3D = G.field
		var at := Vector2.ZERO
		match way:
			"battle":
				var t: Dictionary = w.s.setts.filter(func(x): return x.owner == 1 and x.type == 1 and x.battle < 0)[0]
				var a: Dictionary = w.s.armies.filter(func(x): return x.nation == 0 and not x.get("patrol", false))[0]
				a.merge({"target": t.id, "men": 700.0, "supply": 80.0, "order": "attack", "state": "siege", "pos": t.pos + World.camp_offset(t)}, true)
				w.start_assault(a)
				f.place_player(t.pos + w.battle(t.battle).from * (World.radius(t) + 40.0))
				await wait(1.0)
				f.join_siege(t.battle)
				await wait(3.0)
				at = f.flat(f.player.position)
				assert(f.live != null)
			"cave":
				var q: Dictionary = w.s.pois.filter(func(x): return DB.POIS[x.kind].get("dungeon", false))[0]
				at = q.pos
				f.enter_dungeon(q)
				await wait(1.0)
				assert(f.dungeon != null)
			"defeat":
				at = f.flat(f.player.position)
				G.hero.hp = 0.0
		var battles: int = w.s.battles.size()
		var hp: float = G.hero.hp
		assert(not G.can_save() and G.save_copy(path) and G.hero.hp == hp) # and the game that is running does not notice
		await wait(0.5)
		var day: float = G._read(path).world.hour
		var mine: String = G.SAVE
		G.SAVE = path
		assert(G.load_game())
		G.SAVE = mine
		await wait(2.0)
		f = G.field
		print("%s: opens %.0f m away, hp %d, %d battles of %d, in a battle %s, underground %s, can save %s" % [way, f.flat(f.player.position).distance_to(at), G.hero.hp, G.world.s.battles.size(), battles, f.live != null, f.dungeon != null, G.can_save()])
		assert(f.flat(f.player.position).distance_to(at) < 30.0 and G.hero.hp >= 1.0 and f.live == null and f.dungeon == null and G.can_save())
		assert(G.world.s.hour >= day and G.world.s.hour < day + 1.0 and G.world.s.battles.size() == battles)

func moment() -> void: # a kept moment, opened again. BANNERS_PLAYTEST_OPEN says which
	for i in 100: if G.field == null: await wait(0.2)
	await wait(2.0)
	assert(G.field != null and G.SAVE == "user://playtest_moment.dat")
	print("opened %s at %s, hour %.2f, hp %d" % [G.hero.h.name, G.field.flat(G.field.player.position).round(), G.world.s.hour, G.hero.hp])
	await shot("moment")
	assert(G.save_game(true))

func explore() -> void:
	G.new_game(77, 1, 2, "reaver", "Tester")
	await wait(1.0)
	var q: Dictionary = G.world.s.pois.filter(func(x): return x.kind == "barrow" and x.cleared < 0.0)[0]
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
	var here := G.world.nearest_sett(G.field.flat(p.position))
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
	for f in [G.ui.open_map, G.ui.open_character, G.ui.open_inventory, G.ui.open_realm, G.ui.open_journal, G.ui.open_help, G.ui.open_settings, G.ui.pause_panel, G.ui.show_end]:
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
		var at := G.world.nearest_sett(G.field.flat(G.field.player.position))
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
	works(t, "ready" if not "bare" in case else "bare")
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
	print("%s: %s after %ds. men %d v %d -> %d v %d, stages %s, my kills %d (best 1.5s: %d), fell %d times, most bodies %d, captives %d, ran %s taken %s moods %s, %d ms" % [case, ("attackers won" if t.owner == b.atk else "defenders held") if L.ended else "UNFINISHED", L.age, men0[0], men0[1], L.men(0), L.men(1), stages, L.my_kills, burst, deaths, most, G.world.s.get("captives", []).size(), L.ran, L.taken, L.felt.map(func(x): return roundi(100.0 * x / maxf(L.felt.reduce(func(p, q): return p + q), 1.0))), Time.get_ticks_msec() - wall])

## A siege as it stands on the morning of the assault: "bare", "ready" (ladders, ram, ring) or "breach" (all of that and a hole in the wall).
func works(t: Dictionary, how: String) -> void:
	t.erase("siege")
	t.erase("fort")
	var g := Siege.open(G.world, t)
	if how == "bare": return
	g.ring = 1.0
	for k in ["ladders", "ram"]: g.works[k] = 1.0
	if t.type > 0 and how == "breach":
		g.works["engines"] = 1.0
		g.works["tower"] = 1.0
		t.fort.walls[g.front] = 0.0

## A forlorn hope from the call to the names. hope-JOB.TYPE.SIDE
func hope() -> void:
	var c := case.split(".")
	var type := int(c[1])
	var me := int(c[2])
	G.new_game(20 + type, 0, 1, "captain", "Tester")
	prepare("captain", 16, 6)
	for m in G.hero.h.retinue: Company.sign_on(G.world, m)
	var t: Dictionary = G.world.s.setts.filter(func(x): return x.owner == (0 if me == 1 else 1) and x.type == type and x.battle < 0)[0]
	for a in G.world.s.armies.filter(func(x): return x.nation == 1 - t.owner and not x.has("patrol")).slice(0, 1):
		a.target = t.id
		a.state = "siege"
		a.order = "attack"
		a.pos = t.pos + World.camp_offset(t)
		a.men = 800.0
		a.supply = 80.0
		t.garrison = World.CAP[type] * 0.8
		t.food = 60.0
		works(t, "ready")
		G.world.start_assault(a)
	var b: Dictionary = G.world.battle(t.battle)
	G.field.place_player(t.pos + b.from * (World.radius(t) + (30.0 if me == 0 else -14.0)))
	await wait(0.2)
	G.field.join_siege(b.id)
	var L: LiveBattle = G.field.live
	var p: Player = G.field.player
	for i in 40:
		bot(i)
		await wait(0.1)
	if c[0] == "winch":
		b["phase"] = 1
		L._set_front()
		await wait(0.6)
	if c[0] == "captain":
		L._captain_t = [0.0, 0.0]
		await wait(1.0)
	L.fell = [9, 9]
	L.worst = [L.objective_pos, L.objective_pos]
	G.ui.open_hope()
	await wait(0.3)
	await shot("hope-call-" + c[0])
	G.ui.close()
	print("jobs open: ", Hope.open_to(L, me))
	var who := Hope.volunteers(L, me)
	assert(not who.is_empty() and c[0] in Hope.open_to(L, me))
	var men0: float = L.men(1 - me)
	L.hope = Hope.new()
	L.hope.start(L, me, c[0], who, true)
	p.give_order("go")
	var n := 0
	while L.hope.over == "" and not L.ended and n < 900:
		if L.hope.job != "captain" and p.position.distance_to(L.hope.pos) > 5.0 and n % 5 == 0: # walk there with them, by the way in
			var way: Vector3 = G.field.waypoint(p.position, L.hope.pos, p.side)
			if p._over.is_empty(): p.position = p.position.move_toward(way, 2.0)
			var rung: Dictionary = G.field.ladder_for(p, L.hope.pos)
			if not rung.is_empty(): p.scale_wall(rung.top, rung.inside)
			elif p._over.is_empty(): p.position.y = G.field.ground(p.position.x, p.position.z)
		if L.hope.job == "captain" or p.position.distance_to(L.hope.pos) < 9.0: bot(n)
		else: p.script_input = {"none": true}
		if G.hero.hp < 200.0: G.hero.hp = G.hero.st("max_hp")
		p.give_order("with")
		n += 1
		await wait(0.1)
		if n == 30: await shot("hope-out-" + c[0])
		if n % 100 == 0: print("  %ds: %d alive, me %.0fm away, held %.1f" % [n / 10, L.hope.alive().size(), p.position.distance_to(L.hope.pos), L.hope.held])
	print("hope %s: %s after %.0fs, %d of %d alive, gate %.1f food %.0f works %s lanterns %s pressure %.2f phase %d enemy men %.0f -> %.0f" % [case, L.hope.over, n * 0.1, L.hope.alive().size(), L.hope.asked, t.fort.gates[t.siege.front] if type > 0 and t.has("siege") else -1.0,
		t.food, t.get("siege", {}).get("works", {}), t.fort.lanterns, b.get("pressure", 0.0), b.get("phase", 0), men0, L.men(1 - me)])
	assert(L.hope.over != "")
	var h0 := L.hope
	if not L.ended: L._finish(me == 0)
	print("callers %d, record %s, grades %s" % [G.hero.h.get("callers", []).size(), G.hero.h.hopes, G.hero.h.retinue.map(func(m): return Company.title(m))])
	assert(h0.alive().is_empty() or not G.hero.h.callers.is_empty())
	await wait(0.6)
	await shot("hope-home-" + c[0])
	G.ui.close()
	G.ui.open_company()
	await wait(0.3)
	await shot("hope-company-" + c[0])
	G.ui.close()

## What one person can do about a siege from outside and from inside. siegework-SIDE
func siegework() -> void:
	var me := int(case)
	G.new_game(77, 0, 1, "nightblade", "Tester")
	prepare("nightblade", 14, 5)
	var w := G.world
	G.hero.h.gold = 5000
	G.hero.h.influence = 500.0
	var t: Dictionary = w.s.setts.filter(func(x): return x.owner == me and x.type == 1 and x.battle < 0)[0] if me == 1 else w.s.setts.filter(func(x): return x.owner == 0 and x.type == 1 and x.battle < 0)[0]
	var foe := 0 if me == 1 else 1
	for n in w.s.nations: n.think = INF
	var a: Dictionary = w.s.armies.filter(func(x): return x.nation == foe and not x.has("patrol"))[0]
	for o in w.s.armies: if o != a: w._idle(o, 900.0)
	a.target = t.id
	a.state = "siege"
	a.order = "attack"
	a.loc = t.id
	a.pos = t.pos + World.camp_offset(t)
	a.men = 500.0
	a.until = w.s.hour + 500.0
	Siege.open(w, t)
	w.advance(8.0)
	G.field.place_player(t.pos + (World.camp_offset(t).normalized() * (World.radius(t) + 60.0) if me == 1 else Vector2(2, 9)))
	await wait(1.0)
	G.field.in_danger = false
	var done := {}
	for turn in 14:
		if not t.has("siege"): break
		var jobs := SiegeJobs.list(t).filter(func(j): return not done.has(j.id) and SiegeJobs.block(t, j) == "")
		if jobs.is_empty(): break
		var j: Dictionary = jobs[0]
		if turn == 2:
			G.ui.open_siege(t)
			await wait(0.3)
			await shot("siegework-%d" % me)
			G.ui.close()
		done[j.id] = SiegeJobs.act(t, j)
		G.field.in_danger = false
	print("side %d jobs %s" % [me, done])
	if t.has("siege"): for l in SiegeJobs.report(t): print("   ", l)
	assert(done.size() >= 5)
	print("siegework ok")

## The moving parts of a siege: gate, breach, ladders, wards. walls-TYPE
func walls() -> void:
	var type := int(case) if case.is_valid_int() else 1
	G.new_game(20 + type, 0, 1, "pyromancer", "Tester")
	prepare("pyromancer", 20, 6)
	G.world.s.hour = 9.0
	var w := G.world
	var f: Node3D = G.field
	var p: Player = f.player
	for n in w.s.nations: n.think = INF
	var t: Dictionary = w.s.setts.filter(func(x): return x.owner == 1 and x.type == type and x.battle < 0 and w.defenders(x.id, 1).is_empty())[0]
	var host: Dictionary = w.s.armies[0]
	for o in w.s.armies: if o != host: w._idle(o, 900.0)
	host.target = t.id
	host.state = "siege"
	host.order = "attack"
	host.loc = t.id
	host.pos = t.pos + World.camp_offset(t)
	host.men = 700.0
	host.until = w.s.hour + 400.0
	works(t, "breach")
	var out_: Vector2 = Siege.quarter_dir(t, t.siege.front)
	f.place_player(t.pos + out_ * (World.radius(t) + 34.0))
	p.yaw = atan2(out_.x, out_.y)
	await wait(2.5)
	await shot("walls-%d-outside" % type)
	var town: Town = f.towns[t.id]
	var r := town.ramparts
	var front: int = t.siege.front
	assert(r.doors[front].shut and r.spans[front].down and not r.spans[(front + 1) % 4].down and r.gear.size() == 4)
	# The gate stops people, the breach does not.
	var gate: Vector3 = town._org + r.doors[front].pos
	var hole: Vector3 = town._org + r.spans[front].pos
	assert(f.solid(gate + Vector3(0, 1, 0)) and not f.solid(hole + Vector3(0, 1, 0)))
	var inside: Vector3 = f.waypoint(gate + r.doors[front].dir * 12.0, town._org, 0)
	print("the way in from the gate is by the %s" % ("breach" if inside.distance_to(hole) < 2.0 else "ladder" if r.ladders.any(func(l): return inside.distance_to(town._org + l.foot) < 2.0) else "gate"))
	assert(inside.distance_to(gate) > 2.0)
	# Wards: the same spell inside a lit quarter, and after its lantern is shot out.
	var q := (front + 2) % 4
	var mark: Vector3 = town._org + r.spans[q].dir * (town.wall_r - 7.0)
	var foe: Actor = f.spawn("militia", 1, f.at(f.flat(mark)))
	foe.max_hp = 9999.0
	foe.hp = 9999.0
	foe.calm = false
	var warded: float = f.hit(p, foe, 100.0, "fire", {"area": true, "true": true, "dot": true})
	var plain: float = f.hit(p, foe, 100.0, "fire", {"true": true, "dot": true})
	var lamp: Vector3 = town._org + r.lamps[q].pos
	for i in 2: f.shoot(p, lamp + r.spans[q].dir * 9.0, -r.spans[q].dir * 40.0, 10.0, {"skill": "archery"}, "arrow")
	await wait(0.6)
	var dark: float = f.hit(p, foe, 100.0, "fire", {"area": true, "true": true, "dot": true})
	print("area spell under the ward %.0f, a bolt %.0f, once the lantern is out %.0f; lantern %.2f" % [warded, plain, dark, t.fort.lanterns[q]])
	assert(warded < plain * 0.35 and dark > plain * 0.9 and t.fort.lanterns[q] < 0.1)
	f.remove(foe)
	# Over the wall by ladder.
	var l: Dictionary = r.ladders[0]
	p.scale_wall(town._org + l.top, town._org + l.inside)
	await wait(1.1)
	await shot("walls-%d-ladder" % type)
	await wait(2.2)
	assert(p.position.distance_to(town._org) < town.wall_r)
	print("over the wall: %.1f m inside it" % (town.wall_r - p.position.distance_to(town._org)))
	# The damage outlives the siege and a save.
	host.until = w.s.hour
	w._retreat(host)
	host.target = -1
	w.advance(2.0)
	assert(not t.has("siege"))
	f.place_player(t.pos + out_ * (World.radius(t) + 34.0))
	assert(G.save_game(true) and G.load_game())
	await wait(2.0)
	r = G.field.towns[t.id].ramparts
	assert(r.spans[front].down and not r.doors[front].shut and r.gear.is_empty())
	await shot("walls-%d-after" % type)
	print("walls ok")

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
		if t.type == 1: Siege.fort(G.world, t)["opened"] = G.world.s.hour + 48.0 # somebody left a gate for us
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
	e.pos = f.flat(p.position) + Vector2(60, 0)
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
		p.position = f.at(G.field.flat(p.position)) + Vector3(-5.0 if k == 0 else 11.0, 0, -4.5 if k == 0 else 0.0)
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
	e.pos = f.flat(f.player.position) - Vector2(0, 80)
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
	Siege.fort(G.world, t)["opened"] = G.world.s.hour + 48.0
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
	assert(is_equal_approx(f.at(bridge.pos).y, bridge.height) and not f.in_water(f.at(bridge.pos)))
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
		print("  after 1.2 s: chunks %d, waiting %d, height above ground %.1f" % [f._chunks.size(), f._todo.size(), f.player.position.y - f.ground(f.player.position.x, f.player.position.z)])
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
	var out_: int = men.filter(func(u): return f.flat(u.position).distance_to(at_ + Vector2(0, 20)) > 6.0).size()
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

## crowd-TYPE.CAP  frame rate in a siege watched from the middle of it. CAP is bodies per side (0: as the game sets it).
## Prints how the time splits between our scripts, the renderer's work on the processor, and the graphics chip.
func crowd() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var c := case.split(".")
	var ty := int(c[0])
	if int(c[1]) > 0: LiveBattle.SIEGE_CAP = [int(c[1]), int(c[1]), int(c[1])]
	G.new_game(31, 0, 1, "knight", "Tester")
	prepare("knight", 12, 0)
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var t: Dictionary = G.world.s.setts.filter(func(x): return x.owner != 0 and x.type == ty and x.battle < 0)[0]
	var hosts: Array = G.world.s.armies.filter(func(x): return x.nation == 0 and not x.has("patrol") and x.state != "fight").slice(0, 2)
	for a in hosts:
		a.target = t.id
		a.state = "siege"
		a.order = "attack"
		a.pos = t.pos + World.camp_offset(t)
		a.men = 700.0
		a.supply = 90.0
	t.garrison = World.CAP[t.type] * 1.5
	G.world.start_assault(hosts[0])
	var b: Dictionary = G.world.battle(t.battle)
	var p: Player = G.field.player
	G.field.place_player(t.pos + b.from * (World.radius(t) + 40.0))
	p.yaw = atan2(b.from.x, b.from.y)
	await wait(2.0)
	await _frames("quiet, before the battle", vp)
	G.field.join_siege(b.id)
	for k in 200: # the crowd arrives a squad at a time
		if G.field.live == null or G.field.live.units[0].size() + G.field.live.units[1].size() >= 2 * LiveBattle.SIEGE_CAP[ty] - 4: break
		p.veil = 60.0
		await wait(0.1)
	for round in 3:
		p.veil = 60.0
		G.hero.hp = G.hero.st("max_hp")
		await _frames("battle, look %d" % round, vp)
		if round == 0: await shot("crowd_%s" % case)
		p.yaw += 0.7

func _frames(label: String, vp: RID) -> void:
	var ms := []
	var cpu := 0.0
	var gpu := 0.0
	var t0 := Time.get_ticks_usec()
	var last := t0
	while last - t0 < 5000000:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		ms.append((now - last) / 1000.0)
		last = now
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
	ms.sort()
	var n := ms.size()
	print("%s: %.0f fps, slowest 1%% of frames %.0f fps | per frame: drawing setup %.1f ms, graphics chip %.1f ms | %d characters, %d draw calls, %d nodes" % [label, n / 5.0, 1000.0 / ms[int(n * 0.99)], cpu / n, gpu / n,
		G.field.actors.size(), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])

## Three realms in one place, in the real game. Screenshots of the war map, a town fought over by three, and a load changing hands.
func threeway() -> void:
	G.new_game(77, 0, 1, "knight", "Tester")
	prepare("knight", 14, 6)
	var w := G.world
	var f = G.field
	var p: Player = f.player
	var t: Dictionary = w.s.setts.filter(func(x): return x.owner == 1 and x.type == 1 and x.battle < 0)[0]
	var ours: Dictionary = w.s.armies.filter(func(a): return a.nation == 0 and not a.has("patrol") and a.state != "fight")[0]
	var third: Dictionary = w.s.armies.filter(func(a): return a.nation == 2 and not a.has("patrol") and a.state != "fight")[0]
	for a in [ours, third]:
		a.men = 600.0
		a.supply = 90.0
		a.order = "attack"
		a.target = t.id
		a.loc = t.id
		a.path = []
		a.pos = t.pos + World.camp_offset(t)
	ours.state = "siege"
	third.state = "march"
	third.pos = t.pos + Vector2(900, 0)
	t.garrison = 330.0
	var b := w.start_assault(ours)
	f.place_player(t.pos + b.from * (World.radius(t) + 40.0))
	p.yaw = atan2(b.from.x, b.from.y)
	await wait(1.0)
	f.join_siege(b.id)
	var L: LiveBattle = f.live
	await wait(6.0)
	print("two sides: my side %d, on the field %s" % [L.my_side, L.units.map(func(u): return u.size())])
	assert(L.b.id == b.id)
	third.path = []
	if third.state != "fight": w._arrive(third) # while the fight is on
	var hits := {}
	for i in 220:
		p.veil = 60.0
		G.hero.hp = G.hero.st("max_hp")
		p.script_input = {"none": true}
		await wait(0.1)
		if i == 60: await shot("three_a")
		if i == 140: await shot("three_b")
		for u in f.actors:
			if not u.dead and u.in_battle and is_instance_valid(u.target) and u.target != null: hits["%d on %d" % [u.side, u.target.side]] = hits.get("%d on %d" % [u.side, u.target.side], 0) + 1
	print("three sides: on the field %s, men %s, %s, who aims at whom %s" % [L.units.map(func(u): return u.size()), range(L.units.size()).map(func(s): return int(L.men(s))), L.front_status, hits])
	L.b.others[0].men = L.b.others[0].men0 * 0.3 # and now the third has had enough
	await wait(0.5)
	print("third army gone %s, state %s, men %d, battle still on %s" % [L.gone(2), third.state, third.men, f.live != null])
	L.release(false)
	# A battle that is none of ours: Drakhan holding a town against Sarn.
	var u2: Dictionary = w.s.setts.filter(func(x): return x.owner == 1 and x.type == 1 and x.battle < 0)[0]
	third.men = 500.0
	third.order = "attack"
	third.target = u2.id
	third.state = "siege"
	third.pos = u2.pos + World.camp_offset(u2)
	var b2 := w.start_assault(third)
	f.place_player(u2.pos + b2.from * (World.radius(u2) + 40.0))
	await wait(1.0)
	G.ui.open_map()
	await wait(0.4)
	await shot("war_map")
	G.ui.close()
	f.join_siege(b2.id)
	await wait(3.0)
	print("their battle: my side %d, status %s, foes near me %d" % [f.live.my_side, f.live.front_status, f.actors.filter(func(a): return f.hostile(a, p)).size()])
	b2.def_men = 1.0
	await wait(1.0)
	print("it ended: live %s, %s now held by %d, influence %.0f" % [f.live != null, u2.name, u2.owner, G.hero.h.influence])
	Realms.sign_truce(w, 0, 2, 9.0, "for the test")
	print("under truce, soldiers of 2 still hostile: %d; raid says: %s" % [f.actors.filter(func(a): return a.side == 2 and f.hostile(a, p)).size(), G.raid_block(w.s.setts.filter(func(x): return x.owner == 2)[0].id)])
	G.ui.open_realm()
	await wait(0.3)
	await shot("realm")
	G.ui.close()
	# Rob a Drakhan train by the roadside and watch the banner change.
	var e: Array = w.s.edges.filter(func(q): return w.s.setts[q[0]].owner == 1 and w.s.setts[q[1]].owner == 1 and w.s.setts[q[0]].battle < 0 and not w.logistics._haul(q[0], q[1], 0.0, 0).is_empty())[0]
	w.s.setts[e[0]].food = 120.0
	var c := w.logistics._send(w.s.setts[e[0]], e[1], "relief", e)
	w.advance(2.0)
	f.live = null
	for a in f.actors.duplicate(): if a != p and a.side != 0: f.remove(a)
	f.place_player(c.pos + Vector2(9, 9))
	await wait(1.2)
	p.yaw = atan2(9.0, 9.0)
	await shot("wagon_before")
	G.ambush_convoy(c.id)
	await wait(1.2)
	print("after the ambush: nation %d, kind %s, food %.0f, bound for %s, banner %s, grain %d" % [c.nation, c.kind, c.food, w.s.setts[c.dest].name, f._wagons[c.id].get_meta("nation") if f._wagons.has(c.id) else "none", G.hero.h.get("grain", 0)])
	G.ui.open_convoy(c.id)
	await wait(0.3)
	await shot("wagon_after")
	G.ui.close()

## Moving the scene's origin must be invisible: every actor, house, service and tower stays where it was on the map.
func recentre() -> void:
	G.new_game(int(case) if case.is_valid_int() else 4242, 0, 1, "ranger", "Tester", false, 2)
	prepare("ranger", 12, 6)
	G.world.s.hour = 9.0
	var f: Node3D = G.field
	var p: Player = f.player
	await wait(3.0)
	var far_: Array = G.world.s.setts.filter(func(t): return t.owner == 0)
	far_.sort_custom(func(a, b): return a.pos.length() > b.pos.length())
	var snap := func() -> Dictionary:
		var d := {}
		for a in f.actors: d[a.get_instance_id()] = [f.flat(a.position), f.flat(a.post) if a.post != Vector3.INF else Vector2.ZERO, a.position.y]
		for sid in f.towns:
			var t: Town = f.towns[sid]
			for i in t.services.size(): d["%d s%d" % [sid, i]] = [f.flat(t.services[i].pos), f.flat(t.position), t.position.y]
			for i in t.homes.size(): d["%d h%d" % [sid, i]] = [f.flat(t.homes[i]), f.flat(t._org), t._org.y]
			for i in t.gates.size(): d["%d g%d" % [sid, i]] = [f.flat(t.gates[i]), Vector2.ZERO, 0.0]
			for i in t._folk.size(): d["%d f%d" % [sid, i]] = [f.flat(t._folk[i].work), f.flat(t._folk[i].home), t._folk[i].eve.y]
		for w in f.works: d["w" + str(w.id)] = [f.flat(w.pos), f.flat(w.get("base", w.pos)), f.flat(w.get("top", w.pos)).x]
		for k in f._herbs:
			for h in f._herbs[k]: d["p" + str(h.id)] = [f.flat(h.pos), f.flat(h.node.position) if h.node else Vector2.ZERO, 0.0]
		d["cam"] = [f.flat(p.cam.position), f.flat(p.steed.position), p.cam.position.y]
		d["solid"] = [f.flat(f.resolve(p.position + Vector3(3, 0, 0), 0.5)), Vector2(f.ground(p.position.x + 9.0, p.position.z), f.terrain_speed(p.position)), 0.0]
		return d
	for k in 3:
		f.place_player(far_[k].pos + Vector2(0, 7))
		await wait(4.0)
		if out != "": await shot("recentre-%d-before" % k)
		var before: Dictionary = snap.call()
		var from: Vector2 = f.origin
		f._recentre(f.flat(p.position) + Vector2(1500 * (k + 1), -900))
		var after: Dictionary = snap.call()
		var worst := 0.0
		var what := ""
		for id in before:
			var off := maxf(before[id][0].distance_to(after[id][0]), maxf(before[id][1].distance_to(after[id][1]), absf(before[id][2] - after[id][2])))
			if off > worst:
				worst = off
				what = str(id)
		print("%s: origin %s to %s, %d things checked, furthest moved %.4f m (%s)" % [far_[k].name, from, f.origin, before.size(), worst, what])
		assert(before.size() == after.size() and worst < 0.02)
		await get_tree().process_frame
		if out != "": await shot("recentre-%d-after" % k)
		await wait(3.0)

## The full country: arriving, riding along a road, the map, and how smoothly it goes.
func kingdom() -> void:
	var t0 := Time.get_ticks_msec()
	G.new_game(int(case) if case.is_valid_int() else 4242, 0, 1, "ranger", "Tester", false, 2)
	print("made in %d ms: %d places, %d realms" % [Time.get_ticks_msec() - t0, G.world.s.setts.size(), G.world.s.nations.size()])
	prepare("ranger", 12, 6)
	var w := G.world
	var f: Node3D = G.field
	var p: Player = f.player
	w.s.hour = 9.0
	await wait(3.0)
	print("a day passes in %.0f minutes" % (24.0 / w.hours_per_second() / 60.0))
	await shot("kingdom-start")
	t0 = Time.get_ticks_msec()
	await key(KEY_M)
	print("map opened in %d ms" % (Time.get_ticks_msec() - t0))
	await wait(0.3)
	await shot("kingdom-map")
	G.ui.close()
	t0 = Time.get_ticks_usec()
	var saved := G.save_game()
	print("save held the game for %.1f ms, then ended %s" % [(Time.get_ticks_usec() - t0) / 1000.0, saved and G.finish_saving()])
	var mine: Array = w.s.setts.filter(func(t): return t.owner == 0)
	mine.sort_custom(func(a, b): return a.pos.length() > b.pos.length())
	t0 = Time.get_ticks_msec()
	f.place_player(mine[0].pos + Vector2(World.radius(mine[0]) + 30.0, 0))
	print("arrived %.1f km from the middle in %d ms" % [mine[0].pos.length() / 1000.0, Time.get_ticks_msec() - t0])
	await wait(3.0)
	p.set_mounted(true)
	var frames := []
	var last := Time.get_ticks_usec()
	var t := 0.0
	var start: Vector2 = f.flat(p.position)
	Engine.time_scale = 3.0 # three times as fast as a horse: harder on the machine than playing is
	while t < 22.0:
		G.hero.sp = 200.0
		G.hero.hp = G.hero.st("max_hp")
		var d: Vector2 = -f.flat(p.position)
		p.yaw = atan2(-d.x, -d.y)
		p.script_input = {"forward": true, "sprint": true}
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		frames.append((now - last) / 1000.0)
		t += (now - last) / 1e6
		last = now
	Engine.time_scale = 1.0
	p.script_input = {}
	frames.sort()
	print("rode %.0f m, origin now %s; median %.1f ms, 99th %.1f, worst %.1f; %.0f MB in use" % [start.distance_to(f.flat(p.position)), f.origin, frames[frames.size() / 2], frames[-1 - frames.size() / 100], frames[-1], OS.get_static_memory_usage() / 1e6])
	await wait(0.5)
	await shot("kingdom-ride")
	assert(G.save_game(true) and G.load_game())
	print("loaded at %s" % G.field.flat(G.field.player.position))
	await wait(2.0)
	await shot("kingdom-loaded")


## Exercise the shared actor wardrobe through gear swaps, settlement spawns and mounted poses.
func character_art() -> void:
	var generated := case == "generated"
	G.new_game(77 if generated else G.ROUTE_SEED, 0 if generated else G.route_nation(), 1, "ranger", "Rowan", not generated)
	var f := G.field
	var p: Player = f.player
	var w := G.world
	for day in 30:
		w.s.hour = 11.0 + day * 24.0
		if w.logistics.weather() == 0: break
	var gear: Dictionary = p.hero.h.gear
	var body: MeshInstance3D = p.model.get_node("body")
	var hand := p.weapon_node.get_parent()
	var travel := body.mesh
	gear.armor = DB.make_item(G.rng, "bulwark", 4, "plate", 0)
	gear.weapon = DB.make_item(G.rng, "blade", 2, "sword", 0)
	gear.offhand = DB.make_item(G.rng, "bulwark", 2, "shield", 0)
	p.show_gear()
	var shield := p.off_node.mesh
	assert(body.mesh != travel and p.weapon_node.get_parent() == hand and shield != null)
	assert(p.weapon_node.mesh == Models.equipment("sword", DB.COLORS.blade, 1))
	p.on_action("swap")
	assert(p.using_bow and p.off_node.mesh == null)
	p.on_action("swap")
	assert(not p.using_bow and p.off_node.mesh == shield)
	gear.weapon = DB.make_item(G.rng, "great", 0, "axe", 0)
	p.show_gear()
	assert(p.off_node.mesh == null)
	gear.weapon = DB.make_item(G.rng, "fire", 0, "staff_fire", 0)
	gear.offhand = DB.make_item(G.rng, "fire", 0, "tome", 0)
	gear.armor = DB.make_item(G.rng, "fire", 0, "robe", 0)
	var plate := body.mesh
	p.show_gear()
	assert(body.mesh != plate and p.off_node.mesh != shield and p.off_node.mesh != null)
	for base in ["sword", "dagger", "axe", "spear", "lance", "bow", "staff", "club", "shield", "tome"]:
		assert(Models.equipment(base, Color.WHEAT).get_surface_count() > 0)
	assert(Models.arrow(Models.LINEN).get_surface_count() > 0)
	gear.armor = DB.make_item(G.rng, "archery", 0, "light", 0)
	gear.weapon = DB.make_item(G.rng, "blade", 0, "sword", 0)
	gear.offhand = DB.make_item(G.rng, "bulwark", 2, "shield", 0)
	p.hero.refresh(w)
	p.show_gear()
	var market := {}
	var village := {}
	if generated:
		for t in w.s.setts:
			var style := RegionalArt.style_at(w.land, t.pos)
			if market.is_empty() and t.type == 1 and style == RegionalArt.Style.LOWLAND: market = t
			if village.is_empty() and t.type == 0 and style == RegionalArt.Style.HIGHLAND: village = t
	else:
		market = w.s.setts[w.s.regional_route.market]
		village = w.s.setts[w.s.regional_route.village]
	assert(not market.is_empty() and not village.is_empty())
	await wait(0.8)
	for settlement in [market, village]:
		f.place_player(settlement.pos + Vector2(0, 8))
		await wait(0.9)
		var town: Town = f.towns[settlement.id]
		assert(town.people and town._folk.any(func(folk): return folk.role == "merchant" and is_instance_valid(folk.actor)))
	var village_pos: Vector2 = village.pos
	var toward: Vector2 = market.pos if generated else w.s.regional_route.crossing
	f.place_player(village_pos.move_toward(toward, World.radius(village) + 16.0))
	await wait(0.5)
	var cavalry: Actor = f.spawn("c_bulwark", G.nation(), p.position + Vector3(4, 0, 0))
	cavalry.calm = true
	cavalry.rotation.y = 0.4
	cavalry.animate(0.0)
	assert(cavalry.mounted and cavalry.horse.has_node("hind_l"))
	p.set_mounted(true)
	p.moving = 8.0
	p.animate(0.14)
	assert(p.steed.get_parent() == p and is_equal_approx(p.model.position.y - p.steed.position.y, Actor.SEAT))
	var fore: Node3D = p.steed.get_node("leg_l")
	var hind: Node3D = p.steed.get_node("hind_l")
	assert(absf(fore.rotation.x - hind.rotation.x) > 0.05)
	p.set_mounted(false)
	assert(p.steed.get_parent() == f.outdoors and p.model.position == Vector3.ZERO)
	if out != "" and DisplayServer.get_name() != "headless":
		f.set_process(false)
		G.ui.hud.hide()
		p.rotation.y = -0.2
		p.moving = 0.0
		p.animate(0.01)
		var mount: Node3D = p.steed
		mount.position = p.position + Vector3(-1.50, 0, -0.29)
		mount.position.y = f.ground(mount.position.x, mount.position.z)
		mount.rotation.y = 0.85
		Models.pose_horse(mount, 0.0, 0.0)
		var focus := p.position + Vector3(-0.77, 1.19, 0)
		p.cam.position = focus + Vector3(1.2, 0.73, -4.25)
		p.cam.look_at(focus)
		await shot("rowan-and-steed")
		focus = cavalry.position + Vector3.UP * 1.36
		p.cam.position = focus + Vector3(-4.1, 0.9, -3.7)
		p.cam.look_at(focus)
		await shot("armoured-cavalry")
	print("character art ok: seed %d, gear swaps, troops, both settlements, saddle and gait" % w.s.seed)

## Stage 3 in the world: a hamlet, a bridge the river took, the trail round it, the ford, and a marvel.
func countryside() -> void:
	G.new_game(int(case) if case.is_valid_int() else 4242, 0, 1, "ranger", "Test")
	var f := G.field
	var w := G.world
	w.s.hour = 34.0 # morning
	for n in w.s.nations: n.think = INF
	for a in w.s.armies: w._idle(a, 9000.0)
	var h: Dictionary = w.s.hamlets.filter(func(x): return x.kind != "camp")[0]
	h.trouble = "fever"
	f.place_player(h.pos + Vector2(0, 32))
	await wait(1.5)
	f.player.yaw = 0.0
	await shot("hamlet")
	assert(f.wayside.hamlets.has(h.id) and h.met and not f.wayside.hamlets[h.id].people.is_empty())
	f.place_player(h.pos + Vector2(0, 6))
	await wait(0.5)
	assert(f.interact_spot().get("label", "").begins_with("Speak with"))
	G.hero.h.herbs = 6
	G.ui.open_hamlet(h)
	await wait(0.2)
	await shot("hamlet-panel")
	G.ui.close()
	G.help_hamlet(h)
	Hamlets.like(w, h, 50.0)
	G.hero.refresh(w)
	assert(h.trouble == "" and Hamlets.home(h))
	for k in Hamlets.KINDS: # every kind keeps its word
		if k == "hermit": continue
		h.kind = k
		for s in ["path", "flaw", "cache"]:
			h.secret = s
			h.told = false
			G.hear_hamlet(h)
		h.used = -99.0
		G.use_hamlet(h)
	h.trouble = "wolves"
	w.s.hour = 48.0
	G.help_hamlet(h)
	for a in f.actors.filter(func(x): return x.hunt == h.id): f.hit(f.player, a, 99999.0, "blade")
	assert(h.trouble == "")
	w.s.hour = 58.0
	var b := {}
	for x in w.land.bridges: if w.s.setts[x.edge.x].owner == G.nation() and Country.river_of(w, x.pos) >= 0 and b.is_empty(): b = x
	f.place_player(b.pos - b.dir * (b.half + 8.0))
	await wait(0.6)
	assert(f.ground(b.pos.x - f.origin.x, b.pos.y - f.origin.y) > f.land.river_at(b.pos).level)
	var river := Country.river_of(w, b.pos)
	Country.cut(w, b, "flood")
	w.s.water[river] = 0.9
	Country.tick(w)
	var q := Country.way(w, b.edge)
	q.worn = 0.8
	await wait(1.0)
	f.player.yaw = atan2(-b.dir.x, -b.dir.y)
	await shot("bridge-gone")
	assert(f.interact_spot().get("label", "").begins_with("Work on the bridge"), f.interact_spot().get("label", "nothing"))
	assert(f.in_water(f.at(b.pos)))
	f.place_player(b.pos) # in the flood, it carries you off
	var was: Vector2 = f.flat(f.player.position)
	await wait(1.5)
	print("the river carried you %.1f m in 1.5 s" % f.flat(f.player.position).distance_to(was))
	assert(f.flat(f.player.position).distance_to(was) > 2.0)
	w.s.water[river] = 0.2
	f.place_player(b.pos - b.dir * (b.half + 8.0))
	for i in 9: if b.gone: G.mend_bridge(b)
	await wait(0.6)
	assert(not b.gone and f.wayside.bridges[w.land.bridges.find(b)].visible)
	G.break_bridge(b)
	q.worn = 0.8
	var along := Country.bend(w.s.setts[b.edge.x].pos, q.ford, w.s.setts[b.edge.y].pos, 0.3)
	f.place_player(along)
	await wait(1.2)
	print("trail rank underfoot: ", f.wayside.on_trail(along))
	assert(f.wayside.on_trail(along) == 3)
	var on: Vector2 = Country.bend(w.s.setts[b.edge.x].pos, q.ford, w.s.setts[b.edge.y].pos, 0.33) - along
	f.player.yaw = atan2(-on.x, -on.y)
	await wait(0.2)
	await shot("trail")
	var m: Dictionary = w.s.pois.filter(func(x): return x.kind == "marvel")[0]
	f.place_player(m.pos + Vector2(0, 90))
	f.player.yaw = 0.0
	await wait(1.5)
	await shot("marvel")
	f._pray(m)
	G.ui.open_map() if G.ui.has_method("open_map") else await key(KEY_M)
	await wait(0.4)
	await shot("country-map")
	G.ui.close()
	for x in w.s.pois: if x.kind != "marvel" and x.kind != "shrine": Country.cleared(w, x, G.nation())
	Country.watch(w)
	w.s.hour = Country.YEAR * 24.0 * 0.85 + 12.0 # deep winter: the river bears
	assert(Country.frozen(w) and not f.in_water(f.at(b.pos)))
	print("countryside ok")

## Stage 4 as played: talk, look for the carter, bring them home; help, steal, be stopped, stand trial, sit in a cell.
func townlife() -> void:
	G.new_game(int(case) if case.is_valid_int() else 4242, 0, 1, "nightblade", "Test")
	var f := G.field
	var w := G.world
	w.s.hour = 34.0
	for n in w.s.nations: n.think = INF
	for a in w.s.armies: w._idle(a, 9000.0)
	var t: Dictionary = w.s.setts.filter(func(x): return x.owner == G.nation() and x.type == 1)[0]
	f.place_player(t.pos + Vector2(6, 6))
	await wait(2.0)
	var named: Array = []
	for i in 12:
		named = f.actors.filter(func(a): return a.pid >= 0)
		if named.size() >= 3: break
		await wait(1.0)
	print("%d named people about in %s" % [named.size(), t.name])
	assert(named.size() >= 3)
	f.player.position = named[0].position + Vector3(0.8, 0, 0)
	await wait(0.1)
	print(f.interact_spot().get("label", "nothing"))
	G.ui.open_town(t.id, "tavern")
	await wait(0.2)
	await shot("tavern-people")
	G.ui.close()
	# the carter, start to finish, in each of the three ways it can go
	var q := Folk.town(w, t.id)
	for truth in ["hurt", "taken", "dead"]:
		var p: Dictionary = q.people.filter(func(x): return x.trade == "carter" and x.state == "here")[0]
		p.state = "away"
		Folk.lost(w, {"driver": p.id, "pos": t.pos + Vector2(500, 90), "food": 30.0}, (G.nation() + 1) % 3, "riders")
		p.truth = truth
		if truth == "taken": p.at = w.nearest_sett(t.pos, func(x): return x.owner != G.nation()).id
		p.since -= 60.0
		Folk.dawn(w)
		var kin := Folk.family(w, p)
		if kin.is_empty(): kin = [q.people.filter(func(x): return x.state == "here" and x.id != p.id)[0]]
		kin[0].want = {"kind": "find", "who": p.id, "h": w.s.hour}
		G.ui.open_person(kin[0])
		await wait(0.1)
		if truth == "hurt": await shot("person")
		G.ui.close()
		G.take_search(kin[0], p)
		assert(G.search_spot(G.hero.h.contracts.back()).get("rough", false))
		var h: Dictionary = w.s.hamlets[p.hamlet]
		f.place_player(h.pos + Vector2(0, 5))
		await wait(0.6)
		assert(G.hamlet_deeds(h).any(func(d): return d.text.begins_with("\"Did anything")))
		G.hear_witness(h)
		var where := G.search_spot(G.hero.h.contracts.back())
		print("%s: now look at %s" % [truth, where.name])
		G.hero.h.gold = 500
		match truth:
			"hurt": G.free_person(p, "cart")
			"taken":
				assert(Folk.visitors(w, p.at).has(p))
				G.free_person(p, "gold")
			"dead":
				f.place_player(p.pos)
				await wait(0.5)
				assert(f.wayside.spots().any(func(s): return s.label.begins_with("Bury")))
				G.bury_carter(p)
				G.tell_family(kin[0], p)
		assert(p.state == ("dead" if truth == "dead" else "here") and not G.hero.h.contracts.any(func(c): return c.type == "find"))
		p["back"] = 0.0
	# every want can be met
	for k in ["debt", "grain", "fever", "son", "feud", "letter", "thief"]:
		var p: Dictionary = q.people.filter(func(x): return x.state == "here" and x.age > 20 and x.sid == t.id)[1]
		p.want = {"kind": k, "h": w.s.hour, "sid": w.links[t.id][0], "who": q.people.filter(func(x): return x.state == "here" and x.id != p.id)[2].id}
		G.hero.h.gold = 500
		G.hero.h.herbs = 9
		G.hero.h["grain"] = 40
		G.hero.h.influence = 50
		if k == "thief": q.people.filter(func(x): return x.state == "here")[0].saw.push_front({"h": 0.0, "text": "I saw them.", "who": p.want.who, "heard": true})
		assert(Folk.plea(w, p) != "")
		G.ui.open_person(p)
		G.ui.close()
		match k:
			"feud": G.settle_feud(p, Folk.person(w, p.rival), true)
			"letter": G.take_letter(p)
			"thief": G.name_thief(p, Folk.person(w, p.want.who), false)
			_: G.help_person(p)
		assert(p.want.is_empty() and Folk.greeting(w, p) != "")
	for d in G.town_jobs(t): d.do.call()
	G.ui.close()
	G.do_job(t, "round")
	G.do_job(t, "queue")
	t.refugees = 30.0
	G.do_job(t, "refugees")
	Siege.fort(w, t).walls[0] = 0.5
	G.do_job(t, "mortar")
	G.ui.close()
	# crime
	f.place_player(t.pos + Vector2(4, 4))
	w.s.hour = 24.0 * 40 + 12.0
	await wait(1.5)
	var civ: Array = f.actors.filter(func(a): return a.pid >= 0)
	if not civ.is_empty(): f.player.position = civ[0].position + Vector3(1, 0, 0)
	for i in 12: G.crime(t.id, "burglary", 60.0, f.player.position)
	var open_ := Law.wanted(w, t.id)
	print("12 burglaries at noon in the square: %d seen; grade %d, fine %d" % [w.s.cases.filter(func(c): return c.state == "open").size(), Law.grade(w.s.cases), Law.fine(w.s.cases)])
	w.s.hour += 3.0
	open_ = Law.wanted(w, t.id)
	assert(not open_.is_empty())
	var far_: Dictionary = w.s.setts.filter(func(x): return x.owner == G.nation()).reduce(func(a, b): return a if a.pos.distance_to(t.pos) > b.pos.distance_to(t.pos) else b)
	print("heard of in %s: %d, in far %s: %d" % [t.name, open_.size(), far_.name, Law.wanted(w, far_.id).size()])
	assert(Law.wanted(w, far_.id).size() < open_.size())
	G.ui.open_law(t, open_)
	await wait(0.1)
	await shot("law")
	G.ui.close()
	print("odds at trial %.2f" % G.trial_odds(t, open_))
	G.jail(t, open_, 3.0)
	await wait(0.1)
	await shot("cell")
	assert(G.ui.panel.visible)
	G.ui.close()
	G.leave_cell("serve")
	assert(Law.wanted(w, t.id).is_empty() and not G.hero.h.has("cell"))
	for how in ["labour", "pay", "run", "trial"]:
		G.hero.h.gold = 5000
		var c := Law.commit(w, t.id, "theft", 20.0, 0, true, 0)
		G.law_answer(t, [c], how)
		if G.hero.h.has("cell"):
			G.ui.close()
			G.leave_cell("serve")
	G.sack(t, "hold")
	G.sack(t, "sack")
	print(G.standing_words())
	G.ui.open_journal()
	await wait(0.2)
	await shot("journal")
	G.ui.close()
	print("townlife ok")

## Take a town, hold it three nights, sign it away, and come back when they break it. Then a table, a duel, a crown and a congress.
func custody() -> void:
	G.new_game(int(case) if case.is_valid_int() else 4242, 0, 1, "knight", "Test")
	var f := G.field
	var w := G.world
	w.s.hour = 34.0
	for n in w.s.nations: n.think = INF
	for a in w.s.armies: w._idle(a, 9000.0)
	var t: Dictionary = w.s.setts.filter(func(x): return x.owner != G.nation() and x.type == 1)[0]
	var from: int = t.owner
	w.set_owner(t.id, G.nation())
	f.place_player(t.pos + Vector2(8, 8))
	await wait(1.0)
	G.take_keys(t, from)
	await wait(0.2)
	assert(G.ui.panel.visible)
	await shot("night-1")
	G.ui.close()
	G.keys("watch", true)
	for night in [2, 3]:
		G.pass_time(16.0 if night == 2 else 24.0)
		if not G.ui.panel.visible: G.custody_night()
		await wait(0.2)
		assert(G.ui.panel.visible)
		await shot("night-%d" % night)
		Custody.current(w).night = 2
		G.ui.close()
	G.hand_over("sponsor", ["levy", "amnesty"])
	Custody.breach(w, w.s.clauses[0])
	G.ui.open_town(t.id, "hall")
	await wait(0.2)
	await shot("broken-clause")
	G.ui.close()
	for i in 12: if w.s.clauses[0].state == "broken": G.enforce(w.s.clauses[0], Custody.remedies(w, w.s.clauses[0], G.hero.h, 20)[0])
	assert(w.s.clauses[0].state == "kept")
	var city: Dictionary = w.s.setts.filter(func(x): return x.owner == G.nation() and x.type == 2)[0]
	f.place_player(city.pos + Vector2(8, 8))
	await wait(1.0)
	G.hero.h.influence = 200
	G.ui.open_town(city.id, "hall")
	await wait(0.2)
	await shot("council")
	G.ui.close()
	G.ui.open_table((G.nation() + 1) % 3)
	await wait(0.2)
	await shot("table")
	G.ui.close()
	G.peace_talk((G.nation() + 1) % 3, ["tired", "word"])
	# another Freehand, over a drink and then outside
	var q: Dictionary = w.s.rivals[0]
	q.at = city.id
	q.pos = city.pos
	q.until = 0.0
	q.state = "free"
	G.ui.open_town(city.id, "tavern")
	await wait(0.2)
	await shot("freehand")
	G.ui.close()
	G.duel(q)
	await wait(0.4)
	var foe: Actor = f.actors.filter(func(a): return a.rival == q.id)[0]
	f.hit(f.player, foe, 99999.0, "blade", {"true": true})
	await wait(0.5)
	assert(G.ui.panel.visible)
	G.ui.close()
	G.duel_end(q, true)
	assert(q.state == "away")
	# keep one for yourself
	var mine: Dictionary = w.s.setts.filter(func(x): return x.owner == from and x.type == 1)[0]
	w.set_owner(mine.id, G.nation())
	Custody.open(w, mine, G.nation(), from)
	var old := G.nation()
	G.keep_crown()
	await wait(0.3)
	assert(G.nation() != old and mine.owner == G.nation() and w.nation(G.nation()).has("own"))
	print("own realm: %s, warrant %.0f, at war with %d" % [w.nation(G.nation()).name, w.s.warrant, Realms.living(w).filter(func(n): return w.at_war(n.id, G.nation())).size()])
	G.ui.open_map()
	await wait(0.4)
	await shot("own-map")
	G.ui.close()
	for x in w.s.setts: if x.owner == from and x.type > 0: w.set_owner(x.id, G.nation())
	w.s["congress"] = {"h": w.s.hour, "sid": city.id}
	G.ui.open_congress()
	await wait(0.2)
	await shot("congress")
	G.ui.close()
	w.s.congress["tries"] = -50
	for i in 40: if not w.s.has("peace"): G.congress_push(Congress.possible(w, G.hero.h).filter(func(o): return o.kind == "crown")[0], ["grain", "return"])
	assert(w.s.has("peace"))
	await wait(0.3)
	G.ui.show_end()
	await wait(0.2)
	await shot("peace")
	print("custody ok")

## The deeper hero, by hand: every page, every verb and shape in a real crowd, a fall, and a pupil on the other side of a battlefield.
func deeper() -> void:
	G.new_game(int(case) if case.is_valid_int() else 4242, 0, 1, "knight", "Test")
	var f := G.field
	var w := G.world
	var h: Dictionary = G.hero.h
	w.s.hour = 34.0
	for n in w.s.nations: n.think = INF
	for a in w.s.armies: w._idle(a, 9000.0)
	h.gold = 5000
	h.herbs = 30
	var t: Dictionary = w.s.setts.filter(func(x): return x.owner == G.nation() and x.type == 1)[0]
	f.place_player(t.pos + Vector2(6, 6))
	await wait(1.0)
	G.discover("wall", t.pos, t.name)
	for k in ["bridge", "forge", "marvel", "table", "burgle"]: for i in 6: G.did(k, str(i))
	for i in 3: h.get_or_add("scars", []).append({"kind": Crafts.SCARS.keys()[i], "h": 0.0})
	Crafts.show(h, "warsong")
	h["words"] = Sentences.SHAPES.keys() + Sentences.BINDS.keys()
	for k in Brotherhoods.LIST: G.join_order(k)
	for i in 5: G.did("bury", str(i))
	G.ui.open_crafts()
	await wait(0.2)
	await shot("crafts")
	G.ui.open_words()
	await wait(0.2)
	await shot("words")
	var p: Dictionary = Folk.town(w, t.id).people.filter(func(x): return x.age > 15 and x.state == "here")[0]
	p.regard = 50.0
	G.ui.open_person(p)
	await wait(0.2)
	await shot("teach")
	G.ui.close()
	G.teach(p, h.lessons[0])
	G.ui.open_school()
	await wait(0.2)
	await shot("lessons")
	G.ui.open_orders()
	await wait(0.2)
	await shot("orders")
	G.ui.close()
	var house: Dictionary = w.s.setts[Brotherhoods.houses(w, "threads")[0]]
	G.ui.open_town(house.id, "tavern")
	await wait(0.2)
	G.ui.close()
	G.ui.open_town(t.id, "hall")
	await wait(0.2)
	await shot("hall-forge")
	G.ui.close()
	G.forge(t)
	G.temper(G.hero.weapon())
	G.brew("health")
	G.physic(t)
	G.treat_scar(0, true)
	# every verb in every shape, in front of real people
	f.place_player(t.pos + Vector2(World.radius(t) + 90.0, 40.0))
	await wait(1.0)
	for k in DB.SKILLS: h.skills[k].lvl = 30
	h.gear.weapon["word"] = "burn"
	var done := 0
	for verb in Sentences.VERBS:
		h.gear.weapon.word = verb
		for shape in Sentences.SHAPES:
			G.hero.refresh(w)
			G.hero.hp = 9000.0
			G.hero.mp = 900.0
			for a in f.actors.duplicate(): if a.side == Actor.MONSTER: f.remove(a)
			var foes := []
			for i in 5: foes.append(f.spawn("bandit", Actor.MONSTER, f.at(f.flat(f.player.position) + Vector2(-sin(f.player.yaw), -cos(f.player.yaw)) * 5.0 + Vector2(i - 2, 0) * 1.4)))
			f.sentences.speak({"verb": verb, "shape": shape, "bind": "now", "price": "mana"})
			await wait(0.15)
			done += 1
			if verb == "burn" and shape == "breath": await shot("breath")
	print("%d sentences spoken" % done)
	h.gear.weapon.word = "burn"
	for b in ["struck", "still", "spoken", "dawn"]:
		for pr in ["health", "sound", "warmth"]:
			f.sentences.mute = 0.0
			f.sentences.held = {}
			f.sentences.speak({"verb": "burn", "shape": "ring", "bind": b, "price": pr})
			await wait(0.1)
	f.sentences.mute = 0.0
	f.sentences.held = {}
	f.sentences.speak({"verb": "burn", "shape": "storm", "bind": "now", "price": "memory"})
	await wait(0.2)
	assert(G.ui.panel.visible)
	await shot("price")
	G.ui.close()
	h["sentences"] = [{"verb": "burn", "shape": "storm", "bind": "now", "price": "mana"}]
	await wait(0.3)
	await shot("sentence-hud")
	# ice across a river
	var river: Dictionary = w.land.bridges[0]
	var side: Vector2 = river.pos + Vector2.from_angle(1.0) * 1.0
	h.gear.weapon.word = "chill"
	f.place_player(river.pos + Vector2(river.get("dir", Vector2.RIGHT)).orthogonal() * 30.0)
	await wait(0.8)
	# falling
	for a in f.actors.duplicate(): if a.side == Actor.MONSTER: f.remove(a)
	for i in 4:
		f.player.dead = true
		h["taken_by"] = 1
		f._respawn()
		await wait(0.2)
		if h.has("cell"):
			G.ui.close()
			G.leave_cell("serve")
	print("scars %s, cell %s" % [h.scars.map(func(s): return s.kind), h.has("cell")])
	# the pupil, on the other side
	var q: Dictionary = School.pupils(w)[0]
	var foe: Dictionary = w.s.armies.filter(func(a): return w.at_war(a.nation, G.nation()) and not a.get("patrol", false))[0]
	var c := Captains.make(w, foe.nation, 3)
	c.name = q.name
	c["pupil"] = q.id
	Captains.give(w, foe, c)
	q.state = "host"
	q.army = foe.id
	var ours: Dictionary = w.s.armies.filter(func(a): return a.nation == G.nation() and not a.get("patrol", false))[0]
	ours.pos = foe.pos + Vector2(30, 0)
	print("pupil leads: ", School.of_host(w, foe).name)
	print("deeper ok")

# ---------------------------------------------------------------- stage 7: destinies and bosses
func _boss_foe(kind: String) -> Actor:
	var f := G.field
	var troop: String = {"toll": "troll", "captain": "t_great", "orsane": "skeleton", "magister": "t_shadow", "double": "t_blade", "tide": "t_storm"}[kind]
	var k: float = {"toll": 0.9, "captain": 1.3, "orsane": 2.1, "magister": 1.25, "double": 1.15, "tide": 1.4}[kind]
	var a: Actor = f.spawn(troop, Actor.MONSTER, f.player.position + Vector3(0, 0, -10), f.foe_power() * k)
	if kind == "captain": a.make_boss()
	Boss.raise(a, kind)
	return a

## A fighter with ordinary reactions against one boss. boss-KIND.CLASS.LEVEL.DIFF.SEED
func boss() -> void:
	var c := case.split(".")
	seed(int(c[4]) * 97 + 5)
	G.new_game(31, 0, int(c[3]), c[1], "Tester")
	var spot := _empty_ground()
	prepare(c[1], int(c[2]), 0)
	for n in G.world.s.nations: n.think = INF
	G.field.place_player(spot)
	await wait(0.3)
	var p: Player = G.field.player
	p.set_mounted(false)
	var a := _boss_foe(c[0])
	var b: Boss = a.brain
	var secs := 0.0
	var n := 0
	var seen := {}
	var sure := true
	while secs < 380.0 and not a.dead and not p.dead:
		bot(n)
		n += 1
		if not b.doing.is_empty() and seen != b.doing: # they see it, and mostly get out of the way
			seen = b.doing
			sure = randf() < 0.72
		if not b.doing.is_empty() and sure and b.doing.t < 0.34:
			var m: Dictionary = Boss.MOVES[b.doing.k]
			var rel: Vector3 = p.position - a.position
			var side := rel.normalized().cross(Vector3.UP) * (1.0 if n % 2 else -1.0)
			var away: Vector3 = side if m.shape in ["line", "cone"] else rel.normalized()
			p.yaw = atan2(-away.x, -away.z)
			p.script_input = {"forward": true}
			p.on_action("dodge")
		await wait(0.1)
		secs += 0.1
	print("BOSS %s %s %s secs %d phase %d/%d hp %d%% boss %d%% landed %d/%d" % [c[0], c[1], "WON" if a.dead else "lost" if p.dead else "timeout", secs, b.phase + 1, b.phases, 100.0 * G.hero.hp / G.hero.st("max_hp"), 100.0 * maxf(a.hp, 0.0) / a.max_hp, b.stats.landed, b.stats.moves])

func fate() -> void:
	G.new_game(int(case) if case.is_valid_int() else 4242, 0, 1, "knight", "Test")
	var f := G.field
	var w := G.world
	var h: Dictionary = G.hero.h
	var p: Player = f.player
	for n in w.s.nations: n.think = INF
	h.gold = 2000
	h.herbs = 20
	w.s.fates = []
	for id in ["magister", "double", "oath", "fever"]: w.s.fates.append({"id": id, "stage": "buried", "h": 0.0, "omens": 0.0, "clues": [], "rival": 0, "ending": "", "acts": 0})
	h.retinue.append({"type": G.COMPANY[0], "name": "Pal Marsh", "hp": 1.0})
	G.pass_time(30.0)
	var m := Fate.by_id(w, "magister")
	assert(m.stage == "omens" and m.clues.size() == 12)
	var c: Dictionary = m.clues.filter(func(x): return x.has("pid"))[0]
	var who := Folk.person(w, c.pid)
	var t: Dictionary = w.s.setts[who.sid]
	f.place_player(t.pos + Vector2(6, 6))
	await wait(0.6)
	print("taverns: ", G.leads(t.id).map(func(q): return q.text))
	G.ui.open_person(who)
	await wait(0.2)
	await shot("thread")
	G.person_deeds(who)[0]["do"].call()
	assert(c.found and not G.person_deeds(who).any(func(d): return "on their mind" in d.text))
	for x in m.clues.slice(0, 9): Fate.find(w, m, x)
	assert(m.stage == "named")
	Fate._rise(w, m)
	for q in m.suspects: q.seen = true
	print("left: %d, facts %s" % [Fate.left(m).size(), Fate.facts(m)])
	G.ui.open_fate(m)
	await wait(0.2)
	await shot("board")
	var wrong: Dictionary = m.suspects.filter(func(q): return q != m.suspects[m.culprit])[0]
	Destinies.accuse(m, wrong)
	assert(wrong.accused and not m.known)
	Destinies.accuse(m, m.suspects[m.culprit])
	assert(m.known)
	G.ui.open_fate(m)
	await wait(0.2)
	await shot("faces")
	G.ui.close()
	f.place_player(_empty_ground())
	p.set_mounted(false)
	await wait(0.4)
	f.destinies.fight_magister(m) # too early: nothing hurts them
	var foe: Actor = f.destinies.foe
	var full := foe.hp
	f.hit(p, foe, 500.0, "blade", {})
	assert(foe.hp == full)
	p.calm = false
	await wait(4.0)
	await shot("magister")
	f.destinies._next_take = 0.0
	await wait(1.0)
	print("missing: ", f.destinies.missing)
	f.destinies.missing = [{"name": "your strongest art", "pos": f.flat(p.position)}]
	await wait(0.2)
	print(f.interact_spot().get("label", "nothing"))
	assert(f.destinies.spots().size() > 0)
	f.destinies._name(f.destinies.missing[0])
	f.destinies._leave_field()
	for s in m.steps: s.done = true
	f.destinies.fight_magister(m)
	foe = f.destinies.foe
	G.hero.hp = G.hero.st("max_hp")
	for i in 60: # one enormous blow after another still meets every phase
		if foe.dead: break
		f.hit(p, foe, foe.max_hp * 5.0, "blade", {"ability": true})
		if i == 0: assert(not foe.dead and foe.brain.phase == 1)
	assert(foe.dead and m.stage == "resolved" and m.ending == "beaten")
	G.ui.close()
	var d := Fate.by_id(w, "double")
	for x in d.clues.slice(0, 8): Fate.find(w, d, x)
	Fate._rise(w, d)
	Fate._double(w, d)
	print("they go next to ", w.s.setts[Fate.next_stop(w, d)].name)
	f.destinies.fight_double(d)
	await wait(2.5)
	await shot("double")
	foe = f.destinies.foe
	for i in 60: if not foe.dead: f.hit(p, foe, foe.max_hp, "blade", {})
	await wait(0.4)
	await shot("double-end")
	Destinies.new(f).double_end(d)[1]["do"].call()
	assert(d.ending == "freed")
	var o := Fate.by_id(w, "oath")
	G._oath()
	assert(o.who == "Pal Marsh")
	Fate._rise(w, o)
	Destinies.deeds(o)[0]["do"].call()
	assert(o.ending == "trusted" and h.retinue[0].sworn)
	var v := Fate.by_id(w, "fever")
	Fate._rise(w, v)
	var ill: Dictionary = w.s.setts.filter(func(x): return x.has("sick"))[0]
	f.place_player(ill.pos + Vector2(6, 6))
	await wait(0.4)
	var was: float = ill.sick
	Destinies.deeds(v)[0]["do"].call()
	print("fever %.2f to %.2f" % [was, ill.get("sick", 0.0)])
	# the bridge king
	var q := Destinies.bridge(w)
	var b: Dictionary = w.land.bridges[q.i]
	f.place_player(b.pos + b.dir * (b.half + 13.0))
	p.set_mounted(false)
	await wait(1.5)
	var tl: Actor = f.destinies.toll
	assert(tl != null and tl.calm)
	p.position = tl.position + Vector3(4, 0, 4)
	p.yaw = atan2(4.0, 4.0)
	await wait(0.6)
	print(f.interact_spot().get("label", "nothing"))
	await shot("toll")
	G.ui.open_deeds("Old Toll", f.destinies.toll_text, f.destinies.toll_deeds)
	await wait(0.2)
	await shot("toll-talk")
	for i in 3: f.destinies.toll_deeds()[0]["do"].call()
	for x in f.destinies.toll_deeds(): if "Hire him" in x.text: x["do"].call()
	assert(w.s.held_ways.size() == 1)
	var e: Vector2i = w.s.held_ways.keys()[0]
	assert(Country.held(w, e.x, e.y, 1) and not Country.held(w, e.x, e.y, 0))
	q.known = true
	G.hero.hp = G.hero.st("max_hp")
	f.destinies.fight_toll()
	p.script_input = {"none": true}
	var got := false
	for i in 80:
		if not tl.brain.doing.is_empty() and not got:
			got = true
			await wait(0.25)
			await shot("toll-tell")
		G.hero.hp = G.hero.st("max_hp")
		await wait(0.05)
	print("moves %s" % [tl.brain.stats])
	for i in 60: if not tl.dead: f.hit(p, tl, tl.max_hp, "blade", {})
	assert(tl.dead and w.s.toll.state == "dead")
	print("fate ok")

# ---------------------------------------------------------------- stage 8: the sea
func sea() -> void:
	G.new_game(int(case) if case.is_valid_int() else 4242, 0, 1, "knight", "Test")
	var w := G.world
	var h: Dictionary = G.hero.h
	h.gold = 3000
	h.influence = 100.0
	var list := Shore.harbours(w).filter(func(q): return w.s.setts[q.sid].owner == 0 and w.s.setts[q.sid].battle < 0)
	if list.is_empty(): list = Shore.harbours(w)
	var t: Dictionary = w.s.setts[list[0].sid]
	G.field.place_player(t.pos + Vector2(0, 7))
	await wait(0.4)
	G.ui.open_town(t.id, "tavern")
	await wait(0.3)
	await shot("quay")
	var to: Dictionary = w.s.setts[Shore.harbours(w).filter(func(q): return q.sid != t.id)[0].sid]
	var before: float = w.s.hour
	G.sail(t, to)
	await wait(0.4)
	print("sailed %s to %s in %.0f h" % [t.name, to.name, w.s.hour - before])
	Crafts.rec(h, "seamanship").rank = 5
	h.retinue.append(Company.sign_on(w, {"type": G.COMPANY[0], "name": "Pal", "hp": 1.0}, w.s.setts.size() - 1))
	h.retinue[0]["wish"] = Company._wish(w, h.retinue[0])
	h["lessons"] = [{"id": 1, "kind": "wall", "name": "A thing learnt at home", "theme": "blade", "source": w.s.setts.size() - 1, "far": false, "h": 0.0, "where": "", "dry": false}]
	h["old_pledge"] = {"nation": 1, "until": w.s.hour + 9999.0}
	G.buy_embers()
	G.accept(G.offers(to.id)[0])
	assert(h.contracts.size() == 1)
	var boon: float = G.hero.stats.get("max_hp", 0.0)
	var workshop: Dictionary = w.s.setts.filter(func(x): return x.owner == 0 and int(x.site) == 1 and x.battle < 0)[0]
	G.send_crate(workshop)
	t0_ = Time.get_ticks_msec()
	G.cross_sea(to)
	print("crossed in %d ms" % (Time.get_ticks_msec() - t0_))
	await wait(1.5)
	assert(Shore.here(G.world) and G.world.far_world == w and h.contracts.is_empty() and G.hero.h.retinue.size() == 1)
	assert(School.hearth(G.world, h.lessons[0]) == w.s.setts.back().name and not h.has("old_pledge") and Shore.sett(G.world, h.retinue[0].home, h.retinue[0].far).name == w.s.setts.back().name)
	print("%s; max hp %.0f at home, %.0f here" % [G.nation_name(), boon, G.hero.stats.max_hp])
	await shot("kethra")
	G.ui.open_map()
	await wait(0.4)
	await shot("kethra-map")
	var q: Dictionary = Shore.harbours(G.world)[0]
	var at_: Dictionary = G.world.s.setts[q.sid]
	G.ui.open_town(at_.id, "tavern")
	await wait(0.3)
	await shot("kethra-quay")
	G.ui.close()
	G.learn_art(Shore.crew(G.world, at_.id))
	G.ui.open_journal()
	await wait(0.3)
	await shot("crates")
	G.ui.close()
	assert(G.save_game(true))
	assert(G.load_game() and Shore.here(G.world) and not Shore.here(G.world.far_world))
	await wait(0.5)
	G.cross_sea(G.world.s.setts[Shore.harbours(G.world)[0].sid])
	await wait(1.0)
	assert(not Shore.here(G.world) and G.world.s.seed == w.s.seed and G.hero.h.contracts.size() == 1)
	var mine: Dictionary = G.world.s.setts.filter(func(x): return x.owner == 0)[0]
	G.teach_art(mine, G.hero.h.arts[0])
	assert(mine.art == G.hero.h.arts[0])
	await shot("home-again")
	print("sea ok")
var t0_ := 0

# ---------------------------------------------------------------- stage 9: the Second Age
func age() -> void:
	G.new_game(int(case) if case.is_valid_int() else 77, 0, 1, "knight", "Wren Halloway")
	var w := G.world
	var t: Dictionary = w.s.setts.filter(func(x): return x.owner == 0 and x.type == 1)[0]
	for p in Folk.town(w, t.id).people.slice(0, 3): Folk.remember(w, p, "You stood in the gate and would not move.", 60.0)
	G.hero.h.retinue.append({"type": "archer", "name": "Pell Marrow", "hp": 1.0})
	Congress.settle(w, {"kind": "balance"}, [])
	await wait(0.6)
	G.ui.show_end()
	await wait(0.3)
	await shot("end")
	G.ui.open_age()
	await wait(0.3)
	await shot("choose")
	G.ui.close()
	G.begin_age(w, G.hero.h, 0, 1, "ranger", "Ansel")
	await wait(1.5)
	assert(Age.second(G.world) and G.hero.h.name == "Ansel")
	var sid: int = G.world.s.statue.sid
	G.ui.open_town(sid, "tavern")
	await wait(0.3)
	await shot("statue")
	G.ui.close()
	var kin := Age.grandchild(G.world, sid)
	assert(not kin.is_empty())
	G.hire_kin(kin)
	assert(G.hero.h.retinue.size() == 1 and Age.grandchild(G.world, sid).is_empty())
	G.set_statue_right()
	G.ui.open_journal()
	await wait(0.3)
	await shot("annals")
	G.ui.open_person(Folk.town(G.world, sid).people.filter(func(p): return not Folk.house(G.world, p).get("grew", []).is_empty())[0])
	await wait(0.3)
	await shot("person")
	G.ui.close()
	var q: Dictionary = G.world.s.pois.filter(func(p): return p.has("tomb"))[0]
	var bag: int = G.hero.h.bag.size()
	G.field.clear_poi(q)
	assert(G.hero.h.bag.size() == bag + 2 and not q.has("tomb"))
	assert(G.save_game(true) and G.load_game() and Age.second(G.world))
	print("age ok")

# ---------------------------------------------------------------- stage 10: the opening
func opening() -> void: # the fair, the first battle and the morning after, played
	G.new_game(int(case) if case.is_valid_int() else 77, 0, 1, "knight", "Wren", false, 0, "fair")
	var w := G.world
	var q: Dictionary = w.s.fair
	var f: Node3D = G.field
	var fg: Fairground = f.fairground
	for i in 40:
		if fg.node == null: await wait(0.2)
	assert(fg.node != null and fg.folk.size() > 6)
	var go := func(p: Vector2) -> void: f.place_player(p)
	go.call(fg.here(34, -3))
	f.player.yaw = atan2(fg.out.x, fg.out.y)
	await wait(0.8)
	await shot("fair")
	var use := func(label: String) -> bool:
		for s in G.field.fairground.spots() + G.field.fairground.gate_spots(): if s.label.begins_with(label):
			s.do.call()
			return true
		print("nobody offers: ", label)
		return false
	go.call(fg.here(7, 3))
	await wait(0.5)
	await shot("wagon")
	for i in 3: if Fair.wagon(w) < 1.0: use.call("Lift")
	assert(Fair.wagon(w) >= 1.0)
	use.call("Pick up")
	await wait(0.3)
	await shot("purse")
	G.ui.close()
	fg.purse(false)
	use.call("Kneel")
	use.call("Give")
	use.call("Take the bridle")
	var own: Variant = G.hero.h.gear.get("weapon")
	use.call("Try")
	use.call("Try")
	assert(G.hero.h.gear.weapon != own)
	go.call(fg.here(15, 8.4))
	await wait(0.4)
	for i in 50: if fg.straws.size() < 2 or not is_instance_valid(fg.straws[1]): await wait(0.1) # the ground is laid out again after a jump
	aim(fg.straws[1].chest())
	await press("attack", true)
	await wait(1.2)
	await press("attack", false)
	print("took to ", fg.taste, " suggests ", G.origin_hint())
	use.call("Look at the banner")
	G.ui.open_fair()
	await wait(0.3)
	await shot("form")
	G.ui.close()
	G.choose_origin("warpriest")
	assert(G.hero.h.bg == "warpriest" and not G.hero.h.has("lent"))
	assert(G.save_game(true) and G.load_game() and G.world.s.fair.stage == "fair" and "wagon" in G.world.s.fair.acts)
	w = G.world
	q = w.s.fair
	f = G.field
	fg = f.fairground
	await wait(0.8)
	G.pass_time(q.bell - w.s.hour + 0.05)
	while q.stage == "fair": w.advance(0.2)
	f.place_player(fg.gate - fg.out * 3.0)
	for i in 40:
		if f.live == null: await wait(0.2)
	print("bell: %s, live %s, %d outside, stage %s, battles %s, dead %s, at %s" % [q.cause, f.live != null, q.outside.size(), q.stage, w.s.battles.map(func(b): return [b.sid, b.start, b.live, b.pos.distance_to(f.flat(f.player.position))]), f.player.dead, w.s.hour])
	assert(f.live != null)
	await shot("bell")
	var was: int = q.outside.size()
	if was > 0: assert(use.call("Get people"))
	assert(q.outside.size() < was or was == 0)
	G.hero.h.invulnerable = true
	for i in 12:
		await wait(1.0)
		G.hero.hp = G.hero.st("max_hp")
		if f.live == null: break
	await shot("battle")
	print("shown so far: ", fg.taught.keys())
	if f.live: # let the rest of it be decided
		f.place_player(G._beyond(w.s.setts[q.sid]))
		for i in 200:
			if q.stage != "battle": break
			w.advance(0.5)
			await wait(0.02)
	for i in 30:
		if q.stage in ["after", "night"]: break
		await wait(0.2)
	assert(q.stage in ["after", "night"], q.stage)
	w.advance(fposmod(21.0 - fmod(w.s.hour, 24.0), 24.0) if q.stage == "after" else 0.0)
	for i in 30:
		if q.stage == "night": break
		await wait(0.2)
	assert(q.stage == "night", "There was no first night") # what is said at that fire is for the play called first_camp
	f.talk.stop("cut")
	f.first_camp.clear()
	q.stage = "after"
	G.fair_morning()
	await wait(0.3)
	await shot("morning")
	print(Fair.account(w))
	G.ui.close()
	G.first_pledge(Fair.offers(w)[1])
	assert(G.nation() == Fair.offers(w)[1] and q.stage == "done")
	await wait(1.0)
	await shot("pledged")
	G.new_game(4242, 1, 1, "ranger", "Idle", false, 0, "fair") # and somebody who would rather not
	await wait(0.6)
	G.skip_fair()
	await wait(0.6)
	await shot("skipped")
	G.ui.close()
	G.first_pledge(Fair.offers(G.world)[0])
	assert(G.world.s.fair.acts.is_empty() and G.world.s.fair.stage == "done")
	print("opening ok")

# ---------------------------------------------------------------- the Far Sails, by hand
func _sails(days_: float) -> Dictionary: # a world where the fleet is on its way, with everything about it known
	G.new_game(4242, 0, 1, "knight", "Tester")
	var w := G.world
	var h: Dictionary = G.hero.h
	h.influence = 200.0
	h.gold = 2000
	w.s.fates = w.s.fates.filter(func(f): return f.id != "farsails")
	var q := {"id": "farsails", "stage": "named", "h": 0.0, "omens": 0.0, "clues": [], "rival": 0, "ending": "", "acts": 0}
	w.s.fates.push_front(q)
	Fate._sow(w, q)
	for c in q.clues: c.found = true
	Fate._rise(w, q)
	q.until = w.s.hour + days_ * 24.0
	return q
func _deed(q: Dictionary, words: String) -> String: # do it, or say why not
	for d in Destinies.deeds(q): if d.text.begins_with(words):
		if d.get("block", "") == "": d.do.call()
		return d.get("block", "")
	return "nobody offers it"
func tide() -> void:
	var q := _sails(20.0) # they are met on the sand
	var t: Dictionary = G.world.s.setts[q.landing]
	print("the fleet makes for %s, defended by %d" % [t.name, Fate.stand_at(G.world, t)])
	assert(_deed(q, "Ask the crowns") == "")
	assert(Realms.living(G.world).all(func(a): return not G.world.at_war(a.id, 0)))
	assert(_deed(q, "Send our nearest") == "")
	G.ui.open_fate(q)
	await wait(0.3)
	await shot("sails")
	G.ui.close()
	assert(_deed(q, "Offer them") == "" and q.stage == "resolved" and q.has("nation"))
	print("before they land: ", q.ending)
	q = _sails(0.1) # they land, and somebody sings
	G.world.advance(30.0)
	print("after landing: %s, %s" % [q.stage, q.ending])
	if q.stage == "crisis":
		assert("in" in _deed(q, "Sing the line")) # not from here
		G.field.place_player(G.world.s.setts[q.landing].pos + Vector2(0, 7))
		await wait(0.4)
		await shot("landed")
		assert(_deed(q, "Challenge") == "")
		await wait(1.0)
		assert(G.field.destinies.foe != null and G.field.destinies.foe.brain.kind == "tide")
		await shot("tidemother")
		G.field.destinies._leave_field()
		assert(_deed(q, "Sing the line") == "" and q.ending == "invited")
	q = _sails(20.0) # and somebody goes to ask them why
	G.world.s["fog_open"] = "a chart"
	G.cross_sea(G.world.s.setts[Shore.harbours(G.world)[0].sid])
	await wait(1.0)
	assert(Shore.here(G.world) and Fate.active(Fate.all(G.world)[0]))
	q = Fate.all(G.world)[0]
	G.field.place_player(G.world.s.setts[Shore.harbours(G.world)[0].sid].pos + Vector2(0, 7))
	var why := _deed(q, "Speak to the people")
	print("on the far shore: %s %s" % [why, q.ending])
	assert(why == "" and q.ending == "followed home")
	print("tide ok")

# ---------------------------------------------------------------- a fixed set of views, to compare one version of the scenery with the next
const VIEWS := {
	"plaza": ["town", 12.0, 30.0], "gate": ["gate", 18.4, 30.0], "village": ["high", 10.0, 30.0], "market-night": ["town", 22.5, 30.0],
	"meadow": [3, 11.0, 34.0], "wood": [4, 9.0, 30.0], "marsh": [2, 6.6, 5.0], "coast": [1, 17.6, 30.0], "moor": [5, 16.0, 40.0],
	"roadrain": ["road", 13.0, 34.0], "citytop": ["citytop", 10.0, 34.0], "mainkeep": ["keep", 9.0, 34.0], "nightstreet": ["street", 21.5, 30.0], "nighttop": ["towntop", 21.0, 30.0], "arms": [3, 11.0, 34.0], "wmoor": [5, 12.0, 88.0], "wmarsh": [2, 12.0, 88.0], "wroad": ["road", 11.0, 88.0], "wtown": ["towntop", 11.0, 88.0], "amoor": [5, 12.0, 62.0], "ktown": ["towntop", 10.0, 34.0], "towntop": ["towntop", 10.0, 34.0], "hightop": ["hightop", 10.0, 34.0], "roadeve": ["road", 17.8, 40.0], "crag": [6, 14.0, 30.0], "snow": [7, 12.0, 30.0], "bridge": ["bridge", 10.0, 30.0], "river-dusk": ["bridge", 18.6, 30.0],
	"spring": [3, 10.0, 6.0], "autumn": [3, 15.0, 60.0], "autumn-wood": [4, 16.0, 62.0], "winter": [3, 11.0, 88.0], "winter-town": ["town", 15.0, 88.0],
	"stars": [3, 0.0, 34.0], "lair": ["poi4", 11.0, 34.0], "shrine": ["poi5", 19.0, 34.0], "marvel1": ["marvel0", 9.0, 34.0], "marvel2": ["marvel1", 17.0, 34.0], "marvel3": ["marvel2", 11.0, 34.0], "marvel4": ["marvel3", 11.0, 34.0], "inn": ["inn", 20.0, 34.0], "shop": ["shop", 11.0, 34.0], "dungeon": ["dungeon", 11.0, 34.0], "cavern": ["dungeon", 11.0, 34.0], "cellar": ["dungeon", 11.0, 34.0], "kfields": ["kfields", 9.0, 34.0], "kwood": [4, 15.0, 34.0], "folk": ["folk", 11.0, 34.0], "zoo": [3, 11.0, 34.0], "bow": ["bow", 8.4, 34.0], "aurora": ["north", 23.0, 88.0], "flash": ["flash", 15.0, 34.0], "dawn": [3, 6.6, 34.0], "dusk": ["town", 17.6, 34.0], "eve": [0, 18.2, 34.0], "noon": [0, 12.0, 34.0], "faces": [3, 11.0, 34.0], "watch": ["post_watch", 10.0, 34.0], "guard": ["post_camp", 10.0, 34.0], "wagon": ["wagon", 10.0, 34.0], "siege1": ["siege0", 10.0, 34.0], "siege2": ["siege1", 10.0, 34.0], "siege3": ["siege2", 19.6, 34.0], "stake": ["stake", 9.0, 34.0], "day1": ["town", 9.0, 0.2], "day1wood": [4, 9.0, 0.2], "rain": ["town", 13.0, 30.0], "camp": ["camp", 15.0, 34.0], "camp-night": ["camp", 21.8, 34.0], "city": ["city", 10.0, 34.0], "citygate": ["citygate", 16.0, 34.0], "keep": ["keep", 11.0, 34.0], "street": ["street", 11.0, 34.0], "kstreet": ["kethra2", 10.0, 34.0], "poi1": ["poi0", 11.0, 34.0], "poi2": ["poi1", 15.0, 34.0], "poi3": ["poi2", 11.0, 34.0], "poi4": ["poi3", 11.0, 34.0], "dock": ["dock", 10.0, 34.0], "mark1": ["mark1", 10.0, 34.0], "mark2": ["mark2", 15.0, 34.0], "mark3": ["mark3", 16.5, 36.0], "mark4": ["mark4", 10.0, 32.0], "mark5": ["mark5", 9.0, 30.0], "mark6": ["mark6", 12.0, 60.0], "mark7": ["mark7", 10.0, 30.0], "mark8": ["mark8", 10.0, 30.0], "mark9": ["mark9", 11.0, 30.0], "post": ["post", 11.0, 30.0], "yard": ["yard", 10.0, 32.0], "mill": ["mill", 15.0, 40.0], "rich": ["yard", 19.6, 40.0], "road": ["road", 13.0, 34.0], "above": ["above", 13.0, 34.0], "farm": ["farm", 9.0, 34.0], "harbour": ["shore", 11.0, 34.0],
	"wood-dusk": [4, 19.0, 36.0], "hamlet": ["hamlet", 11.0, 34.0], "kethra": ["kethra", 11.0, 34.0], "autumn-town": ["high", 15.0, 64.0], "storm": ["storm", 13.0, 34.0],
}
func halls() -> void: # can the board over a hall be read as you walk up to it?
	G.new_game(77, 0, 1, "ranger", "Rowan")
	G.ui.hud.hide()
	var f: Node3D = G.field
	var eye := Camera3D.new()
	f.add_child(eye)
	G.world.s.hour = floorf(G.world.s.hour / 24.0) * 24.0 + 12.0
	var seen := {}
	for t in G.world.s.setts:
		var nm := "hall-%s-%d" % ["lowland" if RegionalArt.style_at(G.world.land, t.pos) == RegionalArt.Style.LOWLAND else "highland", t.type]
		if seen.has(nm): continue
		seen[nm] = true
		f.place_player(t.pos + Vector2(4, 4))
		await wait(1.6)
		var srv: Dictionary = f.towns[t.id].services.filter(func(q): return q.kind == "hall")[0]
		var face: Vector3 = srv.face
		f.player.hide()
		eye.global_position = srv.pos - face * 5.0 + face.cross(Vector3.UP) * 1.5 + Vector3.UP * (f.ground(srv.pos.x, srv.pos.z) - srv.pos.y + 2.3)
		eye.look_at(eye.global_position + face * 10.0 - face.cross(Vector3.UP) * 1.8 + Vector3.UP * 0.4)
		eye.make_current()
		await wait(0.3)
		await shot(nm)
	print("halls ok: ", seen.keys())

func vista() -> void: # vista-NAME.NAME.NAME[@SEED]
	var bits := case.split("@")
	G.new_game(int(bits[1]) if bits.size() > 1 else 77, 0, 1, "ranger", "Rowan")
	for n in G.world.s.nations: n.think = INF
	G.ui.hud.hide()
	var eye := Camera3D.new()
	eye.fov = 62
	eye.far = 2600
	for nm in (VIEWS.keys() if bits[0] in ["vista", "all"] else Array(bits[0].split("."))):
		var how: Array = VIEWS[nm]
		if str(how[0]) == "kethra":
			G.world.s["fog_open"] = "a chart"
			G.cross_sea(G.world.s.setts[Shore.harbours(G.world)[0].sid])
			await wait(0.5)
		if not is_instance_valid(eye):
			eye = Camera3D.new()
			eye.fov = 62
			eye.far = 2600
		var f := G.field
		var w := G.world
		if eye.get_parent() != f:
			if eye.get_parent(): eye.get_parent().remove_child(eye)
			f.add_child(eye)
		for a in w.s.armies: w._idle(a, 900.0)
		w.s["born"] = 0.0
		for d in 40: # the sky that was asked for, near that day of the year
			w.s.hour = (how[2] + (d if d < 20 else 20 - d) * 0.5) * 24.0 + how[1]
			if (d % 2 == 0) and w.logistics.weather() == (3 if nm in ["storm", "rain", "flash", "roadrain"] else 0) and Country.season(w) == int(how[2] / 24.0): break
		w.s.hour = floorf(w.s.hour / 24.0) * 24.0 + how[1]
		if str(how[0]) == "dungeon":
			var den: Dictionary = w.s.pois.filter(func(x): return x.kind == ("cave" if nm == "cavern" else "ruin" if nm == "cellar" else "barrow"))[0]
			f.place_player(den.pos + Vector2(0, 5))
			f.enter_dungeon(den)
			G.hero.hp = 99999.0
			await wait(1.0)
			f.player.cam.make_current()
			await shot("v-" + nm)
			for k in 2:
				var rm: Rect2i = f.dungeon.rooms_[-1 if k else 2]
				var to_: Vector3 = f.dungeon._c(rm.get_center().x, rm.get_center().y)
				f.player.position = f.dungeon._c(rm.position.x, rm.end.y - 1)
				f.player.yaw = atan2(-(to_.x - f.player.position.x), -(to_.z - f.player.position.z))
				await wait(0.5)
				await shot("v-%s%d" % [nm, k + 2])
			print(nm, " fps ", Engine.get_frames_per_second())
			f.leave_dungeon()
			continue
		if str(how[0]).begins_with("k") and not Shore.here(w): # these are over the sea
			w.s["fog_open"] = "a chart"
			G.cross_sea(w.s.setts[Shore.harbours(w)[0].sid])
			await wait(0.5)
			f = G.field
			w = G.world
			eye = Camera3D.new()
			eye.fov = 62
			eye.far = 2600
			f.add_child(eye)
		var spot := _view_spot(how[0])
		f.place_player(spot[0])
		await wait(2.6 if nm != "above" else 6.0)
		f.player.hide()
		f.player.steed.position.y -= 60.0
		w.s.hour = floorf(w.s.hour / 24.0) * 24.0 + how[1]
		var from: Vector3 = f.at(spot[0], spot[2])
		var to: Vector3 = f.at(spot[1], spot[3])
		eye.global_position = from
		eye.look_at(to)
		if nm == "arms": # what is left lying after a fight, laid out
			var ahead_ := -eye.global_basis.z.slide(Vector3.UP).normalized()
			for i in 7:
				var thing := MeshInstance3D.new()
				thing.mesh = Sparks._relic(["shield", "helm", "sword", "axe", "spear", "bow", "colours"][i], Color(0.2, 0.33, 0.7))
				f.outdoors.add_child(thing)
				thing.position = f.at(f.flat(eye.global_position + ahead_ * (3.4 + i % 2) + eye.global_basis.x * (i - 3) * 0.95)) + Vector3.UP * 0.12
			eye.look_at(f.at(f.flat(eye.global_position + ahead_ * 3.8)))
		if nm in ["zoo", "faces"]: # stand them in a row and look at them
			var row := []
			for i in (6 if nm == "zoo" else 8):
				var m: Node3D = Models.person(["bones", "wraith", "troll", "wolf", "spider", "axe1"][i], [Color(0.4, 0.36, 0.3), Color(0.2, 0.4, 0.5), Color(0.4, 0.36, 0.3), Color(0.35, 0.34, 0.36), Color(0.2, 0.16, 0.2), Color(0.4, 0.36, 0.3)][i], Color(0.5, 0.42, 0.3), "", i) if nm == "zoo" else Models.person("civ", Color.from_hsv(i * 0.13, 0.35, 0.5), Color.from_hsv(i * 0.13 + 0.4, 0.35, 0.6), ["plain", "apron", "field"][i % 3], Models.looks(i % 4, i % 5, i + 1))
				f.outdoors.add_child(m)
				var ahead := -eye.global_basis.z.slide(Vector3.UP).normalized()
				m.position = f.at(f.flat(eye.global_position + ahead * 5.2 + eye.global_basis.x * (i - (2.5 if nm == "zoo" else 3.5)) * (1.75 if nm == "zoo" else 0.95)))
				m.rotation.y = atan2(ahead.x, ahead.z) + 0.45 + PI * 0
				if i == 2 and nm == "zoo": m.scale = Vector3.ONE * 1.7
				row.append(m)
			eye.global_position.y = row[2].position.y + 1.7
			eye.look_at(row[row.size() / 2].position.lerp(row[row.size() / 2 - 1].position, 0.5) + Vector3.UP * 1.05)
			await wait(0.3)
		if nm == "wagon":
			for k_ in f._wagons: eye.global_position = f._wagons[k_].position + Vector3(7.5, 3.2, -3.0)
			for k_ in f._wagons: eye.look_at(f._wagons[k_].position + Vector3.UP * 1.2)
		eye.make_current()
		if nm == "bow": f._bow_until = w.s.hour + 2.0
		await wait(0.8)
		if nm == "flash":
			f._flash = 1.0
			var strike: Vector3 = eye.global_position - eye.global_basis.z.slide(Vector3.UP).normalized() * 260.0
			f.sparks.beam(strike + Vector3(12, 95, 0), strike - Vector3(0, 20, 0), DB.COLORS.storm)
			await get_tree().process_frame
		if out != "": await shot("v-" + nm)
		var best := Performance.get_monitor(Performance.TIME_FPS)
		print("%s %s: fps %d, draws %d, tris %dk" % [nm, spot[0].round(), best, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0])
		f.player.show()
		f.player.cam.make_current()

func _view_spot(what: Variant) -> Array: # [where to stand, what to look at, eye height, how high to look]
	var w := G.world
	var towns_: Array = w.s.setts.filter(func(t): return t.type == 1 and RegionalArt.style_at(w.land, t.pos) == 0)
	var t: Dictionary = towns_[0] if not towns_.is_empty() else w.s.setts[0]
	var rad := World.radius(t)
	match str(what):
		"town", "storm": return [t.pos + Vector2(-3, 13), t.pos + Vector2(6, -14), 2.6, 3.4]
		"gate":
			var d := Vector2.from_angle(t.id)
			return [t.pos + d * (rad + 34.0) + d.orthogonal() * 7.0, t.pos + d * rad, 2.4, 4.5]
		"farm":
			var d := Vector2.from_angle(t.id + 0.7)
			return [t.pos + d * (rad + 42.0), t.pos, 5.0, 3.0]
		"above": return [t.pos + Vector2(0, rad + 150.0), t.pos, 75.0, 0.0]
		"high":
			var up: Array = w.s.setts.filter(func(x): return x.type == 0 and RegionalArt.style_at(w.land, x.pos) == 1)
			var v: Dictionary = up[0] if not up.is_empty() else w.s.setts[1]
			return [v.pos + Vector2(20, 26), v.pos, 4.0, 3.0]
		"bridge":
			var b: Dictionary = w.land.bridges[0]
			return [b.pos + b.dir * 26.0 + b.dir.orthogonal() * 27.0, b.pos, 4.5, 1.0]
		"road":
			var e: Vector2i = w.land.bridges[0].edge
			var a: Vector2 = Land.road_point(w.s.setts[e.x].pos, w.s.setts[e.y].pos, 0.3)
			return [a, Land.road_point(w.s.setts[e.x].pos, w.s.setts[e.y].pos, 0.4), 2.6, 2.0]
		"mark1", "mark2", "mark3", "mark4", "mark5", "mark6", "mark7", "mark8", "mark9":
			var k := int(str(what).substr(4))
			var kinds: Array = [3, 3, 3, 3, 3, 5, 4, 6, 1]
			var lucks: Array = [[0.0, 0.22], [0.22, 0.42], [0.42, 0.6], [0.6, 0.76], [0.76, 1.0], [0.0, 0.5], [0.0, 0.34], [0.4, 0.75], [0.0, 1.0]]
			for pass_ in 2:
				for m in G.field.landmarks.marks:
					if m.off < 10.0 or m.luck < lucks[k - 1][0] or m.luck > lucks[k - 1][1] or w.land.rough_biome(m.pos.x, m.pos.y) != kinds[k - 1]: continue
					w.land.prepare(m.pos, 500.0)
					if not m.dead and m.node == null: G.field.landmarks._build(G.field.landmarks.marks.find(m), m)
					if m.dead: continue
					var back: Vector2 = -m.dir.orthogonal() * m.side
					return [m.pos + back * 15.0 + m.dir * 6.0, m.pos, 3.4, 2.2]
		"camp":
			var a: Dictionary = w.s.armies[0]
			return [a.pos + Vector2(17, 20), a.pos, 4.6, 1.2]
		"citytop", "towntop", "hightop":
			var c: Dictionary = w.s.setts.filter(func(x): return x.type == (["hightop", "towntop", "citytop"].find(str(what))))[0]
			var rr := World.radius(c)
			return [c.pos + Vector2(rr * 0.75, rr * 0.6), c.pos, rr * 0.55, 0.0]
		"city", "citygate", "keep", "street":
			var c: Dictionary = w.s.setts.filter(func(x): return x.type == 2)[0]
			var cr := World.radius(c)
			var d := Vector2.from_angle(c.id)
			if str(what) == "city": return [c.pos - d * (cr + 60.0), c.pos, 26.0, 4.0]
			if str(what) == "citygate": return [c.pos + d * (cr + 52.0) + d.orthogonal() * 16.0, c.pos + d * cr, 7.0, 3.0]
			if str(what) == "street": return [c.pos + d * (cr * 0.72), c.pos, 2.4, 4.0]
			var kd := Vector2.from_angle(PI / 4 + c.id)
			return [c.pos + kd * (cr * 0.66 - 34.0) + kd.orthogonal() * 8.0, c.pos + kd * cr * 0.66, 3.0, 9.0]
		"marvel0", "marvel1", "marvel2", "marvel3":
			var q: Dictionary = w.s.pois.filter(func(x): return x.kind == "marvel")[int(str(what).substr(6))]
			print("marvel ", q.form)
			return [q.pos + Vector2(48, 52), q.pos, 8.0, 14.0]
		"siege0", "siege1", "siege2", "stake":
			var big: bool = str(what) != "stake"
			var h_: Dictionary = w.s.setts.filter(func(x): return x.type == (2 if big else 1) and x.owner == 1 and RegionalArt.style_at(w.land, x.pos) == 0)[0]
			var wid := World.radius(h_)
			if not big: return [h_.pos + Vector2(wid + 26.0, 10.0), h_.pos + Vector2(wid, -8.0), 3.0, 2.0]
			var a_: Dictionary = w.s.armies.filter(func(x): return x.nation == 0)[0]
			a_.target = h_.id
			a_.state = "siege"
			a_.order = "attack"
			a_.pos = h_.pos + World.camp_offset(h_)
			a_.men = 260.0
			if h_.battle < 0:
				Siege.open(w, h_)
				for k_ in ["ladders", "ram", "engines", "tower"]: h_.siege.works[k_] = 1.0
				w.start_assault(a_)
			G.field.place_player(h_.pos + Vector2(wid + 200.0, 0.0))
			var way: Vector2 = G.field.flat(G.field.towns[h_.id].ramparts.town._org + G.field.towns[h_.id].ramparts.doors[h_.siege.front].pos) - h_.pos
			way = way.normalized()
			match str(what):
				"siege0": return [h_.pos + way * (wid + 44.0) + way.orthogonal() * -20.0, h_.pos + way * wid, 7.0, 4.0]
				"siege1": return [h_.pos + way * (wid + 76.0) + way.orthogonal() * 34.0, h_.pos + way * (wid + 40.0) + way.orthogonal() * 14.0, 5.0, 3.0]
			return [h_.pos + way * (wid + 150.0) + way.orthogonal() * -60.0, h_.pos, 16.0, 8.0]
		"bow", "north", "flash":
			var here_: Vector2 = _view_spot(3)[0]
			return [here_, here_ + (Vector2(0, -60) if str(what) == "north" else -Vector2.from_angle(atan2(cos(1.0 + cos((8.4 - 6.0) * PI / 12.0) * 1.9), sin(1.0 + cos((8.4 - 6.0) * PI / 12.0) * 1.9))) * 60.0), 3.0, 22.0]
		"post_watch", "post_camp":
			var all_: Array = w.s.posts.filter(func(x): return (x.kind == "watch") == (str(what) == "post_watch") and x.kind != "bridge")
			return [all_[0].pos + Vector2(9, 13), all_[0].pos, 3.0, 3.0]
		"wagon":
			for k_ in 40: if w.s.caravans.is_empty(): w.advance(6.0)
			var c_: Dictionary = w.s.caravans[0]
			c_.wait = 999.0
			return [c_.pos + Vector2(6, 5), c_.pos, 2.2, 1.4]
		"folk": return [t.pos + Vector2(5, 7), t.pos + Vector2(0, 0), 1.9, 1.2]
		"inn", "shop":
			G.field.place_player(t.pos)
			var room: Dictionary = G.field.towns[t.id].rooms[0 if str(what) == "shop" else 1]
			var c_: Vector3 = room.c
			var d_: Vector3 = room.din - c_
			return [G.field.flat(c_ + d_ * 1.25), G.field.flat(c_ - d_ * 0.4), 2.5, 1.2]
		"kfields":
			var k: Dictionary = w.s.setts.filter(func(x): return x.type == 0)[2]
			return [k.pos + Vector2(World.radius(k) + 60.0, 40.0), k.pos, 14.0, 3.0]
		"poi0", "poi1", "poi2", "poi3", "poi4", "poi5":
			var kinds := []
			for q in w.s.pois: if not q.kind in kinds: kinds.append(q.kind)
			var kind: String = kinds[int(str(what).substr(3)) % kinds.size()]
			print("poi ", kind, " of ", kinds)
			var q: Dictionary = w.s.pois.filter(func(x): return x.kind == kind)[0]
			return [q.pos + Vector2(14, 17), q.pos, 4.0, 2.0]
		"dock":
			var q: Dictionary = w.s.setts[Shore.harbours(w)[0].sid]
			print(Shore.harbours(w)[0])
			var hb: Dictionary = Shore.harbours(w)[0]
			var hd: Vector2 = q.pos.direction_to(hb.pos)
			return [hb.pos + hd.orthogonal() * -32.0 - hd * 4.0, hb.pos + hd * 26.0, 8.0, 3.0]
		"kethra2":
			return [w.s.setts[0].pos + Vector2(16, 18), w.s.setts[0].pos, 4.0, 3.0]
		"post":
			var e: Array = w.s.edges.filter(func(x): return t.id in x)[0]
			var o_: Dictionary = w.s.setts[e[1] if e[0] == t.id else e[0]]
			var d: Vector2 = t.pos.direction_to(o_.pos)
			return [t.pos + d * (rad + 15.0) + d.orthogonal() * 2.0, t.pos + d * (rad + 9.0) + d.orthogonal() * 5.0, 2.2, 2.0]
		"yard":
			var d := Vector2.from_angle(t.id + 0.35)
			return [t.pos + d * (rad * 0.62), t.pos + d.rotated(0.55) * rad * 0.62, 4.2, 1.5]
		"mill":
			var d := Vector2.from_angle(t.id * 1.3)
			return [t.pos + d.rotated(0.75) * (rad + 34.0), t.pos + d * (rad + 27.0), 3.0, 5.0]
		"hamlet":
			var q: Dictionary = w.s.hamlets[0]
			return [q.pos + Vector2(18, 20), q.pos, 4.0, 1.5]
		"shore", "kethra":
			var q: Dictionary = w.s.setts[Shore.harbours(w)[0].sid]
			var out_: Vector2 = q.pos.normalized() * World.radius(q)
			return [q.pos - out_ * 0.2 + Vector2(0, 14), q.pos + out_, 6.0, 2.0]
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var best := Vector2.ZERO
	var score := -INF
	for k in 9000:
		var p := Vector2(r.randf_range(-0.93, 0.93) * w.land.hx, r.randf_range(-0.93, 0.93) * w.land.hz)
		if w.land.rough_biome(p.x, p.y) != int(what): continue
		if w.s.setts.any(func(x): return x.pos.distance_to(p) < 260.0): continue
		var same := 0
		for i in 8: if w.land.rough_biome(p.x + cos(i * 0.8) * 45.0, p.y + sin(i * 0.8) * 45.0) == int(what): same += 1
		if int(what) == 1: same = -absi(same - 5) + 8
		if same > score:
			score = same
			best = p
	var to := Vector2.ZERO # the way the land falls, or out to sea
	var low := INF
	for i in 12:
		var q := best + Vector2.from_angle(i * TAU / 12.0) * 90.0
		var h := w.land.raw(q.x, q.y)
		if h < low and (h > -12.0 or int(what) == 1):
			low = h
			to = q
	return [best, to, 3.2, maxf(1.6, w.land.raw(best.x, best.y) - 6.0 - low)]

## What is heard where. It cannot say whether a sound is a good one, only that the right ones play, that none clips and that no loop clicks as it goes round.
func audio_transitions() -> void: await EnvironmentAudio.world(self, int(case) if case.is_valid_int() else 77)

func walking_audio() -> void: await EnvironmentAudio.walking(self, int(case) if case.is_valid_int() else 77)

func sounds() -> void:
	var t0 := Time.get_ticks_msec()
	while not Tones.ready():
		Tones.begin()
		await wait(0.05)
	print("made in %d ms" % (Time.get_ticks_msec() - t0))
	for k: String in Tones.made:
		var s: AudioStreamWAV = Tones.made[k]
		var data: PackedByteArray = s.data
		var n := data.size() / 2
		var top := 0.0
		var sum := 0.0
		var cross := 0
		var last := 0.0
		var jump := 0.0
		for i in n:
			var x := data.decode_s16(i * 2) / 32768.0
			top = maxf(top, absf(x))
			sum += x * x
			if x * last < 0.0: cross += 1
			if i > 0: jump = maxf(jump, absf(x - last))
			last = x
		var seam := absf(last - data.decode_s16(0) / 32768.0)
		print("  %-10s %5.2f s  peak %.2f  rms %.3f  about %d Hz%s" % [k, float(n) / s.mix_rate, top, sqrt(sum / n), int(cross / 2.0 / n * s.mix_rate), "  seam %.3f of %.3f" % [seam, jump] if k in Tones.LOOPS else ""])
		assert(top < 0.99 and top > 0.05 and not is_nan(sum))
		if k in Tones.LOOPS: assert(seam <= jump * 1.2 + 0.01)
		s.save_to_wav(out + "/tone-" + k + ".wav")
	G.new_game(77, 0, 1, "ranger", "Test")
	var w := G.world
	var f := G.field
	for a in w.s.armies: w._idle(a, 900.0)
	var town: Dictionary = w.s.setts.filter(func(q): return q.type > 0)[0]
	var find := func(kind: int) -> Vector2:
		for i in 6000:
			var p := Vector2(randf_range(-0.8, 0.8) * f.land.hx, randf_range(-0.8, 0.8) * f.land.hz)
			if f.land.biome_at(p.x, p.y) != kind or not f.land.river_at(p, 40.0).is_empty(): continue
			if kind != Land.Biome.COAST: return p
			for k in 8:
				var coast := p + Vector2.from_angle(k * TAU / 8.0) * 36.0
				if f.land.ground(coast.x, coast.y) < -0.6 and f.land.river_at(coast, 3.0).is_empty(): return p
		return town.pos
	var bank: Vector2 = town.pos
	for i in 5000:
		var p := Vector2(randf_range(-0.8, 0.8) * f.land.hx, randf_range(-0.8, 0.8) * f.land.hz)
		var q: Dictionary = f.land.river_at(p, 5.0)
		if not q.is_empty() and q.distance > q.width + 2.0:
			bank = p
			break
	var loud := AudioEffectSpectrumAnalyzer.new()
	AudioServer.add_bus_effect(0, loud)
	# [name, where, hour, weather, a loop that must be heard, one that must not]
	for q in [["town at noon", town.pos + Vector2(0, 12), 11.0, 0, "bustle", "crickets"], ["town at night", town.pos + Vector2(0, 12), 23.0, 0, "crickets", "bustle"], ["wood at dawn", find.call(Land.Biome.WOODLAND), 5.5, 0, "wind", "bustle"],
			["wood at night", find.call(Land.Biome.WOODLAND), 22.0, 0, "crickets", "rain"], ["river", bank, 10.0, 0, "river", "surf"], ["coast", find.call(Land.Biome.COAST), 13.0, 0, "surf", "crickets"], ["moor in rain", find.call(Land.Biome.MOOR), 13.0, 1, "rain", "crickets"]]:
		for d in 200:
			w.s.hour = d * 24.0 + q[2] + 24.0 * 26
			if w.logistics.weather() == q[3] and Country.season(w) == 1: break
		f.place_player(q[1])
		f.soundscape.heard.clear()
		var top := 0.0
		for i in 26:
			await wait(0.1)
			top = maxf(top, db_to_linear(AudioServer.get_bus_peak_volume_left_db(0, 0)))
		var on := {}
		for k in f.soundscape.level: if f.soundscape.level[k] > 0.01: on[k] = snappedf(f.soundscape.level[k], 0.01)
		print("%s (%s, underfoot %s): %s; single sounds %s; loudest %.2f" % [q[0], Land.BIOME_NAMES[f.land.biome_at(q[1].x, q[1].y)], f.soundscape.footing(f.player.position), on, f.soundscape.heard, top])
		assert(on.has(q[4]) and not on.has(q[5]) and top < 1.0)
	f.place_player(town.pos)
	await wait(0.5)
	var tavern: Dictionary = f.towns[town.id].rooms.filter(func(room): return room.id.ends_with("tavern"))[0]
	w.s.hour = floorf(w.s.hour / 24.0) * 24.0 + 20.0
	f.place_player(f.flat(tavern.c))
	await wait(1.6)
	assert(f.soundscape.level.get("tavern", 0.0) > 0.15 and f.soundscape._filter.cutoff_hz < 5000.0)
	f.place_player(f.flat(tavern.dout))
	await wait(1.6)
	assert(f.soundscape.level.get("tavern", 0.0) < 0.02 and f.soundscape._filter.cutoff_hz > 12000.0)
	f.place_player(find.call(Land.Biome.MEADOW)) # crows over a field where people fell
	w.s.hour = floorf(w.s.hour / 24.0) * 24.0 + 12.0
	for k in 12:
		var n := Node3D.new()
		n.position = f.player.position + Vector3(20 + k, 0, 5)
		f.outdoors.add_child(n)
		f.sparks._left.append(n)
	f.soundscape.heard.clear()
	f.soundscape._next = 0.0
	await wait(4.0)
	var over: Array = f.ambience._birds.filter(func(q): return q.carrion)
	print("over the fallen: %d flock, %.0f m from them; heard %s" % [over.size(), over[0].mid.distance_to(f.sparks.fallen(f.player.position)) if over else -1.0, f.soundscape.heard])
	assert(over.size() == 1 and "crow" in f.soundscape.heard)
	var den: Dictionary = w.s.pois.filter(func(x): return x.kind == "barrow")[0]
	f.place_player(den.pos + Vector2(0, 5))
	f.enter_dungeon(den)
	G.hero.hp = 99999.0
	await wait(4.0)
	print("underground: ", f.soundscape.level, " ", f.soundscape.heard)
	assert(f.soundscape.level.get("deep", 0.0) > 0.3 and f.soundscape.level.get("rain", 0.0) < 0.01)
	print("sounds ok")

# ---------------------------------------------------------------- the council, and the hill above the siege
func breach() -> void: # the opening played through: the hill, the wagon, the lane, the vote, the seal and the end of it
	G.new_game(int(case) if case.is_valid_int() else 77, 0, 1, "knight", "Wren", false, 0, "breach")
	var w := G.world
	var q := Breach.rec(w)
	var f: Node3D = G.field
	assert(q.stage == "siege")
	for i in 40: if f.terrace.nodes.is_empty(): await wait(0.2)
	await wait(1.2)
	await shot("terrace")
	await wait(5.0)
	var fps := Engine.get_frames_per_second()
	f.terrace.clear()
	f.terrace._t = 99.0
	await wait(3.0)
	print("frames a second on the hill %d, and without the people and walls %d" % [fps, Engine.get_frames_per_second()])
	f.terrace._t = 0.0
	await wait(0.8)
	print("first second: ", Engine.get_frames_per_second(), "  from the town ", q.at.distance_to(Breach.town(w).pos), " m, wagon ", q.at.distance_to(q.road), ", postern ", q.at.distance_to(q.postern), ", cart ", q.at.distance_to(q.hide))
	var use := func(label: String) -> bool:
		var seen: String = G.field.interact_spot().get("label", "nothing") # what the key would do, standing here
		assert(label in seen, "wanted %s, offered %s" % [label, seen])
		for s in G.field.terrace.spots(): if label in s.label:
			assert(s.pos.distance_to(G.field.player.position) < s.r + 4.0, "too far from: " + label)
			s.do.call()
			return true
		print("nobody offers: ", label)
		return false
	G.ui.open_breach()
	await wait(0.3)
	await shot("ask")
	G.ui.close()
	# the deputy, under the cart
	f.place_player(q.hide + (q.at - q.hide).normalized() * 3.6)
	face(q.hide)
	await wait(0.8)
	await shot("cart")
	assert(use.call("boot") and not q.missing)
	# the lane
	f.place_player(q.postern + (q.at - q.postern).normalized() * 4.0)
	face(q.postern)
	await wait(0.8)
	await shot("postern")
	assert(use.call("This way") and f.terrace.leading)
	face(q.at)
	await press("forward", true)
	await wait(3.0)
	await press("forward", false)
	var kin: Array = f.terrace.folk.keys().filter(func(k): return k.begins_with("kin"))
	print("they follow: ", kin.map(func(k): return snappedf(f.terrace.folk[k].position.distance_to(f.player.position), 0.1)))
	await shot("lane")
	assert(kin.all(func(k): return f.terrace.folk[k].position.distance_to(f.player.position) < 14.0))
	f.player.position = f.at(q.at) # the rest of the walk
	f.player.position.y = f.ground(f.player.position.x, f.player.position.z)
	for i in 20: if q.families == "waiting": await wait(0.2)
	assert(q.families == "safe" and "families" in q.acts)
	# the wagon
	f.place_player(q.road + (q.at - q.road).normalized() * 6.0)
	face(q.road)
	await wait(1.0)
	await shot("wagon")
	for i in 3: use.call("shoulder")
	assert(q.wagon == "rolling")
	assert(G.save_game(true) and G.load_game() and Breach.rec(G.world).wagon == "rolling" and "families" in Breach.rec(G.world).acts)
	w = G.world
	q = Breach.rec(w)
	f = G.field
	for i in 400:
		var c := w.logistics.convoy(q.convoy)
		if c.is_empty(): break
		w.advance(0.1, c.pos)
	assert(q.wagon == "in" and "bread" in q.acts)
	f.place_player(q.at)
	face(Breach.town(w).pos)
	for i in 40: if f.terrace.nodes.is_empty(): await wait(0.2)
	Breach.call_vote(w)
	await wait(0.6)
	assert(use.call("answer"))
	await wait(0.3)
	await shot("offer")
	G.ui.close()
	G.breach_answer("emergency")
	assert(Chamber.holds(w, "Steward"))
	await wait(0.3)
	G.ui.open_breach()
	await wait(0.3)
	await shot("sworn")
	G.ui.close()
	Breach.envoy(w)
	G.ui.open_chamber()
	await wait(0.3)
	await shot("chamber")
	G.ui.close()
	for i in 60:
		if not Breach.on(w): break
		G.pass_time(6.0)
		await wait(0.02)
	for i in 30: if q.stage != "done": await wait(0.2)
	await wait(0.4)
	await shot("end")
	print(Breach.account(w))
	assert(q.stage == "done")
	G.ui.close()
	G.end_session()
	G.new_game(4242, 1, 1, "ranger", "Idle", false, 0, "breach") # and somebody who would rather not
	await wait(0.6)
	G.skip_breach()
	await wait(0.6)
	await shot("skipped")
	var home := G.world.nearest_sett(G.field.flat(G.field.player.position), func(_x): return true)
	print("left at %s, %.0f m from its middle, enemy %s, built %s" % [home.name, home.pos.distance_to(G.field.flat(G.field.player.position)), G.world.at_war(home.owner, G.nation()), G.field.towns.has(home.id)])
	assert(Breach.rec(G.world).acts.is_empty() and not G.world.s.has("seal"))
	G.ui.close()
	for i in 2:
		G.field.player.yaw = i * PI
		await wait(1.0)
		await shot("around%d" % i)
	print("breach ok")
func face(p: Vector2) -> void: # turn to look at a place on the map
	var d: Vector2 = p - G.field.flat(G.field.player.position)
	G.field.player.yaw = atan2(-d.x, -d.y)

func council() -> void: # asking for a seat, a motion, a vote, and an order on the road
	G.new_game(int(case) if case.is_valid_int() else 4242, 0, 1, "knight", "Wren")
	var w := G.world
	var me := G.nation()
	await wait(0.5)
	G.ui.open_chamber()
	await wait(0.3)
	await shot("stranger")
	for q in Court.of(w, me).seats: if q.seat != "Steward": q.regard = 40.0
	G.hero.h.influence = 60.0
	G.ask_seat("Steward")
	assert(G.hero.h.influence < 60.0 and Chamber.docket(w, me).size() == 1)
	G.ui.refresh()
	await wait(0.3)
	await shot("asked")
	for i in 90: if Chamber.seal(w).is_empty(): w.advance(1.0)
	assert(Chamber.holds(w, "Steward"))
	var store: Dictionary = Chamber.stores(w, me)[0]
	G.lay_motion("reserve", store.id)
	G.ui.open_chamber()
	await wait(0.3)
	await shot("motion")
	for i in 70: if Chamber.reserve(w, me).is_empty(): w.advance(1.0)
	print("reserve ", Chamber.reserve(w, me), "  record ", Chamber.seal(w).record.map(func(x): return x.text))
	G.ui.open_chamber()
	await wait(0.3)
	await shot("seated")
	for t in w.s.setts: if t.owner == me and Chamber.grain_block(w, t.id) == "":
		G.seal_grain(t)
		break
	G.ui.open(G.ui._journal_panel, Vector2(900, 760))
	await wait(0.3)
	await shot("hall")
	G.ui.open_chamber()
	await wait(0.2)
	assert(G.save_game(true) and G.load_game() and Chamber.holds(G.world, "Steward"))
	G.ui.close()
	G.pledge(1)
	assert(Chamber.seal(G.world).is_empty() and G.world.s.seal.has("ended"))
	print("council ok")
	await wait(0.1)
func skipped() -> void: # the ground just after a jump, and a while later: is anything left hanging in the air?
	G.new_game(4242, 1, 1, "ranger", "Idle", false, 0, "breach")
	await wait(0.6)
	G.skip_breach()
	await wait(0.6)
	G.ui.close()
	G.field.player.yaw = PI
	for i in 4:
		await wait([0.8, 2.0, 4.0, 8.0][i])
		await shot("hang%d" % i)
	print("skipped ok")

func dispatch() -> void: # dispatch-SEED.THING: the hill, the box, the fight, the road, the town and the end of it
	var sd := int(case.get_slice(".", 0)) if case.get_slice(".", 0).is_valid_int() else 77
	var thing := case.get_slice(".", 1) if "." in case else "seal"
	G.SAVE = "user://playtest_dispatch_%s.dat" % case.validate_filename()
	if thing == "idle": # somebody who would rather not
		G.new_game(sd, 0, 1, "ranger", "Idle", false, 0, "dispatch")
		await wait(1.0)
		G.skip_dispatch()
		for i in 40: if Dispatch.rec(G.world).stage != "done": await wait(0.2)
		await wait(1.5)
		assert(G.ui.panel.visible and Dispatch.rec(G.world).stage == "done", "the account was not shown")
		assert(Dispatch.rec(G.world).acts.is_empty() and G.hero.h.name == "Idle" and G.hero.h.level == 1, "%s %s" % [G.hero.h.name, Dispatch.rec(G.world)])
		await shot("beacon-idle")
		return print("dispatch ok")
	G.new_game(sd, 0, 1, "ranger", "Wren", false, 0, "dispatch")
	var w := G.world
	var q := Dispatch.rec(w)
	assert(q.stage == "post" and G.hero.h.name == q.marshal and G.hero.h.level == 12, "%s" % [q])
	for i in 40: if G.field.beacon.nodes.is_empty(): await wait(0.2)
	await wait(1.5)
	await shot("beacon")
	print("rise %.1f, sees %s, %d fps" % [q.rise, q.sees, Engine.get_frames_per_second()])
	G.field.place_player(G.field.beacon.here(-2.0, 5.2))
	await wait(0.6)
	assert("strongbox" in G.field.interact_spot().get("label", "nothing"), "offered: %s" % G.field.interact_spot().get("label", "nothing"))
	G.field.beacon.box()
	await wait(0.2)
	await shot("beacon-box")
	if not thing in q.left: return print("no %s here" % thing)
	G.field.beacon.send(thing)
	await wait(2.0)
	assert(is_instance_valid(G.field.beacon.runner))
	await shot("beacon-gone")
	await wait(8.0)
	var foes: Array = G.field.actors.filter(func(a): return a.side == q.foe and not a.dead)
	var after_us: Array = foes.filter(func(a): return a.target != null) # the host down on the road is not
	assert(after_us.size() >= 2, "nobody came: %d of %d" % [after_us.size(), foes.size()])
	var to: Vector3 = after_us[0].position - G.field.player.position
	G.field.player.yaw = atan2(-to.x, -to.z)
	await wait(0.4)
	await shot("beacon-fight")
	G.hero.hp = 100000.0
	G.field.beacon.stood = 40.0
	await wait(6.0)
	G.field.hit(null, G.field.player, 1e7, "archery")
	assert(G.field.player.dead)
	for i in 80:
		if q.stage != "post" and G.field and is_instance_valid(G.field) and Dispatch.rec(G.world).has("swapped"): break
		await wait(0.2)
	await wait(2.0)
	w = G.world
	q = Dispatch.rec(w)
	assert(q.stage == "ride" and G.hero.h.name == "Wren" and G.hero.h.level == 1 and q.hunters == 2 and thing in q.have, "%s" % [q])
	assert(G.field.player.mounted and not G.field.player.dead)
	print("on the road, %.0f m to go, hp %.0f" % [Post.length(q.line) - q.from, G.hero.hp])
	await shot("beacon-road")
	await wait(4.0)
	assert(q.has("chased"))
	var after: Array = G.field.actors.filter(func(a): return a.side == q.foe and a.mounted and not a.dead)
	assert(after.size() == 2, "%d behind you" % after.size())
	assert(G.save_game(true) and G.load_game(), "cannot save it")
	await wait(1.0)
	w = G.world
	q = Dispatch.rec(w)
	assert(q.stage == "ride" and G.hero.h.name == "Wren")
	if thing == "flour":
		G.field.place_player(Dispatch.hamlet(w).pos + Vector2(6, 0))
		await wait(1.0)
		for s in G.field.beacon.spots(): if "flour" in s.label: s.do.call()
		assert("flour" in q.acts and Hamlets.home(Dispatch.hamlet(w)))
		await shot("beacon-flour")
	if thing != "seal": # back up for the rest
		G.field.place_player(q.at + (q.at - Dispatch.below(w).pos).normalized() * 40.0)
		await wait(2.0)
		var guard: Array = G.field.actors.filter(func(a): return a.side == q.foe and not a.dead and a.position.distance_to(G.field.at(q.at)) < 25.0)
		assert(guard.size() == 4, "%d on the hill" % guard.size())
		await shot("beacon-back")
		for a in guard: G.field.remove(a)
		await wait(0.4)
		for s in G.field.beacon.spots(): if "left in the box" in s.label: s.do.call()
		assert("seal" in q.have and q.left.is_empty())
	var t := Dispatch.town(w)
	G.field.place_player(t.pos + Vector2(0, 7))
	for i in 40: if not is_instance_valid(G.field.beacon.deputy): await wait(0.25)
	assert(is_instance_valid(G.field.beacon.deputy), "nobody waits in %s" % t.name)
	var way: Vector2 = G.field.citywork.town.plan.hall_dir()
	G.field.place_player(G.field.flat(G.field.beacon.deputy.position) + way * 2.6)
	G.field.player.yaw = atan2(way.x, way.y)
	await wait(1.0)
	await shot("beacon-deputy")
	G.field.beacon.speak()
	for k in q.have.duplicate(): if k != "flour": G.field.beacon.give(k)
	await wait(0.2)
	await shot("beacon-seat")
	assert(Dispatch.may(w), "%s" % [q.acts])
	G.field.beacon.answer("emergency")
	assert(Chamber.holds(w, "Marshal") and q.office == "emergency")
	G.skip_dispatch()
	await wait(0.6)
	await shot("beacon-end")
	assert(q.stage == "done", q.stage)
	print("\n".join(Dispatch.account(w)))
	print("dispatch ok")

func menus() -> void: # where a campaign may begin
	G.ui.open(G.ui._new_panel, Vector2(1000, 800))
	await wait(1.0)
	for k in ["breach", "dispatch", "any"]:
		G.ui.ng["start"] = k
		G.ui.refresh()
		await wait(0.4)
		await shot(k)
	print("menus ok")

# ---------------------------------------------------------------- towns seen straight down, as a plan
func plans() -> void: # plans-SEED[.ID.ID...]: without ids, two of each size
	var bits := case.split(".")
	G.new_game(int(bits[0]) if bits[0].is_valid_int() else 77, 0, 1, "ranger", "Rowan")
	for n in G.world.s.nations: n.think = INF
	for a in G.world.s.armies: G.world._idle(a, 900.0)
	G.ui.hud.hide()
	var list: Array = Array(bits.slice(1)).map(func(x): return G.world.s.setts[int(x)])
	if list.is_empty(): for size in [2, 1, 0]: list += G.world.s.setts.filter(func(t): return t.type == size).slice(0, 2)
	var eye := Camera3D.new()
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.far = 600
	for t in list:
		var f := G.field
		if eye.get_parent() == null: f.add_child(eye)
		G.world.s.hour = floorf(G.world.s.hour / 24.0) * 24.0 + 12.0
		f.place_player(t.pos + Vector2(6, 2))
		await wait(1.6)
		f.player.hide()
		var town: Town = f.towns[t.id]
		eye.size = World.radius(t) * 2.35
		eye.global_position = town.position + Vector3.UP * 220.0
		eye.rotation = Vector3(-PI / 2, 0, 0)
		eye.make_current()
		await wait(0.5)
		await shot("plan-%d-%d" % [t.type, t.id])
		print("%s (%d, type %d): %d houses, fps %d, draws %d, tris %dk" % [t.name, t.id, t.type, town.houses.size(), Engine.get_frames_per_second(), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0])
	print("plans ok")

## What each capital is walked towards: from the road, from its square and from above. capitals-SEED[.kind.kind...][.night]
func capitals() -> void:
	var bits := Array(case.split("."))
	G.new_game(int(bits[0]) if bits[0].is_valid_int() else 4242, 0, 1, "ranger", "Rowan")
	var w := G.world
	for n in w.s.nations: n.think = INF
	for a in w.s.armies: w._idle(a, 900.0)
	G.ui.hud.hide()
	var f := G.field
	var eye := Camera3D.new()
	f.add_child(eye)
	eye.far = 1400
	eye.fov = 62
	var night := bits.has("night")
	var want: Array = bits.slice(1).filter(func(x): return Crowning.DOORS.has(x))
	for t in w.s.setts:
		var kind := Crowns.built(w, t)
		if kind == "" or not want.is_empty() and kind not in want: continue
		w.s.hour = floorf(w.s.hour / 24.0) * 24.0 + (21.6 if night else 11.0)
		f.place_player(t.pos + Vector2(6, 2))
		await wait(2.2)
		f.player.hide()
		var town: Town = f.towns[t.id]
		var k := town.plan.keep
		var d := k.normalized()
		var tag := kind + ("-night" if night else "")
		eye.make_current()
		eye.position = f.at(t.pos + d * 5.0 + d.orthogonal() * 1.5) + Vector3.UP * 1.9
		eye.look_at(f.at(t.pos + k) + Vector3.UP * 13.0)
		await wait(0.35)
		await shot("way-" + tag)
		if want.size() < 3: # from the top, looking back down, and from above
			eye.position = f.at(t.pos + k - d * 13.0 + d.orthogonal() * 3.0) + Vector3.UP * 2.2
			eye.look_at(f.at(t.pos) + Vector3.UP * 2.0)
			await wait(0.35)
			await shot("down-" + tag)
			eye.position = f.at(t.pos - d * 58.0 + d.orthogonal() * 46.0) + Vector3.UP * 46.0
			eye.look_at(f.at(t.pos + k * 0.5))
			await wait(0.35)
			await shot("over-" + tag)
			eye.position = f.at(t.pos + d * 112.0 + d.orthogonal() * 42.0) + Vector3.UP * 11.0
			eye.look_at(f.at(t.pos + d * 98.0) + Vector3.UP * 3.0)
			await wait(0.35)
			await shot("bank-" + tag)
		var road := Vector2.from_angle(t.id) # up from the nearest gate
		eye.position = f.at(t.pos + k - d * 30.0 + d.orthogonal() * 13.0) + Vector3.UP * 5.0
		eye.look_at(f.at(t.pos + k) + Vector3.UP * 13.0)
		await wait(0.35)
		await shot("near-" + tag)
		var far: Vector2 = t.pos + road * (World.radius(t) + 150.0)
		eye.position = f.at(far) + Vector3.UP * 5.0
		eye.look_at(f.at(t.pos) + Vector3.UP * 14.0)
		await wait(0.35)
		await shot("road-" + tag)
		print("%s, %s: %d houses, %d stretches of the first wall, %d arches, fps %d, draws %d, tris %dk" % [t.name, kind, town.houses.size(), town.plan.old_wall.size(), town.plan.arches.size(), Engine.get_frames_per_second(), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
	print("capitals ok")

func surveys() -> void: # surveys-SEED: the ground plans alone, without a window
	G.new_game(int(case) if case.is_valid_int() else 77, 0, 1, "ranger", "Rowan")
	var w := G.world
	for size in 3:
		var some: Array = w.s.setts.filter(func(t): return t.type == size).slice(0, 6)
		var sheet: Image
		for i in some.size():
			var began := Time.get_ticks_usec()
			var p := TownPlan.of(w, some[i])
			print("%s, type %d: %s, lives by %s, %d ways, %d plots, %d greens, %s; %.0f ms" % [some[i].name, size, p.kind, p.living, p.ways.size(), p.plots.size(), p.greens.size(), p.wards.map(func(q): return q.use), (Time.get_ticks_usec() - began) / 1000.0])
			var im := p.picture([8, 5, 3][size])
			if sheet == null: sheet = Image.create(im.get_width() * 3 + 20, im.get_height() * 2 + 10, false, Image.FORMAT_RGB8)
			sheet.blit_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(i % 3 * (im.get_width() + 10), i / 3 * (im.get_height() + 10)))
		sheet.save_png("%s/survey-%d.png" % [out, size])

func citywork() -> void: # citywork-SEED[.KIND]
	await preload("res://src/tests/city_playtest.gd").new(self).run(int(case.get_slice(".", 0)) if case.get_slice(".", 0).is_valid_int() else 4242, case.get_slice(".", 1) if "." in case else "")
	print("citywork ok")

## Old pages can be followed to what they describe, boxes fill and pay back, and digging anywhere else finds a boot.
func pages() -> void: # pages-SEED, pages-SEED.box
	G.new_game(int(case.get_slice(".", 0)), 0, 1, "ranger", "Test")
	var f := G.field
	var w := G.world
	for n in w.s.nations: n.think = INF
	for a in w.s.armies: w._idle(a, 90000.0)
	var home: Dictionary = w.s.setts.filter(func(x): return x.owner == G.nation() and x.type == 1)[0]
	f.place_player(home.pos + Vector2(4, 4))
	await wait(1.0)
	if ".box" in case:
		await _boxes(home)
		return
	var got := 0
	for i in 60: # everywhere in the country there is something to find
		var t: Dictionary = w.s.setts[(i * 7) % w.s.setts.size()]
		G.hero.h["pages"] = []
		if f.strangers.give_page(t.pos, i): got += 1
	print("%d of 60 places have something buried near them" % got)
	assert(got > 48)
	G.hero.h["pages"] = []
	var k := 0
	while G.hero.h.pages.size() < 3 and k < 20:
		f.strangers.give_page(home.pos, 100 + k)
		k += 1
	assert(G.hero.h.pages.size() == 3)
	for q in G.hero.h.pages: print(q.text.replace("\n\n", " / "))
	G.ui.open_journal()
	await wait(0.2)
	await shot("pages-journal")
	G.ui.close()
	var gold: int = G.hero.h.gold
	for q in G.hero.h.pages.duplicate(): # walk it by the words alone
		var a: Dictionary = w.s.setts.filter(func(x): return q.text.contains("Leave %s by" % x.name))[0]
		var b: Dictionary = w.s.setts.filter(func(x): return q.text.contains("towards %s." % x.name))[0]
		assert(a.id == q.from and b.id == q.to)
		var e: Array = w.s.edges.filter(func(x): return a.id in x and b.id in x)[0]
		var found := {}
		for step in range(6, 60): # look to the side it says, all along the road
			var t := step / 100.0
			var at_ := func(u: float) -> Vector2: return Land.road_point(w.s.setts[e[0]].pos, w.s.setts[e[1]].pos, u if e[0] == a.id else 1.0 - u)
			var p: Vector2 = at_.call(t)
			var going: Vector2 = (at_.call(t + 0.01) - p).normalized()
			var hand := going.rotated(PI / 2.0 if q.text.contains("to your right") else -PI / 2.0) # y runs south, so a quarter turn is to the right
			for m in f.landmarks.marks:
				if m.off > 10.0 and f.landmarks.kind_of(m) == q.kind and (m.pos - p).normalized().dot(hand) > 0.92 and m.pos.distance_to(p) < 62.0: found[m.seed] = m
		assert(found.size() == 1 and found.has(q.seed), "%d places fit the words" % found.size())
		var m: Dictionary = found[q.seed]
		f.place_player(m.pos + Vector2(9, 2))
		for i in 150:
			await wait(0.1)
			if m.node: break
		assert(m.node != null, "nothing stands there: dead %s, road %s, kind %s" % [m.dead, f.land.has_road(m.pos.x, m.pos.y), m.kind])
		f.player.position = f.resolve(f.at(m.pos + Strangers.dig_at(m, q.kind)), 0.5)
		await wait(0.3)
		var here: Array = f.strangers.spots().filter(func(s): return s.label.begins_with("Dig"))
		assert(here.size() == 1 and here[0].pos.distance_to(f.player.position) < here[0].r, "cannot get at it")
		aim(f.player.position + Vector3(0, 0.6, -4))
		await shot("pages-%s" % q.kind)
		here[0].do.call()
		assert(not q in G.hero.h.pages and G.hero.h.gold > gold)
		gold = G.hero.h.gold
		for u in f.actors.duplicate(): if u.side == Actor.MONSTER: f.remove(u)
		await wait(0.2)
	print("pages ok")

func _boxes(home: Dictionary) -> void: # one at each kind of shelter, reached on foot
	var f := G.field
	var w := G.world
	var m := {}
	for kind in ["tower", "cottage", "rest"]:
		var list: Array = f.landmarks.marks.filter(func(x): return Strangers.boxed(x, f.landmarks.kind_of(x)) and x.kind == kind and not f.land.has_road(x.pos.x, x.pos.y))
		list.sort_custom(func(x, y): return x.pos.distance_squared_to(home.pos) < y.pos.distance_squared_to(home.pos))
		if list.is_empty(): continue
		m = list[0]
		f.place_player(m.pos + Vector2(12, 3))
		for i in 150:
			await wait(0.1)
			if m.node or m.dead: break
		assert(m.node != null, "no %s: dead %s" % [kind, m.dead])
		f.player.position = f.at(m.pos + Strangers.spot(m, kind) * 0.35)
		aim(f.at(m.pos + Strangers.spot(m, kind)) + Vector3.UP * 0.7)
		await wait(0.4)
		await shot("pages-box-" + kind)
		assert(f.strangers.spots().any(func(s): return s.label.begins_with("Open") and s.pos.distance_to(f.player.position) < s.r), "cannot get at the box by the " + kind)
	f.strangers._give(m, "gold")
	f.strangers.open_box(m)
	await wait(0.2)
	await shot("pages-box-open")
	G.ui.close()
	assert(OldPages.box(w, m.seed).kind == "nothing")
	w.s.hour += 72.0
	assert(OldPages.box(w, m.seed).kind == "thanks")
	f.strangers._take(m, OldPages.box(w, m.seed))
	var kinds := {}
	for n in 400:
		w.s.hour = n * OldPages.REFILL + 1.0
		var q := OldPages.box(w, m.seed + n)
		kinds[q.kind] = kinds.get(q.kind, 0) + 1
	print("boxes: ", kinds)
	for q in kinds: if q != "nothing": f.strangers._take(m, {"kind": q, "h": 3})
	assert(kinds.size() == 7)
	print("boxes ok")

## The war table: wartable-SEED.table, .raid, .walls, .rise, .lost
func wartable() -> void:
	await preload("res://src/tests/war_playtest.gd").new(self).play(int(case.get_slice(".", 0)), case.get_slice(".", 1))
	print("wartable ok")

## Herd alarms stay local to animals that belong together.
func wildlife() -> void:
	G.new_game(77, 0, 1, "ranger", "Test")
	var f := G.field
	var origin: Vector2 = f.flat(f.player.position)
	var animals: Critters = f.critters
	var first: Dictionary = animals.add("deer", origin + Vector2(20, 0), 80001)
	var companion: Dictionary = animals.add("deer", origin + Vector2(34, 0), 80001)
	var stranger: Dictionary = animals.add("deer", origin + Vector2(34, 1), 80002)
	var sheep: Dictionary = animals.add("sheep", origin + Vector2(34, -1), 80001)
	f.player.mounted = false
	f.player.moving = 5.0
	animals.tick(0.05)
	assert(first.scare > 0.0 and companion.scare > 0.0)
	assert(stranger.scare <= 0.0 and sheep.scare <= 0.0)
	assert((companion.goal - origin).length() > 34.0)
	var runner: Dictionary = animals.add("deer", origin + Vector2(110, 0), 80003)
	var herd_mate: Dictionary = animals.add("deer", origin + Vector2(125, 0), 80003)
	var calm: Dictionary = animals.add("deer", origin + Vector2(165, 0), 80004)
	var original_armies: Array = f.world.s.armies
	var moving_host: Dictionary = original_armies[0].duplicate(true)
	var resting_host: Dictionary = original_armies[1].duplicate(true)
	moving_host.merge({"state": "march", "men": 160.0, "pos": origin + Vector2(108, 0)}, true)
	resting_host.merge({"state": "idle", "men": 160.0, "pos": origin + Vector2(165, 0)}, true)
	f.world.s.armies = [moving_host, resting_host]
	animals._wait = 0.0
	animals.tick(0.05)
	animals.tick(0.05)
	f.world.s.armies = original_armies
	assert(runner.scare > 0.0 and herd_mate.scare > 0.0 and calm.scare <= 0.0)
	print("wildlife ok: herds warn their own and moving hosts disturb nearby animals")

## A spatial sound remains in place when the world changes its local origin.
func river_sound_shift() -> void:
	G.new_game(77, 0, 1, "ranger", "Test")
	var f := G.field
	Tones.begin()
	Tones.finish()
	var at: Vector2 = f.land.bridges[0].pos
	f.soundscape._water(f.at(at), at, 1.0)
	assert(f.soundscape._loops.has("river"))
	var spot: Vector3 = f.soundscape._river_spot
	var source: Vector3 = f.soundscape._loops.river.position
	var before: Vector2 = f.origin
	f._recentre(before + Vector2(160, 0))
	var shift := Vector3(before.x - f.origin.x, 0, before.y - f.origin.y)
	assert(f.soundscape._river_spot.is_equal_approx(spot + shift))
	assert(f.soundscape._loops.river.position.is_equal_approx(source + shift))
	print("river sound ok: source and target move together when the world recentres")

## Flowering tiles are rebuilt when the season changes even if the player stays put.
func meadow_seasons() -> void:
	G.new_game(77, 0, 1, "ranger", "Test")
	var f := G.field
	f.world.s.hour = 20.0 * 24.0 + 12.0
	f.meadow.update()
	assert(f.meadow._season == Plants.season(20.0 / Country.YEAR))
	var old_tile := Node3D.new()
	f.outdoors.add_child(old_tile)
	var key := Vector2i(-999, -999)
	f.meadow.tiles[key] = old_tile
	f.world.s.hour = 80.0 * 24.0 + 12.0
	f.meadow.update()
	assert(f.meadow._season == Plants.season(80.0 / Country.YEAR) and f.meadow._season != Plants.season(20.0 / Country.YEAR) and not f.meadow.tiles.has(key))
	assert(old_tile.is_queued_for_deletion())
	print("meadow ok: flowering ground cover refreshes for winter")

## A captain of ours, at their own fire: comrade-SEED
func comrade() -> void:
	await preload("res://src/tests/comrade_playtest.gd").new(self).play(int(case))
	print("comrade ok")

## A storm that is over the wall, quarter by quarter. streetwar-TYPE.SIDE  (0 attacks, 1 defends)
## The houses outside a wall, in peace, under siege, afterwards and rebuilt: skirts-SEED[.type]
func skirts() -> void:
	var c := case.split(".")
	G.SAVE = "user://playtest_skirts.dat"
	G.new_game(int(c[0]), 0, 1, "knight", "Tester")
	var w: World = G.world
	var f: Node3D = G.field
	var type := int(c[1]) if c.size() > 1 else 2
	var t: Dictionary = w.s.setts.filter(func(x): return x.owner == 0 and x.type == type and x.battle < 0)[0]
	w.s.hour = floorf(w.s.hour / 24.0) * 24.0 + 10.0
	var rad := World.radius(t)
	f.place_player(t.pos + Siege.quarter_dir(t, 0) * (rad + 22.0))
	await wait(2.5)
	var town: Town = f.towns[t.id]
	print("%s: %d houses outside, by gate %s, %.1f thousand triangles" % [t.name, town.outside.lots.size(), range(4).map(func(q): return town.outside.lots.filter(func(p): return p.q == q).size()), town.outside._mi.mesh.get_faces().size() / 3000.0])
	assert(town.outside.lots.size() >= (12 if type == 2 else 6))
	var eye := Camera3D.new()
	f.add_child(eye)
	eye.far = 1500.0
	var best: int = range(4).reduce(func(a, b): return b if town.outside.lots.filter(func(p): return p.q == b).size() > town.outside.lots.filter(func(p): return p.q == a).size() else a)
	var look := func(tag: String) -> void:
		var d: Vector2 = Siege.quarter_dir(t, best)
		f.place_player(t.pos + d * (rad + 24.0) + d.orthogonal() * 2.0)
		eye.make_current()
		await wait(1.6)
		eye.position = f.at(t.pos + d * (rad + 50.0) + d.orthogonal() * 3.0) + Vector3.UP * 5.0
		eye.look_at(f.at(t.pos + d * (rad + 8.0)) + Vector3.UP * 2.5)
		await wait(0.4)
		await shot("skirts-%d-%s" % [type, tag])
		eye.position = f.at(t.pos + d * (rad + 16.0) - d.orthogonal() * 1.0) + Vector3.UP * 1.8
		eye.look_at(f.at(t.pos + d * (rad + 34.0) + d.orthogonal() * 10.0) + Vector3.UP * 1.5)
		await wait(0.3)
		await shot("skirts-%d-%s-near" % [type, tag])
	await look.call("peace")
	Siege.open(w, t, -Siege.quarter_dir(t, best))
	Skirts.answer(w, t, "hold")
	assert(Skirts.look(w, t, best) == Skirts.STANDS and Skirts.look(w, t, t.siege.front) == Skirts.WRECK)
	await look.call("held")
	Skirts.answer(w, t, "burn")
	await look.call("burnt")
	Siege.lift(w, t)
	w.s.hour += Skirts.BARE + 1.0
	await look.call("frames")
	w.s.hour += 24.0 * 16.0
	await look.call("again")
	assert(Skirts.look(w, t, best) == Skirts.AGAIN and t.skirts.name != "")
	f.place_player(t.pos + Vector2(900, 900))
	await wait(1.5)
	print("skirts ok")
func streetwar() -> void:
	G.SAVE = "user://playtest_streets%s.dat" % case.replace(".", "")
	var c := case.split(".")
	var type := int(c[0])
	var me := int(c[1])
	G.new_game(20 + type, 0, 1, "knight", "Tester")
	prepare("knight", 14, 6)
	var w: World = G.world
	var fd: Node3D = G.field
	var t: Dictionary = w.s.setts.filter(func(x): return x.owner == (0 if me == 1 else 1) and x.type == type and x.battle < 0 and (c.size() < 3 or Crowns.built(w, x) != ""))[0] # .crown: in a capital, where it goes uphill
	w.s.truces.erase(Realms.pair(0, 1))
	Tale.rec(w).erase("quiet")
	for a in w.s.armies.filter(func(x): return x.nation == 1 - t.owner and not x.has("patrol")).slice(0, 1):
		a.merge({"target": t.id, "state": "siege", "order": "attack", "pos": t.pos + World.camp_offset(t), "men": 700.0, "supply": 80.0}, true)
		t.garrison = World.CAP[type] * 0.8
		works(t, "ready")
		w.start_assault(a)
	var b: Dictionary = w.battle(t.battle)
	fd.place_player(t.pos + b.from * (World.radius(t) + (30.0 if me == 0 else -14.0)))
	await wait(0.2)
	fd.join_siege(b.id)
	var L: LiveBattle = fd.live
	await wait(1.0)
	var sf: StreetFight = fd.streetfight
	assert(sf.at.is_empty())
	b["phase"] = 2
	L._set_front()
	await wait(0.6)
	print("quarters ", sf.at.keys(), " guards ", sf.at.values().map(func(q): return q.men.size()), " hold %.2f" % w.hold(b))
	assert(not sf.at.is_empty() and b.wards.size() == sf.at.size())
	var hold := w.hold(b)
	var mood: float = t.get("mood", 0.5)
	var go := func(q: Dictionary, off: float) -> void:
		var out: Vector3 = (q.pos - fd.at(t.pos)).slide(Vector3.UP).normalized() * -off
		fd.player.position = fd.resolve(q.pos + out, 0.5)
		fd.player.position.y = fd.ground(fd.player.position.x, fd.player.position.z)
		fd.player.yaw = atan2(out.x, out.z)
		G.hero.hp = G.hero.st("max_hp")
	var first: String = sf.at.keys()[0]
	if me == 1:
		for i in 80: if not sf.at.values().any(func(q): return q.party): await wait(0.25)
		first = sf.at.keys().filter(func(u): return sf.at[u].party)[0]
	var q: Dictionary = sf.at[first]
	go.call(q, 9.0)
	await wait(0.6)
	await shot("streets-%s-first" % case)
	if me == 1:
		for i in 60: if q.men.any(func(a): return a.position.distance_to(q.pos) > 12.0): await wait(0.25)
		go.call(q, 5.0)
		await wait(0.5)
		await shot("streets-%s-torches" % case)
	for i in 30:
		for a in q.men.duplicate(): if is_instance_valid(a) and not a.dead: fd.hit(fd.player, a, a.max_hp * 0.6, "blade")
		await wait(0.2)
		if q.men.is_empty(): break
	go.call(q, 2.0)
	for i in 40: if b.wards[first].by != me or not b.wards[first].you: await wait(0.25)
	assert(b.wards[first].by == me and b.wards[first].you, "%s" % b.wards)
	go.call(q, 7.0)
	await wait(0.4)
	await shot("streets-%s-ours" % case)
	print("after one: hold %.2f, status %s, marks %s" % [w.hold(b), sf.status(), sf.marks().map(func(m): return m.name)])
	if me == 0: assert(w.hold(b) < hold)
	else: # leave the others to it
		sf._wave = 0.0
		await wait(0.4)
		for o in sf.at.values(): if o.party: for a in o.men: a.position = fd.resolve(o.pos + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4)), 0.5) # the walk has been seen already
		for i in 90: if StreetWar.lost(b) == 0 and not L.ended:
			go.call(q, 2.0)
			L.b.pressure = minf(L.b.pressure, 0.3)
			b.def_men = maxf(b.def_men, b.def0 * 0.8)
			b.atk_men = maxf(b.atk_men, b.atk0 * 0.8)
			await wait(0.25)
		assert(StreetWar.lost(b) == 1, "nothing burned: %s" % [sf.at.values().map(func(x): return [x.party, x.men.size(), x.p])])
		var gone: String = sf.at.keys().filter(func(u): return b.wards[u].by == 0)[0]
		go.call(sf.at[gone], 14.0)
		await wait(0.5)
		await shot("streets-%s-burnt" % case)
	assert(not L.ended)
	L._finish(me == 0)
	await wait(0.4)
	print("in the end: owner %d, liked %s, mood %.2f -> %.2f" % [t.owner, b.wards.keys().map(func(u): return "%s %d" % [u, Quarters.rec(t, u).like]), mood, t.mood])
	assert(Quarters.rec(t, first).like > 5.0 and sf.at.is_empty())
	assert(G.save_game(true) and G.load_game())
	print("streetwar ok")

## Doors, locks and what is behind them: houses-SEED.CASE
func houses() -> void:
	await preload("res://src/tests/house_playtest.gd").new(self).play(int(case.get_slice(".", 0)), case.get_slice(".", 1))
	print("houses ok")
func realms() -> void: await preload("res://src/tests/people_playtest.gd").new(self).realms()
func kethra() -> void: await preload("res://src/tests/people_playtest.gd").new(self).kethra() # the big stairs on the far shore
func nights() -> void: await preload("res://src/tests/people_playtest.gd").new(self).nights() # one of the ten nights
func arts() -> void: await preload("res://src/tests/people_playtest.gd").new(self).arts() # what you bring back from them
