class_name RegionalArt extends RefCounted
## Shared repeating surfaces and palettes for the procedural world.
enum Style { LOWLAND, HIGHLAND, KETHRAN }
enum Surface { GRASS, DIRT, GRAVEL, ROCK, PLASTER, TIMBER, STONE, TILE, SLATE, PAVER, THATCH }

const WALLS := [Color("#dfc29a"), Color("#919284"), Color("#eadfc8")]
const ROOFS := [Color("#a65337"), Color("#535f70"), Color("#c9a277")]
const TRIM := [Color("#624332"), Color("#686958"), Color("#3f7487")]
const WALL_SURFACES := [Surface.PLASTER, Surface.STONE, Surface.PLASTER]
const ROOF_SURFACES := [Surface.TILE, Surface.SLATE, Surface.PLASTER]
static var abroad := false # the far shore builds, plants and dries out in its own way
const TILE_SIZE := 128
const DRY_ROUGHNESS := [0.98, 0.96, 0.91, 0.87, 0.92, 0.84, 0.88, 0.76, 0.81, 0.88, 0.97]
const RELIEF := [0.14, 0.10, 0.34, 0.43, 0.16, 0.26, 0.37, 0.57, 0.40, 0.25, 0.30]

static var _textures := {}
static var _normals := {}
static var _materials := {}
static var _wetness := 0.0

static func highland_weight(height: float) -> float:
	return smoothstep(18.0, 35.0, height)

static func style_at(land: Land, p: Vector2) -> Style:
	if abroad: return Style.KETHRAN
	return Style.HIGHLAND if highland_weight(land.raw(p.x, p.y)) >= 0.5 else Style.LOWLAND

static func material(surface: Surface, outdoors := true) -> StandardMaterial3D:
	var key := Vector2i(surface, int(outdoors))
	if not _materials.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = tile(surface)
		mat.normal_enabled = true
		mat.normal_texture = _normals[surface]
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.roughness = DRY_ROUGHNESS[surface]
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_materials[key] = mat
		if outdoors:
			_weather_material(mat, surface)
			_lay_snow(mat, surface)
	return _materials[key]

static var _snow := 0.0
static var _caps := {}
const HOLDS_SNOW := {Surface.TILE: 1.0, Surface.THATCH: 1.0, Surface.SLATE: 1.0, Surface.STONE: 0.86, Surface.TIMBER: 0.80, Surface.PLASTER: 0.94, Surface.PAVER: 0.50, Surface.GRAVEL: 0.46, Surface.DIRT: 0.46}

static func set_snow(value: float, origin: Vector2) -> void: # the skin of snow is only there while there is snow
	var shown := _snow > 0.02
	_snow = value
	for k in _caps:
		_caps[k].set_shader_parameter("snow", value)
		_caps[k].set_shader_parameter("origin", origin)
	if shown == (value > 0.02): return
	for key: Vector2i in _materials: if key.y: _lay_snow(_materials[key], key.x)

static func _lay_snow(mat: StandardMaterial3D, surface: Surface) -> void:
	if _snow <= 0.02 or not HOLDS_SNOW.has(surface):
		mat.next_pass = null
		return
	if not _caps.has(surface):
		var cap := ShaderMaterial.new()
		cap.shader = preload("res://src/gfx/snowcap.gdshader")
		cap.set_shader_parameter("cover", HOLDS_SNOW[surface])
		cap.set_shader_parameter("snow", _snow)
		_caps[surface] = cap
	mat.next_pass = _caps[surface]

static func set_wetness(value: float) -> void:
	if is_equal_approx(value, _wetness): return
	_wetness = value
	for key: Vector2i in _materials:
		if key.y: _weather_material(_materials[key], key.x)

static func _weather_material(mat: StandardMaterial3D, surface: Surface) -> void:
	var porous := surface in [Surface.DIRT, Surface.PLASTER, Surface.TIMBER]
	var shade := 1.0 - _wetness * (0.24 if porous else 0.15)
	mat.albedo_color = Color(shade, shade, shade)
	mat.roughness = DRY_ROUGHNESS[surface] - _wetness * (0.19 if porous else 0.32)

static func tile(surface: Surface) -> ImageTexture:
	if not _textures.has(surface):
		var image := Image.create(TILE_SIZE, TILE_SIZE, false, Image.FORMAT_RGB8)
		var rng := RandomNumberGenerator.new()
		rng.seed = 93017 + surface
		var broad := PackedFloat32Array()
		var fine := PackedFloat32Array()
		var height := PackedFloat32Array()
		height.resize(TILE_SIZE * TILE_SIZE)
		for i in 64: broad.append(rng.randf_range(-1.0, 1.0))
		for i in 256: fine.append(rng.randf_range(-1.0, 1.0))
		for y in TILE_SIZE:
			for x in TILE_SIZE:
				var p := Vector2(x, y) / TILE_SIZE
				var grain := rng.randf_range(-0.5, 0.5)
				var mottling := _noise(broad, 8, p) * 0.65 + _noise(fine, 16, p) * 0.35
				var brush := _noise(broad, 8, Vector2(fposmod(p.x + p.y, 1.0), p.y))
				var value := _pixel(surface, p, grain, mottling)
				height[y * TILE_SIZE + x] = _pixel(surface, p, 0.0, mottling)
				var warmth := brush * (0.045 if surface >= Surface.PLASTER else 0.018)
				image.set_pixel(x, y, Color(value + warmth, value, value - warmth))
		image.generate_mipmaps()
		_textures[surface] = ImageTexture.create_from_image(image)
		_normals[surface] = _normal_tile(height, RELIEF[surface])
	return _textures[surface]

