shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform vec4 pigment : source_color = vec4(0.13,0.34,0.5,1.0);
uniform vec4 floss : source_color = vec4(0.95,0.84,0.58,1.0);
uniform int motif = 0;
uniform vec2 repeats = vec2(4.0,5.0);
uniform float breeze = 0.38;
uniform float wet = 0.0;
uniform float epoch = 0.0;
uniform float parting = 0.0;
uniform float weight = 1.0;
uniform bool split_drape = false;
uniform bool draft = false;
uniform float evening = 0.0;
varying float gloss;

float hem(float sd,float w,float feather) {
	return 1.0-smoothstep(w,w+feather,abs(sd));
}

float seed(vec2 p, vec2 r) {
	return length(p/r);
}

float stalk(vec2 p,vec2 a,vec2 b,float width) {
	vec2 d=b-a;
	return hem(length(p-a-d*clamp(dot(p-a,d)/dot(d,d),0.0,1.0)),width,0.016);
}

float brocade(vec2 a) {
	vec2 s=vec2(a.x+mod(floor(a.y),2.0)*0.5,a.y);
	vec2 p=fract(s)-0.5;
	float r=length(p);
	float k=0.0;
	if(motif==0) {
		vec2 b=vec2(p.x,p.y*1.25);
		float h=length(b)+0.015*sin(20.0*p.x+3.0*p.y);
		k=max(hem(h-0.38,0.014,0.012),hem(h-0.25,0.021,0.01));
		k=max(k,1.0-smoothstep(0.078,0.105,h));
		k*=smoothstep(-0.35,-0.19,p.y-0.08*cos(9.0*p.x));
	} else if(motif==1) {
		float d=abs(p.x)+abs(p.y);
		k=max(hem(d-0.41,0.033,0.014),hem(d-0.29,0.012,0.01));
		k=max(k,1.0-smoothstep(0.11,0.14,d));
		k=max(k,hem(abs(p.x)-0.47,0.018,0.014)*(1.0-smoothstep(0.0,0.1,abs(p.y))));
	} else if(motif==2) {
		k=stalk(p,vec2(-0.065,0.41),vec2(0.03,-0.34),0.017);
		vec2 b=vec2(abs(p.x+0.122*p.y)-0.11,p.y);
		b.y+=b.x*0.68;
		float grain=seed(vec2(b.x,mod(b.y+0.09,0.18)-0.09),vec2(0.093,0.06));
		k=max(k, (1.0-smoothstep(0.78,1.06,grain))*(1.0-smoothstep(0.23,0.35,abs(b.y+0.04))));
		k=max(k,stalk(p,vec2(-0.043,0.32),vec2(0.23,0.11),0.011));
	} else if(motif==3) {
		vec2 b=vec2(abs(p.x),p.y);
		float wing=abs(b.y+0.17*sin(6.2*b.x)+0.03);
		k=(1.0-smoothstep(0.005,0.105,wing+b.x*0.13))*(1.0-smoothstep(0.29,0.43,b.x));
		k=max(k,stalk(b,vec2(0,-0.11),vec2(0.016,0.13),0.04));
		k=max(k,stalk(b,vec2(0.0,0.065),vec2(0.132,0.265),0.019));
		k=max(k,hem(r-0.365,0.012,0.014)*smoothstep(0.16,0.3,p.y));
	} else if(motif==4) {
		float a0=atan(p.y,p.x+0.00001);
		float l=0.284+0.091*cos(6.0*a0);
		k=max(hem(r-l,0.022,0.011),hem(r-0.55*l,0.011,0.012));
		k=max(k,1.0-smoothstep(0.053,0.075,r));
		k=max(k,hem(r-0.423,0.008,0.012));
	} else {
		vec2 b=vec2(abs(p.x),p.y);
		float d=length(b-vec2(0.192,-0.034));
		k=max(hem(d-0.176,0.022,0.011),hem(d-0.079,0.016,0.012));
		k=max(k,hem(length(p-vec2(0.0,-0.183))-0.162,0.021,0.012)*smoothstep(0.09,0.21,-p.y));
		k=max(k,hem(b.y-0.142-0.056*cos(b.x*10.0),0.018,0.014));
	}
	return k;
}

void vertex() {
	float fall=clamp(UV.y,0.0,1.0);
	float corner=COLOR.r*2.0-1.0;
	float phase=UV.x*repeats.x*4.0-epoch*2.23+fall*3.85;
	float force=breeze*weight*(1.0-0.76*wet)*fall*fall;
	VERTEX.z+=force*(0.29+0.095*sin(phase)+0.06*sin(epoch*3.1-UV.x*8.3));
	VERTEX.x+=force*0.13;
	VERTEX.y+=weight*fall*(-0.072*wet + abs(force)*0.106*(1.0+sin(phase)*0.28));
	if(split_drape) {
		VERTEX.x+=corner*parting*fall*(0.76+0.84*(1.0-abs(UV.x-0.5)*2.0));
		VERTEX.z+=corner*parting*fall*0.19;
		VERTEX.y+=parting*fall*0.13;
	}
	gloss = 0.5+0.5*cos(4.3*UV.x*repeats.x+0.5*sin(phase));
}

void fragment() {
	// 双向软帘的最后近裁。摄影机恰在面中也不把布画到全屏。
	float eye=length(VERTEX);
	if(eye < 0.47) { discard; }
	vec2 tc=UV*repeats;
	float ink=brocade(tc);
	vec2 border=min(UV,1.0-UV)*repeats;
	float b=min(border.x,border.y);
	float braid=max(hem(b-0.116,0.026,0.012),hem(b-0.19,0.011,0.014));
	braid=max(braid,hem(b-0.031,0.023,0.015));
	ink=mix(braid,ink*0.88,smoothstep(0.214,0.27,b));
	float yarn=1.0;
	if(!draft && eye<6.0) {
		vec2 f=tc*TAU*43.0;
		yarn+=0.044*(sin(f.y)+cos(1.4*f.x))*(1.0-smoothstep(1.5,5.0,eye));
	}
	vec3 base=mix(pigment.rgb,floss.rgb,ink)*(0.92+0.12*gloss)*yarn;
	if(UV.y>1.0) { base=mix(floss.rgb,base,0.43); }
	base*=1.0-0.18*wet;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	ALBEDO = base;
	ROUGHNESS = 0.57-0.18*wet-0.09*ink;
	SPECULAR = 0.37;
	RIM = 0.31;
	RIM_TINT = 0.69;
	EMISSION=base*(0.11+evening*0.055);
}
