shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, fog_disabled, shadows_disabled;
uniform float power=0.;
varying vec3 local;
varying vec3 camera;
void vertex(){
	local=VERTEX;
	camera=inverse(MODELVIEW_MATRIX)[3].xyz;
}
void fragment(){
	// Closest approach of the eye ray to the +X optical axis, in lamp metres.
	// The finite envelope includes the faint outer scatter, with no bright end cap.
	vec3 ray=normalize(local-camera);
	float denom=max(.00001,dot(ray.yz,ray.yz));
	float t=max(0.,-dot(ray.yz,camera.yz)/denom);
	vec3 q=camera+t*ray;
	float along=clamp(q.x,0.,118.);
	float width=.71+.086*along;
	float r2=dot(q.yz,q.yz)/(width*width);
	float cross_section=exp(-r2*6.5)+.26*exp(-r2*23.);
	float fade=smoothstep(1.4,5.,q.x)*(1.-smoothstep(41.,117.,q.x));
	fade*=smoothstep(.008,.22,denom)*smoothstep(1.,10.,t);
	fade*=1.-smoothstep(240.,465.,length(camera));
	ALBEDO=vec3(1.,.691,.338);
	ALPHA=power*fade*cross_section*.39/(1.+.034*along);
}
