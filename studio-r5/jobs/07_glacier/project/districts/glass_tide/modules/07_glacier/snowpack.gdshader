shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// 同一层积公式用于岩碛、雪线、雪肩与屋檐；输入是原件的 sRGB 顶点染色。
uniform float night : hint_range(0.0, 1.0) = 0.0;
uniform bool reduced = false;
varying vec3 valley;
varying float slope;

void vertex() {
	valley = VERTEX + vec3(0.0, 0.0, 9728.0);
	slope = abs(NORMAL.y);
}

void fragment() {
	vec3 p = valley;
	float dist = length(VERTEX);
	float s = p.x - 0.38 * p.z;
	float ridge = sin(0.21*s + 0.8*sin(0.13*p.z)) + sin(0.36*p.y - 0.12*p.z);
	float band = p.y*1.74 + s*0.19 + 1.32*ridge;
	float bed = smoothstep(-0.78,0.66,sin(band));
	float snow = smoothstep(0.52,0.76,COLOR.r + 0.08*ridge + 0.06*slope);
	float dry = smoothstep(0.36,3.65,p.y + 0.43*ridge);
	float wind = 0.5 + 0.5*sin(0.84*s + 1.72*ridge + 0.27*p.z);
	float ripple = 0.0;
	if (!reduced && dist < 95.0) {
		// 短风梳在两次消隐之间退去；斜掠时不把笔触挤成摩尔纹。
		float phase = s*10.6 + 2.3*sin(p.z*2.21) + 6.8*ridge;
		float readable = (1.0-smoothstep(32.0,95.0,dist))*smoothstep(0.09,0.52,abs(dot(NORMAL,VIEW)));
		ripple = readable*(smoothstep(0.05,0.97,sin(phase))-0.36);
	}
	vec3 rock = COLOR.rgb * mix(vec3(0.49,0.72,0.80),vec3(0.99,1.02,1.0),dry);
	rock *= 0.78 + 0.20*bed + 0.05*wind;
	vec3 crust = mix(vec3(0.53,0.735,0.835),vec3(0.88,0.94,0.96),
		clamp(0.32 + 0.33*wind + 0.23*slope + 0.19*ripple,0.0,1.0));
	vec3 dye = mix(rock,crust*mix(vec3(1.0),COLOR.rgb,0.30),snow);
	ALBEDO = OUTPUT_IS_SRGB ? dye : pow(dye,vec3(2.2));
	ROUGHNESS = mix(mix(0.27,0.73,dry),0.84 + 0.12*wind - 0.04*ripple,snow);
	SPECULAR = mix(0.41,0.17,snow);
	// 只给向背光的冰蓝色裂层一小段环境回弹，不替总装重设主光。
	EMISSION = ALBEDO * vec3(0.066,0.11,0.15) * snow * (0.55+0.4*wind) * mix(1.0,0.24,night);
}
