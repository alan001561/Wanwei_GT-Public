shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform float dusk : hint_range(0,1) = 0.0;
uniform bool low = false;
uniform float flood = 0.0;
varying vec3 here;
varying float kind;

float seed2(vec2 v){
	vec3 a=fract(v.xyx*vec3(.1031,.1030,.0973));
	a+=dot(a,a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}
float mist(vec2 v){
	vec2 u=fract(v);
	u=u*u*(3.0-2.0*u);
	vec2 k=floor(v);
	return mix(mix(seed2(k),seed2(k+vec2(1,0)),u.x),mix(seed2(k+vec2(0,1)),seed2(k+1.0),u.x),u.y);
}
void vertex(){
	kind=floor(COLOR.a*15.+.51);
	here=VERTEX;
	if(kind>2.5&&kind<3.5&&!low){
		float phase=MODEL_MATRIX[3].z*1.32+MODEL_MATRIX[3].x*.43;
		float sway=sin(1.66*TIME+phase+here.x)*.013+sin(.57*TIME+phase)*.018;
		VERTEX.x+=sway*clamp(here.y,0.,1.2);
	}
}
void fragment(){
	vec3 c=COLOR.rgb;
	float f=mist(UV*vec2(11.,15.));
	float b=mist(here.xz*3.9+here.y*.72);
	float k=kind;
	float spec=.29;
	float rough=.79;
	float metal=0.;
	vec3 glow=vec3(0.);
	if(k<1.5){
		// 顺木纹、节疤暗芯与湿木覆光。
		float knot=mist(UV*vec2(2.05,10.15));
		float cut=sin(UV.y*202.+UV.x*3.+sin(UV.x*6.+knot*5.7)*1.64+4.*knot);
		float grain=.88+.15*knot+.07*cut;
		if(!low){grain-=.105*smoothstep(.6,.91,abs(cut))*mist(UV*vec2(11.,69.));}
		c*=grain;
		rough=mix(.37,.69,f);
		spec=.49;
	}else if(k<2.5){
		float fault=abs(sin(here.y*12.9+here.x*.46+here.z*.61+3.*b));
		c*=.78+.17*b+.13*f+.09*smoothstep(.14,.21,fault);
		rough=.81-.21*b;
	}else if(k<3.5){
		float rib=abs(sin(atan(UV.y+.0001,UV.x+.0001)*6.));
		c*=.94+.13*f+.09*(1.-smoothstep(.03,.15,rib));
		rough=.42;
		glow=c*vec3(.045,.125,.08)*(.7+dusk);
	}else if(k<4.5){
		metal=.68;
		rough=.31+.23*f;
		c=mix(c,c*vec3(.56,.92,.85),smoothstep(.5,.9,b));
	}else if(k<5.5){
		float flare=.91+.065*sin(TIME*3.+b)+.025*cos(TIME*7.);
		c*=.8+.19*flare;
		glow=c*vec3(1.18,1.,.76)*flare*(.86+.82*dusk);
		rough=.82;
	}else if(k<6.5){
		c*=.94+.045*sin(here.y*248.+.66*b)+.088*f;
		rough=.23;
		spec=.74;
	}else if(k<7.5){
		c*=.95+.036*sin(UV.x*330.)+.042*sin(UV.y*412.);
		rough=.9;
	}else if(k<8.5){
		c*=.88+.15*f+.055*cos(36.*UV.y+13.*UV.x);
		rough=.23;
		metal=.16;
		glow=c*(.19+.15*dusk);
	}else if(k<10.5){
		glow=c*(1.38+.15*sin(TIME*7.+here.z*16.)+.15*b);
	}else if(k<11.5){
		// 同一河床的水痕。UV.x 是枯水季水面至河床的有符号高度。
		float depth=UV.x+.39*flood;
		float wet=smoothstep(-.32,.12,depth+.12*(b-.5));
		float mottled=.86+.22*b;
		if(!low){mottled*=.89+.17*mist(here.xz*16.2)+.084*mist(here.xz*65.);}
		c*=mottled*mix(1.,.74,wet);
		float refractline=sin(here.x*4.3+sin(here.z*3.7-TIME)*1.3+TIME)*sin(here.z*4.8+sin(here.x*4.1+TIME*.65));
		glow=vec3(.074,.19,.15)*smoothstep(.74,.97,refractline)*wet;
		rough=.93-.61*wet;
	}else{
		float r=abs(sin(here.y*2.5+here.x*.18+here.z*.06+mist(here.xz*.12)*1.4));
		float stratum=1.-smoothstep(.02,.12,r);
		c*=.82+.16*b+.11*mist(here.xz*.42)-.17*stratum;
		rough=.82;
	}
	if(!FRONT_FACING){ NORMAL=-NORMAL; }
	ALBEDO=c;
	EMISSION=glow+c*(.052+.073*dusk);
	ROUGHNESS=rough;
	METALLIC=metal;
	SPECULAR=spec;
}
