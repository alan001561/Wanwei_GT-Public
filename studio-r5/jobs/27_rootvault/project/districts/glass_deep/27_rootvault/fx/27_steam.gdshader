shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
uniform float night=0.;
uniform bool spare=false;
uniform vec3 fragrance = vec3(1.,.93,.76);
varying float phase;
void vertex(){
	phase=UV2.y*6.28318+MODEL_MATRIX[3].x*.82;
	float h=UV.y;
	float p=TIME*1.64+phase-6.*h;
	VERTEX.x+=h*(.076*sin(p)+.19*h);
	VERTEX.z+=h*(.062*cos(p*1.21)+.061*h);
	VERTEX.y*=1.+.105*sin(TIME+phase);
}
void fragment(){
	float h=UV.y;
	float pulse=sin(12.*h-TIME*2.89+phase);
	float f=pow(max(0.,1.-abs(UV.x*2.-1.)),1.9)*smoothstep(.0,.11,h)*(1.-smoothstep(.17,1.,h));
	ALBEDO=mix(mix(vec3(1.,.932,.742),vec3(.96,.833,.59),night),fragrance,.34);
	ALPHA=f*(.118+.044*pulse)*(spare ? .64 : 1.);
}
