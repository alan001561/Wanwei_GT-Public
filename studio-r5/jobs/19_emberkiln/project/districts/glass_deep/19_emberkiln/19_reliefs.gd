extends RefCounted

# 坐标原点在案面中央，+Z 朝旅人。固定器与旅人留下的部分分别制网。
const M = preload("19_materials.gd")
const J = preload("19_joinery.gd")
const T = preload("19_tools.gd")
const Y := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const AQUA := Color("4eb3a4")
const CINNABAR := Color("c64d32")
const WAX := Color("f6bb63")
const FLAX := Color("c69961")
const IRON := Color("46353b")
const GOLD := Color("d59c53")
const BONE := Color("e1c39b")
const TEA := Color("845135")

static func _cord(m: RefCounted, nodes: Array, r: float, pigment := FLAX, k := M.CEDAR) -> void:
	for j in range(nodes.size()-1):
		m.rod(k,pigment,nodes[j],nodes[j+1],r,r,6)

static func _hoop(m: RefCounted, at: Vector3, radius: float, thickness: float, color: Color, recipe: int) -> void:
	var saved: Transform3D = m.xf
	m.xf = saved*Transform3D(Basis(X,PI*0.5),at)
	m.band(recipe,color,Vector3.ZERO,radius,thickness,20)
	m.xf = saved

static func _basin(m: RefCounted, p: Vector3, r: float, h: float, color: Color, recipe: int) -> void:
	m.spin(recipe,color,p,[[0,0],[0.42*r,0],[0.47*r,h*0.12],[0.76*r,h*0.35],[0.98*r,h*0.84],
		[r,h],[0.95*r,h],[0.91*r,h*0.78],[0.64*r,h*0.33],[0.42*r,h*0.16],[0,h*0.16]],28,0,0,color.lightened(0.17))
	m.band(M.BRONZE,GOLD,p+Y*h*0.931,r*0.985,r*0.018,28)

static func _rack(m: RefCounted, width: float, h: float, z: float) -> void:
	for side in [-1,1]:
		var base := Vector3(side*width,0,z)
		m.beam(M.CEDAR,J.WOOD,base,base+Y*(h+0.041),0.046,0.048)
		m.beam(M.CEDAR,TEA,base-Z*0.13+Y*0.022,base+Z*0.17+Y*0.022,0.086,0.044)
		m.rod(M.BRONZE,GOLD,base+Z*0.12,base+Y*0.183,0.012)
		for y in [0.075,h-0.061]:
			m.band(M.BRONZE,GOLD,base+Y*y,0.034,0.005,9)
	m.beam(M.CEDAR,J.LIGHT_WOOD,Vector3(-width-0.081,h,z),Vector3(width+0.081,h,z),0.056,0.057)

static func _rosette(m: RefCounted, base: Vector3, s: float, color: Color) -> void:
	for j in range(5):
		var a := Vector3(cos(TAU*j/5.0),0,sin(TAU*j/5.0))
		var n := a.cross(Y)*0.23*s
		var tip := base+a*s
		var mid := base+a*0.62*s+Y*0.005
		m.tri(M.BISQUE,color,base,mid,mid+n)
		m.tri(M.BISQUE,color,base,mid-n,mid)
		m.tri(M.BISQUE,color.lightened(0.14),mid,tip,mid+n)
		m.tri(M.BISQUE,color.lightened(0.14),mid-n,tip,mid)
	m.band(M.BRONZE,GOLD,base,s*0.21,s*0.055,14)

static func _seal(m: RefCounted, c: RefCounted) -> Vector3:
	var p := Vector3(-0.06,0,0.034)
	m.spin(M.CEDAR,TEA,p,[[0,0],[0.292,0],[0.313,0.028],[0.312,0.041],[0.283,0.04],[0.276,0.022],[0,0.022]],28)
	m.spin(M.BISQUE,Color("b96142"),p,[[0,0.021],[0.239,0.021],[0.25,0.051],[0.222,0.084],[0.21,0.088],[0,0.088]],32,5,0.035)
	for i in range(3):
		m.band(M.BISQUE,Color("bd7653"),p+Y*0.088,0.153+i*0.013,0.0023,32)
	var q := Vector3(0.384,0,-0.09)
	m.spin(M.CEDAR,J.LIGHT_WOOD,q,[[0,0],[0.101,0],[0.099,0.032],[0.036,0.047],[0.026,0.107],[0.049,0.146],[0.034,0.17],[0,0.18]],16,5,0.057)
	m.band(M.BRONZE,GOLD,q+Y*0.061,0.037,0.006,18)
	for i in range(4):
		var u := Vector3(-0.43+i*0.011,0.013,-0.18+i*0.071)
		m.rod(M.CEDAR,FLAX,u,u+Vector3(0.09,0.012,0.221),0.012,0.003)
	_rosette(c,p+Y*0.09,0.14,Color("633b39"))
	return p+Y*0.06

