extends RefCounted

## 一栋一批，UV 按米展开；第二通道记录工艺与铺砌宽度。
enum { WOOD, LIME, SLATE, TILE, BRASS, LINEN, LIGHT, PAVING, DECK, GLAZE, BEACON, CURB, WINDOW, ASHLAR, BAMBOO, SAILCLOTH }
const CEDAR := Color("#995432")
const INK := Color("#432927")
const JADE := Color("#326467")
const GOLD := Color("#e5ab56")
const CORD := Color("#bd8954")
const ROCK := Color("#516e70")
const RED := Color("#bc4130")
const PAPER := Color("#ffac4a")
var points := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var uv := PackedVector2Array()
var craft := PackedVector2Array()
var indices := PackedInt32Array()


static func finish_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform float night : hint_range(0,1) = 0.0;
uniform vec4 stall_lamps = vec4(1.e5);
uniform float rain : hint_range(0,1) = 0.0;
uniform sampler2D timber_d : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D timber_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D timber_r : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D quay_d : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D quay_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D quay_r : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D slate_d : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D slate_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D slate_r : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec2 plan;
varying vec2 ground_xz;
void vertex() {
	plan = VERTEX.xz;
	ground_xz = (MODEL_MATRIX * vec4(VERTEX,1.)).xz;
}
float hash21(vec2 p) {
	vec3 v = fract(p.xyx * vec3(.1031,.1030,.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}
float grain(vec2 p) {
	vec2 i = floor(p), f = smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(hash21(i),hash21(i+vec2(1,0)),f.x),
	           mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),f.x),f.y);
}
void fragment() {
	int k = int(UV2.x + .5);
	// 同高的交叉街巷共用岛内砌缝，不受相邻路段朝向或总装平移影响。
	vec2 p = k == 7 ? plan : UV;
	// 岛内米制坐标贯通平甲板和坡道，不随相机、原点重定位或网格拆分漂移。
	bool pier = k == 8 && plan.x > -96.01 && plan.x < -71.99 && abs(plan.y-64.) < 8.01;
	if (pier) { p = vec2(plan.x+96.,72.-plan.y); }
	float fleck = grain(p*19.);
	float wash = grain(p*1.7);
	float shade = .88 + .12 * fleck + .11 * wash;
	float rough = .8;
	vec3 col = COLOR.rgb;
	vec3 detail = vec3(.5,.5,1.);
	vec2 dx = dFdx(p), dy = dFdy(p);
	vec3 sx = dFdx(VERTEX), sy = dFdy(VERTEX);
	if (k == 0 || k == 8) {
		float bend = grain(p*vec2(.75,5.));
		float lines = sin(p.y*103.+bend*6.0+sin(p.x*1.7))*(1.-smoothstep(.013,.046,fwidth(p.y)));
		if (k == 0) {
			vec2 st = p*vec2(.33,.55);
			vec3 wood = texture(timber_d,st).rgb;
			shade *= (.86+.12*bend+.031*lines)*clamp(.61+dot(wood,vec3(1.58)),.67,1.17);
			rough = .29+.58*texture(timber_r,st).r;
			detail = texture(timber_n,st).rgb;
		} else {
			// 桥头按半榀错缝，三组板长打散原先每两行重复的钉阵。其余桥面仍按原尺寸。
			vec3 wood;
			float row = floor(p.y/.29);
			float span = 2.86;
			float shift = mod(row,2.) * span * .5;
			float lot = hash21(vec2(row,57.));
			if (pier) {
				span = 1.5 * (2.+floor(lot*2.65));
				shift = 1.5 * floor(hash21(vec2(row,28.))*round(span/1.5)) - .5;
			}
			vec2 joint = vec2(p.x+shift,p.y);
			vec2 repeat_m = vec2(span,.29);
			vec2 piece = floor(joint/repeat_m);
			float board = hash21(piece+vec2(42.,7.));
			vec2 side = fract(joint/repeat_m)-.5;
			vec2 inset = abs(side)*repeat_m;
			vec2 end = .5*repeat_m-inset;
			if (pier) {
				// 码头尽端、坡脚和坡顶都留真实端缝，水边首板完整收口。
				end.x = min(end.x, min(min(p.x,abs(p.x-13.)),24.-p.x));
			}
			vec2 fw = max(fwidth(p),vec2(.0001));
			vec2 fill = smoothstep(vec2(.001),.008+fw,end);
			float seam = mix(.34,1.,fill.x*fill.y);
			if (pier) {
				// 保持约 8 mm 的物理缝宽。远处只按一个像素内的覆盖率扣除亮度。
				vec2 cover = (1.-smoothstep(vec2(.0015),.009+.54*fw,end))*min(vec2(1.),.011/fw);
				seam = 1.-.69*max(cover.x,cover.y);
			}
			vec2 bevel = sign(side)*(1.-smoothstep(vec2(.002),vec2(.016),end));
			bevel *= 1.-smoothstep(vec2(.005),vec2(.045),fw);
			float peg = length(end-vec2(.065,.051));
			float t = 1.-smoothstep(.009,.013+fw.x*.5,peg);
			t *= 1.-smoothstep(.006,.04,fw.x);
			vec2 grain_uv = p*vec2(.267,.36)+vec2(board,.07*row);
			if (pier) {
				grain_uv += vec2(.31*lot,.59*board);
			}
			wood = textureGrad(timber_d,grain_uv,dx*vec2(.267,.36),dy*vec2(.267,.36)).rgb;
			vec3 cedar = mix(col*vec3(.38,.32,.28),wood*vec3(1.17,1.,.84),.64);
			float salt = smoothstep(.31,.77,grain(p*vec2(.54,1.46))+.15*board);
			float stain = smoothstep(.29,.88,grain(p*.49)+.22*(1.-seam));
			cedar = mix(cedar,vec3(dot(cedar,vec3(.27,.62,.11)))*vec3(.88,.96,.98),.38*salt);
			col = mix(cedar*(.73+.37*board)*seam*(1.-.22*stain),vec3(.062,.043,.027),t);
			rough = .48+.32*textureGrad(timber_r,grain_uv,dx*vec2(.267,.36),dy*vec2(.267,.36)).r-.12*stain;
			detail = textureGrad(timber_n,grain_uv,dx*vec2(.267,.36),dy*vec2(.267,.36)).rgb;
			detail.rg += .27*bevel;
			METALLIC = .43*t;
			shade = .88+.08*bend+.08*wash+.05*lines;
			if (pier) {
				float abeam = abs(plan.y-64.);
				float rail = p.x > 13. ? 4. : 8.;
				float shore = min(p.x,rail-abeam);
				float scuff = 1.-smoothstep(.52,2.85,abeam+.42*(wash-.5));
				float wet_edge = 1.-smoothstep(.06,1.44,shore + .54*(stain-.5) + .22*(wash-.5));
				float capillary = 1.-smoothstep(.01,.17+.11*bend,end.x);
				float soaked = clamp(wet_edge*(.69+.31*wash)+capillary*(.17+.26*salt),0.,1.);
				float scour = scuff*(.32+.52*bend+.16*wash)*(1.-soaked);
				col *= mix(vec3(1.),vec3(.59,.67,.71),soaked);
				col *= mix(vec3(.96,.95,.94),vec3(1.31,1.22,1.09),scour);
				rough -= .18*soaked+.13*scour;
				detail.rg = .5+(detail.rg-.5)*(1.-.31*scour);
				// 石灯座、系船柱与绳盘只在甲板局部形成贴地暗部，不叠加透明面。
				float lamp = length(vec2(plan.x+94.,abeam-4.3));
				float post_x = min(abs(plan.x+95.2),min(abs(plan.x+90.6),abs(plan.x+85.5)));
				float posts = length(vec2(post_x,abeam-6.15));
				float foot = min(lamp-.44,posts-.39);
				float contact = 1.-smoothstep(-.025,.285,foot);
				float spread = 1.-smoothstep(.01,.68,foot);
				float coil = length((plan-vec2(-94.96,67.69))*vec2(.93,1.15));
				float rope = smoothstep(.06,.19,coil)*(1.-smoothstep(.38,.54,coil));
				shade *= 1.-.39*contact-.14*spread-.23*rope;
				// 暗铜钉上的暖色反光与木端光泽分开。
				col = mix(col,vec3(.19,.126,.074),t*.74);
				rough = mix(rough,.32,t);
			}
		}
	} else if (k == 7 || k == 2) {
		rough = .72-.42*smoothstep(.46,.85,wash);
		shade *= .82+.23*wash+.09*fleck;
		if (k == 7) {
			vec2 st = p*.26;
			vec3 stone = texture(quay_d,st).rgb;
			float age = grain(p*.23);
			vec3 patina = mix(vec3(.55,.60,.62),vec3(.71,.74,.68),age);
			col = mix(col*vec3(.58,.54,.53),stone*patina,.84);
			rough = .45*rough+.47*texture(quay_r,st).r+.08*age;
			detail = texture(quay_n,st).rgb;
			// Soft bevels and worn slabs. Keep the scale of the existing masonry;
			// use stone pores, local traffic and runoff rather than a second grid of joints.
			float far_stone=smoothstep(9.,38.,length(VERTEX));
			vec2 twist=vec2(.819*p.x+.574*p.y,.819*p.y-.574*p.x);
			float grit=grain(twist*48.7);
			float silt=grain(twist*1.03+.31*wash);
			float chalk=grain(twist*.41+wash*.14);
			float wear=smoothstep(.39,.76,.7*chalk+.30*silt);
			float nick=(1.-smoothstep(.03,.22,dot(stone,vec3(.25,.54,.21))))*(1.-far_stone);
			float bruise=nick*smoothstep(.51,.74,.43*wash+.57*silt);
			col=mix(col,col*vec3(.58,.74,.57),bruise*.68);
			col*=mix(vec3(.74,.85,.90),vec3(1.10,1.03,.89),chalk)*(.79+.14*wash+.18*silt+.11*wear);
			col*=1.+.112*(grit-.5)*(1.-far_stone)*(1.-smoothstep(.011,.041,max(length(dx),length(dy))));
			col=mix(col,vec3(.176,.19,.18)*(.76+.28*chalk),.44*far_stone);
			rough=clamp(.66*rough+.29+.08*bruise-.086*wear,.47,.89);
			detail.rg=.5+(detail.rg-.5)*(.84-.29*wear)*(1.-.63*far_stone);
			if (p.x >= -72.01 && p.x < -64. && abs(p.y-64.) < 8.01) {
				// 潮气从坡口和两侧石缘内渗；石材暗部先吸水，棱角和常走的位置偏干。
				float abeam = abs(p.y-64.);
				float sea = min(p.x+72.,8.-abeam);
				float d = length(vec2(p.x+71.5,abeam-4.3))-.445;
				float toe = 1.-smoothstep(-.035,.23,d);
				float halo = 1.-smoothstep(.0,.85,d);
				float rim = (1.-smoothstep(.17,2.60,sea+1.31*(wash-.5)+.35*(fleck-.5)))*(1.-smoothstep(-68.,-64.,p.x));
				float pores = 1.-smoothstep(.20,.58,dot(stone,vec3(.27,.62,.11)));
				float path = (1.-smoothstep(.54,2.75,abeam+.43*(wash-.5)))*(1.-smoothstep(2.4,6.0,p.x+72.));
				float damp = clamp((rim+.38*halo)*(.39+.61*pores)*(1.-.37*path),0.,1.);
				col *= mix(vec3(1.),vec3(.48,.61,.67),damp);
				shade *= (1.-.42*toe-.17*halo)*(1.+.085*path);
				rough -= .19*damp+.07*path;
			}
		}
	} else if (k == 11) {
		float joint = abs(fract((p.x+.16)/.82)-.5);
		float border = smoothstep(.483-fwidth(p.x),.5,joint)*(1.-smoothstep(.026,.14,fwidth(p.x)));
		vec2 st = p*vec2(.36,.51);
		float block = hash21(vec2(73.,floor((p.x+.16)/.82)));
		col = mix(vec3(.17,.19,.186),texture(quay_d,st).rgb*.62,.67);
		shade = (.78+.26*block+.1*wash)*(1.-.53*border);
		detail = texture(quay_n,st).rgb;
		rough = .65+.13*block;
	} else if (k == 3) {
		vec2 st = p*.32;
		rough = .19+.33*texture(slate_r,st).r;
		shade *= .77+.17*wash+.55*texture(slate_d,st).r;
		detail = texture(slate_n,st).rgb;
	} else if (k == 4 || k == 9) {
		METALLIC = k == 4 ? .64 : .1;
		rough = .24+.12*fleck;
	} else if (k == 5) {
		shade *= .9+.08*sin(p.x*25.)+.06*fleck;
	} else if (k == 6) {
		float fibers = .025*cos(p.y*68.)*(1.-smoothstep(.017,.051,fwidth(p.y)));
		float paper = .75+.17*wash+.1*grain(p*vec2(4.,.8))+fibers;
		shade *= paper;
		EMISSION = col*vec3(1.,.62,.27)*(.045+night*.86)*shade;
	} else if (k == 12) {
		// Lattice stays legible beyond the mesh trim distance. The paper receives light from inside.
		float pick = fract(UV2.y);
		bool library = UV2.y > .96;
		float h = hash21(vec2(47.,pick*39.));
		vec2 panes = p*vec2(10.,3.);
		vec2 fw = max(fwidth(panes),vec2(.001));
		vec2 edge = .5-abs(fract(panes)-.5);
		vec2 bars = (1.-smoothstep(vec2(.022,.021),vec2(.073,.048)+.41*fw,edge))*min(vec2(1.),.36/fw);
		float ribs = max(bars.x,bars.y*.85);
		float wick = smoothstep(.12,.44,night);
		float occupancy = library ? (.58+.35*h) : (.08+.78*smoothstep(.12,.54,pick));
		float amber = 1.-smoothstep(.07,.77,length((p-vec2(.27+.47*h,.32))*vec2(1.,.82)));
		float veil = mix(.52,1.,smoothstep(.04,.46,p.x+.24*h));
		float door = 1.-.23*smoothstep(.36,.62,grain(vec2(p.x*4.4,p.y*1.65)+pick*275.));
		float paper = mix(.63,1.,amber)*veil*door*(.91+.12*grain(p*21.));
		col = mix(col*vec3(.83,.92,1.),vec3(.13,.066,.044),ribs);
		EMISSION = mix(vec3(1.,.33,.092),vec3(1.,.62,.221),h)*wick*occupancy*paper*(1.6+1.3*amber)*(1.-.94*ribs);
		rough = .67;
	} else if (k == 13) {
		vec2 st = p*vec2(.31,.43);
		col *= .63+texture(quay_d,st).rgb*.99;
		float wetFoot = 1.-smoothstep(.0,1.,UV2.y);
		shade *= (.74+.33*wash+.08*fleck)*(1.-.27*wetFoot);
		rough = .78-.32*wetFoot;
		detail = texture(quay_n,st).rgb;
	} else if (k == 14) {
		// Split bamboo. Filter the alternating over-under weave by its footprint.
		vec2 twill=p*vec2(84.,155.);
		float clear=1.-smoothstep(.85,3.0,max(fwidth(twill.x),fwidth(twill.y)));
		float weave=sin(twill.x+.18*sin(twill.y))*sin(.5*twill.y);
		shade *= .76+.28*wash+.17*weave*clear;
		rough=.65;
	} else if (k == 15) {
		float stitch=1.-smoothstep(.0,.022+fwidth(p.x),abs(fract(p.x*3.)-.5));
		shade *= (.93+.13*wash-.32*stitch)*(.96+.036*sin(p.y*73.));
		rough=.83;
	} else if (k == 10) {
		// 一圈四道叠浪窗花，以连续的环向坐标过缝，不在每个面重启纹样。
		float a = p.x*6.2831853;
		float v = abs(p.y);
		float aa = clamp(fwidth(p.y),.001,.04);
		float arc = .18+.026*cos(12.*a);
		float trim = 1.-smoothstep(.006,.009+aa,abs(v-arc));
		float fillet = 1.-smoothstep(.003,.006+aa,abs(v-arc-.027));
		float ribs = pow(max(cos(16.*a),0.),24.);
		float braid = .5+.5*cos(p.y*142.);
		float falloff = 1.-smoothstep(.19,.435,v);
		float fibre = grain(vec2(p.x*312.,p.y*122.));
		float stamp = 1.-smoothstep(.009,.012+aa,abs(abs(sin(a*4.))*.105+v-.094));
		float ink = clamp(trim+.68*fillet+.96*stamp,0.,1.);
		col = mix(vec3(.93,.42,.103),vec3(.87,.097,.023),ink);
		shade = (.68+.33*falloff)*(.93+.07*braid-.22*ribs)*(.94+.11*fibre);
		EMISSION = col*vec3(1.,.77,.49)*(.065+1.24*night)*shade*(.46+.54*falloff);
		rough = .87;
	}
	// Derivatives give the actual tangent frame for both road coordinates and bent eaves.
	vec3 tu = cross(sy,NORMAL)*dx.x+cross(NORMAL,sx)*dy.x;
	vec3 tv = cross(sy,NORMAL)*dx.y+cross(NORMAL,sx)*dy.y;
	float factor = inversesqrt(max(1e-12,max(dot(tu,tu),dot(tv,tv))));
	vec2 bumps = (detail.rg-.5)*vec2(1.08,1.08);
	NORMAL = normalize(NORMAL+(tu*bumps.x+tv*bumps.y)*factor);
	float wet = rain * smoothstep(.12,.86,(INV_VIEW_MATRIX*vec4(NORMAL,0.)).y) *
		smoothstep(.08,.73,.64*wash+.36*grain(p*.43)) * (k == 6 || k == 10 ? 0. : 1.);
	ALBEDO = col * shade * (1.-.36*wet);
	ROUGHNESS = clamp(rough-.43*wet,.14,.96);
	// The combined road mesh can exceed the per-object light limit in Compatibility.
	// Use the two hanging lanterns' footprints for the local diffuse bounce.
	if (night > .001 && (k == 7 || pier) && plan.x < -66. && plan.x > -96.1 && abs(plan.y-64.)<8.1) {
		vec2 delta = vec2(plan.x+(pier ? 94. : 71.5),abs(plan.y-64.)-3.47);
		float pool = max(0.,1.-dot(delta,delta)*.066);
		EMISSION = vec3(1.,.54,.20)*night*pool*pool*(.024+.135*col)*shade;
	}
	if ((k == 7 || k == 11) && night > .001) {
		vec2 a = ground_xz - stall_lamps.xy;
		vec2 b = ground_xz - stall_lamps.zw;
		float pool = max(0.,1.-.07*dot(a,a)) + max(0.,1.-.07*dot(b,b));
		EMISSION += vec3(1.,.62,.31)*night*pool*pool*(.028+.128*col);
	}
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	var surfaces := {"timber":"dark_wooden_planks","slate":"patterned_slate_tiles","quay":"seaworn_stone_tiles"}
	var maps := {"d":"Diffuse","n":"nor_gl","r":"Rough"}
	for field: String in surfaces:
		for suffix: String in maps:
			var path := "res://districts/glass_tide/modules/03_streets/surfaces/%s/%s.jpg"%[surfaces[field],maps[suffix]]
			mat.set_shader_parameter(field+"_"+suffix,load(path))
	return mat


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color, kind := WOOD, span := 0.0, start := Vector2.ZERO) -> void:
	var n := (b-a).cross(d-a).normalized()
	var at := points.size()
	var u := Vector2(a.distance_to(b),0)
	var v := Vector2(0,a.distance_to(d))
	points.append_array([a,b,c,d])
	uv.append_array([start,start+u,start+u+v,start+v])
	for i in 4:
		normals.push_back(n)
		colors.push_back(tint)
		craft.push_back(Vector2(kind,span))
	indices.append_array([at,at+2,at+1,at,at+3,at+2])


