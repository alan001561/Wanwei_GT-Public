shader_type spatial;
render_mode cull_disabled, shadows_disabled;

uniform float night = 0.0;
uniform bool moving = true;
uniform vec3 shoal : source_color = vec3(0.26,0.78,0.74);
uniform vec3 deep : source_color = vec3(0.06,0.38,0.46);
varying vec2 bay;

void vertex() {
	bay = VERTEX.xz - vec2(-512.0,9984.0);
}

void fragment() {
	float t = moving ? TIME * 0.68 : 0.0;
	float crest = sin(bay.y*3.7 + sin(bay.x*1.4+t) + t);
	float chop = cos(bay.x*2.8 + bay.y*7.0 - t);
	float shallows = exp(-dot(bay,bay)*0.000037);
	float glint = moving ? smoothstep(1.74,2.0,crest+chop) : 0.0;
	ALBEDO = mix(deep,shoal,shallows*0.79+0.08*crest+0.1)
		* mix(vec3(1.0),vec3(0.22,0.36,0.55),night)+glint*0.16;
	NORMAL = normalize(NORMAL + vec3(crest*0.038, chop*0.023,0.0));
	ROUGHNESS = 0.24;
	ALPHA = 0.72+0.06*crest;
}
