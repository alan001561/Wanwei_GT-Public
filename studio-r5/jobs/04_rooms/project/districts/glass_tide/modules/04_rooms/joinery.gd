extends RefCounted

## 动线留出入口扇区和贯通双行道。视线从门上鱼纹引向灯下食案和通透花窗。
## 木纹沿构件走向，青瓷配旧铜，琥珀纸灯照亮梁下。门环与碰撞同轴随动。
## 每个房间按材质合批。每个构件先生成局部剖面，再按所在轴向放置。

const PALETTE := {
	"cedar":"915136", "honey":"c8844e", "dark":"4e2c29", "ink":"213942",
	"jade":"217e78", "surf":"66c8b1", "gold":"daa54f", "bronze":"956135",
	"ivory":"ffebbe", "red":"c5442e", "clay":"ab5038", "tea":"738142",
	"porcelain":"a2e0ce", "water":"368899", "salt":"c9eef0", "slate":"496068",
	"paper":"ffbc54", "ember":"ff6930", "pearl":"fff4db", "silver":"86b6b9"
}

# 同纹理、同粗糙度才合并；木色与金属色由顶点携带。灯火另留独立表面。
const GROUP := {
	"cedar":"cedar","dark":"cedar","clay":"cedar","honey":"cedar",
	"bronze":"bronze","gold":"bronze","silver":"bronze",
	"ink":"ink","ivory":"ink","red":"ink","tea":"ink",
	"water":"porcelain","porcelain":"porcelain","pearl":"porcelain",
	"jade":"jade","salt":"jade",
}
var pigment := Color.WHITE
var leaf_cache := {}
var ring_mesh: ArrayMesh

var materials: Dictionary = {}
var batches: Dictionary = {}
var parent: Node3D
var grain: NoiseTexture2D
var uv_along := Vector3.ZERO
var uv_across := Vector3.ZERO

func begin(node: Node3D) -> void:
	parent = node

func finish(label: String) -> void:
	if batches.is_empty():
		return
	var mesh := ArrayMesh.new()
	for key: String in batches:
		var surface: SurfaceTool = batches[key]
		surface.set_material(materials[key])
		surface.index()
		surface.commit(mesh)
	var model := MeshInstance3D.new()
	model.name = label
	model.mesh = mesh
	parent.add_child(model)
	batches.clear()

func _surface(key: String) -> SurfaceTool:
	pigment = Color(PALETTE[key]) if GROUP.has(key) else Color.WHITE
	key = GROUP.get(key,key)
	if not materials.has(key):
		var mat := StandardMaterial3D.new()
		mat.resource_name = key
		mat.albedo_color = Color.WHITE if GROUP.has(key) else Color(PALETTE[key])
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = GROUP.has(key)
		mat.roughness = 0.76
		if key in ["cedar","dark","honey","clay","jade","slate","salt"]:
			if grain == null:
				var noise := FastNoiseLite.new()
				noise.seed = 412
				noise.frequency = 0.067
				noise.fractal_octaves = 3
				grain = NoiseTexture2D.new()
				grain.width = 128
				grain.height = 128
				grain.noise = noise
				grain.seamless = true
				grain.color_ramp = Gradient.new()
				grain.color_ramp.colors = PackedColorArray([Color("#a49a91"),Color.WHITE])
				grain.color_ramp.add_point(0.46,Color("#eddcca"))
				grain.color_ramp.add_point(0.52,Color("#c4b6a4"))
			mat.albedo_texture = grain
			mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		if key=="slate":
			mat.roughness = 0.39
		if key in ["gold","bronze","silver"]:
			mat.metallic = 0.68
			mat.roughness = 0.31
		if key in ["porcelain","jade","water","salt","pearl"]:
			mat.roughness = 0.24
		if key in ["paper","ember"]:
			mat.emission_enabled = true
			mat.emission = mat.albedo_color
			mat.emission_energy_multiplier = 1.35
		materials[key] = mat
	if not batches.has(key):
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		batches[key] = surface
	return batches[key]

func _vertex(st: SurfaceTool,p: Vector3) -> void:
	st.set_uv(Vector2(p.dot(uv_along),p.dot(uv_across)))
	st.add_vertex(p)

# 剖面顺序按数学正向描述，写入 Godot 三角形时反向绕序。
func _face(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, shade: float) -> void:
	var normal := (b-a).cross(d-a).normalized()
	if normal.is_zero_approx():
		normal = (c-b).cross(d-b).normalized()
	st.set_normal(normal)
	st.set_color(pigment*Color(shade,shade,shade))
	if a != b and b != c:
		_vertex(st,a)
		_vertex(st,c)
		_vertex(st,b)
	if c != d and a != d:
		_vertex(st,a)
		_vertex(st,d)
		_vertex(st,c)

