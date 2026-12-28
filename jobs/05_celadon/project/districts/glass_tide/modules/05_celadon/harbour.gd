extends "kiln.gd"

const Shore := preload("shore.gd")
const PIER := Rect2(-2.5,-119,5,37)
const HEAD := Rect2(-12,-123,24,4)
const LEE := Rect2(-2,-10,4,20)
const WEST := Vector3(-15616,0,-1122)
const HULL := Vector3(-6,0,-124.5)

func jetty(area: Rect2,along_z: bool,rails: bool) -> void:
	var crossbar := Vector3.RIGHT if along_z else Vector3.BACK
	var run := Vector3.BACK if along_z else Vector3.RIGHT
	var width := area.size.x if along_z else area.size.y
	var length := area.size.y if along_z else area.size.x
	var p := Vector3(area.position.x,Shore.DECK,area.position.y)+crossbar*width*0.5
	var count := ceili(length/0.42)
	for i in range(count):
		var rim := crossbar*(width*0.5+0.045*sin(i*5.3))
		var q := p+run*(length*i/count+0.008)
		var far := q+run*(length/count-0.016)
		var tone := TEAK.lerp(Color("cf9860"),0.28+0.25*sin(i*3.7))
		quad(q-rim,q+rim,far+rim,far-rim,tone,TIMBER)
		for side: int in [-1,1]:
			var a := q+rim*side
			var b := far+rim*side
			quad(a,b,b-Vector3.UP*0.17,a-Vector3.UP*0.17,BARK,TIMBER)
			var peg := a-crossbar*side*0.29+run*0.17+Vector3.UP*0.009
			tri(peg,peg+run*0.067,peg+crossbar*0.068,INK)
	for side: int in [-1,1]:
		var beam := p + crossbar*(width*0.5-0.26)*side - Vector3.UP*0.22
		stave(beam,beam+run*length,0.19,0.19,BARK)
		var spans := ceili((length-0.8)/4.2)
		var prev := Vector3.ZERO
		for i in range(spans+1):
			var post := beam+run*(0.4+i*(length-0.8)/spans)+Vector3.UP*0.22
			if area==HEAD and side>0 and absf(post.x)<PIER.size.x*0.5:
				continue
			if area==HEAD and side<0 and absf(post.x-HULL.x)<2.6:
				continue
			var top := post+Vector3.UP*(1.14 if rails else 0.68)
			stave(post-Vector3.UP*7,top,0.21,0.15,BARK)
			turn(top,[Vector2(0.18,-0.28),Vector2(0.185,-0.19),Vector2(0.165,-0.14),
				Vector2(0.18,0.02),Vector2(0.01,0.075)],[IVORY,TEAK,JADE,PINE],GLAZE,9)
			if rails and i>0:
				rope(prev,top-Vector3.UP*0.24,0.18,0.045,Color("eac690"))
				stave(prev-Vector3.UP*0.56,post-Vector3.UP*2.0,0.085,0.093,TEAK)
			prev = top-Vector3.UP*0.24

func lantern(p: Vector3,s: float,c: Color) -> void:
	turn(p,[Vector2(0.52,-0.14)*s,Vector2(0.44,0)*s,Vector2(0.38,0.13)*s,
		Vector2(0.44,0.55)*s,Vector2(0.38,0.93)*s,Vector2(0.53,1.04)*s,
		Vector2(0.25,1.27)*s,Vector2(0.04,1.42)*s],[INK,JADE,c,c,IVORY,PINE,JADE],GLAZE,10)
	turn(p,[Vector2(0.4,0.15)*s,Vector2(0.46,0.55)*s,Vector2(0.4,0.915)*s],[c,c.lightened(0.3)],LIGHT,10)
	for j in range(4):
		var leg := p+Vector3(cos(PI*j/2),0,sin(PI*j/2))*0.457*s
		stave(leg,leg+Vector3.UP*1.04*s,0.027*s,0.038*s,INK,GLAZE,5)

