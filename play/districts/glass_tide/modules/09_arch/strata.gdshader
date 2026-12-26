shader_type spatial;
render_mode cull_disabled;
varying vec3 rock;
varying float slope;

void vertex() {
	rock = VERTEX;
	slope = abs(NORMAL.y);
}

void fragment() {
	vec3 p = rock;
	float drift = sin(p.x * 0.28 + p.z * 0.13) + 0.45 * sin(p.z * 0.46 - p.y * 0.21);
	float bed = p.y + drift * 0.49 + p.x * 0.066 + p.z * 0.04;
	float flint = sin(bed * 3.6 + 0.13 * sin(17.0 * bed + drift));
	float lamina = smoothstep(0.68, 0.97, flint);
	float silt = 0.5 + 0.5 * sin(18.4 * bed + 1.5 * drift + sin(p.x * 1.67));
	float wet = 1.0 - smoothstep(0.48, 2.45, p.y + drift * 0.17);
	float salt = 1.0 - smoothstep(0.04, 0.26, abs(p.y - 1.5 - drift * 0.18));
	float turf = smoothstep(39.3, 43.3, p.y + drift) * smoothstep(0.62, 0.95, slope);
	vec3 stone = COLOR.rgb * (0.88 + 0.1 * sin(bed * 1.33) - 0.14 * lamina + 0.07 * silt);
	stone = mix(stone, vec3(0.018, 0.078, 0.084), wet * 0.76);
	stone += vec3(0.23, 0.26, 0.21) * salt * (0.45 + 0.55 * silt);
	ALBEDO = mix(stone, vec3(0.20, 0.36, 0.14) * (1.0 + 0.23 * drift), turf);
	ROUGHNESS = mix(0.91, 0.34, wet);
}
