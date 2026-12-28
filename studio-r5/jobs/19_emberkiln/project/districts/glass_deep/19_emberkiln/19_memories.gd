extends RefCounted

# 路段、折点、朝向、物件、动词、来由、改变后的短记、动作声。灯下第十二位仍由归灯架维护。
const P = preload("19_plan.gd")
const B = preload("19_mesh.gd")
const M = preload("19_materials.gd")
const J = preload("19_joinery.gd")
const Relief = preload("19_reliefs.gd")
const ROWS := [
	[0,1,1,"五瓣泥印","钤泥印","小杏仁说自己还够不着手轮，先替新来的师傅盖个章。","泥饼上开了五瓣杏花。","泥"],
	[7,3,-1,"漏雨旧瓦","锔旧瓦","汤铺漏雨那晚，瓦匠把仅剩的三枚铜钉留给了学徒。","雨水这回该顺着瓦沟走了。","锔"],
	[8,3,1,"竹槽分泉","接清泉","拉坯师把竹槽截短半尺，让挑水人也能喝一口。","满瓯泉水里映着竹节。","水"],
	[1,6,-1,"涨水木尺","系浮子","上回水涨淹了柴埠，舟子把平安水位刻在尺背。","青浮子已系在旧水线。","木"],
	[2,7,1,"失色试片","挂试片","釉师没舍得扔那片烧绿的红釉。她从此给每窑留两片样。","同一把铜花，火里分出了红和青。","盏"],
	[3,11,-1,"夜班饭担","添小勺","夜班送饭的阿婆走到这里，总会听见担里少了一声响。","长短两柄勺，终于又凑成一对。","汤"],
	[4,4,1,"八火更牌","拨亮火眼","守桥人看不清更漏，便数对岸的火眼。八盏齐了就换班。","抬头向北，八阶窑正好接住更牌的火。","钟"],
	[5,4,-1,"柴舟绳结","扣缆绳","满船干薪卸掉一半，船身升了。老船工总在这儿补一道结。","绳结收紧了，空船能安心过夜。","木"],
	[6,6,1,"哑了的铃","还铃舌","送坯人怕响铃吓着头一回过岭的小杏仁，悄悄取下了铜舌。","小杏仁早已敢独自翻岭。听，风来了。","铃"],
	[1,16,1,"两地家书","封信筒","涧西的窑工每月寄一张拓印。家里人摸一摸，就知道新碗有多大。","信泥封妥，等下一趟柴船。","泥"],
	[2,16,-1,"借火人家","护火种","守夜人把炉灰拢成窝。赶早班的人不必再摸黑生火。","灰窝里一点橙光，足够煨热一壶水。","炭"],
]
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const TOP := 0.845
const BEAT := 0.68
var kiosks: Array[Node3D] = []
var details: Array[MeshInstance3D] = []
var tokens: Array[MeshInstance3D] = []
var targets: Array[Vector3] = []
var poses: Array[Transform3D] = []
var toes: Array[Vector3] = []
var moving := -1
var age := BEAT
var last := Vector3.INF
var mask := 0

static func stop(i: int) -> Vector3:
	if i==11:
		return P.HOME
	var row: Array = ROWS[i]
	return P.place(P.PATHS[row[0]][2][row[1]])

static func heading(i: int) -> Vector3:
	var row: Array = ROWS[i]
	var knots: Array = P.PATHS[row[0]][2]
	var dir := P.place(knots[row[1]+1])-P.place(knots[row[1]-1])
	return dir.cross(Y).normalized()*float(row[2])

static func title(i: int) -> String:
	return "回礼碗铃" if i==11 else ROWS[i][3]

static func route(i: int) -> String:
	return "归灯" if i==11 else P.PATHS[ROWS[i][0]][0]

static func total(bits: int) -> int:
	var n := 0
	for i in range(12):
		n += (bits >> i) & 1
	return n

func _init(parent: Node3D, bank: RefCounted, road: RefCounted) -> void:
	var group := Node3D.new()
	group.name = "19_沿途人家"
	parent.add_child(group)
	for i in range(ROWS.size()):
		var row: Array = ROWS[i]
		var here := stop(i)
		var front := heading(i)
		var shift := float(P.PATHS[row[0]][1])-0.81
		var at := here-front*shift
		at.y = road.floor_height(at)
		var hut := Node3D.new()
		hut.name = "19_%02d_%s" % [i+1,row[3]]
		hut.transform = Transform3D(Basis(Y,atan2(front.x,front.z)),at)
		group.add_child(hut)
		kiosks.append(hut)
		var desk := B.new(bank)
		var detail := B.new(bank)
		_mount(desk,detail,hut.transform,road,i)
		desk.mount(hut,"歇脚案",Vector3.ZERO,105)
		details.append(detail.mount(hut,"路边针脚",Vector3.ZERO,46))
		var art := B.new(bank)
		var change := B.new(bank)
		var aim := Relief.carve(art,change,i)
		art.mount(hut,row[3],Y*TOP,48)
		var token := change.mount(hut,row[4],Y*TOP,44)
		token.visible = false
		tokens.append(token)
		poses.append(token.transform)
		targets.append(hut.transform*(aim+Y*TOP))
		road.add_solid(hut.transform*Transform3D(Basis.IDENTITY,Vector3(0,0.57,0)),Vector3(1.68,1.14,0.80),row[3])
		road.add_solid(hut.transform*Transform3D(Basis.IDENTITY,Vector3(-0.72,1.04,-0.29)),Vector3(0.17,2.08,0.16),"路灯")
		if i in [3,4,6,8]:
			road.add_solid(hut.transform*Transform3D(Basis.IDENTITY,Vector3(0,1.35,-0.13)),Vector3(0.95,0.78,0.15),"挂架")

