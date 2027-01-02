class_name EnvironmentAudio extends RefCounted
## Signal and world checks. Listening judgments belong in the review desk's notes.

static func _record() -> AudioEffectRecord:
	var rec := AudioEffectRecord.new()
	rec.format = AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(0, rec)
	rec.set_recording_active(true)
	return rec

static func _save(rec: AudioEffectRecord, path: String) -> void:
	rec.set_recording_active(false)
	var clip := rec.get_recording()
	assert(clip.get_length() > 1.0)
	var result := clip.save_to_wav(path)
	assert(result == OK)
	var data := clip.data
	var peak := 0
	for i in range(0, data.size(), 2):
		peak = maxi(peak, absi(data.decode_s16(i)))
	print("mix peak dBFS ", linear_to_db(peak / 32768.0))
	assert(peak > 0 and peak < 32766, "Silent or clipped mix")
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) == rec:
			AudioServer.remove_bus_effect(0, i)
			break

static func battle_mix(t: Node, full := false) -> void:
	G.new_game(22, 0, 1, "knight", "Battle mix")
	t.prepare("knight", 12, 3)
	var city: Dictionary = G.world.s.setts.filter(func(x): return x.owner == 1 and x.type == 2 and x.battle < 0)[0]
	while not Tones.ready():
		Tones.begin()
		await t.wait(0.1)
	if t.case == "night":
		for day in range(26, 226):
			G.world.s.hour = day * 24.0 + 22.0
			if G.world.logistics.weather() == 0 and Country.season(G.world) == 1: break
	var rec := _record()
	if full:
		# Speed up simulation only. Godot mixes the actual real-time sound output.
		Engine.time_scale = 2.5
	await t.besiege(city, 0, 900000 if full else 32000)
	if full:
		Engine.time_scale = 1.0
		await t.wait(3.0)
	if t.case == "night": print("night mix ", G.field.soundscape.level)
	_save(rec, t.out.path_join("siege.wav" if full else "battle.wav"))
	if full:
		assert(city.battle < 0 and G.field.live == null, "The city assault must be resolved")
		print("siege resolved, city owner ", city.owner)

# Staged damage in a real city, so the result does not depend on who wins.
static func breach_mix(t: Node) -> void:
	G.new_game(22, 0, 1, "knight", "Gate audio")
	var w := G.world
	var f := G.field
	var city: Dictionary = w.s.setts.filter(func(x): return x.owner == 1 and x.type == 2 and x.battle < 0)[0]
	var host: Dictionary = w.s.armies.filter(func(a): return a.nation == 0 and not a.has("patrol") and a.state != "fight")[0]
	host.target = city.id
	host.state = "siege"
	host.order = "attack"
	host.men = 600.0
	host.pos = city.pos + World.camp_offset(city)
	t.works(city, "ready")
	w.s.hour = 11.0
	f.place_player(city.pos + Vector2(0, 12))
	await t.wait(1.2)
	var sc: Soundscape = f.soundscape
	sc._listen()
	assert(sc._want.bustle > 0.0)
	var b := w.start_assault(host)
	sc._listen()
	assert(sc._want.bustle == 0.0)
	f.place_player(city.pos + b.from * (World.radius(city) + 40.0))
	while not Tones.ready():
		Tones.begin()
		await t.wait(0.1)
	await t.wait(1.0)
	f.join_siege(b.id)
	assert(f.live != null)
	var r: Ramparts = f.towns[city.id].ramparts
	var q: int = city.siege.front
	sc.heard.clear()
	var rec := _record()
	f.player.veil = 30.0
	f.player.position = f.at(f.flat(r.town._org + r.doors[q].pos + r.doors[q].dir * 4.0))
	# Let the camera settle and the opening horn decay before the first blow.
	await t.wait(2.2)
	b.phase = 1
	r.refresh(true)
	assert(r.doors[q].shut)
	r._gates(f.live)
	await t.wait(1.1)
	city.fort.gates[q] = Ramparts.BREACH
	r.refresh()
	r.refresh()
	await t.wait(2.6)
	f.player.position = f.at(f.flat(r.town._org + r.spans[q].pos + r.spans[q].dir * 5.0))
	city.fort.walls[q] = 0.0
	r.refresh()
	r.refresh()
	await t.wait(4.6)
	_save(rec, t.out.path_join("breach.wav"))
	print("fortification sounds ", sc.heard)
	assert("gate_hit" in sc.heard and sc.heard.count("gate_break") == 1 and sc.heard.count("wall_fall") == 1)