func bar(a: Vector3,b: Vector3,width: float,thick: float,tint := CEDAR,kind := WOOD) -> void:
	var axis := (b-a).normalized()
	var side := axis.cross(Vector3.UP if absf(axis.y)<.99 else Vector3.BACK).normalized()
	var z := -side * width * .5
	var y := side.cross(axis) * thick * .5
	quad(a-z+y,b-z+y,b+z+y,a+z+y,tint,kind)
	quad(a+z-y,b+z-y,b-z-y,a-z-y,tint.darkened(.13),kind)
	quad(a+z+y,b+z+y,b+z-y,a+z-y,tint,kind)
	quad(a-z-y,b-z-y,b-z+y,a-z+y,tint,kind)
	quad(a-z-y,a-z+y,a+z+y,a+z-y,tint.darkened(.1),kind)
	quad(b+z-y,b+z+y,b-z+y,b-z-y,tint.darkened(.1),kind)


func rod(a: Vector3,b: Vector3,r: float,tint := CEDAR,kind := WOOD,sides := 8,end_radius := -1.0) -> void:
	var axis := (b-a).normalized()
	var u := axis.cross(Vector3.UP if absf(axis.y)<.99 else Vector3.BACK).normalized()
	var v := axis.cross(u)
	var r2 := r if end_radius < 0 else end_radius
	var prev := u
	for i in range(1,sides+1):
		var t := TAU*i/sides
		var q := u*cos(t)+v*sin(t)
		quad(a+q*r,b+q*r2,b+prev*r2,a+prev*r,tint,kind)
		prev = q
	for j in 2:
		var center := a if j==0 else b
		var normal := -axis if j==0 else axis
		var base := points.size()
		for i in sides:
			var t := TAU*i/sides
			var delta := Vector2(cos(t),sin(t))*(r if j==0 else r2)
			points.push_back(center+u*delta.x+v*delta.y)
			normals.push_back(normal)
			colors.push_back(tint)
			uv.push_back(delta)
			craft.push_back(Vector2(kind,0))
			if i>=2:
				indices.append_array([base,base+i-1+j,base+i-j])


