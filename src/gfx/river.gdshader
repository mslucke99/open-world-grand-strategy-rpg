shader_type spatial;
render_mode cull_disabled;

void fragment() {
	float side = abs(UV.x * 2.0 - 1.0);
	float downstream = UV.y - TIME * 1.8;
	float curl = sin(UV.x * 25.0 + downstream * 0.41);
	float current = sin(downstream * 2.3 + curl * 1.4);
	float streak = sin(UV.x * 43.0 + sin(downstream * 0.52) * 1.2);
	float bank = smoothstep(0.56, 0.99, side);
	float waterfall = smoothstep(0.17, 0.52, COLOR.r);
	float distance_fade = 1.0 - smoothstep(40.0, 190.0, length(VERTEX));
	float foam = smoothstep(0.46, 0.96, current * 0.63 + streak * 0.37);
	foam *= mix(0.16, 0.65, bank) + waterfall * 0.65;
	foam *= distance_fade;
	vec3 deep = pow(COLOR.rgb, vec3(2.2));
	vec3 shallow = vec3(0.105, 0.227, 0.205);
	vec3 color = mix(deep, shallow, bank * 0.72 * (1.0 - waterfall));
	float sheen = pow(1.0 - abs(dot(normalize(NORMAL), VIEW)), 4.0);
	ALBEDO = color * (1.0 + current * 0.08 * distance_fade) + foam * vec3(0.32, 0.43, 0.43);
	EMISSION = sheen * vec3(0.027, 0.049, 0.058) + foam * waterfall * vec3(0.095, 0.13, 0.14);
	ROUGHNESS = 0.43 + foam * 0.25;
	SPECULAR = 0.40;
}
