shader_type spatial;
render_mode blend_mix, cull_disabled, unshaded, depth_draw_never, shadows_disabled;
uniform float heat:hint_range(0,1)=1.0;
uniform vec3 tint:source_color=vec3(1.0,.767,.541);
uniform float seed=0.0;
uniform float drift=1.0;
void vertex(){
	float t=UV.y;
	float a=TIME*drift+seed*5.31-t*6.1;
	float turn=t*2.0+seed*6.283;
	VERTEX.x+=sin(a)*(.074+.25*t)+.18*t*cos(turn);
	VERTEX.z+=cos(a*.73+turn)*(.067+.39*t);
	VERTEX.y+=.028*sin(a*1.72)*t;
}
void fragment(){
	float p=UV.y;
	float edge=sin(3.14159265*clamp(UV.x,0.0,1.0));
	float soft=smoothstep(0.0,.19,p)*(1.0-smoothstep(.38,1.0,p));
	float curl=.71+.29*sin(TIME*drift*2.6-p*15.0+sin(UV.x*6.28+seed));
	ALBEDO=tint;
	ALPHA=clamp(soft*edge*edge*curl*heat*.395,0.0,.47);
}
