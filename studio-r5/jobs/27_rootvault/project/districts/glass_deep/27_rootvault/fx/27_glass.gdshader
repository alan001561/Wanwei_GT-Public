shader_type spatial;
render_mode cull_disabled,blend_mix,depth_draw_never;
uniform float night=0.;
uniform bool spare=false;
varying vec3 point;
void vertex(){
	point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	if(!FRONT_FACING)NORMAL=-NORMAL;
	float edge=pow(clamp(1.-abs(dot(NORMAL,VIEW)),0.,1.),3.);
	float streak=.5+.5*sin(2.4*point.x+3.6*point.z+.77*point.y+TIME*.036);
	vec3 glaze=COLOR.rgb*mix(.92,1.06,streak);
	if(!OUTPUT_IS_SRGB)glaze=pow(glaze,vec3(2.2));
	ALBEDO=glaze;
	EMISSION=glaze*(.073+night*.22);
	ROUGHNESS=spare ? .42 : .16;
	SPECULAR=.66;
	ALPHA=.21+.39*edge+.033*streak;
}
