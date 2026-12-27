shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D face : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool textured;
varying vec3 pos;
varying vec3 up;
void vertex() {
	pos=VERTEX;
	up=NORMAL;
}
void fragment() {
	vec3 n=normalize(up);
	vec3 weight=pow(abs(n),vec3(4.));
	weight/=max(.01,dot(weight,vec3(1.)));
	vec3 p=pos*.109;
	float strata=pos.y*.78+sin(p.x*.86)*1.3+sin(p.z*1.73);
	float band=smoothstep(.74,.97,cos(strata*2.41));
	float ash=.82+.13*cos(strata);
	vec3 etched=vec3(0.);
	if(textured){
		vec3 stone=texture(face,p.zy).rgb*weight.x+texture(face,p.xz).rgb*weight.y+texture(face,p.xy).rgb*weight.z;
		ash+=clamp(dot(stone,vec3(.32,.5,.18))-.41,-.34,.43);
		etched=(texture(normal_map,p.zy).bgr*2.-1.)*weight.x+
			(texture(normal_map,p.xz).rbg*2.-1.)*weight.y+(texture(normal_map,p.xy).rgb*2.-1.)*weight.z;
		etched-=n*dot(etched,n);
	}
	float fade=1.-smoothstep(212.,255.,max(abs(pos.x),abs(pos.z)));
	vec3 tint=OUTPUT_IS_SRGB?COLOR.rgb:pow(COLOR.rgb,vec3(2.2));
	ALBEDO=mix(tint,tint*ash+vec3(.105,.048,.014)*band*(1.-n.y*.78),fade);
	NORMAL=normalize(mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX)*(n+.32*etched*fade));
	ROUGHNESS=.81-.09*band;
	SPECULAR=.24;
}
