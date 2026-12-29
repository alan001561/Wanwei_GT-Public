shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D body_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D micro_tex : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float rain : hint_range(0.0,1.0) = 0.0;
uniform float dusk : hint_range(0.0,1.0) = 0.0;
uniform bool simple = false;
uniform float reunion : hint_range(0.0,1.0) = 0.0;
uniform float lantern_flame : hint_range(0.0,1.0) = 1.0;
varying vec3 pos_m;
varying vec3 n_m;
varying float kind;
varying float patina;

void vertex() {
	kind = UV2.x;
	patina = UV2.y;
	pos_m = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	n_m = normalize(MODEL_NORMAL_MATRIX*NORMAL);
	if (abs(kind-12.0)<0.1) {
		float swing = sin(pos_m.z*2.0+pos_m.x+TIME*1.74);
		VERTEX.x += max(VERTEX.y,0.0)*0.036*swing;
	}
	if (kind>14.9 && VERTEX.y<0.0) {
		VERTEX.z += 0.042 * min(-VERTEX.y,1.7) * sin(TIME*2.3+pos_m.x*2.2+VERTEX.y*4.0);
	}
}

void fragment() {
	float k = floor(kind+0.5);
	vec2 coord = UV;
	if(k==13.0) {
		coord += vec2(TIME*.13, sin(TIME*.47+pos_m.y*.37)*.067);
	}
	vec2 cell = vec2(mod(k,4.0), floor(k/4.0)) * .25;
	vec2 texel = cell + vec2(0.0078125) + fract(coord)*0.234375;
	vec2 dx = dFdx(coord);
	vec2 dy = dFdy(coord);
	vec2 gx = clamp(dx*.234375, vec2(-.0044), vec2(.0044));
	vec2 gy = clamp(dy*.234375, vec2(-.0044), vec2(.0044));
	vec3 albedo = textureGrad(body_tex,texel,gx,gy).rgb;
	vec4 detail = textureGrad(micro_tex,texel,gx,gy);
	vec3 n = normalize(n_m);
	vec3 vn = normalize(NORMAL);
	if (!FRONT_FACING) {
		vn *= -1.0;
		n *= -1.0;
	}
	vec3 px=dFdx(VERTEX);
	vec3 py=dFdy(VERTEX);
	vec3 tangent = px*dy.y-py*dx.y;
	vec3 bitangent = py*dx.x-px*dy.x;
	float det = dx.x*dy.y-dx.y*dy.x;
	float fog_lod = smoothstep(19.0,85.0,length(VERTEX));
	if(!simple && abs(det)>0.0000000003 && length(tangent)>.0000001 && length(bitangent)>.0000001) {
		vec2 dev = (detail.rg*2.0-1.0)*sign(det);
		vn=normalize(vn+(normalize(tangent)*dev.x-normalize(bitangent)*dev.y)*(1.0-fog_lod));
	}
	NORMAL=vn;
	// 迎雨面、水沟和随机潮线。墙脚水痕绝不抬高整幅曝光。
	float streak=sin(pos_m.x*1.234+pos_m.z*.812+detail.a*.653)*.22+detail.a*.78;
	float damp=rain*smoothstep(.026,.88,max(0.0,n.y)+streak*.58);
	if(k==4.0||k==6.0) {
		float sill = 1.0-smoothstep(.02,.56,mod(pos_m.y+228.021,4.2));
		damp=max(damp,sill*.32*streak);
	}
	if(k==13.0) damp=1.0;
	if(k==9.0 || k==10.0) damp=0.0;
	float rough = mix(detail.b,.62,fog_lod*.55);
	ROUGHNESS = clamp(rough*(1.0-.53*damp),.114,.97);
	METALLIC = k==8.0 ? .62 : 0.0;
	SPECULAR = k==8.0 ? .52 : .32;
	ALBEDO=albedo*clamp(patina,.36,1.57)*(1.0-.204*damp);
	if(k==9.0) {
		float pulse=1.0+sin(TIME*3.2+pos_m.x*.613+pos_m.z)*.045;
		ALBEDO *= mix(vec3(.58,.37,.32),vec3(1.0),lantern_flame);
		EMISSION = albedo*vec3(1.0,.769,.548)*pulse*(.47+1.19*dusk+.296*reunion)*lantern_flame;
	} else if(k==13.0) {
		EMISSION=albedo*.19;
		ROUGHNESS=.17;
	} else if(k==8.0) {
		EMISSION=albedo*.038*dusk;
	}
}
