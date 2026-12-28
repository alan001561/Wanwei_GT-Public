shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;
uniform float night = 0.0;
uniform bool thin = false;
void fragment(){
	vec2 p = UV * 2.0 - 1.0;
	float wind = p.x * 6.0 + TIME * 0.21;
	p.y += 0.12 * sin(wind) + 0.072 * cos(2.7*wind);
	float density = 1.0 - smoothstep(0.02,0.98,dot(p,p));
	float near_fade = smoothstep(7.0,31.0,length(VERTEX));
	ALBEDO = mix(vec3(0.81,0.94,0.89),vec3(0.13,0.27,0.34),night);
	ALPHA = density * near_fade * (thin ? 0.10 : 0.26) * (0.84+0.16*sin(wind*1.5+p.y*4.0));
}
