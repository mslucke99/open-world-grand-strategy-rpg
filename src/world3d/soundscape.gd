class_name Soundscape extends RefCounted
## What you can hear from where you stand. It listens to the same hour, season, weather and country that everything else is drawn from.
var f: Node3D
var level := {}              # name -> how loud it is now, before the player's own volume
var heard: Array = []        # the last few single sounds, for the tests
var _loops := {}             # name -> AudioStreamPlayer or AudioStreamPlayer3D
var _retiring := {}          # one fading previous source per placed loop
var _calls: Array[AudioStreamPlayer3D] = []
var _rng := RandomNumberGenerator.new()
var _want := {}
var _wait := 0.0
var _next := 3.0             # seconds until the next bird
var _tink := 2.0
var _tolls := 0
var _toll := 0.0
var _hour := -1
var _next_crowd_hit := 0
var _next_player_hit := 0
var _hoof := 0.0
var _cart_contact := 0.0
var _drawing := false
var _string: AudioStreamPlayer
var _next_pass := 0
var _next_land := 0
var _river_spot := Vector3.ZERO
var _falls_spot := Vector3.ZERO
var _fire_spot := Vector3.ZERO
var _cover := 0.0
var _want_cover := 0.0
var _filter: AudioEffectLowPassFilter
const OUTSIDE := &"Outdoor Ambience"
const PLACED := ["river", "cascade", "fire", "cart"] # these come from somewhere
const MAX_CALLS := 16

func _init(field: Node3D) -> void:
	f = field
	_rng.randomize()

func shift(d: Vector3) -> void:
	if _loops.has("river"): _river_spot += d
	if _loops.has("cascade"): _falls_spot += d
	if _loops.has("fire"): _fire_spot += d

func tick(dt: float) -> void:
	if DisplayServer.get_name() == "headless": return
	if not Tones.ready():
		Tones.begin()
		return
	_bow_draw()
	if _filter == null: _set_up_filter()
	_wait -= dt
	if _wait <= 0.0:
		_wait = 0.5
		_listen()
	if _loops.has("river"):
		_loops.river.position = _loops.river.position.lerp(_river_spot, 1.0 - exp(-dt * 5.0))
	if _loops.has("cascade"):
		_loops.cascade.position = _loops.cascade.position.lerp(_falls_spot, 1.0 - exp(-dt * 5.0))
	if _loops.has("fire"):
		_loops.fire.position = _loops.fire.position.lerp(_fire_spot, 1.0 - exp(-dt * 5.0))
	_wagon_sound(dt, f._wagons)
	_update_calls()
	for nm: String in _retiring.keys():
		var old: Dictionary = _retiring[nm]
		old.level = move_toward(old.level, 0.0, dt * 0.55)
		var gain: float = old.level * Sfx.volume * Sfx.ambience
		if gain < 0.004:
			old.player.stop()
			old.player.queue_free()
			_retiring.erase(nm)
		else: old.player.volume_db = linear_to_db(gain)
	_cover = move_toward(_cover, _want_cover, dt * 4.0)
	_filter.cutoff_hz = lerpf(20500.0, 1100.0, _cover)
	for nm: String in _want:
		var now: float = move_toward(level.get(nm, 0.0), _want[nm], dt * 0.55)
		level[nm] = now
		var p: Node = _loops.get(nm)
		var gain := now * Sfx.volume * Sfx.ambience
		if gain < 0.004:
			if p and p.playing: p.stop()
			continue
		if p == null: p = _loop(nm)
		p.volume_db = linear_to_db(gain)
		if not p.playing: p.play(_rng.randf() * p.stream.get_length())
	_voices(dt)
	if f.player.mounted: _hooves(dt)

func _loop(nm: String) -> Node:
	var p: Node = AudioStreamPlayer3D.new() if nm in PLACED else AudioStreamPlayer.new()
	if nm in PLACED:
		p.unit_size = 5.0
		p.max_distance = 70.0
	if nm == "cart": p.unit_size = 8.0
	if nm == "cascade":
		p.unit_size = 11.0
		p.max_distance = 105.0
		p.pitch_scale = Tones.pitch(nm)
	p.stream = Tones.made[{"tavern": "bustle"}.get(nm, nm)]
	if nm not in ["deep", "fire", "tavern"]: p.bus = OUTSIDE
	f.add_child(p)
	_loops[nm] = p
	return p

