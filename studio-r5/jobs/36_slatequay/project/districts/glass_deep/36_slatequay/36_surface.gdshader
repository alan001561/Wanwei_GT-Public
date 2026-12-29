shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D substance : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D pigment : source_color, filter_nearest, repeat_disable;
uniform float night = 0.18;
uniform float damp = 0.62;
uniform bool reduced = false;
uniform vec3 lamp_a;
uniform vec3 lamp_b;
uniform vec3 lamp_c;
uniform vec3 lamp_d;
varying vec3 site;
varying vec3 normal_world;
varying flat int group;
varying flat int profile;

float hash21(vec2 p) {
	vec3 a = fract(vec3(p.xyx)*vec3(.1031,.103,.0973));
	a += dot(a,a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}
float softnoise(vec2 p) {
	vec2 q = floor(p);
	vec2 t = fract(p);
	t = t*t*(3.0-2.0*t);
	return mix(mix(hash21(q),hash21(q+vec2(1.,0.)),t.x),
			   mix(hash21(q+vec2(0.,1.)),hash21(q+vec2(1.,1.)),t.x),t.y);
}
vec4 material_sample(vec2 uv, int index) {
	vec2 tile = vec2(float(index % 8),float(index/8));
	vec2 scale = vec2(0.125,0.25);
	vec2 dx = dFdx(uv)*scale;
	vec2 dy = dFdy(uv)*scale;
	vec2 m = vec2(1.25/256.0)+min(vec2(.078),max(abs(dx),abs(dy))/scale);
	vec2 coord = (tile+mix(m,1.-m,fract(uv)))*scale;
	return textureGrad(substance,coord,dx,dy);
}
float gloss_line(vec3 light_site, vec3 n, vec3 eye) {
	vec3 v=light_site-site;
	float fall=1.0/(1.0+.093*dot(v,v));
	vec3 h=normalize(normalize(v)+eye);
	return pow(max(0.,dot(n,h)),42.0)*fall;
}
void vertex(){
	group = int(round(COLOR.r*255.0));
	profile = int(round(COLOR.a*255.0));
	site = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	normal_world=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	if(group==15 || group==16 || group==17 || group==29){
		float wave = sin(TIME*1.17+site.x*.45+site.z*.16)+sin(TIME*1.91+site.z*.71)*.47;
		VERTEX.x+=.009*wave*clamp(VERTEX.y,0.,1.32);
	}
	if(profile==10 && !reduced){
		float tug=sin(TIME*1.411+site.x*1.531)+sin(TIME*2.144+site.z*.162)*.37;
		VERTEX.z+=.054*tug*UV.y*UV.y;
		VERTEX.y+=.009*abs(tug)*UV.y;
	}
}
void fragment(){
	int k = clamp(group,0,31);
	vec2 sw = vec2((float(k)+.5)/32.,.25);
	vec3 a = texture(pigment,sw).rgb;
	vec3 b = texture(pigment,sw+vec2(0.,.5)).rgb;
	vec2 plot=site.xz+vec2(8192.,12288.);
	vec2 uv = UV;
	bool stone = k<=6 || k==18 || k==19 || k==30 || k==31;
	float mineral=softnoise(plot*.393+site.y*.26);
	float soak=softnoise(plot*1.612+vec2(site.y,0.0))*.312+mineral*.688;
	float wet=clamp((soak-.188)*damp*1.84,0.,1.)*(stone?1.:.38);
	float seam=1.0;
	float weathering=1.0;
	vec2 edge_norm=vec2(0.);
	bool passage=profile>=7 && profile<=9;
	if(profile==1 || profile==3 || profile==4 || profile==6 || passage) {
		vec2 q=plot;
		if(profile==3) {
			q=vec2(abs(normal_world.z)>abs(normal_world.x)?plot.x:plot.y,site.y);
		}
		if(passage) q=UV;
		bool timber=profile==4 || profile==8;
		float spacing = timber?.289:(profile==3?.363:(profile==7?.718:.572));
		float row=floor(q.y/spacing);
		float w=(timber?2.66:(profile==3?.915:1.23))*(.83+.34*hash21(vec2(row,2.3)));
		vec2 cell=vec2(q.x/w+hash21(vec2(row,47.2))*17.3,q.y/spacing);
		float seed=hash21(floor(cell));
		vec2 gap=(.5-abs(fract(cell)-.5))*vec2(w,spacing);
		float noise_width=.005+seed*.004;
		float dist=min(gap.x,gap.y);
		float aa=clamp(fwidth(dist)*.72,.001,.032);
		seam=mix(.43,1.,smoothstep(-aa,noise_width+aa,dist));
		edge_norm=sign(fract(cell)-.5)*(1.-smoothstep(vec2(.005),vec2(.021),gap))*.25;
		weathering=.81+.32*seed;
		uv = (timber?q.yx:q)/(timber?1.89:1.63)+vec2(seed,seed*.49);
		if(passage && !timber){
			// 路中挑担与独轮车留下的磨耗、街沿沥水，均沿展开后的里程渐变。
			float track=abs(q.x+.145*sin(q.y*.234));
			float wear=(1.-smoothstep(.063,.346,abs(track-.824)))*(.326+.674*mineral);
			float runoff=smoothstep(2.23,3.43,track);
			wet=clamp(wet+damp*(.213*wear+.261*runoff),0.,1.);
			weathering*=1.+.124*wear-.158*runoff;
			seam=mix(seam,1.,wear*.286);
			edge_norm*=1.-wear*.44;
		}
	}
	vec4 data=material_sample(uv,k);
	float t = clamp(data.r+mineral*.115-.035,0.,1.);
	vec3 albedo=mix(a,b,t)*clamp(COLOR.g*1.123,.32,1.12)*seam*weathering;
	albedo*=1.-wet*.21;
	if(stone && k<6 && !reduced) {
		float lichen=smoothstep(.67,.91,softnoise(plot*2.87+uv*.31)*.66+soak*.42);
		albedo=mix(albedo,albedo*vec3(.74,.91,.52),lichen*.64);
	}
	// Compatibility 在片元函数前已按双面状态处理 NORMAL。
	// 自带的世界法线只在此处校正一次，用于分解石质扰动。
	vec3 n=normalize(NORMAL);
	vec3 gn=normalize(normal_world);
	if (!FRONT_FACING) {
		gn=-gn;
	}
	vec2 perturb=(data.gb-.5)*1.613+edge_norm;
	vec3 s=normalize(abs(gn.y)>.67?vec3(1.,0.,0.):cross(vec3(0.,1.,0.),gn));
	vec3 f=cross(gn,s);
	vec3 grain=perturb.x*s+perturb.y*f;
	NORMAL=normalize(n+(VIEW_MATRIX*vec4(grain,0.)).xyz);
	ALBEDO=albedo;
	ROUGHNESS=clamp(mix(data.a,.187,wet*.86),.149,.98);
	METALLIC=k==11 || k==25?.68:.012;
	SPECULAR=stone?.33+.17*wet:.41;
	AO=clamp(COLOR.g+.116,.32,1.);
	EMISSION=vec3(0.);
	if(k==14 || k==27) {
		EMISSION=albedo*(.48+1.68*night)*(.963+.028*sin(TIME*2.36+plot.y));
	} else if(k==31) {
		EMISSION=vec3(.041,.147,.134)*(.121+.336*night);
	} else if(!reduced && stone && wet>.03 && gn.y>.52) {
		vec3 eye=normalize(CAMERA_POSITION_WORLD-site);
		vec3 snow=normalize(gn+grain);
		float spark=gloss_line(lamp_a,snow,eye)+gloss_line(lamp_b,snow,eye);
		spark+=gloss_line(lamp_c,snow,eye)+gloss_line(lamp_d,snow,eye);
		EMISSION+=vec3(1.0,.46,.144)*spark*wet*(.094+.373*night);
	}
}
