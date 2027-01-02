extends Node3D
const Building := preload("res://src/gfx/regional_building.gd")
## The playable 3D space: streams terrain, towns, camps and sites around the player, owns every actor,
## and resolves combat. The strategic world decides what exists; this only shows it and reports results.
var land: Land
var world: World
var player: Player
var actors: Array[Actor] = []
var outdoors := Node3D.new()
var towns := {}            # sid -> Town
var pois := {}             # id -> {node, units, spots}
var camps := {}            # army id -> {node, units}
var dungeon: Dungeon
var sparks := Sparks.new(self)
var _above: Array = []     # how the air was before you went down
var live: LiveBattle
var spots: Array = []      # current interactables in the dungeon
var in_danger := false
var sun: DirectionalLight3D
var env: Environment
var sky: ShaderMaterial
var _sky_step := -1
var _drift := 0.0 # of the clouds
var _obst := {}            # Vector2i(16m cell) -> [[cx,cz,hx,hz,cos,sin,h] or [cx,cz,r]]
var _shots: Array = []
var _rains: Array = []
const HEED := 0.7            # seconds a soldier takes to notice a spell coming down
var _slow := 0.0
var _wild := 70.0
var _chunks := {}          # Vector2i -> Node3D, or null for open sea
var _todo: Array = []      # chunks still to build, the nearest last
var _from := Vector2.INF
var _planted := {}         # chunks whose trees are already obstacles
var _herbs := {} # chunk -> forage patches
var _near_herbs: Array = []
var _glow := {}
var _terrain_mat: ShaderMaterial
var _sea_mat: ShaderMaterial
var _river_mat: ShaderMaterial
var meadow := Meadow.new(self)
var thicket := preload("res://src/world3d/thicket.gd").new(self) # the trees close to you
var soundscape := Soundscape.new(self) # what you hear
var ambience := Ambience.new(self) # what drifts, flies and glimmers
var critters := Critters.new(self) # beasts that are nobody's enemy
var trail_signs := TrailSigns.new(self)
var waterfalls := Waterfalls.new(self)
var landmarks := Landmarks.new(self) # what stands beside the roads and belongs to nobody
var _terrain_weather := -1
var _dead_wait := 0.0
var _torch: OmniLight3D
var _weather_rain: GPUParticles3D
var _wagons := {}
var _post_nodes := {}
var meres := Meres.new(self) # fields that somebody let the river into
var wayside := Wayside.new(self) # hamlets, trails, bridges lost, rivers in flood
var sentences := Sentences.new(self) # spells being spoken
var breadline := Breadline.new(self) # the last week of a starving town
var auction := Auction.new(self) # market day
var streetfight := StreetFight.new(self) # a storm that is over the wall, quarter by quarter
var alley := Alley.new(self) # who runs the lanes, after dark
var guildwork := Guildwork.new(self) # the street two guilds want
var beacon := Beacon.new(self) # and the other hill
var terrace := Terrace.new(self) # the hill some campaigns begin on
var strangers := Strangers.new(self) # boxes at the shelters, and what is buried by them
var citywork := CityWork.new(self) # what there is to do in the quarters
var prowl := Prowl.new(self) # doors, locks and who is looking
var wartable := WarTable.new(self) # the war as seen from a county seat
var molehunt := MoleHunt.new(self) # somebody inside has been bought
var chartering := Chartering.new(self) # what the cities of a province have against each other
var picket := Picket.new(self) # a trade that has put down its tools
var council := Council.new(self) # two captains who do not agree
var courier := Courier.new(self) # somebody else's orders, on the road
var caller := Caller.new(self) # somebody whom a destiny has sent to find you
var talk := Talk.new(self) # what is being said to you, out here
var cast := Cast.new(self) # the people made by hand, wherever they live
var ford := Ford.new(self) # where it begins, and the cold in the morning
var fires := Fires.new(self)
var morrow := Morrow.new(self)
var dog := Dog.new(self)
var towers := Towers.new(self) # those who keep the wall
var first_camp := FirstCamp.new(self)
var keeping := Keeping.new(self) # what a place keeps of you
var papers := Papers.new(self) # and whatever there is to read
var sentry := Sentry.new(self) # somebody in old mail, after dark
var occasion := Occasion.new(self) # the big days, and whoever comes to them
var sights := OldSights.new(self) # what some of the old stories look like from the road
var gatehouse := Gatehouse.new(self) # and what the eight of them in autumn look like
var third := ThirdYear.new(self) # asking a place for a night
var last := LastNight.new(self) # and the one at the end
var crossing := Crossing.new(self) # the big stairs on the far shore
var scratches := Scratches.new(self) # and what is on a wall, a long way down
var arts := OldArts.new(self) # what you brought back from the ten nights
var overheard := Overheard.new(self) # what people say without knowing what it is
var writing := Writing.new(self) # orders on paper, for hosts near and far
var envoy := Envoy.new(self) # somebody to ask, in a city that is not ours
var runner := Runner.new(self) # somebody with a letter for you
var bench := Bench.new(self) # the chair in front of the hall of a city that is yours to answer for
var ringwork := RingWork.new(self) # a town of ours with tents all round it
var surveyor := Surveyor.new(self) # somebody drawing your walls for the other side
var moot := Moot.new(self) # where a province speaks to its Warden
var fairground := Fairground.new(self) # one gathering a year, and the day it went wrong
var destinies := Destinies.new(self) # who you meet because of a story bigger than the war

func _ready() -> void:
	world = G.world
	land = world.land
	add_child(outdoors)
	RegionalArt.abroad = Shore.here(world)
	_make_sky()
	_make_terrain()
	_make_waterways()
	_make_rain()
	_terrain_mat.set_shader_parameter("terraced", 1.0 if RegionalArt.abroad else 0.0)
	landmarks.lay()
	strangers.remember()
	Look.apply(self)
	get_viewport().size_changed.connect(_fit)
	player = Player.new()
	player.setup_player(self)
	add_child(player)
	actors.append(player)

func _fit() -> void: Look.fit(self)

# ---------------------------------------------------------------- scenery
func _make_sky() -> void:
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 145
	sun.shadow_normal_bias = 1.25
	sun.shadow_bias = 0.07
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	add_child(sun)
	env = Environment.new()
	sky = ShaderMaterial.new()
	sky.shader = preload("res://src/gfx/chronicle_sky.gdshader")
	var s := Sky.new()
	s.radiance_size = Sky.RADIANCE_SIZE_64
	s.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	s.sky_material = sky
	env.sky = s
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.05
	env.ssao_enabled = true
	env.ssao_radius = 1.6
	env.ssao_intensity = 1.7
	env.ssao_light_affect = 0.12
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.03
	env.adjustment_contrast = 1.04
	env.fog_enabled = true
	env.fog_density = 0.0009
	env.fog_sky_affect = 0.2
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_torch = OmniLight3D.new()
	_torch.omni_range = 16
	_torch.light_color = Color(1, 0.8, 0.55)
	add_child(_torch)

func _make_rain() -> void:
	_weather_rain = GPUParticles3D.new()
	_weather_rain.amount = 420
	_weather_rain.lifetime = 0.83
	_weather_rain.local_coords = true
	_weather_rain.emitting = false
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(16.0, 4.0, 16.0)
	process.direction = Vector3(-0.26, -1.0, 0.1)
	process.spread = 4.0
	process.initial_velocity_min = 17.0
	process.initial_velocity_max = 25.0
	process.gravity = Vector3(0, -7.0, 0)
	_weather_rain.process_material = process
	var drop := BoxMesh.new()
	drop.size = Vector3(0.014, 0.39, 0.014)
	var mat_ := StandardMaterial3D.new()
	mat_.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_.albedo_color = Color(0.69, 0.80, 0.89, 0.32)
	drop.material = mat_
	_weather_rain.draw_pass_1 = drop
	_weather_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	outdoors.add_child(_weather_rain)

var _weather_was := -1
var _bow_until := -1.0
var _flash := 0.0
func _update_sky() -> void:
	_torch.position = player.position + Vector3(0, 2.6, 0)
	if dungeon:
		_weather_rain.emitting = false
		_torch.light_energy = 0.0 if dungeon is Nights else 1.3 if not dungeon.indoors else 0.5 if world.s.hour >= 0.0 and World.daylight(world.s.hour) else 0.34
		return
	var weather := world.logistics.weather()
	if weather != _terrain_weather:
		_terrain_weather = weather
		_terrain_mat.set_shader_parameter("wet_ground", [0.0, 0.55, 0.10, 0.82][weather])
		_river_mat.set_shader_parameter("rain", [0.0, 0.55, 0.0, 1.0][weather])
		_river_mat.set_shader_parameter("chop", [0.35, 0.6, 0.25, 1.0][weather])
		RegionalArt.set_wetness([0.0, 0.55, 0.10, 0.82][weather])
		_sky_step = -1
	var mist := maxf(ford.mist(), morrow.mist())
	env.fog_density = lerpf(env.fog_density, [0.0009, 0.0025, 0.0130, 0.0050][weather] + mist + sights.haze(), 0.045 if mist <= 0.0 or env.fog_density > 0.01 else 1.0)
	env.fog_sky_affect = 0.2 + minf(mist * 22.0, 0.55)
	_weather_rain.emitting = weather in [1, 3]
	_weather_rain.amount_ratio = 1.0 if weather == 3 else 0.54
	_weather_rain.position = player.position + Vector3(0, 10, 0)
	var t := fmod(world.s.hour, 24.0)
	var phase := (t - 6.0) * PI / 12.0
	var altitude := sin(phase)
	var day := smoothstep(-0.29, 0.45, altitude)
	var dawn := (1.0 - smoothstep(0.02, 0.49, absf(altitude))) * day
	var low_sun: float = exp(-pow((altitude - 0.04) / 0.21, 2.0)) * [1.0, 0.45, 0.12, 0.10][weather]
	if weather != _weather_was:
		if _weather_was in [1, 3] and weather == 0 and altitude > 0.05 and altitude < 0.72: _bow_until = world.s.hour + 1.6
		_weather_was = weather
	_flash = move_toward(_flash, 0.0, get_process_delta_time() * 3.4)
	if weather == 3 and randf() < get_process_delta_time() * 0.11: # somewhere over the hills
		_flash = randf_range(0.55, 1.0)
		if randf() < 0.45:
			var from := player.position + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(170.0, 420.0)
			from = at(flat(from))
			get_tree().create_timer(from.distance_to(player.position) / 340.0, false).timeout.connect(func(): Sfx.play("thunder", from.distance_to(player.position) * 0.05))
			sparks.beam(from + Vector3(randf_range(-20, 20), 110, randf_range(-20, 20)), from, DB.COLORS.storm)
	var sun_up := smoothstep(-0.045, 0.16, altitude)
	sun.rotation = Vector3(-maxf(altitude * 0.95, 0.055), 1.0 + cos(phase) * 1.9, 0)
	sun.light_energy = lerpf(0.26, 1.24, sun_up) * [1.0, 0.66, 0.54, 0.41][weather]
	sun.light_color = Color("#8598c8").lerp(Color("#fff1d8"), sun_up).lerp(Color("#ff9a4e"), maxf(dawn, low_sun))
	var gray: float = [0.0, 0.42, 0.63, 0.76][weather] * day
	var horizon := Color("#17223b").lerp(Color("#b0c0c1"), day).lerp(Color("#d7a385"), dawn)
	horizon = horizon.lerp(Color("#c98a72"), low_sun * 0.55)
	horizon = horizon.lerp(Color("#5f6b77") if weather == 3 else Color("#85939e"), gray)
	env.fog_light_color = horizon
	env.ambient_light_color = Color("#526381").lerp(Color("#a5bdd0"), day)
	env.ambient_light_energy = lerpf(0.85, 0.65, day) + _flash * 0.35
	sky.set_shader_parameter("flash", _flash)
	sky.set_shader_parameter("low_sun", low_sun)
	sky.set_shader_parameter("bow", clampf((_bow_until - world.s.hour) * 1.6, 0.0, 1.0) * day)
	_torch.light_energy = 1.1 * (1.0 - day)
	_drift += get_process_delta_time() * [0.006, 0.009, 0.003, 0.024][weather]
	sky.set_shader_parameter("drift", _drift)
	Flora.material().set_shader_parameter("walker", player.position)
	for town in towns.values(): town.set_lantern_light(1.25 * (1.0 - sun_up) + 0.42 * gray)
	Dressing.glow((2.3 if t > 4.8 and t < 23.2 else 0.7) * (1.0 - sun_up) + 0.5 * gray)
	Dressing.cloth().set_shader_parameter("wind", [0.55, 0.9, 0.3, 1.6][weather])
	var step := floori(t * 20.0)
	if step != _sky_step:
		_sky_step = step
		var zenith := Color("#101725").lerp(Color("#426f9f"), day).lerp(Color("#5b6d86"), gray)
		var clouds := Color("#202b42").lerp(Color("#e1dcd1"), day).lerp(Color("#6f7278") if weather == 3 else Color("#9a9690"), gray)
		sky.set_shader_parameter("zenith", zenith)
		sky.set_shader_parameter("horizon", horizon)
		_terrain_mat.set_shader_parameter("sky_tint", horizon.lerp(zenith, 0.45))
		_river_mat.set_shader_parameter("sky_tint", horizon.lerp(zenith, 0.45))
		_river_mat.set_shader_parameter("frozen", 1.0 if Country.frozen(world) else 0.0)
		sky.set_shader_parameter("clouds", clouds.lerp(Color("#e19573"), dawn * 0.52))
		sky.set_shader_parameter("toward_sun", sun.basis.z)
		sky.set_shader_parameter("daylight", sun_up * (1.0 - gray))
		sky.set_shader_parameter("cloud_cover", [0.37, 0.62, 0.52, 0.87][weather])
		sky.set_shader_parameter("night", (1.0 - smoothstep(-0.34, -0.10, altitude)) * (1.0 - gray * 0.6) * [1.0, 0.35, 0.25, 0.1][weather])
		var moon: float = world.s.hour / 24.0 / 29.0 * TAU
		sky.set_shader_parameter("aurora", 1.0 if weather == 0 and Country.season(world) == 3 else 0.0)
		sky.set_shader_parameter("moon_phase", cos(moon))
		sky.set_shader_parameter("toward_moon", Vector3(cos(phase + 0.35) * 0.72, maxf(-altitude, -0.3) * 0.8 + 0.12, 0.62).normalized())
		var year := Flora.season(Country.day(world) / Country.YEAR)
		for k in year:
			Flora.material().set_shader_parameter(k, year[k])
			if k != "bare": _terrain_mat.set_shader_parameter(k, year[k])
		RegionalArt.set_snow(year.snow, origin)
		Flora.material().set_shader_parameter("wind", [0.55, 0.9, 0.3, 1.9][weather])
		_sea_mat.set_shader_parameter("chop", [0.35, 0.6, 0.25, 1.0][weather])

const HERB_NAMES := ["", "Saltwort", "Reedmint", "Yarrow", "Wood Sorrel", "Heather Tips", "Stonecrop", "Snowroot"]
const HERB_COLORS := [
	Color.WHITE, Color(0.92, 0.82, 0.51), Color(0.51, 0.92, 0.75), Color(1, 0.86, 0.28),
	Color(0.96, 0.62, 0.68), Color(0.82, 0.62, 1), Color(1, 0.59, 0.33), Color(0.47, 0.72, 1),
]

func _make_terrain() -> void:
	_terrain_mat = ShaderMaterial.new()
	_terrain_mat.shader = preload("res://src/gfx/terrain.gdshader")
	_terrain_mat.set_shader_parameter("grass_tile", RegionalArt.tile(RegionalArt.Surface.GRASS))
	_terrain_mat.set_shader_parameter("dirt_tile", RegionalArt.tile(RegionalArt.Surface.DIRT))
	_terrain_mat.set_shader_parameter("gravel_tile", RegionalArt.tile(RegionalArt.Surface.GRAVEL))
	_terrain_mat.set_shader_parameter("rock_tile", RegionalArt.tile(RegionalArt.Surface.ROCK))
	var sea := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(land.hx, land.hz) * 3.75
	_sea_mat = ShaderMaterial.new()
	_sea_mat.shader = preload("res://src/gfx/sea.gdshader")
	pm.material = _sea_mat
	sea.mesh = pm
	outdoors.add_child(sea)

## Keeps the land around the player built: nearest pieces first, and pieces left far behind are dropped.
const SIGHT := 9.8 # chunks of 200 m
func _stream(n: int) -> void:
	var c := (flat(player.position) + Vector2(land.hx, land.hz)) / 200.0 - Vector2(0.5, 0.5)
	if _todo.is_empty() and (_from == Vector2.INF or c.distance_to(_from) > 0.8) or c.distance_to(_from) > 3.0:
		_from = c
		_todo.clear()
		for j in range(maxi(floori(c.y - SIGHT), 0), mini(ceili(c.y + SIGHT) + 1, land.nz / 25)):
			for i in range(maxi(floori(c.x - SIGHT), 0), mini(ceili(c.x + SIGHT) + 1, land.nx / 25)):
				var k := Vector2i(i, j)
				if not _chunks.has(k) and Vector2(k).distance_to(c) < SIGHT: _todo.append(k)
		_todo.sort_custom(func(a, b): return Vector2(a).distance_squared_to(c) > Vector2(b).distance_squared_to(c))
		for k in _chunks.keys():
			if Vector2(k).distance_to(c) > SIGHT + 1.6:
				if _chunks[k]: _chunks[k].queue_free()
				_chunks.erase(k)
				if _herbs.has(k):
					for patch in _herbs[k]:
						if patch.node: patch.node.queue_free()
						_near_herbs.erase(patch)
					_herbs.erase(k)
	for q in n:
		if _todo.is_empty(): return
		_chunk(_todo.pop_back())

