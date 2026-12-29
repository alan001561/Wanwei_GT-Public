shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, unshaded, shadows_disabled;

uniform sampler2D fleck : source_color, repeat_enable, filter_linear_mipmap;
varying vec3 wp;

void vertex(){
	wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	vec2 r=UV*2.-1.;
	float edge=length(r);
	float irregular=texture(fleck,wp.xz*.58).g;
	float ink=1.-smoothstep(.22,.91+irregular*.12,edge);
	ALBEDO=COLOR.rgb;
	ALPHA=ink*COLOR.a*(.81+.19*irregular);
}
