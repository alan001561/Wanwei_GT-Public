extends "craft.gd"

func streets() -> void:
	for court in P.COURTS:
		_court(court)
	for edge in P.BORDERS:
		_parapet(edge[0],edge[1])
	for k in P.SPANS.size():
		_walkway(k)
	for u in [-41.0,-25.0]:
		_paifang(Vector3(u,-(u+22.0)*P.LANDING.y/25,0),PI/2,1.98,3.93)
	_paifang(Vector3(0,3,-20),0,1.94,4.6)
	_paifang(Vector3(-26,9,-51),-PI/2,1.79,4.85)
	_moon_gate()

func _court(c: Array) -> void:
	var x0: float = c[0]
	var z0: float = c[1]
	var x1: float = c[2]
	var z1: float = c[3]
	var h: float = c[4]
	var mid := Vector3((x0+x1)*0.5,h,(z0+z1)*0.5)
	var depth := h+7.0
	var w := (x1-x0)*0.5
	var d := (z1-z0)*0.5
	block(mid-UP*(depth*0.5+0.064),X*(w-0.06),UP*(depth*0.5),Z*(d-0.06),MORTAR,STONE)
	var rows := ceili(d*2.0/0.78)
	var dz := d*2/rows
	for j in rows:
		var z := z0+dz*(j+0.5)
		var x := x0
		while x < x1-0.02:
			var length_m := rng.randf_range(1.08,1.92)
			if x==x0 and j%2:
				length_m = 0.58
			if x+length_m>x1-0.47:
				length_m = x1-x
			var p := Vector3(x+length_m*0.5,h-0.059,z)
			var warm := tint(Color("#b49578"),0.18)
			var shade := 1.0
			for tower in P.TOWERS:
				shade = minf(shade,lerpf(0.46,1.0,smoothstep(0,2.9,p.distance_to(tower[0])-tower[1])))
			for obj in [P.HOUSE,P.PIT]:
				var r := 4.35 if obj==P.HOUSE else 1.6
				shade = minf(shade,lerpf(0.55,1.0,smoothstep(0,2.0,absf(p.distance_to(obj)-r))))
			for rack in P.RACKS:
				shade = minf(shade,lerpf(0.67,1.0,smoothstep(0.2,1.64,p.distance_to(rack[0]))))
			for stall in P.STALLS:
				var local := (p-Vector3(stall[0])).rotated(UP,-float(stall[1]))
				if absf(local.y)<0.1:
					shade = minf(shade,lerpf(0.59,1.0,smoothstep(0.0,1.58,Vector2(maxf(0.0,absf(local.x)-1.68),local.z).length())))
			var rim := minf(minf(z-z0,z1-z),minf(p.x-x0,x1-p.x))
			if rim<0.71:
				warm = tint(Color("#887562"))
			if h==0.0:
				shade *= lerpf(0.84,1.0,smoothstep(0.0,2.7,absf(z)))
			block(p,X*(length_m*0.5-0.009),UP*0.059,Z*(dz*0.5-0.009),warm.darkened(1-shade),STONE,rng.randf_range(0.016,0.035),false)
			x+=length_m
	for line in [[Vector3(x0,h,z0),Vector3(x1,h,z0)],[Vector3(x1,h,z0),Vector3(x1,h,z1)],
			[Vector3(x1,h,z1),Vector3(x0,h,z1)],[Vector3(x0,h,z1),Vector3(x0,h,z0)]]:
		var a: Vector3 = line[0]
		var b: Vector3 = line[1]
		var side := (b-a).normalized()
		var outward := side.cross(UP)*-1.0
		var run := a.distance_to(b)
		var amount := ceili(run/1.76)
		var l := run/amount
		for j in ceili(depth/0.83):
			for i in amount:
				var pos := a+side*((i+0.5)*l)-UP*(0.475+j*0.83)
				var face := pos+outward*rng.randf_range(0.02,0.074)
				var width := side*(l*0.5-0.015)
				var dy := UP*0.401
				var color := tint(ROCK.darkened(0.11+0.14*float(j%2)),0.21)
				if j==0 or j==4:
					block(pos,side*(l*0.5-0.02),UP*0.406,-outward*0.174,tint(ROCK),STONE,0.04)
				else:
					g.panel(face+width-dy,face-width-dy,face-width+dy,face+width+dy,color,STONE,0.82)
					for q in [face+width,face-width]:
						g.panel(q-dy,q+dy,q+dy-outward*0.16,q-dy-outward*0.16,MORTAR,STONE)
		for i in range(0,amount+1,3):
			var foot := a+side*l*i
			block(foot-UP*(depth/2+0.27),side*0.43,UP*(depth/2),-outward*0.38,tint(ROCK.darkened(0.2)),STONE,0.06)
			beam(foot-UP*0.37-side*0.55,foot-UP*0.37+side*0.55,0.91,0.32,PALE,STONE,0.045)

