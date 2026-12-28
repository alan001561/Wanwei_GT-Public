extends RefCounted

const L = preload("22_loft.gd")
const R = preload("22_routes.gd")
const B = preload("22_walkway.gd")
const C = preload("22_craft.gd")
var book: C
var walk: B
var root: Node3D
var tableware: Node3D
var tray: Node3D
var bell: Node3D
var signs: Array = []
var wharf: Node3D
var hull: Node3D
var birds: Array = []
var rng := RandomNumberGenerator.new()

func _init(parent: Node3D, stock: C, graph: B) -> void:
	root = parent
	book = stock
	walk = graph
	rng.seed = 22516
	wharf = Node3D.new()
	wharf.name = "22_栈街"
	root.add_child(wharf)
	for i in 2:
		_bridge(i*62.0)
	_stages()
	_steps()
	_stores()
	_courtyard()
	_river()
	walk.commit(root,"双桥仓楼")

func _rail(g: L, a: Vector3, b: Vector3, gap := 3.0, top := 1.18) -> void:
	var count := maxi(1,ceili(a.distance_to(b)/gap))
	for i in range(count+1):
		var p := a.lerp(b,float(i)/count)
		g.beam(p-Vector3.UP*.12,p+Vector3.UP*(top+.08),.152,.152,L.DEEP)
		g.cable(p+Vector3.UP*(top+.04),p+Vector3.UP*(top+.14),.122,L.BRONZE,6,true,.069)
	g.beam(a+Vector3.UP*top,b+Vector3.UP*top,.15,.105,L.ELM,true)
	g.cable(a+Vector3.UP*.58,b+Vector3.UP*.58,.043,L.ROPE,6)
	walk.wall(a,b,top+.12,.076)

