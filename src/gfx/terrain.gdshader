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
uniform vec3 sky_tint : source_color = vec3(0.6, 0.65, 0.72); // what still water gives back
varying vec3 place;
varying vec4 lay; // to one side of the road, how surely one road, moor (below nothing: snowfield), marsh (below nothing: beach)

float hash(vec2 c) { vec3 q = fract(c.xyx * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float noise(vec2 c) {
	vec2 i = floor(c);
	vec2 u = smoothstep(vec2(0.0), vec2(1.0), fract(c));
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), u.x), u.y);
}

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz + vec3(origin.x, 0.0, origin.y);
	lay = CUSTOM0;
}

void fragment() {
	vec3 up = (INV_VIEW_MATRIX * vec4(normalize(NORMAL), 0.0)).xyz;
	vec2 p = place.xz;
	float far = length(VERTEX);
	float patches = sin(p.x * 0.13 + sin(p.y * 0.17)) * sin(p.y * 0.21);
	float fields = sin(p.x * 0.029 + sin(p.y * 0.061)) * sin(p.y * 0.037 - p.x * 0.017);
	float road = smoothstep(0.12, 0.79, UV.x + patches * 0.08);
	float grain = noise(p * 0.55) + noise(p * 0.17) * 0.8 - 0.9;
	float aside = lay.x + grain * 0.32;
	float close = 1.0 - smoothstep(70.0, 170.0, far);
	road = max(road, (1.0 - smoothstep(2.2, 3.1 + far * 0.004, abs(aside) + grain * 0.5)) * lay.y);
	float alone = lay.y * (1.0 - smoothstep(0.05, 0.4, UV.x)) * close;
	float rut = (1.0 - smoothstep(0.15, 0.27, abs(abs(aside) - 0.80))) * alone;
	float strip = (1.0 - smoothstep(0.18, 0.46, abs(aside) + grain * 0.12)) * alone;
	float verge = smoothstep(2.4, 3.3, abs(aside)) * (1.0 - smoothstep(3.6, 5.6, abs(aside))) * lay.y;
	float pool = 0.0;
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
	soil = mix(soil, soil * vec3(1.13, 1.10, 0.92), verge * 0.7);
	float woods = 1.0 - COLOR.a;
	if (woods > 0.01) { // old leaves, needles and moss
		float a = noise(p * 0.11) * 0.6 + noise(p * 0.43) * 0.4;
		vec3 litter = mix(vec3(0.36, 0.28, 0.16), vec3(0.29, 0.35, 0.15), smoothstep(0.42, 0.66, noise(p * 0.19 + 31.0)));
		soil = mix(soil, litter, woods * smoothstep(0.40, 0.60, a) * 0.80 * (1.0 - rocky));
	}
	if (lay.z > 0.01) { // heather in flower, bracken, rough grass and black peat
		float a = noise(p * 0.062) * 0.65 + noise(p * 0.23) * 0.35;
		float c = noise(p * 0.041 + 40.0) * 0.6 + noise(p * 0.31 + 9.0) * 0.4;
		vec3 moor = mix(vec3(0.45, 0.44, 0.25), vec3(0.50, 0.36, 0.42), smoothstep(0.40, 0.60, a));
		moor = mix(moor, vec3(0.53, 0.40, 0.23), smoothstep(0.54, 0.68, c) * 0.85);
		moor = mix(moor, vec3(0.27, 0.22, 0.18), smoothstep(0.36, 0.24, c) * 0.9);
		soil = mix(soil, moor, lay.z * 0.86 * (1.0 - rocky));
	}
	if (lay.z < -0.01) { // driven snow: ridges the wind has cut, blue hollows, stone coming through
		vec2 along = vec2(p.x * 0.82 + p.y * 0.57, p.y * 0.82 - p.x * 0.57);
		float ridge = noise(vec2(along.x * 0.75, along.y * 0.11) + noise(p * 0.05) * 3.0) * (1.0 - smoothstep(60.0, 200.0, far) * 0.7);
		float hollow = noise(p * 0.031) * 0.7 + noise(p * 0.12) * 0.3;
		vec3 white = mix(vec3(0.60, 0.68, 0.78), vec3(0.77, 0.80, 0.83), clamp(ridge * 0.55 + hollow * 0.75 - 0.12, 0.0, 1.0));
		float bare = smoothstep(0.60, 0.68, noise(p * 0.085 + 70.0) * 0.6 + noise(p * 0.37) * 0.3 + (1.0 - up.y) * 0.9);
		white = mix(white, vec3(0.42, 0.41, 0.39), bare * 0.9);
		soil = mix(soil, white, -lay.z * 0.95 * (1.0 - steep));
		rocky = mix(rocky, bare, -lay.z * (1.0 - steep));
	}
	if (lay.w > 0.01) { // moss, mud and standing water
		float a = noise(p * 0.075) * 0.7 + noise(p * 0.29) * 0.3;
		vec3 bog = mix(vec3(0.30, 0.36, 0.17), vec3(0.45, 0.46, 0.20), smoothstep(0.35, 0.7, noise(p * 0.16 + 21.0)));
		bog = mix(bog, vec3(0.21, 0.18, 0.12), smoothstep(0.53, 0.62, a));
		soil = mix(soil, bog, lay.w * 0.85);
		pool = smoothstep(0.635, 0.655, a) * smoothstep(0.86, 0.99, lay.w) * smoothstep(0.982, 0.994, up.y) * (1.0 - road);
	} else if (lay.w < -0.01) { // the wind's ripples, and paler sand above the tide
		float ripple = sin((p.x * 0.8 + p.y * 0.6) * 4.2 + noise(p * 0.35) * 9.0) * (1.0 - smoothstep(12.0, 45.0, far));
		soil *= 1.0 + lay.w * -1.0 * (ripple * 0.035 + (noise(p * 0.11) - 0.5) * 0.16);
	}
	// Cliffs are laid down in bands.
	float bend = sin(p.x * 0.021 + p.y * 0.013) * 7.0 + sin(p.x * 0.057 - p.y * 0.049) * 2.6 + noise(p * 0.045) * 6.0;
	float band = sin(place.y * 0.42 + bend) * 0.6 + sin(place.y * 1.13 + bend * 1.7) * 0.4 * (1.0 - smoothstep(120.0, 420.0, far));
	vec3 stone = mix(vec3(0.43, 0.405, 0.37), vec3(0.53, 0.50, 0.445), smoothstep(-0.9, 1.0, band * (0.35 + noise(vec2(p.x + p.y, place.y * 2.0) * 0.022) * 0.75)));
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
	track = mix(track, track * vec3(0.74, 0.71, 0.68) * (1.0 - snow * 0.34), rut * 0.85);
	track = mix(track, soil * vec3(0.96, 1.0, 0.86), strip * 0.75 * (1.0 - upland * 0.5));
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
		rock = mix(rock, 0.787, smoothstep(35.0, 120.0, far)); // its cracks are not to be seen as a net from afar
		detail = mix(mix(cover, rock, rocky), mix(dirt, gravel, upland), road) * 1.27;
	}
	if (rocky > 0.02) { // great weathered faces, seen from any distance
		float across = p.x * 0.71 - p.y * 0.71;
		float warp = noise(p * 0.035) * 5.0 + noise(vec2(across * 0.11, place.y * 0.07)) * 2.2;
		float ledge = fract(place.y * 0.17 + warp * 0.55); // each bed of stone juts a little over the one below
		float lip = smoothstep(0.0, 0.10, ledge) * (1.0 - smoothstep(0.62, 1.0, ledge) * 0.45);
		float block = noise(vec2(across * 0.33 + floor(place.y * 0.17 + warp * 0.55) * 7.3, place.y * 0.30));
		float runnel = abs(noise(vec2(across * 0.085 + noise(p * 0.05) * 1.6, place.y * 0.014)) * 2.0 - 1.0);
		float cut_ = smoothstep(0.0, 0.20, runnel); // where water has run down it
		float fine = noise(vec2(across * 1.1, place.y * 1.7)) * (1.0 - smoothstep(60.0, 260.0, far)) + 0.5 * smoothstep(60.0, 260.0, far);
		float face = 0.62 + lip * 0.20 + smoothstep(0.30, 0.70, block) * 0.17 + cut_ * 0.16 + (fine - 0.5) * 0.20;
		color *= mix(1.0, mix(face, 1.0, smoothstep(700.0, 2200.0, far) * 0.5), rocky * smoothstep(0.98, 0.86, up.y));
	}
	color = pow(max(color, vec3(0.0)), vec3(2.2)) * (1.0 + patches * 0.10) * mix(1.0, detail, near_ground);
	color *= 1.0 - wet_ground * mix(0.16, 0.28, road);
	float ice = pool * snow;
	if (ice > 0.0) { // frozen over, with white cracks and blown snow
		float crack = 1.0 - smoothstep(0.0, 0.05, abs(noise(p * 0.45) - 0.5));
		color = mix(color, mix(vec3(0.20, 0.30, 0.37), vec3(0.52, 0.60, 0.67), clamp(crack * 0.7 + smoothstep(0.55, 0.8, noise(p * 0.8 + 3.0)), 0.0, 1.0)), ice);
	}
	pool = max(pool, rut * smoothstep(0.35, 0.60, wet_ground) * smoothstep(0.46, 0.58, noise(p * 0.21 + 5.0)));
	if (pool > 0.0) {
		float shy = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		vec3 still = mix(vec3(0.030, 0.034, 0.030), sky_tint * 0.95, clamp(0.12 + shy * shy * 0.80, 0.0, 1.0));
		color = mix(color, still * (0.93 + 0.14 * noise(p * 1.3 + TIME * 0.35)), pool * (1.0 - snow) * 0.94);
	}
	// The tide keeps a dark hem on the sand.
	float tide = 1.0 - smoothstep(0.15, 0.95 + patches * 0.25, place.y);
	color *= 1.0 - tide * 0.42;
	// Snow lies on what is level, thins on the road, and leaves the crests of furrows showing.
	float drift = smoothstep(0.62, 0.86, up.y + patches * 0.05) * smoothstep(0.05, 0.72, snow * 1.55 - road * (0.62 + noise(p * 0.9) * 0.22) - rut * 0.75 - strip * -0.35 - ice * 1.4 - (1.0 - detail) * 0.55 * near_ground - tide);
	color = mix(color, mix(vec3(0.44, 0.52, 0.64), vec3(0.60, 0.655, 0.73), smoothstep(0.22, 0.62, noise(p * 0.034) * 0.6 + noise(vec2(p.x * 0.82 + p.y * 0.57, (p.y * 0.82 - p.x * 0.57) * 0.16) * 0.55) * 0.4)) * (1.0 + (detail - 1.0) * 0.12), drift * 0.95);
	ALBEDO = color;
	ROUGHNESS = 1.0 - wet_ground * 0.23;
}
