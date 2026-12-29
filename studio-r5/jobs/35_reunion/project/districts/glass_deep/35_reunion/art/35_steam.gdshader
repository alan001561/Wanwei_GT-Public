shader_type spatial;
render_mode cull_disabled, unshaded, blend_mix, depth_draw_never, shadows_disabled;

uniform float heat : hint_range(0,1) = 0.38;
uniform float phase = 0.0;
varying float life;

void vertex() {
	float t=fract(TIME*.485+phase);
	life=t;
	float a=phase*46.7;
	float r=.122+.084*sin(phase*33.);
	vec3 core=vec3(sin(a)*r+.137*sin(6.1*t+a)*t+.146*t*t,t*(.857+.713*heat),cos(a)*r+.082*cos(t*8.+a));
	vec3 face=(VIEW_MATRIX*MODEL_MATRIX*vec4(core,1.)).xyz;
	face.xy+=VERTEX.xy*vec2(.21+.49*t,.23+.524*t);
	POSITION=PROJECTION_MATRIX*vec4(face,1.);
}
void fragment(){
	vec2 p=UV*2.-1.;
	float w=sin(6.34*p.y+TIME*2.56+phase*39.);
	p.x+=.144*w;
	float falloff=1.-smoothstep(.013,.995,dot(p,p));
	float a=falloff*smoothstep(.0,.118,life)*(1.-smoothstep(.216,1.,life));
	ALBEDO=mix(vec3(1.,.803,.616),vec3(.814,.927,.957),smoothstep(.03,.49,life));
	ALPHA=(.16+.14*heat)*a*(.82+.16*w);
}
