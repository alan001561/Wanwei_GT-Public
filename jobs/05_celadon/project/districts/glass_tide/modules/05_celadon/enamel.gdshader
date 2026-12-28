shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform float night : hint_range(0.0,1.0);
uniform bool simple;
varying vec3 local_p;
varying float finish;

// UV.x 区分胎、釉、木、灯、叶、浪、翅和烟。UV.y 用于控制局部动态。
void vertex() {
	local_p = VERTEX;
	finish = floor(UV.x + 0.5);
	float phase = TIME * 1.45 + VERTEX.x * 0.43 + VERTEX.z * 0.32;
	if (finish == 4.0) {
		VERTEX.xz += vec2(0.11,0.05) * sin(phase) * UV.y;
	} else if (finish == 5.0) {
		VERTEX.y += 0.034 * sin(phase * 1.45);
		VERTEX.z += 0.17 * sin(phase);
	} else if (finish == 6.0) {
		VERTEX.y += 0.52*sin(phase) + 0.38 * UV.y * sin(phase*3.1);
		VERTEX.x += 2.1*cos(TIME*0.62);
	} else if (finish == 7.0) {
		VERTEX.x += UV.y*0.5*sin(phase);
		VERTEX.y += 0.22*sin(phase);
	}
}

void fragment() {
	vec3 p = local_p;
	vec3 tone = COLOR.rgb;
	float grain = sin(p.x*6.2+sin(p.z*4.0)+p.y*8.7)*sin(p.z*5.4-p.x*1.25);
	float gloss = 0.86;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	if (finish == 1.0) {
		float rim = pow(clamp(1.0 - abs(dot(normalize(NORMAL),VIEW)),0.0,1.0),2.3);
		float wash = 0.5+0.5*sin(p.y*4.8+sin(p.z*1.7+p.x*1.2)+0.27*grain);
		vec2 cells = vec2(p.x+p.z*0.41,p.y-p.z*0.82)*3.8;
		cells += vec2(sin(cells.y*1.3),sin(cells.x+cells.y))*0.18;
		vec2 edge = abs(fract(cells)-0.5);
		float crack = simple ? 0.0 : smoothstep(0.465,0.50,max(edge.x,edge.y));
		tone = mix(tone*vec3(0.62,0.82,0.92),tone*1.09,wash);
		tone = mix(tone,vec3(0.77,0.99,0.90),rim*0.55+0.075*crack);
		gloss = 0.16 + wash*0.15;
		SPECULAR = 0.67;
	} else if (finish == 2.0) {
		float fibre = sin((p.z+p.x*0.047)*66.0+sin(p.x*1.31+3.0*p.z)+grain);
		tone *= 0.91+0.079*fibre+0.067*grain;
		gloss = mix(0.24,0.72,smoothstep(0.0,2.5,p.y));
	} else if (finish == 3.0) {
		EMISSION = tone*(0.54+night*3.05)*(1.0+0.045*sin(TIME*3.5+p.y));
		gloss = 0.28;
	} else if (finish == 5.0) {
		tone *= 0.92 + 0.075*sin(p.x*1.52+p.z*2.1+TIME);
		EMISSION = tone*0.11;
		gloss = 0.46;
	} else {
		tone *= 0.98+grain*0.038;
	}
	ALBEDO = tone;
	ROUGHNESS = gloss;
}