func ground_color(x: float, z: float, hgt: float, slope: float, biome := -1) -> Color:
	if biome < 0: biome = land.biome(x, z, hgt)
	var col: Color = Land.BIOME_COLORS[biome]
	var variation := land.n_hill.get_noise_2d(x * 5.0, z * 5.0)
	col = col.lightened(maxf(variation, 0.0) * 0.18).darkened(maxf(-variation, 0.0) * 0.18)
	var rock := Color(0.39, 0.37, 0.34)
	if slope > 0.48: col = col.lerp(rock, smoothstep(0.48, 1.1, slope))
	if hgt < 0.0: col = col.lerp(rock, smoothstep(0.0, 2.0, -hgt))
	return col

func trod(t: Dictionary, x: float, z: float) -> float: # how bare the ground is where a town lives
	var rad := World.radius(t)
	var d := Vector2(x, z).distance_to(t.pos)
	return smoothstep(rad + 6.0, rad - 10.0, d) * ([0.46, 0.52, 0.80][t.type] + land.n_hill.get_noise_2d(x * 11.0, z * 11.0) * 0.6) if d < rad + 6.0 else 0.0

func _chunk(c: Vector2i) -> void:
	_chunks[c] = null
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var masks := PackedVector2Array()
	var trodden := _places_near(c, world.s.setts, 190.0)
	var region := PackedVector2Array()
	var idx := PackedInt32Array()
	var top := -99.0
	var hs := PackedFloat32Array()
	for j in 28:
		for i in 28: hs.append(land.height_at(maxi(c.x * 25 + i - 1, 0), maxi(c.y * 25 + j - 1, 0)))
	var norms := PackedVector3Array()
	var lanes := land.lanes(c.x * 25, c.y * 25, 26)
	var extra := PackedFloat32Array() # the road here, and what kind of country it is
	for j in 26:
		for i in 26:
			var gi := c.x * 25 + i
			var gj := c.y * 25 + j
			var o := (j + 1) * 28 + i + 1
			var hh := hs[o]
			top = maxf(top, hh)
			var x := gi * Land.CELL - land.hx
			var z := gj * Land.CELL - land.hz
			verts.append(Vector3(x - origin.x, hh, z - origin.y))
			var slope := (absf(hs[o + 1] - hh) + absf(hs[o + 28] - hh)) / Land.CELL
			norms.append(Vector3(hs[o - 1] - hs[o + 1], Land.CELL * 2.0, hs[o - 28] - hs[o + 28]).normalized())
			var kind := land.biome(x, z, hh)
			var lane := lanes[j * 26 + i]
			extra.append_array([lane.x, lane.y, float(kind == Land.Biome.MOOR) - float(kind == Land.Biome.SNOW), float(kind == Land.Biome.MARSH) - float(kind == Land.Biome.COAST)])
			var col := ground_color(x, z, hh, slope, kind)
			col.a = 0.0 if kind == Land.Biome.WOODLAND else 1.0
			cols.append(col)
			var highland := RegionalArt.highland_weight(hh)
			var rock := maxf(smoothstep(0.36, 0.85, slope), smoothstep(35.0, 52.0, hh) * 0.8)
			var vegetation := float(hh > 4.5) * (1.0 - highland * 0.52)
			var on_way := land.road_at(gi, gj)
			for t in trodden: if t.type > 0 and Vector2(x, z).distance_squared_to(t.pos) < (World.radius(t) + 46.0) ** 2: on_way = 0.0 # these go by the gate
			var worn := maxf(on_way, smoothstep(7.0, 2.5, absf(lane.x))) * (1.0 - lane.y) # where one road runs alone the shader draws it to its true edge
			for t in trodden: # where a town lives the grass is walked away
				worn = maxf(worn, trod(t, x, z))
			masks.append(Vector2(worn, rock))
			region.append(Vector2(highland, vegetation))
			if i < 25 and j < 25:
				var a := j * 26 + i
				idx.append_array([a, a + 1, a + 26, a + 1, a + 27, a + 26])
	if top < -2.0: return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_TEX_UV] = masks
	arr[Mesh.ARRAY_TEX_UV2] = region
	arr[Mesh.ARRAY_CUSTOM0] = extra
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	m.surface_set_material(0, _terrain_mat)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 1900
	_chunks[c] = mi
	outdoors.add_child(mi)
	_scatter(c, mi)
	_seed_herbs(c)

const DENSITY := [0, 23, 65, 12, 164, 40, 38, 18]
func _places_near(c: Vector2i, list: Array, more: float) -> Array: # places whose ground reaches into a chunk
	var mid := Vector2(c) * 200.0 - Vector2(land.hx, land.hz) + Vector2(100, 100)
	return list.filter(func(q): return q.pos.distance_squared_to(mid) < (145.0 + more) ** 2)

func _scatter(c: Vector2i, parent: Node3D) -> void:
	var setts := _places_near(c, world.s.setts, 190.0)
	var sites := _places_near(c, world.s.pois, 32.0)
	var posts := _places_near(c, world.s.posts, 14.0)
	var hamlets := _places_near(c, world.s.get("hamlets", []), 40.0)
	var first := not _planted.has(c)
	_planted[c] = true
	var r := RandomNumberGenerator.new()
	r.seed = hash([world.s.seed, c.x, c.y])
	var ox := c.x * 200.0 - land.hx
	var oz := c.y * 200.0 - land.hz
	var taken := func(p: Vector2, near: float) -> bool:
		return (setts.any(func(t): return t.pos.distance_to(p) < World.radius(t) * 1.3 + 14.0) # farmland round the houses
			or landmarks.covers(p) or crossing.covers(p) or Breach.clears(world, p) or Dispatch.clears(world, p) or sites.any(func(q): return q.pos.distance_squared_to(p) < 900.0) or posts.any(func(q): return q.pos.distance_squared_to(p) < 120.0)
			or hamlets.any(func(q): return q.pos.distance_squared_to(p) < near * near))
	var by := {}
	var plant := func(what: Array, x: float, z: float, g: float, s: float, turn: float, tint: float, lean: float) -> void:
		var basis := Basis.from_euler(Vector3(lean, turn, lean * 0.6)).scaled(Vector3(s, s * (0.9 + tint * 0.25), s))
		by.get_or_add([what[0], what[1]], []).append([Transform3D(basis, Vector3(x - origin.x, g - 0.13, z - origin.y)), Color(0.90 + tint * 0.18, 0.92 + tint * 0.12, 0.88 + fposmod(tint * 7.0, 1.0) * 0.14)])
	var woody := false
	for k in 164:
		var x := ox + r.randf() * 200.0
		var z := oz + r.randf() * 200.0
		var g := land.ground(x, z)
		var biome := land.biome(x, z, g)
		if biome == Land.Biome.WOODLAND: woody = true
		if k >= DENSITY[biome] or land.has_road(x, z, 1) or not land.river_at(Vector2(x, z), 2.0).is_empty(): continue
		if taken.call(Vector2(x, z), 26.0): continue
		var s := r.randf_range(0.8, 1.7)
		var turn := r.randf() * TAU
		var luck := absf(fposmod(sin(x * 12.9898 + z * 78.233) * 43758.5453, 1.0))
		var what: Array = Flora.pick(biome, luck)
		var size: float = (0.35 + s * 0.62) * what[3] # old trees are bigger, but not twice as big
		plant.call(what, x, z, g, size, turn, fposmod(luck * 13.0, 1.0), 0.05 * sin(turn * 3.0))
		if first and Flora.girth(what[0]) > 0.0: add_obstacle([x - origin.x, z - origin.y, size * Flora.girth(what[0])])
	r.seed = hash([world.s.seed, c.x, c.y, "groves"])
	if woody: for k in 280: # woods stand in groves, with their young round them
		var x := ox + r.randf() * 200.0
		var z := oz + r.randf() * 200.0
		if land.n_hill.get_noise_2d(x * 2.6 + 400.0, z * 2.6) < 0.0: continue
		var g := land.ground(x, z)
		if land.biome(x, z, g) != Land.Biome.WOODLAND or land.has_road(x, z, 1) or not land.river_at(Vector2(x, z), 2.0).is_empty() or taken.call(Vector2(x, z), 26.0): continue
		var what: Array = Flora.pick(Land.Biome.WOODLAND, r.randf())
		var young := r.randf() < 0.5
		var size: float = r.randf_range(0.24, 0.5) if young else r.randf_range(0.8, 1.35) * what[3]
		plant.call(what, x, z, g, size, r.randf() * TAU, r.randf(), r.randf_range(-0.05, 0.05))
		if first and not young and Flora.girth(what[0]) > 0.0: add_obstacle([x - origin.x, z - origin.y, size * Flora.girth(what[0])])
	r.seed = hash([world.s.seed, c.x, c.y, "undergrowth"])
	for k in Flora.TRIES: # brambles, ferns, fallen wood
		var x := ox + r.randf() * 200.0
		var z := oz + r.randf() * 200.0
		var g := land.ground(x, z)
		var luck := r.randf() * Flora.TRIES
		var small: Array = Flora.between(land.biome(x, z, g))
		for q in small:
			luck -= q[2]
			if luck > 0.0: continue
			if land.has_road(x, z) or not land.river_at(Vector2(x, z), 0.5).is_empty() or taken.call(Vector2(x, z), 22.0): break
			plant.call(q, x, z, g + 0.08, r.randf_range(0.7, 1.35), r.randf() * TAU, r.randf(), 0.0)
			break
	for key in by:
		var tree: bool = key[0] in Flora.TREES
		var big: bool = tree or key[0] in ["rock", "stack"]
		var near := _multi(Flora.mesh(key[0], key[1]), by[key], NEAR if big else 215.0)
		parent.add_child(near)
		near.set_meta("stand", [key, by[key]]) # see thicket.gd
		if key[0] in ["fern", "bracken", "parsley", "foxglove", "lavender", "bilberry", "mushrooms", "reeds", "bulrush", "dune", "heather", "wrack", "shells", "scree", "cotton"]: near.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if not big: continue
		var far := _multi(Flora.mesh(key[0], key[1], true), by[key], 1500.0 if tree else 700.0)
		far.visibility_range_begin = NEAR
		far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(far)
const NEAR := 290.0 # from the middle of a chunk: beyond this a tree is a shape

static var _herb_mesh := {}
func _seed_herbs(c: Vector2i) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash([world.s.seed, c.x, c.y, "forage"])
	var origin := Vector2(c) * 200.0 - Vector2(land.hx, land.hz)
	var patches := []
	var setts := _places_near(c, world.s.setts, 190.0)
	var sites := _places_near(c, world.s.pois, 42.0)
	for slot in 5:
		for attempt in 8:
			var p := origin + Vector2(r.randf_range(9.0, 191.0), r.randf_range(9.0, 191.0))
			var pos := scene(p, land.ground(p.x, p.y))
			if pos.y < 0.15 or absf(p.x) > land.hx - 40.0 or absf(p.y) > land.hz - 40.0 or land.has_road(p.x, p.y):
				continue
			if setts.any(func(t): return t.pos.distance_to(p) < World.radius(t) * 1.3 + 8.0) or sites.any(func(q): return q.pos.distance_squared_to(p) < 1600.0):
				continue
			var biome := land.biome(p.x, p.y, pos.y)
			var id := (c.y * int(land.nx / 25) + c.x) * 5 + slot
			patches.append({"id": id, "biome": biome, "pos": pos, "node": null})
			break
	_herbs[c] = patches

func _herb_model(biome: Land.Biome) -> Mesh:
	if not _herb_mesh.has(biome):
		var b := MB.new()
		for i in 7:
			var offset: Vector2 = Vector2.from_angle(i * 2.4) * (0.15 + i * 0.12)
			var stem := Vector3(offset.x, 0, offset.y)
			var height := 0.42 + (i % 4) * 0.16
			b.cyl(stem, 0.048, 0.023, height, Color(0.24, 0.43, 0.24), 4)
			b.ball(stem + Vector3.UP * height, 0.16, HERB_COLORS[biome], 0.72, 5)
		_herb_mesh[biome] = b.mesh()
	return _herb_mesh[biome]

func _update_herbs() -> void:
	var here := Vector2i(((flat(player.position) + Vector2(land.hx, land.hz)) / 200.0).floor())
	var nearby := []
	for j in range(-1, 2):
		for i in range(-1, 2):
			nearby.append_array(_herbs.get(here + Vector2i(i, j), []))
	for patch in _near_herbs:
		if patch not in nearby and patch.node:
			patch.node.queue_free()
			patch.node = null
	_near_herbs = nearby
	for patch in _near_herbs:
		var ripe: bool = world.s.hour >= G.hero.h.harvested.get(patch.id, 0.0)
		if patch.node:
			patch.node.visible = ripe
		elif ripe:
			var node := MeshInstance3D.new()
			node.mesh = _herb_model(patch.biome)
			node.visibility_range_end = 90.0
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.position = patch.pos
			outdoors.add_child(node)
			patch.node = node

func _gather(patch: Dictionary) -> void:
	if player.dead or player.mounted or in_danger or live or dungeon or player.position.distance_to(patch.pos) >= 3.6:
		return
	var amount := G.hero.forage_yield()
	if G.hero.harvest(patch.id, world.s.hour):
		if patch.node: patch.node.hide()
		Sfx.play("step")
		G.say("Gathered %d %s" % [amount, HERB_NAMES[patch.biome]], Color.LIGHT_GREEN)

func _paved(x: float, z: float) -> bool: # in scene coordinates
	for sid in towns:
		if Vector2(x - towns[sid].position.x, z - towns[sid].position.z).length() < 13.0 + world.s.setts[sid].type * 3.0 or towns[sid].paved(Vector2(x, z)): return true
	for w in works:
		if w.kind == "ley" and absf(w.pos.x - x) < 5.0 and absf(w.pos.z - z) < 5.0: return true
	return in_room(Vector3(x, 0, z))

func _multi(m: Mesh, list: Array, far: float) -> MultiMeshInstance3D: # of [transform, colour]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = m
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, list[i][0])
		mm.set_instance_color(i, list[i][1])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.visibility_range_end = far
	return mi

# ---------------------------------------------------------------- space queries
# The scene is kept near its own origin, or everything would tremble far from the middle of a wide map. `origin` is the place
# on the map where the scene's (0, 0, 0) lies. Positions of nodes and actors, and every Vector3 kept anywhere in the 3D layer,
# are scene positions; every Vector2 is a place on the map. at(), scene() and flat() convert. Whoever stores a new Vector3
# that outlives the moment must add it to _shift().
var origin := Vector2.ZERO
func scene(p: Vector2, y := 0.0) -> Vector3: return Vector3(p.x - origin.x, y, p.y - origin.y)

## Moves the scene's origin close to a place on the map. Nothing moves in the world: only in quiet moments, never in a fight.
func _recentre(p: Vector2) -> void:
	var to := (p / 160.0).round() * 160.0
	if to == origin: return
	var d := Vector3(origin.x - to.x, 0, origin.y - to.y)
	origin = to
	_shift(d)
	for m in [_terrain_mat, _sea_mat, Flora.material()]: m.set_shader_parameter("origin", origin)
	RegionalArt.set_snow(RegionalArt._snow, origin)

const PLACES := ["pos", "base", "top", "stand", "out", "guests", "c", "din", "dout", "spots", "home", "work", "eve", "shelter"]
func _shift(d: Vector3) -> void:
	for n in get_children() + outdoors.get_children():
		if n is Node3D and n != outdoors and n != dungeon and not n.is_queued_for_deletion(): n.position += d
	_field_pos += d
	wayside.shift(d)
	ambience.shift(d)
	soundscape.shift(d)
	var seen := []
	for w in works: _slide(w, d, seen)
	for k in _herbs: for patch in _herbs[k]: patch.pos += d
	for sid in towns:
		var t: Town = towns[sid]
		t._org += d
		for list in [t.gates, t.homes, t.services, t.rooms, t.fields, t.ponds, t._folk]: _slide(list, d, seen)
	if talk.at != Vector3.INF: talk.at += d
	for a in actors:
		if a.gaze != Vector3.INF: a.gaze += d
		if a.post != Vector3.INF: a.post += d
		if a.mark != Vector3.INF: a.mark += d
		a._way_goal = Vector3.INF
		if not a.perch.is_empty(): _slide(a.perch, d, seen)

func _slide(what: Variant, d: Vector3, seen: Array) -> void: # each list or record once, however many share it
	if seen.any(func(x): return is_same(x, what)): return
	seen.append(what)
	if what is Array:
		for i in what.size():
			if what[i] is Vector3: what[i] += d
			elif what[i] is Dictionary: _slide(what[i], d, seen)
	else:
		for k in PLACES:
			if not what.has(k): continue
			if what[k] is Vector3: what[k] += d
			elif what[k] is Array: _slide(what[k], d, seen)

