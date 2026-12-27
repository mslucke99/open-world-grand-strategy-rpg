shader_type sky;

uniform vec3 zenith : source_color = vec3(0.36, 0.55, 0.72);
uniform vec3 horizon : source_color = vec3(0.78, 0.84, 0.85);
uniform vec3 clouds : source_color = vec3(0.86, 0.87, 0.83);
uniform vec3 toward_sun = vec3(0.0, 1.0, 0.0);
uniform float cloud_cover = 0.36;
uniform float daylight = 1.0;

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

void sky() {
	float elevation = max(EYEDIR.y, 0.0);
	vec3 color = mix(horizon, zenith, pow(elevation, 0.39));
	vec2 p = EYEDIR.xz / (0.31 + elevation) * vec2(3.0, 6.0);
	float billows = cloud_noise(p) * 0.56 + cloud_noise(p * 2.1 + 7.8) * 0.29
		+ cloud_noise(p * 4.1 - 13.3) * 0.15;
	float cover = smoothstep(0.77 - cloud_cover * 0.55, 0.97 - cloud_cover * 0.46, billows);
	cover *= smoothstep(0.015, 0.17, elevation);
	float sun = max(dot(EYEDIR, toward_sun), 0.0);
	color += pow(sun, 18.0) * daylight * vec3(0.14, 0.079, 0.032);
	color = mix(color, clouds * (0.66 + billows * 0.45), cover);
	color += smoothstep(0.99945, 0.99986, sun) * (1.0 - cover) * daylight * vec3(1.5, 1.19, 0.78);
	COLOR = color * mix(0.43, 1.0, smoothstep(-0.8, 0.0, EYEDIR.y));
}
