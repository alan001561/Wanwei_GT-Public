extends "kiln.gd"

# 果埠引航舢板。X 横向，-Z 船首；不依赖总装的玩家、摄像机或浮力系统。
const DRAFT := 0.46
const LENGTH_HALF := 3.05
const BEAM_HALF := 0.91
const ROWS := 16

static func station(t: float,side: float) -> PackedVector3Array:
	var z := -t*LENGTH_HALF
	var rake := pow(absf(t),3)
	var w := side*BEAM_HALF*(1.0-0.91*pow(absf(t),2.7))
	var y := 0.53+0.31*rake+0.085*t
	return PackedVector3Array([
		Vector3(0,-DRAFT+0.57*rake,z),
		Vector3(w*0.63,-0.30+0.52*rake,z),
		Vector3(w*0.94,y*0.54-0.21,z),
		Vector3(w,y-0.14,z),Vector3(w,y,z),
		Vector3(w*0.90,y+0.016,z),Vector3(w*0.78,0.23+0.33*rake,z),
		Vector3(0,0.23+0.33*rake,z)])

func hull() -> PackedVector3Array:
	var solid := PackedVector3Array()
	for side: int in [-1,1]:
		var last := PackedVector3Array()
		for i in range(ROWS+1):
			var t := i*2.0/ROWS-1.0
			var row := station(t,side)
			for k in range(5):
				solid.append(row[k])
			if i != 0:
				for k in range(7):
					var col: Color = [INK,BARK,TEAK,PINE,IVORY,BARK,TEAK.lightened(i%2*0.065)][k]
					quad(last[k],row[k],row[k+1],last[k+1],col,GLAZE if k in [3,4] else TIMBER)
				stave(last[4],row[4],0.046,0.046,JADE,GLAZE,6,false)
				stave(last[2],row[2],0.027,0.027,IVORY,TIMBER,5,false)
			if i%3 == 1:
				stave(row[5],row[6],0.042,0.057,TEAK,TIMBER,6,false)
			last = row
	for t: int in [-1,1]:
		var port := station(t,-1)
		var star := station(t,1)
		tri(port[0],port[1],star[1],BARK,TIMBER)
		for k in range(1,5):
			quad(port[k],port[k+1],star[k+1],star[k],PINE if k==3 else BARK,GLAZE if k==3 else TIMBER)
		tri(port[5],star[5],port[7],TEAK,TIMBER)
		stave(port[0],Vector3(0,port[4].y+0.10,port[0].z),0.042,0.086,BARK)
	return solid

func outfit() -> void:
	# 前座让出舵眼中线。在脚舱绑一篓金柑，舷内叠一对旅碗。
	for i in range(3):
		var z := -1.48+i*0.13
		var w := absf(station(-z/LENGTH_HALF,1)[5].x)
		var rail := Vector3(w,0,0)
		var p := Vector3(0,0.53,z)
		quad(p-rail,p+rail,p+rail+Vector3.BACK*0.128,p-rail+Vector3.BACK*0.128,TEAK.lightened(0.07*i),TIMBER)
		stave(p-rail-Vector3.UP*0.042,p+rail-Vector3.UP*0.042,0.057,0.057,BARK,TIMBER,6)
	var basket := Vector3(-0.36,0.23,-0.73)
	turn(basket,[Vector2(0.19,0),Vector2(0.27,0.24),Vector2(0.28,0.28),
		Vector2(0.244,0.29),Vector2(0.20,0.13)],[TEAK,BARK,IVORY,TEAK],TIMBER,12)
	for j in range(4):
		var r := 0.205+0.019*j
		turn(basket,[Vector2(r,0.041+j*0.056),Vector2(r+0.012,0.065+j*0.056)],[Color("d39649")],TIMBER,12)
	for i in range(8):
		var p := basket+Vector3(0.161*cos(i*TAU/7),0.254+0.013*sin(i),0.161*sin(i*TAU/7))
		if i==7: p = basket+Vector3.UP*0.31
		mass(p,Vector3(0.077,0.069,0.076),Color("ff9326").lerp(AMBER,i*0.1),i,CLAY,6)
		tri(p+Vector3.UP*0.072,p+Vector3(-0.053,0.074,-0.074),p+Vector3(0.048,0.08,-0.062),PINE)
	for i in range(2):
		var p := Vector3(0.43,0.236+i*0.051,-0.64)
		turn(p,[Vector2(0.064,0),Vector2(0.068,0.022),Vector2(0.154,0.106),
			Vector2(0.16,0.144),Vector2(0.147,0.144),Vector2(0.061,0.043),Vector2(0.004,0.041)],
			[BARK,PINE,JADE,IVORY,Color("97d5bf"),JADE],GLAZE,12)
	for side: int in [-1,1]:
		var post := Vector3(0.39*side,0.386,-2.22)
		stave(post,post+Vector3.UP*0.47,0.056,0.06,BARK)
		for k in range(4):
			var y := k*0.033+0.31
			turn(post,[Vector2(0.06,y),Vector2(0.074,y+0.014),Vector2(0.06,y+0.033)],
				[Color("eac68e"),TEAK],TIMBER,7)
		rope(post+Vector3.UP*0.38,Vector3(0,0.98,-3.05),0.085,0.017,IVORY)

func wake() -> void:
	for side: int in [-1,1]:
		for j in range(2):
			var last := Vector3.ZERO
			var edge := Vector3.ZERO
			for i in range(20):
				var t := i/19.0
				var p := Vector3(side*(0.66+2.4*t+0.09*sin(i*2.5)+0.37*j*t),
					0.068+j*0.014,-1.83+8.6*t)
				var out := p+Vector3.RIGHT*side*(0.035+0.18*sin(t*PI))*(1.0-0.51*j)
				if i>0 and (i+j*3)%7 != 0:
					quad(last,p,out,edge,Color("caefe4") if j==0 else Color("84cabb"),FOAM)
				last = p
				edge = out
