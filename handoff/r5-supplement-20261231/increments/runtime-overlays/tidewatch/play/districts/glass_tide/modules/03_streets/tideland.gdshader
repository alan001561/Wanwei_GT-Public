shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
uniform sampler2D rock_map: source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float night=0.;
uniform float rain=0.;
uniform bool simple=false;
varying vec3 p;
varying vec3 axis;
float hash2(vec2 v) {
	vec3 h=fract(v.xyx*vec3(.1031,.0937,.1113));
	h+=dot(h,h.yzx+21.23);
	return fract((h.x+h.y)*h.z);
}
float mottling(vec2 v) {
	vec2 i=floor(v),f=smoothstep(vec2(0.),vec2(1.),fract(v));
	return mix(mix(hash2(i),hash2(i+vec2(1.,0.)),f.x),mix(hash2(i+vec2(0.,1.)),hash2(i+1.),f.x),f.y);
}
void vertex(){
	p=VERTEX;axis=NORMAL;
	if (UV2.x>0.5 && !simple){
		float gust=sin(.38*p.x+.27*p.z-TIME*1.92)+.47*sin(.17*p.x-.57*p.z-TIME*2.31);
		float bend=UV2.y*UV2.y*(.025+.056*rain)*gust;
		VERTEX.xz+=vec2(-1.,.21)*bend;
		VERTEX.y-=.24*abs(bend);
	}
}
void fragment(){
	float dist=length(VERTEX);
	vec3 col=COLOR.rgb;
	if(UV2.x<.5){
		vec3 w=pow(abs(normalize(axis)),vec3(3.));w/=max(.001,dot(w,vec3(1.)));
		vec3 q=p*vec3(.29,.39,.31);
		vec3 stone=texture(rock_map,q.xz).rgb;
		if(!simple && dist<160.){
			stone=stone*w.y+texture(rock_map,q.zy).rgb*w.x+texture(rock_map,q.xy).rgb*w.z;
		}
		float patches=mottling(p.xz*1.17+p.y*.38);
		float cut=mottling(p.xz*.41-p.y*.39);
		float lip=sin((p.y+.137*p.x+.045*p.z+.19*patches)*19.);
		float wet=1.-smoothstep(.08,.85,p.y+.21*patches-.13*cut);
		float moss=smoothstep(.60,.94,axis.y*.62+.46*patches+.15*cut)*smoothstep(.54,1.42,p.y);
		float strand=1.-smoothstep(.031,.105+fwidth(p.y),abs(p.y+.092*patches-.36));
		// Salt-packed slate stays darker and cooler than the sunlit lime walls.
		float mineral=dot(stone,vec3(.23,.62,.15));
		col=col*vec3(.545,.57,.575)*(.53+.80*min(mineral,.72));
		float layer=mottling(vec2(.33*p.x+.13*p.z,(p.y+.078*p.x+.08*p.z)*2.11+.45*cut));
		col*=.70+.14*cut+.24*patches+.28*layer+.043*lip*(1.-smoothstep(22.,72.,dist));
		col=mix(col,mix(vec3(.19,.27,.115),vec3(.071,.17,.12),patches),moss*.55);
		col=mix(col,col*vec3(.42,.63,.66),wet);
		col+=strand*vec3(.083,.074,.049)*(.45+.55*patches);
		col*=1.-.20*rain;
		ROUGHNESS=.84-.5*wet-.19*rain;
		SPECULAR=.32;
		if(!simple && dist<64.){
			vec2 dent=vec2(dFdx(stone.r+.086*lip),dFdy(stone.r+.086*lip));
			NORMAL=normalize(NORMAL+vec3(-dent.x,dent.y,0.)*.68);
		}
	}else{
		vec3 up=mat3(VIEW_MATRIX)*vec3(0.,1.,0.);
		float lift=UV2.x>1.5?.34:.67;
		if(UV2.x>1.5 && UV2.y>.01){
			float cloud=mottling(p.xz*.97+vec2(p.y*.7));
			float spray=(!simple && dist<103.)?mottling(p.xz*5.8-p.y*6.2):.49;
			col*=vec3(.97,.93,.87)*(.54+.57*cloud+.31*spray);
		}else if(UV2.x<1.5){col*=vec3(.73,.76,.63);}
		NORMAL=normalize(mix(NORMAL,up,lift));
		col*=.71+.39*clamp(UV2.y,0.,1.);
		ROUGHNESS=.89-.18*rain;
		SPECULAR=.19;
		EMISSION=col*vec3(.045,.062,.068)*(.54+.66*UV2.y);
	}
	ALBEDO=col*mix(vec3(1.),vec3(.64,.80,.96),night);
}
