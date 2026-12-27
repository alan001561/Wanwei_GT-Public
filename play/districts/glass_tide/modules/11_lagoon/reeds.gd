extends "lacquer.gd"

var garden := Batch.new()
var pond_water := Batch.new()
var veins := Batch.new()
const MOSS := Color("6b9959")
const PINK := Color("d74d79")
const PETAL := Color("ffe4d4")

func radial(t: float) -> Vector3:
	return X*cos(t)+Z*sin(t)

func leaf(p: Vector3, radius: float, phase: float, flower: bool, lift: float, green: Color) -> void:
	var center := p+U*lift
	garden.rod(p-U*0.45,center,0.031,0.021,INK,MOSS,5)
	var resting := lift < 0.06
	var waterline := p+U*0.009
	var last := center
	var inner := center
	for j in 15:
		var t := phase+0.19+j*(TAU-0.38)/14
		var v := radial(t)*radius
		var ripple := radius*(0.16+sin(t*4+phase)*0.038+sin(t)*0.11)
		if resting:
			ripple = radius*(0.031+sin(t*4+phase)*0.012+sin(t-phase)*0.023)
		var rim := center+v*(1.0+0.043*sin(t*3))+U*ripple
		var fold := center+v*0.62+U*ripple*0.34
		if j:
			garden.face(inner,fold,center,center,green,green.lightened(0.44))
			garden.face(inner,fold,rim,last,green.darkened(0.24),green.lightened(0.11))
			var edge := v.normalized().cross(U)*0.009
			veins.face(center+U*0.006-edge,center+U*0.006+edge,fold+U*0.006+edge*0.5,fold+U*0.006-edge*0.5,ROPE,green.lightened(0.26))
			veins.face(fold+U*0.006-edge*0.5,fold+U*0.006+edge*0.5,rim,rim,green.lightened(0.26),green)
			var a := Vector3(last.x,waterline.y,last.z)
			var b := Vector3(rim.x,waterline.y,rim.z)
			var strength := 0.55 if resting else 0.26
			lace.face(a,b,waterline+(b-waterline)*1.13,waterline+(a-waterline)*1.13,Color(INK,strength),Color(INK,0))
		last = rim
		inner = fold
	if resting:
		lace.arc(waterline+U*0.006,Vector2.ONE*radius*1.055,phase+3.7,1.64,0.047,Color("c3f7d6b0"),5)
	elif flower:
		lace.arc(waterline,Vector2.ONE*radius*1.12,phase+0.3,1.45,0.032,Color("b8e8df99"),5)
	if not flower:
		return
	var base := center+U*0.49+radial(phase)*0.23
	garden.rod(center,base,0.025,0.018,MOSS,JADE)
	for ring in 3:
		var n := 10-ring*2
		for j in n:
			var dir := radial(phase+TAU*j/n+ring*0.42)
			var side := U.cross(dir)*(0.144-ring*0.023)
			var belly := base+dir*(0.27-ring*0.061)+U*(0.09+ring*0.05)
			var tip := base+dir*(0.49-ring*0.137)+U*(0.17+ring*0.16)
			var keel := belly+U*0.052
			for edge in [belly-side,belly+side]:
				garden.face(edge,keel,base,base,PETAL,GOLD)
				garden.face(edge,keel,tip,tip,PETAL,PINK)
	garden.bowl(base,[Vector2(0.05,0),Vector2(0.116,0.25),Vector2(0,0.275)],[WOOD,GOLD,IVORY],8)
	for i in 6:
		var seed := base+U*0.267+radial(TAU*i/6)*0.066
		veins.rod(seed,seed+U*0.022,0.016,0.01,WOOD,GOLD,5)

func _deck_clearance(p: Vector3, walks: Array) -> float:
	var nearest := INF
	for walk in walks:
		var relative: Vector2 = Vector2(p.x,p.z)-walk.origin
		var along := relative.dot(walk.direction)
		var margin := Vector2(along-clampf(along,0.0,walk.length),maxf(0.0,absf(relative.cross(walk.direction))-walk.half))
		nearest = minf(nearest,margin.length())
	return nearest

