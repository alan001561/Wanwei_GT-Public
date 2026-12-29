shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform float night : hint_range(0,1) = 0.17;
uniform bool reduced = false;
uniform vec3 basin = vec3(-4096.,-228.,8192.);
uniform float drift = 0.0;
varying vec3 site;
varying float type_key;
varying float lot;

float hash21(vec2 p) {
	vec3 q=fract(vec3(p.xyx)*vec3(0.1031,0.1030,0.0973));
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float silk(vec2 u) {
	vec2 i=floor(u);
	vec2 t=fract(u); t=t*t*(3.0-2.0*t);
	return mix(mix(hash21(i),hash21(i+vec2(1.,0.)),t.x),
		mix(hash21(i+vec2(0.,1.)),hash21(i+vec2(1.)),t.x),t.y);
}
void vertex() {
	type_key=UV2.x;
	lot=UV2.y;
	site=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz-basin;
	if(abs(type_key-9.)<.3){
		VERTEX.x+=0.024*sin(TIME*1.85+site.z*1.5+site.x)*UV.y;
	}
}
void fragment() {
	if(CAMERA_POSITION_WORLD.y<basin.y-1. && site.y<-.91 && abs(site.x)<70. && site.z<40. && site.z> -180.){ discard; }
	int kind=int(type_key+.4);
	vec3 ink=pow(max(COLOR.rgb,vec3(.003)),vec3(2.15));
	vec2 u=UV+vec2(lot*4.13,lot*7.75);
	float rough=.78;
	float metal=0.;
	vec3 glow=vec3(0.);
	float d=length(VERTEX);
	float near_detail=1.-smoothstep(8.,reduced?16.:48.,d);
	float grain=silk(u*vec2(1.7,8.1));
	if(kind==0 || kind==10) {
		vec2 s=vec2(site.x+site.z*.61,site.y+site.z*.11-site.x*.056);
		if(kind==0){s=site.xz;}
		float v=silk(s*.53);
		float seam=abs(fract((s.y+v*.22)*2.6)-.5);
		float chip=1.-smoothstep(.002,.045,seam);
		float speck=reduced?grain:silk(s*19.+grain);
		ink*=.69+.38*v+.18*speck-.18*chip;
		ink=mix(ink,ink.bgr*vec3(.72,1.24,.94),.26*v);
		float wet=1.-smoothstep(-.81,-.24,site.y+v*.17);
		if(abs(site.x)<24. && site.z< -17. && site.z> -145.) {
			ink*=1.-.42*wet;
			rough-=.47*wet;
			ink+=vec3(.028,.058,.042)*(1.-smoothstep(.00,.038,abs(site.y+.56+v*.084)));
		}
	} else if(kind==1 || kind==2) {
		float bend=silk(u*vec2(.7,3.5));
		float g=.5+.5*sin(142.*u.y+6.*bend+grain*1.35);
		float cut=silk(u*vec2(2.,53.));
		ink*=(.75+.29*bend+.19*grain)+near_detail*(.18*(cut-.5)-.18*pow(g,5.));
		rough=kind==1?.57+.22*grain:.19+.12*grain;
		if(kind==2) {
			ink+=vec3(.085,.035,.018)*pow(1.-abs(dot(normalize(NORMAL),normalize(VIEW))),4.);
			metal=.11;
		}
	} else if(kind==3) {
		metal=.67;
		rough=.29+.18*grain;
		ink*=.76+.36*grain;
		glow=ink*.085;
	} else if(kind==4 || kind==6) {
		float weft=sin(u.x*213.)*sin(u.y*207.);
		if(kind==6) {weft=sin(u.x*210.+u.y*46.);}
		ink*=.87+grain*.23+near_detail*.075*weft;
	} else if(kind==5) {
		float pulse=.97+.03*sin(3.7*TIME+site.x+sin(TIME*1.413+site.z));
		glow=ink*(1.55+night*.93)*pulse;
	} else if(kind==7) {
		rough=.27;
		ink*=.88+.27*grain;
	} else if(kind==8 || kind==11) {
		glow=ink*(kind==8?.33:.18);
		rough=.46;
	} else {
		ink*=.72+.46*grain;
	}
	vec3 n=normalize(NORMAL);
	if(dot(n,VIEW)<0.) {n=-n;}
	NORMAL=n;
	vec3 swash=vec3(.03,.16,.135)*(.5+.5*sin(2.35*site.x+2.7*site.z+TIME+grain*1.1));
	if(abs(site.x)<25. && site.z < -16. && site.z> -147.) {
		glow+=swash*(1.-smoothstep(.1,2.,site.y))*.36;
	}
	float tint=1.-.36*night;
	ALBEDO=ink*tint;
	ROUGHNESS=rough;
	METALLIC=metal;
	EMISSION=glow+ink*vec3(.104,.145,.16)*tint;
}
