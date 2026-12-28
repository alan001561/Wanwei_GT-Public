shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform float night;
uniform bool is_paper;
uniform bool is_stone;
uniform bool fine;
varying vec3 local_pos;
varying float warmth;
varying float cool;

void vertex() {
	vec3 p = VERTEX - vec3(-490.0,3.95,9953.0);
	local_pos = p;
	// Evaluate the pool of light at mesh vertices. No extra lights or shadow maps.
	float seat = 1.0-smoothstep(2.8,8.1,length(p.xz));
	float room = seat*(1.0-smoothstep(2.9,6.2,abs(p.y-2.55)));
	float west = max(0.0,1.0-abs(length((p.xz+vec2(4.0,-10.5))*vec2(0.89,1.0))-10.55)*0.22);
	float east = max(0.0,1.0-abs(p.x-15.4)*0.22)*smoothstep(2.0,6.6,p.z);
	float fork = 1.0-smoothstep(3.0,10.0,length(p.xz-vec2(16.0,25.0)));
	float road = (1.0-smoothstep(2.0,3.7,abs(p.y-0.62)))*smoothstep(-1.4,0.05,p.y+0.7);
	float gold = room+max(fork,west)*road*(0.43+0.16*sin(p.x*0.56+p.z*0.51));
	warmth = clamp(gold+0.34*seat,0.0,1.0);
	cool = east*road;
}

void fragment() {
	vec3 paint = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb,vec3(2.2));
	if (is_paper) {
		float core = pow(abs(dot(NORMAL,VIEW)),1.48);
		float flame = 0.99+0.046*sin(TIME*2.36+local_pos.x*0.32);
		ALBEDO = paint*0.46;
		EMISSION = paint*flame*(0.36+core*0.27+night*(0.69+0.78*core));
		ROUGHNESS = 0.60;
	} else {
		vec3 p = local_pos;
		float grain = 0.0;
		if (fine && is_stone) {
			float strata = p.y*4.1+1.3*sin(p.x*1.6+p.z*1.2)+0.61*cos(p.z*3.7);
			grain = 0.046*sin(strata)+0.023*sin(strata*2.16);
			paint *= mix(vec3(0.63,0.76,0.81),vec3(1.0),smoothstep(-3.1,-2.35,p.y));
		} else if (fine) {
			float ring = p.z*31.0+0.9*sin(p.x*2.88+p.z*4.81)+p.y*23.1;
			grain = 0.024*cos(ring)+0.015*sin(2.0*ring+p.x);
		}
		ALBEDO = paint*(0.82+grain);
		ROUGHNESS = is_stone ? 0.84 : 0.67;
		SPECULAR = 0.19;
		vec3 glow = warmth*vec3(1.0,0.53,0.18) + cool*vec3(0.18,0.70,0.69);
		EMISSION = night*(paint+vec3(0.095))*glow*(is_stone ? 0.12 : 0.56);
	}
}
