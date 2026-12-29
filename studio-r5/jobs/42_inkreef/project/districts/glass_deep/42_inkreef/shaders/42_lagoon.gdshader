shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never, diffuse_burley, specular_schlick_ggx;

uniform float seconds = 0.;
uniform float swell = 0.;
uniform float level = -228.34;
uniform float amplitude = .225;
uniform float rain = 0.;
uniform float dusk = 0.;
uniform bool simple = false;
varying vec3 local_p;
varying float bottom;
varying float eye;

void vertex() {
	// 顶点保留实测床面标高。仅在着色时提升至水面，岸线不会漂离三角面。
	bottom=VERTEX.y;
	float y=level+amplitude*swell;
	vec2 xz=VERTEX.xz+vec2(4096.,8192.);
	float d=sin(xz.x*1.15+seconds)*.016+sin(xz.y*1.81+seconds*1.29)*.011;
	VERTEX.y=y+d*smoothstep(.0,.27,y-bottom);
	local_p=vec3(xz.x,VERTEX.y,xz.y);
	NORMAL=vec3(0.,1.,0.);
	eye=CAMERA_POSITION_WORLD.y-(MODEL_MATRIX*vec4(VERTEX,1.)).y;
}

float ripple(vec2 p, float t) {
	float a=sin(p.x*4.1+sin(p.y*3.36+t*.51)+t*.88);
	float b=sin(p.y*3.2+sin(p.x*1.78+t*.61)-.7*t);
	return .5*a+.5*b;
}

void fragment() {
	float deep=local_p.y-bottom;
	if (deep<.0007) {discard;}
	vec2 p=local_p.xz;
	float t=seconds;
	float n=ripple(p,t);
	float j=simple?0.:ripple(p.yx*2.51,t*1.54);
	float froth=1.-smoothstep(.019,.129,deep+.043*n+.027*j);
	float retreat=(1.-smoothstep(.013,.043,abs(deep-.165+.044*n)))*smoothstep(-.1,.86,j);
	vec2 rain_cell=fract(p*2.37)-.5;
	vec2 cell=floor(p*2.37);
	float time=fract(t*1.41+fract(sin(dot(cell,vec2(57.7,169.2)))*455.6));
	float ring=(1.-smoothstep(.011,.031,abs(length(rain_cell)-time*.42)))*(1.-time)*rain;
	float glint=pow(max(0.,n+j*.17-.02),11.);
	float edges=clamp(froth+retreat*.63+glint*.74+ring,0.,1.);
	vec3 normal=normalize(vec3(.116*n,1.,.091*j));
	if (!FRONT_FACING) { normal=-normal; }
	NORMAL=normalize((VIEW_MATRIX*vec4(normal,0.)).xyz);
	float fresnel=pow(1.-abs(dot(NORMAL,VIEW)),3.);
	vec3 color=mix(vec3(.091,.477,.475),vec3(.023,.144,.244),smoothstep(.13,3.9,deep));
	color+=vec3(.027,.135,.135)*n+vec3(.162,.264,.25)*fresnel;
	ALBEDO=mix(color,vec3(.68,.855,.738),edges);
	EMISSION=color*.126+vec3(.24,.63,.58)*edges*(.32+.22*dusk);
	ROUGHNESS=.245+.18*rain;
	SPECULAR=.41;
	ALPHA=clamp(.312+.14*smoothstep(.2,4.,deep)+.21*fresnel+edges*.46,.12,.91)*smoothstep(.018,.302,abs(eye));
}
