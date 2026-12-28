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

func lantern(p: Vector3,s: float,c: Color,beacon := false) -> void:
	var facets := 8 if beacon else 10
	turn(p,[Vector2(0.52,-0.14)*s,Vector2(0.44,0)*s,Vector2(0.40,0.13)*s],[INK,JADE],GLAZE,facets)
	turn(p,[Vector2(0.40,0.93)*s,Vector2(0.53,1.04)*s,Vector2(0.25,1.27)*s,
		Vector2(0.04,1.42)*s],[IVORY,PINE,JADE],GLAZE,facets)
	turn(p,[Vector2(0.4,0.13)*s,Vector2(0.46,0.55)*s,Vector2(0.4,0.93)*s],
		[c,c.lightened(0.18)],SIGNAL if beacon else LIGHT,facets)
	for j in range(4):
		var leg := p+Vector3(cos(PI*j/2),0,sin(PI*j/2))*0.457*s
		stave(leg,leg+Vector3.UP*1.04*s,0.027*s,0.038*s,INK,GLAZE,5,false)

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
			stave(prev,q,r,r*1.02,JADE if j%5 else PINE,GLAZE,10,false)
			stave(prev-Vector3.BACK*r,q-Vector3.BACK*r,0.05,0.05,IVORY,GLAZE,6,false)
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
				stave(last[3],rim,0.064,0.064,TEAK,TIMBER,7,false)
				stave(last[2],row[2],0.032,0.032,IVORY,GLAZE,5,false)
			last = row
	var mast := HULL+Vector3(1.6,1.5,-0.42)
	stave(mast,mast+Vector3.UP*6.3,0.115,0.067,BARK)
	for side: int in [-1,1]:
		var bow := HULL+Vector3(5.1*side,2.18,0)
		rope(mast+Vector3.UP*6.12,bow,0.18,0.029,IVORY)
		rope(bow,Vector3(-6+side*5.6,2.1,-122.7),0.53,0.052,TEAK)
		lantern(bow,0.53,AMBER)
	furled_sail(mast)
	surf(HULL+Vector3.UP*0.10,5.5,1.7,0,TAU,0.23)

func _cloth(p: Vector3,u: float,v: float) -> Vector3:
	var belly := 4*u*(1-u)
	var x := lerpf(-3.8+v*0.12,1.1-0.025*v,u)
	var y := 2.45+0.55*u+0.32*v-0.09*belly
	var z := -0.075-0.075*belly-(0.08+0.13*belly)*absf(sin(v*PI))
	return p+Vector3(x,y,z)

func furled_sail(mast: Vector3) -> void:
	# 每片帆共用边界，竹骨穿过折缝；左右包边和一条赭红染带。
	for i in range(12):
		var u := i/12.0
		var next := (i+1)/12.0
		for j in range(15):
			var v := j/3.0
			var upper := (j+1)/3.0
			var a := _cloth(mast,u,v)
			var b := _cloth(mast,next,v)
			var c := _cloth(mast,next,upper)
			var d := _cloth(mast,u,upper)
			var tint := Color("b35434") if j in [3,4,5] else Color("ffe8b9")
			if i==0 or i==11: tint = Color("277465")
			quad(a,b,c,d,tint.darkened(0.069*(j%3)),CLOTH)
			if j%3 == 0:
				stave(a,b,0.028,0.028,TEAK,TIMBER,5,false)
			if j==14:
				stave(c,d,0.048,0.048,BARK,TIMBER,6,false)
			if i in [0,3,9] and j%3==1:
				stave(a,d,0.012,0.012,IVORY,CLOTH,4,false)
	for u in [0.0,0.50,1.0]:
		rope(mast+Vector3.UP*6.13,_cloth(mast,u,5),0.14,0.024,IVORY)
	for k in range(6):
		var y := _cloth(mast,0.72,k).y
		turn(Vector3(mast.x,y,mast.z),[Vector2(0.115,-0.037),Vector2(0.144,0),
			Vector2(0.115,0.037)],[TEAK,IVORY],TIMBER,8)

func tower(p: Vector3,scale_m: float,cool: bool) -> void:
	var s := scale_m
	mass(p,Vector3(1.9,1.26,1.63)*s,Color("4e7374"),p.x*0.73)
	turn(p,[Vector2(0.93,0.68)*s,Vector2(1.14,1.1)*s,Vector2(0.67,1.33)*s,
		Vector2(0.39,2.48)*s,Vector2(0.51,2.68)*s,Vector2(0.71,2.81)*s,
		Vector2(0.61,2.96)*s],[INK,JADE,PINE,IVORY,JADE,PINE],GLAZE,12)
	lantern(p+Vector3.UP*2.98*s,s,MINT if cool else AMBER,true)
	if cool:
		lantern(p+Vector3.UP*4.35*s,s*0.79,MINT,true)
	# 水手在两向都看见釉肩的双白线 / 单赭线，白天不靠灯光识别。
	for k in (2 if cool else 1):
		var y := 1.59 + k*0.30
		var r := 0.67 - (y-1.33)*0.28/1.15
		turn(p,[Vector2(r+0.006,y)*s,Vector2(r+0.035,y+0.04)*s,
			Vector2(r-0.016,y+0.12)*s],[INK,IVORY if cool else Color("ed8243")],GLAZE,12)
	surf(p+Vector3.UP*0.13,2.1*s,1.9*s,-0.5,5.2,0.33*s)