## A distant replacement fades in at its real position. It never sweeps through the intervening country.
func _place(nm: String, at: Vector3) -> void:
	var p: Node = _loops.get(nm)
	if p != null and p.playing and p.position.distance_squared_to(at) > 24.0 ** 2 and level.get(nm, 0.0) > 0.004:
		if _retiring.has(nm):
			_retiring[nm].player.stop()
			_retiring[nm].player.queue_free()
		_retiring[nm] = {"player": p, "level": level[nm]}
		_loops.erase(nm)
		level[nm] = 0.0
		p = null
	if p == null:
		p = _loop(nm)
		p.position = at
	elif not p.playing: p.position = at

func _set_up_filter() -> void:
	var index := AudioServer.get_bus_index(OUTSIDE)
	if index < 0:
		AudioServer.add_bus()
		index = AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, OUTSIDE)
	for i in AudioServer.get_bus_effect_count(index):
		var effect := AudioServer.get_bus_effect(index, i)
		if effect is AudioEffectLowPassFilter:
			_filter = effect
			return
	_filter = AudioEffectLowPassFilter.new()
	AudioServer.add_bus_effect(index, _filter)

func _listen() -> void:
	for nm: String in Tones.LOOPS: _want[nm] = 0.0
	_want.cascade = 0.0
	_want.tavern = 0.0
	var me: Vector3 = f.player.position
	if f.dungeon:
		_want_cover = 1.0
		_want.deep = 0.0 if f.dungeon.indoors else 0.55
		_fires(me)
		return
	var w: World = f.world
	var at: Vector2 = f.flat(me)
	var h: float = f.land.ground(at.x, at.y)
	var biome: int = f.land.biome(at.x, at.y, h)
	var hour := fmod(w.s.hour, 24.0)
	var s := Flora.season(Country.day(w) / Country.YEAR)
	var sky: int = w.logistics.weather()
	var room: Dictionary = f.room_at(me)
	_want_cover = 0.0 if room.is_empty() else smoothstep(0.0, 3.0, me.distance_to(room.dout))
	var out := lerpf(1.0, 0.36, _want_cover)
	if room.get("id", "").ends_with("tavern"):
		_want.tavern = (0.12 + 0.16 * smoothstep(15.0, 19.0, hour)) * smoothstep(7.0, 9.0, hour) * (1.0 - smoothstep(23.0, 24.0, hour))
	var high := clampf((h - 25.0) / 90.0, 0.0, 1.0)
	_want.wind = ([0.10, 0.20, 0.05, 0.50][sky] + high * 0.35 + (0.08 if biome in [Land.Biome.MOOR, Land.Biome.COAST, Land.Biome.SNOW] else 0.0)) * out
	if sky in [1, 3] and s.snow < 0.5 and biome != Land.Biome.SNOW: _want.rain = (0.32 if sky == 1 else 0.55) * (0.45 if room else 1.0)
	if s.snow < 0.3 and s.autumn < 0.8 and (hour > 19.0 or hour < 4.5) and sky in [0, 2] and biome in [Land.Biome.MEADOW, Land.Biome.WOODLAND, Land.Biome.MARSH, Land.Biome.MOOR]: _want.crickets = 0.16 * out
	_water(me, at, out)
	_fires(me)
	for sid in f.towns:
		var t: Town = f.towns[sid]
		var far := Vector2(t.position.x - me.x, t.position.z - me.z).length()
		var rad := maxf(t.wall_r, 40.0)
		var awake := smoothstep(5.5, 8.0, hour) * (1.0 - smoothstep(18.5, 21.0, hour))
		# Only the settlement actually under attack loses its market.
		if w.s.setts[sid].battle >= 0:
			if not room.is_empty() and room in t.rooms: _want.tavern = 0.0
			continue
		var size: int = w.s.setts[sid].type
		_want.bustle = maxf(_want.bustle, (0.10 + size * 0.05) * awake * out * (0.4 if sky == 3 else 1.0) * (1.0 - smoothstep(rad * 0.35, rad * 1.1, far)))
	if f.in_danger or f.live:
		var fighting := 0
		for a in f.actors: if not a.dead and a.target != null and a.position.distance_squared_to(me) < 8100.0: fighting += 1
		var crowd := clampf((fighting - 8) / 60.0, 0.0, 1.0)
		_want.fray = crowd * 0.5
		# Preserve weather and night cues, but leave space for nearby combat.
		var busy := smoothstep(0.0, 0.55, crowd)
		_want.crickets *= lerpf(1.0, 0.18, busy)
		_want.rain *= lerpf(1.0, 0.68, busy)
		_want.wind *= lerpf(1.0, 0.72, busy)

