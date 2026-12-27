shader_type spatial;
render_mode cull_disabled;
// UV.x runs from bank to bank, UV.y downstream in metres; COLOR.r tells falling water from flowing.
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

void fragment() {
	float side = abs(UV.x * 2.0 - 1.0);
	float fall = smoothstep(0.17, 0.52, COLOR.r);
	float far = length(VERTEX);
	float close = 1.0 - smoothstep(35.0, 170.0, far);
	vec2 p = vec2(UV.x * 14.0, UV.y);
	float here = ripples(p);
	float dx = ripples(p + vec2(0.18, 0.0)) - here;
	float dy = ripples(p + vec2(0.0, 0.3)) - here;
	vec3 up = normalize(NORMAL);
	if (dot(up, VIEW) < 0.0) up = -up;
	NORMAL = normalize(up + (VIEW_MATRIX * vec4(dx, 0.0, dy, 0.0)).xyz * 0.62 * close * (1.0 - fall * 0.5));
	float bank = smoothstep(0.50, 1.0, side + (noise(vec2(UV.x * 9.0, UV.y * 0.4)) - 0.5) * 0.24);
	vec3 deep = mix(vec3(0.045, 0.105, 0.125), pow(COLOR.rgb, vec3(2.2)), 0.42);
	vec3 shallow = vec3(0.115, 0.200, 0.150);
	vec3 color = mix(deep, shallow, bank * 0.8 * (1.0 - fall));
	color *= 0.86 + here * 0.30 * close;
	// Foam gathers on the banks in broken threads and hangs in the falls.
	float thread = noise(vec2(UV.x * 21.0, UV.y * 0.7 - TIME * 1.1));
	float lace = smoothstep(0.62, 0.82, thread) * smoothstep(0.70, 0.96, side) * 0.55;
	float curtain = smoothstep(0.34, 0.78, noise(vec2(UV.x * 34.0, UV.y * 0.9 - TIME * 4.2))) * fall;
	float foam = (lace + smoothstep(0.80, 0.92, here) * 0.22) * close + curtain * 0.9;
	ALBEDO = mix(color, vec3(0.62, 0.70, 0.72), clamp(foam, 0.0, 1.0));
	ROUGHNESS = mix(0.10, 0.75, clamp(foam, 0.0, 1.0));
	SPECULAR = 0.55;
}
