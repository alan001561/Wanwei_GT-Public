shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float night = 0.0;
uniform bool fine = false;
void fragment() {
	float cap=smoothstep(.0,.21,UV.y);
	float view=abs(dot(NORMAL,VIEW));
	float shade=sin(UV.x*81.68+TIME*.16)*.14+sin(UV.x*43.982-TIME*.093)*.111;
	float scatter=(.58+shade)*cap*(.55+.45*UV.y);
	ALBEDO=mix(vec3(.98,.91,.651),vec3(.36,.67,1.0),night);
	ALPHA=(fine ? .041 : .079)*scatter*smoothstep(.015,.49,view)*(1.0-.63*night);
}