## 旋坯：交替输入相对高度与半径，可回折收口，亦用于柱础、灯腹、碗沿。
func lathe(p: Vector3,profile: Array,tint: Color,kind: int,sides := 12) -> void:
	for i in sides:
		var a := TAU*i/sides
		var b := TAU*(i+1)/sides
		var u := Vector3(cos(a),0,sin(a))
		var v := Vector3(cos(b),0,sin(b))
		for j in range(0,profile.size()-2,2):
			var foot := p+Vector3.UP*float(profile[j])
			var top := p+Vector3.UP*float(profile[j+2])
			var r := float(profile[j+1])
			var s := float(profile[j+3])
			quad(foot+u*r,top+u*s,top+v*s,foot+v*r,tint,kind)


func hang(p: Vector3,scale: float) -> void:
	rod(p+Vector3.UP*.83*scale,p+Vector3.UP*.42*scale,.025*scale,CORD,LINEN,5)
	var profile := [-.43,.16,-.34,.29,-.14,.345,.14,.345,.34,.29,.43,.16]
	for j in profile.size():
		profile[j] *= scale
	lathe(p,profile,PAPER,LIGHT)
	for sign_y: float in [-1.,1.]:
		rod(p+Vector3.UP*sign_y*.39*scale,p+Vector3.UP*sign_y*.49*scale,.205*scale,RED,WOOD)
		rod(p+Vector3.UP*sign_y*.33*scale,p+Vector3.UP*sign_y*.35*scale,.302*scale,GOLD,BRASS,12)
	rod(p-Vector3.UP*.48*scale,p-Vector3.UP*.82*scale,.038*scale,RED,LINEN,7,.092*scale)
	rod(p-Vector3.UP*.54*scale,p-Vector3.UP*.59*scale,.07*scale,GOLD,BRASS)


func bake(parent: Node3D,label: String,mat: Material) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = craft
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,mat)
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = mesh
	parent.add_child(part)
	return part
