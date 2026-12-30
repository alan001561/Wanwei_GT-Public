shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;
#include "bay_air.gdshaderinc"
uniform float night=0.;
uniform bool winter_low=false;
varying vec3 spot;
varying vec3 leaf;
varying float depth;
void vertex() {
	vec4 seed=INSTANCE_CUSTOM;
	float t=clamp(VERTEX.y,0.,1.);
	float trunk=UV.x;
	float bend=seed.z-.5;
	VERTEX.x+=bend*.112*t*t;
	VERTEX.z+=sin(seed.w*21.)*.04*t*t;
	if (!winter_low) {
		float wave=sin(TIME*1.68+seed.w*42.);
		VERTEX.x+=t*t*.006*wave;
	}
	spot=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec3 cold=mix(vec3(.028,.112,.118),vec3(.079,.209,.175),seed.x);
	vec3 fresh=mix(vec3(.09,.204,.111),vec3(.31,.424,.166),seed.y);
	vec3 foliage=mix(cold,fresh,seed.z*seed.z*.88);
	foliage=mix(foliage,vec3(.45,.255,.091),smoothstep(.965,1.,seed.y)*.75);
	leaf=mix(foliage,vec3(.132,.091,.063),trunk)*(.48+.72*UV.y)*(.76+.47*t);
	depth=bay_veil(spot,length((MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz));
}
void fragment(){
	vec3 shade=leaf*mix(vec3(1.),vec3(.55,.72,.92),night);
	ALBEDO=shade*(1.-depth);
	ROUGHNESS=1.;
	EMISSION=bay_air*depth+shade*.051*(1.-depth);
}
