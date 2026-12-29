shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform int surface = 7;
uniform float evening = 0.0;
uniform float epoch = 0.0;
uniform bool draft = false;
uniform vec4 tint : source_color = vec4(1.0);
varying vec3 q;

void vertex() {
	q = VERTEX;
	if (surface == 7) {
		VERTEX.y += 0.037*sin(1.3*VERTEX.x + 0.69*VERTEX.z-epoch*1.85)
			+ 0.018*sin(VERTEX.x*3.5-0.86*VERTEX.z+epoch*1.73);
	} else if (surface == 14) {
		VERTEX.z += 0.035*sin(2.4*VERTEX.x+0.63*VERTEX.y-epoch*2.18);
	} else {
		VERTEX.y += 0.031*sin(VERTEX.x * 6.1 + VERTEX.z - epoch*3.0);
	}
}

void fragment() {
	vec2 p = (surface==14) ? vec2(q.x+q.z*0.54,-q.y*0.19) : q.xz;
	float speed = surface==14 ? 1.2 : 0.46;
	p.y -= epoch*speed;
	float glass = sin(p.x*1.78+cos(2.12*p.y+0.6*epoch))+sin(2.66*p.y+sin(p.x*2.67-epoch*0.44));
	float lobe = smoothstep(1.08,1.94,glass);
	float line = 1.0-smoothstep(0.032,0.13,abs(glass-0.16));
	float glimmer = 0.0;
	if (!draft) {
		glimmer = 0.5+0.5*sin(7.17*p.x+sin(p.y*15.1+epoch*0.3)+glass*4.0);
	}
	vec3 c = COLOR.rgb*tint.rgb*(0.89+glass*0.074);
	vec3 light = vec3(0.83,0.995,0.92);
	if(surface == 14) {
		float wash = 0.5+0.5*sin(10.1*p.x + sin(p.x+0.77*p.y)+0.72*sin(6.33*p.y));
		c = mix(c,light,0.17+0.42*wash*wash+0.2*glimmer);
	} else if(surface == 8) {
		c = mix(c,light,0.39+0.43*lobe);
	} else {
		c = mix(c,light,0.22*lobe+0.17*line*glimmer+0.14*pow(glimmer,8.0));
	}
	if (!OUTPUT_IS_SRGB) { c=pow(max(c,vec3(0.0)),vec3(2.2)); }
	ALBEDO = c;
	ROUGHNESS=0.32;
	SPECULAR=0.48;
	EMISSION = c * (0.22+0.06*evening);
}
