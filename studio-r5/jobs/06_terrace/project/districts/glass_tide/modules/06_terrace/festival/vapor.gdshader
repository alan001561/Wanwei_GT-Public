shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float night = 0.0;
uniform bool thin = false;
varying float age;
varying vec3 coord;
void vertex() {
	float seed = UV2.x;
	float h = UV.y;
	float t = fract(COLOR.r+TIME*(0.118+0.23/h)+VERTEX.x*0.069);
	age = t;
	float r = UV.x*(0.36+1.03*t)*(1.0+sin(NORMAL.y*6.0+seed)*0.15);
	vec3 flow = vec3(t*(0.16+0.24*t),t,0.12*t*sin(seed+t*4.0));
	VERTEX += flow*h+r*(NORMAL+vec3(0.45*sin(seed+t*5.5),0.0,0.35*cos(seed*0.8+t*6.4)));
	coord = NORMAL*0.33+vec3(t*0.14,-t*0.27,seed);
}
void fragment() {
	float rim = pow(max(dot(normalize(NORMAL),VIEW),0.0),1.45);
	vec2 n = texture(grain,coord.xy+coord.z*0.27).rg;
	float wisps = smoothstep(0.08,0.88,n.r*0.76+n.g*0.34);
	ALBEDO = mix(vec3(1.0,0.965,0.88),vec3(0.4,0.59,0.69),night);
	ALPHA = rim*wisps*smoothstep(0.0,0.11,age)*(1.0-smoothstep(0.39,1.0,age))*(thin ? 0.28 : 0.58);
}