static func arrows(t: Node) -> void:
	G.new_game(77, 0, 1, "ranger", "Arrow audio")
	var f := G.field
	var p: Player = f.player
	while not Tones.ready():
		Tones.begin()
		await t.wait(0.1)
	await t.wait(1.0)
	var sc: Soundscape = f.soundscape
	sc.heard.clear()
	var rec := _record()
	p.using_bow = true
	p.show_gear()
	p.pitch = -0.45
	p.script_input = {"attack": true}
	await t.wait(1.4)
	p.script_input = {"none": true}
	await t.wait(1.2)
	assert(sc.heard.count("bow_draw") == 1 and not sc._string.playing)
	assert("arrow_pass" not in sc.heard)
	var archer: Actor = f.spawn("militia", p.side, p.position + Vector3.RIGHT * 8.0)
	archer.calm = true
	for offset in [1.6, 5.0, -1.6]:
		var from := p.chest() + Vector3(-2.0, 0.5, offset)
		f.shoot(archer, from, Vector3(30, -3, 0), 1.0, {"skill":"archery"}, "arrow")
		await t.wait(1.3)
	_save(rec, t.out.path_join("arrows.wav"))
	print("arrow cues ", sc.heard)
	assert(sc.heard.count("arrow_pass") == 2 and "arrow_land" in sc.heard)

static func caravan_mix(t: Node) -> void:
	G.new_game(77, 0, 1, "knight", "Caravan mix")
	var f := G.field
	var w := G.world
	for nation in w.s.nations: nation.think = INF
	for army in w.s.armies: w._idle(army, 500.0)
	w.s.caravans.clear()
	var bridge: Dictionary = w.land.bridges.filter(func(q): return w.s.setts[q.edge.x].owner == 0 and w.s.setts[q.edge.y].owner == 0)[0]
	var farm: Dictionary = w.s.setts[bridge.edge.x]
	var dest: Dictionary = w.s.setts[bridge.edge.y]
	farm.food = 115.0
	dest.food = 15.0
	f.place_player(farm.pos)
	while not Tones.ready():
		Tones.begin()
		await t.wait(0.1)
	var rec := _record()
	var c := w.logistics._send(farm, dest.id, "trade", [farm.id, dest.id])
	assert(not c.is_empty())
	var audible := 0
	# Advance the entire road in small increments while following the actual wagon.
	var hours: float = farm.pos.distance_to(dest.pos) * Country.toll(w, farm.id, dest.id, true) / (53.65 * w.pace() * w.logistics.road_factor(true))
	for i in 360:
		if w.logistics.convoy(c.id).is_empty(): break
		f.player.position = f.at(c.pos + Vector2(2, 0))
		f.player.veil = 5.0
		if f.soundscape.level.get("cart", 0.0) > 0.01: audible += 1
		if i % 60 == 0: print("road ", i, " progress ", c.progress, " wheels ", f.soundscape.level.get("cart"))
		w.logistics.move(hours / 300.0, c.pos)
		await t.wait(0.05)
	await t.wait(2.0)
	_save(rec, t.out.path_join("caravan.wav"))
	print("audible checks ", audible, " food ", dest.food, " arrival level ", f.soundscape.level.get("cart"))
	assert(w.logistics.convoy(c.id).is_empty() and dest.food > 40.0 and audible > 180)
	assert(f.soundscape.level.get("cart", 0.0) < 0.01)

