shader_type sky;

uniform vec3 zenith : source_color = vec3(0.36, 0.55, 0.72);
uniform vec3 horizon : source_color = vec3(0.78, 0.84, 0.85);
uniform vec3 clouds : source_color = vec3(0.86, 0.87, 0.83);
uniform vec3 toward_sun = vec3(0.0, 1.0, 0.0);
uniform vec3 toward_moon = vec3(0.0, -1.0, 0.0);
uniform float moon_phase = 0.4; // -1 new, 1 full
uniform float cloud_cover = 0.36;
uniform float daylight = 1.0;
uniform float night = 0.0;
uniform float drift = 0.0;

float cloud_hash(vec2 cell) {
	vec3 p = fract(cell.xyx * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float cloud_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 u = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(cloud_hash(i), cloud_hash(i + vec2(1.0, 0.0)), u.x),
		mix(cloud_hash(i + vec2(0.0, 1.0)), cloud_hash(i + vec2(1.0)), u.x), u.y);
}

float billow(vec2 p) {
	return cloud_noise(p) * 0.50 + cloud_noise(p * 2.03 + 7.8) * 0.26 + cloud_noise(p * 4.1 - 13.3) * 0.15 + cloud_noise(p * 8.3 + 3.1) * 0.09;
}

vec3 stars(vec3 dir) {
	vec3 a = abs(dir);
	vec2 uv = a.y > a.x && a.y > a.z ? dir.xz / a.y : (a.x > a.z ? dir.yz / a.x + 3.0 : dir.xy / a.z + 7.0);
	vec3 sum = vec3(0.0);
	for (int layer = 0; layer < 2; layer++) {
		float s = layer == 0 ? 46.0 : 97.0;
		vec2 cell = floor(uv * s);
		float luck = cloud_hash(cell + float(layer) * 31.0);
		vec2 spot = vec2(cloud_hash(cell + 5.1), cloud_hash(cell + 9.7)) * 0.7 + 0.15;
		float d = length(fract(uv * s) - spot);
		float bright = smoothstep(0.86, 1.0, luck);
		vec3 tint = mix(vec3(1.0, 0.82, 0.62), vec3(0.68, 0.82, 1.0), cloud_hash(cell + 2.3));
		sum += tint * bright * smoothstep(0.11 + bright * 0.06, 0.0, d) * (layer == 0 ? 1.4 : 0.8);
	}
	// A river of faint light over the whole island.
	float across = dot(dir, normalize(vec3(0.62, 0.35, -0.70)));
	float milk = smoothstep(0.34, 0.0, abs(across)) * billow(dir.xz * 3.1 + dir.y * 2.0);
	return sum + vec3(0.20, 0.23, 0.34) * milk * milk * 0.75;
}

void sky() {
	float elevation = max(EYEDIR.y, 0.0);
	vec3 color = mix(horizon, zenith, pow(elevation, 0.43));
	float sun = max(dot(EYEDIR, toward_sun), 0.0);
	vec2 p = EYEDIR.xz / (0.16 + elevation) * 1.55 + vec2(drift, drift * 0.37);
	float billows = billow(p);
	float low = 0.70 - cloud_cover * 0.46;
	float cover = smoothstep(low, low + 0.21, billows) * smoothstep(0.0, 0.13, elevation);
	if (night > 0.01 && EYEDIR.y > -0.02) {
		vec3 lights = stars(EYEDIR) * smoothstep(-0.02, 0.22, EYEDIR.y);
		float moon = dot(EYEDIR, toward_moon);
		vec3 side = normalize(cross(toward_moon, vec3(0.0, 1.0, 0.1)));
		vec3 top = cross(side, toward_moon);
		vec2 face = vec2(dot(EYEDIR, side), dot(EYEDIR, top)) / 0.030;
		float disc = smoothstep(1.0, 0.93, length(face)) * step(0.0, moon);
		float lit = smoothstep(-0.10, 0.10, face.x + moon_phase * sqrt(max(1.0 - face.y * face.y, 0.0)));
		vec3 surface = vec3(0.98, 0.95, 0.84) * (0.76 + cloud_noise(face * 2.4 + 4.0) * 0.32);
		lights = mix(lights, surface * (0.07 + lit * 1.35), disc);
		lights += vec3(0.33, 0.40, 0.55) * pow(max(moon, 0.0), 90.0) * 0.30 * (moon_phase * 0.4 + 0.6);
		color += lights * night * (1.0 - cover * 0.93);
	}
	color += pow(sun, 18.0) * daylight * vec3(0.14, 0.079, 0.032);
	color += pow(sun, 4.0) * daylight * vec3(0.05, 0.030, 0.012) * (1.0 - elevation);
	// Lit from the side the sun is on, dark beneath, and bright at the rim when it stands behind them.
	float toward = billow(p + normalize(toward_sun.xz + vec2(0.001)) * 0.20);
	float shade = clamp(0.62 + (billows - toward) * 1.9, 0.30, 1.12);
	vec3 body = clouds * mix(shade, 0.72, cloud_cover * cloud_cover * 0.8);
	body += pow(sun, 7.0) * daylight * vec3(0.42, 0.29, 0.16) * (1.0 - smoothstep(low + 0.05, low + 0.30, billows));
	color = mix(color, body, cover * 0.94);
	color += smoothstep(0.99945, 0.99986, sun) * (1.0 - cover) * daylight * vec3(3.4, 2.7, 1.8);
	COLOR = color * mix(0.43, 1.0, smoothstep(-0.8, 0.0, EYEDIR.y));
}
