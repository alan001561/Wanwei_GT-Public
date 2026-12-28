shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// 不依赖外部纹理。UV 保持石缝、釉泪和木纹在同一件上的方向。
uniform int recipe = 0;
uniform float roughness : hint_range(0,1) = 0.72;
uniform float metal : hint_range(0,1) = 0.0;
uniform float shine : hint_range(0,3) = 0.0;
uniform float dusk : hint_range(0,1) = 0.0;
uniform float warmth : hint_range(0,1) = 0.0;
uniform bool simple = false;
varying vec3 local_pos;
varying vec3 block_pos;

float hash21(vec2 p) {
	vec3 u = fract(p.xyx * vec3(0.1031,0.1030,0.0973));
	u += dot(u, u.yzx + 33.33);
	return fract((u.x + u.y) * u.z);
}
float mist(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(hash21(i), hash21(i+vec2(1,0)), f.x),
		mix(hash21(i+vec2(0,1)), hash21(i+vec2(1,1)), f.x), f.y);
}
float flakes(vec2 p) {
	return 0.62*mist(p)+0.26*mist(p*2.14+4.85)+0.12*mist(p*4.4);
}
void vertex() {
	// 网格颜色按釉样的 sRGB 色值制作。兼容后端直接使用，线性后端才解码。
	if (!OUTPUT_IS_SRGB) {
		vec3 pigment = max(COLOR.rgb, vec3(0.0));
		vec3 linear_high = pow((pigment + 0.055) / 1.055, vec3(2.4));
		COLOR.rgb = mix(pigment / 12.92, linear_high, step(vec3(0.04045), pigment));
	}
	local_pos = VERTEX;
	block_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - vec3(4096.0,-228.0,-4096.0);
	if (recipe == 13) {
		float tip = clamp(UV.y,0.0,1.0);
		VERTEX.x += tip * tip * (sin(TIME*5.7 + VERTEX.y*3.2 + block_pos.z)*0.071 + sin(TIME*10.1 + block_pos.x*2.8)*0.033);
		VERTEX.y += tip * sin(TIME*8.8+block_pos.x*5.0+VERTEX.y)*0.061;
	}
	if (recipe == 4) {
		VERTEX.z += (1.0-clamp(UV.y,0.0,1.0)) * sin(TIME*1.25+VERTEX.x*4.8+VERTEX.y*2.1)*0.038;
	}
	if (recipe == 15 && !simple) {
		float flex = UV.y*UV.y;
		VERTEX.xz += vec2(0.034,0.012)*flex*sin(TIME*1.93+block_pos.x*0.77+block_pos.z*0.24);
	}
}
void fragment() {
	vec3 color = COLOR.rgb;
	float matte = roughness;
	float radiance = shine;
	vec2 p = block_pos.xz + vec2(0.33,0.76)*block_pos.y;
	float dist = length(VERTEX);
	float near_quality = (simple ? 0.0 : 1.0) * (1.0-smoothstep(18.0,54.0,dist));
	float grain = mist(p*2.7);
	float height = 0.0;
	if (recipe == 0) {
		// 烧结页岩，错缝铺石。变形先于切缝，接合面不作位移。
		vec2 pad = block_pos.xz + vec2(0.017,0.028)*(mist(p*3.2)-0.5);
		pad *= vec2(0.856,1.537);
		pad.x += mod(floor(pad.y),2.0)*0.43;
		vec2 cell = abs(fract(pad)-0.5);
		float aa = min(0.16,0.5*length(fwidth(pad)));
		float edge = smoothstep(0.482-aa,0.499+aa,max(cell.x,cell.y));
		edge *= 1.0-smoothstep(30.0,90.0,dist);
		color *= 0.86 + 0.28*hash21(floor(pad)) + 0.16*(grain-0.5);
		color *= 1.0 - edge*0.55;
		float stain = smoothstep(0.62,0.88, flakes(p*0.44));
		matte -= stain*0.23;
		color *= 1.0-stain*0.17;
		height = (1.0-edge)*0.005+grain*0.003;
	} else if (recipe == 1 || recipe == 5) {
		float bedding = block_pos.y + 0.13*block_pos.x - 0.19*block_pos.z;
		float fold = mist(p*0.32) * 0.88 + bedding;
		float seams = smoothstep(0.86,1.0,cos(fold*(recipe==5 ? 34.0 : 2.7)));
		color *= 0.84 + 0.3*grain - 0.13*seams + 0.16*mist(p*0.057);
		if (recipe == 1) {
			color += vec3(0.036,0.049,0.048)*smoothstep(0.71,0.92,mist(p*0.17+bedding*0.4));
		}
		height = grain*0.009-seams*0.0017;
	} else if (recipe == 2) {
		vec2 q = UV*vec2(7.0,0.8);
		float cut = mist(q*vec2(2.1,1.7));
		float lines = sin(43.0*(q.x+cut*0.053)+sin(q.y*1.3));
		color *= 0.81+0.32*cut+0.093*lines*near_quality;
		height = 0.00036*lines;
	} else if (recipe == 3) {
		float patina = smoothstep(0.58,0.94,grain);
		color = mix(color,vec3(0.055,0.17,0.135),patina*0.38);
		matte += patina*0.15;
	} else if (recipe == 4) {
		color *= 0.95+0.05*sin(UV.x*619.0)*sin(UV.y*475.0)*near_quality;
	} else if (recipe == 6) {
		color *= 0.77 + 0.43*grain;
		matte += 0.12*(1.0-grain);
		// 黑釉瓦迎火的一面带窄琥珀反色，背光侧保留冷色轮廓。
		float rim = pow(clamp(1.0-abs(dot(VIEW,NORMAL)),0.0,1.0),2.4);
		float glint = 0.55+0.36*sin(TIME*2.97+block_pos.y*1.57)+0.09*cos(TIME*7.5+block_pos.x);
		float fire_side = clamp(dot((INV_VIEW_MATRIX*vec4(NORMAL,0.0)).xyz,normalize(vec3(0.31,0.39,-0.83))),0.0,1.0);
		color += vec3(0.27,0.079,0.016)*rim*fire_side*(0.42+glint*0.66)*(0.73+dusk*0.52);
	} else if (recipe == 7 || recipe == 8) {
		float lip = smoothstep(0.875,0.985,UV.y);
		float pool = flakes(local_pos.xz*55.0+local_pos.y*6.0);
		float run = smoothstep(0.45,0.97,pool+0.29*(1.0-UV.y));
		float dark = 0.63 + 0.4*pool + 0.19*UV.y;
		color = mix(color*dark, color*0.49+vec3(0.013,0.008,0.005),0.52*run);
		color = mix(color,vec3(0.91,0.61,0.30),lip*0.61);
		float speck = smoothstep(0.88,0.99,mist(local_pos.xz*860.0+local_pos.y*590.0));
		color *= 1.0 - 0.37*speck;
		matte += (pool-0.5)*0.09;
		color += vec3(0.087,0.04,0.009) * pow(clamp(1.0-abs(dot(VIEW,NORMAL)),0.0,1.0),3.0);
	} else if (recipe == 9) {
		radiance *= 0.96+0.04*sin(TIME*3.7+block_pos.x)*cos(TIME*2.6+block_pos.y);
	} else if (recipe == 10 || recipe == 12) {
		float ripple = sin(length(local_pos.xz)*104.0 - TIME*3.28+grain*2.1);
		color *= 0.87+0.19*mist(p*3.85+TIME*vec2(0.0,0.62))+ripple*0.025;
		height = 0.00027*ripple;
	} else if (recipe == 11) {
		float current = flakes(vec2(p.x*0.91+TIME*0.21,p.y*2.69+TIME*0.078));
		color = mix(color*0.28,vec3(1.0,0.34,0.036),smoothstep(0.26,0.74,current));
		radiance *= 0.64+0.51*current;
	} else if (recipe == 13) {
		color = mix(vec3(1.0,0.63,0.106),color,clamp(UV.y*1.4,0.0,1.0));
		radiance *= (0.58+warmth*0.56)*(1.0-UV.y*0.39);
	} else if (recipe == 14) {
		color *= 0.67+0.48*grain;
	} else if (recipe == 15) {
		float rib = 1.0-smoothstep(0.0,0.068,abs(UV.x-0.5));
		float veins = 0.5+0.5*cos((UV.y-abs(UV.x-0.5)*0.3)*106.0);
		color = color*(0.73+0.41*UV.y+0.086*veins*near_quality)+rib*vec3(0.075,0.081,0.019);
		height = 0.001*veins;
	} else if (recipe == 16) {
		float braid = sin((UV.x*7.0-UV.y*9.0)*6.28318);
		color *= 0.87+0.09*braid*near_quality+0.16*grain;
		height = 0.00056*braid;
	}
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 nx = cross(dy,NORMAL);
	vec3 ny = cross(NORMAL,dx);
	float denom = dot(dx,nx);
	vec3 relief = (dFdx(height)*nx+dFdy(height)*ny)*sign(denom)/max(0.00000001,abs(denom));
	NORMAL = normalize(NORMAL - clamp(relief,vec3(-0.16),vec3(0.16))*near_quality);
	ALBEDO = color;
	METALLIC = metal;
	ROUGHNESS = clamp(matte,0.085,1.0);
	SPECULAR = 0.45;
	EMISSION = color * (radiance * (1.0 + dusk*0.17) + 0.042);
}
