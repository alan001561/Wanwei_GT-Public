extends RefCounted

# 河岸只用河道实测断面摆放，路灯与踏印只用本区可达面。洞壁和道路不按地址格铺装饰。
const P = preload("19_plan.gd")
const M = preload("19_materials.gd")
const B = preload("19_mesh.gd")
const J = preload("19_joinery.gd")
const T = preload("19_tools.gd")
const Story = preload("19_memories.gd")
const Boat = preload("19_wharf.gd")
const Y := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const LEAF := Color("52897d")
const DRY := Color("bf7251")
const HERB := Color("99b363")
const SOIL := Color("4b4345")
const TIDE := Color("36747b")
const LIGHT := Color("f18a3e")
const ASH := Color("776968")
var parent: Node3D
var bank: RefCounted
var road: RefCounted
var batches: Dictionary = {}
var details: Array[MeshInstance3D] = []
var crowns: Array[MeshInstance3D] = []
var ranges: Array[float] = []
var points: Array[Vector3] = []
var last := Vector3.INF
var rng := RandomNumberGenerator.new()
var folios := 0
var annuals := 0
var lights := 0
var arrows := 0
var shingles := 0
var marks := 0
var posts: Array[Vector3] = []
var landings: Dictionary = {}
var boat: Node3D
var pool: Vector3

func _init(root: Node3D, library: RefCounted, path: RefCounted, geology: RefCounted) -> void:
	bank = library
	road = path
	rng.seed = 194081
	parent = Node3D.new()
	parent.name = "19_烟火与水土"
	parent.position = P.O
	root.add_child(parent)
	_gardens(geology)
	_slopes()
	_light_ways()
	_ends()
	_bridge()
	_finish()

func _batch(local: Vector3, fine := false) -> RefCounted:
	var address := P.cell(local+P.O)
	var key := Vector3i(address.x,int(fine),address.y)
	if not batches.has(key):
		var p := Vector3(address.x*256-16384+128,0,address.y*256-16384+128)-Vector3(P.O.x,0,P.O.z)
		var m := B.new(bank)
		m.xf.origin = -p
		batches[key] = [m,p]
	return batches[key][0]

func _finish() -> void:
	for key in batches:
		var item: Array = batches[key]
		var tiny: bool = key.y==1
		var node: MeshInstance3D = item[0].mount(parent,("手迹" if tiny else "沿岸")+"_%d_%d"%[key.x,key.z],item[1])
		node.set_meta("address",Vector2i(key.x,key.z))
		node.set_meta("fine",tiny)
		if tiny:
			details.append(node)
		crowns.append(node)
		var aabb := node.get_aabb()
		# 引擎从整页的包围盒中心计算视距。把页半径算进去，站在页边也能看见脚边的锔线。
		var radius := aabb.size.length()*0.5
		node.visibility_range_end = radius+(55.0 if tiny else 180.0)
		node.visibility_range_end_margin = 8.0
		points.append(P.O+node.position+aabb.get_center())
		ranges.append(radius)
	batches.clear()

func focus(p: Vector3, low: bool, force := false) -> void:
	if not force and last.distance_squared_to(p)<64.0:
		return
	last = p
	for i in range(crowns.size()):
		var obj := crowns[i]
		var tiny: bool = obj.get_meta("fine")
		var radius := ranges[i]+(106.0 if tiny else (138.0 if low else 294.0))
		obj.visible = not (tiny and low) and points[i].distance_squared_to(p)<radius*radius
	boat.visible = pool.distance_squared_to(p-P.O)<(147.0 if low else 320.0)**2

