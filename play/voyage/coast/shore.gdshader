shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform int region;
uniform bool low_detail;
uniform bool textured;
uniform float night : hint_range(0.,1.);
uniform sampler2D cliff : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pits : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D fractures : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lichen : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 local;
varying vec3 up;
varying vec3 clay;

vec3 kiln(vec2 q) {
	vec3 tile=sin(q.x*.07)+cos(q.y*.049)>.65 ? vec3(66.,100.,95.) : vec3(96.,101.,106.);
	return mix(tile/255.,vec3(1.),.08+.04*sin(q.x*7.+q.y*1.71));
}

float hash(vec2 p) {
	vec3 a=fract(p.xyx*vec3(.1271,.11369,.13787));
	a+=dot(a,a.yzx+19.19);
	return fract((a.x+a.y)*a.z);
}

float stain(vec2 p) {
	vec2 i=floor(p);
	vec2 t=fract(p);
	t=t*t*(3.-2.*t);
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),t.x),
		mix(hash(i+vec2(0.,1.)),hash(i+1.),t.x),t.y);
}

float thread(float phase,float width,float pixel) {
	float x=abs(fract(phase)-.5);
	return (1.-smoothstep(width*.25,width+pixel,x))*(1.-smoothstep(.08,.39,pixel));
}

void vertex() {
	// Positions are island metres even under a translated Island node.
	local=VERTEX;
	up=NORMAL;
	clay=vec3(0.);
	if (region==8) {
		vec2 q=local.xz-vec2(10496.,-10496.);
		vec2 p=floor(q*.25)*4.;
		vec2 t=(q-p)*.25;
		vec2 across=t.x>=t.y ? vec2(4.,0.) : vec2(0.,4.);
		clay=kiln(p)*(1.-max(t.x,t.y))+kiln(p+4.)*min(t.x,t.y)+kiln(p+across)*abs(t.x-t.y);
	}
}

