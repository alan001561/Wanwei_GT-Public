shader_type spatial;
render_mode cull_disabled, unshaded, blend_mix, depth_draw_never;
#include "31_grain.gdshaderinc"
uniform float night=0.;
uniform float wet=.27;
uniform bool lean=false;
varying float kind;
varying vec2 seed;
void vertex(){
	kind=COLOR.a*255.;
	seed=VERTEX.xz;
	VERTEX.y+=.086*sin(1.647*TIME+VERTEX.z*.645);
}
void fragment(){
	float t=TIME*.405;
	float a;
	if (kind<1.5) {
		float d=grain(vec2(seed.x*1.07,24.*(UV.y-t)));
		a=smoothstep(.17,.73,d)*sin(UV.x*3.14159);
	} else {
		float f=swirl(seed*.627+vec2(t,t*.6));
		a=(.197+.586*smoothstep(.221,.711,f))*sin(UV.y*3.14159);
	}
	ALBEDO=pigment(COLOR.rgb*mix(vec3(1.),vec3(.5,.845,.937),night));
	ALPHA=clamp(a,0.,.87);
}
