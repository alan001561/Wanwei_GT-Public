shader_type spatial;
render_mode cull_disabled, blend_mix;
varying vec3 bed;
void vertex(){
	bed = VERTEX;
}
void fragment(){
	float ripple = sin(dot(bed.xz,vec2(2.1,3.2))-TIME*2.35+sin(bed.x*3.6+TIME*0.6));
	float glint = smoothstep(0.84,1.0,ripple) * smoothstep(0.1,0.95,sin(bed.z*5.1+TIME));
	ALBEDO = mix(COLOR.rgb * (0.88+0.09*ripple),vec3(0.87,1.0,0.94),glint*0.61);
	ROUGHNESS = 0.24;
	ALPHA = 0.84;
}
