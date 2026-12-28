shader_type spatial;
render_mode cull_disabled, fog_disabled;

// 单独按航程着雾。即使总装相机远裁面很短，也不让透视压缩改变雾量。
uniform vec4 haze : source_color;
uniform vec4 horizon : source_color;
uniform float retire;
uniform vec4 lantern : source_color;
uniform float lamp_power;
uniform float veil;
uniform float rain_film;
uniform float cloud_shadow;
uniform vec2 drift;
uniform vec2 island;
uniform vec2 east;
uniform float visibility = 1.0;
varying float shade;
varying float altitude;

// 在像素足迹上积分窗洞宽度。远窗收为一线暖光，不用独立的发光面。
float opening(float x, float half_pixel, float left, float right) {
	float w = clamp(half_pixel, 0.002, 0.5);
	return max(0.0, min(x + w, right) - max(x - w, left)) / (w * 2.0);
}

void vertex() {
	vec2 land = island + east * VERTEX.x + vec2(-east.y, east.x) * VERTEX.z;
	vec2 p = (land - drift) * 0.005;
	float bank = sin(p.x + p.y * 0.52) + 0.45 * sin(p.y * 2.4 - p.x);
	shade = 1.0 - cloud_shadow * smoothstep(-1.2, 1.1, bank);
	altitude = smoothstep(0.0, 360.0, VERTEX.y);
}

void fragment() {
	vec2 half_pixel = 0.5 * fwidth(UV);
	// 只在距离交接带做有序退隐，始终写深度，不叠加两档轮廓。
	float keep = visibility * (1.0 - smoothstep(0.88, 1.0, retire));
	if (keep < 1.0 && fract(dot(floor(FRAGCOORD.xy), vec2(0.7548777, 0.5698403))) > keep) {
		discard;
	}
	// 远岛先融入天际色，最后才退出深度。山脚雾浓，峰顶和塔尖仍然分明。
	float mist = mix(veil * (1.0 - 0.22 * altitude) + 0.11 * (1.0 - altitude), 1.0, retire);
	vec3 air = mix(haze.rgb, horizon.rgb, 0.13 + 0.78 * retire);
	vec3 rock = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) {
		rock = pow(rock, vec3(2.2));
	}
	ALBEDO = rock * shade * (1.0 - mist) * (1.0 - 0.14 * rain_film);
	float gloss = UV.y;
	float lamp = UV.x;
	if (UV.x < 0.0) {
		gloss = 0.0;
		lamp = 0.89 * opening(-1.0 - UV.x, half_pixel.x, 0.69, 0.94)
			* opening(UV.y, half_pixel.y, 0.12, 0.88);
	}
	ROUGHNESS = mix(0.87 - rain_film * 0.24, 0.21, gloss);
	SPECULAR = 0.24 + 0.44 * gloss;
	float rim = pow(clamp(1.0 - abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	EMISSION = air * mist + lantern.rgb * lamp_power * lamp * (1.0 - mist * 0.74) * (1.0 - retire)
		+ rock * gloss * rim * (1.0 - mist) * 0.22;
}
