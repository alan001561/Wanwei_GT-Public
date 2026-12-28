extends "forge.gd"

# 锅心外各石峰：中心、基岩半径、相对峰高与主食材。
const PEAKS := [
	[Vector3(-43,13,-4),9.8,24.0,true],
	[Vector3(42,14,-8),9.5,22.0,false],
	[Vector3(-30,12,-25),7.4,16.0,false],
	[Vector3(31,13,-28),8.0,20.5,true],
	[Vector3(-42,12,32),8.0,13.0,false],
	[Vector3(32,14,32),7.8,12.6,true]
]
const GILL := Color("#edb579")
const LEAF := Color("#739441")
const VERMILION := Color("#be261c")

func mushroom(p: Vector3,h: float,side: float) -> void:
	var tilt := Vector3(0.135*side,0,-0.068)
	matte.spin(p,[[h*0.16,-0.07*h],[h*0.19,h*0.14],[h*0.131,h*0.41],[h*0.14,h*0.73]],
		[Color("#b0794a"),GILL,Color("#ffda97")],12,0.05,tilt)
	var cap := p+(Vector3.UP+tilt)*(h*0.69)
	var r := h*0.52
	food.spin(cap,[[0,0],[0.8*r,0.05*r],[r,0.16*r],[r*0.96,0.31*r],[0.74*r,0.55*r],
		[0.46*r,0.69*r],[0,0.76*r]],[Color("#af6037"),GILL,Color("#bb6933"),Color("#9e4522"),
		Color("#7e3423"),Color("#ae5932")],18,0.045)
	for i in 22:
		var n := radial(TAU*i/22)
		var t := n.cross(Vector3.UP)
		matte.tri(cap+n*r*0.21-Vector3.UP*r*0.04,cap+n*r*0.92+t*r*0.033+Vector3.UP*r*0.09,
			cap+n*r*0.92-t*r*0.033+Vector3.UP*r*0.09,GILL)
		if i%3==0:
			trim.sweep([cap+n*0.24*r+Vector3.UP*r*0.735,cap+n*0.49*r+Vector3.UP*r*0.689,
				cap+(n*0.71+t*0.09)*r+Vector3.UP*r*0.57],[0.048*r,0.03*r,0.01*r],GILL,4)

func chili(p: Vector3,axis: Vector3,bend: Vector3,tint:=VERMILION) -> void:
	var length := axis.length()
	var green := Color("#507337")
	food.sweep([p,p+axis*0.12,p+axis*0.27+bend*0.13,p+axis*0.52+bend*0.21,
		p+axis*0.78+bend*0.12,p+axis*0.96-bend*0.15,p+axis-bend*0.39],
		[length*0.094,length*0.152,length*0.146,length*0.121,length*0.09,length*0.045,length*0.009],
		tint.darkened(0.22),9,tint.lightened(0.11))
	matte.sweep([p-axis*0.17+bend*0.12,p-axis*0.038,p,p+axis*0.054],
		[0.021*length,0.04*length,0.113*length,0.134*length],green,7,LEAF)
	var light := axis.normalized().cross(bend.normalized()).normalized()
	if light.z<0: light = -light
	trim.sweep([p+axis*0.13+light*length*0.15,p+axis*0.27+bend*0.13+light*length*0.146,
		p+axis*0.52+bend*0.21+light*length*0.12],
		[length*0.011,length*0.014,length*0.004],Color("#fa9542"),4,tint)

func greens(root: Vector3,h: float) -> void:
	var stem := Color("#f8ebae")
	for i in 7:
		var n := radial(i*2.4)
		var t := n.cross(Vector3.UP)
		var height := h*(1.0-0.065*i)
		var prev := PackedVector3Array()
		var rib := []
		for j in 9:
			var u := j/8.0
			var center := root+Vector3.UP*height*u+n*h*((i+1)*0.069*u-0.087*pow(u,5))
			var width := (0.055+0.218*sin(PI*pow(u,1.45)))*height
			var row := PackedVector3Array()
			for k in 9:
				var v := (k-4)*0.25
				var curl := n*width*(0.12*sin(k*2.35+u*5)*u-0.51*v*v)
				row.append(center+t*v*width+curl+Vector3.UP*h*u*u*0.025*cos(k*3.1+i))
			rib.append(row[4]+n*0.011*h)
			if j>0:
				for k in range(1,9):
					var color := stem.lerp(Color("#679434"),smoothstep(0.09,0.83,u))
					if k==4 or k==5: color=color.lerp(stem,0.39)
					food.quad(prev[k-1],prev[k],row[k],row[k-1],color,color.lightened(0.13))
				if j==4 or j==6:
					for s in [-1,1]:
						trim.sweep([rib[j-1],row[4+2*s],row[4+3*s]+Vector3.UP*0.03*h],
							[h*0.011,h*0.008,h*0.002],stem,4)
			prev=row
		matte.sweep(rib,[h*0.053,h*0.051,h*0.045,h*0.034,h*0.027,h*0.018,h*0.011,h*0.006,h*0.002],
			stem,6,Color("#d8d578"))

