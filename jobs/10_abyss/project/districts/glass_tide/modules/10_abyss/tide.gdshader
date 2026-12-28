shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never, specular_schlick_ggx;

uniform float night = 0.0;
uniform float tide = 0.0;
uniform bool cheap = false;
varying vec2 channel;

void vertex() {
	vec2 island = VERTEX.xz - vec2(9482.0,10182.0);
	channel = vec2(island.x - island.y, island.x + island.y) * 0.70710678;
}

void fragment() {
	float x = channel.x;
	float z = channel.y;
	float a = sin(x * 0.83 + z * 1.75 + TIME * 1.16);
	float b = sin(2.8 * x - 0.7 * z - 1.7 * TIME + a);
	float c = a;
	if (!cheap) {
		float fine = 1.0 - smoothstep(0.13,0.62,fwidth(x) + fwidth(z));
		c = mix(a, sin(3.8 * x + 6.7 * z + 1.1 * TIME + 2.5 * b), fine);
	}
	vec3 slope = vec3(0.034 * b + 0.019 * a,0.0,0.028 * c - 0.014 * b);
	vec3 n = normalize(NORMAL + mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * slope);
	float rim = pow(1.0 - clamp(abs(dot(n, VIEW)), 0.0, 1.0), 3.0);
	float deep = 1.0 - smoothstep(3.0, 31.0, abs(x + 10.0));
	float cover = (1.0 - smoothstep(7.5, 16.5, abs(x + 1.4)))
		* (1.0 - smoothstep(16.0, 33.0, abs(z + 2.0)));
	float slot = min(abs(z + 9.6 + 0.27 * x), abs(z - 9.1 + 0.19 * x));
	float shaft = cover * (1.0 - smoothstep(0.15,4.4,slot + 0.42 * c));
	float foam = smoothstep(0.85, 1.0, a * 0.41 + b * 0.36 + c * 0.23) * (0.4 + 0.6 * shaft);
	float drift = x + 0.39 * c + 0.17 * a;
	float lamp = (1.0 - smoothstep(0.1,3.3,abs(drift + 5.9))) *
		(1.0 - smoothstep(0.5,9.7,abs(z + 1.4 - tide)));
	float gate = (1.0 - smoothstep(0.0,2.35,abs(abs(drift) - 3.35))) *
		(1.0 - smoothstep(0.25,7.2,abs(z + 30.0 - tide)));
	// 两只碗的暖影落在坡外水面，沿潮流碎开；低档只采已有的大波。
	float bowls = (1.0 - smoothstep(0.08,1.36,abs(drift + 6.42))) *
		(1.0 - smoothstep(0.18,3.8,abs(abs(z) - 22.44 + tide + 0.23 * b)));
	float reflection = (lamp + gate + 0.86 * bowls) * smoothstep(0.02,0.93,0.62 * c + 0.38 * b);
	vec3 sea = mix(vec3(0.055, 0.52, 0.53), vec3(0.023, 0.19, 0.33), deep);
	sea = mix(sea, vec3(0.018,0.23,0.32), cover * 0.64);
	NORMAL = n;
	ALBEDO = sea * (0.93 + 0.07 * b);
	ROUGHNESS = 0.22 + 0.15 * cover;
	SPECULAR = 0.66 - 0.45 * cover;
	EMISSION = sea * (0.22 + rim * 0.3) + vec3(0.56,0.96,0.9) * foam * 0.29
		+ vec3(0.09,0.81,0.92) * (cover * 0.145 + shaft * (0.29 + 0.13 * a + 0.09 * c) * (1.0 - night * 0.56))
		+ vec3(1.0,0.53,0.15) * reflection * (0.33 + night * 0.42);
	ALPHA = 0.48 + 0.17 * deep + 0.25 * rim + 0.07 * cover;
}