func ground(x: float, z: float) -> float:
	if dungeon: return dungeon.floor_at(x, z)
	x += origin.x
	z += origin.y
	var p := Vector2(x, z)
	var deck := land.bridge_height(p)
	if deck > -INF: return deck
	var pier := landmarks.deck(p)
	if pier > -INF: return maxf(pier, land.ground(x, z))
	if crossing.node:
		var stone := crossing.deck(p)
		if stone > -INF: return stone
	var height := maxf(land.ground(x, z), -0.9)
	var stream := land.water_at(p)
	if not stream.is_empty() and (Country.frozen(world) or sentences.on_ice(p)): return maxf(height, stream.level)
	if arts.icy(p): return maxf(land.ground(x, z), arts.top(p))
	return maxf(height, stream.level - 0.82) if not stream.is_empty() else height

func in_water(p: Vector3) -> bool:
	if dungeon or land.bridge_height(flat(p)) > -INF or landmarks.deck(flat(p)) > -INF or crossing.deck(flat(p)) > -INF: return false
	if crossing.wet(flat(p)): return true
	var stream := land.water_at(flat(p))
	if not stream.is_empty() and (Country.frozen(world) or sentences.on_ice(flat(p))) or arts.icy(flat(p)): return false
	return land.ground(p.x + origin.x, p.z + origin.y) < -0.5 or (not stream.is_empty() and p.y < stream.level + 0.2)

func terrain_speed(p: Vector3) -> float:
	if dungeon or not player.perch.is_empty() or in_room(p): return 1.0
	if crossing.node:
		var slow := crossing.pace()
		if slow >= 0.0: return slow
		if crossing.deck(flat(p)) > -INF: return 1.0
	if in_water(p): return player.hero.terrain_speed(Land.Biome.WATER) * (0.74 if world.logistics.weather() == 3 else 0.89)
	if meres.wet(flat(p)): return 0.68
	var on_road := land.has_road(p.x + origin.x, p.z + origin.y) or wayside.on_trail(flat(p)) >= 2
	var weather := lerpf(1.0, world.logistics.road_factor(on_road), 0.26 if on_road else 0.51)
	return weather if on_road else player.hero.terrain_speed(land.biome_at(p.x + origin.x, p.z + origin.y)) * weather
func at(p: Vector2, up := 0.0) -> Vector3: return scene(p, ground(p.x - origin.x, p.y - origin.y) + up)
func flat(v: Vector3) -> Vector2: return Vector2(v.x + origin.x, v.z + origin.y)

# Obstacles are handed over in scene coordinates but kept in map coordinates, so they stay put when the scene moves.
var _owned := {}           # owner id -> cells its obstacles are in
func add_obstacle(o: Array) -> void:
	o[0] += origin.x
	o[1] += origin.y
	var mine: Dictionary = {}
	if o.size() == 4 or o.size() > 7: mine = _owned.get_or_add(o[3] if o.size() == 4 else o[7], {})
	var r: float = o[2] + 2.0 if o.size() < 6 else Vector2(o[2], o[3]).length() + 2.0
	for i in range(floori((o[0] - r) / 16.0), floori((o[0] + r) / 16.0) + 1):
		for j in range(floori((o[1] - r) / 16.0), floori((o[1] + r) / 16.0) + 1):
			_obst.get_or_add(Vector2i(i, j), []).append(o)
			if o.size() == 4 or o.size() > 7: mine[Vector2i(i, j)] = true

func owned(owner_id: int) -> Array: # everything solid that belongs to a place, once each
	var out := {}
	for k in _owned.get(owner_id, {}): for o in _obst.get(k, []): if (o.size() == 4 or o.size() > 7) and (o[3] if o.size() == 4 else o[7]) == owner_id: out[[o[0], o[1], o[2]]] = o
	return out.values()

func clear_obstacles(owner_id: int) -> void: # boxes carry their town id in slot 7
	for k in _owned.get(owner_id, {}): _obst[k] = _obst[k].filter(func(o): return o.size() < 4 or (o[3] if o.size() == 4 else o[7]) != owner_id)
	_owned.erase(owner_id)
	works = works.filter(func(w): return w.owner != owner_id)

# ---------------------------------------------------------------- ground worth holding
## Towers, ley circles, barricades and war standards help whoever stands there, soldiers of either side included.
var works: Array = []      # {id, owner, kind, pos, r, theme, dir, h, top, base}
var _field_node: Node3D    # what a field battle threw up
var _field_pos := Vector3.ZERO
const FIELD_OWNER := -100

func add_work(owner_id: int, kind: String, p: Vector2, dir: Vector2, theme := "any", h := 5.2) -> Dictionary:
	var pos := scene(p, maxf(land.ground(p.x, p.y), -0.9))
	var w := {"id": "%d:%d:%d" % [owner_id, p.x, p.y], "owner": owner_id, "kind": kind, "pos": pos, "dir": dir, "theme": theme, "h": h, "r": {"tower": 1.6, "ley": 4.6, "cover": 3.6, "banner": 5.5}[kind]}
	match kind:
		"tower":
			w["top"] = pos + Vector3(0, h + 0.12, 0)
			var b := at(p + dir * 2.3)
			w["base"] = b
			add_obstacle([pos.x, pos.z, 1.5, owner_id])
		"cover": add_obstacle([pos.x, pos.z, 1.0, owner_id])
		"banner": add_obstacle([pos.x, pos.z, 0.3, owner_id])
	works.append(w)
	return w

func draw_work(b: MB, w: Dictionary, o: Vector3, col: Color) -> void: # o: where its foot is in the mesh's own space
	var rot := atan2(w.dir.x, w.dir.y) # local +Z faces dir
	var bs := Basis(Vector3.UP, rot)
	match w.kind:
		"tower":
			var h: float = w.h
			for sx in [-1, 1]:
				for sz in [-1, 1]: b.box(o + bs * Vector3(sx * 1.25, h / 2 - 0.6, sz * 1.25), Vector3(0.28, h + 1.2, 0.28), Models.WOOD, Vector3(0, rot, 0))
				b.box(o + bs * Vector3(sx * 1.25, h * 0.45, 0), Vector3(0.12, 0.16, 3.4), Models.WOOD.darkened(0.2), Vector3(0.7, rot, 0))
				b.box(o + bs * Vector3(sx * 0.35, h / 2, 1.75), Vector3(0.09, h + 0.4, 0.09), Models.WOOD.lightened(0.12), Vector3(0, rot, 0)) # ladder
				b.box(o + bs * Vector3(sx * 1.65, h + 0.55, 0), Vector3(0.14, 0.9, 3.4), Models.WOOD.lightened(0.06), Vector3(0, rot, 0))
				b.box(o + bs * Vector3(sx * 1.15, h + 0.55, 1.65), Vector3(1.0, 0.9, 0.14), Models.WOOD.lightened(0.06), Vector3(0, rot, 0))
			for i in int(h / 0.5): b.box(o + bs * Vector3(0, 0.4 + i * 0.5, 1.75), Vector3(0.7, 0.07, 0.07), Models.WOOD.lightened(0.12), Vector3(0, rot, 0))
			b.box(o + Vector3(0, h, 0), Vector3(3.4, 0.22, 3.4), Models.WOOD.darkened(0.1), Vector3(0, rot, 0))
			b.box(o + bs * Vector3(0, h + 0.55, -1.65), Vector3(3.4, 0.9, 0.14), Models.WOOD.lightened(0.06), Vector3(0, rot, 0))
			b.cyl(o + bs * Vector3(1.65, h, -1.65), 0.06, 0.05, 3.2, Models.WOOD, 5)
			Dressing.flag(b, o + bs * Vector3(1.65, h + 3.1, -1.65), Vector3(0.94, 0, 0.34), 1.5, 0.8, col, Color(0.90, 0.85, 0.70), true)
			Dressing.hanging(b, o + bs * Vector3(0.9, h + 0.2, -1.76), o + bs * Vector3(-0.9, h + 0.2, -1.76), 1.7, col, Color(0.90, 0.85, 0.70))
			Dressing.barrel(b, o + bs * Vector3(1.1, h + 0.1, -1.1), 0.6)
		"ley":
			var c: Color = DB.COLORS.get(w.theme, Color(0.6, 0.85, 1.0))
			var flags := b.surface(RegionalArt.material(RegionalArt.Surface.PAVER), 1.8)
			flags.cyl(o - Vector3(0, 0.3, 0), w.r + 0.25, w.r, 0.38, Color(0.52, 0.52, 0.56), 24)
			var lit := b.surface(Deeps.glowing(c.darkened(0.25), 0.42))
			for k in 3: # rings let into the stone, broken so that something can get out
				var rr: float = [w.r - 0.45, w.r * 0.58, 1.1][k]
				var m := [26, 16, 6][k] as int
				for i in m: if (i + k) % 7 != 0: lit.box(o + Vector3(cos(i * TAU / m) * rr, 0.085, sin(i * TAU / m) * rr), Vector3(0.10, 0.02, TAU * rr / m * 0.92), Color.WHITE, Vector3(0, -i * TAU / m, 0))
			var lr := RandomNumberGenerator.new()
			lr.seed = hash(o)
			for i in 6:
				var q: Vector3 = Vector3(cos(i * TAU / 6), 0, sin(i * TAU / 6)) * w.r
				lit.box(o + q * 0.72 + Vector3.UP * 0.085, Vector3(w.r * 0.30, 0.02, 0.07), Color.WHITE, Vector3(0, -i * TAU / 6, 0))
				Flora.clump(b, o + q + Vector3(0, 0.75, 0), Vector3(0.38, 1.15, 0.30), Color(0.33, 0.33, 0.37), Color(0.55, 0.55, 0.60), lr, true, 0.09)
				Deeps.crystals(b, o + q + Vector3(0, 1.7, 0), c, lr, 0.32)
		"cover":
			for i in 5: b.box(o + bs * Vector3((i - 2) * 0.62, 0.55, 0.25), Vector3(0.13, 1.7, 0.13), Models.WOOD.lightened(0.05 * (i % 2)), Vector3(0.75, rot, 0))
			b.box(o + bs * Vector3(0, 0.55, 0), Vector3(3.1, 0.22, 0.2), Models.WOOD, Vector3(0, rot, 0))
			for i in 3: b.box(o + bs * Vector3((i - 1) * 1.0, 0.3, -0.35), Vector3(0.95, 0.55, 0.5), Color(0.62, 0.55, 0.4), Vector3(0, rot + 0.1 * (i - 1), 0))
		"banner":
			b.cyl(o + Vector3(0, -0.3, 0), 0.9, 0.6, 0.7, Color(0.5, 0.49, 0.47), 6).cyl(o, 0.09, 0.07, 6.2, Models.WOOD, 5)
			b.box(o + bs * Vector3(0, 5.9, 0), Vector3(1.9, 0.1, 0.1), Models.WOOD, Vector3(0, rot, 0)).box(o + bs * Vector3(0, 4.7, 0.05), Vector3(1.6, 2.3, 0.06), Color(0.75, 0.2, 0.15), Vector3(0, rot, 0)).box(o + bs * Vector3(0, 4.8, 0.05), Vector3(0.5, 1.5, 0.1), Color(0.95, 0.8, 0.35), Vector3(0, rot, 0))

func crew(w: Dictionary) -> Array: return actors.filter(func(a): return not a.dead and a.perch.get("id", "") == w.id)

## Where a bowman or caster would rather stand to deal with its target. Empty if nowhere near is better.
func good_ground(a: Actor) -> Dictionary:
	if dungeon: return {}
	var best := {}
	var bd := 19.0
	for w in works:
		if not (w.kind == "tower" and a.d.look == "bow" or w.kind == "cover" and a.d.look == "bow" or w.kind == "ley" and a.d.skill in DB.MAGIC): continue
		var dd: float = w.pos.distance_to(a.position)
		if dd > bd or (a.leader and w.pos.distance_to(a.leader.position) > 22.0): continue
		var td: float = w.pos.distance_to(a.target.position)
		if td > (95.0 if a.in_battle and a.patience > 0.0 else a.d.range * 0.95) or td < 7.0: continue # in battle, take position before they come
		if w.kind == "tower" and crew(w).size() >= 2 or through(a.position, w.pos) != w.pos: continue
		bd = dd * (0.6 if w.kind == "tower" else 1.0)
		best = w
	return best

func _feel_ground(a: Actor) -> void:
	a.ley = ""
	a.cover = false
	a.banner = false
	if dungeon or not a.perch.is_empty(): return
	for w in works:
		if w.pos.distance_squared_to(a.position) > w.r * w.r: continue
		match w.kind:
			"ley": a.ley = w.theme
			"cover": a.cover = true
			"banner": a.banner = true

func ground_text(a: Actor) -> String:
	var out := []
	if not a.perch.is_empty(): out.append("Archer tower: +25% to shots, -45% from theirs, blades must climb to reach you")
	if a.ley != "": out.append("Ley circle: +25%% spell power%s, mana flows fast" % ("" if a.ley == "any" else ", +50%% for %s" % DB.SKILL_NAMES[a.ley]))
	if a.cover: out.append("Barricade: half damage from shots, +25 armour, stops a charge")
	if a.banner: out.append("War standard: +20% melee damage, stamina returns fast")
	return "    ".join(out)

## A field battle's own works: each side digs in a little before the lines meet.
func dig_in(b: Dictionary) -> void:
	clear_field_works()
	_field_node = Node3D.new()
	_field_pos = at(b.pos)
	outdoors.add_child(_field_node)
	var r := RandomNumberGenerator.new()
	r.seed = hash([world.s.seed, b.id])
	var f: Vector2 = b.from
	var side := f.orthogonal()
	var c: Vector2 = b.pos
	var list := []
	for i in 3: list.append(add_work(FIELD_OWNER, "cover", c + f * 6.0 + side * ((i - 1) * 11.0 + r.randf_range(-2, 2)), f))
	list.append(add_work(FIELD_OWNER, "tower", c - f * 9.0 + side * r.randf_range(-14, 14), -f, "any", 4.6))
	if r.randf() < 0.6: list.append(add_work(FIELD_OWNER, "tower", c + f * 33.0 + side * r.randf_range(-16, 16), f, "any", 4.6))
	var th: String = world.s.counties[land.county_at(c.x, c.y)].theme
	list.append(add_work(FIELD_OWNER, "ley", c + side * (15.0 if r.randf() < 0.5 else -15.0) - f * 5.0, f, th if th in DB.MAGIC else "any"))
	list.append(add_work(FIELD_OWNER, "banner", c + f * 16.0 + side * r.randf_range(-8, 8), f))
	var m := MB.new()
	for w in list: draw_work(m, w, w.pos, world.nation(b.def).color)
	_field_node.add_child(m.node())

func clear_field_works() -> void:
	if _field_node: _field_node.queue_free()
	_field_node = null
	clear_obstacles(FIELD_OWNER)

# ---------------------------------------------------------------- walk-in buildings
func room_at(p: Vector3) -> Dictionary:
	if dungeon: return {}
	for sid in towns:
		if Vector2(towns[sid].position.x - p.x, towns[sid].position.z - p.z).length_squared() > 2500.0: continue
		for q in towns[sid].rooms:
			var l := room_local(q, p)
			if absf(l.x) < q.hx and absf(l.y) < q.hz: return q
	return {}
func room_local(q: Dictionary, p: Vector3) -> Vector2:
	var dx: float = p.x - q.c.x
	var dz: float = p.z - q.c.z
	return Vector2(dx * q.cos + dz * q.sin, -dx * q.sin + dz * q.cos)
func in_room(p: Vector3) -> bool: return not room_at(p).is_empty()
func in_other_room(a: Vector3, b: Vector3) -> bool:
	var q := room_at(b)
	return not q.is_empty() and room_at(a).get("id", "") != q.id

func resolve(p: Vector3, r: float) -> Vector3:
	if dungeon: return dungeon.resolve(p, r)
	var px := clampf(p.x + origin.x, -land.hx + 40, land.hx - 40) # on the map, in double precision
	var pz := clampf(p.z + origin.y, -land.hz + 40, land.hz - 40)
	for o in _obst.get(Vector2i(floori(px / 16.0), floori(pz / 16.0)), []):
		var dx: float = px - o[0]
		var dz: float = pz - o[1]
		if o.size() < 6:
			var rr: float = o[2] + r
			var l2 := dx * dx + dz * dz
			if l2 < rr * rr and l2 > 0.0001:
				var k := rr / sqrt(l2)
				px = o[0] + dx * k
				pz = o[1] + dz * k
		else: # oriented box
			var lx: float = dx * o[4] + dz * o[5]
			var lz: float = -dx * o[5] + dz * o[4]
			var hx: float = o[2] + r
			var hz: float = o[3] + r
			if absf(lx) < hx and absf(lz) < hz:
				if hx - absf(lx) < hz - absf(lz): lx = hx * (1.0 if lx >= 0 else -1.0)
				else: lz = hz * (1.0 if lz >= 0 else -1.0)
				px = o[0] + lx * o[4] - lz * o[5]
				pz = o[1] + lx * o[5] + lz * o[4]
	return Vector3(px - origin.x, p.y, pz - origin.y)

func solid(p: Vector3) -> bool:
	if dungeon: return p.y > dungeon.high - 0.35 or dungeon.solid_at(p.x, p.z) or dungeon.blocks(p)
	var px := p.x + origin.x
	var pz := p.z + origin.y
	for o in _obst.get(Vector2i(floori(px / 16.0), floori(pz / 16.0)), []):
		if o.size() < 6: continue
		var dx: float = px - o[0]
		var dz: float = pz - o[1]
		if absf(dx * o[4] + dz * o[5]) < o[2] and absf(-dx * o[5] + dz * o[4]) < o[3] and p.y < ground(p.x, p.z) + o[6]: return true
	return false

