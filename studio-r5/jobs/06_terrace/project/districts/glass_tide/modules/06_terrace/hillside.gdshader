shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D grove : repeat_disable, filter_linear_mipmap;
uniform int kind = 0;
uniform float night = 0.0;
uniform bool thin = false;
varying vec3 pos;
varying vec3 face;

void vertex() {
	pos = VERTEX;
	face = abs(NORMAL);
}

// 竹叶细影以米为单位；主影由实际枝簇的投影控制，远处只留柔影。
float blade(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p)-0.5;
	f.y += 0.31*sin(dot(cell,vec2(5.37,1.31)))*f.x + 0.26*f.x*f.x;
	float edge = abs(f.y) - 0.15*max(0.0,1.0-4.15*f.x*f.x);
	return 1.0-smoothstep(-0.03,0.086,edge);
}

float shade_at(vec2 p, float near_fade) {
	float shadow = texture(grove,p/512.0+0.5).r;
	float strength = 0.125;
	if (!thin && near_fade>0.0 && shadow>0.001) {
		float phase = TIME*1.35 + dot(p,vec2(0.28,0.15));
		p += sin(phase)*vec2(0.11,0.068);
		vec2 cut = vec2(p.x*0.82+p.y*0.56,p.y*0.82-p.x*0.56);
		strength += near_fade*(blade(cut*vec2(1.15,1.91))*0.19+blade(cut.yx*vec2(1.6,2.0))*0.086-0.05);
	}
	return shadow*strength*(1.0-0.78*night);
}

void fragment() {
	float nearby = 1.0-smoothstep(19.0,64.0,length(VERTEX));
	vec2 st = (face.y>max(face.x,face.z)) ? pos.xz : (face.x>face.z ? pos.zy : pos.xy);
	vec3 grit = texture(grain,st*0.41).rgb-0.5;
	vec3 paint = COLOR.rgb;
	float rough = 0.85;
	if (kind==1 && UV.y>5.5) {
		bool boards = UV.y>7.5 && UV.y<9.5;
		bool stream = UV.y>9.5;
		float across = UV.y-(boards ? 8.5 : (stream ? 10.5 : 6.5));
		float margin = smoothstep(0.305,0.5,abs(across)+grit.g*0.107);
		float treads = 1.0-smoothstep(0.045,0.192,abs(abs(across)-0.177+grit.g*0.044));
		if (boards) {
			float slat = UV.x*2.25;
			float line = smoothstep(0.435,0.50,abs(fract(slat)-0.5));
			float ray = sin(27.1*UV.x+grit.r*4.75+across*3.4);
			float seam = line*(1.0-smoothstep(0.09,0.51,fwidth(slat)));
			paint *= 0.99+ray*0.057*nearby+grit.b*0.22-0.34*seam;
			rough = 0.59+0.12*grit.b;
		} else {
			float pebble = smoothstep(0.13,0.33,grit.b+0.22*grit.r);
			paint = mix(paint,vec3(0.31,0.39,0.23),margin*(stream ? 0.46 : 0.58));
			paint *= 0.99+grit.g*0.35+0.23*pebble*nearby-0.12*treads;
			rough = (stream ? 0.58 : 0.84)-0.11*treads;
		}
	} else if (kind==2 && UV.y>3.5) {
		// 沿田坎排错缝石，冠部干暖，墙脚湿冷。
		float h = UV.y-4.0;
		float row = pos.y*4.24 + grit.g*0.16;
		vec2 wall = vec2(UV.x*1.53+floor(row)*0.48+grit.r*0.18,row);
		vec2 seam = abs(fract(wall)-0.5);
		float joint = smoothstep(0.411,0.5,max(seam.x,seam.y));
		float moss = smoothstep(0.01,0.31,grit.g+0.15*h);
		paint = mix(paint,vec3(0.28,0.39,0.18),0.55*moss);
		paint *= 1.14-0.36*h + (grit.r*0.47-joint*0.33)*nearby;
		rough = 0.86-0.39*h;
	} else if (kind==2 && paint.r>paint.g*1.17) {
		// 轮辋、瓦下旧梁、压边木。
		paint *= 1.0+grit.g*0.25+grit.b*0.24;
		rough = 0.68;
	} else {
		paint *= 1.0 + grit.r*0.26 + grit.g*0.28;
	}
	if (kind!=2 || face.y>0.55) {
		float dapple = shade_at(pos.xz,nearby);
		paint *= vec3(1.0)-vec3(1.06,0.91,0.72)*dapple;
	}
	// 保留接入边界原始地表着色，内部四块不分格过渡。
	if (kind==0) {
		float edge = smoothstep(248.0,256.0,max(abs(pos.x),abs(pos.z)));
		paint = mix(paint,COLOR.rgb,edge);
		rough = mix(rough,0.89,edge);
	}
	ALBEDO = OUTPUT_IS_SRGB ? paint : pow(max(paint,vec3(0.0)),vec3(2.2));
	ROUGHNESS = rough;
}
