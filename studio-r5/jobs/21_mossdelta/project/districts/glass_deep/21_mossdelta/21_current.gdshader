shader_type spatial;
render_mode cull_disabled, depth_draw_never, specular_schlick_ggx;

uniform float dusk=0.;
uniform bool low=false;
uniform float flood=0.;
uniform bool falls=false;
varying float depth;
varying vec3 local;
void vertex(){
	local=VERTEX;
	depth=UV2.x+.39*flood;
	if(!falls){VERTEX.y+=.39*flood;}
}
void fragment(){
	float t=TIME;
	vec2 flow=UV;
	// UV 纵向随支流向南增大，湿季加速，回水外缘减速。
	float south=flow.y-t*(.83+.18*flood);
	float eddy=flow.y+t*.32+sin(flow.x*1.33-t*.5)*.61;
	flow.y=south;
	float lane=flow.x*2.66+sin(flow.y*1.4+flow.x*.75)*.65;
	float streak=sin(lane+sin(flow.y*2.7)*.41);
	float braid=sin(flow.y*4.35+2.91*sin(lane*.86-t*.31))+sin(2.*lane+flow.y*1.32);
	// 混合两个起伏值，避免长时间运行后滩线附近累积相位拉伸。
	float curl=sin(eddy*4.35+2.91*sin(lane*.86+t*.31))+sin(2.*lane+eddy*1.32);
	if(!falls){braid=mix(braid,curl,UV2.y);}
	float light=smoothstep(1.44,1.98,braid);
	if(!low){
		light+=.29*smoothstep(.91,.998,sin(lane*5.2+flow.y*4.03))*smoothstep(.13,.87,streak);
	}
	if(falls){
		float lace=sin(UV.x*6.+sin(UV.y*.86-t*3.1)*.71);
		float rush=sin(UV.y*1.1-t*9.8+UV.x*5.1);
		vec3 ice=mix(vec3(.24,.57,.62),vec3(.85,1.,.92),.5+.29*lace+.19*rush);
		ALBEDO=ice;
		EMISSION=ice*(.40+.13*dusk);
		ALPHA=(.665+.16*lace+.09*rush)*smoothstep(0.,.19,UV2.y)*smoothstep(0.,.19,1.-UV2.y);
		ROUGHNESS=.31;
	}else{
		if(depth<-.002){discard;}
		float deep=smoothstep(.14,1.62,depth);
		float edge=(1.-smoothstep(.008,.13,depth))*(.64+.26*streak);
		vec3 water=mix(vec3(.102,.557,.459),vec3(.018,.132,.191),deep);
		vec3 foam=vec3(.76,.98,.855)*(edge+.31*light);
		vec3 norm=normalize(NORMAL+vec3(.095*streak,0.,.056*braid));
		float fresnel=pow(1.-clamp(dot(norm,VIEW),0.,1.),3.);
		NORMAL=norm;
		ALBEDO=water+foam+.092*fresnel;
		EMISSION=water*(.13+.10*dusk)+foam*.26;
		ALPHA=clamp(.235+.43*deep+.14*fresnel+.24*edge+.11*light,.21,.94);
		ROUGHNESS=.24;
		SPECULAR=.69;
	}
}