## Next point to walk to: through a gate when a town wall is in the way, along the grid in dungeons.
func waypoint(from: Vector3, to: Vector3, side := -1) -> Vector3:
	if dungeon: return dungeon.waypoint(from, to)
	var next := through(from, to, side)
	for sid in towns: # and round the houses, if both ends are in the same town
		var t: Town = towns[sid]
		var r := t.plan.rad + 1.0
		if from.distance_squared_to(t.position) > r * r: continue
		return t.way(from, t.position + (next - t.position).limit_length(r))  if next.distance_squared_to(t.position) > r * r else t.way(from, next)
	return next

## The same, but only as far as doors, walls and gates go.
func through(from: Vector3, to: Vector3, side := -1) -> Vector3:
	var ra := room_at(from)
	var rb := room_at(to)
	if ra.get("id", "") != rb.get("id", ""): # through the doors: out of one, then into the other
		var q: Dictionary = ra if not ra.is_empty() else rb
		var l := room_local(q, from)
		var lined: bool = absf(l.x) < 0.6 and l.y > q.hz - 1.6
		if not ra.is_empty(): return q.dout if lined else q.din
		if from.distance_to(q.dout) < 30.0: return q.din if lined and l.y < q.hz + 2.4 else q.dout
	for sid in towns:
		var t: Town = towns[sid]
		if t.gates.is_empty(): continue
		var a := from.distance_to(t.position) < t.wall_r
		var b := to.distance_to(t.position) < t.wall_r
		if a == b: continue
		var best := Vector3.ZERO
		var bd := INF
		for way in t.ramparts.ways(side):
			var dd: float = way[0].distance_to(from) + way[0].distance_to(to) + way[1]
			if dd < bd:
				bd = dd
				best = way[0]
		var outward := (best - t.position).normalized()
		if from.distance_to(best) < 3.5: return best + outward * (-8.0 if b else 8.0)
		return best
	return to

## A ladder at this one's feet, with its goal on the far side of the wall.
func ladder_for(a: Actor, goal: Vector3) -> Dictionary:
	if live == null or live.b.sid < 0 or not towns.has(live.b.sid): return {}
	var t: Town = towns[live.b.sid]
	if t.ramparts == null or t.ramparts.ladders.is_empty() or not foes(a.side, t.t.owner): return {}
	if a.position.distance_to(t._org) < t.wall_r or goal.distance_to(t._org) > t.wall_r: return {}
	var l: Dictionary = t.ramparts.ladder_near(a.position)
	return {} if l.is_empty() else {"top": t._org + l.top, "inside": t._org + l.inside}

## True when no wall or house stands between two points at chest height.
func clear_line(a: Vector3, b: Vector3) -> bool:
	var n := int(a.distance_to(b) / 0.6)
	for i in range(1, n):
		if solid(a.lerp(b, float(i) / n)): return false
	return true

func near(p: Vector3, r: float) -> Array:
	var out := []
	var r2 := r * r
	for a in actors:
		if a.position.distance_squared_to(p) < r2 and not a.dead: out.append(a)
	return out

# Who is where, taken once a frame, so that a crowd of hundreds need not be searched from end to end by everyone in it.
# Anyone spawned later in the frame is missing until the next one: use near() where that matters.
const ROLL := 6.0
var _ranks := {}            # side -> its people up and about
var _cells := {}            # Vector2i -> people standing there
var _enemies := {}          # side -> the sides it fights
func _muster_roll() -> void:
	_ranks.clear()
	_cells.clear()
	_enemies.clear()
	for a: Actor in actors:
		if a.dead: continue
		if not a.calm: _ranks.get_or_add(a.side, []).append(a)
		_cells.get_or_add(Vector2i(floori(a.position.x / ROLL), floori(a.position.z / ROLL)), []).append(a)

func ranks(side: int) -> Array: return _ranks.get(side, [])

func enemies(side: int) -> Array:
	if not _enemies.has(side): _enemies[side] = _ranks.keys().filter(func(s): return foes(side, s))
	return _enemies[side]

## People in the cells within r of the line from a to b: a rough catch, to be measured by the caller.
func around(a: Vector3, b: Vector3, r: float) -> Array:
	var out := []
	for x in range(floori((minf(a.x, b.x) - r) / ROLL), floori((maxf(a.x, b.x) + r) / ROLL) + 1):
		for z in range(floori((minf(a.z, b.z) - r) / ROLL), floori((maxf(a.z, b.z) + r) / ROLL) + 1):
			var here = _cells.get(Vector2i(x, z))
			if here != null: out.append_array(here)
	return out

func hostile(a: Actor, b: Actor) -> bool: return a.side != b.side and not a.calm and (not b.calm or b.yours and a == player) and foes(a.side, b.side)

## Whether two sides fight on sight: realms at war, and beasts and bandits against everyone. Townsfolk are nobody's enemy.
func foes(a: int, b: int) -> bool:
	if a == b or a == -1 or b == -1: return false
	return a == Actor.MONSTER or b == Actor.MONSTER or world.at_war(a, b)

# ---------------------------------------------------------------- actors
func spawn(t: String, side: int, pos: Vector3, power := 1.0) -> Actor:
	var a := Actor.new()
	a.setup(self, t, side, power)
	a.position = resolve(Vector3(pos.x, 0, pos.z), 0.5)
	a.position.y = ground(a.position.x, a.position.z)
	a.rotation.y = randf() * TAU
	add_child(a)
	actors.append(a)
	return a

func remove(a: Actor) -> void:
	actors.erase(a)
	a.dead = true
	a.queue_free()

func place_player(p: Vector2) -> void:
	if live: live.release(player.dead) # wherever you are going, you are no longer in that fight
	_clear_people()
	if p.distance_to(origin) > 1500.0: _recentre(p)
	land.prepare(p, 2200.0)
	player.position = resolve(at(p), 0.5)
	player.position.y = ground(player.position.x, player.position.z)
	player.vel = Vector3.ZERO
	player.perch = {}
	player.airborne = false
	player.set_mounted(false)
	_stream_near(9)
	_slow = 0.0
	_update_near()
	player.position = resolve(player.position, 0.5)
	player.steed.position = resolve(player.position + Vector3(4.0, 0, -1.0), 0.7)
	player.steed.position.y = ground(player.steed.position.x, player.steed.position.z)
	sync_retinue()

func _stream_near(n: int) -> void: # make sure the ground under a teleport exists before it is seen
	_from = Vector2.INF
	_todo.clear()
	_stream(n)

func _clear_people() -> void:
	for a in actors.duplicate():
		if a != player: remove(a)
	for k in camps: camps[k].node.queue_free()
	camps.clear()
	for k in pois: pois[k].units = []
	for k in pois: pois[k].woken = false
	for k in towns: towns[k].people = false
	for s in _shots: s.node.queue_free()
	_shots.clear()
	for s in _rains: s.node.queue_free()
	_rains.clear()

func after_time_skip() -> void:
	if live and not live.b in world.s.battles: live = null
	_slow = 0.0

func sync_retinue() -> void:
	for a in actors.duplicate():
		if a.leader == player and not a.member.is_empty():
			remove(a)
	var i := 0
	var ranked: Array = player.hero.h.retinue.duplicate() # shields and blades in the front rank, bows and staves behind
	ranked.sort_custom(func(a, b): return DB.TROOPS[a.type].ai == "melee" and DB.TROOPS[b.type].ai != "melee")
	ranked = ranked.filter(func(m): return not m.has("away"))
	if ranked.size() > Company.FIELD: # the best of them stand with you
		ranked.sort_custom(func(a, b): return Company.grade(a) > Company.grade(b))
		ranked = ranked.slice(0, Company.FIELD)
	for r in ranked:
		var u := spawn(r.type, G.nation(), player.position + Vector3(randf_range(-3, 3), 0, randf_range(1, 4)))
		u.leader = player
		u.member = r
		u.slot = i
		u.empower_retinue()
		if r.has("rank"): # a captain who changed sides
			u.max_hp *= 1.5 + 0.25 * r.rank
			u.dmg *= 1.1 + 0.08 * r.rank
			u.scale_body(1.12)
		u.hp = maxf(u.max_hp * r.hp, 1.0)
		i += 1

func ambush(n: int, nat: int) -> void:
	for i in n:
		var a := randf() * TAU
		var u := spawn(army_troop(nat), nat, player.position + Vector3(cos(a), 0, sin(a)) * 22.0, foe_power())
		u.aggro = 60.0

func army_troop(nat: int) -> String:
	var tr: Dictionary = world.boons(nat).troops
	if not tr.is_empty() and randf() < 0.42:
		var tot := 0.0
		for k in tr: tot += tr[k]
		var r := randf() * tot
		for k in tr:
			r -= tr[k]
			if r <= 0.0: return k
	return ["militia", "militia", "spearman", "spearman", "spearman", "archer", "archer", "c_rider"][randi() % 8]

func foe_power() -> float: return 1.0 + (G.hero.h.level - 1) * 0.035

# ---------------------------------------------------------------- frame
func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	_stream(1)
	_slow -= dt
	if _slow <= 0.0:
		_slow = 0.4
		_update_near()
		in_danger = actors.any(func(a): return not a.dead and hostile(a, player) and a.target != null and a.position.distance_to(player.position) < 40.0)
		if dungeon == null:
			var p := flat(player.position)
			land.prepare(p, 2200.0)
			if p.distance_to(origin) > 4000.0 and player._over.is_empty() and live == null and not in_danger and not player.dead and _shots.is_empty() and _rains.is_empty(): _recentre(p)
		for a in actors:
			a.near_by = a.calm and not a.dead and a.position.distance_squared_to(player.position) < 400.0 and a.model.has_node("head")
			if a.near_by:
				if a.position.distance_squared_to(player.position) < 121.0: Carved.on(a.model) # close enough to have a face
				if a.gaze == Vector3.INF or a.gazing: # people look at whoever comes near, and then get on with things
					a.gazing = a.position.distance_squared_to(player.position) < 20.0
					a.gaze = player.position + Vector3(0, 1.6, 0) if a.gazing else Vector3.INF
			if not a.dead and not a.calm: _feel_ground(a)
			if a != player and not a.dead and not a.calm: a.seen = a.position.distance_to(player.position) < (26.0 if world.logistics.weather() == 2 and dungeon == null else 50.0) and clear_line(player.cam.position, a.chest())
	soundscape.tick(dt)
	trail_signs.tick(dt)
	waterfalls.tick(dt)
	if dungeon == null:
		meadow.update()
		thicket.update()
		ambience.tick(dt)
		critters.tick(dt)
		_move_wagons(dt)
		for sid in towns:
			if towns[sid].position.distance_squared_to(player.position) < 10000.0: towns[sid].lift_roofs(player.position)
	_update_sky()
	_muster_roll()
	for a in actors.duplicate():
		if is_instance_valid(a) and not a.is_queued_for_deletion(): a.tick(dt)
	for a in actors.duplicate():
		if a.dead and a != player and a.dead_t > 5.0: remove(a)
	_tick_shots(dt)
	_tick_rains(dt)
	sentences.tick(dt)
	arts.tick(dt)
	destinies.tick(dt)
	fairground.tick(dt)
	first_camp.tick(dt)
	terrace.tick(dt)
	beacon.tick(dt)
	alley.tick(dt)
	streetfight.tick(dt)
	auction.tick(dt)
	breadline.tick(dt)
	citywork.tick(dt)
	guildwork.tick(dt)
	prowl.tick(dt)
	wartable.tick(dt)
	molehunt.tick(dt)
	moot.tick(dt)
	surveyor.tick(dt)
	ringwork.tick(dt)
	chartering.tick(dt)
	bench.tick(dt)
	runner.tick(dt)
	picket.tick(dt)
	council.tick(dt)
	envoy.tick(dt)
	courier.tick(dt)
	caller.tick(dt)
	cast.tick(dt)
	ford.tick(dt)
	fires.tick(dt)
	morrow.tick(dt)
	dog.tick(dt)
	towers.tick(dt)
	papers.tick(dt)
	keeping.tick(dt)
	sentry.tick(dt)
	occasion.tick(dt)
	sights.tick(dt)
	scratches.tick()
	third.tick()
	last.tick(dt)
	crossing.tick(dt)
	overheard.tick(dt)
	talk.tick(dt)
	if Breach.rec(world).get("stage", "") == "telling" and live == null and dungeon == null and not player.dead and not in_danger and not G.ui.panel.visible: G.ui.open_breach_end()
	if Dispatch.rec(world).get("stage", "") == "telling" and live == null and dungeon == null and not player.dead and not in_danger and not G.ui.panel.visible: G.ui.open_dispatch_end()
	if live: live.tick(dt)
	if player.dead:
		_dead_wait += dt
		if _dead_wait > 3.0: _respawn()

## Ground plans are drawn up on a thread while a place is still far off, and kept: they depend on nothing that changes.
var _plans := {}             # town id -> {job, plan}
func _plan_ahead(t: Dictionary) -> void:
	var q := {"job": -1, "plan": null}
	var brief := TownPlan.brief(world, t)
	var ground_: Land = land
	q.job = WorkerThreadPool.add_task(func() -> void: q.plan = TownPlan.draw_up(ground_, brief))
	_plans[t.id] = q

func town_plan(t: Dictionary) -> TownPlan:
	if not _plans.has(t.id): _plan_ahead(t)
	var q: Dictionary = _plans[t.id]
	if q.job >= 0: WorkerThreadPool.wait_for_task_completion(q.job)
	q.job = -1
	return q.plan

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE: for q in _plans.values(): if q.job >= 0: WorkerThreadPool.wait_for_task_completion(q.job)

func _update_near() -> void:
	if dungeon: return
	var p := flat(player.position)
	_update_herbs()
	_update_supply_scenery(p)
	var far_built := false
	for t in world.s.setts:
		var dist: float = t.pos.distance_to(p)
		if dist < 1100.0 and not towns.has(t.id) and not _plans.has(t.id): _plan_ahead(t)
		if dist < 780.0 and not towns.has(t.id):
			if dist > 330.0: # the place you stand in at once, distant ones one at a time
				if far_built: continue
				far_built = true
			var n := Town.new()
			var began := Time.get_ticks_usec()
			n.build(self, t)
			if OS.is_debug_build() and "--slow" in OS.get_cmdline_user_args(): print("town %d type %d built in %.0f ms" % [t.id, t.type, (Time.get_ticks_usec() - began) / 1000.0])
			outdoors.add_child(n)
			towns[t.id] = n
		elif towns.has(t.id):
			var n: Town = towns[t.id]
			if dist > 1000.0 or n.owner_shown != t.owner:
				clear_obstacles(t.id)
				if n.outside: clear_obstacles(n.outside.own())
				n.clear_people()
				n.queue_free()
				towns.erase(t.id)
			else: n.update_people(dist)
		if dist < World.radius(t) + 8.0 and t.battle < 0:
			if not t.has("walked") or world.s.hour > t.walked + 3.0: # coming in, and not only standing about
				var odd := Between.arrive(world, t.id)
				var kept := keeping.came(t)
				if odd != "": G.say(odd + "  [J]", Color.THISTLE)
				if kept != "": G.say(kept, Color.WHEAT)
			t["walked"] = world.s.hour
			if not t.visited:
				t.visited = true
				t["seen_h"] = world.s.hour
				var way := Manner.of(world, t)
				if way != "" and not way in G.hero.h.get_or_add("manners", []): # you have not seen a place built like this before
					G.hero.h.manners.append(way)
					G.say(Manner.says(way).replace("*", ""), Color.WHEAT)
				var crown := Crowns.built(world, t)
				if crown != "": talk.aside(Crowning.words(crown, "towards"))
				G.hero.practice("trailcraft", 7)
				G.ui.map_dirty = true
			G.progress("courier", t.id)
			G.progress("scout", t.id)
			for said in Company.arrived(G.hero, t.id): G.say(said[0], said[1])
	for q in world.s.pois: _update_poi(q, q.pos.distance_to(p))
	wayside.update(p)
	landmarks.update(p)
	for a in world.s.armies: _update_camp(a, a.pos.distance_to(p))
	for g in world.s.get("graves", []): _update_grave(g, g.pos.distance_to(p))
	meres.update(p)
	if _field_node and live == null and _field_pos.distance_to(player.position) > 170.0: clear_field_works()
	for id in camps.keys():
		if world.army(id).is_empty(): _drop_camp(id)
	if live == null and not player.dead:
		for b in world.s.battles:
			if world.staged(b): continue
			var r := World.radius(world.s.setts[b.sid]) if b.sid >= 0 else 40.0
			if b.pos.distance_to(p) < r + (45.0 if b.get("clash", false) else 170.0) and (b.sid < 0 or towns.has(b.sid)):
				live = LiveBattle.new()
				live.start(self, b)
				break
	_wild -= 0.4
	if _wild <= 0.0 and live == null and not in_danger and player.moving > 2.0:
		_wild = randf_range(100, 170)
		_wild_pack(p)

func many_fires(p: Vector2, r: float) -> bool: # nothing wild comes near a host, or a crowd
	return is_instance_valid(occasion.node) or crossing.covers(p) or world.s.armies.any(func(a): return a.pos.distance_to(p) < r and not world.marching(a))
