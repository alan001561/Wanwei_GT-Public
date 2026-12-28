shader_type spatial;
render_mode cull_disabled;
varying vec3 local_pos;
uniform float grain = 1.0;
uniform float glow = 0.0;
uniform float brass = 0.0;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	float knot = sin(UV.x * 2.1 + sin(UV.y * 2.8)) * sin(UV.y * 4.5);
	float ring = UV.y * 69.0 + knot * 3.4 + sin(1.3 * UV.x + UV.y * 9.2);
	float grain_line = 0.12 * sin(ring) + 0.08 * sin(ring * 2.4 + UV.x * 0.53);
	float patina = sin(dot(local_pos, vec3(3.1, 4.2, 1.7))) * sin(local_pos.y * 13.3);
	float wet = 1.0 - smoothstep(0.16, 1.66, local_pos.y);
	ALBEDO = COLOR.rgb * (1.0 + grain_line * grain + 0.09 * patina - 0.43 * wet);
	METALLIC = brass;
	ROUGHNESS = 0.82 - 0.33 * wet - 0.35 * brass;
	EMISSION = COLOR.rgb * glow * (0.96 + 0.04 * sin(TIME * 3.0 + local_pos.x));
}