func _axis(direction: Vector3) -> Basis:
	var y := direction.normalized()
	var x := Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.BACK
	var z := x.cross(y).normalized()
	return Basis(y.cross(z), y, z)

# 倒棱木料。局部截面在 xz，长度在 y，长边随梁、腿、斜撑走向。
func rail(a: Vector3, b: Vector3, width: float, depth: float, key: String) -> void:
	var basis := _axis(b-a)
	uv_along = basis.y * (0.86 if key=="slate" else 0.24)
	uv_across = (basis.x+basis.z) * (0.92 if key=="slate" else 3.85)
	var w := width * 0.5
	var d := depth * 0.5
	var r := minf(w, d) * 0.22
	var edge := [Vector2(w-r,d),Vector2(-w+r,d),Vector2(-w,d-r),Vector2(-w,-d+r),
		Vector2(-w+r,-d),Vector2(w-r,-d),Vector2(w,-d+r),Vector2(w,d-r)]
	var st := _surface(key)
	var tint := 0.94 + 0.06 * sin(a.dot(Vector3(5.3,13.7,3.1)))
	for i in 8:
		var p: Vector3 = basis.x * edge[i-1].x + basis.z * edge[i-1].y
		var q: Vector3 = basis.x * edge[i].x + basis.z * edge[i].y
		_face(st,a+p,b+p,b+q,a+q,tint if i%2 else tint*0.84)
		_face(st,a,a+p,a+q,a+q,0.78)
		_face(st,b,b+q,b+p,b+p,0.93)

func plank(p: Vector3, size: Vector3, key: String) -> void:
	if size.x >= maxf(size.y,size.z):
		rail(p-Vector3.RIGHT*size.x/2,p+Vector3.RIGHT*size.x/2,size.z,size.y,key)
	elif size.z > size.y:
		rail(p-Vector3.BACK*size.z/2,p+Vector3.BACK*size.z/2,size.x,size.y,key)
	else:
		rail(p-Vector3.UP*size.y/2,p+Vector3.UP*size.y/2,size.x,size.z,key)

# 车制剖面为半径、高度交错数组，允许回折内壁、敞口与偏扁截面。
func turn(p: Vector3, profile: Array, key: String, segments := 12, stretch := Vector3.ONE, axis := Vector3.UP) -> void:
	var st := _surface(key)
	var basis := _axis(axis)
	uv_along = basis.y
	uv_across = basis.x+basis.z
	for i in segments:
		var t := TAU * i / segments
		var u := TAU * ((i+1)%segments) / segments
		var v := basis.x * cos(t) * stretch.x + basis.z * sin(t) * stretch.z
		var w := basis.x * cos(u) * stretch.x + basis.z * sin(u) * stretch.z
		for j in range(0,profile.size()-2,2):
			var lo := p + basis.y * float(profile[j+1]) * stretch.y
			var hi := p + basis.y * float(profile[j+3]) * stretch.y
			_face(st,lo+v*profile[j],hi+v*profile[j+2],hi+w*profile[j+2],lo+w*profile[j],1.0 if i%3 else 0.93)

func rod(a: Vector3,b: Vector3,r: float,key: String,segments := 8) -> void:
	var length := a.distance_to(b)
	turn(a,[0,0,r,0,r,length,0,length],key,segments,Vector3.ONE,b-a)

func ring(p: Vector3,r: float,gauge: float,key: String,axis := Vector3.UP,segments := 16) -> void:
	turn(p,[r-gauge,0,r,-gauge,r+gauge,0,r,gauge,r-gauge,0],key,segments,Vector3.ONE,axis)

func drop(p: Vector3, size: Vector3, key: String) -> void:
	turn(p,[0,-1,0.71,-0.71,1,0,0.71,0.71,0,1],key,10,size)

