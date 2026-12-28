shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_opaque;
uniform float night:hint_range(0,1)=0.;
uniform float gust=1.;
uniform bool pour=false;
varying vec3 place;
void vertex() {
	place=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	if (!pour) {VERTEX.y+=.044*gust*sin(TIME*.91+place.z*.35+sin(place.x*.45));}
}
void fragment() {
	if(!FRONT_FACING) {NORMAL=-NORMAL;}
	vec2 p=pour?vec2(place.x*3.+place.z,place.y*1.2+TIME*3.6):place.xz*vec2(.41,.73)+vec2(.0,-TIME*.42);
	float a=.5+.5*sin(p.x*2.4+sin(p.y*2.51+TIME*.44));
	float b=.5+.5*cos(p.y*4.2+sin(p.x*2.31+TIME*.65)+a);
	float foam=smoothstep(.76,.99,a*b);
	float rim=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
	ALBEDO=mix(vec3(.048,.247,.253),vec3(.236,.54,.48),a*.23+rim*.53);
	ALBEDO=mix(ALBEDO,vec3(.74,.91,.81),(pour?.27:0.)+foam*.44);
	EMISSION=vec3(.09,.17,.144)*foam*(night+.22);
	ROUGHNESS=.21;
	SPECULAR=.56;
	ALPHA=pour?.46+.27*b:.87+rim*.11;
}