func _bridge(z: float) -> void:
	var g := L.new()
	var detail := L.new()
	var second := z>1
	var width := 3.65 if second else 4.1
	var id := "22_bellarch/南索" if second else "22_bellarch/听驳"
	for i in 108:
		var x := 10+i*.5
		var a := Vector3(x,R.bridge_y(x),z)
		var b := Vector3(x+.5,R.bridge_y(x+.5),z)
		var w := Vector3.BACK*width
		walk.quad(a-w,b-w,b+w,a+w,id)
		var p := (a+b)*.5-Vector3.UP*.101
		var tone := [L.DEEP,L.ELM,L.WORN,L.ELM,L.ELM,L.DEEP][rng.randi_range(0,5)] as Color
		g.beam(p-w,p+w,.497,.202,tone,true)
		for s in [-1,1]:
			var side: Vector3 = Vector3.BACK*s*(width-.205)
			if i%2==0:
				var pin := p+side+Vector3.UP*.101
				detail.cable(pin,pin+Vector3.UP*.025,.051,L.BRONZE,7,true)
			if i%6==0:
				var top := Vector3(x+3,R.bridge_y(x+3),z)
				_rail(g,a+side,top+side,3.1,1.15)
				var low := a+side-Vector3.UP*.42
				g.cable(low,top+side-Vector3.UP*.42,.231,L.DARK,10)
				g.beam(low-side*.7,top+side*.3,.20,.34,L.DEEP)
				var sag := 11.3-8.82*sin(PI*(x-10)/54.0)
				var sag_next := 11.3-8.82*sin(PI*(x-7)/54.0)
				var h := Vector3(x,sag,z+side.z)
				var k := Vector3(x+3,sag_next,z+side.z)
				g.cable(h,k,.196,L.BRONZE,10)
				g.cable(h+Vector3.UP*.27,k+Vector3.UP*.27,.094,L.MOSS)
				g.cable(low,h,.078,L.BRONZE,7)
				g.cable(h-Vector3.UP*.19,h+Vector3.UP*.315,.145,L.DARK,8,true)
				if i%18==0:
					book.mount(wharf,"双扣绳结",low+Vector3.UP*.76,.57,PI if s<0 else 0.0,38,true)
				if i%36==18:
					book.lantern(wharf,a+side+Vector3.UP*2.62,.79,true)
					g.beam(a+side,a+side+Vector3.UP*2.65,.125,.125,L.DEEP)
	for side in [-1,1]:
		var edge: float = z+(width-.205)*side
		for x in [10.0,64.0]:
			var c := Vector3(x,0,edge)
			g.beam(c-Vector3.UP*2.4,c+Vector3.UP*12.13,.86,.72,L.CIN,true)
			walk.solid(c.x,c.z,0,.86,.72,12.13)
			for height in [.0,1.06,8.6,10.6,11.83]:
				var foot: Vector3 = c+Vector3.UP*height
				g.cable(foot,foot+Vector3.UP*.29,.626,L.BRONZE,8,true,.554)
			g.cable(c+Vector3.UP*12.13,c+Vector3.UP*13.01,.42,L.MOSS,8,true,.08)
			var sign_x := -1 if x==10 else 1
			# 两岸街口错列。西首避开出生坪和回桌纵街，东南跨过往南的斜向岔口。
			var run := 7.86
			if not second and x==10:
				run = 6.95
			if second and x==64:
				run = 11.17
			var anchor := c+Vector3.RIGHT*sign_x*run
			if not second and x==10:
				anchor.z += side*1.02
			g.cable(c+Vector3.UP*11.43,anchor,.19,L.BRONZE,9)
			var anchor_foot := anchor-Vector3.UP*.21
			g.beam(anchor_foot-Vector3.BACK*.64,anchor_foot+Vector3.BACK*.64,.78,.32,L.MOSS,true)
			g.cable(anchor-Vector3.UP*.48,anchor+Vector3.UP*.087,.326,L.BRONZE,8,true)
			g.beam(anchor-Vector3.UP*.67,c-Vector3.UP*.67,.39,.46,L.DEEP,true)
			g.beam(anchor-Vector3.UP*.33,anchor+Vector3.UP*.61,.56,.5,L.DEEP,true)
			walk.solid(anchor.x,anchor.z,0,.56,.5,.61)
			g.beam(c+Vector3.UP*6.71,c+Vector3.UP*9.46-Vector3.BACK*side*2.59,.35,.23,L.MOSS,true)
	for x in [10.0,64.0]:
		var c := Vector3(x,9.55,z)
		g.beam(c-Vector3.BACK*(width+1.29),c+Vector3.BACK*(width+1.29),.62,.58,L.DEEP,true)
		g.beam(c+Vector3.UP-Vector3.BACK*(width+.83),c+Vector3.UP+Vector3.BACK*(width+.83),.55,.33,L.CIN,true)
		g.cable(c+Vector3.UP*1.28-Vector3.BACK*(width+.92),c+Vector3.UP*1.28+Vector3.BACK*(width+.92),.069,L.GOLD)
		var chime := book.mount(wharf,"余音铃",c-Vector3.UP*.22,2.06,PI*.5,155)
		if x==10 and not second:
			bell = chime
		for side in [-1,1]:
			book.lantern(wharf,c+Vector3.BACK*side*(width+.79)-Vector3.UP*.32,1.58)
	g.place(wharf,book.mat,"归驳索" if second else "听驳索",600)
	book.detail.append(detail.place(wharf,book.mat,"索桥铆钉"+str(int(z)),55))

func _deck(g: L, x0: float, x1: float, z0: float, z1: float, y: float) -> void:
	walk.rect(x0,x1,z0,z1,y)
	var planks := ceili((z1-z0)/.62)
	var width := (z1-z0)/planks
	var up := Vector3.UP
	for i in planks:
		var z := z0+width*i
		var start := x0
		while start<x1-.0001:
			var end := minf(x1,start+rng.randf_range(6.4,12.7))
			if x1-end<1.5:
				end = x1
			var c := L.ELM.lerp(L.WORN,rng.randf_range(.0,.51)).lerp(L.DEEP,rng.randf_range(.02,.43))
			var a := Vector3(start,y,z)
			var b := Vector3(end,y,z)
			g.quad(a,b,b+Vector3.BACK*width,a+Vector3.BACK*width,c,up)
			g.quad(a+up*.001,b+up*.001,b+up*.001+Vector3.BACK*.019,a+up*.001+Vector3.BACK*.019,L.DEEP,up)
			g.quad(b+up*.001,b+up*.001+Vector3.BACK*width,b+up*.001+Vector3.BACK*width-Vector3.RIGHT*.018,b+up*.001-Vector3.RIGHT*.018,L.DEEP,up)
			start = end
	g.quad(Vector3(x0,y-.28,z0),Vector3(x1,y-.28,z0),Vector3(x1,y-.28,z1),Vector3(x0,y-.28,z1),L.DEEP,-up)
	for z in [z0+.16,z1-.16]:
		g.beam(Vector3(x0,y-.27,z),Vector3(x1,y-.27,z),.32,.532,L.DEEP)
	for x in [x0+.16,x1-.16]:
		g.beam(Vector3(x,y-.21,z0),Vector3(x,y-.21,z1),.32,.42,L.DEEP)
	var n := ceili((x1-x0)/4.0)
	for i in range(1,n):
		var x := lerpf(x0,x1,float(i)/n)
		g.beam(Vector3(x,y-.51,z0),Vector3(x,y-.51,z1),.29,.51,L.ELM)

