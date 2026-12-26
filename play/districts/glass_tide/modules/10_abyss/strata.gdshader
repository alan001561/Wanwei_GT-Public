shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform float tide = 0.0;
uniform float night : hint_range(0.0, 1.0) = 0.0;
uniform bool cheap = false;
uniform int finish = 0;
varying vec3 island;

void vertex() {
	island = VERTEX - vec3(9482.0, 0.0, 10182.0);
}

void fragment() {
	vec3 pigment = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) {
		pigment = pow(pigment, vec3(2.2));
	}
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float depth = island.y - tide;
	float run = dot(island.xz, vec2(0.67, 0.74));
	float wave = sin(2.5 * run + TIME * 1.3) * 0.034;
	float ripple = sin(6.0 * run - TIME * 1.7) * 0.018;
	float seam = depth - wave - ripple;
	float wet = 1.0 - smoothstep(0.0, 0.8, seam);
	if (finish == 0) {
		float fold = island.y + 0.08 * run + 0.22 * sin(0.54 * run);
		float line = fract(1.7 * fold + sin(0.74 * fold) * 0.45);
		float ridge = smoothstep(0.86, 0.94, line);
		float fleck = cheap ? 0.5 : 0.5 + 0.25 * sin(13.7 * run + 4.0 * fold) + 0.25 * cos(island.x * 19.5 - island.z * 8.2);
		float frost = (1.0 - smoothstep(0.02, 0.23, abs(island.y - 0.61 + fleck * 0.11))) * (0.4 + fleck * 0.48);
		float glint = 1.0 - smoothstep(0.01, 0.13, abs(seam));
		vec3 stone = pigment * (0.85 + ridge * 0.16 + 0.13 * fleck) * (1.0 - 0.27 * wet);
		stone = mix(stone, vec3(0.66, 0.9, 0.85), frost);
		vec2 p = island.xz * 1.8;
		float ray = cheap ? 0.0 : pow(max(0.0, 1.0 - abs(sin(p.x + TIME * 0.51 + sin(p.y)) + sin(p.y - TIME * 0.55))), 6.0);
		float caustic = ray * (1.0 - smoothstep(-1.0, 0.4, depth)) * smoothstep(-13.0, -1.0, depth);
		ALBEDO = stone;
		ROUGHNESS = mix(0.82, 0.19, wet);
		SPECULAR = 0.33 + 0.45 * wet;
		EMISSION = stone * (0.095 + 0.06 * night) + vec3(0.24, 0.83, 0.81) * (0.48 * glint + 0.25 * caustic + edge * wet * 0.14);
	} else if (finish == 1) {
		float tip = smoothstep(0.62, 0.94, COLOR.r);
		float thread = cheap ? 0.0 : smoothstep(0.965, 1.0, sin(14.0 * island.y + 3.0 * run));
		ALBEDO = pigment;
		ROUGHNESS = 0.16 + 0.13 * (1.0 - tip);
		METALLIC = 0.13;
		SPECULAR = 0.83;
		EMISSION = pigment * (0.13 + tip * (0.2 + 0.32 * night) + edge * 0.22 + thread * tip * 0.06);
	} else {
		ALBEDO = pigment;
		ROUGHNESS = 0.58;
		EMISSION = pigment * (finish == 2 ? (0.8 + 0.6 * night) : 0.09);
	}
}
