shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform int mode = 0;
uniform float night = 0.0;
varying float life;

void vertex() {
	life = 0.0;
	if (mode == 2) {
		// UV.x 为水珠的独立起跳相位，UV.y 为抛射角。
		life = fract(TIME * (0.71 + 0.59 * COLOR.g) + UV.x);
		float range_m = 1.6 + 2.5 * COLOR.r;
		VERTEX.xz += vec2(cos(UV.y), sin(UV.y)) * range_m * life;
		VERTEX.y += 4.0 * life * (1.0 - life) * (0.48 + 1.75 * COLOR.b);
	} else if (mode == 0) {
		VERTEX.z += 0.14 * UV.y * sin(UV.x * 17.0 - UV.y * 12.0 + TIME * 3.0);
	} else {
		VERTEX.y += 0.045 * sin(UV.x * 5.0 + TIME * 3.2);
	}
}

void fragment() {
	float t = TIME;
	vec3 light = vec3(0.78, 1.0, 0.93);
	if (mode == 0) {
		float x = UV.x + 0.012 * sin(23.0 * UV.y - t * 4.0 + UV.x * 19.0);
		float flow = UV.y * 38.0 - t * 12.0;
		float streak = sin(x * 73.0 + sin(x * 37.0)) * 0.34 + sin(x * 143.0 - flow * 0.08) * 0.23;
		float pulse = smoothstep(0.49, 0.93, sin(flow + 3.5 * sin(x * 33.0)) * 0.5 + streak);
		float crest = 1.0 - smoothstep(0.0, 0.095, abs(UV.y - 0.20));
		float lace = smoothstep(0.0, 0.09, min(UV.x, 1.0 - UV.x) + streak * 0.08);
		ALBEDO = mix(vec3(0.035, 0.49, 0.57), light, clamp(0.34 + streak + 0.5 * pulse + crest * 0.42, 0.0, 1.0));
		ALPHA = lace * clamp(0.68 + streak * 0.42 + pulse * 0.3, 0.13, 0.96);
	} else if (mode == 1) {
		float arc = sin(UV.x * 5.6 + t + sin(UV.x * 3.7 - t * 1.3));
		float surf = sin(UV.y * 17.0 - t * 4.0 + arc * 2.0);
		ALBEDO = mix(vec3(0.19, 0.75, 0.72), light, 0.58 + surf * 0.39);
		ALPHA = smoothstep(-0.7, 0.64, surf + arc * 0.6 + 0.44) * (1.0 - smoothstep(0.34, 1.0, UV.y));
	} else {
		ALBEDO = light;
		ALPHA = 0.91 * (1.0 - smoothstep(0.56, 1.0, life));
	}
	ALBEDO *= mix(vec3(1.0), vec3(0.25, 0.59, 0.72), night);
}
