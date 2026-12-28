shader_type spatial;
render_mode cull_disabled;
// UV.x runs from bank to bank, UV.y downstream in metres.
uniform float rain = 0.0;
uniform float chop = 0.35;
uniform float frozen = 0.0;
uniform vec3 sky_tint : source_color = vec3(0.55, 0.65, 0.72);
varying vec3 place;

float hash(vec2 p) { p = fract(p * vec2(123.34, 345.45)); p += dot(p, p + 34.345); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float ripples(vec2 p) { // two sheets of ripples, one sliding over the other
	return noise(vec2(p.x * 1.4, p.y * 0.55 - TIME * 1.25)) * 0.6 + noise(vec2(p.x * 3.1 + 7.0, p.y * 1.3 - TIME * 2.3)) * 0.4;
}
float rain_ring(vec2 p) {
	vec2 cell = floor(p);
	vec2 local = fract(p) - vec2(hash(cell), hash(cell + 19.7));
	float age = fract(TIME * 0.8 + hash(cell + 5.1));
	float ring = 1.0 - smoothstep(0.025, 0.08, abs(length(local) - age * 0.65));
	return ring * (1.0 - age) * rain;
}

void fragment() {
	float side = abs(UV.x * 2.0 - 1.0);
	vec3 surface_up = (INV_VIEW_MATRIX * vec4(normalize(NORMAL), 0.0)).xyz;
	float fall = 1.0 - smoothstep(0.80, 0.975, abs(surface_up.y));
	float far = length(VERTEX);
	float close = 1.0 - smoothstep(35.0, 170.0, far);
	vec2 p = vec2(UV.x * 14.0, UV.y);
	float here = ripples(p);
	float beside = ripples(p + vec2(0.18, 0.0));
	float ahead = ripples(p + vec2(0.0, 0.3));
	if (rain > 0.0 && close > 0.0) {
		here += rain_ring(p * 1.3) * 0.2;
		beside += rain_ring((p + vec2(0.18, 0.0)) * 1.3) * 0.2;
		ahead += rain_ring((p + vec2(0.0, 0.3)) * 1.3) * 0.2;
	}
	float dx = beside - here;
	float dy = ahead - here;
	vec3 up = normalize(NORMAL);
	if (dot(up, VIEW) < 0.0) up = -up;
	NORMAL = normalize(up + (VIEW_MATRIX * vec4(dx, 0.0, dy, 0.0)).xyz * (0.48 + chop * 0.4) * close * (1.0 - fall * 0.5) * (1.0 - frozen));
	float bank = smoothstep(0.50, 1.0, side + (noise(vec2(UV.x * 9.0, UV.y * 0.4)) - 0.5) * 0.24);
	vec3 deep = mix(vec3(0.045, 0.105, 0.125), pow(COLOR.rgb, vec3(2.2)), 0.42);
	vec3 shallow = vec3(0.115, 0.200, 0.150);
	vec3 color = mix(deep, shallow, bank * 0.8 * (1.0 - fall));
	color *= 0.86 + here * 0.30 * close;
	float reflection = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * 0.30 * (1.0 - fall);
	color = mix(color, sky_tint, reflection);
	// Foam gathers on the banks in broken threads and hangs in the falls.
	float thread = noise(vec2(UV.x * 21.0, UV.y * 0.7 - TIME * 1.1));
	float lace = smoothstep(0.62, 0.82, thread) * smoothstep(0.70, 0.96, side) * 0.55;
	float curtain = smoothstep(0.34, 0.78, noise(vec2(UV.x * 34.0, UV.y * 0.9 - TIME * 4.2))) * fall;
	float foam = (lace + smoothstep(0.80, 0.92, here) * 0.22) * close + curtain * 0.9;
	vec3 flowing = mix(color, vec3(0.62, 0.70, 0.72), clamp(foam, 0.0, 1.0));
	ALBEDO = flowing;
	ROUGHNESS = mix(0.10 + rain * 0.14, 0.75, clamp(foam, 0.0, 1.0));
	if (frozen > 0.0) {
		vec2 ice_p = vec2(UV.x * 9.0, UV.y * 0.22);
		float frost = noise(ice_p * 1.4) * 0.65 + noise(ice_p * 4.0 + 11.0) * 0.35;
		float cracks = 1.0 - smoothstep(0.012, 0.045, abs(noise(ice_p * 1.8) - 0.5));
		vec3 ice_color = mix(vec3(0.21, 0.34, 0.39), vec3(0.57, 0.68, 0.70), frost * 0.7 + cracks * 0.3);
		ALBEDO = mix(ALBEDO, ice_color, frozen);
		ROUGHNESS = mix(ROUGHNESS, 0.38 + frost * 0.18, frozen);
	}
	SPECULAR = 0.55;
}
