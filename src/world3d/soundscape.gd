class_name Soundscape extends RefCounted
## What you can hear from where you stand. It listens to the same hour, season, weather and country that everything else is drawn from.
var f: Node3D
var level := {}              # name -> how loud it is now, before the player's own volume
var heard: Array = []        # the last few single sounds, for the tests
var hush := 1.0              # once, at noon, everything stops
var _loops := {}             # name -> AudioStreamPlayer or AudioStreamPlayer3D
var _want := {}
var _wait := 0.0
var _next := 3.0             # seconds until the next bird
var _tink := 2.0
var _tolls := 0
var _toll := 0.0
var _hour := -1
var _hoof := 0.0
var _river_spot := Vector3.ZERO
var _falls_spot := Vector3.ZERO
var _cover := 0.0
var _want_cover := 0.0
var _filter: AudioEffectLowPassFilter
const OUTSIDE := &"Outdoor Ambience"
const PLACED := ["river", "cascade", "fire"] # these come from somewhere

func _init(field: Node3D) -> void: f = field

func shift(d: Vector3) -> void:
	if _loops.has("river"): _river_spot += d
	if _loops.has("cascade"): _falls_spot += d

func tick(dt: float) -> void:
	if DisplayServer.get_name() == "headless": return
	if not Tones.ready():
		Tones.begin()
		return
	if _filter == null: _set_up_filter()
	_wait -= dt
	if _wait <= 0.0:
		_wait = 0.5
		_listen()
	if _loops.has("river"):
		_loops.river.position = _loops.river.position.lerp(_river_spot, 1.0 - exp(-dt * 5.0))
	if _loops.has("cascade"):
		_loops.cascade.position = _loops.cascade.position.lerp(_falls_spot, 1.0 - exp(-dt * 5.0))
	_cover = move_toward(_cover, _want_cover, dt * 4.0)
	_filter.cutoff_hz = lerpf(20500.0, 1100.0, _cover)
	for nm: String in _want:
		var now: float = move_toward(level.get(nm, 0.0), _want[nm], dt * 0.55)
		level[nm] = now
		var p: Node = _loops.get(nm)
		var gain := now * Sfx.volume * Sfx.ambience * hush
		if gain < 0.004:
			if p and p.playing: p.stop()
			continue
		if p == null: p = _loop(nm)
		p.volume_db = linear_to_db(gain)
		if not p.playing: p.play(randf() * p.stream.get_length())
	if hush > 0.6: _voices(dt)
	if f.player.mounted: _hooves(dt)

func _loop(nm: String) -> Node:
	var p: Node = AudioStreamPlayer3D.new() if nm in PLACED else AudioStreamPlayer.new()
	if nm in PLACED:
		p.unit_size = 5.0
		p.max_distance = 70.0
	if nm == "cascade":
		p.unit_size = 11.0
		p.max_distance = 105.0
		p.pitch_scale = 0.69
	p.stream = Tones.made[{"cascade": "river", "tavern": "bustle"}.get(nm, nm)]
	if nm not in ["deep", "fire", "tavern"]: p.bus = OUTSIDE
	f.add_child(p)
	_loops[nm] = p
	return p

func _set_up_filter() -> void:
	var index := AudioServer.get_bus_index(OUTSIDE)
	if index < 0:
		AudioServer.add_bus()
		index = AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, OUTSIDE)
		_filter = AudioEffectLowPassFilter.new()
		AudioServer.add_bus_effect(index, _filter)
	else:
		_filter = AudioServer.get_bus_effect(index, 0) as AudioEffectLowPassFilter

func _listen() -> void:
	for nm: String in Tones.LOOPS: _want[nm] = 0.0
	_want.cascade = 0.0
	_want.tavern = 0.0
	var me: Vector3 = f.player.position
	if f.dungeon is Nights:
		_want_cover = 0.0
		_want.surf = 0.35
		_want.wind = 0.45
		_fires(me)
		return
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
		var size: int = w.s.setts[sid].type
		_want.bustle = maxf(_want.bustle, (0.10 + size * 0.05) * awake * out * (0.4 if sky == 3 else 1.0) * (1.0 - smoothstep(rad * 0.35, rad * 1.1, far)))
	if f.in_danger or f.live:
		var fighting := 0
		for a in f.actors: if not a.dead and a.target != null and a.position.distance_squared_to(me) < 8100.0: fighting += 1
		_want.fray = clampf((fighting - 8) / 60.0, 0.0, 1.0) * 0.5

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
		_want.river = 0.75 * out
		_river_spot = f.scene(spot, water_level)
		if not _loops.has("river"): _loop("river").position = _river_spot
	if Country.frozen(f.world): return
	var falls: Dictionary = f.waterfalls.nearest(at, 100.0)
	if falls.is_empty(): return
	_want.cascade = (0.26 + f.world.s.water[falls.river] * 0.22) * out
	_falls_spot = f.scene(falls.pos, falls.height + f.world.s.water[falls.river] * Land.RISE)
	if not _loops.has("cascade"): _loop("cascade").position = _falls_spot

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
		_want.fire = 0.55
		var p: Node = _loops.get("fire")
		if p == null: p = _loop("fire")
		p.position = spot

