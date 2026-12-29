shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "31_grain.gdshaderinc"
uniform float night=0.;
uniform float wet=.27;
uniform bool lean=false;
varying float layer;
void vertex(){
	layer=COLOR.a*255.;
	float u=UV.x;
	float v=UV.y;
	float cavity=sin(43.*u+v*16.-4.3*TIME+layer);
	VERTEX.z+=cavity*.046;
}
void fragment(){
	if(!FRONT_FACING){ NORMAL=-NORMAL; }
	float v=clamp(UV.y,.0,1.);
	float u=UV.x;
	float travel=TIME*.343;
	float t=v-travel+layer*.121;
	float broad=grain(vec2(11.4*u,t*3.1));
	float streak=grain(vec2(78.4*u+1.9*broad,9.4*t));
	float drip=lean ? streak : swirl(vec2(128.*u+4.4*streak,11.04*t));
	float edges=1.-smoothstep(.018,.081,min(u,1.-u));
	float froth=smoothstep(.61,.86,.427*drip+.333*streak+.24*broad);
	float crest=1.-smoothstep(0.,.26,v);
	float foam=clamp(froth*.97+edges*.76+.376*crest+smoothstep(.85,1.03,v),0.,1.);
	float sheen=pow(1.-abs(dot(NORMAL,VIEW)),2.);
	vec3 c=mix(vec3(.097,.488,.535),vec3(.529,.858,.786),broad*.79+.21*streak);
	c+=vec3(.056,.103,.158)*(sin(112.*u+1.7*broad+sin(v*7.4))*.5+.5)*drip;
	c=mix(c,vec3(.912,.998,.92),foam);
	c=mix(c,vec3(.933,1.,.845),sheen*.58);
	c*=mix(vec3(1.),vec3(.42,.708,.862),night);
	ALBEDO=pigment(c*.74);
	EMISSION=pigment(c*(.389+.22*foam+.131*sheen));
	ROUGHNESS=.29+.47*foam;
	SPECULAR=.52;
}
