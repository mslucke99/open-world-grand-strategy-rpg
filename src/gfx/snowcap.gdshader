shader_type spatial;
render_mode specular_disabled;
// Snow lying on roofs, wall tops and sills: a skin a little above the thing itself, wherever that faces the sky.
uniform float snow = 0.0;
uniform float cover = 1.0; // how much of it stays: less where people walk
uniform vec2 origin = vec2(0.0);
varying vec3 place;
varying float level;

float hash(vec2 c) { vec3 q = fract(c.xyx * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float noise(vec2 c) {
	vec2 i = floor(c);
	vec2 u = smoothstep(vec2(0.0), vec2(1.0), fract(c));
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), u.x), u.y);
}

void vertex() {
	vec3 up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	level = up.y;
	VERTEX += NORMAL * 0.022 * step(0.3, up.y);
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz + vec3(origin.x, 0.0, origin.y);
}

void fragment() {
	float n = noise(place.xz * 0.55) * 0.6 + noise(place.xz * 2.3) * 0.4;
	if (level < 0.42 || n > snow * cover * 1.12 + (level - 0.8) * 0.25) discard;
	ALBEDO = mix(vec3(0.50, 0.58, 0.70), vec3(0.66, 0.71, 0.78), n * 0.8 + 0.3);
	ROUGHNESS = 1.0;
}