func _stages() -> void:
	var west := L.new()
	_deck(west,-18,10,-14,76,0)
	for z in [-14,76]:
		if z<0:
			_rail(west,Vector3(-18,0,z),Vector3(-6,0,z))
			_rail(west,Vector3(6,0,z),Vector3(10,0,z))
		else:
			_rail(west,Vector3(-18,0,z),Vector3(10,0,z))
	for x in [-18,10]:
		_rail(west,Vector3(x,0,-14),Vector3(x,0,-6))
		_rail(west,Vector3(x,0,6),Vector3(x,0,56 if x>0 else 76))
		if x>0:
			_rail(west,Vector3(x,0,68),Vector3(x,0,76))
	for z in range(-11,75,12):
		for x in [-16,7]:
			_support(west,Vector3(x,0,z),29.8)
	west.place(wharf,book.mat,"西岸望驳坪",620)
	for level in 4:
		var g := L.new()
		var y: float = R.STATIONS[level]
		var north: float = [-12,-29,-10,6][level]
		var south: float = [56,76,48,64][level]
		var west_x: float = [48,64,62,62][level]
		_deck(g,west_x,90,north,22.45,y)
		_deck(g,west_x,90,29.55,south,y)
		_deck(g,west_x,72.45,22.45,29.55,y)
		_deck(g,79.55,90,22.45,29.55,y)
		_rail(g,Vector3(west_x,y,north),Vector3(90,y,north))
		if level==1:
			_rail(g,Vector3(west_x,y,north),Vector3(west_x,y,-4.1))
			_rail(g,Vector3(west_x,y,4.1),Vector3(west_x,y,58.35))
			_rail(g,Vector3(west_x,y,65.65),Vector3(west_x,y,south))
			_rail(g,Vector3(west_x,y,south),Vector3(70,y,south))
			_rail(g,Vector3(82,y,south),Vector3(90,y,south))
			_rail(g,Vector3(90,y,north),Vector3(90,y,-6))
		else:
			_rail(g,Vector3(west_x,y,north),Vector3(west_x,y,south))
			_rail(g,Vector3(west_x,y,south),Vector3(90,y,south))
			if north<4:
				_rail(g,Vector3(90,y,north),Vector3(90,y,4))
		_rail(g,Vector3(90,y,10),Vector3(90,y,42))
		if south>48:
			_rail(g,Vector3(90,y,48),Vector3(90,y,south))
		for x in [72.1,79.9]:
			for z in [22.1,29.9]:
				var p := Vector3(x,y,z)
				g.cable(p,p+Vector3.UP*.31,.446,L.BRONZE,8,true,.325)
				walk.solid(x,z,y,.59,.59,11.98)
		_rail(g,Vector3(72.45,y,22.45),Vector3(79.55,y,22.45))
		_rail(g,Vector3(72.45,y,29.55),Vector3(79.55,y,29.55))
		for x in [72.45,79.55]:
			_rail(g,Vector3(x,y,22.45),Vector3(x,y,24.13),2,1.32)
			_rail(g,Vector3(x,y,27.87),Vector3(x,y,29.55),2,1.32)
		var post := Vector3(71.77,y,23.78)
		g.beam(post,post+Vector3.UP*2.55,.22,.22,L.CIN,true)
		g.ring(post+Vector3.UP*1.11,Vector3.RIGHT,.175,.027,L.GOLD)
		book.lantern(wharf,post+Vector3.UP*2.62-Vector3.RIGHT*.23,.53,true)
		g.beam(post+Vector3.UP*2.57,post+Vector3.UP*2.57-Vector3.RIGHT*.35,.1,.08,L.BRONZE)
		walk.solid(post.x,post.z,y,.24,.24,2.56)
		g.place(wharf,book.mat,"货栈层"+str(level+1),560)
	var frame := L.new()
	for x in [65.1,87.8]:
		for z in [-9.5,11.44,21.5,40.5,47.6,64.5]:
			var height := 24.0 if z>6 and z<=47.6 else (12.0 if z<0 else 0.0)
			_support(frame,Vector3(x,height,z),height+34.0)
			walk.solid(x,z,-12,.62,.62,height+12.0)
	for x in [72.1,79.9]:
		for z in [22.1,29.9]:
			_support(frame,Vector3(x,33.8,z),68)
	for z in [-9,10,28,49]:
		_support(frame,Vector3(50,-12,z),21.5)
	for z in [-9.5,11.44,40.5,47.6]:
		for y in [-12,0,12]:
			frame.beam(Vector3(65.1,y-.66,z),Vector3(87.8,y-.66,z),.56,.83,L.DEEP,true)
	frame.place(wharf,book.mat,"承重井架",650)

