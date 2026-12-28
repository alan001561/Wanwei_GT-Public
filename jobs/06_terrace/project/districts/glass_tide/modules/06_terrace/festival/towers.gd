extends "streets.gd"

# 按开间断开砖环，门洞两侧的外壁、内壁及立缝都能从背面看到。
func brickwork(c: Vector3,r: float,start: float,end: float,angle: float,clearance: float,
		header: float,hollow := false,near := false) -> void:
	var count := ceili(TAU*r/1.18)
	var offset := asin(clampf(clearance/r,0,0.9))
	var rows := ceili((end-start)/0.55)
	var height := (end-start)/rows
	var mortar := MORTAR.darkened(0.26)
	var thick := 0.48 if hollow else 0.24
	var previous := g
	for j in rows:
		var base := c+UP*(start+j*height)
		var half := offset if j*height+start < header and start+(j+1)*height>0 else 0.0
		var left := angle+half
		var right := angle+TAU-half
		var length_m := (right-left)/count
		var shift := length_m*0.5 if j%2 and half==0.0 else 0.0
		var rise := UP*height
		for k in count:
			var phase := 0.39 if j%2 and half>0 else 0.0
			var lo := left+length_m*(k+(phase if k else 0.0))+shift
			var hi := left+length_m*(k+1+(phase if k<count-1 else 0.0))+shift
			var u := radial(lo)
			var v := radial(hi)
			var a := base+u*(r-0.085)
			var b := base+v*(r-0.085)
			var color := tint(ROCK.darkened(rng.randf_range(0.02,0.19)),0.12)
			var arc := (hi-lo)*0.5
			var mid := radial((hi+lo)/2.0)
			var tangent := UP.cross(mid)
			var y := rise*0.5
			var p := base+mid*((r+0.027)*cos(arc))+y
			g.panel(a,b,b+rise,a+rise,mortar,STONE)
			if near:
				var delta := rng.randf_range(0.066,0.115)
				p-=mid*(delta+rng.randf_range(-0.02,0.02))
				block(p,tangent*(sin(arc)*r-0.016),y-UP*0.011,mid*delta,color,STONE,0.022,false)
			else:
				var left_v := base+radial(lo+0.004)*r+UP*0.012
				var right_v := base+radial(hi-0.004)*r+UP*0.012
				var h := rise-UP*0.021
				g.panel(left_v,right_v,right_v+h,left_v+h,color,STONE,0.74)
			if hollow:
				var s := base+u*(r-thick)
				var t := base+v*(r-thick)
				g.panel(t,s,s+rise,t+rise,color.darkened(0.25),STONE,0.78)
				if j==rows-1:
					g.panel(a+rise,b+rise,t+rise,s+rise,ROCK,STONE)
			if half>0:
				for side in [u,v]:
					if (k==0 and side==u) or (k==count-1 and side==v):
						var inner: Vector3 = base+side*(r-thick-0.15)
						var outer: Vector3 = base+side*r
						g.panel(inner,outer,outer+rise,inner+rise,ROCK,STONE)
	g = previous

func chimney(c: Vector3, r: float, height: float) -> void:
	lathe(c,[[r*1.21,0,0.57],[r*1.14,0.43],[r*0.96,0.56],
		[r*0.78,height-0.35],[r,height-0.21],[r,height],[r*0.63,height],[r*0.61,height-0.54]],INK,IRON,16)
	for h in [0.35,height*0.6,height-0.22]:
		hoop(c+UP*h,r*(1.21 if h==0.35 else 1.0),r*0.18,r*0.34,COPPER,BRASS,16)
	plume(c+UP*(height-0.11),r*1.97,6.2+r*3.71,9)

func oven(p: Vector3,angle: float,r: float,scale := 1.0) -> void:
	var z := radial(angle)
	var x := UP.cross(z)
	var c := p+z*(r-0.14)
	var w := 1.13*scale
	var rise := 0.95*scale
	arch(c,angle,w,0.38*scale,0.87,rise,13)
	var back := c-z*0.55
	g.panel(back-x*(w+0.14),back+x*(w+0.14),back+x*(w+0.14)+UP*(rise+w+0.36),back-x*(w+0.14)+UP*(rise+w+0.36),SHADOW,STONE)
	beam(c-x*(w+0.48),c+x*(w+0.48),1.01,0.32,ROCK,STONE,0.048)
	for i in range(-3,4):
		var q := c+x*(w*i/4.0)+UP*0.33
		rod(q-z*0.61+UP*0.11,q+z*0.21,0.138,0.126,WOOD,OAK,7,true)
		rod(q+z*0.207,q+z*0.225,0.071,0.066,LIT,COAL,7,true)
	beam(c+UP*0.59-x*w+z*0.25,c+UP*0.59+x*w+z*0.25,0.11,0.088,INK,IRON)
	fire(c-z*0.22+UP*0.36,0.75*scale)
	for side in [-1.0,1.0]:
		var hook: Vector3 = c+x*(w+0.74)*side+UP*2.55*scale
		rod(hook-z*0.82,hook+z*0.17,0.071,0.071,BARK,OAK,6,true)
		lantern(hook-UP*0.41,0.67*scale)

