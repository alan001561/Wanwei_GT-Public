shader_type spatial;
render_mode unshaded,cull_disabled,blend_add,depth_draw_never;
varying float speed;
varying vec2 f;
uniform float night=0.;
void vertex(){
	f=UV;
	speed=UV2.x;
	if(speed>1.5) VERTEX.x+=sin(TIME*.57+VERTEX.y*.52)*.08;
}
void fragment(){
	float v=fract(f.y*.63+TIME*(.75+speed*.34)+sin(f.x*27.)*.032);
	float mask=sin(3.1415926*clamp(f.x,0.,1.));
	float thread=sin(f.x*146.+sin(f.y*7.+TIME)*1.1);
	float glisten=smoothstep(.37,.76,v)*(1.-smoothstep(.76,.975,v));
	float light=speed>1.?(.20+.046*thread+.3*glisten):(.13+.04*sin(TIME*.5+f.x*19.)+.04*glisten);
	vec3 tone=COLOR.rgb*(.86+night*.19);
	if(!OUTPUT_IS_SRGB) tone=pow(tone,vec3(2.1));
	ALBEDO=tone;
	ALPHA=mask*light*(.68+.32*sin(clamp(f.y,0.,1.)*3.14));
}
