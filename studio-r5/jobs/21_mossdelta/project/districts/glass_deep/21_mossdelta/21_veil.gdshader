shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_never, blend_mix;
uniform float dusk=0.;
uniform float speed=0.28;
uniform float opacity=0.37;
void fragment(){
	vec2 p=UV-.5;
	float time=TIME*speed;
	float swirl=sin(13.*p.y+time*2.+sin(17.*p.x+time*3.));
	float air=sin(14.*p.x+time+sin(18.*p.y+time*5.)*.61);
	float soft=1.-smoothstep(.03,.49,length(p+vec2(swirl*.034,air*.044)));
	ALBEDO=COLOR.rgb*mix(vec3(1.),vec3(.46,.66,.79),dusk);
	ALPHA=soft*opacity*(.81+.105*swirl+.084*air);
}
