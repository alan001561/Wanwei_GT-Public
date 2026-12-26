extends RefCounted

const B = preload("basin.gd")
const Cut = preload("carving.gd")
const PINE := Color("#87492e")
const BEAM := Color("#542e2b")
const BRASS := Color("#edab47")
const SNOW := Color("#e2f6ff")
const LIGHT := Color("#ffab39")
var timber := Cut.new()
var roof := Cut.new()
var amber := Cut.new()
var host

func build(root: Node3D) -> void:
	host = root
	path(B.DOCK,1.85)
	path(B.CROSSING,2.8,true)
	path(B.GALLERY,2.25)
	path(B.ASCENT,1.55,false,true)
	path([B.CROSSING[0], Vector3(-33,3.8,-9706)],1.8)
	for room: Vector3 in B.ROOMS:
		lodge(room)
	for p: Vector3 in [B.DOCK[0], B.CROSSING[0], B.CROSSING[4], B.GALLERY[2], B.GALLERY[4]]:
		var offset := Vector3(-1.6,0,0) if p.x==44 or p.x==-18 else Vector3(0,0,1.55)
		lantern(p+offset,true)
	for p: Vector3 in [B.ASCENT[0],B.ASCENT[3],B.ASCENT[6],B.ASCENT[8]]:
		var pole := p+Vector3(1.28,0,0)
		timber.spar(pole,pole+Vector3.UP*5,0.16,0.08,BEAM)
		for i in 5:
			var a := pole+Vector3(i*0.6,4.9-i*0.15,sin(i*1.8)*0.35)
			var b := pole+Vector3((i+1)*0.6,4.75-i*0.15,sin((i+1)*1.8)*0.35)
			timber.quad(a,b,b+Vector3.DOWN*(1.1-i*0.21),a+Vector3.DOWN*(1.31-i*0.21),BRASS if i==1 else Color("#cb3c29"))
	timber.mount(host,"LarchAndBells",0.7)
	roof.mount(host,"FrostedEaves",0.87)
	host.embers = amber.mount(host,"ButterLamps",0.28,1,1.8).mesh.surface_get_material(0)

func path(route: Array, half: float, bridge := false, climb := false) -> void:
	for j in range(1,route.size()):
		var a: Vector3 = route[j-1]
		var b: Vector3 = route[j]
		var side := Vector3(a.z-b.z,0,b.x-a.x).normalized()
		host.register_deck(a,b,half)
		var count := ceili(a.distance_to(b)/0.84)
		for i in count:
			var p := a.lerp(b,float(i)/count)
			var q := a.lerp(b,(i+1.0)/count)
			var tint := PINE.lerp(Color("#d58e55"),0.34+0.22*sin(11.7*i))
			timber.plate(p,p.lerp(q,0.992),half,host.THICKNESS,tint)
			if climb or i%6 == 0:
				var edge := side*(half-0.18)+Vector3.UP*0.015
				roof.plate(p+edge,q+edge,0.1+0.06*sin(i),0.055,SNOW)
			if i%4==0 and climb:
				var foot := p+side*(0.16 if i%8==0 else -0.16)
				roof.spar(foot,foot+Vector3.UP*0.025,0.12,0.11,Color("#91b9c6"))
		for signum: int in [-1,1]:
			var edge := side*signum*(half-0.17)
			timber.spar(a+edge+Vector3.DOWN*0.44,b+edge+Vector3.DOWN*0.44,0.23,0.23,BEAM)
			if bridge or climb:
				var hand := edge+Vector3.UP*1.23
				timber.spar(a+hand,b+hand,0.105,0.105,BRASS if climb else PINE)
				if bridge:
					for k in 6:
						var mid := a.lerp(b,(k+0.5)/6)+edge
						host.wall(mid+Vector3.UP*0.62,Vector3(2,1.3,0.23))
						host.wall(mid+Vector3.DOWN*0.47,Vector3(2,0.46,0.45))
				var n := ceili(a.distance_to(b)/4)
				for i in n:
					var base := a.lerp(b,float(i)/n)+edge
					timber.spar(base,base+Vector3.UP*1.38,0.145,0.1,BEAM)
					if bridge:
						host.wall(base+Vector3.DOWN*0.89,Vector3(0.62,0.64,0.62))
						timber.spar(base+Vector3.DOWN*0.6,base+Vector3.DOWN*1.05,0.12,0.32,BRASS)
						amber.spar(base+Vector3.DOWN,base+Vector3.DOWN*1.21,0.11,0.065,LIGHT)
			if bridge:
				if j in [1,4]:
					var root: Vector3 = a if j==1 else b
					timber.spar(root+edge+Vector3.DOWN*4.8,(b if j==1 else a)+edge+Vector3.DOWN*0.6,0.53,0.25,BEAM)
			else:
				var legs := ceili(a.distance_to(b)/6)
				for k in legs:
					var top := a.lerp(b,float(k)/legs)+edge
					var base := Vector3(top.x,B.ground(top.x,top.z)-0.4,top.z)
					timber.spar(base,top,0.28,0.18,BEAM)
					timber.spar(base.lerp(top,0.56),top-edge,0.15,0.11,PINE)
		if a.x==44 and b.x==44:
			awning(a,b,3.05,4.3)
			for i in 5:
				var p := a.lerp(b,i*0.2)
				for dx in [-2.06,2.06]:
					timber.spar(p+Vector3(dx,0,0),p+Vector3(dx,4.8,0),0.19,0.15,PINE)
				timber.spar(p+Vector3(-2,-0.48,0),p+Vector3(17,-5,0),0.27,0.45,BEAM)

