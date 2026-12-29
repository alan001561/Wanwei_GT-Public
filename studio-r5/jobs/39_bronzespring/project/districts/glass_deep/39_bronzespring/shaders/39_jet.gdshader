shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
uniform float rate = 1.;
uniform float heat = .5;
uniform float night = 0.;
void fragment() {
	float streak = sin(UV.x*43.982+sin(8.*UV.y-TIME*4.2)*.36);
	float bands = sin(UV.y*38. - TIME*(7.+6.*rate)+UV.x*6.28);
	float froth = smoothstep(.68,.96,UV.y+.054*bands);
	vec3 spring = mix(vec3(.071,.371,.424),vec3(.294,.601,.517),heat);
	ALBEDO = spring + vec3(.12+.082*streak+.039*bands+.29*froth);
	ROUGHNESS = .149+.238*froth;
	SPECULAR = .352;
	EMISSION = spring*(.233+.218*night);
	ALPHA = clamp(.639+.109*streak+.21*froth,.46,.939);
}
