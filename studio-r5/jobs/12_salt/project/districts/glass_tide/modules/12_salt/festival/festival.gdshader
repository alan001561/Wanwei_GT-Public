shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform float dusk : hint_range(0.0,1.0) = 0.0;
uniform bool simple = false;
varying vec3 local_pos;
varying float kind;

float speck(vec2 cell) {
	vec3 p = fract(vec3(cell.xyx)*vec3(0.1093,0.1077,0.0987));
	p += dot(p,p.zxy+21.71);
	return fract(p.z*(p.x+p.y));
}

float grain(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(vec2(0.0),vec2(1.0),fract(p));
	float a = mix(speck(cell),speck(cell+vec2(1,0)),f.x);
	float b = mix(speck(cell+vec2(0,1)),speck(cell+1.0),f.x);
	return mix(a,b,f.y);
}

void vertex() {
	local_pos = VERTEX;
	kind = COLOR.a;
	if (kind > 0.15 && kind < 0.25) {
		VERTEX.y += 0.09*sin(TIME*2.8+VERTEX.x*1.86+VERTEX.z*0.73);
	}
}

void fragment() {
	vec2 p = local_pos.xz+vec2(0.34,0.85)*local_pos.y;
	vec3 tint = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb,vec3(2.2));
	float broad = grain(p*0.76);
	float detail = 0.5;
	if (!simple) {
		float fade = 1.0-smoothstep(0.025,0.19,length(fwidth(p)));
		detail += (grain(p*10.6)-0.5)*fade;
	}
	ALBEDO = tint*(0.86+0.16*broad+0.1*detail);
	ROUGHNESS = 0.66;
	if (kind > 0.975) {
		// 烤胚的疏松气孔与局部焦色。
		float pore = 1.0-smoothstep(0.08,0.31,detail);
		ALBEDO *= vec3(1.0,0.94,0.86)*(1.0-0.28*pore);
		ROUGHNESS = 0.91;
	} else if (kind > 0.925) {
		vec2 board = abs(fract(p*vec2(1.72,0.46))-0.5);
		float gap = max(board.x,board.y);
		float aa = clamp(length(fwidth(p)),0.007,0.16);
		ALBEDO *= 1.0-0.32*smoothstep(0.472-aa,0.49+aa,gap);
		ROUGHNESS = 0.59;
	} else if (kind > 0.85) {
		ALBEDO *= 1.0+0.07*sin(p.x*18.0+p.y*2.3+broad*4.0);
		ROUGHNESS = 0.55;
	} else if (kind > 0.75) {
		ROUGHNESS = 0.27+0.08*broad;
	} else if (kind > 0.65) {
		ROUGHNESS = 0.43;
		EMISSION = tint*vec3(0.077,0.083,0.12)*(0.31+dusk);
	} else if (kind > 0.55) {
		ROUGHNESS = 0.24+0.09*detail;
		ALBEDO *= vec3(1.0,0.84+0.22*broad,0.82+0.29*broad);
	} else if (kind > 0.45 || kind < 0.15) {
		// 暖色去程，青碧返程；灯窗不额外投射点光源。
		float wick = 0.88+0.12*broad;
		EMISSION = tint*(0.26+1.15*smoothstep(0.24,0.84,dusk))*wick;
		ALBEDO *= 0.63;
		ROUGHNESS = 0.35;
	} else if (kind > 0.35) {
		float phase = UV.y-TIME*1.8;
		float wave = sin(phase*1.55+UV.x*6.0+3.0*broad);
		float ribbon = 0.5+0.5*sin(UV.x*31.0+phase*0.48+wave);
		float edge = smoothstep(0.81,1.0,abs(UV.x)+0.03*wave);
		vec3 n = normalize(vec3(0.068*wave,1.0,0.046*(ribbon-0.5)));
		NORMAL = normalize(mat3(VIEW_MATRIX)*n);
		float fresnel = pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),3.0);
		vec3 sky = mix(vec3(1.0,0.68,0.32),vec3(0.16,0.35,0.56),dusk);
		ALBEDO = mix(tint*vec3(0.91,0.58+0.43*ribbon,0.86),vec3(0.99,0.81,0.48),edge);
		EMISSION = sky*(0.11+0.33*fresnel+0.19*pow(ribbon,9.0))+tint*(0.085+0.13*dusk);
		ROUGHNESS = 0.15;
	} else if (kind > 0.25) {
		float run = UV.y-TIME*4.1;
		float fold = 0.5+0.5*sin(42.0*UV.x+0.45*run+1.3*sin(0.8*run+9.0*UV.x));
		ALBEDO = mix(tint*vec3(0.83,0.71,0.56),tint,fold);
		EMISSION = tint*(0.09+0.12*dusk+0.11*fold);
		ROUGHNESS = 0.21+0.11*fold;
	} else {
		ROUGHNESS = 0.45;
		EMISSION = tint*0.17;
	}
}
