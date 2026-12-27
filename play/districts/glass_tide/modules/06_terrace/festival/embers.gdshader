shader_type spatial;
render_mode unshaded, cull_back, blend_mix, depth_draw_never;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float night = 0.0;
varying float tip;
varying vec3 turbulence;
void vertex() {
	tip = UV.x;
	if (UV.y > 10.0) {
		float t = fract(TIME*(0.62+0.02*UV2.y)+UV.x);
		VERTEX += vec3(sin(t*6.0+UV2.y)*0.42, t*3.2,cos(t*4.0+UV2.y)*0.28)*UV2.x;
		tip = 0.54+t*0.45;
	} else {
		float t = TIME*7.5+UV.y;
		VERTEX.xz += vec2(sin(t+tip*3.0),cos(t*1.21))*UV2.x*tip*tip*0.19;
		VERTEX.y += (sin(t*1.6)*0.14-0.17)*tip*UV2.x;
	}
	turbulence = VERTEX*0.68;
}
void fragment() {
	vec2 wind = vec2(turbulence.x+turbulence.z*0.52,turbulence.y-TIME*0.48);
	vec2 noise = texture(grain,wind*0.76).rg;
	float lick = tip + (noise.x-0.52)*0.63+(noise.y-0.47)*0.29;
	vec3 col = mix(vec3(1.0,0.88,0.22),vec3(1.0,0.13,0.006),smoothstep(0.1,0.79,lick));
	float rim = max(dot(normalize(NORMAL),VIEW),0.0);
	ALBEDO = col*(1.06+0.15*night);
	ALPHA = UV.y>10.0 ? 0.85 : (1.0-smoothstep(0.49,1.0,lick))*smoothstep(0.0,0.53,rim)*0.9;
}