func _wild_pack(p: Vector2) -> void:
	var t := world.nearest_sett(p)
	if t.pos.distance_to(p) < World.radius(t) + 130.0 or player.mounted and randf() < 0.6 or actors.size() > 26: return
	if talk.on() or many_fires(p, 190.0): return
	var pos := p + Vector2.from_angle(randf() * TAU) * 65.0
	if land.ground(pos.x, pos.y) < 1.0: return
	var kind: String = ["wolf", "wolf", "bandit"][randi() % 3]
	var night: bool = fmod(world.s.hour, 24.0) < 5.0 or fmod(world.s.hour, 24.0) > 21.0
	if night and randf() < 0.5: kind = "skeleton"
	for i in randi_range(2, 3) + int(night):
		var u := spawn("bandit_archer" if kind == "bandit" and i == 1 else kind, Actor.MONSTER, at(pos + Vector2(i * 2.0, randf() * 3)), foe_power())
		u.aggro = 48.0
		u.expires = 120.0

# ---------------------------------------------------------------- army camps
func _drop_camp(id: int) -> void:
	for u in camps[id].units:
		if is_instance_valid(u) and not u.dead: remove(u)
	camps[id].node.queue_free()
	camps.erase(id)

func _update_camp(a: Dictionary, dist: float) -> void:
	var moving: bool = world.marching(a)
	var show: bool = dist < 260.0 and a.state != "fight"
	if camps.has(a.id) and (not show or camps[a.id].moving != moving): _drop_camp(a.id)
	if not show: return
	if not camps.has(a.id):
		var node := Node3D.new()
		outdoors.add_child(node)
		var c := {"node": node, "units": [], "moving": moving}
		camps[a.id] = c
		if not moving:
			var b := MB.new()
			var col: Color = world.nation(a.nation).color
			var tents := clampi(int(a.men / 45.0), 4, 14)
			var gy := land.ground(a.pos.x, a.pos.y)
			var mid := scene(a.pos, gy)
			var mark := Color(0.93, 0.88, 0.72)
			var hearths := Sites.camp(b, tents, col, mark, func(q: Vector3) -> float: return land.ground(a.pos.x + q.x, a.pos.y + q.z) - gy, a.id)
			b.cyl(Vector3(2.2, -0.2, 2.4), 0.09, 0.06, 6.4, Models.WOOD, 6)
			Dressing.flag(b, Vector3(2.2, 6.1, 2.4), Vector3(0.94, 0, 0.34), 2.4, 1.5, col, mark)
			var whole := b.node()
			whole.position = mid
			node.add_child(whole)
			for q in hearths: ambience.flame(node, mid + q)
			var fl := OmniLight3D.new()
			fl.position = mid + Vector3(0, 1.2, 0)
			fl.light_color = Color(1, 0.6, 0.3)
			fl.omni_range = 19
			fl.light_energy = 2.4
			node.add_child(fl)
		for i in clampi(int(a.men / 45.0), 4, 13):
			var pos: Vector2 = a.pos + Vector2.from_angle(i * 2.4) * (4.0 + i * 0.8)
			var u := spawn("t_command" if i == 0 else army_troop(a.nation), a.nation, at(pos), foe_power() if world.at_war(a.nation, G.nation()) else 1.0)
			u.army_id = a.id
			u.aggro = 30.0
			u.post = at(pos)
			c.units.append(u)
	var c: Dictionary = camps[a.id]
	var i := 0
	var asleep: bool = not moving and world.at_war(a.nation, G.nation()) and not World.daylight(world.s.hour)
	for u in c.units:
		if is_instance_valid(u) and not u.dead: u.calm = asleep
		if is_instance_valid(u) and not u.dead and moving:
			var pos: Vector2 = a.pos + Vector2(((i % 3) - 1) * 2.0, (i / 3) * 2.2)
			u.post = at(pos)
		i += 1
	if world.at_war(a.nation, G.nation()) and live == null and dist < camp_sight(a) and player.veil <= 0.0 and not player.dead and not Story.hushed(world, a.pos): begin_skirmish(a)

## How near you can come to an enemy host before it is on you. Sleeping sentries miss a quiet step in the dark.
func camp_sight(a: Dictionary) -> float:
	if world.marching(a) or World.daylight(world.s.hour): return 42.0
	var coat: Dictionary = G.hero.h.get("coat", {})
	if coat.get("nation", -1) == a.nation and coat.until > world.s.hour and not player.mounted: return 20.0 if not player.walking else 7.0 # one of theirs, coming back late
	return 30.0 if not player.walking or player.mounted else 11.0

func burn_stores(a: Dictionary) -> void:
	a.supply = maxf(a.supply - 40.0, 0.0)
	a["burned"] = world.s.hour
	if a.state in ["muster", "siege"]: a.until = maxf(a.until, world.s.hour) + 12.0
	fx_ball(at(a.pos), 3.0, DB.COLORS.fire)
	fx_ring(at(a.pos), 9.0, DB.COLORS.fire)
	Sfx.play("boom")
	G.hero.gain("shadow", 60.0, world)
	G.stores_burned(a)
	if randf() > 0.25 + G.hero.lvl("shadow") * 0.012 + G.hero.st("stealth") * 0.4: begin_skirmish(a)

## Falling on an enemy column or camp. Friendly hosts nearby join in.
func begin_skirmish(a: Dictionary) -> void:
	if a.state == "fight" or live: return
	var pals: Array = world.s.armies.filter(func(o): return o.nation == G.nation() and o.state in ["idle", "muster", "march", "siege"] and o.pos.distance_to(a.pos) < 260.0)
	var b := world.field_battle(a.pos, G.nation(), pals, a)
	G.say("You fall upon the %s%s!%s" % [a.name, " as they sleep" if b.has("night") else "", "" if pals.is_empty() else " Your countrymen join you."], Color.ORANGE)
	live = LiveBattle.new()
	live.start(self, b)

# ---------------------------------------------------------------- places to explore
## Where a battle was fought: rows of earth once they are buried, and until then something worse. At night it draws wolves.
var graves := {}           # grave id -> {node, left, wolves}
func _update_grave(g: Dictionary, dist: float) -> void:
	if dist > 480.0 or live != null and dist < 200.0:
		if graves.has(g.id):
			graves[g.id].node.queue_free()
			graves.erase(g.id)
		return
	var bare: bool = g.left > 0.0
	if graves.has(g.id) and graves[g.id].bare != bare:
		graves[g.id].node.queue_free()
		graves.erase(g.id)
	if not graves.has(g.id):
		var b := MB.new()
		var r := RandomNumberGenerator.new()
		r.seed = g.id
		var o := at(g.pos)
		for i in clampi(int(g.n / 9.0), 5, 46):
			var q := Vector2(r.randf_range(-1, 1), r.randf_range(-1, 1)) * 16.0 if bare else Vector2((i % 9 - 4) * 2.3, (i / 9 - 2) * 3.4)
			var p := at(g.pos + q) - o
			if bare: b.box(p + Vector3(0, 0.12, 0), Vector3(1.5, 0.22, 0.5), Color(0.34, 0.3, 0.28).lightened(r.randf() * 0.15), Vector3(0, r.randf() * 3.0, 0))
			else: b.box(p + Vector3(0, 0.1, 0), Vector3(1.0, 0.3, 2.1), Color(0.33, 0.26, 0.19)).box(p + Vector3(0, 0.45, -1.0), Vector3(0.1, 0.8, 0.1), Models.WOOD)
		var node := b.node()
		outdoors.add_child(node)
		node.position = o
		graves[g.id] = {"node": node, "bare": bare, "wolves": false}
	if bare and not graves[g.id].wolves and dist < 90.0 and live == null and not World.daylight(world.s.hour) and not is_instance_valid(morrow.node) and not many_fires(g.pos, 130.0):
		graves[g.id].wolves = true
		for i in 3 + int(g.left > 150.0) * 2:
			var u := spawn("wolf", Actor.MONSTER, at(g.pos + Vector2.from_angle(i * 1.7) * 7.0), foe_power())
			u.post = u.position

func _update_poi(q: Dictionary, dist: float) -> void:
	if q.cleared > 0.0 and world.s.hour - q.cleared > 240.0 and not q.kind in ["shrine", "marvel"] and not q.has("held") and not q.get("quieted", false): # a barrow laid to rest by name stays at rest
		q.cleared = -1.0
		Dungeon.refilled(q)
	if dist > (520.0 if q.kind != "marvel" else 1700.0):
		if pois.has(q.id):
			for u in pois[q.id].units:
				if is_instance_valid(u) and not u.dead: remove(u)
			pois[q.id].node.queue_free()
			pois.erase(q.id)
			clear_obstacles(-1000 - q.id)
		return
	if not pois.has(q.id):
		var node := _poi_mesh(q)
		outdoors.add_child(node)
		pois[q.id] = {"node": node, "units": [], "woken": false}
	if dist < 70.0 and not q.found:
		q.found = true
		G.hero.practice("trailcraft", 14)
		G.say("Discovered: %s" % q.name, Color.KHAKI)
		G.ui.map_dirty = true
	var info: Dictionary = pois[q.id]
	if q.has("shaft") and not info.has("shaft"):
		var mouth := CavePassage.mouth(self, q)
		info.node.add_child(mouth)
		mouth.global_position = at(q.shaft)
		info["shaft"] = mouth
	var def: Dictionary = DB.POIS[q.kind]
	if q.has("foes"): def = q # a camp somebody in particular made
	if def.get("dungeon", false) or def.foes.is_empty() or q.cleared > 0.0: return
	if dist < 110.0 and not info.woken and live == null:
		info.woken = true
		info.units = []
		for i in 4 + q.tier:
			var u := spawn(def.foes[i % def.foes.size()], Actor.MONSTER, at(q.pos + Vector2.from_angle(i * 1.3) * 8.0), foe_power() * (1.0 + q.tier * 0.12))
			u.post = u.position
			u.poi = q.id
			info.units.append(u)
		var b := spawn(def.boss, Actor.MONSTER, at(q.pos + Vector2(0, 3)), foe_power() * (0.8 + q.tier * 0.15))
		b.make_boss()
		b.post = b.position
		b.poi = q.id
		info.units.append(b)
		for w in works:
			if w.owner != -1000 - q.id or w.kind != "tower" or q.kind != "camp": continue
			var look := spawn("bandit_archer", Actor.MONSTER, w.base, foe_power())
			look.climb(w, true)
			look.poi = q.id
			info.units.append(look)
	elif info.woken and dist > 160.0:
		for u in info.units:
			if is_instance_valid(u) and not u.dead: remove(u)
		info.woken = false

func _poi_check(id: int) -> void:
	if dungeon or not pois.has(id): return
	if pois[id].units.all(func(u): return not is_instance_valid(u) or u.dead): clear_poi(world.s.pois[id])

func clear_poi(q: Dictionary) -> void:
	q.cleared = world.s.hour
	var it := DB.make_item(G.rng, q.theme, clampi(q.tier + G.hero.h.level / 8 + 1, 0, 5), "", 2 if randf() < 0.7 else 3)
	G.hero.h.bag.append(it)
	G.say("%s is cleared. You find %s, %d gold and a little fame." % [q.name, it.name, G.earn(50 + 45 * q.tier)], DB.RARITY_COLORS[it.rarity])
	G.gain_influence(4 + q.tier * 2)
	if q.has("tomb"): # what somebody carried through the first age
		var old: Dictionary = q.tomb
		q.erase("tomb")
		G.hero.h.bag.append(old)
		G.say("Under the painted lid: %s. The painting shows somebody taller." % old.name, Color.GOLD)
	G.progress("clear", q.id)
	var after := Country.cleared(world, q, G.nation())
	if after != "": G.say(after, Color.KHAKI)
	var thread := Fate.clue_at(world, "poi", q.id)
	if not thread.is_empty(): G.find_thread(thread)
	G.did("site", str(q.id))
	if q.kind in ["ruin", "barrow", "cave"]: G.find_manual(q)
	Keepsakes.ground(q)
	Sfx.play("level")

func _poi_mesh(q: Dictionary) -> Node3D:
	var b := MB.new()
	var r := RandomNumberGenerator.new()
	r.seed = q.seed
	var stone := Color(0.5, 0.49, 0.47)
	var o := at(q.pos)
	var col: Color = DB.COLORS[q.theme]
	var fires := []
	var parts := []
	var foot := func(p: Vector3) -> float: return ground(p.x, p.z)
	match q.kind:
		"barrow":
			Sites.barrow(b, o, foot, col, r)
			add_obstacle([o.x, o.z - 5, 5.8])
		"marvel":
			match q.form:
				"tree": Marvels.tree(b, o, foot, r)
				"arch": Marvels.arch(b, o, r)
				"bones": Marvels.bones(b, o, foot, r)
				_: Marvels.stones(b, o, foot, col, r)
			if q.form in ["tree", "arch"]: for s in ([0] if q.form == "tree" else [-19, 19]): add_obstacle([o.x + s, o.z, 4.0, -1000 - q.id])
		"cave":
			Sites.cave(b, o, foot, r)
			add_obstacle([o.x, o.z - 6, 5.5])
		"ruin":
			Sites.ruin(b, o, foot, r)
		"camp":
			var camp_ := MB.new()
			for h in Sites.camp(camp_, 5, Color(0.35, 0.12, 0.1), Color(0.8, 0.7, 0.5), func(p: Vector3) -> float: return land.ground(q.pos.x + p.x, q.pos.y + p.z) - o.y, q.seed, true): fires.append(o + h)
			var tents := camp_.node()
			tents.position = o
			parts.append(tents)
		"lair":
			Marvels.lair(b, o, foot, r)
			fires.append(o + Vector3(-1.5, 0, 0.5))
		"shrine":
			Marvels.shrine(b, o, foot, col, r)
			add_obstacle([o.x, o.z, 1.0])
	if q.kind in ["camp", "lair"]:
		var w := add_work(-1000 - q.id, "tower" if q.kind == "camp" else "ley", q.pos + Vector2(4.5, -5.5), Vector2(-0.6, 0.8), q.theme if q.theme in DB.MAGIC else "any", 4.6)
		draw_work(b, w, w.pos, Color(0.35, 0.12, 0.1))
	var n := b.node()
	n.visibility_range_end = 560 if q.kind != "marvel" else 1800
	for x in parts: n.add_child(x)
	for x in fires: ambience.flame(n, x)
	if q.kind in ["shrine", "camp"]:
		var l := OmniLight3D.new()
		l.position = o + Vector3(0, 3.3, 0)
		l.light_color = col if q.kind == "shrine" else Color(1, 0.6, 0.3)
		l.omni_range = 13
		l.light_energy = 2.0
		n.add_child(l)
	return n

func enter_dungeon(q: Dictionary, from_shaft := false) -> void:
	if live: return
	_go_in()
	env.ambient_light_color = Color(0.50, 0.50, 0.62)
	env.ambient_light_energy = 0.55
	env.fog_light_color = {"barrow": Color(0.035, 0.045, 0.07), "cave": Color(0.03, 0.055, 0.055), "ruin": Color(0.06, 0.055, 0.045)}[q.kind]
	env.fog_density = 0.022
	dungeon = Dungeon.new()
	add_child(dungeon)
	dungeon.build(self, q)
	player.position = dungeon.shaft_landing if from_shaft else dungeon.entry
	player.yaw = dungeon.shaft_yaw if from_shaft else dungeon.entry_yaw
	sync_retinue()
	G.say("You enter %s" % q.name, Color.KHAKI)

## Any house in a town. Your people wait in the street, unless there is something in there to fight.
func enter_house(q: Dictionary) -> void:
	if live or dungeon: return
	q["back"] = player.yaw + PI
	var day := World.daylight(world.s.hour)
	_go_in()
	env.ambient_light_color = Color(0.86, 0.80, 0.72) if day else Color(0.42, 0.46, 0.66)
	env.ambient_light_energy = 0.50 if day else 0.26
	env.fog_light_color = Color(0.10, 0.085, 0.07) if day else Color(0.02, 0.02, 0.035)
	env.fog_density = 0.006
	dungeon = Interior.new()
	add_child(dungeon)
	dungeon.build(self, q)
	player.position = dungeon.entry + Vector3(0, 0, -1.3) # clear of the door, so that you can see past your own shoulder
	player.yaw = dungeon.entry_yaw
	player.pitch = -0.08
	player.vel = Vector3.ZERO
	if q.house.trouble in Interior.FOES: sync_retinue()
	player._camera(1.0)
	Sfx.play("creak")
func leave_house() -> void: if dungeon and dungeon.indoors: leave_dungeon()

func _go_in() -> void: # the outdoors is put away, and what the sky looked like is written down
	player.set_mounted(false)
	sparks.clear()
	_clear_people()
	outdoors.visible = false
	sun.visible = false
	_above = [env.fog_light_color, env.fog_density, env.fog_sky_affect, env.ambient_light_color, env.ambient_light_energy]
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK

func leave_dungeon(at_surface := Vector2.INF) -> void:
	var q := dungeon.q
	if dungeon is Interior: prowl.left(dungeon)
	dungeon.queue_free()
	sparks.clear()
	dungeon = null
	spots.clear()
	outdoors.visible = true
	sun.visible = true
	env.background_mode = Environment.BG_SKY
	env.fog_enabled = true
	env.fog_light_color = _above[0]
	env.fog_density = _above[1]
	env.fog_sky_affect = _above[2]
	env.ambient_light_color = _above[3]
	env.ambient_light_energy = _above[4]
	if q.kind == "night":
		place_player(q.pos)
		player.yaw = q.back
	elif q.kind == "house":
		place_player(q.pos)
		player.yaw = q.back
		player._camera(1.0) # a panel may open before the next frame
		Sfx.play("creak")
	else: place_player(q.pos + Vector2(0, 7) if at_surface == Vector2.INF else at_surface + Vector2(0, 2.7))