## One sound from one place.
func call_out(nm: String, at: Vector3, loud := 1.0, reach := 120.0) -> void:
	var gain := loud * Sfx.volume * Sfx.ambience
	if gain < 0.004 or not Tones.made.has(nm): return
	heard.append(nm)
	if heard.size() > 60: heard.pop_front()
	var p := AudioStreamPlayer3D.new()
	p.stream = Tones.made[nm]
	p.position = at
	p.unit_size = 12.0
	p.max_distance = reach
	p.pitch_scale = randf_range(0.93, 1.07) if nm != "bell" else 1.0
	p.volume_db = linear_to_db(gain)
	if nm != "drip": p.bus = OUTSIDE
	p.finished.connect(p.queue_free)
	f.add_child(p)
	p.play()

func _voices(dt: float) -> void:
	var me: Vector3 = f.player.position
	_next -= dt
	if f.dungeon:
		if _next <= 0.0 and not f.dungeon.indoors and not f.dungeon is Nights:
			_next = randf_range(1.5, 6.0)
			call_out("drip", me + Vector3(randf_range(-12, 12), 2, randf_range(-12, 12)), 0.4, 50.0)
		return
	var w: World = f.world
	var hour := fmod(w.s.hour, 24.0)
	_bells(dt, me, int(hour))
	_tink -= dt
	if _tink <= 0.0:
		_tink = randf_range(0.42, 0.55) if randf() < 0.8 else randf_range(3.0, 8.0) # a few blows, then the iron goes back in the fire
		if hour > 8.0 and hour < 17.5 and not f.live:
			for sid in f.towns:
				if w.s.setts[sid].type > 0 and f.towns[sid].position.distance_to(me) < 110.0: call_out("anvil", f.towns[sid].position + Vector3(14, 1, -9), 0.22, 90.0)
	if _next > 0.0: return
	var at: Vector2 = f.flat(me)
	var biome: int = f.land.biome(at.x, at.y, f.land.ground(at.x, at.y))
	var year := Country.day(w) / Country.YEAR
	var sky: int = w.logistics.weather()
	var cold: bool = Flora.season(year).snow > 0.4
	_next = randf_range(4.0, 11.0) if not (hour > 4.5 and hour < 8.0) else randf_range(1.2, 4.0) # they are loudest at first light
	if sky == 3 or f.live and not f.live.quiet() or f.in_danger and not f.live or f.in_room(me): return
	var by_day := hour > 4.8 and hour < 19.5
	var who := ""
	match biome:
		Land.Biome.COAST, Land.Biome.WATER: who = "gull" if by_day else ""
		Land.Biome.HIGHLAND, Land.Biome.SNOW: who = "crow" if by_day and randf() < 0.4 else ""
		Land.Biome.MOOR: who = ("crow" if cold or randf() < 0.3 else "lark") if by_day else ""
		Land.Biome.WOODLAND: who = ("crow" if cold else ["thrush", "finch", "cuckoo", "finch"].pick_random()) if by_day else "owl"
		_: who = ("crow" if cold else ["lark", "finch", "thrush"].pick_random()) if by_day else ("owl" if randf() < 0.3 else "")
	if who == "cuckoo" and (year < 0.02 or year > 0.45): who = "thrush"
	var field_: Vector3 = f.sparks.fallen(me) if by_day else Vector3.INF
	if field_ != Vector3.INF:
		_next = randf_range(1.5, 4.0)
		call_out("crow", field_ + Vector3(randf_range(-20, 20), 12, randf_range(-20, 20)), 0.4)
		return
	if who == "" or (cold and randf() < 0.5) or (sky == 1 and randf() < 0.75): return
	var dir := Vector2.from_angle(randf() * TAU) * randf_range(12.0, 42.0)
	call_out(who, me + Vector3(dir.x, randf_range(5.0, 14.0), dir.y), {"owl": 0.5, "crow": 0.35, "gull": 0.4, "cuckoo": 0.4}.get(who, 0.26))

func _bells(dt: float, me: Vector3, hour: int) -> void:
	if hour != _hour:
		if _hour >= 0 and hour in [6, 12, 18]: _tolls = {6: 3, 12: 8 if f.world.s.hour > 24.0 or not f.world.s.fair.has("story") else 0, 18: 4}[hour]
		_hour = hour
	if _tolls <= 0: return
	_toll -= dt
	if _toll > 0.0: return
	_toll = 1.9
	_tolls -= 1
	for sid in f.towns:
		if f.world.s.setts[sid].type > 0 and f.towns[sid].position.distance_to(me) < 420.0: call_out("bell", f.towns[sid].position + Vector3.UP * 16.0, 0.8, 500.0)

func _hooves(dt: float) -> void:
	var going := Vector2(f.player.vel.x, f.player.vel.z).length()
	if going < 1.0 or f.player.airborne: return
	_hoof -= dt * (1.3 + going * 0.30)
	if _hoof > 0.0: return
	_hoof = 1.0 if randf() < 0.5 else 0.55
	var under := footing(f.player.position)
	Sfx.play("step_water" if under == "water" else "step_snow" if under == "snow" else "hoof_stone" if under in ["stone", "wood"] else "hoof")

func footing(p: Vector3) -> String:
	if f.dungeon is Nights: return "snow" if f.dungeon.id in ["mere", "crest"] else "dirt"
	if f.dungeon: return "wood" if f.dungeon.indoors and f.dungeon.isle(p) != HousePlan.CELLAR else "stone"
	if f.in_room(p): return "wood"
	var at: Vector2 = f.flat(p)
	if f.land.bridge_height(at) > -INF or f.landmarks.deck(at) > -INF: return "wood"
	if f.in_water(p): return "water"
	if f._paved(p.x, p.z): return "stone"
	if Flora.season(Country.day(f.world) / Country.YEAR).snow > 0.5 or f.land.biome_at(at.x, at.y) == Land.Biome.SNOW: return "snow"
	return "grass"
