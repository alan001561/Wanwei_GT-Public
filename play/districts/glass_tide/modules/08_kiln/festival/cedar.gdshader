shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D bark : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cuts : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D varnish : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool textured;
void fragment(){
	vec3 base = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb,vec3(2.2));
	vec2 uv = UV;
	float grain = .06*sin(uv.y*214.+sin(uv.x*25.)*.91);
	float roughness = .77;
	if (textured) {
		vec3 plank=texture(bark,uv).rgb;
		grain+=clamp((dot(plank,vec3(.26,.59,.15))-.32)*1.26,-.31,.37);
		roughness=mix(.35,.88,texture(varnish,uv).r);
		vec2 detail=texture(cuts,uv).rg*2.-1.;
		vec3 tangent=normalize(dFdx(VERTEX)*dFdy(uv.y)-dFdy(VERTEX)*dFdx(uv.y));
		vec3 bitangent=normalize(cross(NORMAL,tangent));
		NORMAL=normalize(NORMAL+.38*(tangent*detail.x+bitangent*detail.y));
	}
	ALBEDO=base*vec3(1.04,1.09,1.13)*(.99+grain);
	ROUGHNESS=roughness;
	SPECULAR=.23;
}
