shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// 顶点色为原件染色，UV2.x 分流不同工艺，UV2.y 约束叶柄和布结。
uniform int surface = -1;
uniform vec3 observer = vec3(4096.0,-226.6,0.0);
uniform float night : hint_range(0.0,1.0) = 0.0;
uniform float gust : hint_range(0.0,1.5) = 0.7;
uniform bool simple = false;
varying vec3 place;
varying float mat_id;
varying float leaf_weight;
varying float phase;

float hash21(vec2 p) {
	vec3 k = fract(vec3(p.xyx) * vec3(0.1031,0.103,0.0973));
	k += dot(k, k.yzx + 31.32);
	return fract((k.x + k.y) * k.z);
}
float sand(vec2 p) {
	vec2 t=floor(p),u=fract(p);
	u=u*u*(3.0-2.0*u);
	return mix(mix(hash21(t),hash21(t+vec2(1.0,0.0)),u.x),
		mix(hash21(t+vec2(0.0,1.0)),hash21(t+vec2(1.0,1.0)),u.x),u.y);
}
float shade_dots(vec2 p) {
	return fract(52.982*fract(dot(floor(p),vec2(0.06711,0.00583))));
}
void vertex() {
	mat_id=surface<0?round(UV2.x):float(surface);
	leaf_weight=surface<0?UV2.y:0.0;
	vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	phase=dot(p.xz,vec2(0.175,0.273))+p.y*0.149;
	float breeze=sin(TIME*1.78+phase)*0.55+sin(TIME*3.83+phase*0.73)*0.22;
	if (mat_id==3.0 || mat_id==4.0) {
		float f=gust*leaf_weight*(0.21+breeze*0.31);
		VERTEX.x+=f;
		VERTEX.y+=sin(TIME*2.05+phase)*leaf_weight*0.074;
		VERTEX.z+=f*0.19;
	} else if (mat_id==5.0) {
		float wave=sin(8.7*UV.x-5.16*TIME+phase);
		VERTEX.z+=leaf_weight*(wave*0.119+breeze*0.11)*gust;
		VERTEX.y+=leaf_weight*0.06*(breeze+wave*0.75)*gust;
	}
	place=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}
void fragment() {
	if (!FRONT_FACING) {
		NORMAL=-NORMAL;
	}
	float k=round(mat_id);
	vec3 dye=COLOR.rgb;
	float rough=0.84;
	float metal=0.0;
	vec3 flame=vec3(0.0);
	float detail=simple ? 0.0 : 1.0-smoothstep(23.0,64.0,distance(CAMERA_POSITION_WORLD,place));
	float fleck=0.0;
	if (detail>0.0) {
		fleck=sand(UV*29.0+vec2(0.16,0.21))-0.5;
	}
	if (k==0.0 || k==12.0 || k==13.0) {
		// 岩层绕弯，泥苔沿细缝淤积。脚下为纵横错开的青板切面。
		vec2 ground=k==0.0 ? place.xz+place.y*0.23 : UV;
		float tide=sand(ground*0.196);
		float stone=sand(ground*2.3+tide*0.44);
		float wet=smoothstep(0.54,0.88,tide+stone*0.22);
		dye*=0.81+0.18*tide+0.16*stone;
		if (k==12.0 && detail>0.0) {
			vec2 tile=ground*vec2(0.74,1.07)+vec2(tide*0.23,stone*0.022);
			tile.x+=floor(tile.y)*0.413;
			vec2 g=abs(fract(tile)-0.5);
			float joint=smoothstep(0.477,0.498,max(g.x,g.y));
			float pool=smoothstep(0.31,0.78,stone+tide*0.18);
			dye*=1.0+detail*(0.12*(hash21(floor(tile))-0.4)-0.28*joint+fleck*0.066);
			dye=mix(dye,vec3(0.25,0.43,0.305),detail*joint*pool*0.43);
			dye+=vec3(0.078,0.069,0.036)*detail*
				smoothstep(0.64,0.86,sand(ground*0.54+TIME*0.062))*(1.0-night);
		} else {
			float strata=sin(place.y*5.3+tide*3.7+stone*0.83);
			dye*=0.95+0.064*strata;
		}
		dye=mix(dye,dye*vec3(0.76,0.91,0.92),wet);
		rough=mix(0.93,0.49,wet*detail);
	} else if (k==1.0 || k==14.0) {
		float grain=sin(UV.x*35.0+sin(UV.y*2.8+phase*0.13)*2.2);
		dye*=0.99+grain*.051+fleck*0.088*detail;
		if(k==14.0) {
			float board=smoothstep(.463,.5,abs(fract(UV.x*2.08)-.5));
			dye*=1.0-board*0.34;
		}
		rough=0.67;
	} else if (k==2.0) {
		metal=0.61;
		rough=0.39;
		dye*=1.0+fleck*.08;
	} else if (k==3.0 || k==4.0 || k==5.0) {
		vec3 ray=observer-CAMERA_POSITION_WORLD;
		float loc=dot(place-CAMERA_POSITION_WORLD,ray)/max(.0001,dot(ray,ray));
		float mask=distance(place,CAMERA_POSITION_WORLD+ray*clamp(loc,0.0,1.0));
		if (loc<1.12 && loc>0.0 && mask<1.18) {
			float opacity=mix(0.07,1.0,smoothstep(.57,1.17,mask));
			if(shade_dots(FRAGCOORD.xy)>opacity) {discard;}
		}
		if (k==3.0) {
			float veins=abs(sin((UV.y+abs(UV.x-.5)*.18)*74.0));
			dye*=1.0+0.082*detail*(veins-.6);
			dye=mix(dye,vec3(.84,.9,.54),0.13*smoothstep(.8,1.,UV.y));
			flame=dye*(.041+night*.027);
		} else if(k==4.0) {
			flame=dye*(0.087+.18*night);
		} else {
			dye*=1.0+fleck*.22*detail;
		}
	} else if (k==6.0 || k==10.0 || k==11.0) {
		rough=k==11.0?.63:.23;
		dye*=1.0+fleck*.042;
		if(k==11.0) {dye*=.975+.044*sin(UV.y*76.0);}
	} else if (k==7.0) {
		float warp=sin(UV.x*116.0)*sin(UV.y*164.0);
		dye*=1.0+warp*.079*detail;
	} else if (k==8.0) {
		flame=dye*(.33+night*.94+.04*sin(TIME*3.0+phase));
	} else if (k==9.0) {
		dye*=1.0+.065*fleck;
		flame=dye*.083;
	}
	if (!OUTPUT_IS_SRGB) {dye=pow(max(dye,vec3(0.0)),vec3(2.2));}
	ALBEDO=dye;
	ROUGHNESS=rough;
	METALLIC=metal;
	SPECULAR=metal*.26+.26;
	EMISSION=flame;
}
