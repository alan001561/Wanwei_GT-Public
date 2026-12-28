extends "towers.gd"

func build() -> void:
	streets()
	_brazier(P.PIT,1.54)
	for i in P.TOWERS.size():
		tower(P.TOWERS[i],i)
	for i in P.HUTS.size():
		_hut(P.HUTS[i],i)
	_teahouse()
	for i in P.STALLS.size():
		_stall(P.STALLS[i][0],P.STALLS[i][1],i)
	for i in P.RACKS.size():
		var box: Array = P.RACKS[i]
		_produce(box[0],box[1],i%5)
	_hearth_tools()
	_inlays()
	_gardens()
	_festoon(Vector3(-13.64,4.28,-4.61),Vector3(-25,3.60,-1.98),0.83)
	_festoon(Vector3(-7.11,4.55,-8.06),Vector3(-1.93,7.61,-20.0),1.38)
	_festoon(Vector3(1.93,7.61,-20),Vector3(8.62,4.04,-6.74),1.48)
	_festoon(Vector3(15.28,4.02,-2.87),Vector3(19.82,3.04,-2.81),0.68)

func _lid(c: Vector3,r: float,ang: float) -> void:
	var x := UP.cross(radial(ang))
	lathe(c,[[0,-0.13,0.32],[r*0.93,-0.13,0.35],[r,0,0.6],[r,0.12],
		[r*0.942,0.19],[r*0.91,0.16*r],[r*0.834,0.27*r],[r*0.717,0.369*r],
		[r*0.57,0.449*r],[r*0.378,0.512*r],[r*0.19,0.549*r],[0,0.559*r]],INK,IRON,52)
	hoop(c+UP*0.075,r*1.024,0.23,0.18,COPPER,BRASS,52)
	hoop(c+UP*r*0.259,r*0.854,0.066*r,0.143,TIN,IRON,52)
	var apex := c+UP*r*0.524
	pot(apex,r*0.266,0.067*r,TIN,IRON,24)
	loop_handle(apex+UP*0.14,x*r*0.187,UP*r*0.209,r*0.042,TIN)
	for side in [-1,1]:
		var lug: Vector3 = c+x*side*r*0.936
		loop_handle(lug,radial(ang)*r*0.207,x*side*r*0.323+UP*0.25,0.146,COPPER)
		bead(apex+x*r*0.185*side+UP*r*0.06,0.27,0.18,COPPER,BRASS)
	g = fine
	for j in 32:
		var v := radial(j*TAU/32)
		var p := c+v*r*0.857+UP*r*0.262
		rod(p-v*0.048,p+v*0.065,0.078,0.059,COPPER,BRASS,7,true)
	g = main

func _hut(data: Array,index: int) -> void:
	var p: Vector3 = data[0]
	var r: float = data[1]
	var h: float = data[2]
	var a: float = data[3]
	var eaves := p+UP*h
	brickwork(p,r,-6.5,h,a,1.08,2.14)
	oven(p,a,r)
	hoop(p+UP*0.07,r+0.17,0.22,0.34,ROCK,STONE)
	hoop(eaves-UP*0.14,r+0.28,0.48,0.35,WOOD,OAK)
	if index%2==0:
		wok(eaves+UP*0.15,r*1.2,a)
		_lid(eaves+UP*(0.15+r*0.685),r*1.18,a)
	else:
		_lid(eaves,r*1.17,a)
	for j in range(1,9):
		var v := radial(a+j*TAU/9)
		var tangent := UP.cross(v)
		var s := eaves+v*r-UP*1.54
		block(s,tangent*0.51,UP*0.64,v*0.12,BARK,OAK)
		for side in [-1,1]:
			block(s+tangent*(0.217*side),tangent*0.19,UP*0.48,v*0.131,LIT,GLOW)
		beam(s-tangent*0.67-UP*0.68,s+tangent*0.67-UP*0.68,0.56,0.14,WOOD)
	var stack := eaves-radial(a+0.6)*r*1.02-UP*0.7
	chimney(stack,0.47,6.4)
	plume(eaves+radial(a)*r*1.08,0.83,4.3)

func _jar(p: Vector3,size: float,color: Color) -> void:
	var h := size*2.24
	lathe(p,[[0,0],[size*0.61,0,0.62],[size*0.8,0.12*h],[size,0.55*h],
		[size*0.94,0.73*h],[size*0.57,h*0.9],[size*0.62,h],[size*0.48,h],[size*0.44,h*0.81,0.24],[0,h*0.72,0.14]],color,JADE,12)
	hoop(p+UP*0.71*h,size*1.01,size*0.1,size*0.15,PALE,JADE,12)

