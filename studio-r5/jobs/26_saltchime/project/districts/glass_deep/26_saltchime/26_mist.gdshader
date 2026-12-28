shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_never;
uniform bool economical = false;
uniform float night = 0.0;
void vertex() {
	float s=TIME*1.84+VERTEX.x*6.4+VERTEX.z*7.2;
	VERTEX.x+=.13*UV.y*sin(s+UV.y*3.);
	VERTEX.z+=.09*UV.y*cos(s+UV.y*2.);
}
void fragment() {
	float k = max(0.,sin(UV.x*3.14159));
	float z = (1.-UV.y)*smoothstep(0.,.18,UV.y);
	float air = .57+.38*cos(9.*UV.y-TIME*3.7);
	ALBEDO=mix(vec3(.89,.96,.94),vec3(.64,.85,.9),night);
	ALPHA = k*z*air*(economical?.18:.32);
}
