extends RefCounted

const B = preload("19_mesh.gd")
const PLUME = preload("19_breath.gdshader")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
var bank: RefCounted
var modes: Array[ShaderMaterial] = []
var minor: Array[Node3D] = []
var steam: MeshInstance3D
var fading: MeshInstance3D
var sparks: MeshInstance3D
var trail: MeshInstance3D

func _init(materials: RefCounted, rooms: RefCounted, stairs: RefCounted) -> void:
	bank = materials
	for k in range(4):
		var mat := ShaderMaterial.new()
		mat.resource_name = ["19_汤汽","19_薪烟","19_飞星","19_落泉"][k]
		mat.shader = PLUME
		mat.set_shader_parameter("mode",k)
		mat.set_shader_parameter("light_level",0.8)
		modes.append(mat)
	for i in range(stairs.stacks.size()):
		var p := Vector3(0.33,7.53+0.31*(i%3),-3.95)
		minor.append(plume(stairs.stacks[i],p,1,1.0+0.07*i,4))
		var specks := burst(stairs.stacks[i],Vector3(0,0.27,-0.58),15 if i==0 else 7)
		if i==0:
			sparks = specks
		else:
			minor.append(specks)
	steam = plume(rooms.benches[5],Vector3(-0.42,1.12,-0.062),0,1.5,5)
	fading = plume(rooms.benches[4],Vector3(0,0.939,0.046),0,0.92,3)

func _attach(b: RefCounted, parent: Node3D, id: String, p: Vector3, mode: int, distance: float) -> MeshInstance3D:
	var q: MeshInstance3D = b.mount(parent,id,p,distance)
	q.material_override = modes[mode]
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	q.extra_cull_margin = 1.8
	return q

func plume(parent: Node3D, p: Vector3, mode: int, size: float, count: int) -> MeshInstance3D:
	var strips := B.new(bank)
	var s := strips.surface(0)
	var h := (7.7 if mode==1 else 0.36)*size
	var w := (0.73 if mode==1 else 0.068)*size
	for i in range(count):
		var a := 2.45*i
		var side := X*cos(a)+Z*sin(a)
		var drift := side.cross(Y)
		var tint := Color(0.17+0.145*i,0.25,0.5)
		for j in range(13):
			var t := float(j)/12.0
			var mid := Y*h*t*(0.81+0.27*sin(i*5.6))+drift*w*(0.59+t*sin(a*4.7))*0.65
			var width := w*(0.21+1.56*t)
			var off := s.vertices.size()
			s.vertex(mid-side*width,Z,tint,Vector2(0,t))
			s.vertex(mid+side*width,Z,tint,Vector2(1,t))
			if j>0:
				s.face(off-2,off-1,off)
				s.face(off,off-1,off+1)
	return _attach(strips,parent,"烟线" if mode==1 else "白气",p,mode,224 if mode==1 else 27)

func burst(parent: Node3D, p: Vector3, count: int) -> MeshInstance3D:
	var fragments := B.new(bank)
	for i in range(count):
		var c := Vector3(sin(6.76*i)*0.94,0.26+0.27*cos(i*4.62),0.31*cos(i*2.74))
		var seed_color := Color(float(i+1)/float(count+1),0.51+0.43*sin(i*0.66),0.53+0.437*cos(i*5.74))
		fragments.tri(0,seed_color,c-X*0.009,c+X*0.01,c+Y*0.062)
	return _attach(fragments,parent,"三分之一秒火星",p,2,69)

func curtain(parent: Node3D, p: Vector3, h: float, width: float) -> void:
	var water := B.new(bank)
	var s := water.surface(0)
	for i in range(7):
		var phase := Color(i*0.139,0.2,0.25)
		for j in range(19):
			var t := float(j)/18.0
			var mid := X*width*(float(i)/7.0-0.43)-Y*h*(1-t)+Z*(1.0-t+0.098*cos(i*2.65))
			var off := s.vertices.size()
			var side := X*width*0.082
			s.vertex(mid-side,Z,phase,Vector2(0,t))
			s.vertex(mid+side,Z,phase,Vector2(1,t))
			if j>0:
				s.face(off-2,off-1,off)
				s.face(off,off-1,off+1)
	_attach(water,parent,"泉瀑",p,3,180)

func detail(low: bool) -> void:
	for node in minor:
		node.visible = not low

func update(heat: float, cooling: bool) -> void:
	modes[2].set_shader_parameter("light_level",0.31+0.69*heat)
	fading.visible = cooling
	if cooling:
		fading.scale = Vector3.ONE*clampf(heat*2.5,0.16,1)