func lantern(p: Vector3,h := 0.69) -> void:
	var r := h*0.36
	lathe(p,[[0,-h*0.47],[r*0.68,-h*0.4],[r,-h*0.29],[r,h*0.29],[r*0.68,h*0.4],[0,h*0.47]],LIT,GLOW,10)
	for sign_y in [-1.0,1.0]:
		pot(p+UP*(h*0.43*sign_y-0.046),r*0.73,0.092,BARK,OAK,9)
	var save := g
	g = fine
	for j in 6:
		var p1 := p+radial(j*TAU/6)*r
		rod(p1-UP*h*0.295,p1+UP*h*0.295,0.013,0.013,RED,FABRIC,4)
	rod(p-UP*h*0.5,p-UP*h*0.88,0.029,0.066,RED,FABRIC,5)
	hoop(p-UP*h*0.59,0.053,0.018,0.043,GOLD,BRASS,8)
	g = save

func _parapet(a: Vector3,b: Vector3) -> void:
	var count := ceili(a.distance_to(b)/3.6)
	for j in count+1:
		var p := a.lerp(b,float(j)/count)
		rod(p-UP*0.22,p+UP*1.23,0.156,0.126,WOOD,OAK,8,true)
		hoop(p+UP*1.12,0.17,0.038,0.16,COPPER,BRASS,8)
		if j%3==1 and not (absf(p.z+44.0)<0.01 and p.y>8):
			lantern(p+UP*1.52,0.54)
		if j:
			var q := a.lerp(b,float(j-1)/count)
			beam(q+UP*0.94,p+UP*0.94,0.15,0.14,WOOD,OAK,0.019)
			beam(q+UP*0.18,p+UP*0.18,0.17,0.16,BARK)
			g = fine
			rope(q+UP*0.72,p+UP*0.72,0.16,0.033,TWINE,5)
			g = main

func _walkway(k: int) -> void:
	var span: Array = P.SPANS[k]
	var cross := P.flank(span)
	var w: float = span[2]
	var n: int = span[4]
	var end: Vector3 = span[1]
	var start: Vector3 = span[0]
	var direction := (end-start).normalized()
	var suspend := k>=3
	for j in n:
		var p := P.spine(span,float(j)/n)
		var q := P.spine(span,float(j+1)/n)
		var normal := cross.cross((q-p).normalized())
		var center := (p+q)*0.5
		var depth := (q-p)*0.478
		var plank := cross*(w+rng.randf_range(0.035,0.135))
		var color := tint(MAPLE if j%3 else WOOD,0.16)
		block(center-normal*0.093,plank,normal*0.093,-depth,color,OAK,0.017)
		if k==0:
			continue
		for side in [-1.0,1.0]:
			var a: Vector3 = p+cross*w*side
			var b: Vector3 = q+cross*w*side
			var left: Vector3 = a-cross*0.32*side
			var right: Vector3 = b-cross*0.32*side
			rod(left-UP*0.27,right-UP*0.27,0.143,0.143,BARK,OAK,7)
			if j%4==0 and side<0:
				beam(p-cross*(w+0.31)-UP*0.28,p+cross*(w+0.31)-UP*0.28,0.21,0.2,BARK)
			g = fine
			pot(center+cross*side*(w-0.31),0.048,0.013,TIN,IRON,6)
			g = main
	var stride := ceili(float(n)/6)
	if k==0:
		return
	for side in [-1.0,1.0]:
		var prev := Vector3.ZERO
		var prev_top := Vector3.ZERO
		for j in stride+1:
			var t := float(j)/stride
			var a: Vector3 = P.spine(span,t)+cross*w*side
			var high := a+UP*(1.27+pow(2.0*t-1.0,2)*2.34) if suspend else a+UP*1.15
			var head := a+UP*(1.28 if j>0 and j<stride else 1.58)
			if suspend and (j==0 or j==stride):
				head = high+UP*0.27
				var base: Vector3 = Vector3(a.x,-6.4,a.z)-cross*(0.16*side)
				rod(base,a-UP*0.09,0.38,0.23,BARK,OAK,8)
				rod(base.lerp(a,0.7),a+direction*(2.4 if j==0 else -2.4)-UP*0.37,0.17,0.145,WOOD,OAK)
			rod(a-UP*0.56,head,0.121,0.102,WOOD,OAK,8,true)
			hoop(head-UP*0.13,0.144,0.031,0.147,GOLD,BRASS,8)
			if j%3==1:
				lantern(a+UP*1.57,0.58)
			if j:
				rope(prev+UP*1.0,a+UP*1.0,0.11,0.057,TWINE,6)
				rope(prev+UP*0.54,a+UP*0.54,0.11,0.038,TWINE,5)
				if suspend:
					rope(prev_top,high,0.05,0.085,MAPLE,5)
					rod(a-UP*0.24,high,0.032,0.032,TWINE,CORD,5)
					g = fine
					for m in [0.25,0.5,0.75]:
						var q := prev.lerp(a,m)
						rod(q-UP*0.24,prev_top.lerp(high,m)-UP*0.035,0.021,0.021,TWINE,CORD,5)
					g = main
			g = fine
			for u in [0.89,0.97,1.05,-0.21,-0.31]:
				hoop(a+UP*u,0.148,0.03,0.069,TWINE,CORD,7)
			g = main
			prev = a
			prev_top = high
	if k==1 or k==2:
		var stations := [0.24,0.48,0.72,0.88] if k==1 else [0.33,0.66]
		for t in stations:
			for side in [-1.0,1.0]:
				var p: Vector3 = P.spine(span,t)+cross*(w-0.16)*side
				var base := Vector3(p.x,-6.4,p.z)
				rod(base,p-UP*0.23,0.31,0.19,BARK,OAK)
				for j in [-1,1]:
					rod(p-UP*1.72,p+direction*1.38*j-UP*0.32,0.115,0.112,WOOD,OAK)

