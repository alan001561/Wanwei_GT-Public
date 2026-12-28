shader_type spatial;
render_mode depth_draw_never;
varying vec2 pos;
void vertex() {
	pos = VERTEX.xz;
}
void fragment() {
	float wave = sin(pos.x*0.86 + 2.0*cos(pos.y*0.78+TIME) + TIME);
	float crest = smoothstep(0.9,1.0,wave) * smoothstep(0.64,1.0,cos(pos.y*6.7+TIME));
	float inlet = smoothstep(0.0,170.0,length(pos-vec2(0.0,-80.0)));
	ALBEDO = mix(vec3(0.08,0.57,0.49),vec3(0.01,0.19,0.28),inlet)+vec3(0.32)*crest;
	ALPHA = 0.69+0.29*inlet;
	ROUGHNESS = 0.26;
}