static func _mend(m: RefCounted, c: RefCounted) -> Vector3:
	var tint := Color("354754")
	for j in range(4):
		var p := Vector3(-0.29,0.014+j*0.032,-0.22+j*0.016)
		T._old_shingle(m,p,tint.lightened(j*0.035),0.422)
	T._old_shingle(m,Vector3(0,0.013,-0.24),tint,0.485)
	var crack: Array = []
	for j in range(8):
		var a := -0.885+0.252*j
		crack.append(Vector3(0.127*sin(a),0.014+(cos(a)-0.621)*0.127,0.044+sin(j*2.1)*0.016))
	_cord(m,crack,0.0032,IRON,M.ASH)
	for j in [1,4,6]:
		var q: Vector3 = crack[j]
		_cord(c,[q-Z*0.041,q-Z*0.033+Y*0.008,q+Z*0.034+Y*0.008,q+Z*0.042],0.0045,GOLD,M.BRONZE)
		for s in [-1,1]:
			c.spin(M.BRONZE,WAX,q+Z*0.04*s,[[0,0],[0.009,0],[0.007,0.006],[0,0.01]],9)
	m.rod(M.CEDAR,J.LIGHT_WOOD,Vector3(0.25,0.017,-0.14),Vector3(0.36,0.021,0.23),0.013,0.021)
	m.rod(M.BRONZE,IRON,Vector3(0.16,0.03,-0.121),Vector3(0.343,0.03,-0.164),0.027,0.034,8)
	return Vector3(0,0.07,0.021)

static func _water(m: RefCounted, c: RefCounted) -> Vector3:
	var p := Vector3(0.114,0,0.036)
	_basin(m,p,0.223,0.174,AQUA,M.JADE)
	var a := Vector3(-0.445,0,-0.062)
	m.rod(M.CEDAR,Color("718350"),a,a+Y*0.42,0.057,0.048,14)
	for j in range(4):
		m.band(M.CEDAR,Color("a2a25e"),a+Y*(0.025+0.124*j),0.055,0.006,14)
	var lip := p+Y*0.284-Z*0.039
	for j in range(10):
		var u := PI+PI*j*0.1
		var v := u+PI*0.1
		var r := (Y*sin(u)+Z*cos(u))*0.047
		var s := (Y*sin(v)+Z*cos(v))*0.047
		m.quad(M.CEDAR,Color("c5a55e"),a+Y*0.363+r,lip+r,lip+s,a+Y*0.363+s)
		m.quad(M.CEDAR,Color("758044"),a+Y*0.363+r*1.14,a+Y*0.363+s*1.14,lip+s*1.14,lip+r*1.14)
	m.rod(M.CEDAR,TEA,a+Y*0.12,a+Y*0.319+X*0.203,0.018)
	c.spin(M.WELL,Color("6dafb3"),p,[[0,0.142],[0.187,0.142],[0.199,0.143]],28)
	c.rod(M.WELL,Color("95cdc4"),lip-Y*0.043,lip+Vector3(0.018,-0.146,0),0.009,0.005)
	for j in range(3):
		c.band(M.WELL,Color("9ad5cb"),p+Vector3(0.018,0.145,-0.039),0.026+0.032*j,0.0016,24)
	return Vector3(-0.012,0.199,0)

static func _warning(m: RefCounted, c: RefCounted) -> Vector3:
	_rack(m,0.364,0.62,-0.114)
	m.beam(M.CEDAR,J.LIGHT_WOOD,Vector3(-0.10,0.02,-0.095),Vector3(-0.10,0.59,-0.095),0.184,0.076)
	for j in range(13):
		var a := Vector3(-0.19,0.056+j*0.042,-0.054)
		m.rod(M.BRONZE,GOLD if j%4 else CINNABAR,a,a+X*(0.111 if j%4==0 else 0.064),0.004,0.003)
	for j in range(5):
		m.band(M.CEDAR,FLAX,Vector3(0.185,0.012+j*0.02,0.15),0.124-j*0.012,0.011,20)
	var p := Vector3(0.122,0.216,-0.05)
	c.spin(M.JADE,AQUA,p,[[0,0],[0.031,0.01],[0.064,0.063],[0.053,0.121],[0.018,0.142],[0,0.145]],16)
	c.band(M.BRONZE,WAX,p+Y*0.07,0.064,0.005,16)
	_cord(c,[p+Y*0.143,p+Y*0.401,p+Y*0.433-Z*0.053,p+Y*0.405-Z*0.108,p+Y*0.268-Z*0.123],0.006)
	return Vector3(0,0.315,-0.067)

