shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// 高差只有一掌的沟。石底与表层同一实面，避免在狭窄的走廊使用透明叠层。
uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap;
uniform float seconds;
uniform float swell;
uniform float rain;
uniform float dusk;
uniform bool simple;
uniform vec3 origin;
varying vec3 here;

void vertex(){
	here=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz-origin;
	VERTEX.y+=swell*.037+.008*sin(here.x*.83+here.z*1.3+seconds*.86);
}
void fragment(){
	vec2 q=here.xz;
	float t=seconds;
	float roll=sin(q.x*2.35+q.y*4.8+t*1.46+.48*sin(q.x*2.69-t));
	float crosswave=simple?0.:cos(q.x*4.29-q.y*1.92-t*1.15+.21*roll);
	vec3 grain=texture(stone,UV*.87+vec2(.006*roll,.021*crosswave)).rgb;
	float foam=smoothstep(1.58,1.96,roll+crosswave*.78+grain.r*.48+rain*.23);
	vec3 tint=COLOR.rgb*vec3(.39,.69,.78);
	vec3 n=vec3(roll*.051,1.,crosswave*.037);
	NORMAL=normalize((VIEW_MATRIX*vec4(n,0.)).xyz);
	ALBEDO=mix(grain*.31+tint*.34,vec3(.69,.88,.78),foam*.68);
	ROUGHNESS=.22+rain*.17;
	SPECULAR=.39;
	EMISSION=tint*(.056+.19*dusk)+vec3(.19,.51,.58)*foam*.21;
}