func _support(g: L, p: Vector3, h: float) -> void:
	var bottom := p-Vector3.UP*h
	g.beam(bottom,p,.62,.62,L.DEEP,true)
	g.cable(bottom,bottom+Vector3.UP*4,.855,L.SLATE,9,true,.52)
	for k in range(0,floori(h)-4,12):
		var q := p-Vector3.UP*k
		g.cable(q-Vector3.UP*.89,q-Vector3.UP*.6,.52,L.MOSS,8,true)
		g.cable(q-Vector3.UP*1.03,q-Vector3.UP*.95,.469,L.BRONZE,8,true)
		for sign_x in [-1,1]:
			g.beam(q-Vector3.UP*3.5,q-Vector3.UP*.56+Vector3.RIGHT*sign_x*2.76,.29,.256,L.ELM)

func _steps() -> void:
	var g := L.new()
	for i in 4:
		var y: float = R.STATIONS[i]
		var z := 42 if i%2==0 else 4
		var z_end := z+6
		var z_at := 42 if i%2==0 else 10
		var z_outer := 48 if i%2==0 else 4
		_deck(g,90,100,z,z_end,y)
		_rail(g,Vector3(90,y,z_outer),Vector3(100,y,z_outer))
		_rail(g,Vector3(100,y,z),Vector3(100,y,z_end))
		_rail(g,Vector3(90,y,z_at),Vector3(93.45,y,z_at))
		_rail(g,Vector3(98.55,y,z_at),Vector3(100,y,z_at))
		# 同一休息坪串联上下两段，各占一半，避免两坡在中间相交。
		var close_side := 0
		if i==0:
			close_side = 1
		elif i==3:
			close_side = 1
		if close_side:
			_rail(g,Vector3(96,y,z_at),Vector3(98.55,y,z_at))
		var p := Vector3(99.32,y,z_outer+(-.67 if i%2==0 else .67))
		g.beam(p,p+Vector3.UP*3.71,.22,.22,L.DEEP,true)
		g.beam(p+Vector3.UP*3.38,p+Vector3.UP*3.38-Vector3.RIGHT*1.1,.149,.127,L.MOSS,true)
		book.lantern(wharf,p+Vector3.UP*3.32-Vector3.RIGHT*.91,1.29,true)
		walk.solid(p.x,p.z,y,.23,.23,3.7)
		for n in range(i+1):
			g.cable(p+Vector3.UP*(1.48+n*.15),p+Vector3.UP*(1.557+n*.15),.181,L.GOLD,8,true)
	for i in 3:
		var y: float = R.STATIONS[i]
		var x := 94.725 if i%2==0 else 97.275
		var base := Vector3(x,y,42 if i%2==0 else 10)
		var target := Vector3(x,y+12,10 if i%2==0 else 42)
		var u := Vector3.RIGHT*1.275
		var mid := (base+target)*.5
		var north := Vector3.BACK*1.8*(1 if i%2==0 else -1)
		_deck(g,79.55,x+1.275,24.2,27.8,mid.y)
		_rail(g,Vector3(79.55,mid.y,24.2),Vector3(x-1.275,mid.y,24.2))
		_rail(g,Vector3(79.55,mid.y,27.8),Vector3(x-1.275,mid.y,27.8))
		_rail(g,mid+north+u,mid-north+u)
		for half in 2:
			var lo := base if half==0 else mid-north
			var hi := mid+north if half==0 else target
			walk.quad(lo-u,hi-u,hi+u,lo+u,"22_bellarch/stairs_"+str(i))
			for k in 36:
				var a := lo.lerp(hi,float(k)/36.0)
				var b := lo.lerp(hi,float(k+1)/36.0)
				var m := (a+b)*.5-Vector3.UP*.0834
				g.beam(m-u,m+u,.3945,.1668,L.WORN if k%6==0 else L.ELM)
				var toe := a+Vector3.UP*.085
				g.cable(toe-u,toe+u,.023,L.BRONZE,6)
			for s in [-1,1]:
				var edge: Vector3 = u*s
				_rail(g,lo+edge,hi+edge,2.7,1.12)
				g.beam(lo+edge-Vector3.UP*.23,hi+edge-Vector3.UP*.23,.25,.54,L.DEEP,true)
	for x in [90.3,99.65]:
		for z in [4.37,47.67]:
			var y := 12.0 if z>40 else 24.0
			g.beam(Vector3(x,-33,z),Vector3(x,y,z),.41,.41,L.DEEP,true)
			walk.solid(x,z,-12,.41,.41,y+12)
	for x in [93.45,98.55]:
		g.beam(Vector3(x,-12,42),Vector3(x,-33,42),.55,.53,L.CIN,true)
		g.beam(Vector3(x,0,10),Vector3(x,-33,10),.55,.53,L.CIN,true)
	g.place(wharf,book.mat,"三折外梯",355)

