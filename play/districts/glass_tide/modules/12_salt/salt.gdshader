shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform float dusk : hint_range(0.0,1.0) = 0.0;
uniform float grain = 0.045;
uniform bool liquid = false;
uniform bool fabric = false;
uniform bool window = false;
uniform bool paving = false;
uniform bool simple = false;
uniform vec2 pan_size;
uniform float cut_corner;
uniform float polish = 0.85;
varying vec3 place;
varying vec3 tint;
varying float mark;

float hash21(vec2 p) {
	vec3 s = fract(p.xyx * vec3(0.1031,0.1030,0.0973));
	s += dot(s,s.yzx+33.33);
	return fract((s.x+s.y)*s.z);
}

float mottling(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(hash21(i),hash21(i+vec2(1,0)),f.x),
		mix(hash21(i+vec2(0,1)),hash21(i+1.0),f.x),f.y);
}

void vertex() {
	place = VERTEX;
	tint = COLOR.rgb;
	mark = COLOR.a;
	if (fabric) {
		float gust = sin(TIME*2.0+place.x*0.68+place.y*0.52);
		VERTEX.z += gust * 0.12 * smoothstep(0.0,6.0,length(place.xy));
	}
}

// 池岸以米计，斜边与直边同宽。沟渠的 UV.x 沿进水到出水递增，井用单位圆。
float margin(vec2 uv, float kind) {
	if (kind < 0.1) {
		return (1.0 - length(uv))*1.46;
	}
	if (kind < 0.35) {
		return (1.0 - abs(uv.y))*0.47;
	}
	vec2 d = pan_size - abs(uv);
	return min(min(d.x,d.y), (d.x+d.y-cut_corner)*0.707107);
}

