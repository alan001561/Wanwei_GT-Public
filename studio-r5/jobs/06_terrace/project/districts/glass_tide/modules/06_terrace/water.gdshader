shader_type spatial;
render_mode cull_disabled, blend_mix;
uniform bool thin = false;
uniform float night = 0.0;
uniform float release = 0.0;

void fragment() {
	bool pool = UV.y < 0.0;
	bool east = UV.y > 1.5;
	float s = pool ? length(UV+vec2(0.0,3.0))*5.0 : UV.x;
	float across = pool ? UV.x : (UV.y-(east ? 2.5 : 0.5))*2.0;
	float bank = pool ? s*0.20 : abs(across);
	float run = 1.0-smoothstep(0.57,1.0,bank);
	float gate = (pool || east) ? 0.0 : smoothstep(-0.8,0.45,s)*(1.0-smoothstep(2.0,9.0,s));
	float fast = pool ? 0.0 : max(COLOR.a,gate*release);
	float life = 1.0-gate*(1.0-release)*0.86;
	float stem = s-(pool ? 0.32 : (east ? 0.78 : 1.16))*TIME;
	// 弯道用沿程米数；中线的水舌比贴岸线超前，切闸时不跳相位。
	float wave = stem*4.15 - 1.5*run + 0.63*sin(7.1*across+0.68*stem);
	float ripple = sin(wave);
	float wisps = smoothstep(0.49,0.98,sin(13.7*across+0.58*stem));
	if (!thin) {
		wisps *= 0.64+0.36*cos(stem*3.1+sin(19.0*across));
		ripple += 0.26*sin(wave*2.57-across*9.1);
	}
	float crest = smoothstep(0.67,1.06,ripple);
	float foam = life*clamp(crest*wisps*(0.43+fast)+fast*(0.2+0.43*wisps)+smoothstep(0.84,1.0,bank)*(0.22+0.32*crest),0.0,0.93);
	vec3 jade = COLOR.rgb*(0.72+run*0.28+life*0.07*ripple);
	vec3 tint = mix(jade,vec3(0.83,0.98,0.88),foam);
	ALBEDO = OUTPUT_IS_SRGB ? tint : pow(tint,vec3(2.2));
	ROUGHNESS = 0.21+foam*0.38;
	EMISSION = night*vec3(0.012,0.060,0.074)*(0.25+foam);
	ALPHA = 0.78+0.18*foam;
}
