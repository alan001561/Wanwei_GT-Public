shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
uniform float warm : hint_range(0.0,1.0) = .15;
varying float age;
varying float side;
void vertex(){
	float phase = UV.y + TIME*.393 + COLOR.r;
	age = fract(phase);
	side = UV.x;
	float a = age*4.04 + COLOR.r*12.23 + TIME*.775;
	vec3 p = VERTEX;
	p.x += cos(a)*age*.207 + age*age*.146;
	p.z += sin(a)*age*.196;
	p.y += age*(.97+.42*warm);
	p.xz += vec2(cos(a*1.5),sin(a*1.5)) * (.054+.157*age) * (side-.5);
	VERTEX = p;
}
void fragment(){
	float f = smoothstep(0.0,.21,age)*(1.0-smoothstep(.36,.955,age));
	float feather = 1.0-smoothstep(.0,.5,abs(side-.5));
	ALBEDO = vec3(1.0,.883,.685);
	ALPHA = f * feather * (.098+warm*.13) * (1.0-step(.18,fwidth(age)));
}