func _leaf(m: RefCounted, base: Vector3, axis: Vector3, tall: float, reach: float, wide: float, tint: Color) -> void:
	var s = m.surface(M.LEAF)
	var side := axis.cross(Y)
	var start: int = s.vertices.size()
	for j in range(6):
		var u := j*0.2
		var r := wide*(0.023+pow(maxf(0.0,sin(PI*u)),0.71))*(1.13-0.52*u)
		var p := base+axis*reach*(0.3*u+0.7*u*u)+Y*tall*(u+0.32*sin(PI*u))
		var dir := (axis*reach*(0.3+1.4*u)+Y*tall*(1.0+1.0053*cos(u*PI))).normalized()
		var n := side.cross(dir).normalized()
		for k in range(3):
			var v := float(k)-1.0
			var vertex := p+side*r*v+n*r*(1.0-absf(v))*0.29
			s.vertex(m.xf*vertex,(m.xf.basis*(n+side*v*0.22)).normalized(),tint,Vector2(k*0.5,u))
		if j>0:
			for k in range(2):
				var index: int = start+3*(j-1)+k
				s.face(index,index+1,index+3)
				s.face(index+3,index+1,index+4)
	folios += 1

func _clump(m: RefCounted, foot: Vector3, color: Color, s: float, wet: bool, count: int) -> void:
	var angle := rng.randf_range(0.0,TAU)
	for k in range(count):
		var a := angle+k*2.44
		var outward := Vector3(cos(a),0,sin(a))
		var tint := color.lerp(HERB if wet else J.MARL,rng.randf_range(0.0,0.36))
		var h := s*rng.randf_range(0.58,1.68)
		var spread := s*(rng.randf_range(0.26,0.74) if wet else rng.randf_range(0.71,1.33))
		_leaf(m,foot+outward*0.06*s,outward,h,spread,s*(0.084 if wet else 0.14),tint)
	annuals += 1

func _gardens(geology: RefCounted) -> void:
	for r in geology.waters:
		var course: Array = geology.waters[r]
		for j in range(1,course.size()-1):
			var place: Vector3 = course[j]
			var tangent: Vector3 = (course[j+1]-course[j-1]).cross(Y).normalized()
			var wet: bool = r!=2
			var channel := (2.48 if wet else 1.49)*(1.0+0.21*sin(j*0.57)+0.12*cos(j*1.13))
			# 潭边留出卸货道，干热处只在岩后背阴面留成丛耐热叶。
			if r==5 and place.distance_to(Story.stop(7)-P.O)<28.0:
				continue
			if j%3==0 or (not wet and j%2==0):
				continue
			var q := place+tangent*channel*1.38+Y*0.361
			var m := _batch(q)
			var radius := rng.randf_range(0.64,1.53)
			m.spin(M.BASALT,SOIL,q,[[0,-2.67],[radius*1.12,-2.26],[radius,-0.31],[radius*0.72,0.09],[0,0.14]],8,3,0.17)
			var s := rng.randf_range(0.49,1.16)*(1.0 if wet else 0.56)
			_clump(m,q+Y*0.109,LEAF if wet else DRY,s,wet,6+j%4)
			if wet and j%5==1:
				var fine := _batch(q,true)
				for t in range(3):
					var a := q+X*(t-1)*0.127+Y*0.079
					var tip := a+Y*(s*1.35+0.17*t)+Z*0.186
					fine.rod(M.CEDAR,HERB,a,tip,0.014,0.007,5)
					fine.spin(M.PAPER,Color("ecae68"),tip,[[0,0],[0.049,0.031],[0.038,0.117],[0,0.166]],8,5,0.104)
	# 窑背灌溉槽边的矮叶和迟花，沿已有泉瀑的水脚向下游排开。
	for j in range(18):
		var at := Vector3(13.6+1.73*cos(j*0.44),-6.42-0.044*j,-23.4+j*1.48)
		var m := _batch(at)
		var r := rng.randf_range(0.48,1.19)
		m.spin(M.BASALT,SOIL,at,[[0,-3],[r*1.3,-2.8],[r,-0.31],[r*0.82,0.08],[0,0.13]],9,3,0.073)
		_clump(m,at+Y*0.101,LEAF,0.92,true,11)
	var near_wharf := Story.stop(7)-P.O-Story.heading(7)*10.8-Y*6.73
	var distance := INF
	for point: Vector3 in geology.waters[5]:
		if point.distance_squared_to(near_wharf)<distance:
			pool = point
			distance = point.distance_squared_to(near_wharf)
	boat = Boat.build(parent,bank,pool,Story.heading(7))

