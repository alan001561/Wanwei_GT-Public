extends RefCounted

## 一栋一批，UV 按米展开；第二通道记录工艺与铺砌宽度。
enum { WOOD, LIME, SLATE, TILE, BRASS, LINEN, LIGHT, PAVING, DECK, GLAZE }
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
	if (k == 0 || k == 8) {
		float bend = grain(p*vec2(.75,5.));
		float lines = sin(p.y*103.+bend*6.0+sin(p.x*1.7));
		shade *= .88 + .14*bend + .09*lines;
		rough = .59;
		if (k == 8) {
			vec2 board = vec2(p.x/3.4+.5*mod(floor(p.y/.32),2.),p.y/.32);
			vec2 joint = abs(fract(board)-.5);
			shade *= .88+.19*hash21(floor(board));
			shade *= 1.-.54*smoothstep(.475,.5,max(joint.x,joint.y));
			rough -= .22*wash;
		}
	} else if (k == 7 || k == 2) {
		rough = .72-.42*smoothstep(.46,.85,wash);
		shade *= .82+.23*wash+.09*fleck;
		if (k == 7) {
			float row = floor(p.x/.63);
			vec2 block = vec2(p.x/.63, p.y/1.18+.5*mod(row,2.));
			vec2 d = .5-abs(fract(block)-.5);
			float seam = min(.63*d.x,d.y)+.009*(fleck-.5);
			shade *= .87+.22*hash21(floor(block));
			shade *= .40+.60*smoothstep(.005,.026,seam)+.14*exp(-abs(seam-.032)*95.);
		}
	} else if (k == 3) {
		rough = .39;
		shade *= .84+.16*wash+.08*sin(p.x*13.);
	} else if (k == 4 || k == 9) {
		METALLIC = k == 4 ? .64 : .1;
		rough = .24+.12*fleck;
	} else if (k == 5) {
		shade *= .9+.08*sin(p.x*25.)+.06*fleck;
	} else if (k == 6) {
		shade *= .94+.06*cos(p.y*68.);
		EMISSION = col*vec3(1.,.68,.28)*(.16+night*1.65)*shade;
	}
	ALBEDO = col * shade;
	ROUGHNESS = rough;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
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
