shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never, specular_schlick_ggx;

uniform float night = 0.0;
uniform bool cheap = false;
varying vec2 channel;

void vertex() {
	channel = (VERTEX.xz - vec2(9482.0,10182.0)) * mat2(vec2(0.7071,-0.7071), vec2(0.7071,0.7071));
}

void fragment() {
	float x = channel.x;
	float z = channel.y;
	float a = sin(1.5 * x + 3.2 * z + 1.16 * TIME);
	float b = sin(2.8 * x - 0.7 * z - 1.7 * TIME + a);
	float c = cheap ? b : sin(9.3 * x + 1.7 * z + 1.1 * TIME + 2.5 * b);
	vec3 n = normalize(NORMAL + vec3(0.034 * b, 0.018 * (a + c), 0.024 * c));
	float rim = pow(1.0 - clamp(abs(dot(n, VIEW)), 0.0, 1.0), 3.0);
	float deep = 1.0 - smoothstep(3.0, 31.0, abs(x + 10.0));
	float foam = smoothstep(0.87, 1.0, a * 0.52 + b * 0.26 + c * 0.22);
	float reflection = pow(max(0.0, 1.0 - abs(x + 3.6 + 0.47 * c) * 0.22), 3.0)
		* (1.0 - smoothstep(0.0, 13.0, abs(z))) * smoothstep(0.18, 0.9, b);
	vec3 sea = mix(vec3(0.055, 0.52, 0.53), vec3(0.023, 0.19, 0.33), deep);
	NORMAL = n;
	ALBEDO = sea * (0.93 + 0.07 * b);
	ROUGHNESS = 0.21;
	SPECULAR = 0.76;
	EMISSION = sea * (0.22 + rim * 0.3) + vec3(0.56,0.96,0.9) * foam * 0.36
		+ vec3(1.0,0.55,0.16) * reflection * (0.25 + night * 0.37);
	ALPHA = 0.48 + 0.17 * deep + 0.25 * rim;
}