func _roof(g: L, c: Vector3, u: Vector3, v: Vector3, accent: Color, design: int) -> void:
	var peak := 7.65+.23*(design%3)
	for s in [-1,1]:
		for j in 8:
			var a := float(j)/8.0
			var b := float(j+1)/8.0
			for k in range(-7,7):
				var p := []
				for pair in [Vector2(k,a),Vector2(k+1,a),Vector2(k+1,b),Vector2(k,b)]:
					var ay: float = peak-2.79*pair.y+.74*pow(pair.y,4)+.75*pow(absf(pair.x)/7.0,4)*pair.y
					p.append(c+u*pair.x*1.243+v*s*pair.y*7.44+Vector3.UP*ay)
				var col := accent.lerp(L.INK,.18 if (j+k)%3 else .4)
				g.quad(p[0],p[1],p[2],p[3],col,Vector3.UP)
				g.cable(p[0],p[3],.068,L.MOSS if design%2==0 else L.DARK,5)
				if j==7:
					g.beam(p[3],p[2],.216,.25,L.CIN,true)
					g.cable(p[3],p[2],.055,L.BRONZE)
				if k in [-7,6]:
					var f := 0 if k<0 else 1
					g.beam(p[f],p[3-f],.31,.295,L.ELM,true)
	for side in [-1,1]:
		var end: Vector3 = c+u*8.73*side+Vector3.UP*peak
		g.cable(c+Vector3.UP*peak,end,.185,L.MOSS,9)
		g.cable(end,end+u*side*.78+Vector3.UP*.42,.21,L.BRONZE,8,true,.046)
		g.tri(c+u*7.35*side+v*6.0+Vector3.UP*5.33,c+u*7.35*side-v*6.0+Vector3.UP*5.33,c+u*7.35*side+Vector3.UP*peak,L.DEEP,u*side)

