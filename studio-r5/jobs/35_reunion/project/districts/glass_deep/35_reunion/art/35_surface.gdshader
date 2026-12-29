shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// 图册随网格保存 sRGB 底色、材质号及织纹方向。统一调光，灯排独立。
uniform float lantern : hint_range(0,1) = 0.0;
uniform float evening : hint_range(0,1) = 0.0;
uniform bool modest = false;
uniform float supper : hint_range(0,1) = 0.0;
varying vec3 object_pos;
varying vec3 local_world;
varying vec3 object_normal;
varying float kind;
varying float accent;

float hash_s(vec2 p) {
	vec3 h = fract(vec3(p.xyx) * vec3(.1031,.11369,.13787));
	h += dot(h, h.yzx + 19.19);
	return fract((h.x + h.y) * h.z);
}
float noise_s(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0*f);
	return mix(mix(hash_s(i),hash_s(i+vec2(1,0)),f.x),mix(hash_s(i+vec2(0,1)),hash_s(i+1.0),f.x),f.y);
}
float grain_s(vec2 uv) {
	float f = noise_s(uv);
	return modest ? f : f*.59+noise_s(uv*2.15+7.18)*.29+noise_s(uv*4.67)*.12;
}
vec3 palette(vec3 c) {
	return OUTPUT_IS_SRGB ? c : pow(max(c, vec3(.001)),vec3(2.2));
}
void vertex() {
	object_pos = VERTEX;
	object_normal = NORMAL;
	kind = UV2.x;
	accent = UV2.y;
	local_world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz-vec3(8192.,-228.,8192.);
	if ((abs(kind-4.) < .3 || abs(kind-12.) < .3 || abs(kind-13.) < .3) && !modest) {
		float sway = sin(TIME*1.131 + dot(local_world.xz,vec2(.39,.22)) + local_world.y*.5);
		VERTEX.xz += vec2(.012,.007)*sway*clamp(object_pos.y+.26,0.,1.0);
	}
	if (abs(kind-9.)<.3) {
		VERTEX.y += .009*sin(local_world.z*3.15+TIME*1.7)+.004*sin(local_world.x*6.1-TIME);
	}
}
void fragment() {
	vec3 c = COLOR.rgb;
	vec3 glow = vec3(0.);
	vec3 n = normalize(NORMAL);
	if (!FRONT_FACING) { n = -n; }
	float rough = .83;
	float metal = .0;
	float gloss = .31;
	int k = int(floor(kind+.5));
	float dist = length(VERTEX);
	float detail = 1. - smoothstep(14.,modest ? 31. : 71.,dist);
	float grazing = pow(1.0-clamp(dot(n,VIEW),0.,1.),3.0);
	vec2 xz = local_world.xz;
	if (k == 0 || k == 15 || k == 17) {
		// 片岩层理、砂粒、拱上析盐与近水的暗湿边缘。
		vec2 pos = xz + local_world.y*vec2(.52,1.33);
		float band = grain_s(pos*.314+vec2(1.26*local_world.y,.168*local_world.x));
		float vein = abs(sin(dot(pos,vec2(.39,.75))+band*5.1));
		float dust = .89+.21*band+.053*smoothstep(.91,.986,vein);
		if (detail>.02 && !modest) {
			dust += (noise_s(pos*29.)-.5)*.102*detail;
		}
		if (k==0 && object_normal.y>.77 && local_world.y>-.05 && length(xz-vec2(0,-20))<47.) {
			vec2 st = vec2(xz.x*.68,xz.y*1.06);
			st.x += mod(floor(st.y),2.)*.5;
			vec2 edge = min(fract(st),1.-fract(st));
			float gap = min(edge.x,edge.y);
			dust *= 1.0 - .36*(1.-smoothstep(.003,.016,gap))*detail;
			dust *= .935+.13*hash_s(floor(st));
			float wet = smoothstep(.59,.755,band+.034*sin(TIME*.4+xz.x));
			rough -= .49*wet;
			c = mix(c,c*vec3(.68,.84,.91),wet*.69);
			vec2 on_road = xz+vec2(0,12.);
			float warm = exp(-.057*dot(on_road,on_road)) + .72*exp(-.093*dot(xz-vec2(6.69,-16.46),xz-vec2(6.69,-16.46)));
			glow += vec3(.072,.03,.009)*warm*(.21+.94*supper);
		}
		c *= dust;
		if (k==15) { c *= mix(vec3(.62,.8,.84),vec3(1.19,1.17,.94),band); }
		if(k==17) { c*= .94 + .096*sin(41.*UV.y+6.*band); }
	} else if (k==1 || k==5) {
		vec2 u = vec2(UV.y*2.,UV.x*.97);
		if(k==5) { u=vec2(UV.x*2.8,UV.y*.41); }
		float warp=grain_s(u*.81);
		float fine=sin((u.x*(k==5 ? 12.:44.) + warp*8.7)+sin(u.y*3.4)*.6);
		c *= .774+warp*.381+fine*.071*detail;
		if (k==5) {
			c=mix(c,vec3(.265,.341,.212),smoothstep(.57,.83,warp)*.41);
			c*=.82+.193*smoothstep(.0,2.79,object_pos.y);
		} else {
			rough=.512;
			c+=.042*grazing;
		}
	} else if (k==2 || k==14) {
		float speck=grain_s(UV*32.);
		c *= .928+.102*speck;
		c += vec3(.093,.132,.151)*grazing;
		rough = k==2 ? .231:.402;
		gloss = .58;
	} else if(k==3) {
		c *= .89+.177*noise_s(UV*38.);
		metal=.72;
		rough=.282;
		gloss=.655;
		glow+=c*vec3(.057,.041,.022);
	} else if(k==4 || k==13) {
		float rib=1.-smoothstep(.005,.064,abs(UV.x));
		c *= .79+.309*UV.y+.119*rib+.04*sin(28.*UV.y-6.*abs(UV.x));
		glow+=vec3(.053,.059,.016)*(grazing+.213);
		rough=.74;
	} else if(k==6 || k==16) {
		vec2 warp=UV*(k==6 ? 375.:200.);
		float thread=sin(warp.x)*cos(warp.y);
		c *= 1.+.046*thread*detail;
		c += vec3(.083,.063,.04)*grazing;
		rough=.724;
	} else if(k==7) {
		float f=lantern*(.953+.028*sin(TIME*3.2+local_world.x)+.019*sin(TIME*7.3));
		c=mix(vec3(.394,.209,.157),vec3(1.,.662,.241),f);
		float stripe=sin(32.*UV.x+accent)*sin(UV.y*22.);
		c*=.961+.036*stripe;
		glow=vec3(1.15,.469,.109)*f*(.95+.067*stripe);
	} else if(k==8 || k==12) {
		c *= .934+.097*noise_s(UV*49.);
		glow+=c*(k==12 ? .168:.073);
		rough=k==12 ? .54:.31;
	} else if(k==9) {
		vec2 u=xz*1.44;
		float ripple=sin(u.x*4.+TIME*1.34+4.*grain_s(u*.67+TIME*.21)) + .439*sin(u.y*8.-TIME);
		c=mix(c*.61,vec3(.303,.692,.666),smoothstep(.78,1.44,ripple));
		c+=vec3(.22,.203,.146)*grazing;
		glow+=vec3(.021,.104,.126)*(.47+.3*ripple);
		rough=.189;
		gloss=.511;
	} else if(k==10 || k==11) {
		glow=c*(.524+.051*sin(TIME*2.35+local_world.z)+.135*evening);
		rough=.36;
	}
	ALBEDO=palette(max(c,vec3(.003)));
	EMISSION=palette(glow);
	METALLIC=metal;
	SPECULAR=gloss;
	ROUGHNESS=rough;
	NORMAL=n;
}
