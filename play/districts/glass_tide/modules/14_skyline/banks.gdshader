shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_never, shadows_disabled;

// 两条开放云带和一条近海雾带；没有天顶、底面或背景填充。
uniform vec4 shade : source_color;
uniform vec4 lining : source_color;
uniform vec2 travel;
uniform float coverage;
uniform float opacity;
uniform float frequency;
uniform bool simple;
uniform bool mist;
uniform float shower;
varying vec2 bearing;

float hash21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float swell(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + 1.0), f.x), f.y);
}

void vertex() {
	bearing = VERTEX.xz;
}

void fragment() {
	vec2 dir = normalize(bearing);
	float h = UV.y;
	vec2 p = dir * (frequency / (0.47 + h)) + travel;
	float n = swell(p) * 0.64 + swell(p * 2.19 + 7.4) * 0.36;
	if (!simple) {
		n = n * 0.84 + 0.16 * swell(p * 5.31 + travel * 0.56);
	}
	float base = smoothstep(0.0, 0.16, h);
	float crest = 0.16 + n * 0.66 + coverage * 0.17;
	float shape = base * (1.0 - smoothstep(crest - 0.25, crest + 0.01, h));
	float billow = smoothstep(0.51 - coverage * 0.40, 0.73 - coverage * 0.31, n);
	float silver = smoothstep(crest - 0.27, crest, h) + 0.26 * dir.x;
	ALBEDO = mix(shade.rgb, lining.rgb, clamp(silver + n * 0.39, 0.0, 1.0));
	float density = shape * (mist ? 0.3 + 0.7 * n : billow);
	if (mist && shower > 0.0 && !simple) {
		// 雨脚在近海雾带内，建筑深度挡雨，近处不做贴脸屏幕雨。
		vec2 slant = dir * (98.0 + h * 4.0) + travel * 8.0;
		float rain = swell(slant + vec2(0.0, h * 2.5));
		density += shower * smoothstep(0.37, 0.9, rain) * base
			* (1.0 - smoothstep(0.3, 0.94, h)) * smoothstep(0.29, 0.73, n);
	}
	ALPHA = min(0.78, opacity * density);
}
