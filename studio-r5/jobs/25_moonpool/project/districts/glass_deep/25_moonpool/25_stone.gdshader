shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform float night : hint_range(0,1) = 0.0;
uniform float tide = -237.14;
uniform float wick = 0.0;
uniform bool simple = false;
varying vec3 p;
varying vec3 n;
varying float fabric;

float hsh(vec2 a) {
	vec3 f=fract(vec3(a.xyx)*vec3(0.1031,0.1030,0.0973));
	f+=dot(f,f.yzx+33.33);
	return fract((f.x+f.y)*f.z);
}
float noise2(vec2 a) {
	vec2 b=floor(a);
	vec2 f=fract(a);
	f=f*f*(3.-2.*f);
	return mix(mix(hsh(b),hsh(b+vec2(1.,0.)),f.x),mix(hsh(b+vec2(0.,1.)),hsh(b+vec2(1.,1.)),f.x),f.y);
}
void vertex() {
	float joint=UV2.y;
	float beat=TIME*4.3+MODEL_MATRIX[3].z*.85;
	if (joint>.5 && joint<1.5) {
		float weight=smoothstep(.0,.43,-VERTEX.x);
		VERTEX.z+=weight*.102*sin(beat*1.66+VERTEX.x*8.);
		NORMAL.x+=weight*.16*cos(beat*1.66+VERTEX.x*8.);
	} else if (joint>1.5 && joint<2.5) {
		VERTEX.y+=.168*abs(VERTEX.z)*sin(beat*.52-abs(VERTEX.z)*2.);
		VERTEX.z+=.04*smoothstep(.2,.95,-VERTEX.x)*cos(beat*.74);
	} else if (joint>2.5) {
		VERTEX.xz*=1.+.087*sin(beat*.62);
		VERTEX.y+=.024*cos(beat*.62+VERTEX.y*6.);
		VERTEX.x+=max(0.,-VERTEX.y)*.16*cos(VERTEX.y*6.+beat*.55);
	}
	vec3 w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	p=vec3(w.x-8192.,w.y,w.z);
	n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	fabric=UV2.x;
	if (abs(fabric-8.)<0.2) {
		VERTEX.x+=sin(TIME*1.6+p.z*.6+p.x)*.023*min(1.,UV.y);
	}
}
void fragment(){
	int k=int(fabric+.38);
	vec2 q=p.xz+vec2(.387,-.764)*p.y;
	vec3 col=COLOR.rgb;
	vec3 light=vec3(0.);
	float rough=.76;
	float metal=0.;
	float fres=pow(clamp(1.-abs(dot(normalize(NORMAL),VIEW)),0.,1.),3.);
	float wet=1.-smoothstep(tide-.14,tide+.82,p.y);
	float cloud=noise2(q*.46);
	float grain=simple?.5:noise2(q*8.8+cloud);
	float detail=simple?.5:noise2(q*36.);
	float t=TIME;
	if (k<=1 || k==9 || k==12) {
		float seam=p.y*2.25+dot(q,vec2(.108,.21))+.83*cloud+grain*.08;
		float ribbon=sin(seam*3.2);
		float salt=smoothstep(.91,.99,ribbon)*(.25+.75*cloud);
		float veins=smoothstep(.974,1.,sin(seam*14.+.74*grain));
		col*=.73+cloud*.26+grain*.19+.09*detail;
		if (k==0) {
			vec2 a=mat2(vec2(.926,.377),vec2(-.377,.926))*p.xz;
			a.y*=1.14;
			a.x*=.61;
			a.x+=floor(a.y)*.477;
			vec2 e=abs(fract(a+.011*grain)-.5);
			float mortar=smoothstep(.476,.499,max(e.x,e.y));
			col*=1.-.38*mortar+.105*hsh(floor(a));
			col+=vec3(.18,.20,.21)*veins*.34;
			rough=.59-.16*grain;
		} else if (k==1) {
			col+=vec3(.18,.17,.14)*(salt+.48*fres+.4*veins);
			light+=vec3(.32,.71,.78)*(.23+.3*grain+.22*fres)*(.65+night*.45);
			rough=.32;
		} else {
			col+=vec3(.10,.17,.165)*(salt+veins*.22);
			col*=.90+.12*ribbon;
			if (k==12) col=mix(col,vec3(.36,.60,.42),smoothstep(.39,.81,cloud*.67+grain*.33)*max(.0,n.y));
		}
		col=mix(col,col*vec3(.49,.69,.8)+vec3(.01,.02,.03),wet);
		rough=mix(rough,.22,wet);
		float lace=sin(q.x*.94+t*.73+sin(q.y*1.33-t*.44))+cos(q.y*.81-t*.57+sin(q.x*.91+t*.63));
		float glint=pow(max(0.,1.-abs(lace)),8.)*(.35+grain*.65);
		float shore=1.-smoothstep(4.,23.,abs(p.y-tide));
		light+=vec3(.1,.42,.48)*glint*(shore*.74+.09);
	} else if (k==2) {
		float wood=sin(22.*UV.x+.68*sin(9.*UV.y)+grain*.8+cloud*1.4);
		col*=.81+.14*wood+.27*detail;
		col=mix(col,col*vec3(.6,.65,.73),.65*wet);
		rough=.62;
	} else if (k==3 || k==13) {
		rough=k==13?.12:.23;
		col+=vec3(.18,.28,.32)*fres+vec3(.05,.045,.04)*grain;
		light+=.08*col;
		if(k==13) light+=vec3(.23,.09,.015)*(.84+.13*sin(t*3.+q.x));
	} else if (k==4) {
		rough=.24+.09*cloud;
		metal=.63;
		col*=.82+.27*grain;
		light+=col*(.12+fres*.29);
	} else if (k==5) {
		col*=.90+.06*sin(210.*UV.x)+.05*sin(156.*UV.y);
		rough=.93;
	} else if (k==6 || k==15) {
		float breath=.93+.037*sin(t*4.1+q.x)+.024*sin(t*7.7+q.y);
		light=col*(k==15?.70:1.16+wick*.18)*breath;
		col*=.6;
	} else if (k==7 || k==10) {
		rough=.22;
		float scales=sin(UV.x*54.+1.6*sin(UV.y*22.)+t*.52);
		col*=.90+.1*scales;
		light+=col*(k==7?.52:.24)+vec3(.28,.55,.6)*fres;
	} else if(k==8){
		col*=.87+grain*.21;
		light+=col*(.11+.27*fres);
	} else if(k==11 || k==14){
		light=col*(k==11?.84:.35);
	}
	if (!OUTPUT_IS_SRGB) {
		col=pow(max(col,vec3(0.)),vec3(2.2));
		light=pow(max(light,vec3(0.)),vec3(1.7));
	}
	ALBEDO=col;
	ROUGHNESS=rough;
	METALLIC=metal;
	EMISSION=light+col*mix(.155,.092,night);
}