func door(fish_market: bool, width: float, height: float) -> void:
	var stain := "jade" if fish_market else "clay"
	var mid := width/2
	for i in 10:
		plank(Vector3(width*(i+0.5)/10,0.91,0),Vector3(width/10-0.005,1.76,0.08),"cedar" if i%3 else "dark")
	for x in [0.083,mid,width-0.083]:
		plank(Vector3(x,height/2,0),Vector3(0.126,height-0.05,0.115),stain)
	for y in [0.12,1.71,height-0.1]:
		plank(Vector3(mid,y,0),Vector3(width-0.045,0.16,0.128),stain)
		for side in [-1,1]:
			plank(Vector3(mid,y+0.045,side*0.069),Vector3(width-0.12,0.018,0.018),"gold")
			for x in [0.12,mid,width-0.12]:
				rod(Vector3(x,y,0),Vector3(x,y,side*0.084),0.038,"bronze")
	for x in [mid/2,mid*1.5]:
		var p := Vector3(x,2.39,0)
		ring(p,0.4,0.034,"gold",Vector3.BACK,24)
		for sign_x in [-1,1]:
			for sign_y in [-1,1]:
				var corner := p+Vector3(sign_x*0.48,sign_y*0.63,0)
				rail(corner,p+Vector3(sign_x*0.26,sign_y*0.30,0),0.055,0.055,"honey")
		for dir in [Vector3.UP,Vector3.DOWN,Vector3.LEFT,Vector3.RIGHT]:
			rail(p+dir*0.30,p+dir*0.58,0.047,0.047,"cedar")
		for i in 4:
			var a := Vector3.UP.rotated(Vector3.BACK,i*PI/2)
			rail(p+a*0.31,p+a.rotated(Vector3.BACK,PI/2)*0.31,0.044,0.053,stain)
	for s in [-1,1]:
		var base := Vector3(width-0.32,1.31,s*0.065)
		var outward: Vector3 = Vector3.BACK*s
		turn(base,[0.123,-0.018,0.123,0.018,0.104,0.029,0.052,0.033,0.041,0.055,0,0.055],"bronze",12,Vector3.ONE,outward)
		ring(base+outward*0.028,0.106,0.006,"gold",outward,12)
		rod(base+outward*0.055,base+outward*0.072,0.026,"gold")
		for y in [0.48,1.55,2.89]:
			plank(Vector3(0.235,y,0.063*s),Vector3(0.415,0.075,0.03),"bronze")
			rod(Vector3(0.42,y,0),Vector3(0.42,y,0.087*s),0.047,"gold")
	for y in [0.48,1.55,2.89]:
		turn(Vector3(0,y,0),[0,-0.148,0.045,-0.148,0.066,-0.114,0.052,-0.075,
			0.052,0.075,0.066,0.114,0.045,0.148,0,0.148],"bronze",10)
		for t in [-0.076,0.076]:
			ring(Vector3(0,y+t,0),0.053,0.008,"gold",Vector3.UP,10)

func hang(host: Node3D, market: bool, width: float, height: float) -> Node3D:
	# 共享网格，不共享转轴、角度、碰撞和状态。
	var key := Vector3(width,height,float(market))
	if leaf_cache.has(key):
		var leaf := MeshInstance3D.new()
		leaf.name = "铜扣透花门"
		leaf.mesh = leaf_cache[key]
		host.add_child(leaf)
	else:
		begin(host)
		door(market,width,height)
		finish("铜扣透花门")
		leaf_cache[key] = host.get_node("铜扣透花门").mesh
	return knockers(host,width)

func knockers(door_node: Node3D,width: float) -> Node3D:
	var pin := Node3D.new()
	pin.name = "双面潮扣"
	pin.position = Vector3(width-0.32,1.31,0)
	door_node.add_child(pin)
	if ring_mesh:
		var model := MeshInstance3D.new()
		model.name = "双线铜提环"
		model.mesh = ring_mesh
		pin.add_child(model)
		return pin
	begin(pin)
	for z in [-0.12,0.12]:
		ring(Vector3(0,-0.102,z),0.102,0.016,"gold",Vector3.BACK,20)
		turn(Vector3(0,-0.204,z),[0.015,-0.044,0.017,-0.029,0.017,0.029,0.015,0.044],"bronze",8,Vector3.ONE,Vector3.RIGHT)
	finish("双线铜提环")
	ring_mesh = pin.get_node("双线铜提环").mesh
	return pin

func lantern(p: Vector3, top: float, market: bool) -> void:
	rod(p+Vector3.UP*0.36,Vector3(p.x,top,p.z),0.015,"bronze")
	var bands := [0.137,-0.3,0.23,-0.21,0.27,0,0.23,0.21,0.137,0.3]
	turn(p,bands,"paper",16)
	for i in 8:
		var radial := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/8)
		for j in range(0,8,2):
			rod(p+radial*bands[j]+Vector3.UP*bands[j+1],p+radial*bands[j+2]+Vector3.UP*bands[j+3],0.009,"clay",5)
	for s in [-1,1]:
		rod(p+Vector3.UP*s*0.29,p+Vector3.UP*s*0.36,0.17,"jade" if market else "dark",12)
		ring(p+Vector3.UP*s*0.27,0.174,0.014,"gold")
	drop(p-Vector3.UP*0.39,Vector3.ONE*0.054,"gold")
	turn(p,[0.054,-0.57,0.021,-0.42],"red",8)

