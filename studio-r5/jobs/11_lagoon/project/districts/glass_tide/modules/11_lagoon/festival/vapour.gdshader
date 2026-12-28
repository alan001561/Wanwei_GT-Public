shader_type spatial;
render_mode blend_mix, unshaded, cull_back, depth_draw_never;

uniform float night;
varying vec3 pos;

void vertex() {
	float h = UV.y;
	pos = VERTEX;
	VERTEX.xz += vec2(sin(3.0*h+TIME*1.41+pos.x), cos(4.0*h-TIME*0.77+pos.z))
			* (0.12+0.58*COLOR.a)*h;
}

void fragment() {
	float puff = 0.5+0.5*sin(9.0*UV.y-TIME*1.64+sin(pos.x*3.1+pos.z*1.8+TIME));
	float soften = abs(dot(VIEW,NORMAL));
	ALBEDO = mix(vec3(1.0,0.97,0.84),vec3(0.46,0.67,0.68),night);
	ALPHA = (0.045+0.11*puff)*sin(3.14159*UV.y)*soften*soften;
}
