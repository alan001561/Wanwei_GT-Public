shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform float power=0.;
uniform vec2 direction=vec2(1.,0.);
varying float amount;
void vertex(){
	vec3 center=MODELVIEW_MATRIX[3].xyz;
	vec3 eye=normalize(-center);
	float dot_eye=dot((mat3(INV_VIEW_MATRIX)*eye).xz,direction);
	float focus=pow(max(0.,dot_eye),21.);
	amount=(.67+1.03*focus)*smoothstep(4.,13.,length(center))*(1.-smoothstep(275.,525.,length(center)));
	vec3 xyz=center+eye*2.05+VERTEX*(1.+focus*.25);
	POSITION=PROJECTION_MATRIX*vec4(xyz,1.);
}
void fragment(){
	vec2 p=2.*UV-1.;
	float r2=dot(p,p);
	float glow=(exp(-r2*6.)*.22+.67*exp(-r2*41.))*(1.-smoothstep(.62,1.,r2));
	ALBEDO=vec3(1.,.515,.18);
	ALPHA=power*amount*glow;
}
