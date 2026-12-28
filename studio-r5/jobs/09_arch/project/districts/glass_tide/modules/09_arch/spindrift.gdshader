shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform int mode = 0;
uniform float night = 0.0;
varying float life;

void vertex() {
	life = 0.0;
	if (mode == 2) {
		// UV.x 为水珠的独立起跳相位，UV.y 为抛射角。
		life = fract(TIME / (0.25 + 0.14 * COLOR.g) + UV.x);
		float range_m = 0.77 + 1.72 * COLOR.r;
		VERTEX.xz += vec2(cos(UV.y), sin(UV.y)) * range_m * life;
		VERTEX.y += 4.0 * life * (1.0 - life) * (0.48 + 1.18 * COLOR.b);
	} else if (mode == 0 || mode == 3) {
		VERTEX.z += 0.16 * UV.y * sin(COLOR.g * 21.0 + UV.x * 12.0 - UV.y * 14.0 + TIME * 3.0);
	} else {
		VERTEX.y += 0.045 * sin(UV.x * 5.0 + TIME * 3.2);
	}
}

void fragment() {
	float t = TIME;
	vec3 light = vec3(0.78, 1.0, 0.93);
	if (mode == 0) {
		float x = UV.x + 0.012 * sin(23.0 * UV.y - t * 4.0 + UV.x * 19.0);
		float flow = UV.y * 49.0 - t * (14.4 + 3.5 * COLOR.g) + COLOR.g * 29.0;
		float vein = x * (39.0 + COLOR.r * 84.0) + 8.5 * COLOR.g;
		float streak = sin(vein + sin(x * 33.0)) * 0.28 + sin(vein * 1.75 - flow * 0.13) * 0.19;
		float pulse = smoothstep(0.49, 0.93, sin(flow + 3.5 * sin(x * 33.0)) * 0.5 + streak);
		float crest = 1.0 - smoothstep(0.0, 0.095, abs(UV.y - 0.20));
		float lace = smoothstep(0.0, 0.09, min(UV.x, 1.0 - UV.x) + streak * 0.08);
		float crash = smoothstep(0.85, 1.0, UV.y + 0.04 * streak);
		float sheet = smoothstep(0.11, 0.32, UV.y);
		float wash = 0.23 + 0.13 * sheet + streak + 0.46 * pulse + crest * 0.41 + 0.4 * crash;
		ALBEDO = mix(vec3(0.026, 0.34, 0.40), light, clamp(wash, 0.0, 1.0));
		ALPHA = lace * clamp(0.79 - 0.10 * sheet + 0.6 * streak + pulse * 0.28 + crash * 0.2, 0.18, 0.97);
	} else if (mode == 1) {
		float arc = sin(UV.x * 5.6 + t + sin(UV.x * 3.7 - t * 1.3));
		float surf = sin(UV.y * 17.0 - t * 4.0 + arc * 2.0);
		ALBEDO = mix(vec3(0.19, 0.75, 0.72), light, 0.58 + surf * 0.39);
		ALPHA = smoothstep(-0.7, 0.64, surf + arc * 0.6 + 0.44) * (1.0 - smoothstep(0.34, 1.0, UV.y));
		if (COLOR.r < 0.5) {
			float thinning = smoothstep(0.0, 2.0, min(UV.x - 24.0, 46.5 - UV.x));
			float plume = (1.0 - smoothstep(0.12, 0.6, UV.y)) * (0.9 + arc * 0.07);
			ALPHA = max(ALPHA, plume) * thinning;
			ALBEDO = mix(ALBEDO, light, plume);
		}
	} else if (mode == 3) {
		float pulse = sin(34.0 * UV.y - t * 14.2 + COLOR.r * 23.7);
		float fibre = smoothstep(-0.59, 0.55, pulse + 0.38 * sin(58.0 * UV.y - t * 21.0));
		ALBEDO = mix(vec3(0.46,0.89,0.88), light, fibre);
		ALPHA = fibre * (1.0 - abs(2.0 * UV.x - 1.0)) * smoothstep(0.2,0.37,UV.y) * 0.83;
	} else {
		ALBEDO = light;
		ALPHA = smoothstep(0.0, 0.14, life) * 0.91 * (1.0 - smoothstep(0.56, 1.0, life));
	}
	ALBEDO *= mix(vec3(1.0), vec3(0.25, 0.59, 0.72), night);
}