# 内门套以碰撞范围定外缘。让轴处退槽，门槛嵌铜，脚下不加第二块地板。
func reveal(bounds: Array, fish_market: bool) -> void:
	var stain := "jade" if fish_market else "clay"
	for i in 2:
		var box: AABB = bounds[i]
		var sign_x := -1 if i==0 else 1
		var x := box.get_center().x
		var w := box.size.x
		var face := box.position.z
		plank(Vector3(x,1.60,-0.17),Vector3(w,3.2,0.292),"dark")
		plank(Vector3(x,1.62,face+0.012),Vector3(w-0.065,2.82,0.024),stain)
		for side in [-1,1]:
			plank(Vector3(x+side*(w*0.5-0.028),1.61,face+0.012),Vector3(0.016,3.124,0.024),"honey")
		for y in [0.1,3.10]:
			plank(Vector3(x,y,face+0.012),Vector3(w,0.175,0.024),"bronze")
			for offset in [-0.056,0.056]:
				plank(Vector3(x,y+offset,face+0.003),Vector3(w-0.018,0.013,0.009),"gold")
		for y in [0.48,1.55,2.89]:
			var stud := Vector3(x-sign_x*(w*0.5-0.048),y,face+0.01)
			rod(stud,stud+Vector3.FORWARD*0.012,0.032,"gold",8)
	var cover: AABB = bounds[2]
	plank(cover.get_center(),cover.size,"cedar")
	for y in [3.23,3.40]:
		plank(Vector3(0,y,-0.344),Vector3(3.25,0.024,0.014),"gold")
	for x in [-0.94,0.94]:
		plank(Vector3(x,0.003,-0.21),Vector3(0.36,0.006,0.053),"bronze")
		for i in 3:
			plank(Vector3(x+(i-1)*0.066,0.006,-0.21),Vector3(0.014,0.003,0.046),"gold")

func frame(spec: Dictionary, sill: float, inset: float) -> void:
	var half := float(spec.size[0])*0.5
	var depth := float(spec.size[1])
	var cap := float(spec.height)
	var sign_x := 1.0 if spec.window_side == "right" else -1.0
	var center := Vector3((half-inset)*sign_x,sill,float(spec.window_center_z)-depth*0.5)
	var h := float(spec.window_height)
	var r := float(spec.window_width)/2
	for y in [0.0,h]:
		plank(center+Vector3.UP*y,Vector3(0.24,0.128,2*r+0.34),"cedar")
		plank(center+Vector3(-sign_x*0.13,y+0.032,0),Vector3(0.025,0.024,2*r+0.32),"gold")
	for s: int in [-1,1]:
		var foot := center+Vector3.BACK*s*r
		plank(foot+Vector3.UP*h/2,Vector3(0.16,h,0.14),"dark")
		for y: float in [0.0,h]:
			var corner := foot+Vector3.UP*y
			var slope := 1 if y==0.0 else -1
			for d in [0.25,0.43]:
				rail(corner+Vector3.UP*d*slope,corner-Vector3.BACK*d*s,0.042,0.045,"jade")
		plank(Vector3(s*1.53,3.44+(cap-3.44)/2,-inset),Vector3(0.16,cap-3.44,0.16),"cedar")
	for z in [-0.78,-depth/2,-depth+0.78]:
		plank(Vector3(0,cap-0.21,z),Vector3(half*2-inset*2,0.27,0.24),"dark")
		plank(Vector3(0,cap-0.36,z),Vector3(half*2-inset*2,0.049,0.19),"honey")
		for s in [-1,1]:
			var joint := Vector3((half-inset-0.09)*s,cap-0.37,z)
			rail(joint-Vector3.UP*0.67,joint-Vector3.RIGHT*s*0.88,0.135,0.14,"cedar")
			for level in 3:
				plank(joint+Vector3(-s*(0.11+0.067*level),level*0.088-0.21,0),Vector3(0.37+0.145*level,0.083,0.3),"gold" if level==1 else "jade")
	for x in [-half+inset,half-inset,-1.52,1.52]:
		plank(Vector3(x,cap-0.08,-depth/2),Vector3(0.145,0.151,depth-2*inset),"cedar")
