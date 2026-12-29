shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// UV2.x 是本组材质族，UV2.y 是叶缘、幡尾和翼梢的权重。
uniform float dusk : hint_range(0.0, 1.0) = 0.0;
uniform bool thrift = false;
uniform float tide : hint_range(0.0, 1.0) = 0.32;
varying vec3 stone_p;
varying vec3 stone_n;
varying vec3 original;

float hash12(vec2 v) {
	vec3 p = fract(vec3(v.xyx) * vec3(0.1031,0.1030,0.0973));
	p += dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}
float grain(vec2 p) {
	vec2 cell=floor(p);
	vec2 a=fract(p);
	a=a*a*(3.0-2.0*a);
	return mix(mix(hash12(cell),hash12(cell+vec2(1,0)),a.x),
		mix(hash12(cell+vec2(0,1)),hash12(cell+vec2(1,1)),a.x),a.y);
}
float line_aa(float d,float width) {
	return 1.-smoothstep(width,width+max(fwidth(d),0.0001),d);
}
vec3 output_color(vec3 c) {
	c=clamp(c,vec3(0.0),vec3(1.0));
	if (OUTPUT_IS_SRGB) { return c; }
	return pow(c,vec3(2.2));
}
void vertex() {
	original=VERTEX;
	stone_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz-vec3(8192.,-228.,4096.);
	stone_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	int k=int(UV2.x+0.5);
	float w=UV2.y;
	float phase=stone_p.z*0.397+stone_p.x*0.281;
	if ((k==5||k==6||k==9) && w>0.) {
		if(w>1.9) {
			VERTEX.y+=0.032*sin(TIME*66.+phase);
		} else {
			float flutter=sin(phase+TIME*1.71)+.42*sin(phase*1.91+TIME*2.87);
			VERTEX.xz+=vec2(0.023,0.009)*w*flutter;
		}
	}
	if (k==7 || k==11) {
		VERTEX.y+=0.036*sin(TIME*1.2+stone_p.x*0.49)+0.021*sin(TIME*1.91+stone_p.z*0.71);
	}
	if (k==14) {
		VERTEX*=0.91+0.13*sin(TIME*2.11+phase);
	}
}
void fragment() {
	int k=int(UV2.x+0.5);
	vec3 base=COLOR.rgb;
	vec3 p=stone_p;
	vec3 n=normalize(stone_n);
	if (!FRONT_FACING) {
		NORMAL=-NORMAL;
		n=-n;
	}
	float rim=pow(1.-clamp(dot(normalize(NORMAL),normalize(VIEW)),0.,1.),3.);
	float rough=.76;
	float metal=0.;
	vec3 glow=vec3(0.);
	vec2 q=p.xz+vec2(p.y*.371,p.y*.718);
	float micro=thrift ? .5 : grain(q*11.3);
	float grainy=grain(q*.69);
	if (k==0 || k==13) {
		float warp=grain(q*.17);
		float strata=p.y*.87+warp*1.37+grainy*.27+dot(p.xz,vec2(.021,-.038));
		float seam=abs(fract(strata)-.5);
		base*=.77+.23*micro+.19*grainy+.09*sin(strata*4.67);
		base=mix(base,vec3(.19,.26,.26),.33*line_aa(seam,.023));
		base+=vec3(.094,.102,.063)*max(n.y,0.)*warp;
		float wet=smoothstep(.54,.83,warp+.17*tide);
		base*=1.-.16*wet;
		rough=.88-.55*wet;
		if(k==13) {base=mix(base,vec3(.265,.329,.362),.22);}
	} else if(k==1) {
		float knot=grain(vec2(UV.x*4.,UV.y*.68));
		float f=sin(42.*UV.x+5.1*knot+1.26*sin(UV.y*2.34)+.87*micro);
		float light_band=smoothstep(.62,.98,f);
		base*=.757+.18*knot+.058*f+.146*micro+.106*light_band;
		base+=vec3(.089,.042,.023)*grainy;
		rough=.54+.22*micro;
	} else if (k==2 || k==15) {
		float seam=abs(fract(p.y*1.27+grainy*.15)-.5);
		base*=.916+.08*grainy+.052*micro+.048*line_aa(seam,.016);
		rough=k==2 ? .44:.252;
		glow=base*(k==2 ? (.102+.13*dusk):.049)+vec3(1.,.69,.28)*rim*.091;
	} else if (k==3) {
		metal=.47;
		base*=.924+.134*grainy;
		rough=.311+.141*micro;
		glow=vec3(.18,.086,.026)*rim;
	} else if (k==4) {
		rough=.836;
		base*=.82+.17*micro+.129*grainy+.035*sin(p.y*66.);
	} else if (k==5 || k==6) {
		float vein=line_aa(abs(UV.x-.5),.014);
		float edge_v=abs(UV.x-.5)*2.;
		base*=.91+.067*micro+.092*edge_v+.12*vein;
		base+=vec3(.093,.066,.035)*smoothstep(.67,.94,UV.y);
		glow=base*(k==5?.035:.171)+base*rim*.08;
		rough=.54;
	} else if (k==7 || k==11) {
		vec2 current=q*.72+TIME*vec2(.134,-.12);
		float r=grain(current)+grain(current*2.027-TIME*.19)*.43;
		float ripple=1.-smoothstep(.007,.043,abs(r-.693));
		base=mix(base*.7,base*1.16,r*.74);
		base=mix(base,vec3(.49,.786,.739),rim*.477);
		base+=vec3(.103,.214,.178)*ripple;
		rough=.213;
		glow=base*(.135+.19*ripple+.17*rim);
	} else if (k==8 || k==14) {
		float breath=.5+.5*sin(TIME*1.41+p.z*.35);
		glow=base*mix(.38,.791,dusk)*(.95+.067*breath);
		if(k==14) {glow*=1.71;}
		base*=.68;
		rough=.46;
	} else if (k==9) {
		base*=.94+.1*micro+.045*cos(UV.x*71.)*sin(UV.y*92.);
		glow=base*.068;
	} else if(k==10) {
		vec2 flagstone=p.xz*vec2(.79,1.174)+.058*grainy;
		flagstone.x+=floor(flagstone.y)*.438;
		vec2 tile=floor(flagstone);
		vec2 v=abs(fract(flagstone)-.5);
		float gap=.5-max(v.x,v.y);
		float d=length(VERTEX);
		float near_factor=1.-smoothstep(22.,91.,d);
		float joint=line_aa(gap,.009)*near_factor;
		float chip=line_aa(abs(gap-.034),.012)*near_factor;
		base*=.789+.142*hash12(tile)+.114*micro+.113*grainy-.265*joint+.092*chip;
		float damp=smoothstep(.638,.802,grain(p.xz*.166)+.071*micro+.056*tide);
		base=mix(base,base*vec3(.72,.79,.86),damp*.85);
		rough=.873-.52*damp;
		float dappling=sin(p.x*.304+TIME*.244+grainy)+cos(p.z*.614+TIME*.31);
		base+=vec3(.044,.026,.012)*smoothstep(1.26,1.86,dappling);
	} else if(k==12) {
		base*=.916+.102*micro+.043*sin(UV.x*155.+UV.y*11.);
		glow=base*rim*.139;
		rough=.94;
	}
	base=mix(base,base*vec3(.88,.94,1.04),dusk*.47);
	ALBEDO=output_color(base);
	ROUGHNESS=rough;
	METALLIC=metal;
	EMISSION=glow+vec3(.019,.021,.023)*base;
}
