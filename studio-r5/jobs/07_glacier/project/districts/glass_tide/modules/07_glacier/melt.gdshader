shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_opaque, diffuse_burley;

uniform bool reduced = false;
uniform bool glacier = false;
uniform float night : hint_range(0.0,1.0) = 0.0;
varying vec3 basin;
varying float upward;

void vertex() {
	basin = VERTEX + vec3(0.0,0.0,9728.0);
	upward = abs(NORMAL.y);
}

void fragment() {
	vec3 p = basin;
	float dist = length(VERTEX);
	float rim = pow(1.0-clamp(abs(dot(NORMAL,VIEW)),0.0,1.0),2.0);
	float near_mix = 1.0-smoothstep(26.0,132.0,dist);
	vec3 dye = COLOR.rgb;
	float frost = 0.0;
	float opacity = 0.78;
	float gloss = 0.24;
	if (glacier) {
		// 冰层压力线横切分叉；折角含气发白，晶腹保留青碧。
		float seam = 1.13*p.y + 0.29*p.x - 0.24*p.z + 0.94*sin(p.z*0.46+p.x*0.25);
		float grain = 0.5 + 0.5*sin(seam);
		float depth = 0.34 + 0.22*sin(p.y*0.19+p.x*0.17) + 0.31*grain;
		frost = rim*0.42 + 0.18*grain + 0.14*upward;
		if (!reduced && dist < 132.0) {
			frost += 0.16*near_mix*smoothstep(0.86,1.0,sin(seam*5.0+p.x));
		}
		dye = mix(vec3(0.055,0.32,0.46),dye,depth);
		opacity = 0.58 + 0.22*depth + 0.13*rim;
		gloss = 0.21 + 0.21*frost;
	} else if (p.z>15.0 && p.z<29.0 && p.y>0.035 && upward<0.8) {
		float phase = p.z*1.17 - TIME*0.80 + 0.84*sin(p.y*3.8+p.x);
		float curl = sin(phase)*0.14 + 0.09*cos(phase*2.28+TIME*0.62);
		float veil = 1.0-smoothstep(0.04,0.48,abs(p.y-0.41-curl));
		opacity = veil*(1.0-smoothstep(2.0,5.94,abs(p.z-22.0))) *
			smoothstep(0.05,0.23,p.y)*near_mix*(reduced ? 0.072 : 0.14);
		dye = mix(vec3(0.36,0.68,0.77),vec3(0.70,0.88,0.90),veil);
		gloss = 0.95;
	} else if (p.z < -115.0 && upward < 0.82 && p.y > 0.06) {
		// 竖向流束；相位往下走。大股流束不依赖近处附加线网。
		float flow = p.x*1.16 + 0.43*sin(0.125*p.y+p.x*0.45);
		float curl = sin(flow*1.91+0.8*sin(0.22*p.y + TIME*2.2));
		float run = sin(0.56*p.y + TIME*5.5 + 1.8*sin(flow));
		float jet = smoothstep(-0.85,0.84,sin(flow)+0.24*curl);
		float impact = 1.0-smoothstep(0.6,16.0,p.y);
		frost = 0.26*jet + 0.18*jet*run + 0.46*impact;
		if (!reduced && dist < 132.0) {
			frost += near_mix*0.28*smoothstep(0.70,1.0,sin(flow*5.82+run*0.7));
		}
		dye = mix(vec3(0.075,0.39,0.52),dye,0.40+0.56*jet);
		opacity = 0.55 + 0.31*jet + 0.10*impact;
		gloss = 0.35;
	} else {
		float swell = 0.5 + 0.5*sin(p.z*0.97 - TIME*1.72 + 1.34*sin(0.52*p.x+p.z*0.1));
		float shade = (1.0-smoothstep(2.1,5.3,abs(p.z-22.0))) *
			(1.0-smoothstep(10.0,17.0,abs(p.x-6.0)));
		dye *= vec3(0.8,0.88,0.93) + 0.12*swell - 0.22*shade;
		frost = 0.22*rim + 0.09*smoothstep(0.86,1.0,swell);
		opacity = 0.73 + 0.14*rim;
	}
	vec3 water = mix(dye,vec3(0.82,0.96,0.99),clamp(frost,0.0,0.92));
	ALBEDO = OUTPUT_IS_SRGB ? water : pow(water,vec3(2.2));
	ALPHA = opacity;
	ROUGHNESS = gloss;
	SPECULAR = 0.43;
	EMISSION = ALBEDO * (0.024+0.073*rim) * mix(1.0,0.4,night);
}
