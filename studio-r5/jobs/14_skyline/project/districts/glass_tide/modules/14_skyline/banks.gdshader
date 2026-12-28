shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_never, shadows_disabled;

// 高云、低云、海雾共用同一束视线。透过空隙仍能看到宿主的程序天空。
uniform int layer;
uniform vec2 slopes;
uniform float altitude;
uniform vec4 shade : source_color;
uniform vec4 lining : source_color;
uniform vec4 horizon : source_color;
uniform vec4 sea_air : source_color;
uniform vec3 light_dir;
uniform bool allow_disc;
uniform vec2 travel;
uniform float coverage;
uniform bool simple;
uniform float mist;
uniform float moon;
uniform float shower;
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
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

// 合成两层直通色，避免在薄云边缘重复乘透明度。
vec4 over(vec4 back, vec3 front, float weight) {
	float t = back.a * (1.0 - weight);
	return vec4((front * weight + back.rgb * t) / max(0.0001, weight + t), weight + t);
}

vec4 high_cloud(vec3 ray, vec2 dir, float h) {
	vec2 p = (dir / (0.32 + h) + travel) * vec2(3.45, 5.7);
	float wisp = swell(p + 1.8 * swell(p * 0.67));
	wisp = 0.61 * wisp + 0.25 * swell(p * 2.7) + 0.14 * swell(p * 6.2);
	float opacity = smoothstep(0.44, 0.81, wisp) * (0.14 + 0.18 * coverage);
	vec4 tint = vec4(mix(shade.rgb, lining.rgb, 0.76 - 0.54 * shower), opacity);
	if (moon > 0.0) {
		// 天球投影连续过北向，星点不随云漂移。星等衰减到晨光和云层中。
		vec2 cell = ray.xz / (1.0 + ray.y) * 114.0;
		vec2 id = floor(cell);
		float mag = hash21(id);
		vec2 at = vec2(hash21(id + 2.8), hash21(id - 5.7)) * 0.62 + 0.19;
		float dist = length(fract(cell) - at) / max(0.01, length(fwidth(cell)));
		float star = (1.0 - smoothstep(0.06, 0.82, dist)) * smoothstep(0.975, 1.0, mag);
		tint = over(tint, mix(lining.rgb, vec3(1.27, 1.13, 0.88), at.x),
			star * moon * smoothstep(0.065, 0.29, h) * (1.0 - opacity) * (1.0 - shower));
	}
	tint.a *= smoothstep(0.03, 0.21, h) * (1.0 - smoothstep(1.35, 2.1, h));
	return tint;
}

float billows(vec2 p) {
	float bulk = swell(p);
	vec2 curl = vec2(bulk, swell(p + 4.3)) - 0.5;
	p += 0.33 * curl;
	float n = 0.62 * bulk + 0.38 * swell(p * 2.34 + 3.7);
	if (!simple) {
		n = 0.71 * n + 0.16 * swell(p * 5.82 - 4.6) + 0.085 * swell(p * 13.1)
			+ 0.045 * swell(p * 27.7);
	}
	return n;
}

vec4 low_cloud(vec3 ray, vec2 dir, float h, float facing) {
	float sun = (1.0 - shower) * step(0.1, light_dir.y);
	float low = 1.0 - smoothstep(0.16, 0.6, light_dir.y);
	float angle = length(ray - light_dir);
	float glint = exp(-angle * 4.8) * sun;
	float peach = smoothstep(0.24, 0.52, horizon.r - horizon.b);
	float arc = exp(-abs(h - 0.27) * 3.1);
	vec4 sky = vec4(vec3(0.96, 0.29, 0.21), peach * arc * (0.34 + 0.26 * facing));
	vec3 warm = mix(lining.rgb, vec3(1.5, 1.16, 0.62), low * (1.0 - moon));
	sky = over(sky, warm, min(0.76, glint * 0.64 + 0.24 * sun * low * facing * exp(-h * 4.0)));
	// 光盘和散射与唯一主光同轴，云会遮住盘面。
	float radius = mix(0.013, 0.026, low);
	float disc = 1.0 - smoothstep(radius - 0.0015, radius + 0.0015, angle);
	if (allow_disc) {
		float silver = 1.0 - smoothstep(0.0, 0.03, angle);
		vec3 core = mix(vec3(1.87, 1.56, 1.07), vec3(0.86, 1.07, 1.22), moon);
		sky = over(sky, core * (0.90 + 0.10 * silver), disc * sun);
	}

	vec2 p = 4.8 * (dir / (0.41 + 0.86 * h) + travel) + vec2(shower, moon) * 1.7;
	float n = billows(p);
	float cut = 0.71 - 0.41 * coverage + smoothstep(0.23, 0.8, h) * (0.14 - 0.095 * shower);
	float cloud = smoothstep(cut - 0.094, cut + 0.099, n) * smoothstep(0.009, 0.085, h);
	vec2 toward = p - 0.23 * dir + light_dir.xz * 0.16;
	float occlusion = swell(toward) * 0.64 + swell(toward * 2.34 + 3.7) * 0.36;
	float light = clamp(0.33 + (n - occlusion) * 1.40 + h * 0.52 + facing * 0.13, 0.0, 1.0);
	float edge = 1.0 - smoothstep(cut - 0.015, cut + 0.086, n);
	light = mix(light, 1.0, edge * (0.18 + 0.45 * facing));
	// 满雨与夜色叠加时不让插值权重变负，保住云底的靛青层次。
	light *= (1.0 - 0.52 * shower) * (1.0 - 0.56 * moon);
	vec3 tint = mix(shade.rgb, lining.rgb * (1.19 + glint * 0.49), light);
	tint += warm * glint * (0.15 + 0.45 * edge);
	sky = over(sky, tint, cloud * (0.91 - glint * 0.49));
	sky.a *= smoothstep(0.0, 0.018, h) * (1.0 - smoothstep(0.57, 0.92, h));
	return sky;
}