func _surface(p: Vector3) -> Vector3:
	var h: float = road.floor_height(P.O+p)
	return Vector3(p.x,h-P.O.y,p.z)

func _guide_chip(m: RefCounted, p: Vector3, dir: Vector3, span: float, color: Color, lit: bool) -> void:
	var axis := dir.cross(Y).normalized()
	var forward := Y.cross(axis)
	for side: int in [-1,1]:
		var a := _surface(p+forward*span*0.28+axis*side*0.009)
		var b := _surface(p+axis*side*span*0.42-forward*span*0.16)
		var c := _surface(p+axis*side*span*0.42-forward*span*0.023)
		var d := _surface(p+forward*span*0.413+axis*side*0.009)
		if a.is_finite() and b.is_finite() and c.is_finite() and d.is_finite():
			m.quad(M.PAPER if lit else M.JADE,color,a+Y*0.008,b+Y*0.008,c+Y*0.008,d+Y*0.008)
			arrows += 1

func _slopes() -> void:
	for span in road.spans:
		var route: int = span[0]
		if not route in [0,7,8]:
			continue
		var a: Vector3 = span[2]-P.O
		var b: Vector3 = span[3]-P.O
		var dir := (b-a).normalized()
		var normal := dir.cross(Y).normalized()
		var edge := 3.18 if route==0 else 2.77
		for side: int in [-1,1]:
			var m := _batch(a)
			var start := a.lerp(b,0.11)+normal*side*edge
			var stop := a.lerp(b,0.89)+normal*side*edge
			# 沿坡逐点取地，铜边和釉线略高于石缝。
			var n := ceili(a.distance_to(b)/0.81)
			for j in range(n):
				var p := start.lerp(stop,float(j)/n)
				var q := start.lerp(stop,float(j+1)/n)
				var u := _surface(p-normal*0.043)+Y*0.011
				var v := _surface(p+normal*0.043)+Y*0.011
				var w := _surface(q+normal*0.043)+Y*0.011
				var z := _surface(q-normal*0.043)+Y*0.011
				if u.is_finite() and v.is_finite() and w.is_finite() and z.is_finite():
					m.quad(M.PAPER if j%4==0 else M.JADE,Color("64b8aa") if j%4==0 else TIDE,u,v,w,z)
			_guide_chip(m,a.lerp(b,0.5)+normal*side*(edge-0.47),dir,0.51,Color("4eaaa0"),true)
		if route!=7:
			continue
		var detail := _batch(a,true)
		for j in range(7):
			var point := _surface(a.lerp(b,0.16+0.105*j)+normal*(2.12+0.25*sin(j*1.33)))
			if not point.is_finite():
				continue
			var basis := Basis(normal,normal.cross(dir).normalized(),-dir).rotated(Y,0.089*cos(j*1.46))
			var prior: Transform3D = detail.xf
			detail.xf = prior*Transform3D(basis,point)
			if j%3!=2:
				T._old_shingle(detail,Vector3(0,0.011,-0.19),J.INK.lightened(0.032*(j%4)),0.399)
				var stitch := [Vector3(-0.085,0.026,-0.03),Vector3(-0.04,0.054,0.003),
					Vector3(0.019,0.060,-0.012),Vector3(0.085,0.026,0.07)]
				for k in range(3):
					detail.rod(M.BRONZE,J.GOLD,stitch[k],stitch[k+1],0.004)
				shingles += 1
			for k in range(5):
				var soot := Vector3(-0.38+0.079*k,0.006,0.31*cos(j*3.19+k*1.78))
				detail.spin(M.ASH,ASH.darkened(0.18+0.037*k),soot,[[0,0],[0.076,0.0001],[0.061,0.012],[0,0.017]],9,3,0.16)
				marks += 1
			detail.xf = prior
	for j in range(4):
		var q := Vector3(-0.88*j,-3.6,-29.9-j*0.98)
		_guide_chip(_batch(q),q,Vector3(-0.87,0,-1),0.46,Color("52aea2"),true)

