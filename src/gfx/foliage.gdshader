shader_type spatial;
render_mode cull_disabled, specular_disabled;
// Everything that grows. What a vertex is made of is kept in the alpha of its colour:
// 1 wood and stone, 0.7 needles, 0.5 leaves that fall, 0.3 grass, 0.15 petals.

uniform float wind = 0.5;
uniform float autumn = 0.0;
uniform float bare = 0.0;
uniform float snow = 0.0;
uniform float spring = 0.0;
uniform vec3 walker = vec3(0.0, -1000.0, 0.0); // whoever is wading through the grass
uniform vec2 origin = vec2(0.0);
varying vec3 at;
varying float luck;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }
float hash3(vec3 p) { return fract(sin(dot(p, vec3(41.3, 289.1, 117.7))) * 43758.5453); }

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 on_map = root.xz + origin;
	luck = hash(floor(on_map * 2.0));
	float kind = COLOR.a;
	float gust = sin(TIME * 0.9 + on_map.x * 0.035 + on_map.y * 0.021) * 0.5 + 0.5;
	float flutter = sin(TIME * 2.6 + w.x * 0.9 + w.z * 0.7 + w.y * 0.6);
	vec3 push = vec3(0.0);
	if (kind < 0.42) {
		float h = max(VERTEX.y, 0.0);
		push.xz = vec2(0.86, 0.5) * (gust * 0.42 + flutter * 0.10) * wind * h;
		vec3 away = w - walker;
		float near = 1.0 - smoothstep(0.25, 1.15, length(away.xz));
		push.xz += normalize(away.xz + vec2(0.001)) * near * h * 0.9 * step(abs(away.y), 2.0);
		push.y -= near * h * 0.55 * step(abs(away.y), 2.0);
		float reach = kind > 0.33 ? 190.0 : 84.0; // reeds and ferns are seen from further off than grass
		float left = 1.0 - smoothstep(reach * 0.6, reach, distance(root, CAMERA_POSITION_WORLD) + luck * 14.0);
		VERTEX *= left;
		VERTEX.y *= 1.0 - snow * (0.35 + luck * 0.45); // much of it is under
		push *= step(0.001, left); // what has shrunk to nothing must be exactly nothing
	} else {
		float h = max(w.y - root.y, 0.0);
		push.xz = vec2(0.86, 0.5) * (gust * 0.022 * h * sqrt(h) * 0.42 + (kind < 0.9 ? flutter * 0.045 : 0.0)) * wind;
	}
	VERTEX += inverse(mat3(MODEL_MATRIX)) * push;
	at = VERTEX;
}

void fragment() {
	float kind = COLOR.a;
	vec3 up = (INV_VIEW_MATRIX * vec4(normalize(NORMAL), 0.0)).xyz;
	vec3 color = COLOR.rgb;
	if (kind > 0.42 && kind < 0.6) {
		vec3 torn = at * 2.7 + 0.34 * sin(at.zxy * 17.0) + 0.20 * sin(at.yzx * 41.0); // leaves fall in ragged patches, not in cubes
		if (bare > 0.0 && hash3(floor(torn)) < bare * 1.02) discard;
		vec3 turned = mix(vec3(0.80, 0.49, 0.16), vec3(0.67, 0.25, 0.13), smoothstep(0.35, 0.95, luck));
		turned = mix(turned, vec3(0.78, 0.62, 0.22), smoothstep(0.5, 0.0, luck));
		color = mix(color, turned * (0.38 + dot(color, vec3(0.62))), smoothstep(luck * 0.45, luck * 0.45 + 0.5, autumn) * 0.88);
		color = mix(color, color * vec3(1.05, 1.12, 0.82), spring * 0.7);
	} else if (kind > 0.22 && kind < 0.42) {
		float green = clamp((color.g - max(color.r * 0.86, color.b)) * 7.0, 0.0, 1.0); // as green as the ground it grows from: see terrain.gdshader
		color = mix(color, vec3(0.74, 1.0, 0.46) * color.g, green * 0.5);
		color = mix(color, color * vec3(0.90, 1.08, 0.84), green * spring * 0.8);
		color = mix(color, vec3(0.70, 0.56, 0.29) * (0.45 + color.g), autumn * (0.45 + luck * 0.4));
		color = mix(color, mix(vec3(0.56, 0.52, 0.42), vec3(0.83, 0.86, 0.90), smoothstep(0.35, 0.8, luck)), snow * 0.8);
	}
	color = pow(max(color, vec3(0.0)), vec3(2.2));
	if (kind > 0.42) {
		float side = FRONT_FACING ? 1.0 : -1.0;
		float lying = smoothstep(0.30, 0.66, up.y * side) * smoothstep(0.1, 0.8, snow);
		color = mix(color, vec3(0.60, 0.66, 0.74), lying * (kind < 0.9 ? 0.88 : 0.72));
	} else {
		NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz); // lit like the ground it stands on
	}
	ALBEDO = color;
	if (kind < 0.9) BACKLIGHT = color * (kind < 0.42 ? 0.42 : 0.24);
	ROUGHNESS = 0.95;
}