func _teahouse() -> void:
	var p := P.HOUSE
	var angle := P.DOOR
	var r := 4.58
	var z := radial(angle)
	var x := UP.cross(z)
	var eaves := p+UP*4.19
	brickwork(p,r,0.0,4.12,angle,1.53,3.25,true,true)
	arch(p+z*4.28,angle,1.54,0.467,1.01,1.74,15)
	# 直缝与圆拱相接处补弧形楣心，内外各退进一层。
	for side in [3.91,4.29]:
		var center: Vector3 = p+z*side+UP*1.74
		for i in 24:
			var a := PI*i/24
			var b := PI*(i+1)/24
			var u := x*cos(a)+UP*sin(a)
			var v := x*cos(b)+UP*sin(b)
			var q := center+u*1.576
			var e := center+v*1.576
			var y := 1.77
			g.panel(q,q+UP*(y-u.y*1.576),e+UP*(y-v.y*1.576),e,tint(MORTAR),STONE)
	for j in 12:
		var a := radial(TAU*j/12+angle+PI/12)
		rod(eaves+a*4.4,eaves+a*5.0-UP*0.11,0.145,0.171,WOOD,OAK,8,true)
		rod(eaves+a*4.46-UP*0.76,eaves+a*4.97-UP*0.14,0.089,0.089,WOOD,OAK)
		rod(eaves+a*4.3,eaves+UP*0.31,0.07,0.1,WOOD,OAK)
		if j%2:
			var lamp := eaves+a*2.53-UP*1.3
			rod(lamp,lamp+UP*1.49,0.023,0.023,TWINE,CORD)
			lantern(lamp,0.71)
	hoop(eaves,5.0,0.66,0.28,BARK,OAK,48)
	hoop(eaves+UP*0.19,4.8,0.53,0.25,LIT,GLOW,48)
	_lid(eaves+UP*0.37,5.41,angle)
	for side in [-1.0,1.0]:
		var beam_end: Vector3 = eaves+z*4.47+x*(2.4*side)
		rod(beam_end,beam_end-z*2.0,0.13,0.13,BARK,OAK,8,true)
		rod(beam_end-UP*1.2,beam_end,0.036,0.036,TWINE,CORD)
		lantern(beam_end-UP*1.29,0.94)
	plume(eaves+z*4.5+x*1.9,0.71,3.8)
	chimney(P.STOVE+UP*5.3,0.427,4.26)
	_brazier(P.STOVE,0.91)
	wok(P.STOVE+UP*1.0,0.993,angle)
	pot(P.STOVE+UP*1.43,0.883,0.036,Color("#d58133"),JADE,24)
	plume(P.STOVE+UP*1.51,0.56,2.7,8)
	for j in 9:
		var v := radial(j*2.4)
		bead(P.STOVE+v*(0.33+j*0.046)+UP*1.47,0.113,0.08,SAGE if j%2 else PALE,FOOD)
	for k in [2,3,4,8,9,10]:
		var u := radial(angle+TAU*k/12)
		var tangent := UP.cross(u)
		var foot := p+u*3.76
		for side in [-1.0,1.0]:
			var q: Vector3 = foot+tangent*0.96*side
			rod(q,q+UP*2.36,0.084,0.078,WOOD,OAK,7,true)
		for tier in 3:
			var q := foot+UP*(tier*0.73+0.59)
			beam(q-tangent*0.97,q+tangent*0.97,0.56,0.1,WOOD,OAK,0.018)
			for j in 3:
				var col: Color = [TILE,PALE,RED,BARK][(j+tier+k)%4]
				_jar(q+tangent*(j-1)*0.56+UP*0.05,rng.randf_range(0.149,0.249),col)

func _brazier(c: Vector3,r: float) -> void:
	pot(c,r*0.91,0.26,MORTAR,STONE,32)
	for j in 16:
		var radial_v := radial(TAU*j/16)
		var tangent := UP.cross(radial_v)
		block(c+radial_v*r*0.85+UP*0.26,tangent*(r*0.16),UP*0.26,radial_v*r*0.145,tint(ROCK),STONE,0.034)
	lathe(c,[[r*0.62,0.21],[r*0.84,0.48],[r*0.9,0.79],[r*0.88,0.86],[r*0.84,0.84],[r*0.72,0.5]],INK,IRON)
	hoop(c+UP*0.82,r*0.92,0.07,0.11,COPPER,BRASS)
	pot(c+UP*0.4,r*0.78,0.15,RED,COAL,24)
	for j in 9:
		var q := c+UP*(0.57+0.08*sin(j*1.6))
		var a := radial(j*2.4)
		rod(q+a*r*0.77,q-a*r*0.1,0.11,0.12,BARK,OAK,7,true)
	fire(c+UP*0.54,r*0.78)
	plume(c+UP*1.87,0.65,5.1,6)