func _post(pt: Vector3, front: Vector3, tint: Color, tall: float, style: int) -> void:
	var p := _surface(pt)
	if not p.is_finite():
		return
	var m := _batch(p)
	var d := _batch(p,true)
	var frame := Transform3D(Basis(Y,atan2(front.x,front.z)),p)
	var saved: Transform3D = m.xf
	var previous: Transform3D = d.xf
	m.xf = saved*frame
	d.xf = previous*frame
	m.spin(M.BASALT,Color("594959"),Vector3.ZERO,[[0,-0.044],[0.23,-0.041],[0.212,0.119],[0.14,0.184],[0.12,0.292],[0,0.3]],8)
	m.rod(M.CEDAR,J.WOOD,Y*0.18,Y*tall,0.095,0.061,8)
	var p0 := Y*(tall-0.28)
	m.beam(M.CEDAR,J.LIGHT_WOOD,p0-X*0.15,p0+X*0.49+Y*0.099,0.081,0.095)
	m.rod(M.CEDAR,TEA,p0-Y*0.389,p0+X*0.307+Y*0.057,0.039,0.034,7)
	m.rod(M.FIBRE,J.STRING,p0+X*0.382+Y*0.064,p0+X*0.382-Y*0.157,0.012)
	var hang := p0+X*0.382-Y*0.507
	m.spin(M.PAPER,tint,hang,[[0,0],[0.074,0],[0.113,0.061],[0.15,0.277],[0.106,0.334],[0,0.363]],10,5,0.051)
	m.band(M.BRONZE,J.GOLD,hang+Y*0.33,0.108,0.019,12)
	m.spin(M.TILE,J.INK,Y*tall,[[0,0],[0.136,0],[0.143,0.043],[0.055,0.107],[0,0.186]],8)
	for ring in range(style+1):
		var q := Vector3(0,0.67+ring*0.118,0)
		m.band(M.JADE if style!=1 else M.RED,tint,q,0.096,0.033,8)
	d.quad(M.SILK,tint,hang-Y*0.355-X*0.063,hang-Y*0.291+X*0.054,hang+X*0.062,hang-X*0.062)
	for j in range(4):
		d.band(M.FIBRE,Color("b5854b"),Y*(tall-0.459+j*0.042),0.082,0.014,10)
	m.xf = saved
	d.xf = previous
	# 指示灯身与杆脚分别保留实体。灯不侵入路口和主线净宽。
	var xf := Transform3D(frame.basis,P.O+p)
	road.add_solid(xf*Transform3D(Basis.IDENTITY,Y*tall*0.5),Vector3(0.43,tall,0.43),"沿岸石座")
	road.add_solid(xf*Transform3D(Basis.IDENTITY,hang+Y*0.069),Vector3(0.316,0.58,0.316),"沿岸灯绡")
	posts.append(P.O+p)
	lights += 1

const TEA := Color("97503b")
func _light_ways() -> void:
	var rest := [0.0,35.0,41.0,42.0,22.0,41.0,19.0]
	for span in road.spans:
		var r: int = span[0]
		if not r in [1,2,3,4,5,6] or span[8]:
			continue
		var a: Vector3 = span[2]-P.O
		var b: Vector3 = span[3]-P.O
		var length := a.distance_to(b)
		var side := (b-a).cross(Y).normalized()
		var k := int([0,0,1,2,1,0,2][r])
		var color: Color = [Color("71bfb2"),Color("fd8e45"),Color("f2c36d")][k]
		var advance: float = rest[r]
		while advance<length:
			var q := a.lerp(b,advance/length)
			var valid := advance>4.3 and length-advance>4.3 and maxf(absf(q.x),absf(q.z))<1994.0
			if r==4 and absf(q.x)<40.0:
				valid = false
			if valid:
				var dir := side*(-1.0 if lights%2 else 1.0)
				var p := q+dir*(float(P.PATHS[r][1])-0.51)
				_post(p,-dir,color,rng.randf_range(1.9,2.75),k)
				var m := _batch(q)
				_guide_chip(m,q+dir*1.84,a-b,0.591,color,false)
			advance += rng.randf_range(51.0,93.0) if r!=4 else rng.randf_range(40.0,66.0)
		rest[r] = advance-length

