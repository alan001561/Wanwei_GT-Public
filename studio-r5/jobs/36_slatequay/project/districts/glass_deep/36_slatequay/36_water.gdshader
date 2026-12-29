shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_opaque, specular_schlick_ggx;

uniform float night=0.18;
uniform float damp=0.78;
uniform int mode=0;
uniform vec3 lamp_a;
uniform vec3 lamp_b;
uniform vec3 lamp_c;
uniform vec3 lamp_d;
varying vec3 place;
varying vec2 loc;

float wake(vec2 q,float t) {
	return sin(dot(q,vec2(1.4,2.7))+t*1.047)*.471 + sin(dot(q,vec2(-3.386,1.205))-t*1.38)*.293 + sin((q.x*4.05-q.y*2.3)+t*1.635)*.171;
}
float reflection(vec3 pos,vec3 eye,vec3 n){
	vec3 v=pos-place;
	float d=length(v);
	vec3 half_v=normalize(eye+normalize(v));
	float spec=pow(max(0.,dot(n,half_v)),56.);
	return spec/(1.+d*d*.025);
}
void vertex(){
	place=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	loc=place.xz+vec2(8192.,12288.);
	float amplitude=mode==0?.043:(mode==1?.0028:.004);
	VERTEX.y+=wake(loc,TIME)*amplitude;
}
void fragment(){
	vec2 q=loc;
	vec2 cell=fract(q*1.75)-.5;
	float phase=fract(TIME*1.075+sin(dot(floor(q*1.75),vec2(137.,51.)))*27.784);
	float ring=(1.-smoothstep(0.,.056,abs(length(cell)-phase*.414)))*(1.-phase)*damp;
	float t=TIME;
	vec2 uv=q*(mode==1?3.12:1.);
	float ripple=wake(uv,t);
	vec2 wave=vec2(ripple,wake(uv+vec2(1.117,.171),t))*(mode==0?.12:.069);
	wave+=cell*ring*.176;
	vec3 n=normalize(vec3(wave.x,1.,wave.y));
	NORMAL=normalize((VIEW_MATRIX*vec4(n,0.)).xyz);
	vec3 v=normalize(CAMERA_POSITION_WORLD-place);
	float fresnel=pow(1.-max(0.,dot(n,v)),3.);
	float shine=reflection(lamp_a,v,n)+reflection(lamp_b,v,n)+reflection(lamp_c,v,n)+reflection(lamp_d,v,n);
	vec3 col=mix(vec3(.053,.184,.196),vec3(.192,.39,.431),fresnel);
	ALBEDO=col*(1.04+.054*ripple-.25*night);
	METALLIC=.11;
	ROUGHNESS=.144+.049*ripple;
	SPECULAR=.71;
	EMISSION=shine*vec3(1.,.508,.186)*(.56+.86*night)+col*(.05+.24*fresnel)+ring*.068;
	if(mode==2){
		EMISSION+=vec3(.129,.221,.214)*pow(abs(sin(q.x*13.+q.y*23.-TIME*6.)),14.);
	}
	ALPHA=mode==0?.96:(mode==1?COLOR.g*(.396+.39*damp):.618+.194*damp);
}