func _leaf(p: Vector3,v: Vector3,w: float,col: Color) -> void:
	var span := v.cross(UP).normalized()*w
	var b := p+v*0.48+UP*w*0.39
	var l := b-span-UP*w*0.48
	var r := b+span-UP*w*0.48
	g.facet(p,l,b,col,FOOD)
	g.facet(p,b,r,col.darkened(0.13),FOOD)
	g.facet(l,p+v,b,col.lightened(0.12),FOOD)
	g.facet(b,p+v,r,col,FOOD)

func _produce(p: Vector3,r: float,kind: int) -> void:
	var h := r*1.3
	basket(p,r,h)
	var col: Color = [Color("#c8db6c"),Color("#ec6821"),Color("#e6b450"),Color("#ba231a"),Color("#ffdb9a")][kind]
	# 大色块留在低配，切开的菜叶和蒸饺褶边只用于近处。
	bead(p+UP*(h*0.87),r*0.85,r*0.29,col.darkened(0.21),FOOD,11)
	g = fine
	for j in 10:
		var u := radial(j*2.399)
		var c := p+u*r*sqrt(j/10.0)*0.76+UP*(h+r*(0.19-j*0.021))
		if kind == 2:
			var q := c+UP*r*0.81+u*r*0.17
			rod(c-UP*r*0.29,q,r*0.214,0.012,col,FOOD)
			for f in 3:
				_leaf(c+UP*f*0.09,radial(j+f)*0.103+UP*r*0.414,r*0.114,SAGE)
		elif kind==0:
			for i in 7:
				_leaf(c-UP*r*0.08,radial(i*2.4)*r*0.29+UP*r*(0.38+0.16*sin(i)),r*0.106,tint(col.lerp(SAGE,i/7.0)))
		else:
			bead(c,r*0.227,r*rng.randf_range(0.174,0.278),tint(col),FOOD,7)
			if kind!=4:
				_leaf(c+UP*r*0.19,u*r*0.196+UP*r*0.14,r*0.075,SAGE)
			else:
				rod(c+UP*r*0.14,c+UP*r*0.335,r*0.114,r*0.052,PALE,FOOD)
	g = main

func _dry(p: Vector3,kind: int) -> void:
	g = fine
	rod(p,p-UP*1.24,0.021,0.013,TWINE,CORD,4)
	for j in 12:
		var v := radial(j*2.4)
		var q := p-UP*(0.18+j*0.084)
		var b := q+v*(0.12+sin(j*1.64)*0.031)
		if kind==0:
			var col := tint(Color("#bb1e11"),0.19)
			rod(q,b-UP*0.083,0.033,0.055,SAGE,FOOD,5)
			rod(b-UP*0.082,b+v*0.072-UP*0.253,0.075,0.054,col,FOOD,6)
			rod(b+v*0.072-UP*0.253,b+v*0.029-UP*0.416,0.056,0.006,col,FOOD,6)
		elif kind==1:
			rod(q,b-UP*0.129,0.019,0.039,TWINE,CANE,5)
			bead(b-UP*0.17,0.104,0.095,tint(Color("#efcd97")),FOOD,7)
		else:
			_leaf(q,v*0.23-UP*0.34,0.094,tint(SAGE,0.27))
	g = main