func _stores() -> void:
	for i in R.HOUSES.size():
		var spec: Array = R.HOUSES[i]
		var c: Vector3 = spec[0]
		var v: Vector3 = [Vector3.BACK,Vector3.RIGHT,Vector3.FORWARD][spec[1]]
		var u := Vector3.UP.cross(v)
		var g := L.new()
		var inside := L.new()
		var accent: Color = [L.MOSS,L.DARK,L.SLATE,L.MOSS,L.DARK,L.ROCK][i]
		var banner: Color = [L.CLOTH,L.RED,L.CLOTH,L.RED,L.RED,L.CLOTH][i]
		var jamb := 1.96
		_roof(g,c,u,v,accent,i)
		for side in [-1,1]:
			var side_center: Vector3 = c+u*side*7.35
			var left := side_center-v*6
			var right := side_center+v*6
			walk.wall(left,right,5.53,.177)
			var door: Vector3 = c+v*6+u*side*jamb
			walk.wall(door,right,5.51,.185)
			_wall(g,left,right,accent,true)
			_wall(g,door,right,accent,false)
			for k in range(4):
				var p := left.lerp(right,float(k)/3)
				g.beam(p,p+Vector3.UP*5.83,.46,.46,L.CIN,true)
				g.cable(p,p+Vector3.UP*.44,.39,L.DARK,8,true,.29)
				g.beam(p+Vector3.UP*4.37,p+Vector3.UP*5.64-u*side*1.32,.22,.24,L.ELM,true)
			# 门轴、回折门扇、压板与可穿过的中央净空。
			g.beam(door,door+Vector3.UP*5.55,.36,.36,L.DEEP,true)
			var hinge: Vector3 = door+v*.27
			var far: Vector3 = hinge+u*side*1.77+v*.44
			for j in 9:
				var h := Vector3.UP*(.261+.418*j)
				g.beam(hinge+h,far+h,.115,.414,L.CIN)
			walk.wall(hinge,far,3.95,.058)
			for h in [.65,2.91,3.61]:
				var bolt: Vector3 = hinge+Vector3.UP*h
				g.cable(bolt-Vector3.UP*.18,bolt+Vector3.UP*.18,.113,L.BRONZE,9,true)
				g.beam(bolt,far+Vector3.UP*h,.165,.14,L.BRONZE,true)
			g.ring(far+v*.12+Vector3.UP*1.33,v,.15,.025,L.GOLD)
			g.beam(c+v*7.01+u*side*4.83+Vector3.UP*5.16,c+v*5.81+u*side*4.83+Vector3.UP*5.16,.19,.19,L.DEEP)
			var hook: Vector3 = c+v*6.75+u*side*4.83+Vector3.UP*5.04
			book.lantern(wharf,hook,1.2,side==1)
			var flag: Vector3 = c+v*6.34+u*side*5.78+Vector3.UP*4.51
			g.quad(flag-u*.66,flag+u*.66,flag+u*.62-Vector3.UP*2.81+v*.12,flag-u*.69-Vector3.UP*3+v*.12,banner,v)
			for j in range((i%3)+1):
				var diamond: Vector3 = flag-Vector3.UP*(.49+j*.72)+v*(.075+.02*j)
				g.quad(diamond+Vector3.UP*.29,diamond+u*.28,diamond-Vector3.UP*.29,diamond-u*.28,L.GOLD if banner==L.RED else L.CIN,v)
		var back := c-v*6
		walk.wall(back-u*7.35,back+u*7.35,5.51,.17)
		_wall(g,back-u*7.35,back+u*7.35,accent,false)
		var lintel := c+v*6+Vector3.UP*4.12
		g.beam(lintel-u*2.34,lintel+u*2.34,.52,.38,L.CIN,true)
		g.beam(lintel+Vector3.UP*.71-u*2,lintel+Vector3.UP*.71+u*2,.39,1.01,L.ELM,true)
		for depth in [-4.8,-1.8,1.8,4.8]:
			var center: Vector3 = c+v*depth+Vector3.UP*5.14
			g.beam(center-u*7.6,center+u*7.6,.35,.46,L.DEEP,true)
		var spot := c-v*2.17
		_table(inside,spot,u,v,5.84,1.58,.91)
		walk.wall(spot-u*2.92,spot+u*2.92,.91,.79)
		var obj: String = ["三层提食","双扣绳结","盐釉瓮","余音铃","梅子饭","竹箍粮包"][i]
		for j in range(-2,3):
			var loc := spot+u*j*1.02+Vector3.UP*.91
			if i==3:
				loc.y += 2.42
				inside.cable(loc,loc+Vector3.UP*1.81,.027,L.ROPE)
			elif i==1:
				loc.y += .249
			book.mount(wharf,obj,loc,1.0,atan2(v.x,v.z),43,j%2!=0)
		for side in [-1,1]:
			var rack: Vector3 = c+u*side*5.85
			_table(inside,rack,v,u,7.6,1.33,.36)
			walk.wall(rack-v*3.8,rack+v*3.8,1.96,.665)
			for k in range(-3,4):
				var place := rack+v*k*1.02+Vector3.UP*.36
				var prop := "盐釉瓮" if (k+i)%3==0 or i==2 else "竹箍粮包"
				book.mount(wharf,prop,place,1,atan2(v.x,v.z),54,absi(k)==2)
				if prop=="竹箍粮包" and k%2==0:
					book.mount(wharf,prop,place+Vector3.UP*.718,.87,.54,34,true)
		var light_pos := c+v*1.8+Vector3.UP*4.95
		book.lantern(wharf,light_pos,1.13,true)
		g.place(wharf,book.mat,spec[2],428)
		inside.place(wharf,book.mat,spec[2]+"_内架",112)
		signs.append([c+v*6.42+Vector3.UP*4.85,spec[2],v])
		birds.append([c+v*.3,spec[3],spec[4]])
	birds.append_array(R.TALES)

