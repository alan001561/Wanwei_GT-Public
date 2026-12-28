shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform int family = 0;
uniform bool economical = false;
uniform float night : hint_range(0.0,1.0) = 0.0;
uniform vec3 origin_m;
uniform float pond_progress = -1.0;
varying vec3 point;
varying vec3 world_normal;
varying float distance_m;

float noise_hash(vec2 p) {
	vec3 v = fract(vec3(p.xyx) * vec3(.1031,.1030,.0973));
	v += dot(v, v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}
float wash(vec2 q) {
	vec2 cell = floor(q);
	vec2 z = fract(q);
	z = z*z*(3.0-2.0*z);
	return mix(mix(noise_hash(cell),noise_hash(cell+vec2(1,0)),z.x),
		mix(noise_hash(cell+vec2(0,1)),noise_hash(cell+vec2(1,1)),z.x),z.y);
}
float ink(float t, float width) {
	float fw = max(fwidth(t),0.0005);
	return 1.0-smoothstep(width,width+fw,abs(t));
}
void vertex() {
	// 纹理固定在盐渡坐标内，随宿主整体平移，母件之间连续。
	point = (MODEL_MATRIX[3].xyz - origin_m) + mat3(MODEL_MATRIX) * VERTEX;
	world_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
	distance_m = length((MODELVIEW_MATRIX * vec4(VERTEX,1.0)).xyz);
	if (family == 15 || family == 10) {
		float tip = pow(clamp(UV.y,0.0,1.0),1.68);
		float q = TIME*1.93 + mod(point.x,16.0)*.67 + mod(point.z,16.0)*.72;
		VERTEX.x += cos(q)*tip*.025;
		VERTEX.z += sin(q+UV.x*2.6)*tip*(family==15 ? .084 : .027);
	}
	if (family == 14) {
		float shift = TIME*10.4+VERTEX.x*19.31+VERTEX.z*7.86;
		VERTEX.y += (.046+.06*sin(shift))*UV.y*UV.y;
		VERTEX.x += .036*UV.y*sin(shift*.8);
	}
	if (family == 4 || family == 12) {
		VERTEX.y += .027*sin(point.x*.72+TIME*1.27)+.02*cos(point.z*.53-TIME);
	}
}
void fragment() {
	// 兼容渲染器在进入片元函数前已按朝向调整 NORMAL。这里只处理自算的世界法向。
	vec3 p = point;
	vec3 n = normalize(world_normal)*(FRONT_FACING ? 1.0 : -1.0);
	float grazing = clamp(1.0-abs(dot(normalize(NORMAL),VIEW)),0.0,1.0);
	vec3 base = COLOR.rgb;
	float close = 1.0-smoothstep(3.8,14.0,distance_m);
	float local = 1.0-smoothstep(19.0,69.0,distance_m);
	float salt = 0.0;
	float rough = .82;
	float metal = 0.0;
	float wet = 0.0;
	vec3 lamp = vec3(0.0);
	vec2 flat_uv = p.xz+vec2(.28,.61)*p.y;
	vec2 stone_uv = vec2(p.x*.73+p.z*.48,p.y+.072*p.x+.043*p.z);
	vec2 uv = mix(stone_uv,flat_uv,smoothstep(.25,.76,abs(n.y)));
	float far_wash = wash(uv*.29);
	float fleck = .5;
	if (!economical && local>.001) {
		fleck = wash(uv*19.4);
	}
	if (family == 0 || family == 1 || family == 3 || family == 11 || family == 21) {
		// 从同一地下河沉积出来的浅盐层、暗页岩、凿痕和潮沟。
		float fold = p.y+.056*p.x+.047*p.z+2.13*sin(.089*p.x+.051*p.z)
			+.41*sin(p.z*.45+p.x*.37)+.32*far_wash;
		if (family==0 || family==1) {
			fold = .38*p.x-.26*p.z+1.26*sin(p.x*.4+p.z*.274)+far_wash*1.77;
		}
		float strata = sin(fold*3.38+sin(fold*.75)*2.);
		float curl = sin(fold*8.72+2.45*far_wash);
		float crack = ink(strata-.23,.025)*local;
		float lamina = ink(curl-.18,.072)*local;
		base *= .93+.08*far_wash+.031*strata+.022*curl+.052*(fleck-.5)*local;
		base *= 1.-.12*crack;
		float ledge = smoothstep(.36,.87,n.y);
		if (family==3) {
			float seam = smoothstep(.68,.89,cos(.928*fold+.46*sin(fold)));
			base = mix(base,vec3(.55,.70,.76),.28*seam+.12*ledge);
			base *= .82+.17*ledge+.08*far_wash;
		}
		if (family==0 || family==3) {
			salt = lamina*(.063+.057*ledge);
			float damp = smoothstep(.68,.88,far_wash+strata*.082)*local;
			base = mix(base,base*vec3(.69,.82,.89),damp*.57);
			wet = .36*damp;
		}
		if (family==21) {
			wet=.53;
			base *= .98+.064*sin(p.x*47.12+p.z*23.5);
		}
	} else if (family==2 || family==22 || family==23) {
		float facet = pow(grazing,3.);
		float glint = smoothstep(.87,.97,sin(uv.x*21.7+uv.y*16.4+TIME*1.08+far_wash*3.7));
		base = mix(base,vec3(.87,.95,.96),.19*facet);
		base *= .93+.07*far_wash;
		salt = close*(.04+.105*glint+.085*facet);
		rough = .52;
	} else if (family==4 || family==17 || family==12 || family==20) {
		// 兼容渲染器下使用双层解析水纹与岩层投影，不读取屏幕。
		vec2 v = family==20 ? stone_uv.yx*2. : flat_uv;
		float sweep = sin(v.x*1.8+v.y*1.17+.57*sin(v.x*.83+TIME)+TIME*.56);
		float fine = sin(v.y*4.27-v.x*.73+1.04*sweep-TIME*1.26);
		float play = wash(v*vec2(.61,2.4)+vec2(-.26,.11)*TIME);
		float line = ink(sweep+.54*fine+play*.48,.062);
		float strip = wash(vec2(v.x*.107+play*.118,v.y*.27+TIME*.081));
		base *= .74+.28*strip+.22*play+.062*fine;
		vec3 t = vec3(.38,.78,.82);
		float bright = pow(grazing,2.7);
		base = mix(base,t,.24*bright+.22*line*(.36+.64*local));
		base += vec3(.041,.111,.13)*smoothstep(.66,.88,strip);
		lamp = base*(.23+.14*night)+.031*line*t;
		rough = .38;
		if (family==12) {
			lamp += base*.14;
			base *= .88+.1*sweep;
		}
		if (family==17 && pond_progress>=0.0) {
			// 积液期的水头沿等深线向岸边推开，蒸发时贴壁析出细小盐星。
			float surge=clamp(pond_progress*7.0,0.0,1.0);
			float rim=1.0-UV.y;
			float front=1.0-smoothstep(.018,.069,abs(rim-surge+.019*fine));
			float foam=front*(1.0-smoothstep(.88,1.0,surge));
			float grains=smoothstep(.69,.97,pond_progress)*smoothstep(.3,.85,rim);
			float crystals=economical ? .48 : smoothstep(.55,.75,fleck+fine*.11);
			base=mix(base,vec3(.74,.91,.86),.48*foam+.57*grains*crystals);
			lamp+=vec3(.033,.056,.054)*(foam+grains*crystals);
		}
		if (family==20) {
			base += vec3(.09,.13,.15)*sin(v.x*8.+TIME*6.+play);
		}
	} else if (family==5) {
		vec2 grain_uv=vec2(uv.x+uv.y*.24,uv.y-.19*uv.x);
		float grain = sin(42.*grain_uv.y+4.1*far_wash+1.3*sin(7.*grain_uv.y+grain_uv.x*.61));
		float annual = smoothstep(.73,.96,grain)*local;
		base *= .91+.15*far_wash-.119*annual+.04*fleck;
		rough = .69;
	} else if (family==6 || family==7 || family==19) {
		float edge=pow(grazing,3.1);
		rough = family==7 ? .47 : .36;
		metal = family==7 ? .4 : .0;
		base *= .92+.11*far_wash+.04*fleck;
		base += vec3(.093,.076,.05)*edge;
		if (family==7) {
			base = mix(base,vec3(.21,.39,.41),smoothstep(.75,.93,far_wash+fleck*.09)*.46);
		}
	} else if (family==8 || family==15 || family==18) {
		float weave = sin(uv.x*128.)*cos(uv.y*132.);
		base *= .92+.05*far_wash+.05*fleck+.037*close*weave;
		if (family==15) {
			float hem=ink(UV.y-.9,.016);
			base = mix(base,vec3(.966,.78,.48),.62*hem);
		}
	} else if (family==9 || family==14 || family==24) {
		float spin = .031*sin(TIME*3.1+p.x)+.026*sin(TIME*5.3+p.z);
		float paper = family==9 ? .84+.09*cos(78.3*p.y) : 1.;
		lamp=base*vec3(.94,.81,.59)*paper*(.64+.27*night+spin);
		base *= .33;
	}
	if (economical) {
		base=min(base,vec3(.827,.856,.87));
		salt*=.47;
		rough=max(.61,rough);
	}
	// 贴近盐花才有掠射的亮边，蓝色反光从下方缓慢掠过岩壁。
	float ripple = max(0.,sin(p.x*.51+p.z*.32-p.y*.46+TIME*.52));
	float reflected = smoothstep(.72,.995,ripple)*(1.-smoothstep(-12.,7.,p.y))*(1.-abs(n.y));
	lamp += vec3(.025,.074,.113)*reflected;
	lamp += vec3(.75,.9,1.)*salt;
	float mist = smoothstep(25.,375.,distance_m)*.43;
	base = mix(base,vec3(.25,.39,.53),mist);
	vec3 color = base*vec3(.98,1.,1.)*(1.-night*.055);
	ALBEDO = OUTPUT_IS_SRGB ? color : pow(max(color,vec3(.0)),vec3(2.2));
	EMISSION = OUTPUT_IS_SRGB ? lamp : pow(max(lamp,vec3(.0)),vec3(2.2));
	ROUGHNESS = max(.28,rough-wet);
	METALLIC = metal;
	SPECULAR = economical ? .17 : .31;
}
