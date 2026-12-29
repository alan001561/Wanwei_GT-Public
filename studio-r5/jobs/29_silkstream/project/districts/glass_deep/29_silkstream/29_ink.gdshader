shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

uniform int surface = 0;
uniform float evening : hint_range(0,1) = 0.0;
uniform float breeze = 0.45;
uniform float epoch = 0.0;
uniform bool draft = false;
varying vec3 world;
varying vec3 up;
varying vec3 seed_point;

float hash21(vec2 v) {
	vec3 t = fract(vec3(v.xyx)*vec3(0.1031,0.1030,0.0973));
	t += dot(t, t.yzx + 31.32);
	return fract((t.x + t.y)*t.z);
}

float noise2(vec2 xy) {
	vec2 v = floor(xy);
	vec2 f = fract(xy);
	f = f*f*(3.0-2.0*f);
	return mix(mix(hash21(v),hash21(v+vec2(1.0,0.0)),f.x),
	           mix(hash21(v+vec2(0.0,1.0)),hash21(v+vec2(1.0)),f.x),f.y);
}

void vertex() {
	world = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	seed_point = VERTEX;
	up = normalize(MODEL_NORMAL_MATRIX*NORMAL);
	if(surface == 4) {
		float swish = sin(world.x*0.87+world.z*0.31+epoch*1.6) * breeze;
		VERTEX.xz += vec2(1.0,0.41) * swish * min(0.085,length(UV)*0.17);
	}
}

void fragment() {
	vec3 c = COLOR.rgb;
	float glint = 0.0;
	float shine = 0.64;
	float metal = 0.0;
	float emissive = 0.0;
	vec2 p = seed_point.xz + seed_point.y * vec2(0.42,0.96);
	float far_fade = 1.0 - smoothstep(15.0,62.0,length(VERTEX));
	float tooth = 0.0;
	if (!draft && far_fade > 0.02) {
		tooth = (noise2(p*39.0)-0.5)*far_fade;
	}
	if (surface == 0 || surface == 16) {
		vec2 grain_uv = vec2(UV.x*12.0, UV.y*0.86);
		float warp = noise2(grain_uv+0.18*noise2(grain_uv*2.8));
		float fibres = 0.5+0.5*cos(86.0*UV.x + 5.0*warp + sin(2.0*UV.y));
		c *= 0.83 + 0.24*warp + 0.1*far_fade*fibres + 0.055*tooth;
		shine = surface == 16 ? 0.27 : 0.59;
	} else if(surface == 6 || surface == 13) {
		// 错缝青石，沿路程展开。近看方有凿痕，水印随车轮翻起。
		vec2 a = vec2(UV.x/1.23,UV.y/0.73);
		a.x += mod(floor(a.y),2.0)*0.5;
		vec2 cell = floor(a);
		vec2 rim = abs(fract(a)-0.5);
		float joint = min((0.5-rim.x)*1.23,(0.5-rim.y)*0.73)+tooth*0.011;
		float v = noise2(p*0.53);
		float wet = smoothstep(0.56,0.84,v+0.075*sin(0.38*epoch+p.x*0.6+p.y*0.22));
		c *= 0.83+0.22*hash21(cell)+0.055*tooth+0.10*v;
		c *= mix(1.0,0.55+0.45*smoothstep(0.006,0.019,joint),0.14+0.86*far_fade);
		c += vec3(0.082,0.07,0.053)*far_fade*(1.0-smoothstep(0.0,0.009,abs(joint-0.021)));
		c = mix(c,c*vec3(0.68,0.79,0.85),wet);
		shine = mix(0.81,0.32,wet);
		glint = max(0.0,up.y)*pow(max(0.0,cos(p.x*0.48+1.7*noise2(p*0.31-epoch*0.08)+p.y*0.51)),12.0);
	} else if (surface == 1 || surface == 11) {
		float strata = noise2(p*0.42+vec2(0.0,seed_point.y*0.6));
		float lap = smoothstep(0.18,0.62,strata+tooth*0.09);
		c *= 0.81 + 0.19*lap+0.14*strata + tooth*0.085;
		if(surface == 11) {
			c = mix(c,c*0.73+vec3(0.14,0.19,0.065),smoothstep(0.4,0.9,up.y)*strata);
		}
		shine = 0.9;
	} else if (surface == 2) {
		metal = 0.54;
		shine = 0.31 + 0.09*noise2(p*7.0);
		c *= 0.91+0.17*noise2(p*5.0)+tooth*0.12;
		emissive = 0.065;
	} else if (surface == 3) {
		float flute = 0.5+0.5*cos(UV.x*TAU/0.235);
		float row = smoothstep(0.055,0.19,fract(UV.y/0.33));
		c *= (0.81+0.23*flute)*(0.79+0.21*row);
		shine = 0.43;
	} else if (surface == 4) {
		c *= 0.94+0.1*noise2(p*1.42);
		emissive=0.125;
	} else if (surface == 5) {
		emissive = 0.75 + 0.91*evening + 0.036*sin(5.5*epoch+p.x*4.0);
		c *= 0.95+0.05*noise2(UV*vec2(65.0,11.0));
	} else if(surface == 9) {
		c *= 0.91+0.09*far_fade*sin((UV.x+UV.y)*330.0);
		shine = 0.83;
	} else if(surface == 10) {
		shine = 0.23;
		c *= 0.95+0.09*noise2(p*4.0);
	} else if(surface == 12) {
		c *= 0.94+0.06*noise2(p*2.1);
	} else if(surface == 15) {
		emissive = 0.08+evening*0.21;
		c *= 0.96+0.04*tooth;
	}
	if(!FRONT_FACING) { NORMAL = -NORMAL; }
	vec3 base = clamp(c,vec3(0.0),vec3(1.0));
	if(!OUTPUT_IS_SRGB) { base=pow(base,vec3(2.2)); }
	ALBEDO = base;
	ROUGHNESS = shine;
	METALLIC = metal;
	SPECULAR = 0.36;
	EMISSION = base*(emissive+0.045+0.044*evening)+glint*vec3(0.035,0.076,0.062)*(1.0-0.63*evening);
}