func _wall(g: L, p: Vector3, q: Vector3, color: Color, vents: bool) -> void:
	var count := ceili(p.distance_to(q)/.441)
	for i in count:
		var a := p.lerp(q,float(i)/count)
		var b := p.lerp(q,float(i+1)/count)
		var center := (a+b)*.5
		var w := a.distance_to(b)
		var col := color.lerp(L.DEEP,rng.randf_range(.33,.72))
		if vents and (i%9 in [2,3,4,5,6]):
			g.beam(center,center+Vector3.UP*1.37,.34,w-.01,col,(i%4)==0,(p-q).normalized())
			g.beam(center+Vector3.UP*3.46,center+Vector3.UP*5.39,.34,w-.01,col,false,(p-q).normalized())
			g.cable(center+Vector3.UP*1.37,center+Vector3.UP*3.46,.052,L.BRONZE,5)
		else:
			g.beam(center,center+Vector3.UP*5.39,.34,w-.01,col,false,(p-q).normalized())
	for h in [.25,1.36,3.46,5.29]:
		g.beam(p+Vector3.UP*h,q+Vector3.UP*h,.42,.175,L.ELM)

func _table(g: L, c: Vector3, u: Vector3, v: Vector3, w: float, d: float, h: float) -> void:
	var strips := ceili(d/.32)
	for i in strips:
		var p := c+v*(d*float(i+.5)/strips-d*.5)+Vector3.UP*(h-.055)
		g.beam(p-u*w*.5,p+u*w*.5,d/strips,.11,L.ELM if i%2==0 else L.WORN,true)
	for s in [-1,1]:
		var p: Vector3 = c+u*s*(w*.5-.22)
		for side in [-1,1]:
			var foot: Vector3 = p+v*side*(d*.5-.133)
			g.beam(foot,foot+Vector3.UP*(h-.11),.13,.13,L.DEEP,true)
			g.cable(foot+Vector3.UP*.027,foot+Vector3.UP*.089,.099,L.BRONZE,6,true)
		g.beam(p-v*d*.49+Vector3.UP*(h-.16),p+v*d*.49+Vector3.UP*(h-.16),.14,.11,L.DEEP)

