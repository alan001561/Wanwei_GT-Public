shader_type spatial;
render_mode cull_disabled;
void vertex(){
	float phase = TIME * 1.35 + VERTEX.x * 0.28 + VERTEX.z * 0.15;
	float drift = sin(phase) * 0.12 + sin(phase * 2.7) * 0.031;
	VERTEX.xz += drift * vec2(0.75, 0.55 * sin(TIME * 0.46 + VERTEX.z * 0.17));
}
void fragment(){
	ALBEDO = COLOR.rgb * (0.87 + 0.18 * UV.x);
	ROUGHNESS = 0.79;
	BACKLIGHT = COLOR.rgb * 0.32;
}
