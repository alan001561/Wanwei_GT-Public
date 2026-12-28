extends RefCounted

## 一栋一批，UV 按米展开；第二通道记录工艺与铺砌宽度。
enum { WOOD, LIME, SLATE, TILE, BRASS, LINEN, LIGHT, PAVING, DECK, GLAZE, BEACON, CURB }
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
		vec2 st = p*vec2(.33,.55);
		vec3 wood = texture(timber_d,st).rgb;
		shade *= (.86+.12*bend+.031*lines)*clamp(.61+dot(wood,vec3(1.58)),.67,1.17);
		rough = .29+.58*texture(timber_r,st).r;
		detail = texture(timber_n,st).rgb;
		if (k == 8) {
			// 长板顺坡。行与行错开半板，龙骨上落双排暗铜钉。
			float row = floor(p.y/.29);
			float span = 2.86;
			vec2 joint = vec2(p.x+mod(row,2.)*span*.5,p.y);
			vec2 repeat_m = vec2(span,.29);
			vec2 piece = floor(joint/repeat_m);
			float board = hash21(piece+vec2(42.,7.));
			vec2 side = fract(joint/repeat_m)-.5;
			vec2 inset = abs(side)*repeat_m;
			vec2 end = .5*repeat_m-inset;
			vec2 fw = max(fwidth(p),vec2(.0001));
			vec2 fill = smoothstep(vec2(.001),.008+fw,end);
			float seam = mix(.34,1.,fill.x*fill.y);
			vec2 bevel = sign(side)*(1.-smoothstep(vec2(.002),vec2(.016),end));
			bevel *= 1.-smoothstep(vec2(.005),vec2(.045),fw);
			float peg = length(end-vec2(.065,.051));
			float t = 1.-smoothstep(.009,.013+fw.x*.5,peg);
			t *= 1.-smoothstep(.006,.04,fw.x);
			vec2 grain_uv = p*vec2(.267,.36)+vec2(board,.07*row);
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
			detail.rg = .5+(detail.rg-.5)*1.42;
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
	if ((k == 7 || k == 11) && night > .001) {
		vec2 a = ground_xz - stall_lamps.xy;
		vec2 b = ground_xz - stall_lamps.zw;
		float pool = max(0.,1.-.07*dot(a,a)) + max(0.,1.-.07*dot(b,b));
		EMISSION = vec3(1.,.62,.31)*night*pool*pool*(.028+.128*col);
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