vec4 tide_mist(vec2 dir, float h, float facing) {
	// 与本地 y=0 平面相交，海雾在远处向天际收敛。近水、船首和泊位留白。
	float distance_m = altitude / max(-h, 0.00001);
	float far_water = smoothstep(19.0, 155.0, distance_m);
	float at_sea = 1.0 - smoothstep(-0.005, 0.008, h);
	float rise = exp(-abs(h) * 26.0);
	float bank = swell(dir * 7.8 + travel + h * 12.0);
	float fade = 1.0 - exp(-distance_m * mix(0.0011, 0.00055, smoothstep(40.0, 300.0, altitude)));
	float far_edge = smoothstep(3200.0, 6500.0, distance_m);
	vec3 water = mix(sea_air.rgb, horizon.rgb, 0.84 * fade);
	float density = mix(far_water * (0.13 + 0.65 * fade + 0.13 * moon + 0.07 * mist), 1.0, far_edge);
	float veil = (0.08 + 0.22 * mist) * rise * (0.5 + bank);
	vec4 result = vec4(mix(horizon.rgb, water, at_sea), mix(veil, density, at_sea));
	if (h < 0.0 && distance_m > 19.0 && distance_m < 4100.0) {
		float scatter = smoothstep(19.0, 60.0, distance_m) * (1.0 - smoothstep(300.0, 4100.0, distance_m));
		float width = 0.002 + 0.009 * (1.0 - fade);
		float path = exp(-(1.0 - facing) / width) * (1.0 - shower) * step(0.1, light_dir.y);
		// 低档保留同轴宽光路，复用雾带低频噪声；不另建水面，不在船首绘高光。
		float glint = 0.09 + 0.19 * bank;
		if (!simple) {
			vec2 point = dir * distance_m + travel * 340.0;
			float patch = swell(point * 0.017) * 0.66 + swell(point * 0.048) * 0.34;
			float detail = 1.0 - smoothstep(22.0, 53.0, distance_m / sqrt(altitude));
			glint = patch * 0.25;
			if (detail > 0.0) {
				float ripple = swell(point * vec2(0.74, 0.84)) * 0.57 + swell(point.yx * 0.46 + patch) * 0.43;
				glint = mix(glint, smoothstep(0.48, 0.83, ripple), detail);
			}
			result = over(result, sea_air.rgb * (0.77 + patch * 0.43), scatter * (0.02 + 0.15 * patch));
		}
		float line = (1.0 - smoothstep(0.23, 0.68, light_dir.y)) * path;
		result = over(result, lining.rgb * 1.06, scatter * line * (0.11 + 0.48 * glint));
	}
	if (shower > 0.0 && !simple) {
		vec2 wind = dir + h * vec2(0.11, 0.03);
		float streaks = swell(wind * 86.0 + travel * 4.0);
		float rain = smoothstep(0.34, 0.78, bank) * smoothstep(-0.024, 0.058, h)
			* (1.0 - smoothstep(0.13, 0.43, h));
		result = over(result, lining.rgb, shower * rain * (0.08 + 0.26 * streaks));
	}
	result.a *= smoothstep(slopes.x, slopes.x * 0.58, h) * (1.0 - smoothstep(0.37, 0.5, h));
	return result;
}

void fragment() {
	vec2 dir = normalize(bearing);
	float h = mix(slopes.x, slopes.y, UV.y) / length(bearing);
	vec3 ray = normalize(vec3(dir.x, h, dir.y));
	float facing = max(0.0, dot(dir, light_dir.xz) / max(length(light_dir.xz), 0.001));
	vec4 result;
	if (layer == 2) {
		result = tide_mist(dir, h, facing);
		// 透过海面的深度仍是实体的深度。只让水汽落在水面和天空，
		// 避免将海平面的色带投到桥墩、石门或远岛。兼容两种裁剪空间。
		float depth = textureLod(scene_depth, SCREEN_UV, 0.0).r;
		if (depth > 0.000001) {
			vec4 hit = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, mix(CLIP_SPACE_FAR, 1.0, depth), 1.0);
			float height = altitude + ray.y * length(hit.xyz) / max(hit.w, 0.000001);
			result.a *= 1.0 - smoothstep(-0.25, 0.18, height);
		}
	} else if (layer == 1) {
		result = low_cloud(ray, dir, h, facing);
	} else {
		result = high_cloud(ray, dir, h);
	}
	ALBEDO = result.rgb;
	ALPHA = result.a;
}