static func assets() -> void:
	Tones.begin()
	Tones.finish()
	print("audio synthesis complete, checking imported candidates")
	var classic := Tones.made.duplicate()
	var sources := Tones.sources.duplicate()
	for cue: String in Tones.FIELD_RECORDINGS:
		assert(Tones.sources[cue] == Tones.FIELD_RECORDINGS[cue])
	assert(Tones.sources.wind == "synthesized")
	assert(Tones.sources.rain == Tones.FIELD_RECORDINGS.rain)
	assert(Tones.pitch("cascade") == 0.69)
	for key: String in Tones.LOOPS:
		assert(Tones.made[key].loop_mode == AudioStreamWAV.LOOP_FORWARD)
	var wind: AudioStreamWAV = Tones.made.wind
	Tones.apply_recordings({"wind": "res://assets/audio/absent-test-recording.wav", "river": "res://src/gfx/tones.gd"})
	assert(Tones.made.wind == wind and Tones.made.river == classic.river)
	assert(Tones.fallback.size() == 2, "Missing or incompatible recordings must leave the working sound intact")
	Tones.fallback.clear()
	for key: String in Tones.BOOT_STEPS:
		assert(Tones.variants[key].size() == 3 and Tones.sources[key] == Tones.BOOT_STEPS[key][0])
	var broken: Array = Tones.BOOT_STEPS.step_grass.duplicate()
	broken[1] = "res://assets/audio/missing-step.wav"
	Tones.apply_steps({"step_grass": broken})
	assert(not Tones.variants.has("step_grass") and Tones.made.step_grass == Tones.synthetic_steps.step_grass)
	assert(Tones.variants.has("step_wood") and Tones.fallback.has("step_grass"))
	Tones.apply_steps(Tones.BOOT_STEPS)
	Tones.apply_candidates()
	assert(Tones.fallback.is_empty())
	assert(Tones.pitch("cascade") == 1.0)
	for key: String in Tones.CANDIDATE_RECORDINGS:
		var path: String = Tones.CANDIDATE_RECORDINGS[key]
		assert(Tones.sources[key] == path)
		var clip: AudioStreamWAV = Tones.made[key]
		assert(clip.mix_rate == 48000 and not clip.stereo and clip.format == AudioStreamWAV.FORMAT_16_BITS)
		assert(is_equal_approx(clip.get_length(), 25.0))
		assert(clip.loop_end == clip.data.size() / 2 and clip.loop_begin == 0)
		var imported: AudioStreamWAV = load(path)
		assert(imported.loop_mode == AudioStreamWAV.LOOP_DISABLED, "The shared imported resource must stay unchanged")
		var peak := 0.0
		var energy := 0.0
		var data: PackedByteArray = clip.data
		for i in data.size() / 2:
			var sample := data.decode_s16(i * 2) / 32768.0
			peak = maxf(peak, absf(sample))
			energy += sample * sample
		assert(peak <= 0.502 and energy > 0.0)
		print("candidate %s %.1fs at %d Hz peak %.2f RMS %.5f" % [key, clip.get_length(), clip.mix_rate, peak, sqrt(energy / (data.size() / 2))])
	for key: String in Tones.BOOT_STEPS:
		assert(Tones.variants[key].size() == 3)
		for clip: AudioStreamWAV in Tones.variants[key]:
			assert(clip.format == AudioStreamWAV.FORMAT_16_BITS and not clip.stereo and clip.mix_rate == 48000)
			assert(clip.loop_mode == AudioStreamWAV.LOOP_DISABLED and clip.get_length() > 0.05 and clip.get_length() <= 0.9)
		print("candidate %s has three distinct footstep files" % key)
	Tones.made = classic
	Tones.sources = sources
	print("audio assets ok, originals retained, candidates actually loaded, invalid assets kept working fallbacks")

