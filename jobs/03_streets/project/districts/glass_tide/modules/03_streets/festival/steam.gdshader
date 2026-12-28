shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never;

// 每团蒸汽的相位存在顶点透明度中，低档可整批隐藏，不在 CPU 上逐帧更新。
varying float age;
varying float fleck;
void vertex() {
	fleck = step(COLOR.b, .45);
	age = fract(COLOR.a + TIME * mix(.44,.19,fleck));
	float wave = TIME*1.6 + VERTEX.y*3. + age*2.8;
	VERTEX.y += age*mix(1.63, 2.4, fleck);
	VERTEX.xz += vec2(sin(wave),cos(wave+VERTEX.x))*(.06+.23*age);
	VERTEX += NORMAL*.19*age*(1.-fleck);
}

void fragment() {
	float soft = max(dot(NORMAL,VIEW),0.);
	ALBEDO = COLOR.rgb;
	ALPHA = mix(.22*soft*soft, .74, fleck) * sin(age*3.141593);
}