static func _glaze(m: RefCounted, c: RefCounted) -> Vector3:
	_rack(m,0.472,0.612,-0.083)
	for j in range(4):
		var q := Vector3(-0.307+0.205*j,0.16,-0.072)
		var t := c if j==2 else m
		var red := j in [0,2]
		_cord(t,[q+Y*0.242,q+Y*0.458+Z*0.038,q+Y*0.49,q+Y*0.452-Z*0.047,q+Y*0.244-Z*0.043],0.005)
		t.beam(M.BISQUE,BONE,q,q+Y*0.267,0.132,0.026)
		t.beam(M.RED if red else M.JADE,CINNABAR if red else AQUA,q,q+Y*(0.11+j*0.019),0.138,0.033)
		_hoop(t,q+Y*0.231+Z*0.017,0.014,0.003,GOLD,M.BRONZE)
	for j in range(2):
		_basin(m,Vector3(-0.151+0.286*j,0,0.154),0.101,0.068,CINNABAR if j else AQUA,M.RED if j else M.JADE)
	return Vector3(0,0.325,-0.055)

static func _meal(m: RefCounted, c: RefCounted) -> Vector3:
	m.beam(M.CEDAR,J.LIGHT_WOOD,Vector3(-0.62,0.027,-0.295),Vector3(0.69,0.027,-0.295),0.046,0.052)
	for side in [-1,1]:
		var p := Vector3(0.203*side,0,0.043)
		_basin(m,p,0.174,0.161,AQUA if side>0 else CINNABAR,M.JADE if side>0 else M.RED)
		m.spin(M.BROTH,WAX,p,[[0,0.128],[0.147,0.128],[0.153,0.13]],26)
		for j in range(6):
			var pt := p+Vector3(cos(j*2.4)*0.092,0.128,sin(j*2.4)*0.094)
			m.spin(M.BISQUE,Color("f9d185"),pt,[[0,0],[0.021,0],[0.024,0.013],[0.015,0.023],[0,0.025]],9,4,0.112)
		T._scoop(c if side>0 else m,p+Y*0.127-Z*0.031,Vector3(side*0.19,0.135 if side>0 else 0.197,-0.113))
	return Vector3(0.018,0.15,0)

static func _watch(m: RefCounted, c: RefCounted) -> Vector3:
	_rack(m,0.481,0.652,-0.13)
	for j in range(8):
		var p := Vector3(-0.372+0.106*j,0.085+0.049*j,-0.048)
		var high := j==7
		m.rod(M.CEDAR,TEA,p,p-Y*p.y,0.028,0.047,9)
		m.rod(M.BRONZE,GOLD,p,p-Z*0.124,0.043,0.041,9)
		J.arch(m,p,0.035,0.051,0.105,M.TILE,J.INK,8)
		_hoop(m,p+Z*0.004,0.036,0.006,GOLD,M.BRONZE)
		var lit := c if high else m
		lit.rod(M.PAPER,Color("ffab43") if high else Color("dd642b"),p,p+Z*0.007,0.029,0.03,10)
		if high:
			lit.spin(M.FLAME,Color("f79a3f"),p+Y*0.05,[[0,0],[0.021,0.021],[0.014,0.062],[0,0.107]],9)
	m.rod(M.BRONZE,GOLD,Vector3(-0.42,0.018,0.236),Vector3(0.448,0.018,0.236),0.011)
	return Vector3(0,0.325,-0.04)

static func _hawser(m: RefCounted, c: RefCounted) -> Vector3:
	for side in [-1,1]:
		var p: Vector3 = X*side*0.159-Z*0.033
		m.spin(M.CEDAR,J.WOOD,p,[[0,0],[0.097,0],[0.075,0.05],[0.049,0.258],[0.077,0.271],[0.074,0.305],[0,0.305]],11)
		m.band(M.BRONZE,GOLD,p+Y*0.257,0.061,0.01,12)
		for j in range(3):
			m.band(M.CEDAR,FLAX,p+Y*(0.062+0.036*j),0.079,0.019,16)
	var last := Vector3.ZERO
	for j in range(49):
		var t := TAU*j/48
		var p := Vector3(sin(t)*0.247,0.19+0.024*cos(t),0.102*sin(2*t)-0.033)
		if j>0:
			c.rod(M.CEDAR,FLAX,last,p,0.018,0.018,8)
		last = p
	_cord(c,[last,Vector3(-0.035,0.128,0.083),Vector3(-0.031,0.023,0.161),Vector3(0.317,0.018,0.246)],0.016)
	for j in range(4):
		m.rod(M.CEDAR,TEA,Vector3(-0.51+j*0.054,0.038,-0.2),Vector3(-0.45+j*0.055,0.038,0.185),0.034,0.027,9)
	return Vector3(0,0.149,0.003)

