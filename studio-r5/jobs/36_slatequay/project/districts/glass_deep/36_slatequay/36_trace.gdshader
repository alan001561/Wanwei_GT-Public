shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;
uniform float freshness = 1.0;
uniform float side = 1.0;
uniform bool splash = false;
uniform float mark_seed = 0.;
void fragment() {
	vec2 q=(UV-.5)*2.;
	q.x*=side;
	if(splash){
		float travel=1.-freshness;
		float ring=1.-smoothstep(.019,.111,abs(length(q)-travel*.80));
		ALBEDO=vec3(.57,.754,.748);
		ALPHA=ring*freshness*.75;
	} else {
		float toe=length((q-vec2(.014,-.362))*vec2(1.34,1.93));
		float heel=length((q-vec2(-.07,.491))*vec2(1.767,2.82));
		float bridge=length((q-vec2(-.261,.092))*vec2(2.79,2.41));
		float weight=1.-smoothstep(.74,.99,min(min(toe,heel),bridge));
		float erosion=sin(q.x*61.+mark_seed*22.)*cos(q.y*47.+q.x*23.-mark_seed*56.);
		float sole=.66+.154*sin(q.y*57.-q.x*6.)+.10*sin(q.y*41.+q.x*16.)+.09*erosion;
		float edge=smoothstep(.18,.47,freshness+.14*erosion+.09*sin(q.x*23.+q.y*41.));
		ALBEDO=vec3(.061,.112,.127);
		ALPHA=weight*sole*freshness*.76*(.28+.72*edge);
	}
}
