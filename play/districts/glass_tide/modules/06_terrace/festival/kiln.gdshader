shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float night : hint_range(0.0, 1.0) = 0.0;
varying vec3 local;
varying vec3 axis;

void vertex() {
	local = VERTEX;
	axis = NORMAL;
}

void fragment() {
	int kind = int(UV2.x + 0.5);
	vec2 st = UV;
	vec3 w = abs(axis);
	vec2 stone = (w.y > max(w.x,w.z)) ? local.xz : (w.z > w.x ? local.xy : local.zy);
	vec3 pores = texture(grain,stone*0.33).rgb - 0.5;
	vec3 moss = texture(grain,stone*0.083).rgb - 0.5;
	vec3 fleck = texture(grain,stone*1.89).rgb - 0.5;
	vec3 color = COLOR.rgb;
	float occlusion = UV2.y;
	float rough = 0.79;
	float metal = 0.0;
	float bump = 0.0;
	vec3 shine = vec3(0.0);
	if (kind == 0) {
		// 砂岩、石灰、背阴青苔。两种粒度让街心大块石与墙上小砖的材质相通。
		color *= 1.0 + pores.r*0.43 + moss.r*0.21 + pores.g*0.24 + fleck.b*0.23;
		color = mix(color,vec3(0.24,0.34,0.21),smoothstep(0.11,0.4,moss.g*0.78+pores.g*0.44+fleck.r*0.43)*0.7);
		rough = 0.79 + pores.r*0.24;
		bump = 0.052*pores.g+0.032*fleck.r+pores.r*0.11;
	} else if (kind == 1 || kind == 2 || kind == 11) {
		vec2 coord = st*vec2(0.22,1.15);
		coord.y += texture(grain,coord*0.33).g*0.113;
		vec3 fib = texture(grain,coord).rgb-0.5;
		float rings = sin((coord.y+fib.r*0.043)*79.0);
		float split = smoothstep(0.88,0.99,rings)*smoothstep(-0.1,0.32,fib.g);
		color *= 1.0+fib.g*0.39+fib.r*0.41+rings*0.043-split*0.18+moss.r*0.18;
		bump = fib.g*0.008+fib.r*0.015+rings*0.0006;
		rough = kind==1 ? 0.65 : 0.54;
		if (kind==11) {
			// 二上二下竹编，横篾和竖篾在交点上轮换。
			vec2 pl = st*vec2(10.0,12.0);
			vec2 cell = floor(pl);
			vec2 pos = abs(fract(pl)-0.5)*2.0;
			float over = step(2.0,mod(cell.x+cell.y,4.0));
			float seam = mix(pos.x,pos.y,over);
			float edge = smoothstep(0.81,1.0,seam);
			float fade = 1.0-smoothstep(0.2,1.15,length(fwidth(pl)));
			color *= 1.0-fade*(edge*0.39+over*0.13+seam*0.08);
			bump += fade*(1.0-seam)*0.006;
		}
	} else if (kind == 3 || kind == 4) {
		float oxide = smoothstep(0.035,0.29,moss.r*0.52+pores.r*0.6+fleck.g*0.24+pores.g*0.23);
		vec3 patina = kind==3 ? vec3(0.45,0.22,0.10) : vec3(0.16,0.41,0.35);
		color = mix(color,patina,oxide*0.79);
		color *= 1.0 + pores.g*0.31+fleck.b*0.27;
		rough = 0.32+oxide*0.35+pores.g*0.19;
		metal = 0.76-oxide*0.44;
		bump = fleck.g*0.006+pores.r*0.023;
	} else if (kind == 5) {
		rough = 0.22 + pores.g*0.16;
		color *= 1.0+pores.r*0.32;
	} else if (kind == 6) {
		float winding = sin(st.x*135.0 + st.y*38.0);
		color *= 0.94 + winding*0.13 + fleck.b*0.23;
		bump = winding*0.0015;
	} else if (kind == 8 || kind == 9) {
		float flicker = 0.94+0.06*sin(TIME*4.1+local.x+local.z);
		shine = vec3(1.0,0.38,0.058)*color.r*flicker*(0.27+night*0.55);
		if (kind==9) {
			shine *= vec3(1.9,0.94,0.36);
		}
	} else {
		color *= 1.0+pores.g*0.25+fleck.g*0.12;
		rough = kind==10 ? 0.41 : 0.89;
	}
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 tx = cross(dy,NORMAL);
	vec3 ty = cross(NORMAL,dx);
	float det = dot(dx,tx);
	vec3 grad = sign(det)*(dFdx(bump)*tx+dFdy(bump)*ty)/max(abs(det),0.000001);
	NORMAL = normalize(NORMAL-grad/(1.0+length(grad)*2.1));
	color *= occlusion * 0.87;
	ALBEDO = OUTPUT_IS_SRGB ? color : pow(max(color,vec3(0.0)),vec3(2.2));
	EMISSION = shine;
	ROUGHNESS = clamp(rough,0.18,1.0);
	METALLIC = metal;
}
