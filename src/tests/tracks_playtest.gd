extends RefCounted

static func run(test: Node) -> void:
	G.new_game(77, 0, 1, "ranger", "Tracker")
	var f := G.field
	var w := G.world
	for nation in w.s.nations: nation.think = INF
	var current_hour: float = w.s.hour
	for hour in [0.0, 17.9, 18.0, 575.9, 576.0, 2304.0]:
		w.s.hour = hour
		var roll := posmod(hash([w.s.seed, floori(hour / 18.0), "weather"]), 10)
		var table: Array = Country.SKIES[Country.season(w)]
		var expected := 3
		for i in 3:
			if roll < table[i]:
				expected = i
				break
		assert(w.logistics.weather_at(hour) == expected and w.logistics.weather() == expected)
	w.s.hour = current_hour
	var born: float = w.s.get("born", 0.0)
	w.s["born"] = 0.3
	var boundary := 576.0 - 0.3 * 24.0
	var weights := [1.0, 1.8, 1.0, 3.0]
	var expected_wear: float = (weights[w.logistics.weather_at(boundary - 0.25)] + weights[w.logistics.weather_at(boundary + 0.25)]) * 0.5
	assert(is_equal_approx(TrailSigns.weather_wear(w, boundary - 0.5, boundary + 0.5), expected_wear))
	w.s["born"] = born
	var clear := -1.0
	var storm := -1.0
	for window in 300:
		var hour := window * 18.0 + 1.0
		if w.logistics.weather_at(hour) == 0: clear = hour
		if w.logistics.weather_at(hour) == 3 and w.logistics.weather_at(hour + 12.9) == 3: storm = hour
		if clear >= 0.0 and storm >= 0.0: break
	assert(clear >= 0.0 and storm >= 0.0)
	assert(is_equal_approx(TrailSigns.weather_wear(w, clear, clear + 1.0), 1.0))
	assert(is_equal_approx(TrailSigns.weather_wear(w, storm, storm + 1.0), 3.0))
	assert(TrailSigns.expired(w, {"h": storm}, storm + 13.0))
	var start := Vector2.INF
	var finish := Vector2.INF
	for i in 1200:
		var p: Vector2 = Vector2.from_angle(i * 2.4) * (200.0 + (i % 35) * 26.0) + f.flat(f.player.position)
		var next: Vector2 = p + Vector2(52, 0)
		if absf(next.x) > f.land.hx - 100 or absf(next.y) > f.land.hz - 100: continue
		var wagon_end: Vector2 = next + Vector2(0, 5)
		if [next, wagon_end].any(func(q): return f.land.ground(q.x, q.y) < 1.0 or not f.land.river_at(q, 2.0).is_empty() or f.land.bridge_height(q) > -INF): continue
		if w.s.setts.any(func(t): return t.pos.distance_squared_to(next) < (World.radius(t) + 30.0) ** 2): continue
		start = p
		finish = next
		break
	assert(start != Vector2.INF)
	f.place_player(start)
	var armies: Array = w.s.armies
	var caravans: Array = w.s.caravans
	var host: Dictionary = armies[0].duplicate(true)
	host.state = "march"
	host.pos = start
	host.men = 450.0
	var wagon := {"id": 998877, "pos": start + Vector2(0, 5)}
	w.s.armies = [host]
	w.s.caravans = [wagon]
	f.trail_signs.wait = 0.0
	f.trail_signs.tick(0.1)
	host.pos = finish
	wagon.pos = finish + Vector2(0, 5)
	w.s.hour += 1.0
	f.trail_signs.wait = 0.0
	f.trail_signs.tick(0.1)
	var signs: Array = w.s.track_signs
	assert(signs.size() == 2 and signs.any(func(q): return q.kind == "host") and signs.any(func(q): return q.kind == "wagon"))
	var mark: Dictionary = signs.filter(func(q): return q.kind == "host")[0]
	assert(mark.pos == finish and mark.dir.dot(Vector2.RIGHT) > 0.99)
	var node: Node3D = f.trail_signs.nodes[mark.id]
	var old_position := node.position
	var old_origin: Vector2 = f.origin
	f._recentre(old_origin + Vector2(160, 0))
	var shift := Vector3(old_origin.x - f.origin.x, 0, old_origin.y - f.origin.y)
	assert(node.position.is_equal_approx(old_position + shift) and mark.pos == finish)
	w.s.armies = armies
	w.s.caravans = caravans
	f.place_player(finish + Vector2(0, 2))
	if test.out != "":
		f.player.yaw = 0.0
		f.player.pitch = -0.35
		await test.wait(0.8)
		await test.shot("tracks")
	var choices: Array = f.trail_signs.spots()
	assert(not choices.is_empty())
	assert(f.interact_spot().get("label", "") == "Examine the tracks")
	var grave := {"id": -5, "pos": f.flat(f.player.position) + Vector2(3, 0), "left": 0.0, "n": 40, "place": "The Last Stand"}
	w.s.get_or_add("graves", []).append(grave)
	f.graves[-5] = {}
	assert(f.interact_spot().get("label", "") == "The Last Stand", "Footprints never take the place of something else")
	f.graves.erase(-5)
	w.s.graves.erase(grave)
	assert(not f.trail_signs.describe(mark).contains("Several hundred"))
	var scout := {"name": "Iona", "spec": "scout"}
	G.hero.h.retinue.append(scout)
	assert(f.trail_signs.describe(mark).contains("Iona") and f.trail_signs.describe(mark).contains("Several hundred"))
	scout["away"] = {"until": w.s.hour + 24.0}
	assert(not f.trail_signs.describe(mark).contains("Several hundred"))
	G.hero.h.retinue.erase(scout)
	var progress: Dictionary = G.hero.h.minor_skills.trailcraft
	var before: int = progress.xp
	f.trail_signs.read(mark)
	var after: int = progress.xp
	f.trail_signs.read(mark)
	assert(after == before + 3 and progress.xp == after and mark.read)
	var another: Dictionary = mark.duplicate(true)
	another.read = false
	f.trail_signs.read(another)
	assert(progress.xp == after, "Following the same host cannot repeatedly train trailcraft")
	var amount := signs.size()
	w.s.armies = [host]
	w.s.caravans = [wagon]
	host.pos += Vector2(60, 0)
	w.s.hour += 4.0
	f.trail_signs.wait = 0.0
	f.trail_signs.tick(0.1)
	assert(signs.size() == amount, "A long time skip must not invent tracks")
	w.s.armies = armies
	w.s.caravans = caravans
	assert(G.save_game(true) and G.load_game())
	w = G.world
	f = G.field
	assert(w.s.track_signs.size() == amount and w.s.track_signs.any(func(q): return q.id == mark.id and q.read))
	w.s.hour += TrailSigns.KEEP_HOURS + 1.0
	f.trail_signs.wait = 0.0
	f.trail_signs.tick(0.1)
	assert(w.s.track_signs.is_empty())
	print("tracks ok: host and wagon evidence, one skill reward, time skip, save, reload and expiry")
