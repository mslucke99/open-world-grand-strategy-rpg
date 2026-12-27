shader_type spatial;
render_mode specular_disabled;
// The ground: baked colour, four repeating surfaces, and whatever the season lays over them.

uniform sampler2D grass_tile : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_tile : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_tile : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_tile : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float wet_ground = 0.0;
uniform vec2 origin = vec2(0.0);
uniform float autumn = 0.0;
uniform float snow = 0.0;
uniform float spring = 0.0;
uniform float terraced = 0.0; // the far shore holds its hillsides up with walls
varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz + vec3(origin.x, 0.0, origin.y);
}

void fragment() {
	vec3 up = (INV_VIEW_MATRIX * vec4(normalize(NORMAL), 0.0)).xyz;
	vec2 p = place.xz;
	float far = length(VERTEX);
	float patches = sin(p.x * 0.13 + sin(p.y * 0.17)) * sin(p.y * 0.21);
	float fields = sin(p.x * 0.029 + sin(p.y * 0.061)) * sin(p.y * 0.037 - p.x * 0.017);
	float road = smoothstep(0.12, 0.79, UV.x + patches * 0.08);
	float upland = smoothstep(0.22, 0.66, UV2.x);
	float steep = smoothstep(0.80, 0.56, up.y);
	float rocky = max(UV.y, steep);
	vec3 soil = COLOR.rgb;
	// Green things turn; sand, rock and heather hardly do.
	float green = clamp((soil.g - max(soil.r * 0.86, soil.b)) * 7.0, 0.0, 1.0) * (1.0 - rocky);
	soil = mix(soil, vec3(0.35, 0.46, 0.22) * (0.94 + patches * 0.10), green * (0.36 + fields * 0.20)); // grass is not one colour
	vec3 straw = vec3(0.66, 0.53, 0.27) * (0.80 + fields * 0.09 + patches * 0.05);
	soil = mix(soil, straw, green * autumn * (0.52 + patches * 0.22));
	soil = mix(soil, soil * vec3(0.90, 1.08, 0.84), green * spring * 0.8);
	// Cliffs are laid down in bands.
	float bend = sin(p.x * 0.021 + p.y * 0.013) * 7.0 + sin(p.x * 0.057 - p.y * 0.049) * 2.6;
	float band = sin(place.y * 0.42 + bend) * 0.6 + sin(place.y * 1.13 + bend * 1.7) * 0.4 * (1.0 - smoothstep(120.0, 420.0, far));
	vec3 stone = mix(vec3(0.43, 0.405, 0.37), vec3(0.53, 0.50, 0.445), smoothstep(-0.7, 0.8, band));
	soil = mix(soil, stone, steep * 0.74);
	if (terraced > 0.0) {
		soil = mix(soil, vec3(0.71, 0.60, 0.40) * (0.92 + fields * 0.10 + patches * 0.05), 0.46 * (1.0 - steep));
		float slope = smoothstep(0.985, 0.955, up.y) * (1.0 - smoothstep(0.74, 0.62, up.y));
		float rise = fract(place.y / 2.4 + sin(p.x * 0.05) * 0.10 + sin(p.y * 0.043) * 0.10);
		float soft = clamp(fwidth(place.y / 2.4) * 1.5, 0.02, 0.5);
		float wall = smoothstep(0.0, soft, rise) * (1.0 - smoothstep(0.24, 0.24 + soft, rise)) * slope * (1.0 - smoothstep(260.0, 620.0, far)) * (1.0 - road);
		soil = mix(soil, vec3(0.40, 0.45, 0.24), slope * (1.0 - wall) * smoothstep(0.45, 0.95, rise) * 0.45);
		soil = mix(soil, vec3(0.63, 0.55, 0.43) * (0.80 + 0.35 * step(0.5, fract(rise * 8.3))), wall * terraced);
	}
	vec3 track = mix(vec3(0.58, 0.44, 0.29), vec3(0.58, 0.56, 0.49), upland);
	vec3 color = mix(soil * (0.98 + fields * 0.083), track, road * 0.92);
	float detail = 1.0;
	float near_ground = 1.0 - smoothstep(120.0, 300.0, far);
	if (near_ground > 0.0) {
		float grass = texture(grass_tile, p / 3.4).r * 0.62 + texture(grass_tile, p.yx / 11.3).r * 0.38;
		float dirt = texture(dirt_tile, p / 4.6).r;
		float gravel = texture(gravel_tile, p / 3.0).r;
		float flat_rock = texture(rock_tile, vec2(p.x - p.y * 0.26, p.y + p.x * 0.12) / 7.2).r;
		vec3 side = abs(up);
		float wall = mix(texture(rock_tile, vec2(p.y, place.y * 1.7) / 6.4).r, texture(rock_tile, vec2(p.x, place.y * 1.7) / 6.4).r,
			step(side.x, side.z));
		float broad = texture(rock_tile, vec2(p.x * 0.8 + p.y * 0.6, p.y * 0.8 - p.x * 0.6 + place.y) / 17.3).r;
		float rock = mix(mix(flat_rock, wall, steep), broad, 0.62); // two scales, so that no crack repeats
		float cover = mix(dirt, grass, UV2.y);
		detail = mix(mix(cover, rock, rocky), mix(dirt, gravel, upland), road) * 1.27;
	}
	if (rocky > 0.02) { // great weathered faces, seen from any distance
		float crag = texture(rock_tile, vec2(p.x + p.y * 0.6, place.y * 1.5 + p.x * 0.2) / 53.0).r * 0.6 + texture(rock_tile, vec2(p.y - p.x * 0.4, place.y * 1.2) / 19.0).r * 0.4;
		float gully = texture(rock_tile, vec2(p.x - p.y * 0.8, place.y * 0.22) / 74.0).r;
		color *= mix(1.0, clamp(0.34 + crag * 0.55 + gully * 0.38, 0.55, 1.28), rocky);
	}
	color = pow(max(color, vec3(0.0)), vec3(2.2)) * (1.0 + patches * 0.10) * mix(1.0, detail, near_ground);
	color *= 1.0 - wet_ground * mix(0.16, 0.28, road);
	// The tide keeps a dark hem on the sand.
	float tide = 1.0 - smoothstep(0.15, 0.95 + patches * 0.25, place.y);
	color *= 1.0 - tide * 0.42;
	// Snow lies on what is level, thins on the road, and leaves the crests of furrows showing.
	float drift = smoothstep(0.62, 0.86, up.y + patches * 0.05) * smoothstep(0.05, 0.72, snow * 1.55 - road * 0.52 - (1.0 - detail) * 0.55 * near_ground - tide);
	color = mix(color, vec3(0.60, 0.665, 0.75) * (0.95 + fields * 0.06 + (detail - 1.0) * 0.12), drift * 0.95);
	ALBEDO = color;
	ROUGHNESS = 1.0 - wet_ground * 0.23;
}
