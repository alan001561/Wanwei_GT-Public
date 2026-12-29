shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D pigment : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : repeat_enable, filter_linear_mipmap;
uniform float metal = 0.;
uniform float seconds = 0.;
uniform float swell = 0.;
uniform float dusk = 0.;
uniform float rain = 0.;
uniform float sway = 0.;
uniform float warm = 0.;
uniform float glaze = 0.;
uniform float reef = 0.;
uniform float rock = 0.;
uniform bool simple = false;
uniform bool paved = false;
uniform vec3 origin = vec3(-4096.,-228.,-8192.);
uniform vec4 basins[6];
uniform vec2 level[6];
varying vec3 here;
varying float local_height;

void vertex() {
	local_height = VERTEX.y;
	vec3 p=(MODEL_MATRIX * vec4(VERTEX,1.)).xyz-origin;
	if (sway>.0) {
		float h=clamp(VERTEX.y*.89,0.,1.6);
		float push=sin(p.x*.98+p.z*.33+seconds*1.41)+.37*sin(3.2*p.y+p.z+seconds*2.19);
		VERTEX.xz+=sway*h*h*(vec2(.066,.027)*push+vec2(.048,-.026)*swell);
	}
	here=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz-origin;
}

float lightlace(vec2 p, float t) {
	vec2 b=p + vec2(sin(p.y+t),cos(p.x-t*.81))*.41;
	float f=abs(sin(b.x*1.9+.52*t)+cos(b.y*2.12-.43*t)+.64*sin(2.69*b.y+b.x+.62*t));
	return pow(max(0.,1.-f*.94),6.);
}

void fragment() {
	vec4 paint=texture(pigment,UV);
	vec3 grain=texture(relief,UV).rgb;
	vec3 albedo=paint.rgb*COLOR.rgb;
	vec3 n=normalize(NORMAL);
	if (!FRONT_FACING) { n=-n; }
	vec3 qx=dFdx(VERTEX);
	vec3 qy=dFdy(VERTEX);
	vec2 tx=dFdx(UV);
	vec2 ty=dFdy(UV);
	if (!simple) {
		vec3 s=cross(qy,n)*tx.x+cross(n,qx)*ty.x;
		vec3 t=cross(qy,n)*tx.y+cross(n,qx)*ty.y;
		float norm=inversesqrt(max(.00000001,max(dot(s,s),dot(t,t))));
		n=normalize(n+(s*(grain.r-.5)+t*(grain.g-.5))*norm*1.38);
	}
	NORMAL=n;
	float wet=rain*.34;
	float underwater=0.;
	float brine=0.;
	float radius=3.;
	float depth=0.;
	float outside=1.;
	if (paved) {
		// 与铺装同尺度的分缝。磨损从路缘向板心淡出。
		vec2 block=here.xz*vec2(.843,1.29);
		block+=.017*sin(block.yx*4.1)+.006*(grain.rg-.5);
		block.x+=mod(floor(block.y),2.)*.5;
		vec2 cell=floor(block);
		vec2 rim=abs(fract(block)-.5);
		float crack=max(rim.x,rim.y);
		float wear=fract(sin(dot(cell,vec2(41.9,73.1)))*1622.604);
		float grout=smoothstep(.461,.49,crack+(.5-grain.b)*.04);
		float far=1.-smoothstep(16.,49.,length(VERTEX));
		float paved_area=smoothstep(-.42,-.045,here.y);
		if (here.z< -64. || abs(here.x)>48.) {paved_area=1.;}
		albedo*=mix(vec3(1.),mix(vec3(.78,.86,.91),vec3(1.21,1.12,.99),wear)
			*(1.-.58*grout+.09*smoothstep(.34,.44,crack)),far*paved_area);
	}
	if (abs(here.x)<45. && here.z<5. && here.z> -163. && here.y<1.2) {
		for (int i=0;i<6;i++) {
			vec2 rel=(here.xz-basins[i].xy)/basins[i].zw;
			float r=length(rel);
			if (r<radius) {
				radius=r;
				depth=level[i].x+level[i].y*swell-here.y;
				outside=(i>=4 && here.y< -3.2)?smoothstep(3.01,3.45,abs(rel.x*basins[i].z)):1.;
			}
		}
		float reach=1.-smoothstep(.88,1.14,radius);
		underwater=smoothstep(-.15,.26,depth)*reach*outside;
		float new_wet=smoothstep(-.44,.05,depth+(grain.b-.55)*.19);
		wet=max(wet,new_wet*reach*outside);
		brine=(1.-smoothstep(.034,.118,abs(depth+.36+(paint.g-.5)*.14)))*reach*outside;
	}
	vec3 salt=vec3(.66,.68,.48);
	albedo=mix(albedo,salt,brine*.31*rock);
	albedo*=mix(vec3(1.),vec3(.62,.8,.84),wet*.91);
	float caustic=0.;
	if (underwater>0. || (here.z< -78. && here.z> -172. && here.y< -3.4)) {
		caustic=lightlace(here.xz*1.46+here.y*.47,seconds*.74+swell)*(.076+.11*underwater);
	}
	float pearly=pow(1.-max(0.,dot(n,VIEW)),3.);
	float patina=.03+glaze*.071+reef*.14;
	ALBEDO=albedo;
	ROUGHNESS=clamp(grain.b-wet*.29,.19,.96);
	METALLIC=metal;
	SPECULAR=.33;
	EMISSION=albedo*(.042+dusk*.108+warm*(.84+1.28*dusk)+reef*.27)
		+vec3(.13,.69,.75)*caustic
		+vec3(.165,.51,.63)*pearly*patina;
}
