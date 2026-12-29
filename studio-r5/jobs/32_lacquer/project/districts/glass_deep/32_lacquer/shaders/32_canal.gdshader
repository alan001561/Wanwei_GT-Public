shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always;

uniform vec3 basin = vec3(-4096.,-228.,8192.);
uniform sampler2D mirror : filter_linear,repeat_disable;
uniform bool reflecting = false;
uniform bool reduced = false;
uniform float night : hint_range(0,1) = 0.2;
uniform vec2 vessel = vec2(0.,-22.5);
uniform vec2 forward_axis = vec2(0.,-1.);
uniform float speed = 0.;
uniform float mooring = 0.;
varying vec3 site;
varying float soundings;
varying float bank;

float sweep(float k) {
	return .5+.5*cos(k+1.7*sin(k*.51));
}
void vertex() {
	site=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz-basin;
	soundings=UV.x;
	bank=UV.y;
	float f=sin(site.z*.53+TIME*.92+sin(site.x*.88));
	float g=sin(dot(site.xz,vec2(.44,-.68))+TIME*1.27);
	VERTEX.y+=smoothstep(.07,1.4,bank)*(.018*f+.011*g);
}
void fragment() {
	vec2 p=site.xz;
	float a=sin(dot(p,vec2(.33,2.43))+TIME*1.18+sin(p.x*2.43+TIME*.84));
	float b=cos(dot(p,vec2(.71,3.8))-TIME*1.89+cos(p.x*3.3-TIME*.87));
	float small=sin(p.y*14.2+p.x*1.32+TIME*2.33+a*1.2);
	vec2 ripple=vec2(a*.58+b*.26, a+.56*b+.21*small);
	float grazing=pow(1.-clamp(abs(dot(VIEW,normalize(NORMAL))),.0,1.),2.);
	vec3 fresh=mix(vec3(.093,.29,.24),vec3(.012,.105,.119),smoothstep(.38,3.5,soundings));
	fresh*=.89+.11*a+.047*small;
	vec3 image=vec3(.042,.093,.134)*(.75+.5*sin(p.y*.18+a*.3));
	float wharf=1.-smoothstep(.9,6.3,abs(p.y+69.+a*.4));
	image=mix(image,vec3(.078,.033,.026),wharf*.78);
	float pillars=1.-smoothstep(.03,.92,abs(abs(p.x+.16*b)-10.9));
	image+=pillars*wharf*vec3(.095,.057,.044);
	if(reflecting && !reduced){
		vec2 uv=vec2(SCREEN_UV.x,1.-SCREEN_UV.y)+ripple*vec2(.004,.011);
		vec3 real=textureLod(mirror,clamp(uv,vec2(.002),vec2(.998)),0.).rgb;
		image=real*vec3(.77,.85,.89)+vec3(.004,.026,.038);
	}
	vec3 result=mix(fresh,image,.29+.5*grazing);
	float lane=abs(abs(p.x+a*.34)-3.7);
	float gold=exp(-lane*2.7)*max(exp(-abs(p.y+18.)*.16),exp(-abs(p.y+144.)*.16));
	gold+=.42*exp(-.74*abs(abs(p.x+b*.26)-8.6))*exp(-.17*abs(p.y+69.));
	result+=vec3(.92,.39,.075)*gold*smoothstep(.25,1.18,a+b*.4);
	float tide=1.-smoothstep(.03,.145,abs(bank-.19-.09*a-.03*b));
	float edge=1.-smoothstep(.035,.155,bank);
	float lace=smoothstep(.79,1.,a*.64+b*.55)*.07;
	vec2 rel=p-vessel;
	float along=-dot(rel,forward_axis);
	float width=abs(dot(rel,vec2(-forward_axis.y,forward_axis.x)));
	float v=width-(.73+along*.22);
	float wake=smoothstep(-2.6,-.42,along)*(1.-smoothstep(1.,11.,along))*speed;
	wake*=1.-smoothstep(.045,.28,abs(v+.09*b));
	float loop=abs(length(rel*vec2(.8,.94))-2.-mod(TIME*1.23,2.5));
	wake+=max(0.,1.-loop*8.)*mooring*.53;
	result+=vec3(.41,.72,.61)*(.17*tide+.23*edge+lace+wake*(.45+.19*b));
	result*=1.-night*.36;
	ALBEDO=result;
}
