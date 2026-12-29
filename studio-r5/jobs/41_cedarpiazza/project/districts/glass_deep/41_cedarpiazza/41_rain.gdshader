shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 focus;
uniform vec4 roofs[12];
varying float opacity;
void vertex() {
	vec3 box = vec3(18.,11.,18.);
	float speed = 8.9 + COLOR.x * 3.4;
	vec3 fall = vec3(1.42+COLOR.y*.54,-speed,.48);
	vec3 shift = vec3(9.,.03,9.);
	vec3 base = mod(VERTEX + fall * TIME - focus + shift, box) - shift;
	vec3 local = base + focus;
	float clear = 1.;
	for(int j=0; j<12; j++){
		vec2 d = abs(local.xz - roofs[j].xy);
		if(all(lessThanEqual(d,roofs[j].zw)))clear = 0.;
	}
	vec3 side = normalize(INV_VIEW_MATRIX[0].xyz);
	VERTEX = base - fall * UV.y * (.011+COLOR.b*.011) + side * UV.x * (.0028+COLOR.g*.002);
	opacity = clear * (.091+COLOR.g*.19) * smoothstep(.01,.63,base.y) * (1.-smoothstep(6.,9.,length(base.xz))) * smoothstep(.73,2.35,length(base));
}
void fragment(){
	ALBEDO = vec3(.63,.81,.89);
	ALPHA = opacity * (1.-abs(UV.x)) * (1.-UV.y*.86);
}