void fragment() {
	vec2 center=region==6 ? vec2(-9472.,-10240.) :
		(region==7 ? vec2(0.,-9728.) : (region==8 ? vec2(10496.,-10496.) : vec2(0.)));
	vec2 p=local.xz-center;
	float y=local.y;
	float distance_to_rim=max(abs(p.x),abs(p.y))-(region==2 ? 1024. : 256.);
	vec3 n=normalize(up);
	float pixel=max(length(dFdx(local)),length(dFdy(local)));
	float view_m=length(VERTEX);
	float close=low_detail ? 0. : 1.-smoothstep(32.,121.,view_m);
	float patches=stain(p*.038+vec2(y*.035,-y*.048));
	float veins=stain(p*.165+vec2(-y*.071,y*.21));
	float salt=stain(p*.84+vec2(y*.32,-y*.74));
	float broken=patches*.48+veins*.36+salt*.16;
	float far_from_site=smoothstep(.4,28.+24.*patches,distance_to_rim*(.66+broken*.73));
	float face=1.-smoothstep(.65,.96,n.y+(broken-.5)*.18);
	float level=y+(veins-.5)*.41+(salt-.5)*.14;
	float damp=1.-smoothstep(.06,1.25,level);
	float beach=1.-smoothstep(.8,3.5,level+patches-.5);
	float caves=max(face,beach*.43);
	vec3 rock=vec3(.32,.37,.36);
	vec3 moss=vec3(.27,.36,.18);
	vec3 relief=vec3(0.);
	if (textured) {
		vec2 warp=vec2(patches-.5,veins-.5);
		vec2 a=p*.119+warp*.22;
		vec2 b=vec2(p.y,-y)*.136+warp*.19;
		vec2 c=vec2(p.x,-y)*.136+warp*.19;
		vec3 w=pow(abs(n),vec3(4.));
		w/=max(.0001,w.x+w.y+w.z);
		rock=texture(cliff,b).rgb*w.x+texture(cliff,a).rgb*w.y+texture(cliff,c).rgb*w.z;
		vec2 uv=vec2(p.x*.083+p.y*.057,p.y*.083-p.x*.057);
		moss=texture(pits,uv).rgb;
		if (close>0.) {
			vec2 flats=mix(texture(lichen,uv).rg,texture(fractures,a).rg,caves)*2.-1.;
			vec2 side_x=texture(fractures,b).rg*2.-1.;
			vec2 side_z=texture(fractures,c).rg*2.-1.;
			relief=(vec3(0.,side_x.y,side_x.x)*w.x+vec3(flats.x,0.,-flats.y)*w.y
				+vec3(side_z.x,side_z.y,0.)*w.z)*close;
		}
	}
	float grain=dot(rock,vec3(.27,.56,.17));
	float pore=dot(moss,vec3(.27,.56,.17));
	float rift=stain(p*.053+vec2(-y*.085,y*.14));
	float shift=smoothstep(.38,.71,rift);
	float strata=y*.37+dot(p,vec2(.029,-.031))+.48*veins+.121*salt+.44*sin(p.y*.069)+1.36*patches;
	strata+=.17*sin(4.3*strata)+.4*shift;
	float crack=thread(strata,.12,pixel*.46)*smoothstep(.27,.64,veins);
	float ledge=thread(strata+.132,.06,pixel*.46);
	float strata_light=1.+(-.34*crack+.15*ledge)*(.32+.68*shift)+.27*(rift-.5);
	vec3 shale=mix(vec3(.065,.11,.135),vec3(.32,.355,.34),patches);
	vec3 meadow=mix(vec3(.065,.16,.095),vec3(.25,.34,.126),patches);
	vec3 grit=mix(vec3(.32,.29,.2),vec3(.56,.48,.32),veins);
	vec3 rim=meadow;
	float snow=0.;
	if (region==6) {
		float band=.5+.21*sin(p.x*.084+sin(p.y*.09))+.19*cos(.06*p.y)+.075*sin((p.x-p.y)*.74);
		rim=mix(vec3(.282,.435,.337),vec3(.635,.725,.408),band);
		rim=mix(rim,vec3(.282,.408,.392),1.-smoothstep(0.,18.,abs(p.x-1.14*p.y)));
		meadow=mix(vec3(.131,.215,.136),vec3(.39,.456,.204),broken);
		shale=mix(vec3(.058,.106,.094),vec3(.24,.287,.196),patches);
		face=max(face,smoothstep(.27,.52,1.-n.y+veins*.27));
	} else if (region==8) {
		rim=clay*(.7+.3*n.y);
		meadow=mix(vec3(.119,.191,.18),vec3(.305,.182,.114),broken);
		shale=mix(vec3(.064,.052,.064),vec3(.29,.126,.068),patches);
		grit=mix(vec3(.172,.136,.123),vec3(.455,.248,.133),veins);
		face=max(face,smoothstep(.19,.43,1.-n.y+patches*.32)*.82);
	} else if (region==7) {
		rim=mix(vec3(.22,.333,.396),vec3(.51,.616,.663),smoothstep(.48,.61,n.y));
		rim=mix(rim,vec3(.88,.95,.98),max(smoothstep(.77,.88,n.y),smoothstep(48.,56.,y)));
		rim*=.946-.054*sin(.52*y+local.z*.09+local.x*.12);
		shale=mix(vec3(.022,.115,.174),vec3(.155,.47,.58),broken);
		grit=mix(vec3(.043,.145,.191),vec3(.28,.46,.47),veins);
		meadow=mix(vec3(.129,.407,.536),vec3(.52,.814,.871),broken);
		snow=smoothstep(.48,.8,n.y+(patches-.47)*.51+.14*smoothstep(12.,67.,y))
			*smoothstep(.6,6.,level+2.*veins);
	}
	meadow*=clamp(.61+1.28*pore,.53,1.36)*(.65+.68*broken);
	shale*=clamp(.51+1.55*grain,.47,1.55)*strata_light;
	shale*=mix(.72,1.18,smoothstep(.21,.75,patches+.18*(grain-.45)));
	grit*=.77+.58*grain;
	vec3 base=mix(mix(meadow,grit,beach),shale,face);
	base=mix(base,mix(vec3(.495,.746,.818),vec3(.87,.957,1.),broken),snow);
	if (region==2) {
		rim=mix(vec3(.067,.178,.121),vec3(.246,.358,.175),stain(p*.037));
		rim=mix(rim,moss*vec3(.77,1.06,.73),.5)*(.72+.34*veins);
		rim=mix(rim,shale,face);
	}
	float blend=max(far_from_site,beach);
	base=mix(rim,base,blend);
	float tide=1.-smoothstep(.025,.102+pixel,abs(level-.84));
	float foam=1.-smoothstep(.075,.375+pixel,abs(level-.14));
	base*=mix(vec3(1.),vec3(.39,.55,.63),damp);
	base+=vec3(.21,.206,.166)*tide*smoothstep(.28,.69,salt);
	base=mix(base,vec3(.48,.76,.72),foam*(.16+.56*veins));
	ALBEDO=base*mix(vec3(1.),vec3(.62,.76,.93),night*(region==2 ? 1. : blend));
	ROUGHNESS=mix(mix(.88,.62,face),.3,damp);
	SPECULAR=mix(.5,.29+.18*damp,blend);
	vec3 normal=normalize(n+relief*mix(.58,.12,snow)*blend);
	NORMAL=normalize(mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX)*normal);
}