func _stall(p: Vector3,angle: float,index: int) -> void:
	var back := radial(angle)
	var x := UP.cross(back)
	var roof := p+UP*2.91
	var dye := TILE if index%3 else RED
	for side in [-1.0,1.0]:
		var foot: Vector3 = p+x*1.79*side
		rod(foot+back*0.58,foot+back*0.58+UP*3.14,0.11,0.093,WOOD,OAK,8,true)
		rod(foot-back*0.61,foot-back*0.61+UP*2.73,0.097,0.083,WOOD,OAK,8,true)
		rod(foot+back*0.98+UP*3.11,foot-back*1.01+UP*2.66,0.077,0.077,WOOD,OAK,7,true)
		for j in 4:
			var brace := foot+UP*(0.145+j*0.181)
			beam(brace-back*0.69,brace+back*0.69,0.097,0.167,tint(WOOD))
		for j in 2:
			var q := foot-back*0.61+UP*(2.24+j*0.08)
			hoop(q,0.114,0.036,0.067,TWINE,CORD,8)
	for j in 4:
		var pos := p-back*0.665+UP*(0.14+j*0.181)
		beam(pos-x*1.77,pos+x*1.77,0.113,0.17,tint(WOOD),OAK,0.017)
	block(p+UP*0.85,x*1.99,UP*0.099,back*0.773,MAPLE,OAK,0.036)
	beam(roof-x*2.06-back*1.01-UP*0.26,roof+x*2.06-back*1.01-UP*0.26,0.16,0.094,BARK)
	for j in 10:
		var a := roof+x*(j-5)*0.418
		var b := a+x*0.418
		var color := dye if j%3!=1 else Color("#d69b51")
		for k in 4:
			var f := (k-2)/2.0
			var offset := back*f+UP*(0.229*f-0.119+0.121*f*f)
			f+=0.5
			var d := back*f+UP*(0.229*f-0.119+0.121*f*f)
			g.panel(a+offset,a+d,b+d,b+offset,tint(color,0.04),FABRIC)
		var lip := -back*1.047-UP*0.22
		g.panel(a+lip,b+lip,b+lip-UP*0.274,a+lip-UP*0.274,color,FABRIC)
		g.facet(b+lip-UP*0.27,a+lip-UP*0.27,(a+b)*0.5+lip-UP*0.384,color,FABRIC)
	var bar := roof-back*0.68-UP*0.42
	rod(bar-x*1.93,bar+x*1.93,0.046,0.046,WOOD,OAK)
	lantern(bar-x*1.47-UP*0.36,0.58)
	for j in 3:
		_dry(bar+x*(j*0.54+0.11), (j+index)%3)
		_produce(p+UP*0.953+x*(j-1)*1.067,0.46,(index+j)%5)
	_jar(p+UP*0.96+back*0.44-x*0.54,0.207,TILE)
	_jar(p+UP*0.96+back*0.44+x*0.54,0.24,RED)

func _ladle(p: Vector3,u: Vector3,length_m: float) -> void:
	lathe(p,[[0,0],[0.16,0.038],[0.25,0.154],[0.26,0.23],[0.23,0.24],
		[0.164,0.128],[0,0.052]],TIN,IRON,13)
	var a := p-u*0.215+UP*0.17
	var b := a-u*0.48+UP*length_m
	rod(a,b,0.046,0.038,TIN,IRON,8)
	rod(a.lerp(b,0.43),b,0.069,0.078,MAPLE,OAK,8,true)
	rod(a.lerp(b,0.94),b,0.089,0.089,COPPER,BRASS,8,true)

func _hearth_tools() -> void:
	for spec in [[P.MASTER,0.78,4.05,4.51],[P.HOUSE,P.DOOR,4.58,3.94],
			[P.HIGH,-0.91,4.05,3.78],[P.TOWERS[4][0],0.82,3.02,3.01]]:
		for j in 15:
			if j in [6,7,8]:
				continue
			var u := radial(spec[1]+(j-7)*0.183)
			var pos: Vector3 = spec[0]+UP*spec[3]+u*(spec[2]*1.13)
			rod(pos-u*0.83,pos+u*0.144,0.041,0.036,WOOD,OAK)
			_dry(pos,j%3)
	for sign_x in [-1.0,1.0]:
		var p: Vector3 = P.HOUSE+radial(P.DOOR+sign_x*0.63)*4.87
		_ladle(p+UP*0.055,(p-P.HOUSE).normalized(),2.37)
	for rack in P.RACKS:
		if rack[1]>0.61:
			_ladle(rack[0]+UP*(rack[1]*1.07),X,1.25)
	for j in 8:
		_dry(P.HOUSE+radial(P.DOOR+PI+(j-4)*0.18)*3.9+UP*3.17,j%3)

# 铜嵌笋叶沿岔口指向上桥，观景印台延续同一枚叶纹。
func _inlays() -> void:
	for site in [Vector3(-19,0,0),Vector3(-4,0,1.5),Vector3(0,0,-6.7),
			Vector3(0,7,-51),Vector3(18.5,7,-46.58),P.SEAL]:
		var c: Vector3 = site+UP*0.008
		var r := 1.3 if site==P.SEAL else 0.72
		pot(c,r,0.011,TILE,JADE,36)
		hoop(c+UP*0.015,r*1.048,r*0.14,0.021,COPPER,BRASS,36)
		hoop(c+UP*0.021,r*0.88,r*0.065,0.019,GOLD,BRASS,36)
		for j in 6:
			var axis := radial(TAU*j/6)
			var v := UP.cross(axis)
			var center := c+UP*0.027
			var mid := center+axis*r*0.452
			var point := center+axis*r*0.77
			g.panel(center+axis*r*0.065,mid+v*r*0.16,point,mid-v*r*0.14,GOLD if j%2 else TWINE,BRASS)
		pot(c+UP*0.02,r*0.128,0.019,LIT,GLOW,12)
	# 沿石径两侧压入窄铜条，夜间给悬桥入口补一串温暖反光。
	for side in [-1,1]:
		for j in range(0,6):
			var p := Vector3(side*1.78,0.007,-9.36+j*1.28)
			beam(p-Z*0.46,p+Z*0.46,0.063,0.015,COPPER,BRASS)
			pot(p+Z*0.59,0.072,0.014,LIT,GLOW,8)
		var lamp := Vector3(-30+side*3.82,9,-44.08)
		rod(lamp,lamp+UP*2.29,0.108,0.086,WOOD,OAK,8,true)
		hoop(lamp+UP*1.95,0.126,0.056,0.19,COPPER,BRASS,9)
		lantern(lamp+UP*2.59,0.81)