static func _normal_tile(height: PackedFloat32Array, strength: float) -> ImageTexture:
	var image := Image.create(TILE_SIZE, TILE_SIZE, false, Image.FORMAT_RGB8)
	for y in TILE_SIZE:
		var above := posmod(y - 1, TILE_SIZE) * TILE_SIZE
		var below := ((y + 1) % TILE_SIZE) * TILE_SIZE
		var row := y * TILE_SIZE
		for x in TILE_SIZE:
			var dx := height[row + posmod(x - 1, TILE_SIZE)] - height[row + (x + 1) % TILE_SIZE]
			var dy := height[above + x] - height[below + x]
			var normal := Vector3(dx * strength * 9.0, dy * strength * 9.0, 1.0).normalized()
			image.set_pixel(x, y, Color(normal.x * 0.5 + 0.5, normal.y * 0.5 + 0.5, normal.z * 0.5 + 0.5))
	image.generate_mipmaps(true)
	return ImageTexture.create_from_image(image)

static func _noise(values: PackedFloat32Array, width: int, p: Vector2) -> float:
	var q := p * width
	var x := floori(q.x)
	var y := floori(q.y)
	var next_x := (x + 1) % width
	var next_y := (y + 1) % width
	var u := smoothstep(0.0, 1.0, q.x - x)
	var v := smoothstep(0.0, 1.0, q.y - y)
	return lerpf(lerpf(values[y * width + x], values[y * width + next_x], u),
		lerpf(values[next_y * width + x], values[next_y * width + next_x], u), v)

static func _pixel(surface: Surface, p: Vector2, grain: float, mottling: float) -> float:
	match surface:
		Surface.GRASS:
			var blades := sin(TAU * (p.x * 25.0 + p.y * 9.0 + mottling * 3.0))
			return 0.77 + mottling * 0.23 + blades * 0.045 + grain * 0.16
		Surface.DIRT:
			return 0.79 + mottling * 0.09 + grain * 0.34
		Surface.GRAVEL:
			var stones := sin(TAU * (p.x * 10.0 - p.y * 12.0 + mottling * 2.0)) * cos(TAU * (p.y * 20.0 + p.x * 3.0))
			return 0.73 + mottling * 0.13 + smoothstep(0.22, 0.88, stones) * 0.18 + grain * 0.20
		Surface.ROCK:
			var seams := sin(TAU * (p.y * 9.0 + p.x * 3.0 + mottling * 0.35))
			return 0.77 + mottling * 0.14 - smoothstep(0.75, 1.0, seams) * 0.21 + grain * 0.15
		Surface.PLASTER:
			return 0.91 + mottling * 0.07 + grain * 0.13
		Surface.TIMBER:
			var fibers := sin(TAU * (p.y * 28.0 + sin(TAU * p.x * 2.0) * 0.28))
			var boards := smoothstep(0.0, 0.11, fposmod(p.y * 7.0, 1.0))
			return (0.66 + boards * 0.23) + fibers * 0.08 + mottling * 0.07 + grain * 0.11
		Surface.THATCH: # straw, laid in courses that hang over one another
			var straw := sin(TAU * (p.x * 34.0 + sin(TAU * p.y * 2.0) * 0.4)) * 0.06 + sin(TAU * (p.x * 13.0 + p.y)) * 0.04
			return 0.62 + smoothstep(0.0, 0.8, fposmod(p.y * 3.0 + mottling * 0.12, 1.0)) * 0.22 + straw + mottling * 0.08 + grain * 0.13
	var masonry := surface in [Surface.STONE, Surface.PAVER]
	var paving := surface == Surface.PAVER
	var courses := 6 if paving else (5 if masonry else 7)
	var columns := 5 if paving else (3 if masonry else 5)
	var row := floori(p.y * courses)
	var width_offset := sin(TAU * float(row) / courses) * 0.55
	var warp := sin(TAU * p.x * 2.0 + row * 2.9) * (0.26 if masonry and not paving else 0.075)
	var u := p.x * columns + width_offset + warp
	var v := fposmod(p.y * courses, 1.0)
	var seam := minf(fposmod(u, 1.0), 1.0 - fposmod(u, 1.0))
	var block := sin((floorf(u) * TAU / columns) * 2.0 + row * 7.73)
	if masonry:
		var edge := minf(minf(v, 1.0 - v), seam)
		var stone := smoothstep(0.009, 0.060, edge + mottling * 0.047)
		return 0.54 + stone * (0.29 + block * 0.095 + mottling * 0.15) + grain * 0.065
	var overlap := smoothstep(0.03, 0.27, v)
	var joint := smoothstep(0.014, 0.095, seam)
	var crown := sin(fposmod(u, 1.0) * PI) if surface == Surface.TILE else mottling * 0.55
	return 0.43 + joint * 0.15 + overlap * 0.22 + crown * 0.13 + block * 0.09 + grain * 0.10