func awning(a: Vector3,b: Vector3,half: float,h: float) -> void:
	for side in [-1,1]:
		var last := Vector3.UP*(h+0.57*half)
		for i in 5:
			var t := (i+1.0)/5.0
			var offset := Vector3(side*t*half,h+0.57*half*pow(1-t,1.6),0)
			timber.quad(a+last,b+last,b+offset,a+offset,BEAM)
			roof.quad(a+last+Vector3.UP*0.29,b+last+Vector3.UP*0.29,b+offset+Vector3.UP*0.29,a+offset+Vector3.UP*0.29,SNOW.darkened(0.028*i))
			timber.spar(a+last,a+offset,0.19,0.17,PINE)
			timber.spar(b+last,b+offset,0.19,0.17,PINE)
			last = offset
		timber.spar(a+last,b+last,0.24,0.24,BEAM)
		roof.spar(a+last+Vector3.UP*0.26,b+last+Vector3.UP*0.26,0.25,0.26,SNOW)

func lodge(p: Vector3) -> void:
	var porch := p+Vector3(-7.75,0,0)
	path([porch,p+Vector3(5,0,0)],5.1)
	awning(p+Vector3(0,0,6.4),p-Vector3(0,0,6.4),6.6,5.4)
	for s in [-1,1]:
		log_wall(p+Vector3(0,0,s*5),Vector3.RIGHT,10)
		for i in 9:
			var beam := p+Vector3(0,5.78+i*0.38,s*5)
			var tip := Vector3.RIGHT*(5.2-0.56*i)
			timber.spar(beam-tip,beam+tip,0.23,0.23,PINE)
		var window := p+Vector3(0,6.9,s*5.26)
		amber.spar(window,window+Vector3.BACK*s*0.12,0.82,0.83,LIGHT,12)
		timber.spar(window+Vector3(-0.86,0,s*0.15),window+Vector3(0.86,0,s*0.15),0.07,0.07,BEAM)
		timber.spar(window+Vector3(0,-0.86,s*0.15),window+Vector3(0,0.86,s*0.15),0.07,0.07,BEAM)
		log_wall(p+Vector3(-5,0,s*3.25),Vector3.BACK,3.5)
		var jamb := p+Vector3(-5.1,0,s*1.48)
		timber.spar(jamb,jamb+Vector3.UP*4.1,0.24,0.24,BEAM)
		amber.spar(jamb+Vector3.LEFT*0.24,jamb+Vector3(-0.24,3.88,0),0.047,0.047,LIGHT)
		lantern(p+Vector3(-5.67,0,s*3.1),false)
		for level in 3:
			var ledge := p+Vector3(3,0.72+level*0.77,s*2.5)
			timber.plate(ledge+Vector3.FORWARD*1.65,ledge+Vector3.BACK*1.65,0.85,0.14,PINE)
			for k in [-1,0,1]:
				var wheel := ledge+Vector3(0,0,k*1.05)
				timber.spar(wheel,wheel+Vector3.UP*0.38,0.48,0.44,BRASS.lightened(0.12*level),12)
	log_wall(p+Vector3(5,0,0),Vector3.BACK,10)
	for i in 4:
		var h := 4.16+i*0.37
		timber.spar(p+Vector3(-5,h,-1.8),p+Vector3(-5,h,1.8),0.24,0.24,PINE)
	var hearth := p+Vector3(0,0,-3.25)
	timber.spar(hearth,hearth+Vector3.UP*0.57,1.1,0.95,BEAM,12)
	amber.spar(hearth+Vector3.UP*0.57,hearth+Vector3.UP*0.7,0.82,0.74,LIGHT,12)
	light_at(hearth+Vector3.UP*1.75)

func log_wall(p: Vector3,axis: Vector3,length_m: float) -> void:
	host.wall(p+Vector3.UP*2.8,axis*length_m+Vector3(0.45,5.6,0.45))
	for i in 15:
		var mid := p+Vector3.UP*(0.18+0.38*i)
		var end := axis*(length_m*0.5+0.13*(i%2))
		timber.spar(mid-end,mid+end,0.235,0.24,PINE.lightened(0.06*(i%3)))

func lantern(p: Vector3,lit: bool) -> void:
	var cap := p+Vector3.UP*3.78
	timber.spar(p,cap,0.155,0.105,BEAM)
	timber.spar(cap,cap+Vector3.LEFT*0.9,0.1,0.085,BRASS)
	var wick := cap+Vector3(-0.77,-0.8,0)
	timber.spar(wick+Vector3.UP*0.51,wick+Vector3.UP*0.85,0.6,0.11,BEAM)
	amber.spar(wick+Vector3.DOWN*0.5,wick,0.25,0.45,LIGHT)
	amber.spar(wick,wick+Vector3.UP*0.5,0.45,0.29,Color("#ffe092"))
	timber.spar(wick+Vector3.DOWN*0.74,wick+Vector3.DOWN*0.5,0.08,0.35,BRASS)
	if lit:
		light_at(wick)

func light_at(p: Vector3) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = p
	lamp.light_color = Color("#ffae58")
	lamp.omni_range = 10
	host.add_child(lamp)
	host.lamps.append(lamp)