func distant_tower(p: Vector3,s: float,cool: bool) -> void:
	mass(p,Vector3(1.9,1.26,1.63)*s,Color("4e7374"),p.x*0.73,CLAY,6)
	turn(p,[Vector2(1.12,0.72)*s,Vector2(0.66,1.36)*s,Vector2(0.39,2.48)*s,
		Vector2(0.69,2.79)*s,Vector2(0.34,3.20)*s],[JADE,PINE,IVORY,INK],GLAZE,7)
	for i in (2 if cool else 1):
		var h := s*(0.79 if i else 1.0)
		var base := p+Vector3.UP*(4.35 if i else 2.98)*s
		turn(base,[Vector2(0.42,0.12)*h,Vector2(0.49,0.53)*h,Vector2(0.41,0.96)*h],
			[MINT if cool else AMBER],SIGNAL,7)
		turn(base,[Vector2(0.54,0.95)*h,Vector2(0.06,1.42)*h],[PINE],GLAZE,7)

# 青瓷汀的分瓣灯耳：向天的两瓣柑皮与向外的浅口饭盏。与港口主视线正交。
func daymark(p: Vector3,s: float,cool: bool,across: Vector3) -> void:
	var vanes := [
		Vector3(0.36,2.39,0.18),Vector3(0.81,2.62,0.33),Vector3(1.22,3.08,0.38),
		Vector3(1.47,3.71,0.34),Vector3(1.50,4.36,0.23),Vector3(1.24,4.99,0.018)
	] if cool else [
		Vector3(0.34,2.39,0.19),Vector3(0.78,2.41,0.29),Vector3(1.13,2.57,0.32),
		Vector3(1.56,2.92,0.17),Vector3(1.79,3.31,0.018)]
	for signum: int in [-1,1]:
		var last := PackedVector3Array()
		var normal := across.cross(Vector3.UP)
		for i in vanes.size():
			var v: Vector3 = vanes[i]
			var center := p+(across*signum*v.x+Vector3.UP*v.y)*s
			var tangent: Vector3 = vanes[mini(i+1,vanes.size()-1)]-vanes[maxi(i-1,0)]
			var edge := (Vector3.UP*tangent.x-across*signum*tangent.y).normalized()*v.z*s
			var bulge := normal*v.z*s*0.66
			var row := PackedVector3Array([center-edge,center+bulge,center+edge,center-bulge])
			if i>0:
				for k in range(4):
					var j := (k+1)%4
					var inner := k==1 or k==2
					var tone := (MINT if cool else AMBER) if inner else (PINE if i<3 else JADE)
					quad(last[k],last[j],row[j],row[k],tone,SIGNAL if inner and i>=3 else GLAZE)
			last = row
		quad(last[0],last[1],last[2],last[3],IVORY,GLAZE)

# 刻尺内收在原甲板碰撞外沿以内；每三格一粗圈，零水位为橘红色。
func tide_staff(p: Vector3) -> void:
	stave(p-Vector3.UP*2.6,p+Vector3.UP*2.26,0.154,0.14,PINE,GLAZE,10)
	for i in range(-5,8):
		var band := p+Vector3.UP*(i*0.15)
		var r := 0.18 if i%3 == 0 else 0.158
		var h := 0.037 if i%3 == 0 else 0.017
		turn(band,[Vector2(0.14,-h),Vector2(r,-h),Vector2(r,h),Vector2(0.14,h)],
			[TEAK,Color("ff6f32") if i == 0 else IVORY,IVORY],GLAZE,9)
	turn(p,[Vector2(0.15,1.94),Vector2(0.22,2.07),Vector2(0.17,2.22),
		Vector2(0.12,2.35)],[INK,IVORY,JADE],GLAZE,10)
	lantern(p+Vector3.UP*2.36,0.58,AMBER)

func lee_gauge() -> void:
	tide_staff(Vector3(1.79,0,-3.8))
	# 口朝主水路的三瓣瓷碗托灯。榫穿栈板，背桁承接原来的泊灯。
	var base := Vector3(-1.72,0,-9.6)
	for i in range(3):
		var dir := Vector3(cos(i*TAU/3),0,sin(i*TAU/3))
		stave(base+Vector3.UP*1.60+dir*0.23,base+Vector3.UP*2.34+dir*0.07,0.065,0.055,BARK)
	turn(base,[Vector2(0.20,2.08),Vector2(0.35,2.26),Vector2(0.61,2.37),
		Vector2(0.60,2.43),Vector2(0.12,2.32)],[PINE,JADE,IVORY,INK],GLAZE,14)
