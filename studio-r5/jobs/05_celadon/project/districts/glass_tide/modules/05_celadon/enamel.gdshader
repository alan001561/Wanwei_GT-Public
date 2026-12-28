shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform float night : hint_range(0.0,1.0);
uniform bool simple;
uniform bool strand;
uniform float tide_m : hint_range(-0.45,0.45);
varying vec3 local_p;
varying float finish;

// UV.x = kiln.gd 材质编号；UV.y = 根部固定权重。所有坐标按批次局部米制计算。
void vertex() {
	local_p = VERTEX;
	finish = floor(UV.x + 0.5);
	float phase = TIME * 1.45 + VERTEX.x * 0.43 + VERTEX.z * 0.32;
	if (finish == 4.0) {
		VERTEX.xz += vec2(0.11,0.05) * sin(phase) * UV.y;
	} else if (finish == 5.0) {
		VERTEX.y += tide_m + 0.034 * sin(phase * 1.45);
		VERTEX.z += 0.17 * sin(phase);
	} else if (finish == 6.0) {
		VERTEX.y += 0.52*sin(phase) + 0.38 * UV.y * sin(phase*3.1);
		VERTEX.x += 2.1*cos(TIME*0.62);
	} else if (finish == 7.0) {
		VERTEX.x += UV.y*0.5*sin(phase);
		VERTEX.y += 0.22*sin(phase);
	} else if (finish == 11.0) {
		VERTEX.xz += vec2(0.095,0.033)*sin(phase)*UV.y;
	}
}

// 两颗最近釉核间的窄缝；近看带暗心与积釉的亮边，远处退回釉色。
float fissure(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	vec2 best = vec2(4.0);
	for (int j=-1;j<=1;j++) {
		for (int i=-1;i<=1;i++) {
			vec2 k = vec2(float(i),float(j));
			vec3 h = fract((cell+k).xyx*vec3(0.107,0.117,0.137));
			h += dot(h,h.yzx+23.81);
			vec2 seed = fract((h.xx+h.yz)*h.zy);
			vec2 d = k+0.18+0.64*seed-f;
			float d2 = dot(d,d);
			best = vec2(min(best.x,d2),min(best.y,max(best.x,d2)));
		}
	}
	return sqrt(best.y)-sqrt(best.x);
}

void fragment() {
	vec3 p = local_p;
	vec3 tone = COLOR.rgb;
	float grain = sin(p.x*6.2+sin(p.z*4.0)+p.y*8.7)*sin(p.z*5.4-p.x*1.25);
	float gloss = 0.86;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	if (strand) {
		float stain = p.y - tide_m + 0.025*grain;
		float wet = 1.0-smoothstep(0.03,0.45,stain);
		tone *= mix(vec3(1.0),vec3(0.53,0.72,0.76),wet);
		tone += vec3(0.12,0.11,0.065)*(1.0-smoothstep(0.018,0.05,abs(stain-0.46)));
		gloss = mix(0.87,0.30,wet);
	} else if (finish == 1.0) {
		float rim = pow(clamp(1.0 - abs(dot(normalize(NORMAL),VIEW)),0.0,1.0),2.3);
		float wash = 0.5+0.5*sin(p.y*4.8+sin(p.z*1.7+p.x*1.2)+0.27*grain);
		float crack = 0.0;
		float rimlet = 0.0;
		if (!simple && length(VERTEX)<24.0) {
			vec2 cells = vec2(p.x+p.z*0.61,p.y-p.z*0.83)*4.3;
			cells += 0.09*sin(cells.yx*2.2+grain);
			float seam = fissure(cells);
			float fade = 1.0-smoothstep(5.0,23.0,length(VERTEX));
			crack = (1.0-smoothstep(0.006,0.035,seam))*fade;
			rimlet = (1.0-smoothstep(0.025,0.084,seam))*fade-crack;
		}
		tone = mix(tone*vec3(0.62,0.82,0.92),tone*1.09,wash);
		tone = mix(tone,vec3(0.77,0.99,0.90),rim*0.52+0.22*rimlet);
		tone = mix(tone,vec3(0.028,0.19,0.17),0.43*crack);
		gloss = 0.16 + wash*0.15 + 0.17*crack;
		SPECULAR = 0.67;
	} else if (finish == 2.0) {
		float fibre = sin((p.z+p.x*0.047)*66.0+sin(p.x*1.31+3.0*p.z)+grain);
		tone *= 0.91+0.079*fibre+0.067*grain;
		gloss = mix(0.24,0.72,smoothstep(0.0,2.5,p.y-tide_m));
		tone *= 0.68+0.32*smoothstep(0.14,0.41,p.y-tide_m+grain*0.045);
	} else if (finish == 10.0) {
		float inhale = 0.5+0.5*sin(TIME*1.8+p.x*0.001);
		EMISSION = tone*(0.50+night*(1.45+0.45*inhale));
		gloss = 0.30;
	} else if (finish == 9.0) {
		float weave = sin(184.0*p.x)*sin(166.0*p.y);
		tone *= 0.925+0.044*grain+0.055*weave*(1.0-smoothstep(2.0,6.0,length(VERTEX)));
		gloss = 0.93;
	} else if (finish == 3.0) {
		EMISSION = tone*(0.54+night*3.05)*(1.0+0.045*sin(TIME*3.5+p.y));
		gloss = 0.28;
	} else if (finish == 5.0) {
		tone *= 0.92 + 0.075*sin(p.x*1.52+p.z*2.1+TIME);
		EMISSION = tone*0.11;
		gloss = 0.46;
	} else {
		tone *= 0.98+grain*0.038;
	}
	ALBEDO = tone;
	ROUGHNESS = gloss;
}
