shader_type spatial;
render_mode cull_disabled, unshaded, blend_mix, depth_draw_never;

// 0 汤汽，1 烟道，2 火星，3 落水。每一缕都锚定在真实出气处。
uniform int mode = 0;
uniform float light_level = 0.5;
varying float age;
varying vec2 st;
varying float phase;
void vertex() {
	st = UV;
	phase = COLOR.r;
	float cycle = TIME*(mode==2 ? 3.125 : (mode==1 ? 0.118 : 0.63));
	age = fract(cycle + phase * 13.733);
	if (mode==2) {
		vec3 move = vec3((COLOR.g-0.5)*0.84,0.82+COLOR.b*0.71,0.31*cos(phase*23.0));
		VERTEX += age*move;
		VERTEX.y -= 0.45*age*age;
		VERTEX.x += age*sin(phase*42.0+age*4.0)*0.047;
	} else if (mode==3) {
		VERTEX.x += 0.038*sin(8.1*VERTEX.y + TIME*4.7 + phase*5.0);
		VERTEX.z += 0.054*cos(7.7*VERTEX.y + TIME*4.2 + phase*6.0);
	} else {
		float d = mode==1 ? 1.0 : 0.037;
		float t = UV.y;
		VERTEX.x += d*t*(sin(TIME*1.14+5.0*t+phase*8.0)*0.75+0.87);
		VERTEX.z += d*t*(cos(TIME*1.35+4.0*t+phase*8.0)*0.61-0.32);
	}
}
void fragment() {
	if (mode==2) {
		ALBEDO = vec3(1.0,0.31+0.29*age,0.046);
		ALPHA = smoothstep(0.0,0.11,age)*(1.0-smoothstep(0.55,1.0,age))*light_level;
	} else if (mode==3) {
		float streak = sin(70.0*st.x+phase*10.0+3.1*sin(19.0*st.y+TIME*4.62));
		float foam = 0.5+0.5*sin(22.0*st.y+TIME*5.4+1.3*streak);
		ALBEDO = mix(vec3(0.058,0.24,0.246),vec3(0.48,0.72,0.66),foam*0.65);
		ALPHA = (0.37+0.093*streak+0.12*foam)*smoothstep(0.0,0.072,st.y);
	} else {
		vec2 uv = st;
		float w = abs(2.0*uv.x-1.0);
		float noise = sin(7.38*uv.y - TIME*1.97 + sin(10.2*uv.x+phase*15.0))*0.39
			+ 0.33*cos(14.6*uv.y-2.95*TIME + 3.9*uv.x);
		float falloff = smoothstep(0.0,0.11,uv.y)*(1.0-smoothstep(0.29,1.0,uv.y));
		ALBEDO = mode==1 ? vec3(0.24,0.166,0.149) : vec3(0.97,0.78,0.595);
		ALPHA = max(0.0,0.76+noise)*(1.0-smoothstep(0.05,1.0,w))*falloff*(mode==1 ? 0.18 : 0.26)*light_level;
	}
}
