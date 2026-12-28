extends RefCounted

const Ring := preload("ring.gd")
const Workshop := preload("workshop.gd")
const Clay := preload("clay.gd")
const CELADON := Color("#39877e")
const WATER := Color("#80ecd1")
const RICE := Color("#ffdfa4")
const CEDAR := Color("#794832")
const HUSK := Color("#cc8048")
const TABLE := Vector2(56,-61.25)
const STATIONS := [6.7,20.8,35.8,49.3,62.9,75.8,90.7]
const TURNS := [0,2,5,6]
const ENDS := [Vector2(4.3,-78.75),Vector2(90.4,-90.7)]
var vapour := Clay.new()
var tray := Vector3.ZERO

static func station(m: float) -> Vector2:
	var path: PackedVector2Array = Ring.paths()[3].points
	for j in range(1,path.size()):
		var span := path[j-1].distance_to(path[j])
		if m<=span:
			var d := (path[j]-path[j-1])/span
			return path[j-1]+d*m+Vector2(-d.y,d.x)*3.45
		m-=span
	return path[-1]

func build(art: Workshop) -> void:
	for i in STATIONS.size():
		_lamp(art,station(STATIONS[i]),i)
	for i in ENDS.size():
		_waybowl(art,ENDS[i],1 if i==0 else -1)
	_meal(art)

func _waybowl(art: Workshop,q: Vector2,side: int) -> void:
	# 越过最后一盏高灯后，矮足碗仍在前景；左右两段以一粒向内倾的青釉米收口。
	var p := Ring.at(q)
	art.solid(q,Vector2(0.68,0.68),1.92)
	art.body.turn(p,PackedVector2Array([Vector2(0.56,-0.53),Vector2(0.52,0.15),
		Vector2(0.37,0.28),Vector2(0.31,0.79),Vector2(0.44,0.93),Vector2(0.31,1.04)]),
		Workshop.ASH,9,{2:HUSK,4:Workshop.BRICK,5:Workshop.GOLD},Vector3.ZERO,0.035)
	art.glaze.turn(p,PackedVector2Array([Vector2(0.29,0.97),Vector2(0.44,1.06),
		Vector2(0.61,1.25),Vector2(0.6,1.31),Vector2(0.53,1.31),Vector2(0.39,1.15)]),
		CELADON,10,{2:Workshop.ROOF,3:Workshop.GOLD,5:CEDAR})
	art.fire.turn(p+Vector3.UP*1.16,PackedVector2Array([Vector2(0.39,0),Vector2(0.46,0.18),
		Vector2(0.37,0.37),Vector2(0.17,0.57),Vector2(0,0.68)]),WATER,9,
		{1:CELADON,3:Color("#b6f3db"),4:RICE},Vector3(side*0.20,0,-0.035))
	for j in 3:
		var a := Vector3(cos(j*TAU/3),0,sin(j*TAU/3))
		art.trim.rod(p+a*0.38+Vector3.UP*0.25,p+a*0.31+Vector3.UP*0.8,0.031,
			Workshop.GOLD,0.019,5)

func _lamp(art: Workshop,q: Vector2,i: int) -> void:
	var foot := Ring.at(q)
	var turn := i in TURNS
	var h := 2.46 if turn else 1.75
	var p := foot+Vector3.UP*h
	var gold := Workshop.GOLD
	var ash := Workshop.ASH
	art.solid(q,Vector2(0.99,0.75),h+(1.36 if turn else 0.96))
	art.body.turn(foot,PackedVector2Array([Vector2(0.52,-0.86),Vector2(0.48,0.17),
		Vector2(0.34,0.34),Vector2(0.33,0.51),Vector2(0.17,0.62),Vector2(0.13,h-0.19),
		Vector2(0.33,h)]),CEDAR,8,{1:ash,2:ash.lightened(0.14),3:CELADON,4:gold,6:gold})
	# 双耳汤盏而非原火线的对垂琥珀灯，前后均能辨形。转角的高盏多一节笼冠。
	art.glaze.turn(p,PackedVector2Array([Vector2(0.26,-0.09),Vector2(0.32,0.06),
		Vector2(0.59,0.24),Vector2(0.67,0.43),Vector2(0.65,0.48),Vector2(0.56,0.47),
		Vector2(0.47,0.31)]),CELADON,12,{1:gold,3:Workshop.ROOF,4:gold,6:CEDAR})
	art.fire.turn(p,PackedVector2Array([Vector2(0.51,0.33),Vector2(0.55,0.5),
		Vector2(0.43,0.71),Vector2(0.26,0.84),Vector2(0,0.9)]),WATER,10,{3:Color("#b6f3db"),4:RICE})
	for s in [-1,1]:
		# 耳根分别回扣在盏腹和口沿；低档没有细笼条，也不能悬在灯芯外面。
		var a := p+Vector3(s*0.50,0.19,0)
		for j in 6:
			var angle := (j+1)*PI/6
			var b := p+Vector3(s*(0.50+0.115*(j+1)/6+0.35*sin(angle)),0.32-0.13*cos(angle),0)
			art.glaze.rod(a,b,0.065,gold,0.065,5)
			a=b
	if turn:
		art.glaze.turn(p,PackedVector2Array([Vector2(0.23,0.81),Vector2(0.39,0.88),
			Vector2(0.19,0.95),Vector2(0.09,1.15),Vector2(0,1.29)]),CELADON,8,{1:gold,4:gold})
		for j in 6:
			var n := Vector3(cos(j*PI/3),0,sin(j*PI/3))
			art.trim.rod(p+n*0.55+Vector3.UP*0.49,p+n*0.27+Vector3.UP*0.85,0.024,gold,0.017,5)

