shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;

uniform float seconds;
uniform float warmth;
uniform float swell;
uniform bool simple;
varying float lift;
varying float seed;

void vertex(){
	lift=UV.y;
	seed=COLOR.r;
	float t=seconds+seed*14.;
	float width=.026+lift*.093;
	vec2 wind=vec2(sin(t*1.93+lift*3.29),cos(t*1.16+lift*4.27));
	vec2 across=vec2(cos(seed*13.+lift),sin(seed*13.+lift));
	VERTEX.xz+=across*width*(UV.x-.5)*2.+wind*lift*(.044+.074*lift)+vec2(.052*swell,0.)*lift;
	VERTEX.y*=.69+.23*warmth+.15*sin(seed*8.+t*2.33);
}
void fragment(){
	float p=lift*7.91-seconds*2.48+seed*8.;
	float a=1.-smoothstep(.09,.5,abs(UV.x-.5+.047*sin(p*1.88)));
	float plume=.55+.45*sin(p+sin(p*.73));
	float dissolve=(1.-smoothstep(.34,1.,lift))*smoothstep(.003,.14,lift);
	ALBEDO=mix(vec3(.59,.82,.88),vec3(1.,.86,.62),warmth);
	ALPHA=a*dissolve*(.075+.119*warmth)*(.44+.56*plume)*(simple?.81:1.);
}