func wok(c: Vector3,r: float,ang: float) -> void:
	lathe(c,[[0,-0.12*r],[0.53*r,-0.12*r,0.43],[0.67*r,-0.052*r,0.7],
		[0.8*r,0.081*r],[0.91*r,0.23*r],[0.98*r,0.405*r],[r,0.494*r],
		[r*1.014,0.534*r],[r,0.57*r],[0.964*r,0.56*r],[0.953*r,0.467*r,0.6],
		[0.795*r,0.07*r,0.35],[0,0.07*r,0.3]],INK,IRON,48)
	hoop(c+UP*(r*0.538),1.026*r,0.033*r,r*0.048,COPPER,BRASS,48)
	hoop(c+UP*(r*0.287),r*0.948,0.048*r,0.048*r,TIN,IRON,48)
	for side in [-1.0,1.0]:
		var axis: Vector3 = radial(ang+PI*0.5)*side
		var v := UP.cross(axis)
		var handle := c+axis*(r*0.92)+UP*(r*0.4)
		loop_handle(handle,v*r*0.25,(axis+UP*0.48)*r*0.39,r*0.049)
		for f in [-1,1]:
			var plate: Vector3 = handle+v*r*0.25*f
			rod(plate-axis*0.12*r,plate+axis*r*0.081,r*0.078,r*0.067,COPPER,BRASS,8,true)
	for j in 18:
		var a := radial(j*TAU/18)
		var p := c+a*r*0.943+UP*r*0.29
		rod(p-a*0.075,p+a*0.055,0.074,0.049,GOLD,BRASS,6,true)

func _tier(p: Vector3,r: float,h: float,layer: int,angle: float,near: bool) -> void:
	var golden := tint(Color("#d99147") if layer%2 else BAMBOO,0.055)
	lathe(p,[[r*0.93,0,0.32],[r*0.994,0.067,0.65],[r,h*0.14,0.84],[r*1.005,h*0.49],
		[r*0.995,h*0.9],[r*0.99,h,0.82],[r*0.89,h,0.64]],golden,CANE,48)
	var weave := p+UP*(h*0.46)
	var band := h*(0.44 if layer%2==0 else 0.19)
	lathe(weave,[[r*1.009,-band*0.5,0.74],[r*1.009,band*0.5]],golden,BRAID,48)
	for y in [-band*0.5,band*0.5]:
		hoop(weave+UP*y,r*1.014,0.054,0.04,MAPLE,CANE,48)
	hoop(p+UP*0.09,r*1.035,0.073*r,0.245,TIN if layer%2 else COPPER,IRON,48)
	hoop(p+UP*(h-0.11),r*1.02,0.04*r,0.124,MAPLE,CANE,48)
	for j in (8 if near else 5):
		var u := radial(angle+j*TAU/(8 if near else 5)+layer*0.18)
		var x := UP.cross(u)
		var v := p+u*r*1.016
		var buckle := v+UP*h*0.74
		block(buckle,x*0.12,UP*h*0.164,u*0.062,WOOD,OAK,0.02)
		g = fine
		for f in [-1,1]:
			var s: Vector3 = buckle+UP*h*0.103*f
			rod(s,s+u*0.094,0.052,0.052,GOLD,BRASS,6,true)
		if j%2==0:
			for f in [-1,1]:
				rod(v-x*0.23+UP*(h*0.45+0.24*f),v+x*0.23+UP*(h*0.45-0.24*f),0.031,0.031,BARK,CORD,5)
		g = main
		if j%3==0:
			loop_handle(v+UP*(h*0.68),x*r*0.123,u*0.32+UP*0.15,0.062,COPPER)

func _cover(p: Vector3,r: float) -> void:
	lathe(p,[[r*0.89,0],[r*1.037,0.03,0.84],[r*1.043,0.2],[r*0.94,r*0.112],
		[r*0.64,r*0.234],[r*0.22,r*0.291],[0,r*0.292]],MAPLE,BRAID,40)
	hoop(p+UP*0.16,r*1.054,0.084,0.14,TWINE,CORD,44)
	g = fine
	for i in 14:
		var a := radial(TAU*i/14.0)
		var prev := p+a*r*1.04+UP*0.22
		for knot in [[0.94,0.116],[0.64,0.24],[0.22,0.303],[0.0,0.304]]:
			var next := p+a*r*float(knot[0])+UP*r*float(knot[1])
			rod(prev,next,0.049,0.041,TWINE,CANE,5)
			prev = next
	g = main
	loop_handle(p+UP*r*0.26,X*0.17*r,UP*0.174*r,r*0.042,WOOD)
	plume(p+UP*r*0.3,r*0.63,r*2.25+3.7,11)

