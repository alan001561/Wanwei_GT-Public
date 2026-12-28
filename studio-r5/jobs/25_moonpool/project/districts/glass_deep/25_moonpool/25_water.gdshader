shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,blend_mix;

uniform float night : hint_range(0.,1.) = 0.0;
uniform bool simple = false;
uniform vec3 ripple = vec3(0.,0.,100.);
uniform int signal_type = 0;
uniform float tide = 0.0;
uniform float glints = 0.0;
varying vec2 at;
varying vec2 slope;

float twinkle(vec2 a) {
	vec3 p=fract(vec3(a.xyx)*vec3(.091,.116,.137));
	p+=dot(p,p.zxy+11.43);
	return fract((p.x+p.z)*p.y);
}
float belt(float x,float width) {
	return 1.-smoothstep(width*.38,width,abs(x));
}
void vertex() {
	at=VERTEX.xz;
	float u=dot(at,vec2(.36,.85))+TIME*.86;
	float v=dot(at,vec2(.97,-.51))+TIME*1.31;
	float s=sin(u)*.041+sin(v)*.025;
	float rad=distance(at,ripple.xy);
	float age=ripple.z;
	if (age<1.5) s+=.087*sin((rad-age*2.3)*8.)*belt(rad-age*2.,1.)*(1.-age/1.5);
	VERTEX.y+=s;
	slope=vec2(.036*cos(u),.027*cos(v));
}
void fragment(){
	vec2 p=at;
	float t=TIME;
	float d=length(p/vec2(92.,68.));
	float a=sin(p.x*.96+p.y*1.35+t+sin(p.y*1.4+t*.5)*.95);
	float b=sin(p.y*.98-p.x*.46-t*.61+sin(p.x*.64+t*.27));
	float c=sin(p.y*3.8-p.x*.25+t*.83+a*.45);
	float fine=simple?0.:sin(p.y*11.6+p.x*1.41-t*2.4+b*.42)*.42;
	float edge=sin(p.x*.34+p.y*.21)+.38*b;
	float shelf=d+.006*edge;
	vec3 bed=mix(vec3(.018,.103,.213),vec3(.033,.227,.32),smoothstep(.20,.50,shelf));
	bed=mix(bed,vec3(.041,.352,.418),smoothstep(.54,.82,shelf));
	bed=mix(bed,vec3(.18,.59,.579),smoothstep(.83,.998,shelf));
	float laces=belt(a+b+.3*c,.105);
	float rim=pow(1.-clamp(abs(dot(VIEW,NORMAL)),0.,1.),3.);
	float wave=.5+.5*sin(p.x*.34+3.*b+2.1*a+c*.5);
	vec3 col=bed*(.89+wave*.16)+vec3(.056,.193,.17)*laces*smoothstep(.42,.985,shelf);
	vec2 reflection=vec2((p.x+7.)*.048+.11*a+.074*fine, (p.y-12.)*.031+.07*b+.11*c);
	float curve=belt(length(reflection)-1.,.34)*(1.-smoothstep(-.48,.43,reflection.x));
	float caustic=belt(.042*(p.x+4.)+slope.x+.17*a+.08*c,.49)*smoothstep(-55.,49.,p.y);
	float schlick=smoothstep(1.05,1.95,a+.7*b+.42*c+fine*.33);
	col+=vec3(.32,.71,.77)*(curve*(.16+wave*.44)+schlick*.46+.13*caustic);
	col+=vec3(.46,.91,.94)*rim*.48;
	col+=vec3(.76,.91,.79)*smoothstep(.984,.999,shelf+.002*c-.004*tide)*(.53+.27*b);
	float drops=step(.965,twinkle(floor(p*vec2(.95,3.6))))*pow(max(0.,sin(p.y*7.+t*1.6+b)),6.);
	col+=vec3(.59,.93,1.)*drops*(.45+glints*.34);
	float lamps=belt(p.x+24.+.64*b,.96)+belt(p.x+29.+.45*a,1.3)+belt(p.x-27.+.66*b,.8);
	col+=vec3(1.,.46,.12)*lamps*smoothstep(39.,67.,p.y)*(.37+.23*c+.1*night);
	col*=mix(vec3(1.),vec3(.62,.79,.94),night);
	float age=ripple.z;
	float ink=0.;
	if(age<1.66){
		float r=distance(p,ripple.xy);
		ink=belt(r-.12-age*1.43,.06);
		if (signal_type>=2) {
			ink+=belt(r-.08-age*2.58,.084);
			ink+=.65*belt(r+.18-age*1.66,.047);
		}
		ink*=1.-smoothstep(.27,1.66,age);
		col+=mix(vec3(.61,.97,.98),vec3(1.,.7,.27),float(signal_type==3))*ink;
	}
	if(!OUTPUT_IS_SRGB) col=pow(max(col,vec3(0.)),vec3(2.0));
	ALBEDO=col;
	ALPHA=clamp(.48+.15*rim+.22*(1.-d)+.12*schlick+.22*ink,.39,.88);
}
