shader_type spatial;
render_mode cull_disabled, unshaded, blend_add, depth_draw_never;
#include "31_grain.gdshaderinc"
uniform float night=0.;
uniform float wet=.27;
uniform bool lean=false;
varying float kind;
varying vec2 stone;
void vertex() {
	kind=COLOR.a*255.;
	stone=VERTEX.xz;
	VERTEX.x+=.196*sin(TIME*1.73+VERTEX.z)*(1.-UV.y);
}
void fragment() {
	vec2 xy=UV;
	float t=TIME*.191;
	float f=swirl(xy*vec2(2.83,3.75)+vec2(-.38*t,t)+stone*.038);
	float a=0.;
	if (kind<1.5) {
		float d=length((xy-vec2(.5,.79))*vec2(1.93,1.159));
		float w=.682-d+.691*(f-.5);
		float cloud=smoothstep(.0,.517,w);
		float fringe=smoothstep(-.023,.042,w)*(1.-smoothstep(.055,.153,w));
		float cut=smoothstep(.0,.088,min(min(xy.x,1.-xy.x),min(xy.y,1.-xy.y)));
		a=cut*(cloud*.106+fringe*.208*max(.0,.937-xy.x))*(.79+wet*.27);
	} else {
		float strip=sin(3.14159*xy.x);
		a=strip*strip*pow(1.-xy.y,1.33)*(.037+.054*f);
	}
	ALBEDO=pigment(COLOR.rgb*mix(vec3(1.),vec3(.43,.68,.914),night));
	ALPHA=a;
}