func _ends() -> void:
	var k := 0
	for id in P.SEAMS:
		var dir: Vector3 = P.SEAMS[id][1]
		var side := P.along(id)
		var tint: Color = [Color("68c6b3"),Color("ff7f38"),Color("e9ba6c")][k]
		var q := P.inward(id,39.0)-P.O
		var m := _batch(q)
		var d := _batch(q,true)
		landings[id] = []
		for s: int in [-1,1]:
			_post(q+side*s*3.98,-dir,tint,3.72,k)
			landings[id].append(P.O+q+side*s*3.98)
			var edge := q-dir*7.0+side*5.9*s
			m.rod(M.BASALT,SOIL,edge-Y*11.5,edge,1.41,1.1,9)
			# 涧口是集水缸，脊口是烧窑薪，汀口留了候渡的挑担和空饭瓮。
			match k:
				0:
					T.jar(m,edge,2.4,TIDE,M.JADE,true)
					m.spin(M.WELL,Color("699f9a"),edge+Y*0.64,[[0,0],[0.65,0.004]],19)
					_clump(d,edge+Y*0.48,HERB,1.6,true,9)
				1:
					for j in range(9):
						var at := edge+side*(j%3-1)*0.34+Y*(0.16+floori(j/3.0)*0.31)
						m.rod(M.CEDAR,J.WOOD,at-dir*0.73,at+dir*0.69,0.164,0.14,7)
						d.rod(M.CEDAR,J.LIGHT_WOOD,at-dir*0.731,at-dir*0.76,0.143,0.14,7)
				2:
					T.jar(m,edge-X*0.36,1.28,J.BRICK,M.RED)
					T.jar(m,edge+X*0.41,1.39,J.INK,M.TILE)
					d.rod(M.CEDAR,J.LIGHT_WOOD,edge-X*0.7+Y*0.82,edge+X*0.84+Y*0.82,0.036)
		for j in range(3):
			_guide_chip(m,q+dir*(j*1.08+9.6),-dir,0.96,tint,true)
		k += 1

func _bridge() -> void:
	var m := _batch(Vector3(0,0,153))
	for side: int in [-1,1]:
		for j in range(15):
			var p := Vector3(-27.0+j*3.8,0,153.0+side*3.15)
			m.spin(M.BASALT,Color("685665"),p,[[0,-0.05],[0.141,-0.04],[0.13,0.21],[0.082,0.28],[0.074,0.91],[0.124,0.958],[0.083,1.044],[0,1.093]],8)
			m.band(M.BRONZE,J.GOLD,p+Y*0.918,0.098,0.021,8)
			road.add_solid(Transform3D(Basis.IDENTITY,P.O+p+Y*0.54),Vector3(0.276,1.08,0.276),"回焰桥望柱")
			if j<14:
				var q := p+X*3.8
				for h: float in [0.33,0.79]:
					var a := p+Y*h
					for k in range(1,7):
						var u := k/6.0
						var b := p.lerp(q,u)+Y*(h-0.11*sin(u*PI))
						m.rod(M.FIBRE,Color("c68d57"),a,b,0.024,0.024,6)
						a = b
				road.add_solid(Transform3D(Basis.IDENTITY,P.O+p+Vector3(1.9,0.476,0)),Vector3(3.8,0.79,0.055),"回焰桥缆")
