extends "crafts.gd"

func crossing(way: Path) -> void:
	for k in way.strips.size():
		var rows := way.strips[k]
		for j in range(1,rows.size()):
			var q: PackedVector3Array = rows[j-1]
			var r: PackedVector3Array = rows[j]
			_boards(q,r,j,k)
			if k == 0 and j == 1:
				continue
			for side in 2:
				var a := q[side]
				var b := r[side]
				_rail(a,b,k == 2)
				var delta := (a-b).length()
				if delta > 3.0:
					_post(a.lerp(b,0.5),false)
				_post(a,true)
				if j == rows.size()-1:
					_post(b,true)
				if k == 0:
					if j == 3:
						_beacon(a,(a-q[1-side]).normalized(),false)
				elif (j%3 == 2 and side == ((j/3)%2)) and not (k == 1 and j == 5):
					_beacon(a,(a-q[1-side]).normalized(),k == 2)
			if k == 0 or j%3 == 1:
				timber.stem(q[0]-U*0.34,q[1]-U*0.34,0.17,0.17,BARK,PEACH,6)
			if (k == 0 and j in [2,5]) or (k == 1 and j in [2,5]) or (k == 2 and j==8):
				for f in [0.13,0.87]:
					var top := q[0].lerp(q[1],f)-U*0.20
					timber.stem(Vector3(top.x,-1.2,top.z),top,0.27,0.22,INK,CINNAMON,8)
					timber.stem(top-U*0.39,top-U*0.28,0.30,0.28,BLUE,BRASS,8)
		if k:
			_moon_arch(rows,4 if k==1 else 0,rows.size()-1)
	_platform(Path.HUB,Path.HUB_HALF)
	_platform(Path.TEA,Path.TEA_HALF)
	# Octagon openings align exactly with the two bridge ends and entry.
	var fence_posts := {}
	for rail: Vector4 in way.edge.slice(way.platform_start):
		var tea := rail.w < 9961
		var y := Path.TEA.y if tea else Path.HUB.y
		var a := Vector3(rail.x,y,rail.y)
		var b := Vector3(rail.z,y,rail.w)
		_rail(a,b,false)
		if (a-b).length() > 2.0:
			for end: Vector3 in [a,b]:
				var key := end.snapped(Vector3.ONE*0.01)
				if not fence_posts.has(key):
					_post(end,true)
					fence_posts[key] = true
			_post((a+b)*0.5,false)
	_pavilion(way)

func _boards(a: PackedVector3Array, b: PackedVector3Array, j: int, k: int) -> void:
	var count := ceili((a[0]+a[1]-b[0]-b[1]).length()/0.80)
	var lintel := U*0.23
	timber.quad(a[0]-lintel,a[1]-lintel,b[1]-lintel,b[0]-lintel,INK,BARK)
	for i in count:
		var x := float(i)/count
		var z := (i+0.97)/count
		var l := a[0].lerp(b[0],x)
		var r := a[1].lerp(b[1],x)
		var m := a[0].lerp(b[0],z)
		var n := a[1].lerp(b[1],z)
		var hue := CINNAMON.lerp(PEACH,rng.randf_range(0.44,1.0))
		timber.quad(l,r,n,m,hue.darkened(0.19),hue)
		timber.quad(m,n,n-lintel,m-lintel,hue.darkened(0.31),BARK)
		var grain := (m-l)*rng.randf_range(0.17,0.65)+U*0.009
		var start := l.lerp(r,rng.randf_range(0.04,0.44))+grain
		var end := l.lerp(r,rng.randf_range(0.56,0.96))+grain
		detail.tri(start,start+(m-l)*0.055,end,hue,hue.darkened(0.26),hue)
		if i == 0 and (k != 0 or j > 1):
			var c := (l+r)*0.5+U*0.021
			var d := (r-l).normalized()
			var e := (n-r).normalized()
			lanterns.quad(c-d*0.175,c-e*0.083,c+d*0.175,c+e*0.083,BLUE if k == 2 else CINNAMON,LIGHT)
	for side in 2:
		var p := a[side]
		var q := b[side]
		timber.quad(p,q,q-lintel,p-lintel,PEACH,BARK)
		timber.stem(p-lintel,q-lintel,0.137,0.137,BLUE,INK)

