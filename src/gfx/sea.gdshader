shader_type spatial;
render_mode cull_disabled;
// The sea: clear in the shallows, dark beyond them, with a line of foam that comes and goes along the shore.

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec2 origin = vec2(0.0);
uniform float chop = 0.5;
varying vec2 p;

float hash(vec2 c) { vec3 q = fract(c.xyx * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float noise(vec2 c) {
	vec2 i = floor(c);
	vec2 u = smoothstep(vec2(0.0), vec2(1.0), fract(c));
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), u.x), u.y);
}
float swell(vec2 c) {
	return noise(c * 0.085 + TIME * vec2(0.16, 0.09)) * 1.5 + noise(c * 0.24 - TIME * vec2(0.21, 0.13)) * 0.62
		+ noise(c * 0.83 + TIME * vec2(0.5, -0.38)) * 0.21;
}

void vertex() { p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz + origin; }

void fragment() {
	float far = length(VERTEX);
	float calm = 1.0 - smoothstep(90.0, 900.0, far);
	float e = 0.35 + far * 0.004;
	float h = swell(p);
	vec2 tilt = vec2(h - swell(p + vec2(e, 0.0)), h - swell(p + vec2(0.0, e))) / e;
	vec3 n = normalize(vec3(tilt.x * (0.18 + chop * 0.3) * (0.25 + calm), 1.0, tilt.y * (0.18 + chop * 0.3) * (0.25 + calm)));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float raw = texture(depth_texture, SCREEN_UV).x;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	float through = max(-behind.z / behind.w + VERTEX.z, 0.0);
	float deep = through * mix(0.35, 1.0, abs(VIEW.y));
	float water = 1.0 - exp(-deep * 0.34);
	vec3 shallow = vec3(0.10, 0.34, 0.34);
	vec3 open = vec3(0.018, 0.085, 0.135);
	vec3 color = mix(shallow, open, smoothstep(0.1, 0.95, water));
	float wash = sin(TIME * 0.55 + noise(p * 0.07) * 6.0) * 0.5 + 0.5;
	float edge = 1.0 - smoothstep(0.0, 0.65 + wash * 1.5, through);
	float lace = smoothstep(0.42, 0.78, noise(p * 1.7 + TIME * 0.12) * 0.6 + noise(p * 4.3 - TIME * 0.2) * 0.4 + edge * 0.34);
	float crest = smoothstep(1.62 - chop * 0.32, 1.95, h) * calm * smoothstep(0.35, 0.62, noise(p * 2.3)) * 0.55;
	float foam = clamp(edge * lace * 1.15 + crest, 0.0, 1.0);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = mix(color, vec3(0.80, 0.87, 0.87), foam);
	ALPHA = clamp(max(water * 0.96 + 0.05, foam) + rim * 0.3, 0.0, 1.0) * smoothstep(0.0, 0.12, through);
	ROUGHNESS = mix(0.13, 0.75, foam) + smoothstep(100.0, 1200.0, far) * 0.22;
	SPECULAR = 0.55;
	METALLIC = 0.0;
}