func tarn(center: Vector3, size: Vector3, walks: Array, bank_scale := 1.0) -> void:
	# 泉塘在海面之上，封闭湿岸从海床升起。潮水不会推动浮叶。
	garden.bowl(center,[Vector2(1.39,-13),Vector2(1.25,-0.81),Vector2(1.12,0.21),Vector2(0.98,0.31),Vector2(0.9,-0.07),Vector2(0,-0.65)],
		[INK,WET,Color("bcac78"),MOSS,INK,JADE],36,size,bank_scale)
	pond_water.bowl(center,[Vector2(0.932,0),Vector2(0,0)],[Color("377b71"),Color("58bec0")],36,size)
	for j in 80:
		var t := j*2.39996
		var pos := center+size*radial(t)*sqrt((j+0.5)/80.0)*0.86
		if absf(pos.x-center.x)<2.5 and absf(pos.z-center.z)<2.5:
			continue
		# 抽样顺序固定，剔除近桥叶片也不改变其余两塘、根林的随机序列。
		var radius := rng.randf_range(0.51,1.17)
		var lift := rng.randf_range(0.10,0.245) if j%4==0 else rng.randf_range(0.022,0.044)
		var green := Color("24786d").lerp(Color("7ba34d"),rng.randf())
		var shore := (0.902-sqrt((j+0.5)/80.0)*0.86)*minf(size.x,size.z)
		var room := minf(shore,_deck_clearance(pos,walks)-0.16)
		radius = minf(radius,room/1.19)
		if radius >= 0.39:
			leaf(pos,radius,t,j%5==2 and room>0.91,lift,green)

# 潮根由干心弯到入水膝，再沿水下冲淤方向收脚。直接沿用下段的截面，
# 避免两段斜杆在急弯处转轴不同，留下可从船侧看穿的缝。
func _knee(batch: Batch, stem: Vector3, elbow: Vector3, knee: Vector3, foot: Vector3, fine_root: bool) -> void:
	var sides := 4 if fine_root else 6
	var radius := 0.14 if fine_root else 0.25
	var start := batch.vertices.size()
	batch.rod(knee,foot,radius,0.048 if fine_root else 0.118,Color("315355"),INK,sides)
	var axis := (knee-stem).normalized()
	var u := axis.cross(U).normalized()
	var v := u.cross(axis)
	var ring := PackedVector3Array()
	for j in sides:
		# 顺着实际下环的径向取中环，保证过渡不扭结。
		var r := batch.vertices[start+4*j]-knee
		ring.push_back((u*r.dot(u)+v*r.dot(v)).normalized()*radius)
	for j in sides:
		var k := (j+1)%sides
		var a := elbow+ring[j]*1.04
		var b := elbow+ring[k]*1.04
		var sun := WOOD.lerp(REED,0.15+0.065*(j%3))
		batch.face(stem+ring[j]*1.37,stem+ring[k]*1.37,b,a,WOOD.darkened(0.21),sun)
		batch.face(a,b,batch.vertices[start+4*k],batch.vertices[start+4*j],sun,Color("315355"))

func mangrove(p: Vector3, h: float, dry := false) -> void:
	var fork := p+U*h*0.6+X*0.65
	var trunk := p if dry else sunk(p,0.47)
	garden.rod(trunk,fork,0.74,0.36,WET,WOOD,8)
	var origin := trunk.lerp(fork,(2.77-trunk.y)/(fork.y-trunk.y))
	for j in 6:
		var ray := radial(j*TAU/6+h)
		if not dry:
			var elbow := p+U*(1.52+0.21*sin(h+j))+ray*1.63
			var crosswise := U.cross(ray)
			var knee := p+ray*2.82-U*0.51
			var toe := p+ray*3.43+crosswise*(0.28*sin(h*3+j))
			var offshoot := p+ray*2.37+crosswise*0.92-U*0.48
			_knee(garden,origin,elbow,knee,sunk(toe,0.27),false)
			_knee(veins,elbow,elbow+crosswise*0.65+ray*0.57-U*0.73,offshoot,sunk(toe+crosswise*1.12,0.21),true)
		var crown := p+ray*(h*0.33)+U*h*(0.91+0.15*(j%2))
		garden.rod(fork,crown,0.34,0.09,WOOD,WET)
		garden.bowl(crown,[Vector2(0.2,-1.6),Vector2(2.6,-0.67),Vector2(3.4,0.23),Vector2(2.15,1.37),Vector2(0,1.96)],
			[INK,Color("194e48"),Color("30786a"),Color("65a272"),MOSS.lightened(0.22)],9,Vector3(h/8,0.9,h/9))