void fragment() {
	vec2 p = place.xz + place.y*vec2(0.38,0.95);
	vec3 base = OUTPUT_IS_SRGB ? tint : pow(tint,vec3(2.2));
	if (liquid) {
		float pan = step(0.35,mark);
		float strength = clamp((mark-0.5)*2.0,0.0,1.0);
		float flow = step(0.1,mark)-pan;
		float edge = margin(UV,mark);
		float aa = clamp(fwidth(edge)*0.6,0.018,0.48);
		float apron = 1.0-smoothstep(0.13,1.1+1.5*pan,edge);
		vec2 q = mix(vec2(dot(p,vec2(0.64,0.77)),dot(p,vec2(0.77,-0.64))),UV,flow);
		float wave = sin(q.x*(1.4+flow*4.0)-TIME*(0.74+flow*2.45));
		float salt = 0.5;
		float drift = 0.0;
		if (!simple) {
			float fade = 1.0-smoothstep(0.08,0.5,length(fwidth(p)));
			wave += (mottling(q*vec2(1.2,3.8)-vec2(TIME*0.39,TIME*0.12))-0.5)*1.7*fade;
			drift = mottling(p*0.38)-0.5;
			salt += (mottling(p*4.6)-0.5)*fade+drift*0.7;
		}
		float line = (0.26+strength*0.34)*(0.68+salt*0.78);
		float frost = pan*(1.0-smoothstep(line-aa,line+aa+0.055,edge));
		// 活水缺口不结壳。卤池的受水点随第一列挑槽、后两列闸口而变。
		float sluice = (1.0-smoothstep(0.50,0.95,abs(UV.y)))*smoothstep(9.4,11.1,abs(UV.x));
		frost *= 1.0-sluice;
		float chute = step(0.255,mark)*flow;
		vec2 arc = (UV+vec2(mix(9.18,10.87,step(0.60,mark)),0.0))*vec2(1.0,1.24);
		float radius = length(arc);
		float wash = pan*(1.0-smoothstep(0.34,1.86,radius));
		float wake = sin(15.0*radius-4.6*TIME+salt*1.24);
		if (!simple) {
			wave += wash*wake*1.23;
		}
		float ripple = (0.023+0.012*flow-0.012*strength)*(1.0-0.65*apron);
		vec3 n = normalize(vec3(wave*ripple,1.0,(drift*1.5-wave*0.54)*ripple));
		n = normalize(n+chute*(mat3(INV_VIEW_MATRIX)*NORMAL-vec3(0.0,1.0,0.0)));
		vec3 eye = normalize(mat3(INV_VIEW_MATRIX)*VIEW);
		vec3 sky_ray = reflect(-eye,n);
		float fresnel = pow(1.0-clamp(eye.y,0.0,1.0),3.0);
		// 中段保留落日带，蓝时刻退去日轮，不让井和明渠也映出一颗太阳。
		float evening = smoothstep(0.12,0.52,dusk)*(1.0-smoothstep(0.58,0.93,dusk));
		vec3 horizon = mix(vec3(0.67,0.86,0.88),vec3(0.23,0.28,0.49),dusk);
		horizon = mix(horizon,vec3(1.0,0.48,0.25),evening);
		vec3 high_sky = mix(vec3(0.21,0.54,0.74),vec3(0.04,0.10,0.23),dusk);
		vec3 sky = mix(horizon,high_sky,smoothstep(0.02,0.73,sky_ray.y+0.06*drift));
		float sun = clamp(dot(sky_ray,normalize(vec3(0.69,0.45-0.31*dusk,-0.72))),0.0,1.0);
		float glint = (0.16*pow(sun,36.0)+0.48*pow(sun,380.0))*(0.32+evening);
		glint *= pan*(1.0-smoothstep(0.65,0.90,dusk))*(1.0-0.7*apron);
		float mirror = (0.19+0.34*fresnel+0.1*strength)*(0.55+0.45*pan)*(1.0-0.55*apron);
		vec3 bed = base*(0.72-0.24*apron+0.13*drift);
		NORMAL = normalize(mat3(VIEW_MATRIX)*n);
		ROUGHNESS = mix(0.11+0.045*abs(wave),0.74,frost);
		ALBEDO = mix(bed*(1.0-mirror*0.66),vec3(0.78,0.71,0.65)*(0.93+0.12*salt),frost);
		EMISSION = (sky*mirror+glint*vec3(1.0,0.61,0.28))*(1.0-frost);
		float froth = wash*(0.23+0.16*wake)+chute*(0.29+0.11*wave);
		ALBEDO = mix(ALBEDO,vec3(0.78,0.95,0.89),clamp(froth,0.0,0.65));
		if (mark>0.6 && dusk>0.27) {
			// 反射线穿过灯芯高度处的落点，和实际灯位做距离比较。
			vec2 spot = UV-vec2(-11.48,0.91);
			vec2 delta = spot+sky_ray.xz*(2.01/max(sky_ray.y,0.12));
			float streak = 1.0-smoothstep(0.09,0.86,dot(delta,delta));
			float pool = 1.0-smoothstep(0.32,6.0,dot(spot,spot));
			EMISSION += vec3(1.0,0.44,0.13)*smoothstep(0.27,0.72,dusk)
				*(0.065*pool+0.33*streak*(1.0-frost));
		}
	} else if (window) {
		float lit = smoothstep(0.28+0.30*mark,0.64+0.25*mark,dusk);
		float beacon = step(2.0,UV.x);
		lit = mix(lit,smoothstep(0.27,0.72,dusk),beacon);
		vec2 lamp = mix(UV-vec2(mark*0.64-0.32,-0.24),vec2((UV.x-4.0)*0.48,UV.y),beacon);
		float core = 1.0-smoothstep(0.02,1.68,dot(lamp,lamp));
		float paper = 1.0;
		if (!simple) {
			paper += 0.09*(mottling(p*5.6)-0.5);
		}
		ALBEDO = mix(vec3(0.16,0.34,0.37),base*0.55,lit)*paper;
		EMISSION = mix(vec3(0.92,0.28,0.065),vec3(1.0,0.64,0.23),core)
			*(0.035+lit*(0.42+core*0.58)*(1.0-0.35*mark))*paper;
		ROUGHNESS = 0.53;
		ALBEDO = mix(ALBEDO,base*paper*0.79,beacon*0.73);
		EMISSION *= 1.0+beacon*0.046*sin(TIME*2.8+place.x+place.z*0.6);
	} else {
		float flecks = mottling(p*0.76)-0.5;
		if (!simple) {
			flecks += 0.52*(mottling(p*4.2)-0.5);
		}
		ALBEDO = base*(1.0+grain*flecks);
		ROUGHNESS = polish;
		if (mark>0.91 && mark<0.97) {
			float level = 3.02-0.48*(step(-71.0,place.x)+step(-41.0,place.x));
			float wet = 1.0-smoothstep(0.03,0.175,place.y-level+flecks*0.095);
			ALBEDO *= mix(vec3(1.0),vec3(0.48,0.62,0.65),wet);
			ROUGHNESS = mix(polish,0.25,wet);
		}
		if (paving) {
			float wet = smoothstep(0.16,0.49,flecks);
			ROUGHNESS = mix(polish,0.13,wet);
			ALBEDO *= 1.0-0.14*wet;
		}
		// 仅工坊的局部表面带材质标签，远档保留大色块和反光差异。
		if (mark < 0.9) {
			if (mark < 0.19) {
				ROUGHNESS = 0.78;
				if (!simple) {
					vec2 warp = vec2(place.x+place.z,place.y+0.32*(place.z-place.x));
					float fade = 1.0-smoothstep(0.008,0.045,length(fwidth(warp)));
					vec2 thread = sin(warp*vec2(71.0,97.0));
					ALBEDO *= 1.0+fade*(0.17*thread.x*thread.y+0.08*thread.y);
				}
			} else if (mark < 0.38) {
				float glaze = clamp(0.58+0.54*flecks,0.0,1.0);
				ALBEDO *= mix(vec3(0.52,0.69,0.82),vec3(1.29,1.26,1.17),glaze);
				ROUGHNESS = mix(0.31,0.16,glaze);
			} else if (mark < 0.63) {
				ROUGHNESS = 0.49+0.13*flecks;
				if (!simple) {
					float fiber = dot(place,vec3(0.71,0.13,0.69));
					float fade = 1.0-smoothstep(0.008,0.044,fwidth(fiber));
					ALBEDO *= 1.0+0.16*fade*sin(fiber*93.0+5.0*flecks);
				}
			} else {
				ROUGHNESS = 0.34+0.18*flecks;
				METALLIC = 0.52;
			}
		}
	}
}
