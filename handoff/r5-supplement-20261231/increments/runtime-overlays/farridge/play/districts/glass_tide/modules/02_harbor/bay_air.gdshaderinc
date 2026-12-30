// The maritime haze is thick in hollows and thin on the windward crest.
// Ground, masonry and tree crowns use the same island coordinates.
uniform vec3 bay_air = vec3(.47,.665,.777);
uniform float bay_density = 1.;
uniform vec2 bay_drift = vec2(0.);
float bay_veil(vec3 position,float dist) {
	float low=sin(.022*position.x+.016*position.z+bay_drift.x*.015)*3.95
		+sin(.041*position.z-.012*position.x+bay_drift.y*.027)*2.8;
	float h=position.y+low;
	float bank=.22*exp(-abs(h-15.)*.062)+.13*exp(-abs(h-49.)*.073);
	float mist=1.-exp(-max(dist-82.,0.)*.00228*bay_density);
	float scattering=.81-.13*smoothstep(17.,141.,h);
	return clamp((scattering+bank)*mist,.0,.91);
}
