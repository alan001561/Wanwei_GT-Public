shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;
uniform float night;
varying float stain;
varying float distance_m;
void vertex(){
	vec2 at=MODEL_MATRIX[3].xz;
	distance_m=length(MODELVIEW_MATRIX[3].xyz);
	stain=fract(sin(dot(floor(at*3.),vec2(.197,1.731)))*176.13);
	if(UV2.x>.5){
		float grow=1.-smoothstep(31.,69.,distance_m);
		VERTEX.y*=grow;
		VERTEX.x+=.025*UV2.y*sin(TIME*2.1+dot(at,vec2(.37,.42)))*grow;
	}
}
void fragment(){
	vec3 tint=COLOR.rgb;
	vec3 up=mat3(VIEW_MATRIX)*vec3(0.,1.,0.);
	if(UV2.x>.5){
		tint*=vec3(.76,.78,.70)*(.32+.71*UV2.y)*(.76+.28*stain);
		NORMAL=normalize(mix(NORMAL,up,.78));
	}else{
		tint*=vec3(.63,.64,.69)*(.68+.38*stain);
		tint=mix(tint,vec3(.145,.227,.245),smoothstep(94.,878.,distance_m)*.59);
		NORMAL=normalize(mix(NORMAL,up,.28));
	}
	ALBEDO=tint*mix(vec3(1.),vec3(.55,.72,.91),night);
	ROUGHNESS=.93;
}