static func _chimes(m: RefCounted, c: RefCounted) -> Vector3:
	_rack(m,0.46,0.741,-0.12)
	for j in range(3):
		var p := Vector3((j-1)*0.278,0.31+j*0.057,-0.087)
		var k := M.BRONZE if j==1 else M.JADE
		m.spin(k,GOLD if j==1 else AQUA,p,[[0.104,0.012],[0.114,0.011],[0.119,0.02],[0.081,0.084],[0.074,0.153],[0.057,0.194],[0,0.211]],20,6,0.031)
		m.band(M.BRONZE,WAX,p+Y*0.038,0.109,0.006,18)
		m.rod(M.CEDAR,FLAX,p+Y*0.21,Vector3(p.x,0.747,-0.12),0.004)
		var t := c if j==1 else m
		t.rod(M.BRONZE,IRON,p+Y*0.185,p-Y*0.058,0.004)
		t.spin(M.BRONZE,GOLD,p-Y*0.064,[[0,0],[0.026,0.019],[0.031,0.037],[0.019,0.051],[0,0.06]],12)
		var ribbon := p-Y*0.064
		t.quad(M.SILK,CINNABAR,ribbon-X*0.029-Y*0.16+Z*0.051,ribbon+X*0.031-Y*0.188+Z*0.051,ribbon+X*0.023,ribbon-X*0.023)
	return Vector3(0,0.382,-0.054)

static func _letter(m: RefCounted, c: RefCounted) -> Vector3:
	var p := Vector3(0.177,0,-0.024)
	T.jar(m,p,0.73,Color("498985"),M.JADE)
	m.spin(M.CEDAR,TEA,p+Y*0.401,[[0,0],[0.144,0],[0.143,0.028],[0,0.028]],20)
	m.band(M.BRONZE,GOLD,p+Y*0.427,0.133,0.006,20)
	for i in range(3):
		var q := Vector3(-0.472+0.092*i,0.047,-0.193+i*0.027)
		m.rod(M.BISQUE,BONE,q,q+Z*0.369,0.041,0.043,14)
		m.rod(M.CEDAR,J.WOOD,q+Z*0.09,q+Z*0.136,0.046,0.045,14)
		m.rod(M.BISQUE,TEA,q+Z*0.369,q+Z*0.379,0.014)
	c.spin(M.BISQUE,CINNABAR,p+Y*0.429,[[0,0],[0.089,0],[0.085,0.021],[0,0.021]],18,7,0.045)
	_rosette(c,p+Y*0.451,0.061,WAX)
	_cord(c,[p+Y*0.451,p+Y*0.44+Z*0.149,p+Y*0.296+Z*0.203],0.012,CINNABAR)
	return Vector3(0,0.262,0.026)

static func _embers(m: RefCounted, c: RefCounted) -> Vector3:
	var p := Vector3(-0.055,0,-0.027)
	_basin(m,p,0.285,0.21,Color("854f42"),M.BISQUE)
	m.spin(M.ASH,Color("594a51"),p,[[0,0.146],[0.218,0.148],[0.251,0.177]],22)
	for j in range(11):
		var t := TAU*j/11.0
		var q := p+Vector3(cos(t)*0.177,0.172,sin(t)*0.179)
		m.spin(M.ASH,Color("85716c").lightened(0.051*(j%3)),q,[[0,0],[0.067,0],[0.055,0.062],[0,0.093]],7,3,0.15)
	for j in range(5):
		var q := p+Vector3(0.054*cos(j*2.5),0.162,0.06*sin(j*2.5))
		c.spin(M.FISSURE,Color("e05b27"),q,[[0,0],[0.048,0.016],[0.021,0.058],[0,0.064]],7,4,0.128)
		c.spin(M.FLAME,WAX,q+Y*0.03,[[0,0],[0.024,0.027],[0.018,0.076],[0,0.147+0.032*sin(j*3.92)]],8,2,0.02)
	for j in range(2):
		m.rod(M.BRONZE,IRON,Vector3(0.392,0.016,-0.22),Vector3(0.359+j*0.065,0.02,0.188),0.014)
	return Vector3(-0.044,0.194,0)

static func carve(m: RefCounted, c: RefCounted, i: int) -> Vector3:
	match i:
		0: return _seal(m,c)
		1: return _mend(m,c)
		2: return _water(m,c)
		3: return _warning(m,c)
		4: return _glaze(m,c)
		5: return _meal(m,c)
		6: return _watch(m,c)
		7: return _hawser(m,c)
		8: return _chimes(m,c)
		9: return _letter(m,c)
		_: return _embers(m,c)