func _water(me: Vector3, at: Vector2, out: float) -> void:
	var by_sea := 0.0
	for i in 24: # look round for the shore
		var dir := Vector2.from_angle(i * TAU / 8.0)
		var r := [10.0, 36.0, 95.0][i / 8] as float
		var p: Vector2 = at + dir * r
		if f.land.river_at(p, 3.0).is_empty() and f.land.ground(p.x, p.y) < -0.5: by_sea = maxf(by_sea, 1.0 - r / 130.0)
	_want.surf = by_sea * 0.42 * out
	var river: Dictionary = f.land.river_at(at, 60.0)
	if not river.is_empty() and not Country.frozen(f.world):
		var center: Vector2 = river.point
		var offset := at - center
		var spot := center + offset.limit_length(river.width)
		var water_level: float = river.level + f.world.s.water[river.river] * Land.RISE
		_want.river = 0.75 * out * (1.0 - smoothstep(40.0, 60.0, at.distance_to(spot)))
		_river_spot = f.scene(spot, water_level)
		_place("river", _river_spot)
	if Country.frozen(f.world): return
	var falls: Dictionary = f.waterfalls.nearest(at, 100.0)
	if falls.is_empty(): return
	_want.cascade = (0.26 + f.world.s.water[falls.river] * 0.22) * out * (1.0 - smoothstep(70.0, 100.0, at.distance_to(falls.pos)))
	_falls_spot = f.scene(falls.pos, falls.height + f.world.s.water[falls.river] * Land.RISE)
	_place("cascade", _falls_spot)

func _fires(me: Vector3) -> void:
	var best := 400.0
	var spot := Vector3.ZERO
	for n: Node3D in f.get_tree().get_nodes_in_group("fires"):
		if not n.is_visible_in_tree(): continue
		var d := n.global_position.distance_squared_to(me)
		if d < best:
			best = d
			spot = n.global_position
	if best < 400.0:
		_want.fire = 0.55 * (1.0 - smoothstep(12.0, 20.0, sqrt(best)))
		_fire_spot = spot
		_place("fire", spot)

## One sound from one place.
func call_out(nm: String, at: Vector3, loud := 1.0, reach := 120.0, effect := false) -> void:
	var gain := loud * Sfx.volume * (1.0 if effect else Sfx.ambience)
	if gain < 0.004 or not Tones.made.has(nm) or reach <= 0.0 or at.distance_squared_to(f.player.position) > reach * reach: return
	_update_calls()
	if _calls.size() >= MAX_CALLS:
		var oldest := _calls.pop_front() as AudioStreamPlayer3D
		oldest.stop()
		oldest.queue_free()
	_note(nm)
	var p := AudioStreamPlayer3D.new()
	p.stream = Tones.made[nm]
	p.position = at
	p.unit_size = 12.0
	p.max_distance = reach
	p.pitch_scale = _rng.randf_range(0.93, 1.07) if nm != "bell" else 1.0
	p.volume_db = linear_to_db(gain)
	p.set_meta("gain", loud)
	p.set_meta("effect", effect)
	if not effect and nm != "drip": p.bus = OUTSIDE
	p.finished.connect(p.queue_free)
	f.add_child(p)
	_calls.append(p)
	p.play()

func _update_calls() -> void:
	var active: Array[AudioStreamPlayer3D] = []
	for p in _calls:
		if not is_instance_valid(p) or p.is_queued_for_deletion(): continue
		var gain: float = p.get_meta("gain") * Sfx.volume * (1.0 if p.get_meta("effect") else Sfx.ambience)
		if gain < 0.004 or not p.playing:
			p.stop()
			p.queue_free()
			continue
		p.volume_db = linear_to_db(gain)
		active.append(p)
	_calls = active