func anise(p: Vector3,r: float,batch: Batch) -> void:
	for i in 8:
		var n := radial(i*PI/4+0.13)
		var amber := Color("#ac5424")
		batch.sweep([p,p+n*0.55*r,p+(n+Vector3.UP*0.18)*r],
			[0.065*r,0.212*r,0.022*r],Color("#632918"),5,amber)
		batch.bead(p+(n*0.51+Vector3.UP*0.178)*r,r*0.094,GOLD,5)

func baskets(walk) -> void:
	for i in range(2,10):
		var edge: PackedVector3Array = walk.left if i%2 else walk.right
		var a := edge[i-1].lerp(edge[i],0.57)
		var n: Vector3 = (a-walk.spine[i-1].lerp(walk.spine[i],0.57)).normalized()
		var c := a+n*1.18+Vector3.UP*0.77
		var t := n.cross(Vector3.UP)
		for side in [-1,1]:
			matte.rod(a-Vector3.UP*0.24+t*side*0.32,c+t*side*0.32,0.097,WOOD)
		matte.spin(c,[[0,-0.14],[0.59,-0.13],[0.84,0.24],[0.91,0.32],[0.85,0.37],
			[0.77,0.28],[0.71,0.08],[0,0.04]],[DARK,WOOD,GREEN,GOLD,WOOD,WOOD,DARK],12)
		if i%3==0:
			mushroom(c+Vector3.UP*0.08,1.5,1)
			mushroom(c+t*0.51+Vector3.UP*0.09,0.9,-1)
		elif i%3==1:
			greens(c,1.66)
		else:
			for j in 3:
				var p := c+t*(j-1)*0.38+Vector3.UP*0.21
				chili(p,(t*(j-1)*0.48+Vector3.UP*1.72-n*0.38),n*0.74)

func garden() -> void:
	for i in 5:
		anise(radial(i*1.2+0.92)*(13+i*1.4)+Vector3.UP*31.09,1.24,trim)
	greens(Vector3(-12,29.74,-4),13.1)
	for peak in PEAKS:
		var p: Vector3 = peak[0]
		var r: float = peak[1]
		var h: float = peak[2]
		var sign_x := signf(p.x)
		var tilt := Vector3(sign_x*0.095,0,-0.025)
		matte.spin(p,[[r,-7],[r*0.98,h*0.21],[r*0.78,h*0.55],[r*0.66,h*0.79],
			[r*0.45,h*0.98],[r*0.4,h],[0,h]],[ASH,Color("#584249"),Color("#885246"),ASH,LEAF,
			Color("#59733d")],11,0.17,tilt)
		var top := p+(Vector3.UP+tilt)*h
		for i in 6:
			var n := radial(i*TAU/6+0.3)
			var y := h*(0.34+0.28*(sin(9.5*p.x+i*1.97)+1))
			matte.spin(p+n*r*0.65,[[r*0.41,-5],[r*0.38,y*0.66],[r*0.25,y],[0,y+0.4]],
				[ASH,Color("#775048"),LEAF],6,0.13,tilt-n*0.085)
		if peak[3]:
			mushroom(top,1.9*r,sign_x)
			mushroom(top+Vector3(-sign_x*r*0.39,-r*0.75,r*0.28),r*0.98,-sign_x)
		else:
			chili(top,Vector3(-0.8*sign_x,2.04,0.25)*r,Vector3(1.03*sign_x,0,0.31)*r)
			chili(top+Vector3(-sign_x*r*0.37,-r*0.44,r*0.27),Vector3(-0.88*sign_x,1.12,0.22)*r,
				Vector3(-sign_x,0,-0.17)*r,Color("#e14b19"))
	# 锅中漂椒沿旋涡切线分布，观景台前留出一汪开汤。
	for i in 11:
		var a := i*TAU/11+0.18
		var n := radial(a)
		var t := radial(a+1.57)
		chili(n*(16.4+2.3*sin(i*1.9))+Vector3.UP*30.99,t*(3.9+0.72*sin(i)),n*1.6)
	var pearls := [Vector3(6,38,-11),Vector3(9.6,43.2,-8),Vector3(13.3,40.2,-4.2),
		Vector3(15.9,46,-2),Vector3(19.8,39.6,0.1)]
	for i in 5:
		var p := Vector3(5.4+i*1.89,31,-9.7+i*2.42)
		var v: Vector3 = pearls[i]-p
		food.sweep([p-Vector3.UP*1.1,p+v*0.25,p+v*0.51+Vector3.RIGHT,p+v*0.8+Vector3.RIGHT,p+v],
			[0.39,0.35,0.31,0.27,0.25],Color("#de8f43"),7,Color("#ffe1a2"))
		food.bead(p+v,1.56+i*0.18,Color("#dca160"),10)
		for j in 6:
			var fleck := radial(j*TAU/6)*0.81+Vector3.UP*0.53
			trim.bead(p+v+fleck*(1.56+i*0.18),0.2,VERMILION,5)