static func world(t: Node, map_seed: int) -> void:
	assert(DisplayServer.get_name() != "headless", "Use a renderer so the real soundscape ticks")
	Tones.begin()
	while not Tones.ready(): await t.wait(0.05)
	G.new_game(map_seed, 0, 1, "ranger", "Audio test")
	var f := G.field
	var w := G.world
	for army in w.s.armies: w._idle(army, 900.0)
	w.s.hour = 26.0 * 24.0 + 12.0
	await t.wait(0.4)
	var sc: Soundscape = f.soundscape
	assert(not f.waterfalls.drops.is_empty())
	var drop: Dictionary = f.waterfalls.drops[0]
	f.place_player(drop.pos + drop.across * (drop.width + 4.0))
	f.player.set_physics_process(false)
	await t.wait(0.8)
	sc._listen()
	assert(sc._want.cascade > 0.0 and sc._loops.has("cascade"))
	print("seed %d waterfall %s, %d real drops, source %s" % [map_seed, drop.pos, f.waterfalls.drops.size(), Tones.sources.cascade])
	# Keep one generated drop for a controlled comparison at its range boundary.
	var drops: Array = f.waterfalls.drops
	f.waterfalls.drops = [drop]
	var near: Vector2 = drop.pos + drop.across * 70.0
	sc._want.cascade = 0.0
	sc._water(f.at(near), near, 1.0)
	var near_gain: float = sc._want.cascade
	var far: Vector2 = drop.pos + drop.across * 98.0
	sc._want.cascade = 0.0
	sc._water(f.at(far), far, 1.0)
	assert(near_gain > 0.0 and sc._want.cascade < near_gain * 0.03)
	w.s.hour = 84.0 * 24.0
	sc._want.river = 0.0
	sc._want.cascade = 0.0
	sc._water(f.at(near), near, 1.0)
	assert(sc._want.river == 0.0 and sc._want.cascade == 0.0)
	f.waterfalls.drops = drops
	w.s.hour = 26.0 * 24.0 + 12.0
	# A source handoff has two fixed positions and a bounded crossfade.
	var first: Vector3 = f.player.position + Vector3(3, 0, 0)
	sc._place("river", first)
	var old: AudioStreamPlayer3D = sc._loops.river
	old.position = first
	old.play()
	sc.level.river = 0.4
	var next := first + Vector3(45, 0, 0)
	sc._river_spot = next
	sc._place("river", next)
	assert(sc._retiring.river.player == old)
	assert(sc._loops.river != old and sc._loops.river.position == next and old.position == first)
	var offset_before: Vector3 = old.position - f.player.position
	f._recentre(f.flat(f.player.position) + Vector2(320, 160))
	assert((old.position - f.player.position).is_equal_approx(offset_before))
	assert(sc._loops.river.position.is_equal_approx(sc._river_spot))
	await t.wait(1.2)
	assert(not sc._retiring.has("river"))
	# Inaudible cues allocate no player, bursts are bounded, and their randomness is separate.
	sc._update_calls()
	var count := sc._calls.size()
	sc.call_out("bell", f.player.position + Vector3(1000, 0, 0), 1.0, 20.0)
	assert(sc._calls.size() == count)
	seed(18345)
	var expected := randf()
	seed(18345)
	for i in 40: sc.call_out("crow", f.player.position + Vector3(1, 1, 0), 0.05)
	assert(randf() == expected)
	assert(sc._calls.size() <= Soundscape.MAX_CALLS)
	var active_calls := sc._calls.duplicate()
	var old_ambience := Sfx.ambience
	Sfx.ambience = 0.0
	sc.tick(0.05)
	assert(sc._calls.all(func(p): return not p.playing))
	await t.get_tree().process_frame
	assert(active_calls.all(func(p): return not is_instance_valid(p)), "Muted one-shots must release their nodes")
	Sfx.ambience = old_ambience
	# Other effects can precede the shelter filter on an already existing bus.
	var bus := AudioServer.get_bus_index(Soundscape.OUTSIDE)
	AudioServer.add_bus_effect(bus, AudioEffectEQ6.new(), 0)
	var temporary := Soundscape.new(f)
	temporary._set_up_filter()
	assert(temporary._filter == sc._filter)
	AudioServer.remove_bus_effect(bus, 0)
	assert(sc._loops.size() <= Tones.LOOPS.size() + 1 and sc._retiring.size() <= Soundscape.PLACED.size())
	print("environment audio ok on seed %d, range fade, freeze, handoff, origin shift, mute and call budget" % map_seed)

