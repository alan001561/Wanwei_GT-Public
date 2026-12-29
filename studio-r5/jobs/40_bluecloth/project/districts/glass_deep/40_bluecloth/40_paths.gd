extends RefCounted
## 全部造景数据相对安全坪，以米为单位。只在公开接口与场景节点边界转换一次。

const ORIGIN := Vector3(8192, -228, -12288)
const MINIMUM := Vector3(6144, -680, -14336)
const MAXIMUM := Vector3(10240, -96, -10240)
const EDGE := [[-6, 0], [-6, 7], [-4, 9], [0, 10], [4, 9], [6, 7], [6, 0]]
const GATES := {
	"D39_40": [Vector3(-2048,-84,480), Vector3.LEFT, Vector3.BACK, "西口 · 缠溪"],
	"D40_45": [Vector3(-608,-36,2048), Vector3.BACK, Vector3.RIGHT, "南口 · 篷渡"]
}
const LANES := [[-34.,-21.],[-6.,6.],[21.,34.]]
const CROSS := [[-65.,-53.],[-19.,-11.],[2.,12.]]
const STREETS := ["缬花巷","点绢街","送汤里"]
const ROOMS := [
	# 门外地坪 x, z, 向屋内的 x 号, 屋面长度, 名称, 用途, 内深
	[-6.,-5.,-1.,10.4,"晒蓝棚","wash",7.15],
	[6.,-5.,1.,10.4,"箬骨伞行","umbrella",7.15],
	[-6.,-35.,-1.,11.8,"五香灶","cook",7.15],
	[6.,-36.,1.,12.4,"并盏茶馆","tea",7.15],
	[-34.,-39.,-1.,14.,"织灯局","loom",8.3],
	[34.,-38.,1.,13.7,"听漏窑","jar",8.3],
	[-34.,-4.,-1.,11.4,"寄笺亭","paper",7.6],
	[34.,-5.,1.,10.8,"篷脚铺","rope",7.6]
]

# 东西两端是明沟的岸坡。负高程在桥下穿过三条街，水面另占北岸 1.7 米。
const CHANNEL_X := [-66., -59., -42., -34., -21., -6., 6., 21., 34., 42., 59., 66.]

static func quays() -> Array[Rect2]:
	# 染坊与背铺之间留下的台基，各自精确收至墙线。只补上层，不盖住桥下暗沟。
	var result:Array[Rect2]=[]
	for side:float in [-1.,1.]:
		var lane:=6. if side>0. else -21.
		result.append(Rect2(lane,-22.,15.,3.))
		result.append(Rect2(lane,-11.,15.,.8))
		result.append(Rect2(lane,.2,15.,1.8))
		var house:Array=ROOMS[3 if side>0. else 2]
		var depth:float=house[6]
		var front:=6. if side>0. else -6.-depth
		var back:=6.+depth if side>0. else -21.
		var north:float=house[1]-house[3]*.5
		var south:float=house[1]+house[3]*.5
		result.append(Rect2(front,-44.,depth,44.+north))
		result.append(Rect2(front,south,depth,-28.-south))
		result.append(Rect2(back,-44.,15.-depth,1.17))
		result.append(Rect2(back,-29.17,15.-depth,1.17))
	return result

static func address(p: Vector3) -> Vector2i:
	return Vector2i(floori((p.x+16384.0)/256.0), floori((p.z+16384.0)/256.0))

static func contains(p: Vector3) -> bool:
	return p.x >= MINIMUM.x and p.x < MAXIMUM.x and p.y >= MINIMUM.y and p.y < MAXIMUM.y and p.z >= MINIMUM.z and p.z < MAXIMUM.z

static func mouths() -> Dictionary:
	var ports := {}
	for key in GATES:
		var g: Array = GATES[key]
		var sections := []
		for d in [0., 8., 16.]:
			var center: Vector3 = g[0] - g[1]*d
			var cuts := []
			for t in [-6., -3., 0., 3., 6.]:
				cuts.append({"p":center+g[2]*t,"n":Vector3.UP,"mat":"deep_slate_01"})
			var outline := []
			for v in EDGE:
				outline.append(center+g[2]*float(v[0])+Vector3.UP*float(v[1]))
			sections.append({"floor":cuts,"arch":outline})
		ports[key] = sections
	return ports

static func _riverbend(nodes: Array, width: float, reach: String, theme: int) -> Dictionary:
	# 拐弯前后各留一小段，圆弧化内侧。端点与支线汇合点保留原高程。
	var marks := PackedVector3Array()
	for n in nodes:
		marks.append(Vector3(n[0], n[1], n[2]))
	var path := PackedVector3Array([marks[0]])
	for j in range(1,marks.size()-1):
		var q := marks[j]
		var left := marks[j-1]-q
		var right := marks[j+1]-q
		var r := minf(38.,minf(left.length(),right.length())*.29)
		if r<4. or left.normalized().dot(right.normalized()) < -.999:
			path.append(q)
			continue
		var a := q+left.normalized()*r
		var b := q+right.normalized()*r
		for k in range(7):
			var u := k/6.
			path.append(a.lerp(q,u).lerp(q.lerp(b,u),u))
	path.append(marks[-1])
	# 三岔口的支路边缘也须同高，避免斜面交叠后在路心形成物理台阶。
	# 在两端保留约十二米同高的接坡段，并维持回转半径。
	for index in [0,1]:
		if index==1:path.reverse()
		var v:=path[1]-path[0]
		v.y=0.
		if v.length()>16.:
			path.insert(1,path[0]+v.normalized()*minf(12.,v.length()*.42))
		if index==1:path.reverse()
	var dense := PackedVector3Array([path[0]])
	for j in range(1,path.size()):
		var steps := maxi(1,ceili(path[j-1].distance_to(path[j])/21.0))
		for i in range(1,steps+1):
			dense.append(path[j-1].lerp(path[j],float(i)/steps))
	return {"id":reach,"p":dense,"width":width,"theme":theme}