func _courtyard() -> void:
	var g := L.new()
	var a := R.TABLE
	_table(g,a,Vector3.RIGHT,Vector3.BACK,5.26,1.8,.86)
	walk.wall(a-Vector3.RIGHT*2.63,a+Vector3.RIGHT*2.63,.86,.9)
	for s in [-1,1]:
		var bench: Vector3 = a+Vector3.BACK*1.44*s
		_table(g,bench,Vector3.RIGHT,Vector3.BACK,3.84,.44,.43)
		walk.wall(bench-Vector3.RIGHT*1.92,bench+Vector3.RIGHT*1.92,.43,.22)
	var end := a-Vector3.RIGHT*2.31
	g.beam(end,end+Vector3.UP*3.2,.161,.161,L.DEEP,true)
	g.beam(end+Vector3.UP*3,end+Vector3.UP*3+Vector3.RIGHT*.97,.117,.117,L.ELM,true)
	tableware = Node3D.new()
	tableware.name = "22_共桌"
	wharf.add_child(tableware)
	book.lantern(tableware,end+Vector3.UP*2.97+Vector3.RIGHT*.86,.81,true)
	for side in [-1,1]:
		for n in [-1,0,1]:
			book.mount(tableware,"梅子饭",a+Vector3.RIGHT*1.16*n+Vector3.UP*.86+Vector3.BACK*.49*side,1,0.0 if side==1 else PI,64)
	var signpost := Vector3(-8,0,4)
	g.beam(signpost,signpost+Vector3.UP*3.6,.22,.22,L.CIN,true)
	g.beam(signpost+Vector3.UP*3.31,signpost+Vector3.UP*3.31+Vector3.RIGHT*1.18,.18,.18,L.MOSS,true)
	walk.solid(-8,4,0,.22,.22,3.6)
	book.mount(wharf,"余音铃",signpost+Vector3.UP*3.3+Vector3.RIGHT*.9,1.08,.37,82)
	signs.append([signpost+Vector3.UP*3.96,"归铃 · 存退",Vector3.RIGHT])
	_table(g,R.RACK,Vector3.RIGHT,Vector3.BACK,2.39,1.5,.84)
	walk.wall(R.RACK-Vector3.RIGHT*1.195,R.RACK+Vector3.RIGHT*1.195,.84,.75)
	for s in [-1,1]:
		var p: Vector3 = R.RACK+Vector3.RIGHT*1.07*s
		g.beam(p,p+Vector3.UP*3.37,.19,.19,L.CIN,true)
		g.ring(p+Vector3.UP*1.136,Vector3.UP,.15,.024,L.BRONZE)
		g.cable(p+Vector3.UP*3.37,p+Vector3.UP*3.41,.18,L.GOLD,6,true)
	g.beam(R.RACK+Vector3.UP*3.26-Vector3.RIGHT*1.34,R.RACK+Vector3.UP*3.26+Vector3.RIGHT*1.34,.164,.174,L.ELM,true)
	book.lantern(wharf,R.RACK+Vector3.UP*3.21+Vector3.RIGHT*.674,.63,true)
	signs.append([R.RACK+Vector3.UP*3.78,"水脚 · 待送",Vector3.BACK])
	for i in range(5):
		book.mount(wharf,"竹箍粮包",Vector3(50.9+(i%2)*.86,-12,2.52+i*.75),.8,1.04*i,50,true)
		walk.solid(50.9+(i%2)*.86,2.52+i*.75,-12,.67,.68,.61)
	book.mount(wharf,"复槽轮",Vector3(88,25.18,17),1,PI*.5,92)
	walk.solid(88,17,24,.92,2.36,2.36)
	for pos in [Vector3(16,R.bridge_y(16),3.86),Vector3(57,R.bridge_y(57),58.55)]:
		g.beam(pos,pos+Vector3.UP*1.81,.11,.11,L.CIN,true)
		g.cable(pos+Vector3.UP*1.07,pos+Vector3.UP*1.22,.102,L.GOLD,6,true)
		var f: Vector3 = pos+Vector3.UP*1.75
		g.quad(f,f+Vector3.RIGHT*.79,f+Vector3.RIGHT*.69-Vector3.UP*.47,f-Vector3.UP*.59,L.RED,Vector3.BACK)
	g.place(wharf,book.mat,"过桥饭桌与旧事",178)

func _river() -> void:
	var g := L.new()
	var y := -17.1
	for j in range(-97,104):
		for i in range(-9,9):
			var a := Vector3(32.5+i*2.5,y,j*2.8)
			g.quad(a,a+Vector3.BACK*2.8,a+Vector3.BACK*2.8+Vector3.RIGHT*2.5,a+Vector3.RIGHT*2.5,L.WATER,Vector3.UP)
	g.place(wharf,book.mat,"船河",570,false)
	hull = Node3D.new()
	hull.name = "22_早潮运米驳"
	wharf.add_child(hull)
	book.mount(hull,"穿浪驳",Vector3.ZERO,1,0,470)
	for z in range(-5,5):
		for x in [-1,0,1]:
			var h := 1.067+maxf(absf(z)-2,0.0)*.04
			book.mount(hull,"竹箍粮包" if (z+x)%3 else "盐釉瓮",Vector3(x*.89,h,z),.81,float(z),97,true)
	book.mount(hull,"余音铃",Vector3(-.02,3.86,6.97),.71,0,86)
	var wakes := L.new()
	for s in [-1,1]:
		for i in range(5):
			var p := Vector3(s*(.69+i*.145),.052,-6.91-i*.853)
			wakes.tri(p,p+Vector3(s*1.88,0,-6.71),p+Vector3(s*.43,0,-2.13),L.ORE,Vector3.UP)
	book.detail.append(wakes.place(hull,book.mat,"桨沫",110,false))
	update(0.0)

func update(t: float) -> void:
	var theta := (t-4.0)*.0335
	hull.position = Vector3(33.4+2.68*sin(t*.061),-17.1+.048*sin(t*1.86),147*sin(theta))
	hull.rotation = Vector3(.006*sin(t),PI*.5*(1-smoothstep(-.095,.095,cos(theta))),.012*sin(t*1.73))
	bell.rotation.z = .047*sin(t*.91)
