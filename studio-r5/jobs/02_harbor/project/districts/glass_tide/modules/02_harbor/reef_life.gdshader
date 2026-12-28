shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform float night : hint_range(0.0,1.0);
varying vec3 site;
varying float attachment;

void vertex() {
	// Each colony collapses to its own contact point, not the batch centre.
	vec3 root = vec3(UV.x, UV2.x, UV.y);
	float distance_m = length((MODELVIEW_MATRIX * vec4(root,1.0)).xyz);
	float growth = 1.0 - smoothstep(31.0,54.0,distance_m);
	site = VERTEX;
	attachment = UV2.y;
	VERTEX = mix(root,VERTEX,growth);
}

void fragment() {
	float streak = 0.93 + 0.07 * sin(dot(site,vec3(53.0,108.0,31.0)));
	float wet = 1.0 - smoothstep(0.05,0.86,site.y);
	float rim = pow(1.0 - clamp(abs(dot(VIEW,NORMAL)),0.0,1.0),3.0);
	vec3 enamel = COLOR.rgb * streak * (0.7 + 0.3 * attachment);
	enamel += vec3(0.07,0.13,0.15) * rim * wet * attachment;
	ALBEDO = enamel * mix(vec3(1.0),vec3(0.56,0.74,0.92),night);
	ROUGHNESS = max(0.18,COLOR.a - 0.17 * wet);
}
