shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform float night : hint_range(0.0,1.0)=0.61;
uniform float festival : hint_range(0.0,1.0)=0.0;
uniform bool simple=false;
uniform bool portable_piece=false;
varying flat float family;
varying flat vec3 pigment;
varying vec3 here;
varying vec3 face_dir;

float grain(vec2 a){
	vec3 u=fract(vec3(a.xyx)*vec3(.1031,.1030,.0973));
	u+=dot(u,u.yzx+33.33);
	return fract((u.x+u.y)*u.z);
}
float haze(vec2 p){
	vec2 i=floor(p);
	vec2 f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(grain(i),grain(i+vec2(1,0)),f.x),mix(grain(i+vec2(0,1)),grain(i+vec2(1)),f.x),f.y);
}
float seam(float v,float s){
	float d=abs(fract(v+0.5)-0.5);
	float w=max(0.001,fwidth(v));
	return 1.0-smoothstep(s,s+w,d);
}
void vertex(){
	pigment=vec3(floor(UV2.x/256.0),mod(UV2.x,256.0),mod(UV2.y,256.0))/255.0;
	family=floor(UV2.y/256.0);
	here=VERTEX;
	face_dir=NORMAL;
	// 案上露盘的水也使用水材质，只有河沟水面需要厘米级起伏。
	if (family==8.0 && VERTEX.y < -228.0){
		VERTEX.y+=0.042*sin(VERTEX.x*0.61+TIME)+0.03*sin(VERTEX.z*1.29+TIME*1.6);
	}
	if (family==7.0) {
		VERTEX.x+=0.022*sin(TIME*1.7+VERTEX.z*1.8+VERTEX.y*1.15);
	}
}
void fragment(){
	vec3 rgb=pigment;
	vec3 glint=vec3(0.0);
	float rough=.79;
	float metal=.0;
	vec3 p=here;
	vec2 q=UV;
	float near_detail=simple ? 0.0 : 1.0-smoothstep(32.0,113.0,length(VERTEX));
	float n=haze(q*.81+p.xz*.13);
	float fleck=(grain(floor(q*125.0))-.5)*near_detail;
	float fold=.92+.125*n+.042*fleck;
	float cover=1.0;
	if (!portable_piece){
		// 三处确定的承台与低层交叉区，保留檐口渐变和岩缝的环境光。
		if(p.y< -219.1 && p.z>14.98 && p.z<47.01 && p.x>-104.0 && p.x<120.0){
			cover=mix(.34,1.0,smoothstep(10.0,17.0,abs(p.z-31.0)));
		}
		if(p.y< -209.1 && p.z> -49.0 && p.z< -17.0 && p.x>-127.0 && p.x<93.0){
			cover=mix(.33,1.0,smoothstep(10.0,17.0,abs(p.z+33.0)));
		}
		if(p.y< -219.4 && p.z>26.0 && p.z<38.0 && p.x>120.0 && p.x<184.0){cover=.39;}
	}
	if(family==0.0){
		vec2 block=q/vec2(1.55,.84);
		block.x+=.5*mod(floor(block.y),2.0);
		float mortar=max(seam(block.x,.011),seam(block.y,.018));
		float visible=1.0-smoothstep(.15,.8,max(fwidth(block.x),fwidth(block.y)));
		float pooled=smoothstep(.51,.82,haze(q*.32+n*.48));
		rgb*=mix(.84,1.12,grain(floor(block)))*fold*(1.0-mortar*.34*visible);
		rgb+=.038*visible*max(seam(block.x-.021,.005),seam(block.y-.03,.008));
		rgb*=1.0-.19*pooled;
		rough=mix(.86,.29,pooled);
		glint+=vec3(.39,.23,.068)*.12*pooled*(.5+.5*sin(p.x*4.0+p.z*.69+TIME*1.2));
	}else if(family==1.0 || family==14.0){
		float strata=sin(p.y*4.7+n*3.4+p.x*.035);
		rgb*=.84+.22*n+.051*strata+.034*fleck;
		rough=.97;
	}else if(family==2.0){
		float vein=sin(q.y*46.0+haze(vec2(q.x*1.6,q.y*4.2))*7.8+sin(q.x*4.1)*.67);
		rgb*=fold*(1.0+vein*.081*near_detail);
		rough=.59;
	}else if(family==3.0){
		float roll=sin(q.x*18.33);
		float scale=seam(q.y*2.66,.061);
		rgb*=fold*(1.0+near_detail*(.091*roll-.29*scale));
		rough=.34;
	}else if(family==4.0){
		float patina=haze(q*4.6+n);
		rgb=mix(rgb,rgb*vec3(.68,.98,.87),smoothstep(.57,.92,patina)*.56);
		metal=.62;
		rough=.32+.19*n+.095*fleck;
		glint+=rgb*.082;
	}else if(family==5.0 || family==6.0){
		float filament=1.0-.11*near_detail*seam(q.y*15.0,.025);
		rgb*=filament;
		float beat=.966+.021*sin(TIME*2.9+p.z*2.3)+.013*sin(TIME*6.3+p.x);
		glint=rgb*beat*(family==5.0 ? .2+.27*night : .87+.52*night+.19*festival);
		rough=.68;
	}else if(family==7.0){
		rgb*=.76+.29*n+.14*near_detail*sin(18.0*q.y);
		glint=rgb*.095;
	}else if(family==8.0){
		vec2 flow=p.xz*vec2(.45,1.82)+vec2(.24,-.89)*TIME;
		float rip=haze(flow+sin(p.z*.27+TIME*.61));
		float sw=sin(p.z*6.3+rip*6.4+TIME*1.4)*.5+.5;
		vec2 along=vec2((p.x+32.0)*.29,(p.z-35.0)*.012);
		float shimmer=smoothstep(.68,.94,sw)*rip;
		float reflection=exp(-abs(along.x)*.65)*pow(sw,2.0);
		rgb=mix(rgb*.64,rgb*1.51,rip);
		glint+=vec3(.24,.61,.65)*shimmer*.29+vec3(.92,.43,.073)*reflection*.66;
		metal=.18;
		rough=.17;
	}else if(family==9.0){
		glint=rgb*(.88+.58*night+.3*sin(TIME*1.32+p.z*.84+p.y));
	}else if(family==10.0){
		rgb*=.91+.08*sin(q.x*10.62)+.046*fleck+.042*near_detail*cos(q.y*87.0);
		rough=.94;
	}else if(family==11.0){
		glint+=rgb*.13;
		rough=.38+.12*n;
	}else if(family==12.0){
		rgb*=.92+.092*n;
		rough=.2;
		glint+=rgb*.052;
	}else if(family==13.0){
		float coal=.77+.14*sin(6.2*TIME+p.x*2.06)+.18*haze(p.xy*3.1-vec2(0,TIME*1.72));
		glint=rgb*(.69+coal*.49);
	}else if(family==15.0){
		glint=rgb*.24;
		rough=.21;
	}
	if(!portable_piece && family!=8.0 && family!=13.0){
		float ao=clamp(.82+.18*face_dir.y,.63,1.0);
		rgb*=ao;
		float warm=1.0-smoothstep(1.0,8.0,abs(p.x+32.0));
		float pool=pow(.5+.5*cos((p.z-3.0)*.793),4.0);
		glint+=rgb*vec3(1.0,.48,.16)*warm*(.043+pool*.29)*cover;
	}
	if(!FRONT_FACING){NORMAL=-NORMAL;}
	rgb*=cover;
	glint+=rgb*mix(vec3(.21,.229,.276),vec3(.124,.138,.217),night);
	ALBEDO=OUTPUT_IS_SRGB ? rgb : pow(max(rgb,vec3(0.0)),vec3(2.2));
	EMISSION=OUTPUT_IS_SRGB ? glint : pow(max(glint,vec3(0.0)),vec3(1.62));
	METALLIC=metal;
	ROUGHNESS=rough;
}