# ---------------------------------------------------------------- interaction
func siege_join_block(b: Dictionary) -> String:
	if not world.staged(b) or not towns.has(b.sid): return "Approach the settlement to join."
	return G.logistics_block(b.pos, World.radius(world.s.setts[b.sid]) + 86.0)

func join_siege(id: int) -> void:
	var b := world.battle(id)
	if not siege_join_block(b).is_empty(): return
	G.ui.close()
	live = LiveBattle.new()
	live.start(self, b)

func interact_spot() -> Dictionary:
	var best := {}
	var bd := 3.6
	var list: Array = spots
	if not player.perch.is_empty(): return {"label": "Climb down   ([Space] leaps)", "do": player.descend}
	if dungeon == null:
		list = []
		for w in works:
			if w.kind == "tower" and w.base.distance_squared_to(player.position) < 9.0: list.append({"pos": w.base, "label": "Climb the tower", "do": func():
				player.set_mounted(false)
				player.climb(w, true)
				Sfx.play("step")})
		for sid in towns:
			var r: Ramparts = towns[sid].ramparts
			if r == null or not world.at_war(player.side, towns[sid].t.owner): continue
			for l in r.lamps: if l.lit and flat(towns[sid]._org + l.foot).distance_to(flat(player.position)) < 3.4:
				list.append({"pos": player.position, "label": "Lower the ward-lantern and smother it", "do": r.douse.bind(l.q, 1.0, player)})
			for l in r.ladders: if flat(towns[sid]._org + l.foot).distance_to(flat(player.position)) < 2.6:
				list.append({"pos": player.position, "label": "Climb over the wall", "do": player.scale_wall.bind(towns[sid]._org + l.top, towns[sid]._org + l.inside)})
	if dungeon == null: list.append_array(fairground.gate_spots())
	if live and live.hinge: list.append_array(live.hinge.spots())
	if live and live.bells: list.append_array(live.bells.spots())
	if dungeon == null and live == null:
		if not in_danger:
			var handover := DelveCache.handover_spot(self)
			if not handover.is_empty(): list.append(handover)
			for g in world.s.get("graves", []):
				if g.left > 0.0 and graves.has(g.id): list.append({"pos": at(g.pos), "r": 14.0, "label": "Bury the dead: %d still lie here (4 hours)" % g.left, "do": G.bury.bind(g)})
				elif g.has("place") and graves.has(g.id): list.append({"pos": at(g.pos), "r": 6.0, "label": g.place, "do": G.say.bind("%d people lie here." % g.n, Color.LIGHT_GRAY)})
		if not player.mounted and not in_danger:
			for patch in _near_herbs:
				if patch.node and patch.node.visible and patch.pos.distance_squared_to(player.position) < 13.0:
					list.append({"pos": patch.pos, "label": "Gather " + HERB_NAMES[patch.biome], "do": _gather.bind(patch)})
		list.append_array(destinies.spots())
		if not in_danger: list.append_array(third.spots())
		if crossing.node: list.append_array(crossing.spots())
		if not in_danger: list.append_array(wayside.spots() + fairground.spots() + terrace.spots() + beacon.spots() + alley.spots() + guildwork.spots() + auction.spots() + breadline.spots() + citywork.spots() + prowl.spots() + strangers.spots() + wartable.spots() + molehunt.spots() + moot.spots() + surveyor.spots() + ringwork.spots() + chartering.spots() + bench.spots() + runner.spots() + picket.spots() + council.spots() + envoy.spots() + courier.spots())
		if not in_danger: list.append_array(cast.spots() + fires.spots() + morrow.spots() + dog.spots() + towers.spots() + papers.spots() + keeping.spots())
		if not in_danger: for a in actors: if a.pid >= 0 and not a.dead and a.calm and a.position.distance_squared_to(player.position) < 7.0:
			var who := Folk.person(world, a.pid)
			list.append({"pos": a.position, "r": 2.6, "label": "Talk to " + Folk.title(who), "do": G.ui.open_person.bind(who)})
		var here: String = room_at(player.position).get("id", "")
		for sid in towns:
			if towns[sid].position.distance_to(player.position) < World.radius(world.s.setts[sid]) + 20.0 and world.s.setts[sid].battle < 0:
				for s in towns[sid].services:
					if s.get("room", "") != here: continue
					var shut: String = Town.closed(s.kind, world.s.hour)
					list.append(s if shut == "" else {"pos": s.pos, "label": "%s: %s" % [s.label, shut], "do": prowl.shut.bind(sid, s)})
		for id in pois:
			var q: Dictionary = world.s.pois[id]
			var def: Dictionary = DB.POIS[q.kind]
			if q.has("shaft") and q.shaft.distance_squared_to(flat(player.position)) < 49.0:
				list.append({"pos": at(q.shaft), "r": 7.0, "label": "Climb down into " + q.name, "do": enter_dungeon.bind(q, true)})
			if q.pos.distance_to(flat(player.position)) > 14.0: continue
			if def.get("dungeon", false): list.append({"pos": at(q.pos), "r": 7.0, "label": "Enter %s%s" % [q.name, "  (cleared)" if q.cleared > 0.0 else "  (danger %d)" % (q.tier + 1)], "do": enter_dungeon.bind(q)})
			elif q.kind in ["shrine", "marvel"] and q.cleared < 0.0: list.append({"pos": at(q.pos), "r": 5.0, "label": "%s %s" % ["Pray at" if q.kind == "shrine" else "Stand beneath", q.name], "do": _pray.bind(q)})
		for id in camps:
			var a := world.army(id)
			if a.nation == G.nation() and not camps[id].moving: list.append({"pos": at(a.pos), "r": 9.0, "label": "Speak with %s, commander of the %s" % [a.commander, a.name], "do": func(): G.ui.open_camp(a)})
			elif world.at_war(a.nation, G.nation()) and not camps[id].moving and not World.daylight(world.s.hour) and world.s.hour > a.get("burned", -99.0) + 20.0: list.append({"pos": at(a.pos), "r": 24.0, "label": "Burn the stores of the sleeping %s" % a.name, "do": burn_stores.bind(a)})
			if world.at_war(a.nation, G.nation()) and not camps[id].moving and not World.daylight(world.s.hour) and world.s.hour > a.get("burned", -99.0) + 20.0 and a.has("glass") and Relics.of_host(world, a).get("known", false): list.append({"pos": at(a.pos + Vector2(9, 0)), "r": 8.0, "label": "Go in with soft boots, for what %s wears" % a.captain.name, "do": Keepsakes.lift.bind(a)})
		for id in _wagons:
			var c := world.logistics.convoy(id)
			if not c.is_empty() and c.pos.distance_to(flat(player.position)) < 15.0:
				list.append({"pos": at(c.pos), "r": 10.0, "label": "Speak to the convoy" if not world.at_war(c.nation, G.nation()) else "Size up the enemy convoy", "do": G.ui.open_convoy.bind(id)})
		for post in world.s.posts:
			if post.pos.distance_to(flat(player.position)) < 12.0 and (post.owner != G.nation() or post.until < world.s.hour + 24.0):
				list.append({"pos": at(post.pos), "r": 10.0, "label": "Secure " + world.logistics.post_name(post), "do": G.claim_road_post.bind(post)})
			elif post.kind == "watch" and post.owner == G.nation() and post.pos.distance_squared_to(flat(player.position)) < 100.0:
				list.append({"pos": at(post.pos), "r": 10.0, "label": "Scan the country from the ridge watch", "do": G.read_watch.bind(post)})
		if list.all(func(spot): return spot.pos.distance_to(player.position) > spot.get("r", 3.6)):
			for b in world.s.battles:
				if siege_join_block(b).is_empty():
					return {"label": "Join the battle for " + world.s.setts[b.sid].name, "do": join_siege.bind(b.id)}
	for s in list:
		var dd: float = s.pos.distance_to(player.position) - s.get("r", 3.6) + 3.6
		if dd < bd:
			bd = dd
			best = s
	if best.is_empty() and dungeon == null and live == null and not player.mounted and not in_danger: # footprints wait until there is nothing else to do here
		var book := TenNights.book_here(world, flat(player.position))
		if not book.is_empty() and not TenNights.learned(G.hero.h).has(book.id): return Keepsakes.aloud(book)
		for s in trail_signs.spots(): if best.is_empty() or s.pos.distance_squared_to(player.position) < best.pos.distance_squared_to(player.position): best = s
	return best

func _pray(q: Dictionary) -> void:
	q.cleared = world.s.hour
	var m := {}
	DB.add_mods(m, DB.SITES[q.theme][0][1], 0.7)
	DB.add_mods(G.hero.h.blessings, m)
	G.hero.refresh(world)
	fx_ring(at(q.pos), 7.0, DB.COLORS[q.theme])
	Sfx.play("faith")
	G.say("An old power settles in you, for good: %s" % DB.mods_text(m), DB.COLORS[q.theme])
	if q.has("why"): G.say(q.why, Color.KHAKI)
	Country.cleared(world, q, G.nation())
	G.did("marvel" if q.kind == "marvel" else "site", str(q.id))
	if q.get("form", "") == "stones": Keepsakes.stones(q)
	if q.kind == "marvel" or Crafts.rank(G.hero.h, "lore") >= 2: G.learn_word("It was carved where only somebody kneeling would see it")

# ---------------------------------------------------------------- combat
func has_flag(a: Actor, f: String) -> bool:
	if a.is_player: return player.hero.flag(f) or player.mod(f) > 0.0
	if a.side < 0 or a.side >= world.s.nations.size(): return false
	return world.boons(a.side).mods.has(f) and randf() < Boons.ALLY_SHARE # soldiers get a share here too

const CONDUCT := 1.25         # your frost and storm on somebody who is both chilled and shocked. The perk and the land's gift do more, and for every blow
const STAFF_MANA := 3.0
func hit(att: Actor, tgt: Actor, amount: float, skill: String, o := {}) -> float:
	if tgt.dead or (att and not hostile(att, tgt)): return 0.0
	var h: Hero = player.hero
	var by_me := att == player
	if att and o.has("area") and skill in DB.MAGIC: amount *= _ward(att, tgt.position, skill)
	if tgt == player:
		if player.dodge_t > 0.0: return 0.0
		amount *= world.diff().in
		if att: sentences.struck(att)
	var crit := false
	if att and not o.get("dot", false):
		var cc := h.st("crit") + player.mod("crit") if by_me else att.crit
		crit = randf() < cc
		if by_me and player.veil > 0.0:
			var stays: bool = player.mod("f_unseen") > 0.0
			if not stays or not arts.struck:
				amount *= 3.0 if skill == "shadow" else 2.0
				crit = true
			if stays: arts.struck = true
			else: player.veil = 0.0
		if tgt.hp >= tgt.max_hp - 0.5 and has_flag(att, "f_first_strike"): crit = true
		if crit: amount *= 1.6 + (h.st("crit_dmg") + player.mod("crit_dmg") if by_me else 0.0)
		if tgt.hp < tgt.max_hp * 0.3 and has_flag(att, "f_execute"): amount *= 1.5
		if tgt.status.has("burn") and skill == "archery" and has_flag(att, "f_ignite_arrows"): amount *= 1.3
		# where each of them stands, and what they sit on
		if not att.perch.is_empty() and o.has("shot"): amount *= 1.25
		if att.ley != "" and skill in DB.MAGIC: amount *= 1.5 if att.ley == skill else 1.25
		var blow: bool = not o.has("shot") and not skill in DB.MAGIC and not o.has("reflect") and att.position.distance_to(tgt.position) < 6.5 # hand to hand, not a rain of arrows
		if att.banner and blow: amount *= 1.2
		if blow and att.gallop() > 0.0 and not tgt.cover and tgt.d.look != "spear":
			amount *= 1.0 + 0.9 * att.gallop()
			if att.gallop() > 0.7: o["stagger"] = maxf(o.get("stagger", 0.0), 0.5)
		if blow and tgt.mounted and att.d.look == "spear": amount *= 1.9
		if o.has("shot"): amount *= (0.5 if tgt.cover or tgt.order == "shields" and tgt.leader else 1.0) * (0.55 if not tgt.perch.is_empty() else 1.0)
	if att and live and live.great: amount *= live.great.blow(att, tgt)
	if tgt.status.has("mark"): amount *= 1.5
	if tgt.status.has("shock"): amount *= 1.12
	if att and tgt.status.has("shock") and tgt.chill > 0.0:
		if has_flag(att, "f_superconduct"): amount *= 1.4
		elif by_me and skill in ["frost", "storm"]: amount *= CONDUCT
	if tgt.side >= 0 and tgt.side != G.nation() and tgt.side < world.s.nations.size() and att and att.side == G.nation():
		amount *= 1.0 - minf(world.boons(tgt.side).wards.get(skill, 0.0) * world.diff().ward, 0.6)
	if not o.get("true", false): amount *= 100.0 / (100.0 + maxf(tgt.armor + (25.0 if tgt.cover else 0.0) + (0.0 if tgt.is_player else tgt.mod("armor")), 0.0))
	if tgt == player and player.blocking and att:
		var to := (att.position - player.position).normalized()
		if to.dot(Basis(Vector3.UP, player.yaw) * Vector3.FORWARD) > 0.1:
			var stop := clampf(0.45 + h.st("block"), 0.0, 0.92)
			var stopped := amount * stop
			if h.sp > 2.0:
				h.sp = maxf(h.sp - stopped * 0.45, 0.0)
				amount -= stopped
				sound("clang", tgt.position)
				h.gain("bulwark", 1.5 + stopped * 0.35, world)
				if h.flag("f_block_heal"): heal(player, 3.0 + h.st("max_hp") * 0.02)
				if h.flag("f_block_nova") and not player.cds.has("_nova"):
					player.cds["_nova"] = 1.5
					fx_ring(player.position, 5.0, DB.COLORS.faith)
					for e in near(player.position, 5.0):
						if hostile(player, e): hit(player, e, player.damage("faith") * 1.1, "faith", {"stagger": 0.6, "ability": true})
	if tgt.absorb > 0.0:
		var eat := minf(tgt.absorb, amount)
		tgt.absorb -= eat
		amount -= eat
	if tgt.brain: amount = tgt.brain.taken(amount, att, skill if o.get("ability", false) else "")
	_wound(tgt, amount, att)
	if o.get("dot", false): return amount
	if tgt == player and player.mounted and not player.dead and (amount > player.max_hp * 0.2 or o.get("stagger", 0.0) >= 0.5 and amount > player.max_hp * 0.08): player.thrown()
	if tgt == player:
		player.shake = minf(0.2 + amount * 0.02, 0.8)
		sound("hurt", tgt.position)
	elif tgt.position.distance_to(player.position) < 30.0: sound("hit", tgt.position)
	sparks.hurt(tgt, skill, amount, crit)
	if by_me or tgt == player: number(tgt, amount, crit, Color(1, 0.45, 0.4) if tgt == player else DB.COLORS.get(skill, Color.WHITE))
	if att == null: return amount
	if by_me: player.target = tgt # your followers see who you are fighting
	if tgt != player and not att.dead and not (att == player and player.veil > 0.0): _cry_out(tgt, att)
	if att.gallop() > 0.3 and tgt.d.look == "spear" and not tgt.dead and not o.has("shot") and not o.has("reflect") and not skill in DB.MAGIC and att.position.distance_to(tgt.position) < 6.5:
		hit(tgt, att, tgt.dmg * 1.1 * att.gallop(), "command", {"reflect": true}) # riding onto a braced spear
	if att.leader == player: h.gain("command", amount * 0.07, world)
	if by_me:
		h.gain(skill, minf(amount, tgt.max_hp) * 0.16, world)
		if o.get("weak", false): h.mp = minf(h.mp + STAFF_MANA, h.st("max_mp")) # plain staff bolts draw mana back
		var leech: float = h.st("lifesteal") + o.get("leech", 0.0)
		if leech > 0.0: heal(player, amount * leech, false)
	if (tgt.boss and randf() < 0.65) == false: tgt.stagger = maxf(tgt.stagger, o.get("stagger", 0.0) * (0.4 if tgt.is_player or tgt.boss else 1.0))
	for k in ["status", "status2"]:
		if o.get(k, "") != "": afflict(att, tgt, o[k], amount)
	if skill in ["blade", "great"] and o.get("melee", not by_me) and has_flag(att, "f_ignite_blade"): afflict(att, tgt, "burn", amount)
	if skill == "shadow" and has_flag(att, "f_poison"): afflict(att, tgt, "poison", amount)
	if by_me and not o.has("reflect") and player.mod("f_ember") > 0.0: afflict(att, tgt, "burn", amount)
	if tgt.mod("f_weight") > 0.0: tgt.stagger = 0.0
	if not att.dead and has_flag(tgt, "f_thorns") and not o.has("reflect"): hit(tgt, att, amount * 0.25, "bulwark", {"reflect": true})
	if has_flag(tgt, "f_frost_armor") and not o.has("reflect") and att.position.distance_to(tgt.position) < 5.0: afflict(tgt, att, "chill", amount)
	if skill == "great" and (tgt.chill > 0.5 or tgt.status.has("freeze")) and not o.has("shatter") and has_flag(att, "f_shatter"):
		fx_ring(tgt.position, 3.5, DB.COLORS.frost)
		sound("frost", tgt.position)
		for e in near(tgt.position, 3.5):
			if hostile(att, e): hit(att, e, amount * 0.6, "frost", {"shatter": true, "reflect": true})
	if skill == "storm" and not o.has("cond") and has_flag(att, "f_conduct"):
		for e in near(tgt.position, 6.0):
			if e != tgt and hostile(att, e):
				fx_beam(tgt.chest(), e.chest(), DB.COLORS.storm)
				hit(att, e, amount * 0.35, "storm", {"cond": true, "status": "shock"})
				break
	return amount

