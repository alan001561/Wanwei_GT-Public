shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 pigment : source_color;
uniform vec4 vein : source_color;
uniform float ripe : hint_range(0.0,1.0);
uniform float night : hint_range(0.0,1.0);
uniform bool simple;
uniform int kind;
varying float sway;
varying float sun;

void vertex() {
	vec3 origin=MODEL_MATRIX[3].xyz;
	float phase=dot(origin.xz,vec2(.53,.78));
	sway=.68*sin(phase+TIME*1.48)+.29*cos(.67*phase-TIME*2.17);
	float lever=VERTEX.y*VERTEX.y;
	float wind=lever*(simple ? .031 : .069);
	VERTEX.x+=wind*sway;
	VERTEX.z+=wind*.57*sin(.54*phase+TIME*1.49);
	sun=1.0-smoothstep(13.0,32.0,length(origin.xz-vec2(-8182.0,-4135.0)));
}
void fragment() {
	float back=FRONT_FACING ? 0.0 : 1.0;
	if (!FRONT_FACING) { NORMAL=-NORMAL; }
	float rib=kind==0 ? 1.0-smoothstep(.014,.068,abs(UV.x-.5)) : 0.0;
	float grain=kind==0 ? .032*sin(72.0*UV.x+3.6*UV.y) : 0.0;
	vec3 hue=mix(pigment.rgb,vein.rgb,clamp(ripe+.053*sway+grain+.117*rib,0.0,1.0));
	float gleam=.72+sun*.39*(1.0-night)+.065*sway;
	vec3 surface=hue*COLOR.rgb*(gleam+.17*rib);
	ALBEDO=surface;
	ROUGHNESS=kind==1 ? .61 : .84;
	// 叶背透光用背向法线与边缘补光近似，避免依赖屏幕空间次表面散射。
	float rim=pow(1.0-abs(dot(NORMAL,VIEW)),2.0);
	EMISSION=surface*(.21+(.12+.28*back+.13*rim)*(1.0-night)+sun*.16);
}
