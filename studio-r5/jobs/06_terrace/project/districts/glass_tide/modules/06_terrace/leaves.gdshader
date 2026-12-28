shader_type spatial;
render_mode cull_disabled;
uniform bool thin = false;
void vertex(){
	float phase = TIME * 1.35 + VERTEX.x * 0.28 + VERTEX.z * 0.15;
	float drift = UV.x * (sin(phase) * 0.12 + sin(phase * 2.7) * 0.031);
	VERTEX.xz += drift * vec2(0.75, 0.55 * sin(TIME * 0.46 + VERTEX.z * 0.17));
	VERTEX.y += 0.36 * drift * UV.x;
}
void fragment(){
	float ridge = thin ? 0.0 : 1.0-smoothstep(0.02,0.094,abs(UV.y));
	vec3 jade = COLOR.rgb * (0.79 + 0.29 * UV.x) + ridge*vec3(0.115,0.12,0.037);
	ALBEDO = OUTPUT_IS_SRGB ? jade : pow(jade,vec3(2.2));
	ROUGHNESS = 0.79;
	BACKLIGHT = ALBEDO * 0.29;
}