func _rail(a: Vector3, b: Vector3, cool: bool) -> void:
	var tint := BLUE if cool else CINNAMON
	timber.stem(a+U*0.93,b+U*0.93,0.084,0.084,tint,PEACH,8)
	timber.stem(a+U*0.26,b+U*0.26,0.06,0.06,BARK,tint,5)
	var n := maxi(1, roundi(a.distance_to(b)/0.82))
	for i in n:
		var l := a.lerp(b,(i+0.08)/n)+U*0.29
		var r := a.lerp(b,(i+0.92)/n)+U*0.29
		var tip := (l+r)*0.5+U*0.6
		detail.stem(l,tip,0.032,0.032,tint,BRASS,4)
		detail.stem(r,tip,0.032,0.032,tint,BRASS,4)

func _post(p: Vector3, crown: bool) -> void:
	var r := 0.122 if crown else 0.065
	var h := 1.12 if crown else 0.93
	timber.stem(p-U*0.19,p+U*h,r,r*0.84,BARK,CINNAMON,6)
	if crown:
		timber.stem(p+U*1.01,p+U*h,0.147,0.145,INK,BRASS,6)
		timber.stem(p+U*h,p+U*1.26,0.145,0,BRASS,CREAM,6)

func _beacon(p: Vector3, out: Vector3, cool: bool) -> void:
	var h := p + U*2.82
	var hook := h + out*0.73 + U*0.11
	timber.stem(p + U*1.08,h+U*0.1,0.084,0.066,CINNAMON,BARK)
	timber.stem(h-out*0.15,hook+out*0.13,0.073,0.056,BARK,BRASS)
	timber.stem(h-U*0.50,hook-out*0.16,0.056,0.043,BARK,PEACH,4)
	lantern(hook,0.86,cool)

func _moon_arch(rows: Array, first: int, last: int) -> void:
	for s in 2:
		var prev := Vector3.ZERO
		for j in range(first,last+1):
			var t := float(j-first)/(last-first)
			var joint: Vector3 = rows[j][s]
			var foot := joint
			foot.y = lerpf(0.41,joint.y-0.63,pow(sin(PI*t),0.64))
			if j > first:
				timber.stem(prev,foot,0.23,0.23,BARK,CINNAMON,8)
				timber.stem(prev-U*0.2,foot-U*0.2,0.067,0.067,PEACH,BRASS)
				var anchor: Vector3 = rows[j-1][s]-U*0.25
				timber.stem(anchor,foot,0.10,0.10,CINNAMON,BARK,5)
				timber.stem(prev,anchor,0.11,0.11,BARK,PEACH,5)
			if j == first or j == last:
				rocks.lathe(foot,[Vector2(0.87,-1.6),Vector2(0.82,0.97),Vector2(0.58,1.17),Vector2(0,1.19)],
					[INK,BLUE,JADE,INK],8)
			prev = foot

func _platform(p: Vector3, half: float) -> void:
	var radius := half / cos(PI/8)
	timber.lathe(p,[Vector2(radius*0.68,-5.1),Vector2(radius*0.85,-0.97),
		Vector2(radius,-0.60),Vector2(radius,-0.41),Vector2(radius*0.97,-0.32),
		Vector2(radius,-0.24),Vector2(radius,0.0)],[INK,BLUE,INK,BRASS,BARK,CINNAMON,PEACH],
		8,Vector3.ONE,PI/8)
	for j in 8:
		var a := ring(j*PI/4-PI/8)
		var b := ring(j*PI/4+PI/8)
		if p == Path.TEA:
			var bottom := p-U*2.97
			var low := bottom+a*radius*0.781
			var high := p+a*radius*0.856-U*0.98
			timber.stem(low,high,0.185,0.145,INK,CINNAMON,8)
			timber.stem(high,high+a*radius*0.15+U*0.48,0.159,0.193,CINNAMON,BRASS)
			for s in 7:
				var d := a.lerp(b,(s+0.5)/7.0)
				var cross := (b-a).normalized()*0.24
				var lower := bottom+d*radius*0.803+U*0.39
				var mid := p+d*radius*0.842-U*1.79
				var top := p+d*radius*0.866-U*1.14
				detail.quad(lower,mid+cross,top,mid-cross,BLUE,JADE)
				lanterns.tri(top,mid+cross*0.3,mid-cross*0.3,BRASS,BLUE,BLUE)
		for i in 10:
			var inner := radius*i/10
			var outer := radius*(i+1)/10
			var shade := Color("e7b576").lerp(Color("af643e"),0.13+0.18*((i+j)%3))
			if i in [2,8]:
				shade = BLUE.lightened(0.05*j)
			timber.quad(p+a*inner,p+b*inner,p+b*outer,p+a*outer,shade.darkened(0.18),shade)
			detail.stem(p+a*outer,p+b*outer,0.014,0.014,BARK,BRASS,4)
		var mid := p+U*0.014
		var d := ring(PI*j/4)
		var cross := U.cross(d)
		var belly := mid+d*0.57
		enamel.quad(mid,belly-cross*0.21,mid+d*1.22,belly+cross*0.21,BLUE,BRASS)