func _mount(m: RefCounted, d: RefCounted, frame: Transform3D, road: RefCounted, i: int) -> void:
	var stone := i in [1,2,6,10]
	var type := M.BASALT if stone else M.CEDAR
	var color := Color("756375") if stone else J.WOOD
	var top_tint := Color("8a7477") if stone else J.LIGHT_WOOD
	for s in [-1,1]:
		for t in [-1,1]:
			var foot := Vector3(s*0.68,0,t*0.27)
			var real := frame*foot
			foot.y = road.floor_height(real)-frame.origin.y
			toes.append(frame*foot)
			m.spin(type,color,foot,[[0,-0.025],[0.115,-0.025],[0.118,0.05],[0.083,0.10],[0.072,0.17],[0.065,TOP-0.075-foot.y],[0,TOP-0.075-foot.y]],8)
			d.band(M.BRONZE,J.GOLD,foot+Y*0.16,0.074,0.008,12)
		var q: Vector3 = X*s*0.68+Y*0.31
		m.beam(type,color,q-Z*0.29,q+Z*0.29,0.105,0.092)
		var edge: Vector3 = Z*s*0.27+Y*(TOP-0.144)
		m.beam(type,color,edge-X*0.73,edge+X*0.73,0.095,0.139)
	m.beam(type,color,Vector3(-0.69,0.30,0),Vector3(0.69,0.30,0),0.082,0.093)
	for j in range(3):
		var p := Y*(TOP-0.043)+Z*0.264*(j-1)
		m.beam(type,top_tint.lightened(0.021*j),p-X*0.84,p+X*0.84,0.262,0.086,0.07)
	# 釉灯挂在桌外沿。近看时中心不被横檩遮住。
	var corner := Vector3(-0.72,TOP,-0.29)
	m.rod(M.CEDAR,J.WOOD,corner,corner+Y*1.235,0.056,0.043)
	m.beam(M.CEDAR,J.LIGHT_WOOD,corner+Y*1.14-X*0.435,corner+Y*1.16+X*0.115,0.066,0.06)
	m.rod(M.BRONZE,J.GOLD,corner+Y*1.14-X*0.32,corner+Y*1.01-X*0.32,0.008)
	J.lantern(m,corner+Y*0.618-X*0.32,0.84,i in [0,2,3,7,8,9])
	var stripe := Color("3a8b86") if i%3 else Color("c75a37")
	for j in range(3):
		var a := Vector3(-0.79+j*0.102,TOP-0.004,0.39)
		var b := a+X*0.099
		var end := -Y*(0.22 if j!=1 else 0.31)+Z*0.024
		d.quad(M.SILK,stripe,a+end,b+end,b,a)
		d.quad(M.SILK,Color("ffd08c"),a+end+Y*0.022+Z*0.003,b+end+Y*0.022+Z*0.003,b+end+Y*0.038+Z*0.003,a+end+Y*0.038+Z*0.003)

func focus(p: Vector3, low: bool, force := false) -> void:
	if not force and p.distance_squared_to(last)<16.0:
		return
	last = p
	for i in range(kiosks.size()):
		kiosks[i].visible = p.distance_squared_to(kiosks[i].position)<(76.0 if low else 133.0)**2
		details[i].visible = not low

func near(p: Vector3) -> int:
	for i in range(kiosks.size()):
		if kiosks[i].position.distance_squared_to(p)>25.0:
			continue
		var q := kiosks[i].basis.transposed()*(p-kiosks[i].position)
		if absf(q.y)<0.95 and absf(q.x)<2.2 and q.z>0.51 and q.z<4.55:
			return i
	return -1

func sync(bits: int) -> void:
	mask = bits & 2047
	moving = -1
	age = BEAT
	for i in range(tokens.size()):
		tokens[i].visible = bool(mask & (1<<i))
		tokens[i].transform = poses[i]

func reveal(i: int, bits: int) -> void:
	sync(bits)
	moving = i
	age = 0.0
	advance(0.0)

func advance(delta: float) -> void:
	if moving<0:
		return
	age = minf(age+delta,BEAT)
	var id := moving
	var node := tokens[id]
	var rest := poses[id]
	var t := age/BEAT
	if t>=1.0:
		node.transform = rest
		moving = -1
		return
	var ease := (1.0-t)*(1.0-t)
	var ring := sin(t*TAU*1.6)*ease
	if id in [2,6,10]:
		node.scale.y = maxf(0.012,1.0-ease+0.13*ring)
	elif id in [3,4,8]:
		var pivot := Y*float({3:0.56,4:0.66,8:0.51}[id])
		var twist := Basis(Z,0.28*ring)
		node.transform = rest*Transform3D(twist,pivot-twist*pivot)
	else:
		node.transform = rest.translated(Y*(0.093*ease+0.019*absf(ring))+Z*0.041*ease)
