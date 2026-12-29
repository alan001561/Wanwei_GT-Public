shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform bool flowering;
uniform bool hardwood;
uniform bool distant;
varying vec3 branch;
varying float leaf;
varying float orchard;

void vertex() {
	branch=VERTEX;
	vec3 at=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	// glTF 原点在左上，Blender 的 V=0 为固定端。
	float tip=clamp(1.-UV.y,0.,1.);
	leaf=hardwood ? 0. : smoothstep(.01,.11,tip);
	orchard=sin(dot(MODEL_MATRIX[3].xz,vec2(.35,.84)));
	if (!distant) {
		float gust=sin(TIME*1.33+at.x*.54+at.z*.23)+.43*sin(TIME*2.37+at.z*.83);
		float flutter=sin(TIME*3.78+at.x*2.5+at.y*1.38);
		float bend=tip*tip*((flowering ? .065 : .031)*gust+.012*flutter);
		VERTEX+=vec3(bend,.15*bend,-.31*bend);
	}
}

void fragment() {
	vec3 paint=max(COLOR.rgb,vec3(.001));
	if (OUTPUT_IS_SRGB) {
		paint=1.055*pow(paint,vec3(.41667))-.055;
	}
	vec3 tint=mix(vec3(.81,.94,1.04),vec3(1.13,1.04,.86),.5+.5*orchard);
	paint*=mix(vec3(1.),tint,leaf);
	if (!distant && leaf<.04) {
		float along=branch.x*1.54+branch.z*1.73+.075*sin(branch.y*3.+branch.x*4.);
		float bark=sin(55.*along+sin(13.*along)*2.1)*.057+sin(24.*along)*.055;
		paint*=1.+bark*(1.-smoothstep(.01,.055,fwidth(along)));
	}
	// 柔化叶背的法线，背光面保留天光，树干仍按圆截面受光。
	vec3 up=(VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz;
	vec3 face=FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL=normalize(mix(face,up,.39*leaf));
	ALBEDO=paint*(.82+.18*smoothstep(.1,3.,branch.y));
	ROUGHNESS=mix(.88,.68,leaf);
	SPECULAR=.18;
	BACKLIGHT=paint*(flowering ? .43 : .25)*leaf;
}