func _voices(dt: float) -> void:
	var me: Vector3 = f.player.position
	_next -= dt
	if f.dungeon:
		if _next <= 0.0 and not f.dungeon.indoors:
			_next = _rng.randf_range(1.5, 6.0)
			call_out("drip", me + Vector3(_rng.randf_range(-12, 12), 2, _rng.randf_range(-12, 12)), 0.4, 50.0)
		return
	var w: World = f.world
	var hour := fmod(w.s.hour, 24.0)
	_bells(dt, me, int(hour))
	_tink -= dt
	if _tink <= 0.0:
		_tink = _rng.randf_range(0.42, 0.55) if _rng.randf() < 0.8 else _rng.randf_range(3.0, 8.0) # a few blows, then the iron goes back in the fire
		if hour > 8.0 and hour < 17.5 and not f.live:
			for sid in f.towns:
				if w.s.setts[sid].battle < 0 and w.s.setts[sid].type > 0 and f.towns[sid].position.distance_to(me) < 110.0: call_out("anvil", f.towns[sid].position + Vector3(14, 1, -9), 0.22, 90.0)
	if _next > 0.0: return
	var at: Vector2 = f.flat(me)
	var biome: int = f.land.biome(at.x, at.y, f.land.ground(at.x, at.y))
	var year := Country.day(w) / Country.YEAR
	var sky: int = w.logistics.weather()
	var cold: bool = Flora.season(year).snow > 0.4
	_next = _rng.randf_range(4.0, 11.0) if not (hour > 4.5 and hour < 8.0) else _rng.randf_range(1.2, 4.0) # they are loudest at first light
	if sky == 3 or f.live or f.in_danger or f.in_room(me): return
	var by_day := hour > 4.8 and hour < 19.5
	var who := ""
	match biome:
		Land.Biome.COAST, Land.Biome.WATER: who = "gull" if by_day else ""
		Land.Biome.HIGHLAND, Land.Biome.SNOW: who = "crow" if by_day and _rng.randf() < 0.4 else ""
		Land.Biome.MOOR: who = ("crow" if cold or _rng.randf() < 0.3 else "lark") if by_day else ""
		Land.Biome.WOODLAND: who = ("crow" if cold else ["thrush", "finch", "cuckoo", "finch"][_rng.randi_range(0, 3)]) if by_day else "owl"
		_: who = ("crow" if cold else ["lark", "finch", "thrush"][_rng.randi_range(0, 2)]) if by_day else ("owl" if _rng.randf() < 0.3 else "")
	if who == "cuckoo" and (year < 0.02 or year > 0.45): who = "thrush"
	var field_: Vector3 = f.sparks.fallen(me) if by_day else Vector3.INF
	if field_ != Vector3.INF:
		_next = _rng.randf_range(1.5, 4.0)
		call_out("crow", field_ + Vector3(_rng.randf_range(-20, 20), 12, _rng.randf_range(-20, 20)), 0.4)
		return
	if who == "" or (cold and _rng.randf() < 0.5) or (sky == 1 and _rng.randf() < 0.75): return
	var dir := Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(12.0, 42.0)
	call_out(who, me + Vector3(dir.x, _rng.randf_range(5.0, 14.0), dir.y), {"owl": 0.5, "crow": 0.35, "gull": 0.4, "cuckoo": 0.4}.get(who, 0.26))

func _bells(dt: float, me: Vector3, hour: int) -> void:
	if hour != _hour:
		if _hour >= 0 and hour in [6, 12, 18]: _tolls = {6: 3, 12: 6, 18: 4}[hour]
		_hour = hour
	if _tolls <= 0: return
	_toll -= dt
	if _toll > 0.0: return
	_toll = 1.9
	_tolls -= 1
	for sid in f.towns:
		if f.world.s.setts[sid].type > 0 and f.towns[sid].position.distance_to(me) < 420.0: call_out("bell", f.towns[sid].position + Vector3.UP * 16.0, 0.8, 500.0)

# Use actual wheel travel. Only the nearest moving wagon gets a voice.
func _wagon_sound(dt: float, wagons: Dictionary) -> void:
	_want.cart = 0.0
	if f.dungeon or dt <= 0.0: return
	var nearest := 55.0
	var source: Node3D
	var speed := 0.0
	for wagon: Node3D in wagons.values():
		var gone: float = wagon.get_meta("gone")
		var travel: float = gone - wagon.get_meta("last_audio_distance", gone)
		wagon.set_meta("last_audio_distance", gone)
		var distance := wagon.position.distance_to(f.player.position)
		if travel < dt * 0.12 or distance >= nearest: continue
		nearest = distance
		source = wagon
		speed = travel / dt
		_want.cart = 0.56 * smoothstep(0.1, 1.4, speed) * (1.0 - smoothstep(28.0, 55.0, nearest))
	if source and _want.cart > 0.004:
		_place("cart", source.position)
		_loops.cart.position = source.position
		# Follow the draught horse, with a cadence ceiling during accelerated travel.
		_cart_contact -= dt * minf(speed, 4.0)
		if _cart_contact <= 0.0 and nearest < 32.0:
			_cart_contact = 1.12
			var surface := footing(source.position)
			var cue := "step_wood" if surface == "wood" else "hoof_stone" if surface == "stone" else "hoof"
			call_out(cue, source.position - source.basis.z * 2.5, 0.45, 34.0)

