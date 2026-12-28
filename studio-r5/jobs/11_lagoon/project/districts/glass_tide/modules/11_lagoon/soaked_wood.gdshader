shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform float tide_height = 0.0;
uniform float night : hint_range(0.0, 1.0) = 0.0;
uniform bool fine = true;
varying vec3 island;

void vertex() {
	island = VERTEX - vec3(-512.0, 0.0, 9984.0);
}

void fragment() {
	vec3 tint = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) {
		tint = mix(tint/12.92,pow((tint+0.055)/1.055,vec3(2.4)),step(vec3(0.04045),tint));
	}
	float phase = dot(island.xz,vec2(1.73,2.57));
	float rel = island.y - tide_height;
	float edge = 0.0;
	float patina = 0.0;
	float glint = 0.0;
	// 零 UV 是同批的栏杆、系缆桩、屋瓦。非木板只在潮线附近受水色影响。
	bool board = UV2.x+UV2.y>0.0;
	if (board) {
		vec2 rim = min(UV2,1.0-UV2);
		edge = 1.0-smoothstep(0.0,0.055,min(rim.x*3.4,rim.y));
		tint *= 1.0-0.10*edge;
	}
	float near_fade = fine ? 1.0-smoothstep(8.0,29.0,length(VERTEX)) : 0.0;
	vec2 footprint = fwidth(UV);
	if (near_fade>0.0 && board) {
		float seed = COLOR.r*21.0;
		float dx = mod(UV.x+seed,2.73)-1.365;
		float dy = UV.y-0.21-0.089*sin(seed);
		float knot = exp(-dx*dx*12.0-dy*dy*168.0);
		float warp = 0.013*sin(UV.x*4.2+seed)+0.007*sin(UV.x*9.0+UV.y*21.0)+0.077*knot;
		float vein = sin((UV.y+warp)*123.0+seed);
		float resolve = near_fade*(1.0-smoothstep(0.006,0.038,footprint.y));
		patina = (0.42+0.33*sin(UV.x*2.1+phase*0.47)+0.25*vein)*resolve;
		tint *= 1.0+resolve*(0.06*vein-0.19*knot-0.12*pow(0.5+0.5*vein,8.0));
	}
	// 盐渍停在常年高潮线，活水线随潮。低桥板只被浪沫润湿，不整片发亮。
	float line = rel-0.031*sin(phase*3.5);
	float soak = 1.0-smoothstep(0.02,0.32,line);
	float splash = (1.0-smoothstep(0.36,1.48,rel))*(0.14+0.36*edge+0.51*patina);
	float wet = clamp(max(soak,splash),0.0,1.0);
	float salt = 1.0-smoothstep(0.006,0.038,abs(island.y-0.5-0.019*sin(phase*4.3)));
	if (near_fade>0.0 && rel<1.5) {
		float ripple = sin(phase*2.7-TIME*1.41)+cos(island.z*6.9+TIME*0.93);
		glint = smoothstep(1.34,2.0,ripple)*near_fade*wet*0.09;
	}
	tint *= mix(vec3(1.0),vec3(0.56,0.72,0.76),wet);
	tint += vec3(0.73,0.94,0.81)*(glint+salt*0.083+0.07*(1.0-smoothstep(0.0,0.026,abs(line))));
	ALBEDO = tint*mix(vec3(1.0),vec3(0.65,0.74,0.82),night);
	ROUGHNESS = mix(0.78,0.29,wet);
	SPECULAR = mix(0.31,0.48,wet);
}
