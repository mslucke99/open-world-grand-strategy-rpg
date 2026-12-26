class_name RegionalArt extends RefCounted
## Shared repeating surfaces and palettes for the procedural world.
enum Style { LOWLAND, HIGHLAND }
enum Surface { GRASS, DIRT, GRAVEL, ROCK, PLASTER, TIMBER, STONE, TILE, SLATE }

const WALLS := [Color("#dfc29a"), Color("#919284")]
const ROOFS := [Color("#a65337"), Color("#535f70")]
const TRIM := [Color("#624332"), Color("#686958")]
const WALL_SURFACES := [Surface.PLASTER, Surface.STONE]
const ROOF_SURFACES := [Surface.TILE, Surface.SLATE]
const TILE_SIZE := 128

static var _textures := {}
static var _materials := {}

static func highland_weight(height: float) -> float:
	return smoothstep(18.0, 35.0, height)

static func style_at(land: Land, p: Vector2) -> Style:
	return Style.HIGHLAND if highland_weight(land.raw(p.x, p.y)) >= 0.5 else Style.LOWLAND

static func material(surface: Surface) -> StandardMaterial3D:
	if not _materials.has(surface):
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = tile(surface)
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.roughness = 0.89
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_materials[surface] = mat
	return _materials[surface]

static func tile(surface: Surface) -> ImageTexture:
	if not _textures.has(surface):
		var image := Image.create(TILE_SIZE, TILE_SIZE, false, Image.FORMAT_RGB8)
		var rng := RandomNumberGenerator.new()
		rng.seed = 93017 + surface
		var broad := PackedFloat32Array()
		var fine := PackedFloat32Array()
		for i in 64: broad.append(rng.randf_range(-1.0, 1.0))
		for i in 256: fine.append(rng.randf_range(-1.0, 1.0))
		for y in TILE_SIZE:
			for x in TILE_SIZE:
				var p := Vector2(x, y) / TILE_SIZE
				var grain := rng.randf_range(-0.5, 0.5)
				var mottling := _noise(broad, 8, p) * 0.65 + _noise(fine, 16, p) * 0.35
				var value := _pixel(surface, p, grain, mottling)
				image.set_pixel(x, y, Color(value, value, value))
		image.generate_mipmaps()
		_textures[surface] = ImageTexture.create_from_image(image)
	return _textures[surface]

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
	var courses := 5 if surface == Surface.STONE else 7
	var columns := 3 if surface == Surface.STONE else 5
	var row := floori(p.y * courses)
	var width_offset := sin(TAU * float(row) / courses) * 0.55
	var u := p.x * columns + width_offset
	var v := fposmod(p.y * courses, 1.0)
	var seam := minf(fposmod(u, 1.0), 1.0 - fposmod(u, 1.0))
	var block := sin((floorf(u) * TAU / columns) * 2.0 + row * 7.73)
	if surface == Surface.STONE:
		var edge := minf(minf(v, 1.0 - v), seam)
		var stone := smoothstep(0.018, 0.12, edge + mottling * 0.032)
		return 0.47 + stone * (0.36 + block * 0.13 + mottling * 0.06) + grain * 0.11
	var overlap := smoothstep(0.03, 0.27, v)
	var joint := smoothstep(0.014, 0.095, seam)
	var crown := sin(fposmod(u, 1.0) * PI) if surface == Surface.TILE else mottling * 0.55
	return 0.43 + joint * 0.15 + overlap * 0.22 + crown * 0.13 + block * 0.09 + grain * 0.10
