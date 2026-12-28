shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

uniform vec4 pigment : source_color;
uniform vec4 vein : source_color;
uniform int craft = 0;
uniform float dry_roughness = 0.81;
uniform float metal = 0.0;
uniform float warmth = 0.0;
uniform float night : hint_range(0.0,1.0);
uniform float wet : hint_range(0.0,1.0);
uniform bool simple = false;
varying vec3 loc;
varying vec3 world_n;

float hash16(vec2 p) {
	vec3 h=fract(p.xyx*vec3(0.1031,0.0973,0.1123));
	h+=dot(h,h.yzx+31.83);
	return fract((h.x+h.y)*h.z);
}

float field16(vec2 p) {
	vec2 i=floor(p);
	vec2 w=fract(p);
	w=w*w*(3.0-2.0*w);
	return mix(mix(hash16(i),hash16(i+vec2(1.0,0.0)),w.x),
			mix(hash16(i+vec2(0.0,1.0)),hash16(i+1.0),w.x),w.y);
}

void vertex() {
	loc=VERTEX;
	world_n=NORMAL;
}

void fragment() {
	if (!FRONT_FACING) { NORMAL=-NORMAL; }
	vec2 p=loc.xz+vec2(loc.y*.42,loc.y*.86);
	vec2 skin=abs(world_n.y)>.69 ? loc.xz : vec2(loc.x+loc.z,loc.y);
	float band=field16(p*.61);
	float fine=simple ? band : field16(skin*13.55);
	float chips=simple ? .55 : field16(p*3.24+band);
	float micro=(fine-.45)*.19+(chips-.5)*.21;
	float tone=.32*band+.135+micro;
	float value=.89+micro;
	float damp=0.0;
	float glow=warmth;
	float gloss=dry_roughness;
	if (craft==0) {
		// 石英斜纹被层理切断，向下的暗面更青。
		float strata=loc.y*.78+loc.x*.054+loc.z*.025+.31*band+.045*chips;
		float line=abs(fract(strata)-.5);
		tone=.36*band+.17*chips+.22*(1.0-smoothstep(.008,.052,line));
		value+=.077*sin(strata*5.7)-.107*(1.0-smoothstep(.007,.026,abs(line-.364)));
		value*=.86+.14*max(world_n.y,0.0);
	} else if (craft==1) {
		// 木纹顺每段料的长轴，节眼打断平行线。
		float knot=field16(UV*vec2(.93,4.7));
		float stria=sin(151.0*UV.y+4.11*knot+1.34*sin(UV.x*1.85));
		tone=.26+.17*stria+.23*knot+.11*fine;
		value+=.07*stria-.115*step(.896,knot);
	} else if (craft==2 || craft==3) {
		vec2 sz=craft==2 ? vec2(1.21,2.51) : vec2(.74,1.55);
		vec2 q=skin*sz+vec2(chips-.5,band-.5)*.081;
		q.x+=hash16(vec2(0.0,floor(q.y)))*.913;
		vec2 cut=min(fract(q),1.0-fract(q));
		float joint=smoothstep(.011,.046,min(cut.x,cut.y))*0.37+.63;
		value*=(.9+.18*hash16(floor(q)))*joint;
		tone+=.139*step(.73,chips)+.17*hash16(floor(q));
	} else if (craft==4) {
		float crossing=sin(222.0*UV.x)*sin(117.0*UV.y);
		tone+=.093*crossing+.137*step(.22,crossing);
		value+=.074*crossing;
	} else if (craft==5) {
		float height=UV.y*.76+UV.x*.11+band*.08+chips*.036;
		damp=smoothstep(height-.055,height+.035,wet)*step(.001,wet);
		tone=mix(.23+micro,damp*.84+.08,.87);
		value*=1.0-.217*damp;
		gloss=mix(gloss,.184,damp);
	} else if (craft==6) {
		float rings=sin(loc.y*160.0+cos(19.0*loc.x)*.19);
		value+=.043*rings;
		tone=.15+.26*band+.08*rings;
		gloss+=.08*(fine-.4);
	} else if (craft==7) {
		float rib=step(.914,fract(loc.y*13.0));
		value*=1.0-.31*rib;
		glow*=.76+night*.54+.031*sin(TIME*5.6+loc.x)+.022*sin(3.77*TIME);
	} else if (craft==8) {
		float course=fract(UV.y*2.64+.02*chips);
		value*=mix(.68,1.06,smoothstep(.0,.092,course));
		tone=.164+.168*sin(15.14*UV.x)+.31*chips;
	} else if (craft==9) {
		float motes=field16(skin*7.79+vec2(TIME*.33,-TIME));
		value=.72+.32*motes;
		glow*=.87+.24*sin(TIME*6.4)+.19*motes;
	}
	vec3 base=mix(pigment.rgb,vein.rgb,clamp(tone,0.0,1.0))*COLOR.rgb*value;
	// 井口椭圆天光和摇曳的叶影直接投在接收面上，保留兼容渲染器的阴影。
	vec2 ray=(loc.xz-vec2(10.0,-39.0)-loc.y*vec2(.045,-.023))/vec2(24.0,26.0);
	float canopy=1.0-smoothstep(.67,1.34,length(ray));
	float caustic=simple ? .6 : field16(p*1.08+vec2(.15,.085)*TIME);
	float beam=canopy*(.58+.41*caustic)*(1.0-night)*max(.04,world_n.y);
	ALBEDO=base*(.92+.156*beam);
	ROUGHNESS=clamp(gloss,.08,1.0);
	METALLIC=metal;
	EMISSION=base*(vec3(.171,.194,.22)+vec3(.49,.434,.309)*beam+vec3(glow));
}
