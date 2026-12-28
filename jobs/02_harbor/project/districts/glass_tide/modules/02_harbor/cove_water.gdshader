shader_type spatial;
render_mode blend_mix, cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://districts/glass_tide/modules/02_harbor/backwash.gdshaderinc"

uniform float night : hint_range(0.0, 1.0);
uniform bool low_detail;
varying vec2 port;
varying float elevation;
uniform bool river_only = false;

void vertex() {
	port = VERTEX.xz;
	elevation = VERTEX.y;
}

void fragment() {
	float depth = UV.x;
	float pixel = clamp(fwidth(depth),0.002,0.055);
	if (depth <= 0.0 || (river_only && elevation < 0.025)) { discard; }
	float swell = sin(dot(port,vec2(0.63,0.34)) + TIME * 0.94);
	float chop = cos(dot(port,vec2(0.85,-1.72)) - TIME * 1.56);
	float ripples = low_detail ? 0.0 : sin(port.x * 4.6 + swell + chop + TIME * 1.8);
	float wave = 0.55 * swell + 0.29 * chop + 0.16 * ripples;
	vec3 sand = mix(vec3(0.21,0.68,0.55),vec3(0.075,0.39,0.36),UV.y);
	vec3 color = mix(sand,vec3(0.019,0.326,0.355),smoothstep(0.0,2.8,depth));
	color = mix(color,vec3(0.008,0.078,0.152),smoothstep(2.2,10.0,depth));
	float crest = depth + 0.19 * wave;
	float foam = (1.0 - smoothstep(0.08,0.32,crest)) * (0.68 + 0.24 * chop);
	foam += (1.0 - smoothstep(0.025,0.086,abs(crest - 0.53))) * max(0.0,ripples) * 0.55;
	if (!low_detail && depth < 0.47) {
		float pulse = backwash(port,TIME);
		float reach = smoothstep(0.0,0.28,pulse) * (1.0 - smoothstep(0.17,0.47,depth));
		float lace = 1.0 - smoothstep(0.012,0.038 + pixel,abs(depth - 0.20*(1.0-pulse) + 0.021*chop));
		foam = mix(foam,0.19*foam + lace*(0.44 + 0.29*ripples),reach);
	}
	foam = clamp(foam,0.0,1.0);
	float glitter = smoothstep(0.69,0.98,wave);
	ALBEDO = mix(color * (1.0 + wave * 0.1),vec3(0.79,0.98,0.89),foam) * mix(vec3(1.0),vec3(0.28,0.48,0.69),night);
	EMISSION = vec3(0.32,0.74,0.77) * (glitter * 0.42 + night * foam * 0.24);
	ROUGHNESS = 0.21 + 0.32 * foam + 0.065 * chop;
	ALPHA = smoothstep(0.0,pixel+0.012,depth) * clamp(0.32 + 0.59 * smoothstep(0.0,5.0,depth) + foam * 0.49,0.0,0.97);
}
