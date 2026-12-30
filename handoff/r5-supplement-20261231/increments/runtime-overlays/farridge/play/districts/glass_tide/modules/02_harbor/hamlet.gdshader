shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "bay_air.gdshaderinc"
uniform float night=0.;
uniform float lamp_energy=0.;
uniform float damp=0.;
varying vec3 land;
float dash(float x,float w){float r=fwidth(x);return (1.-smoothstep(w,w+max(.001,r),abs(fract(x)-.5)))*(1.-smoothstep(.14,.52,r));}
float salt(vec2 p){vec3 p3=fract(vec3(p.xyx)*vec3(.1031,.11369,.13787));p3+=dot(p3,p3.yzx+19.19);return fract((p3.x+p3.y)*p3.z);}
void vertex(){land=VERTEX;}
void fragment(){
	int type=int(UV2.x+.5);
	float glint=UV2.y;
	float air=bay_veil(land,length(VERTEX));
	vec3 hue=COLOR.rgb;
	vec3 ember=vec3(0.);
	float rough=.86;
	if(type==0){
		hue*=.85+.15*salt(floor(UV*vec2(2.,5.)));
	}else if(type==1){
		hue*=.81+.15*(1.-abs(2.*UV.y-1.));
	}else if(type==2){
		float ridge=dash(UV.x*3.8,.15);
		hue*=.89+.23*ridge-.13*dash(UV.y*3.5,.092);
		rough=.61-.25*damp;
	}else if(type==3){
		float muntin=max(dash(UV.x*5.,.062),dash(UV.y*3.,.051));
		vec2 dist=min(UV,1.-UV);
		float border=smoothstep(.012,.073,min(dist.x,dist.y)+.25*fwidth(UV.x));
		float open=border*(1.-muntin*.89);
		float warmth=glint*(.68+.32*smoothstep(.1,.87,UV.y));
		hue=mix(vec3(.125,.068,.053),vec3(.36,.266,.16),open);
		ember=vec3(1.58,.715,.224)*warmth*open*lamp_energy;
	}else if(type==4){
		vec2 q=UV*vec2(.88,2.3);q.x+=.5*mod(floor(q.y),2.);
		hue*=(.74+.39*salt(floor(q)))*(1.-.29*max(dash(q.x+.5,.019),dash(q.y+.5,.031)));
	}else if(type==5){
		ember=vec3(2.35,.618,.073)*lamp_energy*glint;
	}
	ALBEDO=hue*(1.-air)*mix(vec3(1.),vec3(.59,.683,.82),night);
	EMISSION=bay_air*air+ember*(1.-.88*air);
	ROUGHNESS=rough;
	SPECULAR=.21;
}
