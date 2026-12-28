extends RefCounted

## 一栋一批，UV 按米展开；第二通道记录工艺与铺砌宽度。
enum { WOOD, LIME, SLATE, TILE, BRASS, LINEN, LIGHT, PAVING, DECK, GLAZE }
# 10..13 预留给绞糖桥。灯纸和窗纸不是火焰；独立记录压骨 / 窗格的连续 UV。
const SILK := 14
const WINDOW := 15
const QUAY := 16
const BROCADE := 17
const PATINA := 18
const SILL := 19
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
uniform float rain : hint_range(0,1) = 0.0;
uniform float lamp_fill : hint_range(0,1) = 0.0;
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
void vertex() {
	plan = VERTEX.xz;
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
	if (k == 0 || k == 8 || k == 16 || k == 19) {
		float bend = grain(p*vec2(.75,5.));
		float lines = sin(p.y*103.+bend*6.0+sin(p.x*1.7));
		vec2 st = p*vec2(.33,.55);
		vec3 wood = texture(timber_d,st).rgb;
		shade *= (.92 + .1*bend + .045*lines)*clamp(.67+dot(wood,vec3(1.7)),.73,1.33);
		rough = .19+.58*texture(timber_r,st).r;
		detail = texture(timber_n,st).rgb;
		if (k == 8 || k == 16) {
			col = mix(col,wood*vec3(2.,1.75,1.52),.49);
			rough -= .16*wash;
		}
		if (k == 16) {
			// 西端卸货灯的投影与磨亮的拖痕均锁在岛内甲板上；雨后缝内先积水。
			vec2 q = vec2(plan.x+94.,abs(plan.y-64.));
			float path = abs(q.y-2.35+.03*fleck);
			float scuff = (1.-smoothstep(.025,.17,path)) * (.35+wash*.65);
			float tide = (1.-smoothstep(.0,2.4,q.x+2.+wash*.55))+.2*rain;
			rough -= .15*scuff+.18*tide;
			shade *= (1.+.24*scuff)*(1.-.29*tide);
			vec2 lamp = q-vec2(.0,3.47);
			float falloff = max(0.,1.-.068*dot(lamp,lamp));
			EMISSION = col*vec3(1.,.5,.23)*falloff*falloff*night*(.09+.57*lamp_fill);
		}
		if (k == 19) {
			float edge = smoothstep(.79,1.16,abs(p.y-1.19));
			shade *= .92+.26*(1.-edge)*wash;
			rough -= .18*(1.-edge);
			EMISSION = col*vec3(.31,.15,.05)*night*(.32+.68*lamp_fill);
		}
	} else if (k == 7 || k == 2) {
		rough = .72-.42*smoothstep(.46,.85,wash);
		shade *= .82+.23*wash+.09*fleck;
		if (k == 7) {
			vec2 st = p*.26;
			col = mix(col,texture(quay_d,st).rgb*vec3(.76,1.03,1.1),.77);
			rough = .55*rough+.45*texture(quay_r,st).r;
			detail = texture(quay_n,st).rgb;
		}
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
		shade *= .94+.06*cos(p.y*68.);
		EMISSION = col*vec3(1.,.68,.28)*(.16+night*1.65)*shade;
	} else if (k == 14) {
		// 以一整圈的 UV 描绘竹骨、收口和灯芯；不依赖透明排序。
		float rib = smoothstep(.82,.98,cos(p.x*75.398));
		float edge = smoothstep(.19,.5,abs(p.y-.5));
		float paper = .93+.07*fleck-.37*rib-.23*edge;
		shade *= paper;
		EMISSION = col*vec3(1.,.67,.28)*(.17+night*1.38)*paper*paper*(1.-.57*edge);
	} else if (k == 15) {
		float room = .38+.47*wash+.1*cos(p.x*5.7);
		float side = 1.-smoothstep(.23,.88,abs(dot(NORMAL,VIEW)));
		shade *= .85+.1*wash;
		EMISSION = col*vec3(1.,.68,.33)*night*room*(1.-.34*side);
	} else if (k == 17) {
		shade *= .90+.07*fleck+.08*wash;
		rough = .89;
		if (UV2.y>.5) {
			// 红帘绣一碗热汤，青帘绣回潮鱼。收边与图样都跟随垂帘的实际弧线。
			vec2 q = p-vec2(.5,.46);
			float thread = abs(p.y-.87)-.018;
			if (UV2.y<1.5) {
				float bowl = max(length(q*vec2(1.1,1.))- .247,-q.y);
				float steam = max(abs(abs(q.x+.023*sin(q.y*21.))-.084)-.022,abs(q.y+.154)-.093);
				thread = min(thread,min(bowl,steam));
			} else if (UV2.y<2.5) {
				float fish = length((q-vec2(.056,0.))*vec2(.89,1.21))-.182;
				float tail = max(q.x+.11+abs(q.y)*.85,-q.x-.267);
				thread = min(thread,max(min(fish,tail),.031-length(q-vec2(.168,-.021))));
			}
			float aa = clamp(length(dx)+length(dy),.005,.084);
			col = mix(col,vec3(.96,.75,.43),.89*(1.-smoothstep(-aa,aa,thread)));
		}
		if (!FRONT_FACING) {
			EMISSION = col*vec3(.14,.088,.052)*(.77-.49*rain+.23*night);
		}
	} else if (k == 18) {
		float bloom = smoothstep(.56,.83,grain(p*55.0));
		col = mix(col,vec3(.16,.44,.38),.41*bloom);
		METALLIC = .73-.28*bloom;
		rough = .21+.19*fleck+.12*bloom;
	}
	// Derivatives give the actual tangent frame for both road coordinates and bent eaves.
	vec3 tu = cross(sy,NORMAL)*dx.x+cross(NORMAL,sx)*dy.x;
	vec3 tv = cross(sy,NORMAL)*dx.y+cross(NORMAL,sx)*dy.y;
	float factor = inversesqrt(max(1e-12,max(dot(tu,tu),dot(tv,tv))));
	vec2 bumps = (detail.rg-.5)*vec2(1.08,1.08);
	NORMAL = normalize(NORMAL+(tu*bumps.x+tv*bumps.y)*factor);
	float wet = rain * smoothstep(.12,.86,(INV_VIEW_MATRIX*vec4(NORMAL,0.)).y) *
		smoothstep(.10,.83,wash) * ((k == 6 || k == 14 || k == 15) ? 0. : 1.);
	ALBEDO = col * shade * (1.-.28*wet);
	ROUGHNESS = clamp(rough-.31*wet,.16,.96);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	var surfaces := {"timber":"dark_wooden_planks","slate":"patterned_slate_tiles","quay":"seaworn_stone_tiles"}
	var maps := {"d":"Diffuse","n":"nor_gl","r":"Rough"}
	for field: String in surfaces:
		for suffix: String in maps:
			var path := "res://districts/glass_tide/modules/03_streets/surfaces/%s/%s.jpg"%[surfaces[field],maps[suffix]]
			mat.set_shader_parameter(field+"_"+suffix,preload("source_art.gd").texture(path))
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


func rod(a: Vector3,b: Vector3,r: float,tint := CEDAR,kind := WOOD,sides := 8,end_radius := -1.0,caps := 3) -> void:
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
		if not (caps & (1<<j)):
			continue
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


## 闭合截面共用同一圈顶点。正面环用 RIGHT/UP，横箍用 RIGHT/BACK。
func hoop(p: Vector3,u: Vector3,v: Vector3,r: float,wire: float,tint: Color,kind: int,steps := 16,sides := 5) -> void:
	var axis := u.cross(v).normalized()
	var base := points.size()
	for i in steps:
		var t := TAU*i/steps
		var d := u*cos(t)+v*sin(t)
		for j in sides:
			var a := TAU*j/sides
			var n := (d*cos(a)+axis*sin(a)).normalized()
			points.append(p+d*r+n*wire)
			normals.append(n)
			colors.append(tint)
			uv.append(Vector2(t*r,a*wire))
			craft.append(Vector2(kind,0))
			var here := base+i*sides
			var next := base+((i+1)%steps)*sides
			var k := (j+1)%sides
			indices.append_array([here+j,next+k,next+j,here+j,here+k,next+k])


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
			if kind==SILK:
				var y0 := inverse_lerp(profile[0],profile[-2],profile[j])
				var y1 := inverse_lerp(profile[0],profile[-2],profile[j+2])
				uv[-4]=Vector2(a/TAU,y0)
				uv[-3]=Vector2(a/TAU,y1)
				uv[-2]=Vector2(b/TAU,y1)
				uv[-1]=Vector2(b/TAU,y0)


func hang(p: Vector3,scale: float) -> void:
	rod(p+Vector3.UP*.83*scale,p+Vector3.UP*.42*scale,.025*scale,CORD,LINEN,5)
	var profile := [-.43,.16,-.34,.29,-.14,.345,.14,.345,.34,.29,.43,.16]
	for j in profile.size():
		profile[j] *= scale
	lathe(p,profile,PAPER,SILK)
	for sign_y: float in [-1.,1.]:
		rod(p+Vector3.UP*sign_y*.39*scale,p+Vector3.UP*sign_y*.49*scale,.205*scale,RED,WOOD)
		rod(p+Vector3.UP*sign_y*.33*scale,p+Vector3.UP*sign_y*.35*scale,.302*scale,GOLD,BRASS,12,-1,0)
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
