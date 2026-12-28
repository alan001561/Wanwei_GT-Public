shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// 以本地米制坐标进行投影，宿主平移不改变纹理。UV.x 是工艺，UV.y 是自由布边权重。
uniform float night : hint_range(0.0, 1.0) = 0.0;
uniform bool simple = false;
varying vec3 local_p;
varying vec3 local_n;
varying float fibre;
varying float kind;

float hash21(vec2 p){
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031,0.1030,0.0973));
	q += dot(q, q.yzx + 31.32);
	return fract((q.x+q.y)*q.z);
}

float grain(vec2 p){
	vec2 u = fract(p);
	vec2 i = floor(p);
	u = u*u*(3.0-2.0*u);
	return mix(mix(hash21(i),hash21(i+vec2(1.0,0.0)),u.x),
		mix(hash21(i+vec2(0.0,1.0)),hash21(i+vec2(1.0)),u.x),u.y);
}

void vertex(){
	kind = UV.x;
	fibre = UV.y;
	local_p = VERTEX;
	local_n = NORMAL;
	if (fibre > 0.0) {
		float a = TIME*1.62 + VERTEX.x*0.82 - VERTEX.z*0.67 + VERTEX.y*1.04;
		VERTEX.xz += fibre * vec2(sin(a)*0.077, cos(1.23*a)*0.133);
		VERTEX.y += fibre * 0.028 * sin(1.7*a);
	}
	if (abs(kind-10.0)<0.25) {
		VERTEX.y += sin(VERTEX.x*4.8+TIME)*0.0055;
	}
}
void fragment(){
	vec3 face = abs(local_n);
	vec2 uv = (face.y>face.x && face.y>face.z) ? local_p.xz : vec2((face.x>face.z)?local_p.z:local_p.x,local_p.y);
	vec3 ink = COLOR.rgb;
	float fleck = grain(uv*1.81);
	float rough = 0.87;
	float metal = 0.0;
	vec3 glow = vec3(0.0);
	float far_fade = 1.0 - smoothstep(22.0,76.0,length(VERTEX));
	float small = 0.5;
	if (!simple && far_fade>0.001) {
		small = mix(0.5,grain(uv*34.6),far_fade);
	}
	int k = int(round(kind));
	if (k==0 || k==1 || k==12) {
		vec2 unit = (k==0) ? vec2(1.39,0.562) : vec2(1.63,0.9);
		vec2 p = uv/unit;
		p.x += floor(p.y)*0.5;
		vec2 edge = min(fract(p),1.0-fract(p))*unit;
		float w = max(fwidth(p.x),fwidth(p.y));
		float mortar = 1.0 - smoothstep(0.008,0.019+w*0.6,min(edge.x,edge.y));
		mortar *= 1.0-smoothstep(.035,.14,w);
		ink *= 0.872 + 0.116*hash21(floor(p)) + 0.086*fleck + 0.057*small;
		ink *= 1.0-0.255*mortar;
		rough = 0.83+0.12*mortar;
		if (k==1 || k==12) {
			float wet = smoothstep(.65,.9,grain(uv*.27)+.1*fleck);
			ink *= mix(vec3(1.0),vec3(.72,.79,.87),wet);
			rough -= wet*.43;
		}
	} else if(k==2) {
		float v = local_p.y*2.24 + sin(local_p.x*.15+local_p.z*.25)*2.42 + fleck*.4;
		ink *= .853+grain(vec2(v*.43,uv.x*.097))*.226 + .055*sin(v)+small*.073;
		ink += vec3(.082,.044,.021)*smoothstep(.935,.995,sin(v*.665));
	} else if(k==3) {
		float w = sin(uv.x*39.0+fleck*6.5);
		ink *= .905+grain(uv*vec2(15.5,.59))*.125 + .071*w*far_fade;
		rough = .72;
	} else if(k==4) {
		metal = .63;
		rough = .32+.19*fleck;
		ink *= .89+.16*small;
	} else if(k==5) {
		rough = .257;
		ink *= .962+.075*fleck;
	} else if(k==6 || k==8) {
		float thread = sin(uv.x*132.0)*sin(uv.y*106.0);
		ink *= .962+.058*fleck+.023*thread*far_fade;
		rough = .83;
		glow += ink*.053;
	} else if(k==7 || k==11) {
		float breath = sin(local_p.x*2.4+TIME*2.7+local_p.z)*.026;
		glow += ink*(k==7 ? .86+night*.36+breath : .16+night*.63);
		rough = .35;
	} else if(k==9 || k==14) {
		ink *= .945+.108*fleck;
		glow += ink*(k==14?.16:.056);
		rough = .64;
	} else if(k==10) {
		float ripple = grain(uv*vec2(.93,5.73)+vec2(.22,-.61)*TIME);
		ink = mix(ink,vec3(.61,.91,.83),.43*smoothstep(.7,.89,ripple));
		rough = .19;
		metal = .19;
		glow += ink*.17;
	} else {
		ink *= .837+.26*small;
		rough = .91;
	}
	if (!FRONT_FACING) {NORMAL = -NORMAL;}
	// 天窗穿过风塔百叶的暖斑和低层的青色返光。
	float light_path = smoothstep(.81,.92,grain(local_p.xz*.083 + vec2(TIME*.023,.0)));
	float below = 1.0-smoothstep(-9.2,-1.0,local_p.y);
	glow += ink * mix(vec3(.074,.056,.061),vec3(.07,.12,.141),below);
	glow += vec3(1.0,.74,.29)*light_path*face.y*(1.0-night)*(1.0-below)*.133;
	ink *= mix(vec3(1.0),vec3(.77,.81,.96),night);
	if (!OUTPUT_IS_SRGB) {
		ink = pow(max(ink,vec3(0.0)),vec3(2.2));
		glow = pow(max(glow,vec3(0.0)),vec3(1.84));
	}
	ALBEDO = ink;
	ROUGHNESS = rough;
	METALLIC = metal;
	EMISSION = glow;
}