# 两片内卷的瓷浪，开口朝天，中间悬一枚琥珀灯。
func moon_gate(p: Vector3) -> void:
	for side: int in [-1,1]:
		var foot := p+Vector3(2.18*side,0,0)
		stave(foot-Vector3.UP*3.5,foot+Vector3.UP*2.8,0.32,0.23,PINE,GLAZE,10)
		turn(foot,[Vector2(0.43,0),Vector2(0.5,0.15),Vector2(0.39,0.46),Vector2(0.34,0.54)],[PINE,JADE,IVORY])
		var prev := foot+Vector3.UP*2.1
		for j in range(1,23):
			var t := j/22.0
			var a := lerpf(-0.78,1.32,t)
			var q := p+Vector3(side*3.12*cos(a),4.30+3.10*sin(a)+0.31*side*t,0)
			var r := (0.22+0.38*sin(t*PI))*smoothstep(0,0.19,1.04-t)
			stave(prev,q,r,r*1.02,JADE if j%5 else PINE,GLAZE,10)
			stave(prev-Vector3.BACK*r,q-Vector3.BACK*r,0.05,0.05,IVORY,GLAZE,6)
			prev = q
		rope(prev,p+Vector3.UP*6.68,0.17,0.04,AMBER)
		lantern(foot+Vector3(0,2,-0.44),0.68,MINT)
	lantern(p+Vector3.UP*4.55,1.48,AMBER)

func skiff() -> void:
	# 收尖龙骨、翘首舷板、缆桩与折帆，靠岸侧中段留登船口。
	for side: int in [-1,1]:
		var last: Array[Vector3] = []
		for i in range(17):
			var t := (i-8)/8.0
			var w := 1.52*(1.0-pow(absf(t),3.2))
			var keel := HULL+Vector3(t*5.35,-0.64+1.80*pow(t,4),0)
			var deck := HULL+Vector3(t*5.35,1.54,0)
			var gunwale := deck+Vector3(0,0,side*w)
			var rim := gunwale + Vector3.UP*(0.09+0.74*pow(t,4))
			var row: Array[Vector3] = [keel,keel.lerp(gunwale,0.48)+Vector3(0,0,0.26*w*side),
				gunwale-Vector3.UP*0.25,rim,gunwale,deck]
			if i>0:
				for k in range(5):
					var tone: Color = [INK,BARK,JADE,IVORY,TEAK.lightened(i%2*0.13)][k]
					quad(last[k],row[k],row[k+1],last[k+1],tone,GLAZE if k==2 else TIMBER)
				stave(last[3],rim,0.064,0.064,TEAK)
			last = row
	var mast := HULL+Vector3(1.6,1.5,-0.42)
	stave(mast,mast+Vector3.UP*6.3,0.115,0.067,BARK)
	for side: int in [-1,1]:
		var bow := HULL+Vector3(5.1*side,2.18,0)
		rope(mast+Vector3.UP*6.12,bow,0.18,0.029,IVORY)
		rope(bow,Vector3(-6+side*5.6,2.1,-122.7),0.53,0.052,TEAK)
		lantern(bow,0.53,AMBER)
	for i in range(5):
		var a := mast+Vector3(-3.8,2.45+0.32*i,0)
		var b := mast+Vector3(1.1,3.0+0.32*i,0)
		var lip := Vector3(0,0.37,-0.23 if i%2 else 0.23)
		quad(a,b,b+lip,a+lip,IVORY if i!=1 else Color("bd5632"))
		stave(a,b,0.033,0.033,BARK)
	surf(HULL+Vector3.UP*0.10,5.5,1.7,0,TAU,0.23)

func tower(p: Vector3,scale_m: float,cool: bool) -> void:
	var s := scale_m
	mass(p,Vector3(1.9,1.26,1.63)*s,Color("4e7374"),p.x*0.73)
	turn(p,[Vector2(0.93,0.68)*s,Vector2(1.14,1.1)*s,Vector2(0.67,1.33)*s,
		Vector2(0.39,2.48)*s,Vector2(0.51,2.68)*s,Vector2(0.71,2.81)*s,
		Vector2(0.61,2.96)*s],[INK,JADE,PINE,IVORY,JADE,PINE])
	lantern(p+Vector3.UP*2.98*s,s,MINT if cool else AMBER)
	if cool:
		lantern(p+Vector3.UP*4.35*s,s*0.79,MINT)
	for j in range(5):
		var gauge := p+Vector3(0,1.37+j*0.205,-(0.67-j*0.049))*s
		stave(gauge-Vector3.RIGHT*0.16*s,gauge+Vector3.RIGHT*0.16*s,0.027*s,0.027*s,IVORY,CLAY,5)
	surf(p+Vector3.UP*0.13,2.1*s,1.9*s,-0.5,5.2,0.33*s)