static func walking(t: Node, map_seed: int) -> void:
	G.new_game(map_seed, 0, 1, "ranger", "Walking audio test")
	var f := G.field
	var p: Player = f.player
	for army in f.world.s.armies: f.world._idle(army, 900.0)
	while not Tones.ready():
		Tones.begin()
		await t.wait(0.05)
	# Find a clear straight run in this generated map, including the actual collision checks.
	var home: Vector2 = f.flat(p.position)
	var start := Vector2.INF
	var direction := Vector2.ZERO
	for i in 64:
		var dir := Vector2.from_angle(i * TAU / 64)
		var candidate: Vector2 = home + dir * 85.0
		var clear := true
		for k in range(0, 31, 2):
			var at: Vector3 = f.at(candidate + dir * k)
			if f.in_water(at) or f.resolve(at, p.radius).distance_to(at) > 0.1 or absf(at.y - f.at(candidate).y) > 2.0:
				clear = false
				break
		if clear:
			start = candidate
			direction = dir
			break
	assert(start != Vector2.INF, "A generated map needs one clear thirty metre run")
	var saved_ambience := Sfx.ambience
	Sfx.ambience = 0.0
	var record := AudioEffectRecord.new()
	record.format = AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(0, record)
	var effect_index := AudioServer.get_bus_effect_count(0) - 1
	record.set_recording_active(true)
	var counts := []
	for gait in ["walk", "run", "sprint"]:
		f.place_player(start)
		p.yaw = atan2(-direction.x, -direction.y)
		p.walking = gait == "walk"
		p._phase = 0.0
		p.script_input = {"forward": true, "sprint": gait == "sprint"}
		f.soundscape.heard.clear()
		await t.wait(2.4)
		var steps: Array = f.soundscape.heard.filter(func(x): return x.begins_with("step_"))
		var distance: float = f.flat(p.position).distance_to(start)
		assert(distance > 2.5 and steps.size() == floori(p._phase / PI))
		counts.append(steps.size())
		print("%s moved %.1fm, heard %d contacts, phase expected %d" % [gait, distance, steps.size(), floori(p._phase / PI)])
		p.script_input = {"forward": false}
		await t.wait(0.8)
		f.soundscape.heard.clear()
		await t.wait(0.6)
		assert(f.soundscape.heard.filter(func(x): return x.begins_with("step_")).is_empty())
	assert(counts[0] < counts[1] and counts[1] < counts[2])
	# Zero displacement, airborne motion and riding cannot make boot contacts.
	f.soundscape.heard.clear()
	for i in 8: f.soundscape.footstep(p.position, p._phase - PI, 1.0 / 60)
	p.airborne = true
	f.soundscape.footstep(p.position - Vector3(0.1, 0, 0), p._phase - PI, 1.0 / 60)
	p.airborne = false
	p.set_mounted(true)
	f.soundscape.footstep(p.position - Vector3(0.1, 0, 0), p._phase - PI, 1.0 / 60)
	assert(f.soundscape.heard.is_empty())
	p.set_mounted(false)
	p.script_input = {"forward": false}
	if not f.land.bridges.is_empty():
		var bridge: Dictionary = f.land.bridges[0]
		assert(f.soundscape.footing(f.scene(bridge.pos, bridge.height)) == "wood")
	for key: String in Tones.BOOT_STEPS:
		var last := -1
		for i in 12:
			Sfx.play(key, 0.0, 0.3)
			assert(Sfx._last_take[key] != last)
			last = Sfx._last_take[key]
	record.set_recording_active(false)
	if t.out != "": record.get_recording().save_to_wav(t.out.path_join("walking-%d-%s.wav" % [map_seed, "candidate" if "--audio-candidates" in OS.get_cmdline_user_args() else "current"]))
	Sfx.ambience = saved_ambience
	if "--field-mix" in OS.get_cmdline_user_args() and t.out != "":
		var town: Dictionary = f.world.s.setts.filter(func(q): return q.type > 0)[0]
		f.world.s.hour = 11.0
		f.place_player(town.pos + Vector2(0, 12))
		await t.wait(1.5)
		record.set_recording_active(true)
		await t.wait(2.0)
		var probe := Soundscape.new(f)
		var cart := Node3D.new()
		cart.position = p.position + Vector3(3, 0, 0)
		cart.set_meta("gone", 0.0)
		probe._wagon_sound(0.1, {1: cart})
		assert(probe._want.cart == 0.0)
		cart.set_meta("gone", 0.3)
		probe._wagon_sound(0.1, {1: cart})
		assert(probe._want.cart > 0.0)
		var wheel: AudioStreamPlayer3D = probe._loops.cart
		wheel.volume_db = linear_to_db(probe._want.cart * Sfx.volume * Sfx.ambience)
		wheel.play()
		await t.wait(3.0)
		probe._wagon_sound(0.1, {1: cart})
		assert(probe._want.cart == 0.0)
		wheel.queue_free()
		cart.free()
		for cue in ["swing", "hit", "clang", "hurt", "step_snow", "step_water", "hoof_stone"]:
			Sfx.play(cue)
			await t.wait(0.6)
		for bird in ["finch", "lark", "thrush"]:
			f.soundscape.call_out(bird, p.position + Vector3(2, 2, 0))
			await t.wait(1.7)
		record.set_recording_active(false)
		record.get_recording().save_to_wav(t.out.path_join("field.wav"))
	AudioServer.remove_bus_effect(0, effect_index)
	print("walking audio ok on seed %d, gait contacts, idle, blocked, airborne, mounted, bridge surface and variation checks" % map_seed)