func _paifang(p: Vector3,ang: float,half: float,h: float) -> void:
	var z := radial(ang)
	var x := UP.cross(z)
	var ridge := p+UP*h
	for side in [-1.0,1.0]:
		var foot: Vector3 = p+x*side*half
		rod(foot-UP*0.36,foot+UP*(h+0.85),0.22,0.15,WOOD,OAK,10,true)
		pot(foot,0.28,0.43,INK,IRON)
		for y in [0.46,h*0.77,h+0.54]:
			hoop(foot+UP*y,0.236,0.05,0.17,COPPER,BRASS,10)
		rod(foot+UP*(h-1.17),ridge+x*(half-1.02)*side,0.123,0.096,BARK,OAK)
		var lamp: Vector3 = foot+UP*(h-0.72)-x*side*0.44+z*0.37
		rod(lamp,lamp+UP*0.7,0.024,0.024,TWINE,CORD)
		lantern(lamp,0.9)
	for f in [-1.0,1.0]:
		beam(ridge+z*0.23*f-x*(half+0.69),ridge+z*0.23*f+x*(half+0.69),0.21,0.26,BARK,OAK,0.024)
		for j in range(-9,10):
			var a: Vector3 = ridge+x*(j*0.315)+UP*(0.61+0.3*pow(j/9.0,4))
			var b: Vector3 = a+z*0.83*f-UP*0.39
			beam(a,b,0.334,0.13,tint(TILE),JADE)
			rod(a+x*0.154,b+x*0.154,0.058,0.068,TILE.lightened(0.15),JADE,5,true)
	rod(ridge-X.rotated(UP,ang)*(half+1.03)+UP*0.77,ridge+x*(half+1.03)+UP*0.77,0.135,0.135,TILE,JADE)
	loop_handle(ridge+UP*0.78,x*0.59,UP*0.58,0.091,COPPER)
	beam(ridge-x*1.59-UP*0.27,ridge+x*1.59-UP*0.27,0.16,0.11,COPPER,BRASS)
	for j in range(-2,3):
		var c := ridge+x*j*0.52-UP*0.34
		g.panel(c+x*0.24-UP*0.54,c-x*0.24-UP*0.54,c-x*0.24,c+x*0.24,RED if j%2 else TILE,FABRIC)
		g.panel(c+x*0.24-UP*0.51+z*0.014,c-x*0.24-UP*0.51+z*0.014,c-x*0.24-UP*0.46+z*0.014,c+x*0.24-UP*0.46+z*0.014,GOLD,FABRIC)

func _moon_gate() -> void:
	var p := Vector3(0,7,-49)
	arch(p,0.0,2.42,0.72,1.53,2.64,15)
	for side in [-1.0,1.0]:
		for j in 8:
			var center: Vector3 = p+X*(side*4.08)+UP*(j+0.5)*0.63
			block(center,X*0.97,UP*0.304,Z*0.65,tint(ROCK),STONE,0.04)
		for j in 3:
			var a: Vector3 = p+X*(side*(3.35+j*0.62))+UP*5.17
			block(a,X*0.23,UP*0.24,Z*0.59,ROCK,STONE,0.03)
		lantern(p+X*(3.21*side)+UP*3.1+Z*0.95,1.2)
	for j in range(-4,5):
		var a := p+X*j*0.62+UP*5.78
		block(a,X*0.305,UP*0.195,Z*0.62,tint(ROCK),STONE,0.025)
	beam(p+UP*6.13-X*3.53,p+UP*6.13+X*3.53,1.87,0.35,WOOD,OAK,0.045)
	loop_handle(p+UP*6.2,X*1.42,UP*1.18,0.18,COPPER)
