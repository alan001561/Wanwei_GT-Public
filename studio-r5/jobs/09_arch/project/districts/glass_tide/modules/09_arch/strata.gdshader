shader_type spatial;
render_mode cull_disabled;
varying vec3 rock;
varying float slope;
uniform float night = 0.0;

void vertex() {
	rock = VERTEX;
	slope = abs(NORMAL.y);
}

void fragment() {
	vec3 p = rock;
	float drift = sin(p.x * 0.28 + p.z * 0.13) + 0.45 * sin(p.z * 0.46 - p.y * 0.21);
	float bed = p.y + drift * 0.49 + p.x * 0.066 + p.z * 0.04;
	float flint = sin(bed * 3.6 + 0.13 * sin(17.0 * bed + drift));
	float lamina = smoothstep(0.68, 0.97, flint);
	float silt = 0.5 + 0.5 * sin(18.4 * bed + 1.5 * drift + sin(p.x * 1.67));
	float front = 1.0 - smoothstep(-16.0, -11.0, p.z);
	float veil = 1.0 - smoothstep(6.5, 12.2, abs(p.x - 35.0) + drift);
	float seep = 0.28 + 0.24 * sin(3.7*p.x + 0.51*drift + 0.07*p.y);
	float breaker = sin(p.x*0.92 + p.z*1.34 - TIME*1.83 + drift*0.49);
	float wet = 1.0 - smoothstep(0.48, 2.45, p.y + drift * 0.17 - 0.15*breaker);
	wet = max(wet, front * veil * (seep + 0.14) * (1.0-slope*0.8));
	float salt = 1.0 - smoothstep(0.04, 0.26, abs(p.y - 1.5 - drift * 0.18));
	float turf = smoothstep(39.3, 43.3, p.y + drift) * smoothstep(0.62, 0.95, slope);
	vec3 stone = COLOR.rgb * (0.88 + 0.1 * sin(bed * 1.33) - 0.14 * lamina + 0.07 * silt);
	// 大节理随岩层剪切，缝在软层中消失，远距抑制细纹闪烁。
	float joint = 0.76*p.x + 0.63*p.z - 0.28*p.y + drift*0.36 + 0.06*flint;
	float fissure = 1.0 - smoothstep(0.025,0.092,abs(sin(joint)));
	stone *= 1.0 - 0.31 * fissure * smoothstep(-0.3,0.68,drift) * (1.0-smoothstep(0.04,0.33,fwidth(joint)));
	stone = mix(stone, vec3(0.018, 0.078, 0.084), wet * 0.76);
	stone += vec3(0.23, 0.26, 0.21) * salt * (0.45 + 0.55 * silt);
	ALBEDO = mix(stone, vec3(0.20, 0.36, 0.14) * (1.0 + 0.23 * drift), turf);
	ROUGHNESS = mix(0.91, 0.34, wet);
	float reflected = smoothstep(0.71,0.99,breaker * 0.5 + 0.5*sin(bed*5.0 + TIME*1.43));
	float splash = (1.0-smoothstep(0.4,4.4,p.y))*smoothstep(-0.9,0.17,p.y);
	EMISSION = vec3(0.03,0.16,0.14) * splash * (0.14 + 0.58*reflected) * (1.0-night*0.76);
}