func _pavilion(way: Path) -> void:
	var c := Path.TEA
	var rim := c+U*5.16
	for i in 8:
		var a := way.piers[i]
		var b := way.piers[(i+1)%8]
		var d := (a-c).normalized()
		var top := a+U*5.03
		timber.lathe(a,[Vector2(0.49,0),Vector2(0.46,0.4),Vector2(0.32,0.53),Vector2(0.26,0.63),
			Vector2(0.225,4.18),Vector2(0.34,4.36),Vector2(0.47,4.51),Vector2(0.47,5.2)],
			[INK,BLUE,BRASS,CINNAMON,VERMILION,BRASS,BLUE,BARK],10)
		timber.stem(top,b+U*5.03,0.28,0.28,INK,CINNAMON,8)
		timber.stem(top-U*0.37,b+U*4.66,0.102,0.102,PEACH,BRASS)
		timber.stem(top-U*0.93,top+d*1.35,0.16,0.17,BARK,PEACH)
		timber.stem(top-d*0.61,top+d*2.34+U*0.63,0.19,0.15,BLUE,BRASS)
		timber.stem(top,rim+U*1.1,0.16,0.09,BARK,PEACH)
		lantern(top+d*1.93+U*0.50,1.32)
	lantern(rim+U*0.83,1.58)
	_roof(rim)

func _tile(rim: Vector3, t: float, s: float) -> Vector3:
	# Eight lifted corners, with a second scallop tucked inside each sweep.
	var flower := 0.5-0.5*cos(8.0*t)
	var eave := pow(flower,2.4)
	var radius := lerpf(0.99,6.64+0.92*eave,s)
	var height := 3.41*pow(1.0-s,1.57) + (0.18*flower+0.69*eave)*s*s
	return rim+ring(t)*radius + U*(height+0.057*sin(24*t)*s)

func _roof(rim: Vector3) -> void:
	for j in 64:
		var t := TAU*j/64
		var v := TAU*(j+1)/64
		for k in 6:
			var a := _tile(rim,t,k/6.0)
			var b := _tile(rim,v,k/6.0)
			var c := _tile(rim,v,(k+1)/6.0)
			var d := _tile(rim,t,(k+1)/6.0)
			var hue := BRASS.lerp(CREAM,0.24+0.18*(j%3))
			enamel.quad(a,b,c,d,hue,hue.darkened(0.095))
			timber.quad(d-U*0.21,c-U*0.21,b-U*0.21,a-U*0.21,
				BARK.lerp(CINNAMON,0.19*(j%4)),PEACH)
			if j%8 == 4:
				enamel.stem(a,d,0.153,0.148,CINNAMON,BRASS)
				timber.stem(a-U*0.29,d-U*0.29,0.11,0.14,BLUE,JADE)
			elif j%2 == 0:
				detail.stem(a,d,0.048,0.05,BRASS,CREAM,4)
			if k == 5:
				timber.quad(d,c,c-U*0.32,d-U*0.32,BRASS,BLUE)
				enamel.stem(d,c,0.119,0.119,CINNAMON,CREAM)
				lanterns.stem(d-U*0.30,c-U*0.30,0.035,0.035,CINNAMON,LIGHT,4)
				if j%8 == 4:
					var cap := d+ring(t)*0.53+U*0.68
					enamel.stem(d,cap,0.19,0.063,VERMILION,BRASS)
					enamel.stem(cap,cap+ring(t)*0.15+U*0.37,0.081,0,BRASS,CREAM)
	timber.lathe(rim,[Vector2(0,0.66),Vector2(1.34,0.73),Vector2(1.57,0.92),Vector2(1.43,1.17),
		Vector2(0.89,1.95),Vector2(1,3.5),Vector2(0,3.5)],[CREAM,BRASS,BLUE,BRASS,INK,BARK,CREAM],16)
	for j in 16:
		var a := ring(TAU*j/16)
		var b := U.cross(a)
		var belly := rim+a*0.68+U*0.55
		lanterns.quad(rim+U*0.68,belly-b*0.14,rim+a*1.26+U*0.71,belly+b*0.14,PEACH,LIGHT)