func settlement() -> void:
	house(Vector3(-482,1.7,10028),6.1,5.1,5.0,Color("338c87"))
	house(Vector3(-469,1.7,9995),2.8,4.4,3.7,Color("cd7348"))
	house(Vector3(-516,1.7,10072),4.8,5.1,4.1,Color("44878b"))
	house(Vector3(-552,1.7,10044),4.4,4.0,3.8,Color("bb6942"))
	house(Vector3(-422,1.7,9952),5.2,2.0,4.0,Color("427282"))
	var rafts := [FRONT_RAFT,Vector3(-479,0.68,10068),Vector3(-481,0.68,10055),
		Vector3(-468,0.68,10051),Vector3(-453,0.68,10047),Vector3(-438,0.68,10012),
		Vector3(-459,0.68,10009),Vector3(-535,0.68,10022),Vector3(-549,0.68,10020),
		Vector3(-529,0.68,10056),Vector3(-493,0.68,10016),Vector3(-492,0.68,10002)]
	for i in rafts.size():
		var p: Vector3 = rafts[i]
		var w := 5.25+0.37*(i%3)
		house(p,w,4.2+0.46*(i%2),3.6+i%3*0.62,[Color("407782"),Color("b96743"),Color("428c7b")][i%3],true)
		# 桩不随潮；套索在桩身上滑动，缆绳与带缆柱始终同筏。
		var moor := p-X*6.3-Z*3.1
		var knot := p-X*(w-0.27)-Z*3.35
		pile(moor+U,0.02,0.19)
		floating.rod(moor+U*0.2,moor+U*0.3,0.24,0.235,WOOD,ROPE,10)
		floating.rod(knot,knot+U*0.41,0.125,0.107,WET,REED,8)
		floating.rod(knot+U*0.36,knot+U*0.45,0.145,0.0,WOOD,ROPE,8)
		var dip := (moor+knot)*0.5+U*0.15
		floating.rod(moor+U*0.25,dip,0.04,0.041,REED,WOOD)
		floating.rod(dip,knot+U*0.31,0.041,0.04,WOOD,ROPE)
	tide_pole(Vector3(-427.5,0,9955))
	tide_pole(Vector3(-299,0,10101))
	tide_pole(Vector3(-485,0,10043))
	for x in [-422,-380]:
		var p := Vector3(x,0,9948)
		_berth(p)
		var bottom := p-U*0.32
		var ring := floating.vertices.size()
		floating.bowl(p,[Vector2(0.38,-0.32),Vector2(0.93,0.44),Vector2(0.86,0.55),Vector2(0.74,0.39),Vector2(0.38,0.04),Vector2(0,0.04)],
			[WET,WOOD,ROPE,VERMILION,WOOD,WET],16,Vector3(4.2,1,1))
		for j in 16:
			var i := ring+j*4
			floating.face(floating.vertices[i+1],floating.vertices[i],bottom,bottom,WET,Color("553831"))
		# 船底龙骨向两端斜收，最低点仍在原 0.8 m 吃水包络内。
		floating.rod(bottom-X*1.44,bottom+X*1.44,0.079,0.079,INK,WOOD)
		for s: float in [-1.0,1.0]:
			floating.rod(bottom+X*1.39*s,p+X*3.65*s+U*0.404,0.085,0.042,WET,WOOD)
		for s in [-1,1]:
			var prow: Vector3 = p+X*3.42*s
			floating.rod(prow+U*0.36,prow+X*s*0.86+U,0.24,0.047,WOOD,REED)
			floating.rod(p+X*s-Z*0.75+U*0.43,p+X*s+Z*0.75+U*0.43,0.14,0.14,WOOD,REED,5)
		floating.rod(p+X*2,p+X*2+U*2.2,0.064,0.042,WET,REED)
		floating.rod(p+X*2+U*2.15,p+X*2.56+U*2.15,0.055,0.048,WOOD,REED)
		lantern(p+X*2.56+U*2.15,false,true)
	var rack := Vector3(-560,1.7,10040)
	for s in [-1,1]:
		timber.rod(rack+X*3*s,rack+X*3*s+U*3.55,0.124,0.094,WET,REED)
	timber.rod(rack-X*3.2+U*3.33,rack+X*3.2+U*3.33,0.1,0.1,WOOD,REED)
	for i in range(-9,10):
		for s in [-1,1]:
			var upper := rack+X*0.3*i+U*3.33
			var lower: Vector3 = rack+X*(0.3*i+0.68*s)+U*(0.44+i*i*0.009)+Z*0.21
			timber.rod(upper,lower,0.018,0.016,ROPE,WET,3)
	feast()