func _meal(art: Workshop) -> void:
	tray=Ring.at(TABLE,0.96)
	var feet := PackedVector3Array()
	for x in [-1.12,1.12]:
		for z in [-0.42,0.42]:
			var foot := Ring.at(TABLE+Vector2(x,z))
			feet.append(foot)
			tray.y=maxf(tray.y,foot.y+0.92)
	art.solid(TABLE,Vector2(1.49,0.68),tray.y-Ring.height(TABLE)+0.78)
	for foot in feet:
		var joint := Vector3(foot.x,tray.y-0.08,foot.z)
		art.body.rod(foot-Vector3.UP*0.27,joint,0.102,CEDAR,0.085,8)
		art.glaze.rod(foot-Vector3.UP*0.14,foot+Vector3.UP*0.18,0.165,Workshop.ASH,0.127,8)
		art.body.rod(joint-Vector3.UP*0.41,joint-Vector3.RIGHT*signf(joint.x-tray.x)*0.46,0.053,HUSK)
	for j in 4:
		art.body.slab(tray+Vector3(0,0,(j-1.5)*0.31),2.9,0.308,0.14,CEDAR.lightened(0.037*(j%3)))
	for s in [-1,1]:
		var v := tray+Vector3(0.72*s,0,-0.045)
		art.pot(v,2,s<0)
		art.body.turn(v,PackedVector2Array([Vector2(0.24,0.21),Vector2(0.25,0.27),
			Vector2(0.17,0.36),Vector2(0,0.39)]),RICE,11,{1:HUSK,3:Color("#fee8b8")})
		for i in 2:
			var a := v+Vector3(s*(0.41+i*0.062),0.017,-0.33)
			art.trim.rod(a,a+Vector3(-0.036*s,0,0.61),0.019,HUSK,0.012,6)
		_garnish(art,v,s)
	art.pot(tray+Vector3(0,0,0.25),1,false)

func _garnish(art: Workshop,p: Vector3,s: int) -> void:
	for j in 6:
		var a := j*TAU/6+s
		var v := p+Vector3(0.128*cos(a),0.347,0.12*sin(a))
		var color := Color("#c5401c") if (j+s+1)%3==0 else Color("#699847")
		art.trim.rod(v,v+Vector3(0.055*sin(a),0.049,0.024),0.034,color,0.016,5)
	for j in 2:
		var start := p-tray+Vector3(j*0.13-0.065,0.365,0)
		var side := Vector3.RIGHT.rotated(Vector3.UP,s*0.36+j*1.41)
		var prev := start
		for k in range(1,10):
			var u := k/9.0
			var v := start+Vector3(u*0.16+0.065*sin(u*8+s+j),u*0.92,0.05*u*cos(u*7+j))
			var edge := side*(0.031+u*0.098)
			var tone := Color("#ffe7bb",0.23*(1-u))
			for signum in [-1,1]:
				vapour.quad(prev,prev+edge*signum,v+edge*signum,v,tone)
				vapour.colors[-3]=Color(tone,0)
				vapour.colors[-2]=Color(tone,0)
			prev=v
