shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform float offset;

void vertex() {
	vec3 across = normalize(vec3(INV_VIEW_MATRIX[0].x,0.0,INV_VIEW_MATRIX[0].z));
	vec3 up = vec3(0.0,1.0,0.0);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(across,0.0),vec4(up,0.0),
		vec4(cross(across,up),0.0),MODEL_MATRIX[3]);
}
void fragment() {
	float y = 1.0-UV.y;
	float t = offset+TIME*1.54;
	float x = UV.x-0.5-0.085*sin(7.0*y-t)*y;
	float vapor = 0.0;
	for (int i=-1; i<=1; i++) {
		float a = 8.5*y-t*1.45+float(i)*3.2;
		float drift = x-0.152*float(i)-sin(a)*0.052-0.031*cos(4.0*y+t);
		float width = 0.041+0.082*y;
		vapor += exp(-drift*drift/(width*width))*(0.68+0.28*sin(2.3*a));
	}
	ALBEDO = vec3(1.0,0.884,0.724);
	ALPHA = vapor*0.195*smoothstep(0.0,0.13,y)*(1.0-smoothstep(0.15,0.97,y));
}