# Keep direct feedback independent of the surrounding melee. A sweeping
# attack can wound many units in a single frame but needs one impact.
func impact(distance: float, by_player: bool) -> void:
	if distance >= 30.0: return
	var now := Time.get_ticks_msec()
	if by_player:
		if now < _next_player_hit: return
		_next_player_hit = now + 145
		_next_crowd_hit = now + 165
		Sfx.play("hit", distance, 0.72)
	elif now >= _next_crowd_hit:
		_next_crowd_hit = now + _rng.randi_range(175, 330)
		Sfx.play("hit", distance, _rng.randf_range(0.24, 0.45))

func _bow_draw() -> void:
	var p: Player = f.player
	var pulling := p.using_bow and p.draw > 0.0 and not p.dead and not p.disabled()
	if _string and (not pulling or Sfx.volume <= 0.01): _string.stop()
	if pulling and not _drawing and Sfx.volume > 0.01:
		if not _string:
			_string = AudioStreamPlayer.new()
			_string.stream = Tones.made.bow_draw
			f.add_child(_string)
		_string.pitch_scale = clampf(p.aspd(), 0.85, 1.4)
		_string.volume_db = linear_to_db(Sfx.volume)
		_string.play()
		_note("bow_draw")
	_drawing = pulling

func _note(cue: String) -> void:
	heard.append(cue)
	if heard.size() > 60: heard.pop_front()

# Test the segment crossing the listener, even if a fast arrow spans several metres.
func arrow_pass(shot: Dictionary, a: Vector3, b: Vector3) -> void:
	var ear: Vector3 = f.player.chest() + Vector3.UP * 0.4
	var dir := b - a
	if dir.dot(ear - a) <= 0.0 or dir.dot(ear - b) > 0.0: return
	shot.passed = true
	var at := Geometry3D.get_closest_point_to_segment(ear, a, b)
	var now := Time.get_ticks_msec()
	if now < _next_pass or at.distance_squared_to(ear) > 12.25: return
	_next_pass = now + 220
	call_out("arrow_pass", at, 1.2, 12.0, true)

func arrow_land(at: Vector3) -> void:
	var now := Time.get_ticks_msec()
	if now < _next_land or at.distance_squared_to(f.player.position) > 34.0 ** 2: return
	_next_land = now + 90
	call_out("arrow_land", at, 1.15, 34.0, true)

func _hooves(dt: float) -> void:
	var going := Vector2(f.player.vel.x, f.player.vel.z).length()
	if going < 1.0 or f.player.airborne: return
	_hoof -= dt * (1.3 + going * 0.30)
	if _hoof > 0.0: return
	_hoof += 0.86 if going < 6.0 else 0.73
	var under := footing(f.player.position)
	Sfx.play("hoof", 0.0, 0.52 if under == "stone" else 0.85)
	if under in ["snow", "water", "wood"]:
		Sfx.play("step_" + under, 0.0, 0.6)
	else:
		Sfx.play("hoof_stone", 0.0, 0.92 if under == "stone" else 0.29)

## The current procedural walk has one contact per half cycle. Use real displacement so a blocked step stays quiet.
func footstep(from: Vector3, previous_phase: float, dt: float) -> void:
	var p: Player = f.player
	if dt <= 0.0 or p.mounted or p.airborne or p.dodge_t > 0.0: return
	var distance := Vector2(p.position.x - from.x, p.position.z - from.z).length()
	var speed := distance / dt
	if speed < 0.2 or speed > 30.0 or distance > 3.0: return
	if floori(p._phase / PI) <= floori(previous_phase / PI): return
	var cue := "step_" + footing(p.position)
	var gain := lerpf(0.42, 0.85, smoothstep(1.2, 8.0, speed))
	Sfx.play(cue, 0.0, gain)
	_note(cue)

func footing(p: Vector3) -> String:
	if f.dungeon: return "wood" if f.dungeon.indoors and f.dungeon.isle(p) != HousePlan.CELLAR else "stone"
	if f.in_room(p): return "wood"
	var at: Vector2 = f.flat(p)
	if f.land.bridge_height(at) > -INF or f.landmarks.deck(at) > -INF: return "wood"
	if f.in_water(p): return "water"
	if f._paved(p.x, p.z): return "stone"
	if Flora.season(Country.day(f.world) / Country.YEAR).snow > 0.5 or f.land.biome_at(at.x, at.y) == Land.Biome.SNOW: return "snow"
	return "grass"