# 两舷共用一副可修的泊具。滑环与船同父；导桩、牛腿、板边不跟船起落。
func _berth(p: Vector3) -> void:
	for s: float in [-1.0,1.0]:
		var post := p+X*(2.67*s)+Z*1.82
		pile(post+U*1.7,0.27,0.146)
		timber.rod(post+U*1.51,post+U*1.51+Z*0.68,0.148,0.122,WOOD,REED,8)
		timber.rod(post+U*1.04,post+U*1.48+Z*0.56,0.097,0.085,WET,WOOD)
		# 内径大于导桩的最大潮间直径；上下收唇，中间缠麻。
		floating.bowl(post,[Vector2(0.164,0.46),Vector2(0.223,0.465),Vector2(0.211,0.523),
				Vector2(0.211,0.587),Vector2(0.229,0.62),Vector2(0.164,0.635),Vector2(0.164,0.46)],
				[INK,JADE,WOOD,REED,GOLD,INK,INK],10)
		var cleat := p+X*(2.55*s)+Z*0.65+U*0.485
		floating.rod(cleat-U*0.073,cleat+U*0.18,0.09,0.075,WET,WOOD,8)
		floating.rod(cleat-X*0.186+U*0.16,cleat+X*0.186+U*0.16,0.058,0.058,WOOD,REED)
		var hitch := post+U*0.56-Z*0.187
		var bow := cleat+U*0.087
		var mid := (bow+hitch)*0.5-U*0.107
		floating.rod(bow,mid,0.035,0.038,ROPE,WOOD,5)
		floating.rod(mid,hitch,0.038,0.035,WOOD,ROPE,5)
		for j in 3:
			var a := cleat+U*(0.054+0.034*j)
			afloat_fine.rod(a,a+U*0.028,0.105,0.105,WOOD,ROPE,8)
		_fender(p+X*1.37*s)
		lace.arc(post+U*0.025,Vector2(0.164,0.164),s,5.36,0.11,Color("b1e8cbb4"),9)
	# 船腹处是真实轮廓的半圈碎浪，不把灯光铺成一张亮片。
	for start: float in [0.12,3.24]:
		lace.arc(p+U*0.02,Vector2(2.63,0.63),start,2.87,0.27,Color("134047be"),14)
		lace.arc(p+U*0.029,Vector2(2.81,0.705),start+0.29,2.41,0.092,Color("a6eddfac"),12)

