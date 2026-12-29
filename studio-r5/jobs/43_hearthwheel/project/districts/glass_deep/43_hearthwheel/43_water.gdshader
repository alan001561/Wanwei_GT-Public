shader_type spatial;
render_mode cull_disabled, blend_mix, depth_prepass_alpha, diffuse_burley;
uniform float clock43;
uniform float flow;
uniform float dusk;
uniform float wet;
varying vec3 point;

void vertex() {
	point=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	if (UV2.x<0.5) {
		VERTEX.y += 0.039*sin(point.z*2.6+point.x*0.53+clock43*1.61)+0.018*cos(point.x*3.41-clock43*2.15);
	}
}

void fragment() {
	float drop = step(0.5,UV2.x);
	float t = clock43*(0.32+0.68*flow);
	float a = sin(UV.x*4.7+cos(UV.y*1.2-t*2.4)*0.73);
	float b = sin(UV.y*6.73-t*5.16+sin(UV.x*4.31+t)*1.06);
	float silk = smoothstep(0.46,1.0,sin(UV.x*27.4+sin(UV.y+t*7.1)*0.39)+0.17*b);
	float fleck = smoothstep(1.32,1.87,a+b);
	float foam = max(fleck*0.84,silk*drop*0.72);
	vec3 c = mix(vec3(0.037,0.167,0.161),vec3(0.123,0.339,0.327),0.49+0.17*a+0.21*b);
	ALBEDO = mix(c,vec3(0.51,0.79,0.72),foam)*(1.0-0.28*dusk);
	NORMAL = normalize(NORMAL+vec3(a*0.069,b*0.073,sin(a+b)*0.092));
	ROUGHNESS = 0.19+foam*0.27;
	EMISSION = c*0.21+vec3(0.035,0.099,0.096)*foam;
	ALPHA = mix(0.86,0.61+0.21*silk,drop)*mix(1.0,flow,step(1.5,UV2.x));
}
