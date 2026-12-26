extends "lacquer.gd"

var garden := Batch.new()
var pond_water := Batch.new()
var veins := Batch.new()
const MOSS := Color("6b9959")
const PINK := Color("d74d79")
const PETAL := Color("ffe4d4")

func radial(t: float) -> Vector3:
	return X*cos(t)+Z*sin(t)

func leaf(p: Vector3, radius: float, phase: float, flower: bool) -> void:
	var center := p+U*rng.randf_range(0.045,0.33)
	garden.rod(p-U*0.45,center,0.031,0.021,INK,MOSS,5)
	var green := JADE.lerp(MOSS,rng.randf())
	var last := center
	var inner := center
	for j in 15:
		var t := phase+0.19+j*(TAU-0.38)/14
		var v := radial(t)*radius
		var ripple := radius*(0.16+sin(t*4+phase)*0.038+sin(t)*0.11)
		var rim := center+v*(1.0+0.043*sin(t*3))+U*ripple
		var fold := center+v*0.62+U*ripple*0.34
		if j:
			garden.face(inner,fold,center,center,green,green.lightened(0.44))
			garden.face(inner,fold,rim,last,green.darkened(0.24),green.lightened(0.11))
			veins.rod(center+U*0.006,fold+U*0.006,0.012,0.005,ROPE,green.lightened(0.34),3)
			veins.rod(fold+U*0.006,rim,0.006,0.002,green.lightened(0.4),green,3)
		last = rim
		inner = fold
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

func tarn(center: Vector3, size: Vector3) -> void:
	# 泉塘在海面之上，封闭湿岸从海床升起。潮水不会推动浮叶。
	garden.bowl(center,[Vector2(1.39,-13),Vector2(1.25,-0.81),Vector2(1.12,0.21),Vector2(0.98,0.31),Vector2(0.9,-0.07),Vector2(0,-0.65)],
		[INK,WET,Color("bcac78"),MOSS,INK,JADE],36,size)
	pond_water.bowl(center,[Vector2(0.932,0),Vector2(0,0)],[Color("377b71"),Color("58bec0")],36,size)
	for j in 80:
		var t := j*2.39996
		var pos := center+size*radial(t)*sqrt((j+0.5)/80.0)*0.86
		if absf(pos.x-center.x)<2.5 and absf(pos.z-center.z)<2.5:
			continue
		leaf(pos,rng.randf_range(0.51,1.17),t,j%5==2)

func mangrove(p: Vector3, h: float, dry := false) -> void:
	var fork := p+U*h*0.6+X*0.65
	garden.rod(p if dry else p-U*8,fork,0.74,0.36,WET,WOOD,8)
	for j in 6:
		var ray := radial(j*TAU/6+h)
		if not dry:
			var elbow := p+U*1.45+ray*1.63
			garden.rod(p+U*2.77,elbow,0.35,0.25,WOOD,WET)
			garden.rod(elbow,p+ray*3-U,0.25,0.13,WET,INK)
			veins.rod(elbow,p+ray*2.45+U.cross(ray)-U,0.14,0.043,WOOD,WET,4)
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
	var rafts := [Vector3(-498,0.68,10042),Vector3(-479,0.68,10068),Vector3(-481,0.68,10055),
		Vector3(-468,0.68,10051),Vector3(-453,0.68,10047),Vector3(-438,0.68,10012),
		Vector3(-459,0.68,10009),Vector3(-535,0.68,10022),Vector3(-549,0.68,10020),
		Vector3(-529,0.68,10056),Vector3(-493,0.68,10016),Vector3(-492,0.68,10002)]
	for i in rafts.size():
		var p: Vector3 = rafts[i]
		house(p,5.25+0.37*(i%3),4.2+0.46*(i%2),3.6+i%3*0.62,[Color("407782"),Color("b96743"),Color("428c7b")][i%3],true)
		pile(p-X*6.3-Z*3.1+U,0.02,0.19)
		timber.rod(p-X*6.3-Z*3.1+U*0.71,p-X*4-Z*2.8+U*0.71,0.04,0.04,REED,WOOD)
		timber.rod(p-X*4-Z*2.8+U*0.71,p-X*4-Z*2.8-U*0.42,0.04,0.04,WOOD,WET)
	tide_pole(Vector3(-427.5,0,9955))
	tide_pole(Vector3(-299,0,10101))
	tide_pole(Vector3(-485,0,10043))
	for x in [-422,-380]:
		var p := Vector3(x,0,9948)
		floating.bowl(p,[Vector2(0.38,-0.32),Vector2(0.93,0.44),Vector2(0.86,0.55),Vector2(0.74,0.39),Vector2(0.38,0.04),Vector2(0,0.04)],
			[WET,WOOD,ROPE,VERMILION,WOOD,WET],16,Vector3(4.2,1,1))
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