func _fender(p: Vector3) -> void:
	# 船边吊着编绳草把，岸侧是包木挡口。草把随潮沿挡口滚动。
	var f := p+Z*1.207+U*0.31
	var pad := p+Z*1.625
	timber.rod(pad-U*0.36,pad+U*1.56,0.103,0.105,WET,WOOD,8)
	timber.rod(pad+U*1.48,pad+Z*0.54+U*1.48,0.109,0.113,WOOD,REED,8)
	timber.rod(pad+U*0.88,pad+Z*0.51+U*1.43,0.066,0.07,WET,WOOD)
	var strap := p+Z*0.804+U*0.473
	floating.rod(strap-U*0.05,strap+U*0.101,0.061,0.059,INK,ROPE)
	floating.rod(strap+U*0.073,f+U*0.34,0.031,0.027,ROPE,WOOD)
	floating.bowl(f,[Vector2(0.075,-0.31),Vector2(0.249,-0.22),Vector2(0.302,-0.07),
			Vector2(0.299,0.12),Vector2(0.237,0.239),Vector2(0.091,0.335),Vector2(0,0.368)],
			[INK,WET,WOOD,REED,WOOD,JADE,ROPE],10)
	floating.rod(f-U*0.303,f-U*0.33,0.092,0.0,WOOD,INK,10)
	for j in 10:
		var a := radial(TAU*j/10)
		var b := radial(TAU*(j+1)/10)
		var knot := f+a*0.306+U*0.018
		afloat_fine.rod(f+b*0.252-U*0.206,knot,0.019,0.023,WOOD,ROPE,4)
		afloat_fine.rod(knot,f+b*0.245+U*0.226,0.023,0.019,ROPE,REED,4)
	for h: float in [-0.162,0.147]:
		floating.rod(f+U*h,f+U*(h+0.04),0.298,0.293,INK,JADE,10)

func feast() -> void:
	var table := Vector3(-482,1.7,10098.4)
	timber.bowl(table,[Vector2(0.85,0),Vector2(0.38,0.56),Vector2(1.35,0.78),Vector2(1.38,0.92),Vector2(0,0.94)],
		[WET,WOOD,WET,WOOD,REED],16)
	for dir in [X,-X,-Z]:
		var seat: Vector3 = table+dir*2.4
		timber.bowl(seat,[Vector2(0.45,0),Vector2(0.36,0.34),Vector2(0.51,0.4),Vector2(0,0.43)],[WET,WOOD,REED,VERMILION])
		timber.bowl(table+dir*0.9+U*0.94,[Vector2(0.12,0),Vector2(0.24,0.17),Vector2(0.21,0.19),Vector2(0,0.07)],[INK,JADE,IVORY,ROPE])
	for p in [Vector3(-515,1.7,10072),Vector3(-481,1.7,10108),Vector3(-481,1.7,10029)]:
		timber.bowl(p,[Vector2(1.0,0),Vector2(0.92,0.33),Vector2(0.62,0.4)],[WET,INK,REED])
		glow.bowl(p,[Vector2(0.49,0.38),Vector2(0.71,0.56),Vector2(0.35,0.92)],[VERMILION,GOLD,IVORY])
		timber.bowl(p,[Vector2(0.28,0.72),Vector2(0.92,1.08),Vector2(0.99,1.24),Vector2(0.88,1.3),Vector2(0,1.22)],[WET,INK,WOOD,REED,GOLD])
		timber.rod(p+U*1.23,p+U*1.72+X*1.1,0.03,0.067,WOOD,REED)
	var stall := Vector3(-469,1.7,9995)
	for i in range(-1,2):
		var p := stall+Z*i*1.22
		timber.bowl(p,[Vector2(0.47,0),Vector2(0.57,0.82),Vector2(0.56,1.0),Vector2(0,0.88)],[WOOD,REED,ROPE,WOOD])
		for j in 15:
			var nut := p+U*0.98+radial(j*2.4)*sqrt(j/15.0)*0.45
			timber.bowl(nut,[Vector2(0.05,-0.08),Vector2(0.118,0.02),Vector2(0,0.15)],[MOSS,REED,IVORY],6)
	var hive := Vector3(-283,1.7,10140)
	timber.rod(hive,hive+U*3,0.15,0.11,WET,WOOD)
	timber.bowl(hive,[Vector2(0.15,1.2),Vector2(0.49,1.65),Vector2(0.53,2.1),Vector2(0.12,2.37)],[WOOD,GOLD,REED,WOOD])
	for j in 5:
		var band := hive+U*(1.68+0.095*j)
		glow.rod(band,band+U*0.023,0.53,0.53,WOOD,GOLD,12)