## Ward-lanterns swallow most of a spell cast over the ground they guard. Forcing it costs the caster blood.
var _burned := 0.0
func _ward(att: Actor, p: Vector3, skill: String) -> float:
	for sid in towns:
		var t: Town = towns[sid]
		if t.ramparts == null or not foes(att.side, t.t.owner): continue
		var k := t.ramparts.through(p, skill)
		if att == player and Company.has(player.hero, "wardbreaker"): k = lerpf(k, 1.0, 0.35)
		if k >= 0.99: continue
		if att == player and Time.get_ticks_msec() > _burned:
			_burned = Time.get_ticks_msec() + 900.0
			var burn: float = player.max_hp * 0.05 * (1.0 - k)
			if player.hero.hp > burn + 1.0: player.hero.hp -= burn
			G.say("The ward-lanterns of %s drink your spell, and it burns you. Put out the light over this wall first." % t.t.name, Color.ORANGE)
		return k
	return 1.0

## One who is struck calls on those standing idle nearby.
func _cry_out(t: Actor, by: Actor) -> void:
	if not t.smart or t.side < 0: return
	for a in near(t.position, 16.0):
		if a != t and a != player and a.smart and a.side == t.side and not a.calm and a.leader == null and not is_instance_valid(a.target): a.target = by

## Hostile spells falling on someone, once there has been time to notice them.
func danger(a: Actor) -> Array:
	return _rains.filter(func(s): return foes(s.side, a.side) and s.age >= HEED and Vector2(a.position.x - s.p.x, a.position.z - s.p.z).length() < s.r + 0.5)

func afflict(att: Actor, t: Actor, kind: String, amount: float) -> void:
	var p := 1.0 + (player.hero.st("status") if att == player else 0.0)
	match kind:
		"chill":
			t.chill = minf(t.chill + 1.2 * p, 5.0)
			if t.chill >= 5.0 and not t.boss and not t.is_player:
				t.status["freeze"] = 1.8 * p
				t.chill = 2.0
		"freeze":
			t.chill = 4.0
			if not t.is_player: t.status["freeze"] = (0.7 if t.boss else 2.4) * p
		"burn", "poison":
			t.status[kind] = 4.0 if kind == "burn" else 6.0
			t.dot[kind] = maxf(t.dot.get(kind, 0.0), (2.0 + amount * (0.13 if kind == "burn" else 0.1)) * p)
			t.dot_src = att
		"shock": t.status["shock"] = 5.0 * p
		"mark": t.status["mark"] = 8.0

func dot_damage(t: Actor, amount: float, kind: String) -> void:
	var src: Actor = t.dot_src if is_instance_valid(t.dot_src) else null
	if t == player: amount *= world.diff().in
	elif t.brain: amount = t.brain.taken(amount, src, "")
	_wound(t, amount, src)
	if src == player: player.hero.gain("fire" if kind == "burn" else "shadow", amount * 0.12, world)

func _wound(t: Actor, amount: float, by: Actor) -> void:
	if t.dead or amount <= 0.0: return
	if t.mod("f_weight") > 0.0: amount = clampf((player.hero.hp if t == player else t.hp) - 1.0, 0.0, amount) # somebody has hold of it
	if t == player:
		var h := player.hero
		h.hp -= amount
		if h.hp <= 0.0:
			if h.flag("f_last_stand") and world.s.hour - h.h.last_stand > 12.0:
				h.h.last_stand = world.s.hour
				h.hp = h.st("max_hp") * 0.35
				G.say("You refuse to fall!", Color.GOLD)
				fx_ring(player.position, 6.0, Color.GOLD)
				return
			h.hp = 0.0
			h.h["taken_by"] = by.side if by and is_instance_valid(by) and by.side != Actor.MONSTER and not by.d.get("beast", false) else -1
			if by and is_instance_valid(by) and not by.captain.is_empty(): Captains.beat_player(world, by.captain, h.h.name)
			_player_dies()
		return
	t.hp -= amount
	if by and t.target == null and not t.calm and not by.dead: t.target = by
	if t.hp <= 0.0: _die(t, by)

func _die(t: Actor, by: Actor) -> void:
	t.dead = true
	t.spared = by == player and player.mod("f_careful") > 0.0 and OldArts.anybody(t)
	if not t.spared: sparks.leave(t)
	elif t.mounted: t.unsaddle()
	if by and is_instance_valid(by) and t.status.has("burn") and has_flag(by, "f_burn_explode"):
		fx_ring(t.position, 4.0, DB.COLORS.fire)
		sound("boom", t.position)
		t.status.erase("burn")
		for e in near(t.position, 4.0):
			if hostile(by, e): hit(by, e, t.max_hp * 0.22, "fire", {"reflect": true})
	if t._mark: t._mark.visible = false
	if live: live.on_death(t, by)
	if not t.member.is_empty():
		player.hero.h.retinue.erase(t.member)
		if live: live.fallen.append(t.member)
		G.say("%s the %s has fallen" % [t.member.name, t.d.name], Color.TOMATO)
	var mine: bool = by == player or (by != null and is_instance_valid(by) and by.leader == player)
	if mine:
		var h := player.hero
		var worth := 0.45 if live and live.b.sid >= 0 else 1.0 # there are a great many of them in a siege
		if t.spared: h.h["honour"] = h.h.get("honour", 0.0) + 0.15
		else: h.h.kills += 1
		h.gain_level_xp(t.d.get("xp", 12) * (3.0 if t.boss else 1.0) * worth)
		if by == player:
			if h.flag("f_rage"):
				player.rage = mini(player.rage + 1, 5)
				player.rage_t = 8.0
			if h.flag("f_kill_stealth"): player.veil = maxf(player.veil, 3.0)
		else: h.gain("command", 8.0, world)
		if not t.d.get("beast", false) and not t.spared: G.earn(randf_range(3, 9) * (6.0 if t.boss else 1.0) * worth)
		if t.side >= 0 and t.side != Actor.MONSTER and world.at_war(t.side, G.nation()):
			G.progress("slay")
			h.h.influence += 0.3 * worth
		if not t.d.get("beast", false) and not t.spared and randf() < (0.05 * worth if not t.boss else 0.6):
			var it := DB.make_item(G.rng, DB.SKILLS[randi() % 10] if randf() < 0.6 else t.d.skill, clampi(h.h.level / 6, 0, 4))
			h.h.bag.append(it)
			G.say("Looted: " + it.name, DB.RARITY_COLORS[it.rarity])
		elif randf() < 0.09 * worth:
			h.h.potions["health" if randf() < 0.6 else "mana"] += 1
			G.say("Found a potion", Color.PLUM)
	if t.poi >= 0: _poi_check(t.poi)
	if t.hunt >= 0: G.wolf_down(t.hunt)
	if t.rival >= 0: G.duel_won(t.rival)
	if t.brain and t.brain.on_end.is_valid(): t.brain.on_end.call()
	destinies.rank_falls(t)
	if dungeon: dungeon.on_death(t)

func _player_dies() -> void:
	player.set_mounted(false)
	if not player.perch.is_empty(): player.descend()
	player.dead = true
	player.dead_t = 0.0
	_dead_wait = 0.0
	Sfx.play("boom")
	G.say("You fall.", Color.TOMATO)

func _respawn() -> void:
	if Dispatch.rec(world).get("stage", "") == "post":
		_dead_wait = -9999.0
		return G.dispatch_fall()
	if last.on() and live == null: return last.pick_up()
	var h := player.hero
	if live: live.release(true)
	if dungeon: leave_dungeon()
	destinies.player_fell()
	var lost := int(h.h.gold * world.diff().death)
	h.h.gold -= lost
	h.hp = h.st("max_hp") * 0.6
	player.dead = false
	player.model.rotation = Vector3.ZERO
	player.status.clear()
	player.buffs.clear()
	player.chill = 0.0
	G.pass_time(10.0) # first let the night pass, then see which towns are still ours
	var home := world.nearest_sett(flat(player.position), func(t): return t.owner == G.nation() and t.battle < 0)
	if home.is_empty(): home = world.nearest_sett(flat(player.position))
	if G.woke_elsewhere(lost): return
	place_player(home.pos + Vector2(0, 7))
	G.say("You wake in %s, %d gold lighter. The war did not wait." % [home.name, lost], Color.KHAKI)
	_paid(home.id)
func _paid(sid: int) -> void: # and somebody did, for you to be lying here
	var got := OldTales.fell(world, sid)
	if got.has("hours"): G.pass_time(got.hours)
	if got.has("hp"): player.hero.hp = player.hero.st("max_hp") * got.hp
	if got.has("say"): G.say(got.say, Color.THISTLE)

func heal(t: Actor, amount: float, show_n := true) -> float:
	if t.dead: return 0.0
	var before: float = player.hero.hp if t == player else t.hp
	if t == player: player.hero.hp = minf(player.hero.hp + amount, player.hero.st("max_hp"))
	else: t.hp = minf(t.hp + amount, t.max_hp)
	var got := (player.hero.hp if t == player else t.hp) - before
	if show_n and got > 1.0 and t.position.distance_to(player.position) < 40.0: number(t, got, false, Color(0.5, 1, 0.5))
	return got

func shoot(att: Actor, from: Vector3, v: Vector3, amount: float, o: Dictionary, kind: String) -> void:
	var n := MeshInstance3D.new()
	var col: Color = DB.COLORS.get(o.skill, Color.WHITE)
	if kind == "arrow":
		var st: String = o.get("status", "")
		n.mesh = Models.arrow({"burn": DB.COLORS.fire, "chill": DB.COLORS.frost, "shock": DB.COLORS.storm, "poison": Color.LIME_GREEN}.get(st, Models.LINEN))
	else:
		var s := SphereMesh.new()
		s.radius = 0.4 if kind == "big" else 0.17
		s.height = s.radius * 2
		s.radial_segments = 8
		s.rings = 4
		n.mesh = s
		n.material_override = glow(col.lerp(Color.WHITE, 0.3))
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	n.position = from
	if kind != "arrow": sparks.trail(n, col, 0.4 if kind == "big" else 0.2)
	if v.length_squared() > 1.0 and absf(v.normalized().y) < 0.98: n.look_at(from + v)
	o["shot"] = true
	if kind == "arrow" and att != player and Powers.missing(world) and randf() < 0.6: v += Vector3.UP * v.length() * 0.13 # over their heads. It is a very odd thing
	_shots.append({"node": n, "v": v, "att": att, "side": att.side, "amount": amount, "o": o, "t": 2.2, "hit": [], "g": 5.0 if kind == "arrow" else 0.0, "trail": 0.0, "col": col})

func _tick_shots(dt: float) -> void:
	for s in _shots.duplicate():
		s.t -= dt
		s.v.y -= s.g * dt
		var a: Vector3 = s.node.position
		var b: Vector3 = a + s.v * dt
		var gone: bool = s.t <= 0.0
		var lands := false
		if not is_instance_valid(s.att): gone = true
		else:
			for e: Actor in around(a, b, 3.0): # wide enough for the broadest body and a step taken since the roll
				if e.dead or e in s.hit or not hostile(s.att, e): continue
				var c: Vector3 = Geometry3D.get_closest_point_to_segment(e.chest(), a, b)
				var dd := c - e.chest()
				if absf(dd.y) < e.height * 0.55 and Vector2(dd.x, dd.z).length() < e.radius + 0.3:
					s.hit.append(e)
					if s.o.has("blast"):
						_blast(s, c)
						gone = true
					else:
						hit(s.att, e, s.amount, s.o.skill, s.o)
						if not s.o.has("pierce"): gone = true
					break
			if not gone and s.v.y > -20.0: # up on the walls hang the lanterns
				for sid in towns: if towns[sid].ramparts and towns[sid].ramparts.struck(a, b, s.att): gone = true
			if not gone and (b.y < ground(b.x, b.z) or solid(b) or solid(a.lerp(b, 0.5))):
				if s.o.has("blast"): _blast(s, a)
				else: lands = s.g > 0.0
				if s.g == 0.0: sparks.burst(a, s.col, 9, 3.5)
				gone = true
		if gone:
			if lands: sparks.stick(s.node, s.v)
			else: s.node.queue_free()
			_shots.erase(s)
			continue
		s.node.position = b
		if s.v.length_squared() > 1.0 and absf(s.v.normalized().y) < 0.98: s.node.look_at(b + s.v)

func _blast(s: Dictionary, p: Vector3) -> void:
	fx_ring(p, s.o.blast, s.col)
	fx_ball(p, s.o.blast * 0.5, s.col)
	sound("boom", p)
	s.o["area"] = true
	for e in near(p, s.o.blast + 0.8):
		if hostile(s.att, e): hit(s.att, e, s.amount, s.o.skill, s.o)

func chain(att: Actor, from: Vector3, amount: float, n: int, reach: float, status: String, toward := Vector3.INF) -> void:
	var done := []
	var p := from
	var search := toward if toward != Vector3.INF else from
	for i in n:
		var best: Actor = null
		var bd := (7.0 if toward != Vector3.INF else reach) if i == 0 else 10.0
		for e in actors:
			if e.dead or e in done or not hostile(att, e): continue
			var dd: float = e.position.distance_to(search if i == 0 else p)
			if dd < bd:
				bd = dd
				best = e
		if best == null:
			if i == 0 and toward != Vector3.INF: fx_beam(from, toward, DB.COLORS.storm)
			return
		fx_beam(p, best.chest(), DB.COLORS.storm)
		p = best.chest()
		done.append(best)
		hit(att, best, amount * pow(0.85, i), "storm", {"status": status, "ability": true, "area": true})

func rain(att: Actor, p: Vector3, r: float, amount: float, ticks: int, dur: float, o: Dictionary) -> void:
	o["area"] = true
	p.y = ground(p.x, p.z)
	var n := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = 0.12
	n.mesh = c
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.material_override = glow(DB.COLORS[o.skill], 0.28)
	add_child(n)
	n.position = p + Vector3(0, 0.15, 0)
	_rains.append({"node": n, "att": att, "side": att.side, "age": 0.0, "p": p, "r": r, "amount": amount, "n": ticks, "every": dur / ticks, "t": dur / ticks, "o": o})

func _tick_rains(dt: float) -> void:
	for s in _rains.duplicate():
		s.age += dt
		s.t -= dt
		if s.t > 0.0: continue
		s.t = s.every
		s.n -= 1
		var col: Color = DB.COLORS[s.o.skill]
		for i in 5:
			var q: Vector3 = s.p + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * s.r * 0.75
			q.y = ground(q.x, q.z)
			sparks.fall(q, s.o.skill, col)
		fx_ring(s.p, s.r, col)
		sound("boom" if s.n == 0 and s.amount > 60 else (s.o.skill if Sfx.DEFS.has(s.o.skill) else "bow"), s.p)
		if is_instance_valid(s.att):
			for e in near(s.p, s.r + 0.5):
				if hostile(s.att, e): hit(s.att, e, s.amount, s.o.skill, s.o)
		if s.n <= 0:
			s.node.queue_free()
			_rains.erase(s)

# ---------------------------------------------------------------- effects
func glow(col: Color, alpha := 1.0) -> StandardMaterial3D:
	var k := "%s%.1f" % [col.to_html(), alpha]
	if not _glow.has(k):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(col, alpha)
		if alpha < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_glow[k] = m
	return _glow[k]

func fx_ring(p: Vector3, r: float, col: Color) -> void: sparks.ring(p, r, col)
func fx_ball(p: Vector3, r: float, col: Color) -> void: sparks.ball(p, r, col)
func fx_beam(a: Vector3, b: Vector3, col: Color) -> void: sparks.beam(a, b, col)

func number(t: Actor, v: float, crit: bool, col: Color) -> void:
	if v < 0.5: return
	var l := Label3D.new()
	l.text = "%d%s" % [roundi(v), "!" if crit else ""]
	l.font_size = 72 if crit else 50
	l.pixel_size = 0.0075
	l.modulate = col.lightened(0.25)
	l.outline_size = 14
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	add_child(l)
	l.position = t.position + Vector3(randf_range(-0.4, 0.4), t.height + 0.4, 0)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", l.position.y + 1.3, 0.7)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.7).set_delay(0.25)
	tw.tween_callback(l.queue_free)

func sound(k: String, p: Vector3) -> void: Sfx.play(k, p.distance_to(player.position))

