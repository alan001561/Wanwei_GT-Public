shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 tint : source_color = vec4(.76,.91,.86,1.);
uniform float strength = .54;
uniform float phase = .0;
uniform float night = .0;
uniform float fire = .0;
uniform float curtain = .0;
uniform float drift = .05;

float hash21(vec2 p) {
	p = fract(p * vec2(.1031,.1039));
	p += dot(p,p.yx + 33.33);
	return fract(p.x*p.y*41.19);
}
float cloudy(vec2 uv) {
	vec2 i = floor(uv);
	vec2 f = fract(uv);
	f = f*f*(3.-2.*f);
	return mix(mix(hash21(i),hash21(i+vec2(1.,0.)),f.x),
		mix(hash21(i+vec2(0.,1.)),hash21(i+1.),f.x),f.y);
}
void vertex() {
	float d = 1.-UV.y;
	VERTEX.x += drift*d*d*(.55+.52*sin(phase+TIME*.9+d*3.));
	VERTEX.z += .64*drift*d*sin(phase*.61+TIME*.62-d*2.6);
}
void fragment() {
	float t = TIME*mix(.343,2.13,fire) + phase;
	vec2 p = vec2(UV.x*2.-1.,1.-UV.y);
	float swirl = sin(p.y*6.4-t*1.8+phase)*.16*p.y;
	float width = mix(.55+p.y*.5,.938-p.y*.758,fire);
	float k = cloudy(vec2(p.x*2.6+swirl,p.y*3.6-t));
	float detail = cloudy(vec2(p.x*5.1+t*.21,p.y*6.7-t*1.48)+k*.75);
	float body = 1.-smoothstep(.23,1.,abs(p.x+swirl+(k-.5)*.45)/max(.11,width));
	float stem = smoothstep(.0,.116,p.y)*(1.-smoothstep(.33,.99,p.y+.11*(detail-.5)));
	float shape = body*stem*(.12+.58*k+.32*detail);
	float shaft = (1.-smoothstep(.35,1.,abs(p.x)))*sin(3.14159*p.y)*(.68+.25*k);
	ALBEDO = mix(tint.rgb*(1.-.44*night),mix(vec3(1.,.136,.022),vec3(1.,.82,.217),k*body),fire);
	ALPHA = clamp(mix(shape,shaft,curtain)*strength,0.,.94);
}
