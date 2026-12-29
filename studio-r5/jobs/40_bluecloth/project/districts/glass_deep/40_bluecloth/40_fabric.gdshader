shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D channels : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 dye : source_color = vec4(1.0);
uniform vec4 overdye : source_color = vec4(1.0);
uniform vec4 flame : source_color = vec4(1.0);
uniform float nap = 0.68;
uniform float metal = 0.0;
uniform float absorption = 0.0;
uniform float damp = 0.0;
uniform float silk_damp = 0.0;
uniform float rain = 0.0;
uniform float evening = 0.82;
uniform float emission_strength = 0.0;
uniform float reveal = 1.0;
uniform float breeze = 0.55;
uniform float phase = 0.0;
uniform float span = 1.0;
uniform float shine = 1.0;
uniform int motion = 0;
uniform bool paving = false;
uniform bool lit_silk = false;
uniform bool economy = false;
varying vec3 world_m;
varying float hem;

void vertex() {
	vec3 p = VERTEX;
	float wind = sin(TIME*1.43+phase+p.x*1.78) + 0.48*sin(TIME*2.71+phase-p.y*2.21);
	float w = clamp(UV2.x,0.0,1.0);
	float water = clamp(UV2.y,0.0,1.0);
	hem = water;
	// 横撑的顶点色 A 标为零。只用于机械固定，所有表面保持不透明。
	if ((motion == 1 || motion == 4) && COLOR.a > 0.5) {
		if (motion == 1) {
			p.y *= mix(0.11,1.0,reveal);
		} else {
			float side = sign(p.x);
			p.x = mix(p.x*0.11+side*span*0.434,p.x,reveal);
		}
		p.z += wind*w*w*breeze*(0.09-0.056*damp)*(0.45+0.55*reveal);
		p.y -= water*water*damp*0.118*reveal*(0.83+0.17*cos(2.0*p.x));
	} else if (motion == 2 && COLOR.a > 0.5) {
		p.z *= mix(0.10,1.0,reveal);
		p.y *= mix(0.36,1.0,reveal);
		p.y -= damp*water*water*0.154*reveal;
		p.y += wind*breeze*0.019*w*(1.0-damp*0.8);
	} else if (motion == 3) {
		float r = length(p.xz);
		float tip_weight = smoothstep(0.007,0.025,w);
		p.xz *= mix(1.0,mix(0.073,1.0,reveal),tip_weight);
		p.y -= (1.0-reveal)*r*0.565*tip_weight + water*water*silk_damp*0.021;
		p.y += wind*breeze*w*0.006;
	} else if (motion == 6) {
		p.x += wind*breeze*0.036*max(p.y,0.0);
		p.z += sin(TIME*1.87+p.x*4.0)*breeze*0.07*max(p.y,0.0);
	}
	VERTEX = p;
	world_m = (MODEL_MATRIX*vec4(p,1.0)).xyz;
}

void fragment() {
	vec2 st = UV;
	if (motion==5) {
		st += vec2(TIME*0.046, TIME*0.023);
		st.y += 0.041*sin(st.x*5.0+TIME*1.75);
	} else if (motion==7) {
		st.y -= TIME*0.69;
	}
	vec4 tex = texture(channels,st);
	float stain = tex.a;
	vec3 color = mix(dye.rgb,overdye.rgb,stain)*tex.r*COLOR.rgb;
	float pooling = 1.0;
	if (paving) {
		float undulation = sin(world_m.x*1.16+world_m.z*0.76)*0.23 + sin(world_m.z*1.88-0.59*world_m.x)*0.29;
		pooling = clamp(0.66+undulation+stain*0.42+0.19*(1.0-tex.r),0.22,1.0);
	}
	float water_load = motion==3 ? silk_damp : damp;
	float wet = clamp(absorption*water_load*(pooling+hem*hem*0.16),0.0,1.0);
	ALBEDO = color * mix(1.0,0.71,wet);
	ROUGHNESS = mix(nap,max(0.23,nap*0.42),wet);
	METALLIC = metal;
	SPECULAR = mix(0.29,0.47,wet);
	vec3 face = normalize(NORMAL)*(FRONT_FACING?1.0:-1.0);
	// 局部切线从实际铺装与经纬求取，适用于倾斜坡面、翻面绢和实例缩放。
	if (!economy) {
		vec3 dp1=dFdx(VERTEX);
		vec3 dp2=dFdy(VERTEX);
		vec2 dt1=dFdx(st);
		vec2 dt2=dFdy(st);
		vec3 a=cross(dp2,face);
		vec3 b=cross(face,dp1);
		vec3 t=a*dt1.x+b*dt2.x;
		vec3 s=a*dt1.y+b*dt2.y;
		float inv=inversesqrt(max(0.00000000001,max(dot(t,t),dot(s,s))));
		float micro = motion==5 ? 1.10 : 0.64;
		vec2 slope = clamp((tex.gb*2.0-1.0)*micro,vec2(-0.68),vec2(0.68));
		if (paving && rain>0.04) {
			vec2 grid=world_m.xz*2.1;
			vec2 cell=floor(grid);
			float jitter=fract(sin(dot(cell,vec2(12.91,41.59)))*581.9);
			vec2 rel=fract(grid)-vec2(0.25+jitter*0.5,0.58-jitter*0.29);
			float age=fract(TIME*1.44+jitter*9.0);
			float edge=1.0-smoothstep(0.005,0.052,abs(length(rel)-age*0.284));
			slope += rel*edge*rain*(1.0-age)*1.7*pooling;
		}
		face=normalize(face+(slope.x*t+slope.y*s)*inv);
	}
	NORMAL=face;
	float flux=emission_strength*shine*mix(0.33,1.0,evening);
	if (lit_silk) {
		float rim = 1.0-abs(dot(face,VIEW));
		flux *= (0.82+0.137*tex.r-0.20*rim)*(0.982+0.018*sin(phase+TIME*3.5));
		ALBEDO *= mix(0.40,0.83,shine);
	}
	EMISSION=flame.rgb*flux;
}
