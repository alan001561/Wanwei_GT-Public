extends RefCounted

const B = preload("19_mesh.gd")
const M = preload("19_materials.gd")
const P = preload("19_plan.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const WOOD := Color("683932")
const LIGHT_WOOD := Color("ae6340")
const GOLD := Color("bb874d")
const INK := Color("283140")
const BLUE := Color("1b797b")
const BRICK := Color("9f513b")
const MARL := Color("d4a981")
const STRING := Color("654343")
var materials: RefCounted
var ground: RefCounted
var close_nodes: Array[Node3D] = []

func _init(bank: RefCounted, lane: RefCounted) -> void:
	materials = bank
	ground = lane

static func lantern(m: RefCounted, p: Vector3, s := 1.0, cool := false) -> void:
	var tint := Color("77dad1") if cool else Color("ffaf56")
	var profile := [[0,0],[0.098*s,0],[0.171*s,0.068*s],[0.19*s,0.245*s],
		[0.177*s,0.405*s],[0.097*s,0.472*s],[0,0.472*s]]
	m.spin(M.PAPER,tint,p,profile,12,6,0.026)
	for h in [0,0.416]:
		m.spin(M.BRONZE,GOLD,p+Y*h*s,[[0.0,0.0],[0.118*s,0.0],[0.128*s,0.03*s],[0.118*s,0.056*s],[0,0.056*s]],12)
	for j in range(0,12,2):
		var d := Vector3(cos(TAU*j/12),0,sin(TAU*j/12))
		for l in range(1,5):
			var a: Vector3 = p+d*profile[l][0]+Y*profile[l][1]
			var b: Vector3 = p+d*profile[l+1][0]+Y*profile[l+1][1]
			m.quad(M.CEDAR,WOOD,a-d.cross(Y)*0.006*s,a+d.cross(Y)*0.006*s,b+d.cross(Y)*0.006*s,b-d.cross(Y)*0.006*s)
	m.rod(M.SILK,Color("b33d2e"),p-Y*0.21*s,p,0.027*s,0.009*s,6)

static func lamp_post(m: RefCounted, p: Vector3, left := 1.0, cool := false) -> void:
	m.spin(M.BASALT,Color("62535b"),p,[[0,0],[0.23,0],[0.24,0.09],[0.176,0.15],[0.135,0.33],[0,0.34]],8)
	m.beam(M.CEDAR,WOOD,p+Y*0.19,p+Y*2.56,0.145,0.14)
	m.beam(M.CEDAR,LIGHT_WOOD,p+Y*2.34-X*0.17*left,p+Y*2.48+X*0.86*left,0.12,0.13)
	m.beam(M.CEDAR,WOOD,p+Y*1.96,p+Y*2.4+X*0.41*left,0.083,0.08)
	m.rod(M.BRONZE,GOLD,p+X*0.65*left+Y*2.15,p+X*0.65*left+Y*2.43,0.013)
	lantern(m,p+X*0.65*left+Y*1.667,1.05,cool)

static func arch(m: RefCounted, p: Vector3, inner: float, outer: float, depth: float, k: int, tint: Color, n: int, mortar := 0.004) -> void:
	for i in range(n):
		var a := PI*float(i)/n + mortar
		var b := PI*float(i+1)/n - mortar
		var offset := Vector3(cos(a),sin(a),0.0)
		var far := Vector3(cos(b),sin(b),0.0)
		var foot := p + offset*inner
		var heel := p + far*inner
		var top := p + offset*outer
		var crown := p + far*outer
		var s := Z*depth
		var paint := tint.lightened(0.112*float((i*31)%7)/7.0)
		m.quad(k,paint,foot,top,crown,heel)
		m.quad(k,paint.darkened(0.17),foot,heel,heel-s,foot-s)
		m.quad(k,paint.darkened(0.12),top,foot,foot-s,top-s)
		m.quad(k,paint,top,top-s,crown-s,crown)
		m.quad(k,paint.darkened(0.09),heel,crown,crown-s,heel-s)
		m.quad(k,paint,heel-s,crown-s,top-s,foot-s)

func _block(f: Transform3D, c: Vector3, dims: Vector3, name: String) -> void:
	ground.add_solid(f*Transform3D(Basis.IDENTITY,c),dims,name)

static func roof_point(u: float, v: float, w: float, d: float, rise: float, base: float) -> Vector3:
	var ca := pow(absf(u),3.0)
	return Vector3(u*(w-0.49*(1.0-v)),base+rise*pow(1.0-v,1.66)+ca*(0.065+0.46*v*v),v*d)

func _roof(m: RefCounted, detail: RefCounted, w: float, depth: float, base: float, height: float, tint: Color) -> void:
	var ribs := roundi(w*8)
	var rows := 7
	for side in [-1,1]:
		for i in range(ribs):
			var u := float(i)*2.0/ribs-1.0
			var u1 := float(i+1)*2.0/ribs-1.0
			var edge: Vector3
			for j in range(rows):
				var v := float(j)/rows
				var v1 := float(j+1)/rows
				var a := roof_point(u,v,w,depth,height,base)
				var b := roof_point(u1,v,w,depth,height,base)
				var c := roof_point(u1,v1,w,depth,height,base)
				var d := roof_point(u,v1,w,depth,height,base)
				a.z *= side
				b.z *= side
				c.z *= side
				d.z *= side
				var color := tint.lightened(0.019*float((i+2*j)%4))
				m.quad(M.TILE,color,a,d,c,b)
				var lip := Y*(0.024+0.013*absf(u))
				detail.quad(M.TILE,tint.lightened(0.09),a-X*0.039,d-X*0.039,d+lip,a+lip)
				detail.quad(M.TILE,tint,a+lip,d+lip,d+X*0.039,a+X*0.039)
				detail.quad(M.TILE,color.lightened(0.05),d+Y*0.015,d,c,c+Y*0.015)
				if i%4==0:
					m.quad(M.CEDAR,WOOD,a-Y*0.14,d-Y*0.14,d,a)
				if j == rows-1:
					edge = (c+d)*0.5
					m.quad(M.CEDAR,WOOD,d-Y*0.136,c-Y*0.136,c,d)
					detail.rod(M.TILE,color.lightened(0.06),edge-Z*0.03*side,edge+Z*0.058*side,0.064,0.068,8)
					if i%3==1:
						detail.rod(M.BRONZE,GOLD,edge+Z*0.053*side,edge+Z*0.065*side,0.028,0.031,6)
				if i==0 or i==ribs-1:
					var e := (a if i==0 else b)-Y*0.071
					var f := (d if i==0 else c)-Y*0.071
					m.beam(M.CEDAR,LIGHT_WOOD,e,f,0.11,0.18)
	var ty := base+height
	m.rod(M.TILE,tint.lightened(0.11),Vector3(-w+0.17,ty,0),Vector3(w-0.17,ty,0),0.11,0.11,12)
	for side in [-1,1]:
		var p := Vector3(side*(w-0.35),ty,0)
		m.rod(M.TILE,tint,p,p+Vector3(0.17*side,0.24,0),0.15,0.10,8)
		m.rod(M.BRONZE,GOLD,p+Vector3(0.17*side,0.24,0),p+Vector3(0.31*side,0.41,0),0.084,0.01,8)

func building(parent: Node3D, index: int) -> Node3D:
	var row: Array = P.WORK[index]
	var f := P.site(row)
	var hut := Node3D.new()
	hut.name = "19_"+row[1]
	hut.transform = f
	parent.add_child(hut)
	var m := B.new(materials)
	var fine := B.new(materials)
	var w := float([2.52,2.64,2.77,3.37,2.71,2.94,2.38][index])
	var depth := float([2.1,2.3,2.25,2.84,2.16,2.24,2.0][index])
	var base := float([3.03,3.21,3.34,3.92,3.08,3.41,3.02][index])
	var accent := [BLUE,Color("bd5437"),Color("267573"),BRICK,Color("427e80"),Color("b53c29"),Color("cc7f37")][index] as Color
	var shade := INK.lerp(accent,0.079)
	for side in [-1,1]:
		for sign_z in [-1,1]:
			var p := Vector3(side*w,0,depth*sign_z)
			m.spin(M.BASALT,Color("5d5561"),p,[[0,0],[0.246,0],[0.24,0.11],[0.19,0.164],[0.18,0.25],[0,0.25]],8)
			m.rod(M.CEDAR,WOOD,p+Y*0.235,p+Y*(base+0.066),0.136,0.113,12)
			for h in [0.24,0.4,base-0.44,base-0.28]:
				fine.band(M.BRONZE,GOLD,p+Y*h,0.14 if h<1 else 0.123,0.012,12)
			m.beam(M.CEDAR,LIGHT_WOOD,p+Y*(base-0.5),p-X*side*0.53+Y*(base-0.09),0.113,0.13)
			m.beam(M.CEDAR,WOOD,p+Y*(base-0.57),p-Z*sign_z*0.55+Y*(base-0.11),0.102,0.14)
			_block(f,p+Y*base*0.5,Vector3(0.32,base,0.32),"柱")
		m.beam(M.CEDAR,WOOD,Vector3(-w-0.25,base-0.154,side*depth),Vector3(w+0.25,base-0.154,side*depth),0.21,0.24)
		m.beam(M.CEDAR,LIGHT_WOOD,Vector3(w*side,base-0.09,-depth-0.24),Vector3(w*side,base-0.09,depth+0.24),0.21,0.21)
		if index in [0,2,5]:
			var x: float = w*side
			m.quad(M.BISQUE,MARL,Vector3(x,0,-depth),Vector3(x,0,0.26),Vector3(x,1.05,0.26),Vector3(x,1.05,-depth))
			m.beam(M.CEDAR,WOOD,Vector3(x,1.06,-depth),Vector3(x,1.06,0.26),0.16,0.11)
			for j in range(9):
				var z := lerpf(-depth,0.26,float(j)/8)
				fine.beam(M.CEDAR,LIGHT_WOOD,Vector3(x,1.1,z),Vector3(x,base-0.11,z),0.045,0.044)
			_block(f,Vector3(x,base*0.5,(0.26-depth)*0.5),Vector3(0.15,base,0.26+depth),"格屏")
	if index != 3:
		_roof(m,fine,w+0.58,depth+0.51,base,0.83+float(index%3)*0.17,shade)
		_block(f,Vector3(0,base+0.17,0),Vector3(2*w+0.59,0.45,2*depth+0.49),"顶")
		if index != 6 and index != 4:
			m.quad(M.BISQUE,MARL,Vector3(-w,0,-depth),Vector3(w,0,-depth),Vector3(w,base,-depth),Vector3(-w,base,-depth))
			for y in [0.11,0.94,base-0.64]:
				m.beam(M.CEDAR,WOOD,Vector3(-w,y,-depth+0.046),Vector3(w,y,-depth+0.046),0.127,0.112)
			_block(f,Vector3(0,base*0.5,-depth),Vector3(w*2.0,base,0.13),"后墙")
	else:
		# 首窑上方留出烟道，前廊横檩和受力斜撑不封排烟口。
		for j in range(16):
			var u := -w-0.33 + float(j)*(2*w+0.66)/16.0
			var q := Vector3(u,base+0.46,0.62)
			m.quad(M.TILE,shade.lightened(0.018*(j%3)),q,q+Z*2.68-Y*0.38,q+Z*2.68-Y*0.38+X*0.47,q+X*0.47)
			fine.rod(M.TILE,INK,q,q+Z*2.68-Y*0.38,0.074,0.076)
		m.beam(M.CEDAR,WOOD,Vector3(-w,base+0.39,0.66),Vector3(w,base+0.39,0.66),0.2,0.2)
		_block(f,Vector3(0,1.9,-2.6),Vector3(6.55,3.8,5.28),"窑身")
	for side in [-1,1]:
		var at := Vector3(side*(w-0.36),base-0.95,depth+0.08)
		lantern(m,at,1.18,index in [2,4])
		m.rod(M.BRONZE,STRING,at+Y*0.52,at+Y*0.91,0.012)
	for n in range(5):
		var left := lerpf(-w+0.78,w-0.78,float(n)/5)
		var right := lerpf(-w+0.78,w-0.78,float(n+1)/5)-0.042
		var z := depth+0.117
		var y := base-0.43-float((index+n)%3)*0.071
		m.quad(M.SILK,accent,Vector3(left+0.012,y,z+0.067),Vector3(right,y-0.034,z+0.06),Vector3(right,base-0.09,z),Vector3(left,base-0.09,z))
		fine.quad(M.SILK,Color("ebc18d"),Vector3(left+0.015,y+0.041,z+0.083),Vector3(right,y+0.007,z+0.079),Vector3(right,y+0.028,z+0.075),Vector3(left+0.015,y+0.062,z+0.082))
	m.mount(hut,"檐与廊",Vector3.ZERO,215)
	close_nodes.append(fine.mount(hut,"瓦当与细木",Vector3.ZERO,53))
	return hut

func desk(m: RefCounted, f: Transform3D, p: Vector3, w: float, d: float, height: float, stone := false) -> void:
	var type := M.BASALT if stone else M.CEDAR
	var tint := Color("736068") if stone else LIGHT_WOOD
	for sx in [-1,1]:
		for sz in [-1,1]:
			var a := p+Vector3((w*0.5-0.125)*sx,0,(d*0.5-0.113)*sz)
			m.beam(type,WOOD if not stone else tint.darkened(0.21),a,a+Y*(height-0.063),0.125,0.124)
			m.band(M.BRONZE,GOLD,a+Y*0.071,0.082,0.009,8)
			_block(f,a+Y*height*0.48,Vector3(0.125,height*0.96,0.124),"台足")
		var b: Vector3 = p+X*(w*0.5-0.125)*sx
		m.beam(type,tint.darkened(0.15),b+Vector3(0,height-0.15,-d*0.5+0.071),b+Vector3(0,height-0.15,d*0.5-0.071),0.095,0.138)
	for i in range(4):
		var a := p+Vector3(0,height-0.047,d*(-0.375+i*0.25))
		m.beam(type,tint.lightened(0.026*(i%3)),a-X*w*0.5,a+X*w*0.5,d*0.25-0.004,0.094)
	_block(f,p+Y*(height-0.047),Vector3(w,0.094,d),"案面")
