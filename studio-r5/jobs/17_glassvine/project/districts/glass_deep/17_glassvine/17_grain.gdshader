shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform float dusk : hint_range(0.0,1.0) = 0.0;
uniform bool lean = false;
uniform vec3 dye : source_color = vec3(1.0);
uniform float wet : hint_range(0.0,1.0) = 0.0;
varying vec3 local_m;
varying vec3 island;
varying vec3 normal_m;
varying float craft;
varying float occlusion;

float rand2(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx)*vec3(.1031,.11369,.13787));
	p3 += dot(p3,p3.yzx+19.19);
	return fract((p3.x+p3.y)*p3.z);
}
float field(vec2 p) {
	vec2 i=floor(p);
	vec2 f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(rand2(i),rand2(i+vec2(1.0,0.0)),f.x),
		mix(rand2(i+vec2(0.0,1.0)),rand2(i+1.0),f.x),f.y);
}
float seam(float f,float w) {
	float edge=max(.002,fwidth(f)*.82);
	return (1.0-smoothstep(w,w+edge,abs(fract(f+.5)-.5)))*(1.0-smoothstep(.18,.42,edge));
}
void vertex(){
	craft=UV2.x;
	occlusion=UV2.y;
	local_m=VERTEX;
	island=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	normal_m=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	int k=int(round(craft));
	if (!lean && (k==6 || k==8)) {
		float flutter=sin(TIME*1.49+island.z*.32+island.y*2.1)+.42*sin(TIME*2.4+island.x*.9);
		VERTEX.x+=flutter*(k==6?.019:.04)*UV.y*UV.y;
	}
	if(k==9 && !lean){
		VERTEX.y+=.027*sin(island.x*.75+TIME*1.9)*sin(island.z*1.41+TIME);
	}
}
void fragment(){
	if (!FRONT_FACING){NORMAL = -NORMAL;}
	int k=int(round(craft));
	vec3 pigment=COLOR.rgb*dye;
	vec3 emit=vec3(0.0);
	vec3 nw=normalize(normal_m);
	vec2 stone_uv=local_m.xz*.61+local_m.y*vec2(.184,.89);
	float mottled=field(stone_uv*.84);
	float fine=lean?.5:field(stone_uv*8.83);
	float dist=length(VERTEX);
	float nearby=1.0-smoothstep(12.0,46.0,dist);
	float rough=.81;
	float metal=0.0;
	float damp=wet;
	float fresnel=pow(1.0-max(0.,dot(normalize(NORMAL),normalize(VIEW))),3.);
	vec2 uv=UV;
	if(k==0 || k==13) {
		float layer=local_m.y*1.25+.46*mottled+.16*fine+.044*local_m.x;
		float band=sin(6.28*layer);
		float lichen=smoothstep(.54,.82,mottled*.76+.24*fine);
		float up=smoothstep(.59,.95,nw.y);
		float erosion=field(stone_uv*2.51+fine*.19);
		vec2 cut=uv*vec2(.73,.48)+.024*vec2(mottled,fine);
		float grout=0.0;
		if (k==0) {
			cut.x+=floor(cut.y)*.44;
			grout=max(seam(cut.x,.008),seam(cut.y,.006))*up;
		}
		pigment*=.715+.352*mottled+.217*erosion+.073*band*(1.0-up);
		pigment=mix(pigment,pigment*vec3(.62,1.135,.86),lichen*.81);
		pigment*=1.0-.27*grout;
		pigment+=vec3(.056,.031,.012)*smoothstep(.88,.99,band)*nearby*(1.0-up);
		damp+=smoothstep(.64,.91,erosion)*.38;
		rough=.88;
	} else if(k==1 || k==2 || k==14){
		float g=field(uv*vec2(3.37,.563));
		float scale=k==1?5.4:15.3;
		float groove=uv.x*scale+g*1.17+.084*sin(uv.y*7.3+uv.x*3.);
		float furrow=seam(groove,.065);
		pigment*=.78+.41*g-.245*furrow+.07*fine;
		if(k==1){
			float curl=.5+.5*cos(groove*3.1416);
			pigment*=.9+.19*curl;
			pigment+=vec3(.11,.052,.012)*smoothstep(.69,.809,g)*nearby;
		}
		if(k==2 && abs(nw.y)>.85){
			pigment*=1.0-.13*seam(uv.x*2.32,.006);
		}
		if(k==14){pigment*=.78+.43*field(uv*29.0);}
		rough=k==1?.86:.63;
	} else if(k==3 || k==11){
		metal=k==3?.66:.18;
		rough=.25+.18*fine;
		pigment*=.91+.16*mottled;
		pigment=mix(pigment,vec3(.063,.21,.18),.21*smoothstep(.68,.9,fine)*nearby);
		emit=pigment*(.039+.16*fresnel);
	} else if(k==4){
		float spot=field(uv*54.1);
		pigment*=.77+.306*mottled+.127*fine;
		pigment+=vec3(.105,.09,.063)*nearby*smoothstep(.86,.95,spot);
		pigment+=vec3(.063,.083,.094)*fresnel;
		rough=.235+.22*fine;
	} else if(k==5 || k==12){
		float amber=field(uv*1.73+mottled*1.6);
		float pollen=smoothstep(.915,.992,field(uv*17.0+vec2(0.,TIME*.063)));
		pigment*=.695+.34*amber;
		emit=pigment*(.48+.335*dusk+.115*amber+.027*sin(TIME*1.29+island.x));
		emit+=vec3(.34,.19,.053)*pollen*nearby;
		if(k==12){emit+=pigment*.514;}
		rough=.28;
	} else if(k==6){
		float axis=1.-smoothstep(.008,.026+fwidth(uv.x),abs(uv.x-.5));
		float venation=seam(uv.y*5.-abs(uv.x-.5)*2.39,.019);
		pigment*=.826+.29*uv.y+.18*mottled;
		pigment+=vec3(.084,.09,.036)*(axis+.29*venation)*nearby;
		emit=pigment*.107;
		rough=.74;
	} else if(k==7){
		float bloom=field(uv*28.+mottled*3.);
		float wax=field(uv*6.7+vec2(12.7,4.));
		pigment*=.637+.432*uv.y;
		pigment=mix(pigment,vec3(.76,.719,.82),(.03+.088*wax)*smoothstep(.17,.88,bloom)*nearby);
		emit=pigment*.082+vec3(.077,.048,.101)*fresnel;
		rough=.31+.27*bloom;
	} else if(k==8){
		float thread=seam(uv.x*48.,.132)+seam(uv.y*63.,.099);
		pigment*=.839+.165*mottled+.11*thread;
		rough=.873;
	} else if(k==9 || k==15 || k==10){
		vec2 flow=k==15?vec2(0.,TIME*1.12):vec2(TIME*.38,0.);
		float ripple=field(uv*vec2(.86,3.62)+flow+field(uv*.43+flow*.48)*.7);
		float foam=smoothstep(.694,.86,ripple);
		pigment*=.74+.435*ripple;
		pigment+=vec3(.099,.137,.14)*(fresnel+.73*foam);
		emit=pigment*.193+vec3(.086,.132,.117)*foam;
		rough=.16;
		metal=.12;
	}
	float cave_shadow=mix(.84,1.0,smoothstep(-243.,-218.,island.y));
	pigment*=occlusion*cave_shadow*(1.0-.185*damp);
	if (OUTPUT_IS_SRGB) {
		pigment=pow(max(pigment,vec3(0.0)),vec3(.454545));
		emit=pow(max(emit,vec3(0.0)),vec3(.72));
	}
	ALBEDO=pigment;
	ROUGHNESS=clamp(rough-.24*damp,.13,.94);
	METALLIC=metal;
	EMISSION=emit;
}
