shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform float seconds;
uniform float swell;
uniform float dark;
uniform bool simple;
uniform bool shower;
varying float phase;

void vertex(){
	phase=0.;
	if(shower) {
		// 自定义通道依次为相位、池面距、同潮幅度和飞行时间。只落向四个露天浅汀。
		float duration=max(.1,INSTANCE_CUSTOM.a);
		float f=fract(seconds/duration+INSTANCE_CUSTOM.r);
		float distance=INSTANCE_CUSTOM.g-swell*INSTANCE_CUSTOM.b;
		VERTEX.y*=.6+f*4.7;
		VERTEX.y-=distance*f*f;
		VERTEX.x+=.047*sin(seconds*.68+INSTANCE_CUSTOM.r*21.)*f;
		phase=f;
	}
}
void fragment(){
	vec3 tint=shower?vec3(.58,.83,.89):vec3(.98,.71,.35);
	float angle=pow(1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.),2.);
	ALBEDO=tint*(.64+.27*angle);
	EMISSION=tint*(.16+.23*dark+angle*.21+.3*smoothstep(.86,1.,phase));
	ROUGHNESS=simple?.31:.14;
	SPECULAR=.49;
}