static func trails() -> Array:
	# 河口、纱崖、南峪和旧汲水渠各随一侧壁面延伸，相交处共用结点。
	return [
		_riverbend([[-34,0,-59],[-78,0,-59],[-137,-3,-90],[-204,-4,-86],[-284,-7,-35],[-339,-9,-39],[-416,-11,-124],[-501,-13,-167],[-577,-14,-153],[-628,-15,-136]],8.4,"w0",0),
		_riverbend([[-628,-15,-136],[-715,-18,-107],[-790,-23,-31],[-862,-26,-16],[-934,-29,-44],[-1034,-31,-39],[-1113,-36,51],[-1180,-40,112],[-1241,-44,138],[-1310,-47,166]],8.4,"w1",1),
		_riverbend([[-1310,-47,166],[-1384,-51,196],[-1471,-57,276],[-1532,-60,306],[-1608,-63,308],[-1705,-67,272],[-1768,-70,301],[-1814,-74,385],[-1874,-78,436],[-1938,-82,474],[-1980,-84,480],[-2032,-84,480]],9.6,"w2",2),
		_riverbend([[-27.5,0,12],[-27.5,0,68],[-65,-3,146],[-56,-4,246],[-101,-7,325],[-154,-8.5,383],[-178,-9,448],[-170,-10,560],[-225,-13,667],[-309,-14,726],[-345,-16,829],[-330,-16.5,913],[-391,-17,1033],[-484,-20,1095],[-562,-21,1121],[-596,-22,1183],[-596,-23,1250]],8.6,"s0",1),
		_riverbend([[-596,-23,1250],[-596,-24,1300],[-640,-25,1375],[-638,-27,1452],[-582,-26,1510],[-518,-29,1645],[-505,-31,1718],[-567,-33,1801],[-606,-34,1907],[-608,-36,1984],[-608,-36,2032]],9.6,"s1",3),
		_riverbend([[-1310,-47,166],[-1282,-44,230],[-1207,-38,281],[-1188,-33,371],[-1230,-29,444],[-1237,-24,529],[-1202,-19,607],[-1115,-15,658],[-1009,-13,684],[-954,-14,752],[-944,-15,828],[-966,-17,913],[-923,-18,983],[-853,-18,1034],[-823,-19,1132],[-751,-21,1220],[-680,-22,1250],[-596,-23,1250]],6.8,"aqueduct",4),
		_riverbend([[27.5,0,-65],[27.5,0,-104],[73,1,-175],[127,4,-192],[183,9,-262],[150,14,-354],[69,18,-405],[52,21,-493],[-14,25,-604],[-113,28,-663],[-192,27,-644],[-278,25,-577],[-372,22,-565],[-452,15,-612],[-535,10,-594],[-602,6,-510],[-586,1,-434],[-535,-4,-364],[-550,-8,-288],[-629,-13,-203],[-628,-15,-136]],7.4,"gallery",5)
	]

static func offset_line(path: PackedVector3Array, i: int) -> Vector3:
	var a := path[maxi(i-1,0)]
	var b := path[i]
	var c := path[mini(i+1,path.size()-1)]
	var t1 := Vector3(b.x-a.x,0,b.z-a.z).normalized()
	var t2 := Vector3(c.x-b.x,0,c.z-b.z).normalized()
	if i==0: t1=t2
	if i==path.size()-1: t2=t1
	var t := (t1+t2).normalized()
	return Vector3(-t.z,0,t.x)/maxf(.82,t.dot(t1))

static func walks(paths: Array) -> Dictionary:
	var w := PackedVector3Array([Vector3.ZERO,Vector3(0,0,-15),Vector3(0,0,-59),Vector3(-27.5,0,-59)])
	var s := PackedVector3Array([Vector3.ZERO, Vector3(0,0,7), Vector3(-27.5,0,7)])
	var cut := PackedVector3Array()
	var gallery := PackedVector3Array([Vector3.ZERO, Vector3(0,0,-59),Vector3(27.5,0,-59)])
	for d in paths:
		if d.id.begins_with("w"): w.append_array(d.p)
		elif d.id.begins_with("s"): s.append_array(d.p)
		elif d.id=="aqueduct": cut=d.p
		else: gallery.append_array(d.p)
	w.append(Vector3(-2036.5,-84,480))
	s.append(Vector3(-608,-36,2036.5))
	var channel := PackedVector3Array([Vector3(-27.5,0,-15), Vector3(-62,0,-15), Vector3(-62,0,-25),Vector3(-59,0,-25),Vector3(-34,-5.4,-25), Vector3(34,-5.4,-25),Vector3(59,0,-25),Vector3(62,0,-25),Vector3(62,0,-15),Vector3(27.5,0,-15)])
	return {"D39_40":w,"D40_45":s,"aqueduct":cut,"gallery":gallery,"canal":channel}