func tower(t: Array,index: int) -> void:
	var p: Vector3 = t[0]
	var r: float = t[1]
	var h: float = t[2]
	var count: int = t[3]
	var angle: float = t[4]
	var raised := index in [0,3,4]
	var base := 0.0 if raised else -6.5
	var scale := 0.79 if index==4 else 1.0
	var deck := p+UP*h
	brickwork(p,r,base,h,angle,1.08*scale,2.08*scale,false,raised)
	oven(p,angle,r,scale)
	hoop(p+UP*0.17,r+0.21,0.3,0.28,ROCK,STONE)
	hoop(deck-UP*0.19,r+0.25,0.34,0.38,PALE,STONE)
	lathe(deck,[[r*1.15,-0.34,0.46],[r*1.19,-0.18],[r*1.19,0],[0,0]],WOOD,OAK,40)
	hoop(deck-UP*0.1,r*1.212,r*0.043,0.19,BARK,OAK,40)
	if h>5.0:
		hoop(p+UP*3.36,r*1.026,0.26,0.34,ROCK,STONE)
		for j in 10:
			var u := radial(j*TAU/10.0+angle)
			var tangent := UP.cross(u)
			var a := p+u*r+UP*(h-2.46)
			var s := a+UP*0.62
			block(s,tangent*0.465,UP*0.63,u*0.084,SHADOW,OAK)
			block(s,tangent*0.345,UP*0.492,u*0.092,LIT,GLOW)
			beam(s-tangent*0.375+u*0.11,s+tangent*0.375+u*0.11,0.044,0.059,WOOD)
			rod(a+u*0.11,a+UP*1.23+u*0.11,0.031,0.031,BARK,OAK)
	for j in 12:
		var a := radial(angle+TAU*(j+0.5)/12)
		rod(deck+a*r*0.96-UP*1.26,deck+a*r*1.174-UP*0.17,0.142,0.158,WOOD,OAK)
		rod(deck+a*r*0.74,deck+a*r*0.74+UP*r*0.23,0.126,0.133,INK,IRON)
	var wok_r := r*1.16
	var bowl := deck+UP*(r*0.17)
	wok(bowl,wok_r,angle)
	pot(deck,r*0.61,0.27,LIT,COAL)
	var bottom := bowl+UP*(wok_r*0.46)
	var height := r*(0.48 if index%3==0 else 0.57)
	var radius := r*(0.95 if index%2 else 0.91)
	for j in count:
		_tier(bottom+UP*height*j,radius*(1.0-0.006*j),height,j,angle,raised)
	_cover(bottom+UP*height*count,radius*0.978)
	var rear := p-radial(angle+0.25)*r*1.04+UP*(h-0.13)
	chimney(rear,r*0.113,r*1.94)
	# 从出笼缝放出一股侧汽，避免整个城的气流只有竖直烟柱。
	plume(bottom+radial(angle+0.7)*radius+UP*height*1.04,r*0.27,5.4,6)
	if index in [0,1,2,3,4,6]:
		var axis := radial(angle+(1.16 if index%2 else -1.05))
		_crane(deck,axis,r)

func basket(p: Vector3,r: float,h: float) -> void:
	lathe(p,[[0,0],[r*0.69,0,0.5],[r*0.8,0.15*h],[r,h*0.94],[r,h],
		[r*0.89,h],[r*0.77,h*0.66,0.41],[0,h*0.61,0.27]],BAMBOO,BRAID,14)
	for knot in [[0.77,0.1],[1.024,0.93]]:
		hoop(p+UP*h*float(knot[1]),r*knot[0],r*0.074,h*0.104,WOOD,CANE,14)
	for i in 6:
		var v := radial(TAU*i/6)
		rod(p+v*r*0.746+UP*h*0.11,p+v*r+UP*h*0.99,r*0.048,r*0.034,MAPLE,CANE,4)

func _crane(p: Vector3,u: Vector3,r: float) -> void:
	var x := UP.cross(u)
	var foot := p+u*(1.13*r)
	var head := foot+UP*r*1.51
	var arm := head+u*r*0.85
	rod(foot-UP*0.67,head+UP*0.72,0.181,0.138,BARK,OAK,9,true)
	rod(head-u*0.55,arm+u*0.26,0.188,0.131,WOOD,OAK,8,true)
	rod(head-UP*2.12,head+u*1.9,0.14,0.123,WOOD,OAK,8,true)
	for j in 4:
		hoop(head+UP*(0.105*j-0.12),0.224,0.051,0.09,TWINE,CORD,8)
	rod(arm-x*0.15,arm+x*0.15,0.267,0.267,TIN,IRON,10,true)
	var anchor := arm-UP*r*0.68
	rod(arm,anchor,0.054,0.054,TWINE,CORD,6)
	var base := anchor-UP*1.81
	basket(base,0.59,0.91)
	for j in 3:
		rod(anchor,base+UP*0.79+radial(j*TAU/3.0)*0.59,0.033,0.031,TWINE,CORD,5)