func _make_waterways() -> void:
	_river_mat = ShaderMaterial.new()
	_river_mat.shader = preload("res://src/gfx/river.gdshader")
	for river in land.rivers:
		var mesh := MB.new() # each stream about its own middle, so it stays sharp wherever it runs
		var water := mesh.surface(_river_mat)
		var points := PackedVector2Array()
		for q in river.points: points.append(q - river.anchor)
		var levels: PackedFloat32Array = river.levels
		var distance := 0.0
		for i in points.size() - 1:
			var a := points[i]
			var b := points[i + 1]
			var water_edge: float = river.width + 3.5
			var offset: Vector2 = (b - a).normalized().orthogonal() * water_edge
			var before: Vector2 = Vector2.ZERO if i == 0 else (a - points[i - 1]).normalized().orthogonal() * water_edge
			var after: Vector2 = Vector2.ZERO if i + 2 == points.size() else (points[i + 2] - b).normalized().orthogonal() * water_edge
			var left: Vector2 = offset if before == Vector2.ZERO else (offset + before) * 0.5
			var right: Vector2 = offset if after == Vector2.ZERO else (offset + after) * 0.5
			var a_left := Vector3(a.x + left.x, levels[i], a.y + left.y)
			var a_right := Vector3(a.x - left.x, levels[i], a.y - left.y)
			var b_left := Vector3(b.x + right.x, levels[i + 1], b.y + right.y)
			var b_right := Vector3(b.x - right.x, levels[i + 1], b.y - right.y)
			var length_m := a.distance_to(b)
			var profile: PackedFloat32Array = river.profile
			var largest_drop := 0.0
			var foot := Vector3.ZERO
			for step in Land.WATER_STEPS:
				var start := float(step) / Land.WATER_STEPS
				var end := float(step + 1) / Land.WATER_STEPS
				var from := i * Land.WATER_STEPS + step
				var upper_left := a_left.lerp(b_left, start)
				var upper_right := a_right.lerp(b_right, start)
				var lower_left := a_left.lerp(b_left, end)
				var lower_right := a_right.lerp(b_right, end)
				upper_left.y = profile[from]
				upper_right.y = profile[from]
				lower_left.y = profile[from + 1]
				lower_right.y = profile[from + 1]
				_water_quad(water, upper_left, upper_right, lower_left, lower_right, Color(0.14, 0.32, 0.38), distance + length_m * start, distance + length_m * end)
				var drop := upper_left.y - lower_left.y
				if drop > largest_drop:
					largest_drop = drop
					foot = (lower_left + lower_right) * 0.5
			if largest_drop >= 2.5:
				waterfalls.add(wayside.flows.size(), river.anchor + Vector2(foot.x, foot.z), foot.y, river.width, largest_drop, offset.normalized())
			distance += length_m
		var flow := mesh.node()
		flow.position = scene(river.anchor)
		flow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		outdoors.add_child(flow)
		wayside.flows.append({"node": flow, "river": wayside.flows.size()})
	for bridge in land.bridges: _bridge_model(bridge)

func _water_quad(builder: MB, a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color, start: float, end: float) -> void:
	var below := (a + b + c + d) * 0.25 - Vector3.UP * 12.0
	builder.tri(a, b, c, below, tint, PackedVector2Array([Vector2(0, start), Vector2(1, start), Vector2(0, end)]))
	builder.tri(b, d, c, below, tint, PackedVector2Array([Vector2(1, start), Vector2(1, end), Vector2(0, end)]))

func _bridge_model(q: Dictionary) -> void:
	var model := MB.new()
	var timber := model.surface(RegionalArt.material(RegionalArt.Surface.TIMBER), 2.15)
	var masonry := model.surface(RegionalArt.material(RegionalArt.Surface.STONE))
	var foot := scene(q.pos)
	var p := Vector3(0, q.height, 0)
	var direction := Vector3(q.dir.x, 0.0, q.dir.y)
	var yaw := atan2(-direction.z, direction.x)
	var rot := Vector3(0, yaw, atan(q.grade))
	var cross := direction.cross(Vector3.UP)
	var stone := Color(0.48, 0.46, 0.40)
	var steps := ceili(q.half * 2.0 / 1.25)
	var spacing: float = q.half * 2.0 / steps
	for i in steps:
		var along: float = -q.half + (i + 0.5) * spacing
		var mid: Vector3 = p + direction * along + Vector3.UP * (along * q.grade)
		timber.box(mid - Vector3.UP * 0.19, Vector3(spacing + 0.025, 0.38, 8.8), Models.WOOD.lightened((i % 3) * 0.055), rot)
		if i % 5 == 0:
			for side in [-1, 1]:
				timber.box(mid + cross * 4.15 * side + Vector3.UP * 0.50, Vector3(0.24, 1.35, 0.29), Models.WOOD, rot)
	for side in [-1, 1]:
		timber.box(p + cross * 4.15 * side + Vector3.UP, Vector3(q.half * 2.0, 0.22, 0.20), Models.WOOD, rot)
		timber.box(p + cross * 3.85 * side - Vector3.UP * 0.52, Vector3(q.half * 2.0, 0.46, 0.29), Models.WOOD.darkened(0.16), rot)
	for i in [-0.76, -0.25, 0.25, 0.76]:
		var base: Vector3 = p + (direction + Vector3.UP * q.grade) * (i * q.half)
		masonry.box(base - Vector3.UP * 3.4, Vector3(2.7, 6.3, 7.0), stone.lightened(0.13), Vector3(0, yaw, 0))
		masonry.box(base - Vector3.UP * 0.48, Vector3(3.0, 0.52, 7.6), stone.lightened(0.27), rot)
		for side in [-1, 1]:
			masonry.box(base + cross * side * 3.56 - Vector3.UP * 3.65, Vector3(1.90, 5.4, 1.90),
				stone.lightened(0.10), Vector3(0, yaw + PI / 4.0, 0))
	for side in [-1, 1]:
		var end: Vector3 = p + (direction + Vector3.UP * q.grade) * (q.half - 0.7) * side
		masonry.box(end - Vector3.UP * 0.47, Vector3(1.4, 0.9, 9.0), stone.lightened(0.18), rot)
	var whole := model.node()
	whole.position = foot
	outdoors.add_child(whole)
	for o in bridge_rails(q, -500000 - wayside.bridges.size()): add_obstacle(o)
	wayside.bridges.append(whole)

func bridge_rails(q: Dictionary, id: int) -> Array:
	var foot := scene(q.pos)
	var direction := Vector3(q.dir.x, 0.0, q.dir.y)
	var angle := atan2(direction.z, direction.x)
	var out := []
	for side in [-1, 1]:
		var rail: Vector3 = foot + direction.cross(Vector3.UP) * 4.17 * side
		out.append([rail.x, rail.z, q.half, 0.19, cos(angle), sin(angle), 1.15, id])
	return out

func _watch_model(p: Dictionary) -> Node3D:
	var node := Node3D.new()
	var model := MB.new()
	var stone := Color(0.46, 0.45, 0.39)
	var planks := Color(0.44, 0.31, 0.21)
	var level: float = land.ground(p.pos.x, p.pos.y)
	var foot := func(v: Vector3) -> float: return land.ground(p.pos.x + v.x, p.pos.y + v.z) - level
	var down := func(v: Vector3) -> Vector3: return Vector3(v.x, foot.call(v), v.z)
	if p.kind == "watch":
		var rr := RandomNumberGenerator.new()
		rr.seed = p.id + 5
		for i in 9: # the rock it was built on
			var q: Vector3 = down.call(Vector3(cos(i * 0.7) * 3.4, 0, sin(i * 0.7) * 3.4))
			Flora.clump(model, q, Vector3(1.5, 1.1, 1.5) * rr.randf_range(0.6, 1.1), Color(0.37, 0.36, 0.33), Color(0.58, 0.56, 0.51), rr, true, 0.17)
		var ashlar := model.surface(RegionalArt.material(RegionalArt.Surface.STONE), 2.4)
		var pale := Color("#a49c87")
		ashlar.cyl(Vector3.DOWN * 7.0, 4.0, 2.95, 7.2, pale.darkened(0.08), 14).cyl(Vector3.DOWN * 0.1, 2.95, 2.5, 5.4, pale, 14)
		ashlar.cyl(Vector3.UP * 4.75, 2.5, 3.0, 0.5, pale.darkened(0.06), 14).cyl(Vector3.UP * 5.25, 3.0, 3.0, 0.55, pale.lightened(0.05), 14)
		model.box(Vector3(0, 1.05, 2.85), Vector3(1.15, 2.1, 0.35), planks, Vector3(-0.1, 0, 0))
		for i in 3: model.surface(Dressing.pane()).box(Vector3(sin(i * 2.1 + 1.0), 0, cos(i * 2.1 + 1.0)) * 2.66 + Vector3.UP * 3.6, Vector3(0.36, 0.95, 0.25), Color("#585044"), Vector3(0, i * 2.1 + 1.0, 0))
		Building.lantern(model, Vector3(0.95, 2.0, 3.0), 0.0)
		Dressing.barrel(model, down.call(Vector3(-4.4, 0, 1.2)), 1.0)
		Dressing.woodpile(model, down.call(Vector3(-4.6, 0, -1.4)), 1.9, 1.8)
		Sites.spears(model, down.call(Vector3(4.6, 0, -0.6)), 0.4)
		for i in 9:
			var around := Vector2.from_angle(TAU * i / 9.0) * 2.62
			ashlar.box(Vector3(around.x, 6.1, around.y), Vector3(0.95, 0.75, 0.62), pale, Vector3(0, -TAU * i / 9.0 + PI / 2, 0))
	elif p.kind == "bridge":
		var style := RegionalArt.style_at(land, p.pos)
		var size := Vector3(4.8, 3.65, 3.8)
		var facing := Vector2.ZERO
		for bridge in land.bridges:
			if bridge.edge == Vector2i(p.a, p.b) or bridge.edge == Vector2i(p.b, p.a):
				facing = p.pos.direction_to(bridge.pos)
				break
		node.rotation.y = atan2(facing.x, facing.y) if not facing.is_zero_approx() else 0.0
		var brick := model.surface(RegionalArt.material(RegionalArt.Surface.STONE))
		brick.box(Vector3(0, -0.39, 0), Vector3(5.10, 1.87, 4.13), Color("#a49c87"))
		brick.box(Vector3(0, 0.43, 0), Vector3(5.20, 0.23, 4.22), Color("#b0a38d"))
		var walls := model.surface(RegionalArt.material(RegionalArt.WALL_SURFACES[style]))
		walls.box(Vector3.UP * (size.y * 0.5), size, RegionalArt.WALLS[style])
		Building.frontage(model, Vector3.ZERO, size, 0.0, style, RegionalArt.WALLS[style])
		Building.roof(model, Vector3.UP * size.y, size, 0.0, style, RegionalArt.ROOFS[style], RegionalArt.WALLS[style])
		for side in [-1, 1]:
			var x: float = side * 1.48
			model.box(Vector3(x, 2.45, 1.94), Vector3(0.60, 0.91, 0.12), planks)
			model.box(Vector3(x, 2.49, 2.02), Vector3(0.31, 0.60, 0.06), Color("#2f3030"))
			brick.box(Vector3(x, 2.01, 2.02), Vector3(0.71, 0.12, 0.27), Color("#a49c87"))
		brick.box(Vector3(-1.69, 4.26, -0.77), Vector3(0.56, 2.25, 0.62), Color("#888478"))
		Building.lantern(model, Vector3(0.86, 1.96, 2.10), 0.0)
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(0.86, 1.95, 2.36)
		lamp.light_color = Color("#ffc086")
		lamp.omni_range = 6.5
		lamp.light_energy = 0.72
		node.add_child(lamp)
	else:
		for i in 3:
			var x := (i - 1) * 3.3
			Sites.tent(model, down.call(Vector3(x * 1.25, 0, -absf(x) * 0.35)), 0.1 * (i - 1), Vector3(2.9, 2.3, 3.6), [Color(0.44, 0.47, 0.32), Color(0.62, 0.57, 0.42), Color(0.40, 0.43, 0.30)][i], foot)
		Sites.fire(model, down.call(Vector3(0, 0, 4.2)), true)
		Dressing.crate(model, down.call(Vector3(-2.2, 0, 3.1)), 0.3, 0.7)
		Dressing.barrel(model, down.call(Vector3(-3.0, 0, 3.4)), 0.9)
		Sites.spears(model, down.call(Vector3(4.6, 0, 3.4)), 0.2)
		ambience.flame(node, down.call(Vector3(0, 0, 4.2)), 0.9)
	model.cyl(Vector3(2.95, -1.0, 1.8), 0.10, 0.075, 8.4, Models.WOOD, 5)
	var flag := MB.new()
	var tint: Color = world.nation(p.owner).color if p.owner >= 0 else Color(0.64, 0.58, 0.42)
	Dressing.flag(flag, Vector3(2.95, 7.25, 1.8), Vector3(0.94, 0, 0.34), 1.9, 1.2, tint, tint.lightened(0.6))
	node.add_child(model.node())
	node.add_child(flag.node())
	_supply_label(node, world.logistics.post_name(p), 8.7, Color.WHEAT)
	return node

func _supply_label(node: Node3D, title: String, height: float, tint: Color) -> void:
	var label := Label3D.new()
	label.text = title
	label.position.y = height
	label.modulate = tint
	label.font_size = 44
	label.outline_size = 10
	label.pixel_size = 0.021
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.visibility_range_end = 115.0
	node.add_child(label)

func _wagon(c: Dictionary) -> Node3D:
	var node := Node3D.new()
	var b := MB.new()
	var col: Color = world.nation(c.nation).color
	Dressing.wagon(b, Vector3.ZERO, Vector3.ZERO, col, c.kind)
	Dressing.flag(b, Vector3(0.95, 3.6, 1.7), Vector3(0.94, 0, 0.34), 1.2, 0.6, col, Color(0.90, 0.85, 0.70), true)
	b.cyl(Vector3(0.95, 1.0, 1.7), 0.035, 0.03, 2.65, Models.WOOD, 5)
	Building.lantern(b, Vector3(-1.2, 1.75, -1.7), 0.0)
	var round_ := MB.new()
	Dressing.wheel(round_, Vector3.ZERO, 0.0, 0.62)
	var rim := round_.mesh()
	var wheels := []
	for q in Dressing.WHEELS:
		var w := MeshInstance3D.new()
		w.mesh = rim
		w.position = q
		node.add_child(w)
		wheels.append(w)
	var beast := Models.person("horse", [Color(0.36, 0.26, 0.20), Color(0.55, 0.42, 0.28), Color(0.42, 0.40, 0.38)][c.id % 3], Color(0.46, 0.33, 0.22), "", c.id % 2)
	beast.position.z = -3.35
	node.add_child(beast)
	var carter := Models.person("civ", Color.from_hsv(fposmod(c.id * 0.37, 1.0), 0.3, 0.45), Color(0.55, 0.48, 0.36), "field", Models.anyone(c.id * 5))
	carter.position = Vector3(-0.35, 0.88, -1.35)
	for leg in ["leg_l", "leg_r"]: carter.get_node(leg).rotation.x = 1.45
	for arm in ["arm_l", "arm_r"]: carter.get_node(arm).rotation.x = 0.9
	node.add_child(carter)
	node.set_meta("wheels", wheels)
	node.set_meta("beast", beast)
	node.set_meta("gone", 0.0)
	node.add_child(b.node())
	_supply_label(node, "%s caravan" % c.kind.capitalize(), 4.15, col.lightened(0.5))
	return node

func _update_supply_scenery(p: Vector2) -> void:
	for post in world.s.posts:
		if post.pos.distance_squared_to(p) > 450.0 ** 2:
			if _post_nodes.has(post.id): _post_nodes[post.id].node.queue_free()
			_post_nodes.erase(post.id)
			continue
		if _post_nodes.has(post.id) and _post_nodes[post.id].owner == post.owner: continue
		if _post_nodes.has(post.id): _post_nodes[post.id].node.queue_free()
		var node := _watch_model(post)
		outdoors.add_child(node)
		node.position = at(post.pos)
		if post.kind == "bridge":
			var water := land.river_at(post.pos)
			if not water.is_empty(): node.position.y = maxf(node.position.y, water.level + 0.18)
		_post_nodes[post.id] = {"node": node, "owner": post.owner}
	for id in _wagons.keys():
		var c := world.logistics.convoy(id)
		if not c.is_empty() and c.pos.distance_squared_to(p) < 300.0 ** 2 and _wagons[id].get_meta("nation") == c.nation: continue # new masters, new banner
		_wagons[id].queue_free()
		_wagons.erase(id)
	for c in world.s.caravans:
		if c.pos.distance_squared_to(p) >= 260.0 ** 2 or _wagons.has(c.id): continue
		var wagon := _wagon(c)
		outdoors.add_child(wagon)
		wagon.position = at(c.pos)
		wagon.set_meta("nation", c.nation)
		_wagons[c.id] = wagon

func _move_wagons(dt: float) -> void:
	for id in _wagons:
		var c := world.logistics.convoy(id)
		if c.is_empty(): continue
		var wagon: Node3D = _wagons[id]
		var target := at(c.pos)
		var direction := (target - wagon.position).slide(Vector3.UP)
		if direction.length_squared() > 0.001:
			wagon.rotation.y = lerp_angle(wagon.rotation.y, atan2(-direction.x, -direction.z), minf(dt * 9.0, 1.0))
		var was := wagon.position
		wagon.position = wagon.position.lerp(target, minf(dt * 14.0, 1.0))
		var step := (wagon.position - was).slide(Vector3.UP).length()
		if step > 5.0: continue
		wagon.set_meta("gone", wagon.get_meta("gone") + step)
		for w in wagon.get_meta("wheels"): w.rotation.x = -wagon.get_meta("gone") / 0.62
		Models.pose_horse(wagon.get_meta("beast"), wagon.get_meta("gone") * 2.2, minf(step / maxf(dt, 0.001), 4.0))
