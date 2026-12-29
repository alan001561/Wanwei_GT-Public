shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;

// 织纹、土壤和层理均随实物坐标走。紫蓝背光，果红与亮金留给可操作物。
uniform float dusk : hint_range(0.0,1.0) = 0.15;
uniform bool sparse = false;
uniform float rain : hint_range(0.0,1.0) = 0.23;
uniform float wake : hint_range(0.0,1.0) = 0.0;
uniform float kettle : hint_range(0.0,1.0) = 1.0;
uniform vec3 pool_a = vec3(0.0);
uniform vec3 pool_b = vec3(0.0);
uniform vec3 pool_c = vec3(0.0);
varying vec3 ground;
varying vec3 local_p;
varying vec3 facing;
varying flat float slot;
varying float rut;

float salt(vec2 p){
	vec3 a=fract(p.xyx*vec3(.1031,.1030,.0973));
	a+=dot(a,a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}
float cloud(vec2 p){
	vec2 i=floor(p);
	vec2 u=fract(p);
	u=u*u*(3.0-2.0*u);
	return mix(mix(salt(i),salt(i+vec2(1.,0.)),u.x),
		mix(salt(i+vec2(0.,1.)),salt(i+1.),u.x),u.y);
}
float square_joint(vec2 grid,float edge){
	vec2 d=abs(fract(grid)-.5);
	float u=max(d.x,d.y);
	float f=max(.002,min(.14,length(fwidth(grid))*.43));
	return smoothstep(.5-edge-f,.5-edge+f,u)*(1.-smoothstep(.15,.8,f));
}
float lantern(vec3 p){
	vec3 v=ground-p;
	return max(0.,1.-dot(v,v)*.016)/(1.+dot(v,v)*.24);
}
void vertex(){
	slot=round(UV2.x);
	rut=UV2.y;
	local_p=VERTEX;
	vec3 site=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	if(slot==27. || slot==26.){
		float sway=sin(site.x*.52+TIME*2.15+site.z*.2)+.48*sin(site.z*.3+TIME*3.75);
		VERTEX.x+=.037*sway*UV.y;
		VERTEX.z+=.018*cos(TIME*1.75+site.x*.65)*UV.y;
	}
	if(slot==19.){
		VERTEX.y+=.029*sin(TIME*1.8+site.x*.51+site.z*.27);
	}
	ground=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	facing=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	int s=int(slot);
	vec3 tint=COLOR.rgb;
	float shine=.76;
	float metal=0.;
	vec3 ember=vec3(0.);
	float breadth=length(ground-INV_VIEW_MATRIX[3].xyz);
	float close=1.-smoothstep(28.,sparse?40.:98.,breadth);
	vec2 rock=ground.xz;
	float mass=cloud(rock*.18+ground.y*.06);
	float grain=sparse?mass:cloud(rock*5.6+ground.y*3.3);
	float splash=0.;
	if(s==0 || s==23 || s==24 || s==8){
		// 节理随沉积层水平偏折，背水处矿绿。晶脉与层面交错。
		float h=ground.y*.58+mass*.8+.45*sin(rock.x*.13-rock.y*.14);
		float fold=cloud(vec2(dot(rock,vec2(.28,.5)),h*5.2));
		float line=smoothstep(.39,.495,abs(fract(h+fold*.09)-.5));
		float drips=cloud(vec2(rock.x*1.1+rock.y,ground.y*.09));
		tint*=.72+.31*mass+.18*fold+.072*grain;
		tint=mix(tint,vec3(.235,.36,.34),smoothstep(.53,.88,drips)*max(0.,facing.y+.21)*.47);
		tint*=1.-.18*line;
		float crystal=smoothstep(.93,.995,fold)*smoothstep(.4,.86,drips);
		tint+=crystal*vec3(.12,.18,.15);
		ember+=crystal*vec3(.022,.07,.055);
		shine=.84-.31*drips;
	} else if(s==15 || s==21 || s==22 || s==7){
		// 平整街砖、片石路和碎土坡分别磨损。
		vec2 rock_uv=(s==15 ? (rock-vec2(4000.,8000.)) : UV);
		vec2 tiles=rock_uv*(s==15 ? vec2(.76,1.58) : vec2(.49,.94));
		tiles.x+=.5*mod(floor(tiles.y),2.);
		tiles+=(vec2(grain,mass)-.5)*.053;
		float edge=square_joint(tiles,.017);
		float wear=salt(floor(tiles));
		float imprint=smoothstep(.02,.095,rut);
		float cart=smoothstep(.005,.2,.207-abs(abs(UV.x)-1.32));
		if(s==15){cart=0.;}
		tint*=.86+.16*mass+.12*grain;
		if(s==22 || s==7){
			float grit=cloud(rock*9.+grain*.45);
			tint*=.79+.28*grit+.17*mass;
			tint+=.092*smoothstep(.83,.96,grit);
		}else{
			tint*=1.+(.16*wear-.07)-.26*edge*close;
			tint+=vec3(.023,.021,.017)*(1.-edge)*close;
		}
		float wet=smoothstep(.29,.7,mass+grain*.21)*rain+imprint*.43;
		tint*=1.-wet*.24-cart*(.14+.1*wake);
		shine=clamp(.87-.55*wet,.21,.91);
		splash=close*(.68+wet)*.016;
		ember+=vec3(.10,.071,.041)*wet*pow(max(0.,sin(ground.z*1.7+grain*.7+TIME*.6)),8.);
	} else if(s==1 || s==6){
		float burl=cloud(UV*vec2(6.2,.88));
		float streak=sin(123.*UV.x+8.*burl+3.*sin(UV.y*2.8));
		float fiber=cloud(UV*vec2(187.,4.));
		tint*=.81+.22*burl+.11*fiber+.05*streak*close;
		tint=mix(tint,tint*vec3(1.05,.98,.89),burl);
		shine=.65+.12*burl;
	} else if(s==2){
		float hammer=cloud(UV*73.);
		tint*=.91+.14*hammer;
		shine=.24+.17*hammer;
		metal=.71;
		ember=tint*.075;
	} else if(s==3 || s==17 || s==18 || s==27 || s==26){
		float warp=sin(332.*UV.x)*sin(486.*UV.y);
		float plies=sin(UV.y*172.+UV.x*54.);
		tint*=.945+.082*close*(s==18?plies:warp)+.052*mass;
		shine=.89;
	} else if(s==4 || s==16 || s==12 || s==13 || s==14){
		tint*=.94+.11*cloud(local_p.xy*14.+local_p.z);
		shine=s==12?.48:.26;
		if(s==13 || s==14){ember=tint*.115;}
		if(s==16){shine=.46-rain*.18;}
	} else if(s==5 || s==20 || s==11 || s==28){
		float f=sin(ground.x*2.+TIME*2.2)*.035+sin(TIME*3.1+ground.z)*.018;
		float ribs=pow(abs(cos(atan(local_p.x,local_p.z)*4.)),27.);
		float core=(s==5?.62+.28*(1.-ribs):.84);
		float burn=s==20?kettle:1.;
		ember=tint*core*(.85+.29*dusk+f)*burn;
		tint*=.36;
		shine=.58;
	} else if(s==9 || s==25){
		float lint=cloud(vec2(local_p.x+local_p.z*1.17,local_p.y*.11)*73.);
		tint*=.87+.22*lint+.05*mass;
		shine=.94;
	} else if(s==10){
		tint=mix(tint*vec3(.67,.77,.84),tint*1.16,UV.y);
		shine=.61;
	} else if(s==19){
		float ripple=cloud(rock*vec2(1.5,4.4)+vec2(TIME*.63,-TIME*.37));
		tint*=.9+.18*ripple;
		shine=.18;
		metal=.24;
		ember+=vec3(.11,.24,.21)*smoothstep(.73,.97,ripple);
	}
	float pools=lantern(pool_a)+lantern(pool_b)+lantern(pool_c);
	ember+=vec3(.91,.44,.17)*tint*min(1.38,pools)*(.48+.31*dusk);
	ember+=vec3(.031,.049,.082)*tint*(.65+.47*dusk);
	if(!FRONT_FACING){NORMAL=-NORMAL;}
	NORMAL=normalize(NORMAL+vec3(splash*(grain-.5),splash*(mass-.5),0.));
	ALBEDO=clamp(tint,vec3(.001),vec3(.998));
	ROUGHNESS=shine;
	METALLIC=metal;
	EMISSION=ember;
}
