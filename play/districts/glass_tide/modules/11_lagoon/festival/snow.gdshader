shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, diffuse_burley, specular_schlick_ggx;

uniform float night : hint_range(0.0,1.0);

void fragment() {
	vec3 c = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb,vec3(2.2));
	float fringe = smoothstep(0.81,1.0,UV.y);
	float rib = pow(abs(sin(UV.x*27.0+sin(6.0*UV.y))),10.0);
	float edge = pow(1.0-abs(dot(NORMAL,VIEW)),2.5);
	ALBEDO = c * (0.67 + rib*0.06);
	EMISSION = c * (0.127 + 0.154*fringe + 0.068*edge + 0.045*night);
	ROUGHNESS = 0.31 + rib*0.13;
	SPECULAR = 0.34;
	ALPHA = clamp(0.95-0.32*UV.y+0.20*fringe+0.13*edge,0.58,1.0);
}
