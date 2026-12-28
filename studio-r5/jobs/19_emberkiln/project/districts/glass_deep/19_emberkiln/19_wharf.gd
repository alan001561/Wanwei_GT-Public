extends RefCounted

# 柴埠歇船。局部 X 沿水流，+Z 朝石道。船肋从同一组断面求取，船底入水。
const M = preload("19_materials.gd")
const B = preload("19_mesh.gd")
const J = preload("19_joinery.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const OAK := Color("985538")
const ROPE := Color("c69c65")
const LIME := Color("dfb77f")
const WATERLINE := 0.047

static func hull(t: float, fraction: float, s: int) -> Vector3:
	var rise := pow(absf(t),2.9)
	var width := 0.914*(1.0-pow(absf(t),2.25))
	var profile := 0.43+0.67*fraction-0.1*fraction*fraction
	var x := t*(2.62+0.35*fraction)
	var y := -0.354+0.706*fraction+rise*(0.206+0.33*fraction)
	return Vector3(x,y,width*profile*s)

static func _bark(m: RefCounted, fine: RefCounted) -> void:
	for k in range(20):
		var a := -1.0+k*0.1
		var b := a+0.1
		m.quad(M.CEDAR,J.WOOD,hull(a,0,1),hull(a,0,-1),hull(b,0,-1),hull(b,0,1))
		for s: int in [-1,1]:
			for n in range(5):
				var low := n*0.2
				var high := low+0.2
				var color := J.WOOD.lerp(OAK,0.205*n)
				m.quad(M.CEDAR,color,hull(a,low,s),hull(b,low,s),hull(b,high,s),hull(a,high,s))
				if n>1:
					fine.rod(M.FIBRE,J.WOOD,hull(a,high,s),hull(b,high,s),0.007,0.007,5)
			m.beam(M.CEDAR,J.LIGHT_WOOD,hull(a,1,s),hull(b,1,s),0.064,0.089)
			if k%3==2:
				var pt := hull(a,0.962,s)-Z*s*0.027
				fine.beam(M.CEDAR,J.WOOD,hull(a,0.18,s)-Z*s*0.038,pt,0.061,0.051)
				fine.rod(M.BRONZE,J.GOLD,pt-Z*s*0.02,pt+Z*s*0.079,0.018,0.018,7)
	for side: int in [-1,1]:
		var end := hull(side,1,side)
		m.beam(M.CEDAR,J.WOOD,hull(side,0,side),end+Y*0.094,0.101,0.14)
		for j in range(4):
			fine.rod(M.FIBRE,ROPE,end-Y*(0.04+j*0.038)-Z*0.077,end-Y*(0.04+j*0.038)+Z*0.077,0.017)
	for t in [-0.72,-0.34,0.21,0.54,0.72]:
		m.beam(M.CEDAR,OAK,hull(t,0.791,-1),hull(t,0.791,1),0.211,0.074)
	for j in range(7):
		var p := Vector3(-1.31,0.048,-0.498+j*0.166)
		m.beam(M.CEDAR,OAK,p,p+X*2.79,0.157,0.06)
	for j in range(9):
		var p := Vector3(-0.16,0.385+floori(j/4.0)*0.201,(j%4)*0.22-0.326)
		var a := p-X*(0.953+0.094*cos(j*1.98))
		var b := p+X*(0.877+0.063*sin(j*2.24))
		m.rod(M.CEDAR,J.WOOD,a,b,0.103,0.112,9)
		fine.rod(M.CEDAR,LIME,a-X*0.011,a,0.094,0.094,9)
		fine.rod(M.CEDAR,LIME,b,b+X*0.011,0.102,0.102,9)
	for side: int in [-1,1]:
		var p := X*(0.54*side-0.16)
		var path := [Vector3(0,0.26,-0.48),Vector3(0,0.847,-0.433),Vector3(0,0.88,-0.264),
			Vector3(0,0.718,0.034),Vector3(0,0.704,0.364),Vector3(0,0.282,0.469)]
		for j in range(path.size()-1):
			m.rod(M.FIBRE,ROPE,p+path[j],p+path[j+1],0.019)
	# 竹篙和带桨叶的短橹交叠在前舷。
	var a := Vector3(-0.33,0.419,0.802)
	var b := Vector3(2.08,0.396,0.331)
	m.rod(M.CEDAR,J.LIGHT_WOOD,a,b,0.034,0.027)
	m.beam(M.CEDAR,OAK,b,b+Vector3(0.551,0.115,-0.093),0.181,0.04)
	m.rod(M.CEDAR,ROPE,Vector3(-2.41,0.715,-0.364),Vector3(2.76,0.812,-0.321),0.029,0.021)

static func build(parent: Node3D, bank: RefCounted, pool: Vector3, front: Vector3) -> Node3D:
	var station := Node3D.new()
	station.name = "19_柴舟与栈桥"
	station.transform = Transform3D(Basis(Y,atan2(front.x,front.z)),pool)
	parent.add_child(station)
	var wharf := B.new(bank)
	var skiff := B.new(bank)
	var fine := B.new(bank)
	wharf.spin(M.BASALT,Color("3c444e"),Vector3.ZERO,[[0,-16],[5.8,-12],[5.44,-0.42],[5.21,0.012],[0,0.012]],20,4,0.07)
	wharf.spin(M.WELL,Color("286465"),Vector3.ZERO,[[0,WATERLINE],[4.63,WATERLINE],[5.02,0.056]],32,4,0.088)
	for side: int in [-1,1]:
		for k in range(3):
			var p := Vector3(side*2.18,0,2.03+k*0.97)
			wharf.rod(M.CEDAR,J.WOOD,p-Y*2.13,p+Y*0.96,0.137,0.109,9)
			wharf.band(M.BRONZE,J.GOLD,p+Y*0.856,0.124,0.022,10)
		var q := Vector3(side*2.17,0.77,2.02)
		for j in range(4):
			wharf.band(M.FIBRE,ROPE,q-Y*0.048*j,0.135,0.022,14)
		var start := hull(0.738*side,1,1)+Y*0.084
		var a := start
		for j in range(1,10):
			var t := j/9.0
			var b := start.lerp(q,t)-Y*0.163*sin(PI*t)
			wharf.rod(M.FIBRE,ROPE,a,b,0.023,0.023,7)
			a = b
	for k in range(11):
		var p := Vector3(-2.39,0.383,1.77+k*0.213)
		wharf.beam(M.CEDAR,OAK.lightened(0.017*(k%5)),p,p+X*4.78,0.202,0.098,0.043)
	J.lamp_post(wharf,Vector3(-1.82,0.431,3.25),1,true)
	wharf.mount(station,"湿木埠",Vector3.ZERO,244)
	_bark(skiff,fine)
	skiff.mount(station,"半载柴舟",Y*WATERLINE,215)
	fine.mount(station,"年轮与榫",Y*WATERLINE,54)
	return station
