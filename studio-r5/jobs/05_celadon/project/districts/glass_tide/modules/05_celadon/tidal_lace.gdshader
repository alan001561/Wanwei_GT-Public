shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform float tide_m : hint_range(-0.45,0.45);
uniform bool simple;
varying vec3 bed;

void vertex() {
	bed = VERTEX;
	VERTEX.y = tide_m + 0.033;
	NORMAL = vec3(0.0,1.0,0.0);
}

void fragment() {
	float depth = tide_m-bed.y;
	float curve = 0.8*sin(bed.z*0.7+bed.x*0.41)+0.3*cos(bed.x*1.45-bed.z*0.6);
	float f = depth+curve*0.055+0.04*sin(TIME*1.1+curve*2.2);
	float rim = abs(f-0.156);
	float trail = abs(f-0.49-curve*0.075);
	if (depth<0.01 || (rim>0.043+0.026*curve && (simple || trail>0.018 || curve<0.25))) {
		discard;
	}
	float grain = sin(bed.x*6.2+sin(bed.z*4.0)+bed.y*8.7)*sin(bed.z*5.4-bed.x*1.25);
	ALBEDO = mix(vec3(0.22,0.64,0.58),COLOR.rgb,0.71+grain*0.20);
	EMISSION = ALBEDO*0.075;
	ROUGHNESS = 0.56;
}
