shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform float night : hint_range(0.,1.) = 0.;
uniform bool spare = false;
uniform float gloss : hint_range(0.,1.) = 0.0;
varying vec3 place;
varying vec3 axis;

float hash27(vec2 p) {
	vec3 v = fract(p.xyx * vec3(0.1031,0.1030,0.0973));
	v += dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}
float fleck(vec2 p) {
	vec2 u=fract(p);
	vec2 i=floor(p);
	u=u*u*(3.0-2.0*u);
	return mix(mix(hash27(i),hash27(i+vec2(1,0)),u.x),
		mix(hash27(i+vec2(0,1)),hash27(i+vec2(1,1)),u.x),u.y);
}
float thread(float a) {
	float w=max(0.012,fwidth(a)*0.88);
	return (1.0-smoothstep(.006,.006+w,abs(a)))*clamp(.24/w,0.,1.);
}
void vertex() {
	place = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	axis = normalize(MODEL_NORMAL_MATRIX*NORMAL);
	float pulse = 0.58*sin(TIME*1.49 + dot(place.xz,vec2(.8,.3))) + 0.27*sin(TIME*2.31+place.y*3.16);
	float wind = UV2.y*UV2.y;
	if (wind>0.0 && !spare && abs(UV2.x-8.)>.5) {
		VERTEX.xz += vec2(0.059,0.035)*pulse*wind;
		VERTEX.y += 0.017*wind*sin(TIME*1.91+place.x*.86);
	}
}
void fragment() {
	int kind = int(UV2.x + .5);
	vec3 paint = COLOR.rgb;
	vec3 c = paint;
	float rough = .82;
	float spec = .26;
	float metal=0.0;
	float emit=0.0;
	float ridge=0.;
	float near_fade=1.-smoothstep(24.,97.,length(VERTEX));
	vec2 planar=place.xz+vec2(.401,-.71)*place.y;
	float cloud=fleck(planar*.416);
	float grain=spare ? cloud : fleck(planar*6.21);
	float stripe=.5+.5*sin(8.*place.y+2.8*fleck(planar*.27));
	if(kind==0 || kind==14 || kind==11) {
		float sliver=abs(sin(.52*place.x+.91*place.z+3.2*place.y+fleck(planar*.65)*3.4));
		float vein=1.-smoothstep(.008,.046,sliver);
		c*=.84+.18*cloud+.084*grain+.09*stripe;
		c+=vec3(.07,.058,.043)*vein*near_fade;
		float bloom = smoothstep(.51,.74,cloud+.12*grain)*smoothstep(.19,.97,axis.y);
		c=mix(c,c*vec3(.78,1.10,.73),bloom*.58);
		if(kind==11 || (kind==14 && axis.y>.98)) {
			vec2 u=UV*vec2(.66,1.18);
			u.x+=floor(u.y)*.5;
			u+=.021*vec2(cloud,grain);
			float tile=hash27(floor(u));
			vec2 edge=min(fract(u),1.-fract(u));
			float d=min(edge.x,edge.y);
			float seam=thread(d)*near_fade;
			c*=.932+.136*tile-.34*seam;
			c+=thread(d-.024)*.043*near_fade;
			float trickle=smoothstep(.66,.84,.63*cloud+.28*grain+.18*fleck(planar*.21+TIME*.024));
			c*=1.-.18*trickle;
			rough=.74-.39*trickle;spec=.3+.2*trickle;
			ridge=seam*.14;
		}
	} else if (kind==1 || kind==2 || kind==13) {
		float s=kind==1 ? 1.15 : 5.23;
		vec2 p=UV*vec2(5.16,.62)*s;
		float ripple=fleck(p*.48)+.144*sin(p.y*3.62);
		float line=sin(p.x*3.13+ripple*7.);
		float cut=smoothstep(.37,.88,abs(line))*.39+fleck(p+vec2(ripple,.1))*.51;
		c*=.79+.35*cut+.11*grain;
		if(kind==1) {
			c=mix(c,c*vec3(.72,.98,.69),.69*smoothstep(.5,.81,cloud+.12*axis.y));
			rough=.68-.21*smoothstep(.37,.62,cut);
			c+=vec3(.064,.041,.022)*smoothstep(.88,.95,line);
			ridge=.045*line;
		} else {
			rough=.56+.16*grain;
			c+=vec3(.024,.013,.004)*line*near_fade;
		}
	} else if(kind==3) {
		c*=.9+.16*grain;
		metal=.53;rough=.36+.15*grain;spec=.49;
		c=mix(c,c*vec3(.47,1.07,1.16),.34*smoothstep(.76,.94,cloud));
	} else if(kind==4 || kind==15) {
		c*=.93+.12*grain;rough=.27+.075*cloud;spec=.62;
	} else if(kind==5 || kind==12) {
		float r=abs(UV.x-.5)*2.;
		float side=abs(fract(UV.y*5.5-r*.73)-.5);
		float light=thread(r*.77)+.54*thread(side);
		c*=.965+.044*grain;
		c+=vec3(.123,.143,.06)*light*near_fade*(kind==5 ? 1. : .4);
		emit=kind==5 ? .058 : .144;
		rough=.49+.139*cloud;
		spec=.31;
	} else if(kind==6) {
		emit=.86+night*.67+.047*sin(TIME*3.1+place.z);
		c*=1.03+.13*(1.-abs(UV.y-.33));
		rough=.48;
	} else if(kind==8) {
		vec2 flow=vec2(UV.x*1.7,UV.y*.56);
		float sign_flow=clamp(UV2.y,-1.,1.);
		float t=TIME*.91;
		float advect=cos(flow.y)*cos(t)+sign_flow*sin(flow.y)*sin(t);
		float ripple=cos(flow.y*5.24)*cos(3.2*t)+sign_flow*sin(flow.y*5.24)*sin(3.2*t);
		float rip=sin(22.*(flow.x+.19*fleck(flow)+.23*advect)+.8*ripple);
		ridge=.092*rip;
		c+=vec3(.082,.19,.174)*smoothstep(.59,.92,rip)*fleck(flow*1.8);
		c+=vec3(.076,.108,.091)*smoothstep(.65,.98,ripple)*abs(sign_flow);
		emit=.13;rough=.16;spec=.77;
	} else if(kind==9) {
		c*=.68+.36*grain+.18*cloud;
		rough=.92-.4*gloss;
	} else if(kind==10) {
		c*=.95+.09*sin(UV.x*117.)*sin(UV.y*143.)*near_fade;
		rough=.76;
	}
	if(!spare && kind!=6) {
		vec2 sun=place.xz+vec2(.76,-.38)*place.y;
		float dap=fleck(sun*.26+vec2(TIME*.022,0.));
		float glint=smoothstep(.45,.69,dap)*smoothstep(.12,.93,axis.y);
		c*=mix(vec3(.91,.955,1.),vec3(1.17,1.08,.91),glint*(1.-night*.82));
	}
	if(!FRONT_FACING) NORMAL=-NORMAL;
	NORMAL=normalize(NORMAL+vec3(ridge*.67,ridge*.42,.0)*near_fade);
	c=clamp(c,vec3(.003),vec3(1.0));
	if(!OUTPUT_IS_SRGB)c=pow(c,vec3(2.2));
	ALBEDO=c;
	ROUGHNESS=rough;
	METALLIC=metal;
	SPECULAR=spec;
	EMISSION=c*emit;
}