func _festoon(a: Vector3,b: Vector3,dip: float) -> void:
	rope(a,b,dip,0.043,TWINE,22)
	var tangent := (b-a).normalized()
	for j in range(1,10):
		var t := j/10.0
		var p := a.lerp(b,t)-UP*4.0*t*(1-t)*dip
		var c: Color = [RED,TILE,Color("#e5942c")][j%3]
		if j%4==1:
			rod(p,p-UP*0.24,0.019,0.019,TWINE,CORD,5)
			lantern(p-UP*0.47,0.53)
		else:
			var v := tangent*minf(0.257,a.distance_to(b)*0.042)
			var end := p-UP*0.565+Vector3(0.12,0,0.07)
			g.facet(p.lerp(end,0.13)-v*0.87,p.lerp(end,0.13)+v*0.87,end,c,FABRIC)
			g.panel(p-v,p+v,p.lerp(end,0.13)+v*0.87,p.lerp(end,0.13)-v*0.87,GOLD,BRASS)

func _gardens() -> void:
	# 峭壁垂下的香草和桥下山笋。根部用台基定位，不抬升或替换原坡。
	g = fine
	for t in P.TOWERS:
		var r: float = t[1]
		var crown := Vector3(t[0])+UP*float(t[2])
		for j in 11:
			var dir := radial(float(t[4])+rng.randf_range(0.54,TAU-0.54))
			var a := crown+dir*(r*1.19)
			var size := rng.randf_range(0.57,1.98)
			var prev := a
			var x := UP.cross(dir)
			for k in 12:
				var p := a-UP*(k*size/12.0)+x*(0.094*sin(k+j*2.8))+dir*0.094
				rod(prev,p,0.016,0.012,SAGE,FOOD,4)
				var reach := dir*0.156+x*(0.221 if k%2==0 else -0.21)-UP*0.217
				_leaf(p,reach,rng.randf_range(0.075,0.152),tint(SAGE.lerp(Color("#c6ba49"),rng.randf()*0.69),0.22))
				prev = p
	for center in [Vector3(-15.3,-4.6,11.2),Vector3(-22,-4.75,6.4),Vector3(-28,-4.45,4.7),
			Vector3(-35,-4.4,4.4),Vector3(-25,-4.35,-5),Vector3(-7.8,-5,-13.8),
			Vector3(6,-5.5,-13.9),Vector3(14.3,-5.7,-18.9),Vector3(-17,-4.4,-22),
			Vector3(-6.5,-4.5,-35),Vector3(5.1,-5.4,-39.7),Vector3(14.21,-4.8,-39),
			Vector3(-18,-4.1,-46.5),Vector3(27,-6.6,-11),Vector3(23,-7.3,11),
			Vector3(-26.0,-4.1,-39.5),Vector3(22.56,-5.4,-25.0)]:
		for j in 12:
			var d := radial(j*2.4)
			var p: Vector3 = center+d*rng.randf_range(0.08,2.42)
			var h := rng.randf_range(2.05,5.58)
			var col := tint(Color("#497040").lerp(Color("#a2bf4a"),rng.randf()),0.14)
			var end := p+UP*h+d*rng.randf_range(0.05,0.34)
			var tip := p
			for k in 5:
				var q := p.lerp(end,(k+1)/5.0)
				var radius := 0.148-k*0.022
				rod(tip,q,radius,radius-0.044,col,CANE,5)
				rod(q-UP*0.054,q,radius+0.014,radius,PALE,CANE,5)
				if k>1:
					for leaf in 6:
						var reach := radial(leaf*2.41+k)*rng.randf_range(0.5,1.26)
						_leaf(q,reach+UP*rng.randf_range(-0.48,0.65),0.134,tint(col,0.21))
				tip = q
	g = main
