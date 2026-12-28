extends RefCounted
## 石浪穹顶、四条出路与三条回环。接缝截面独立保留，不从渲染简化网格反推。
const L = preload("22_loft.gd")
const R = preload("22_routes.gd")
const C = preload("22_craft.gd")
const W = preload("22_walkway.gd")
var roads := R.build()
var seals: Dictionary = {}
var activated: Dictionary = {}
var profiles: Dictionary = {}
var pages: Array = []
var last_page := Vector2i(-1000,-1000)
var book: C
var walk: W
var root: Node3D
var rng := RandomNumberGenerator.new()
var detail_roads: Array = []
var ledges: Array = []

func _init(parent: Node3D, stock: C, graph: W) -> void:
	book = stock
	walk = graph
	root = Node3D.new()
	root.name = "22_洄潮岩廊"
	parent.add_child(root)
	rng.seed = 2241263
	_vault()
	var index := 0
	for id in roads:
		_ridge(id,index)
		index += 1
	focus(R.ZERO,false)

func _needle(g: L, start: Vector3, radius: float, length: float, tint: Color, lean: Vector3, n := 8) -> void:
	start.y = minf(130.0,start.y)
	var last := PackedVector3Array()
	var phase := rng.randf_range(0,TAU)
	var heights := [0.0,.16,.53,.9,1.0]
	var widths := [1.0,.73,.43,.15,.017]
	var bias := []
	for j in n:
		bias.append(rng.randf_range(.83,1.18))
	for k in 5:
		var t: float = heights[k]
		var mid := start+Vector3.DOWN*t*length+lean*(1.4*t-.4*t*t)
		var current := PackedVector3Array()
		for j in n:
			var theta := TAU*j/n+phase+t*.26
			var d := Vector3(cos(theta)*1.26,0,sin(theta)*.77)
			current.push_back(mid+d*radius*float(widths[k])*float(bias[j]))
		if k>0:
			for j in n:
				var j1 := (j+1)%n
				var color := tint.lerp(L.SPAR,.064*k)
				g.quad(last[j],last[j1],current[j1],current[j],color,current[j]-mid)
				if k==4:
					g.tri(mid,current[j1],current[j],color,Vector3.DOWN)
		last = current

func _vault_y(x: float, z: float) -> float:
	return 101.0+14.3*sin(x*.054+sin(z*.031)) + 10.5*cos(z*.038-x*.018)+6.0*sin(z*.057+x*.041)

func _vault() -> void:
	var g := L.new()
	var veins := L.new()
	var bed := L.new()
	var peak := L.new()
	for i in range(-19,24):
		for j in range(-23,27):
			var x := i*14.0
			var z := j*14.0
			var a := Vector3(x,_vault_y(x,z),z)
			var b := Vector3(x+14,_vault_y(x+14,z),z)
			var c := Vector3(x+14,_vault_y(x+14,z+14),z+14)
			var d := Vector3(x,_vault_y(x,z+14),z+14)
			var tone := L.SLATE.lerp(L.SPAR,clampf((a.y-76.0)/97,.01,.67))
			g.tri(a,b,c,tone,Vector3.DOWN)
			g.tri(a,c,d,tone,Vector3.DOWN)
			if rng.randf()<.164:
				var end := rng.randf_range(16,53)
				var wide := rng.randf_range(3.1,10.9)
				_needle(g,a+Vector3.UP*4.0,wide,minf(end,a.y-43),tone,Vector3(1,0,2)*rng.randf_range(-2,2),7)
	for row in range(4):
		for i in range(-17,19):
			var u := i*.235+row*.71
			var p := Vector3(133+row*26+16*cos(u),0,18+i*8.7)
			var drop := 43+15.6*cos(u+.53)+13*sin(u*1.4)
			p.y = minf(130.0,_vault_y(p.x,p.z)+9)
			var d := p.y-drop
			var tilt := Vector3(-25-8.0*cos(u),0,6.8*sin(u))
			var col := L.SPAR.lerp(L.WHITE,.19+.19*cos(u*2))
			_needle(peak,p,12.6+1.68*cos(u),d,col,tilt,11)
			for j in 3:
				var point := p+Vector3(j*1.35-8,-9,j*2.35-3)
				_needle(veins,point,2.58,d*(.81+j*.09),col.lerp(L.ORE,.12),tilt*.96,7)
			if i%4==0:
				var line := p+tilt-Vector3.UP*d
				veins.cable(line,line+Vector3.DOWN*2.15,.126,L.ORE,6,true,.009)
	peak.place(root,book.mat,"回潮千帆",790)
	g.place(root,book.mat,"穹顶褶层",730)
	book.detail.append(veins.place(root,book.mat,"钟乳水线",299,false))
	# 两岸在同一条河床上连续下降，保留桥下挑空。
	for s in [-1,1]:
		var prev := PackedVector3Array()
		for j in range(-34,38):
			var z := j*8.25
			var shore: float = (9.5 if s<0 else 55.1)+s*(1.91*sin(z*.068)+1.4*cos(z*.172))
			var q := PackedVector3Array()
			for bound in [Vector2(-1,-22),Vector2(1,-16.33),Vector2(5.2,-12.9),Vector2(10,-10.5),Vector2(22,-7),Vector2(67,-13),Vector2(232,-42)]:
				var h: float = bound.y+rng.randf_range(-1.81,1.15)
				if s>0 and z>-23 and z<70:
					h = minf(h,-14.1-rng.randf()*.58)
				q.push_back(Vector3(shore+bound.x*s,h,z))
			for k in range(q.size()-1):
				if not prev.is_empty():
					bed.quad(prev[k],prev[k+1],q[k+1],q[k],L.ROCK if k%2 else L.SLATE,Vector3.UP)
			prev = q
	for j in 48:
		var center := Vector3(35,-51,33)
		var a := j*TAU/48
		var b := (j+1)*TAU/48
		var pre := Vector3(sin(a)*258,0,cos(a)*291)+center
		var nxt := Vector3(sin(b)*258,0,cos(b)*291)+center
		var opening := false
		for id in R.PORTS:
			for v in roads[id]:
				if Vector2(v.x,v.z).distance_to(Vector2(pre.x,pre.z))<64:
					opening = true
		if not opening:
			bed.quad(pre,nxt,nxt+Vector3.UP*181,pre+Vector3.UP*181,L.ROCK,center-pre)
	bed.place(root,book.mat,"暗河冲积岸",620)

func _near_join(p: Vector3) -> bool:
	for hub in R.LINKS:
		if p.distance_to(hub)<36.0:
			return true
	return false

func _crossing(g: L, center: Vector3, index: int) -> void:
	# 支路端点保留开阔缓坡和两侧交叉视线。
	for j in 13:
		var a := TAU*j/13
		var b := TAU*(j+1)/13
		var p := center+Vector3(sin(a)*11.2,-.024,cos(a)*11.2)
		var q := center+Vector3(sin(b)*11.2,-.024,cos(b)*11.2)
		g.tri(center-Vector3.UP*.024,p,q,L.SLATE,Vector3.UP)
		walk.tri(center-Vector3.UP*.024,p,q,"22_bellarch/junction_"+str(index))
		g.quad(p,q,q+Vector3.DOWN*8,p+Vector3.DOWN*8,L.ROCK,p-center)

func _ridge(id: String, ix: int) -> void:
	var path: PackedVector3Array = roads[id]
	var is_gate := R.PORTS.has(id)
	var g := L.new()
	var small := L.new()
	var prev := PackedVector3Array()
	var old := Vector3.ZERO
	var previous_rock := PackedVector3Array()
	var total := 0.0
	var page := 0
	var local_tag := "22_bellarch/"+id if is_gate else id
	var color: Color = [L.SLATE,L.ROCK,L.SPAR,L.ROCK,L.WHITE,L.SLATE,L.SPAR][ix]
	var start_page := path[0]
	var mural := L.new()
	var first_section := PackedVector3Array()
	for i in path.size():
		var center := path[i]
		var in_cuff := is_gate and i>=path.size()-3
		var joining := _near_join(center)
		var prev_point := path[maxi(0,i-1)]
		var next := path[mini(i+1,path.size()-1)]
		total += center.distance_to(prev_point)
		var f := next-prev_point
		f.y = 0
		if i==0 and is_gate:
			f = R.PORTS[id][1]
		var side := f.cross(Vector3.UP).normalized()
		if is_gate and R.PORTS[id][1].x < 0 or is_gate and R.PORTS[id][1].z>0:
			side = -side
		if in_cuff:
			side = Vector3.BACK if absf(R.PORTS[id][1].x)>.5 else Vector3.RIGHT
		var half := 5.17+1.49*sin(total*.014+ix*.71)+.71*cos(total*.046)
		if in_cuff or (i==0 and is_gate):
			half = 6
		if joining:
			half = 7.1
		var arch := PackedVector3Array()
		var floor_ends := PackedVector3Array()
		# 桥街东侧外梯的北缘在 z=4。道路南缘先沿装卸台北侧通过，再向外放宽。
		var shoulder := half
		if id=="D22_23" and i<2:
			shoulder = (3.62-center.z)/side.z
		for offset in [-1.0,-.5,0.0,.5,1.0]:
			floor_ends.push_back(center+side*(shoulder if offset>0 else half)*offset)
		var height := 16+6.71*sin(total*.021+ix*1.23)+2.26*cos(total*.043)
		var sense := 1 if ix%2==0 else -1
		for vertex in R.PROFILE:
			var lateral: float = vertex.x
			var rise: float = vertex.y
			if not in_cuff:
				lateral *= half/6.0
				if rise>0:
					lateral *= 1.35+sin(total*.026+ix*3)*.286
					rise = maxf(7,vertex.y*.1*height+rng.randf_range(-1.03,1.03))
			arch.push_back(center+side*lateral+Vector3.UP*rise)
		if i>0:
			var last_section := in_cuff and i>=path.size()-2
			var floor_label := "deep_slate_01" if last_section else local_tag
			var target := mural if last_section else g
			for k in 4:
				var a := prev[k]
				var b := floor_ends[k]
				var c := floor_ends[k+1]
				var d := prev[k+1]
				var tint := L.SLATE if last_section else color.lerp(L.SLATE,.44+absf(k-1.5)*.26)
				target.tri(a,b,c,tint,Vector3.UP)
				target.tri(a,c,d,tint,Vector3.UP)
				walk.quad(a,b,c,d,floor_label)
			var free_join := joining or _near_join(old)
			var open_hall := sin(total*.009+ix*.94)>.16
			if not free_join:
				for k in 6:
					if not in_cuff and (i<5 or open_hall) and k!=0 and k!=5:
						continue
					if not in_cuff and (i<5 or open_hall) and k==(5 if sense==1 else 0):
						continue
					if i<4:
						continue
					var p0 := previous_rock[k]
					var p1 := previous_rock[k+1]
					var q0 := arch[k]
					var q1 := arch[k+1]
					target.tri(p0,p1,q1,color,center-p0)
					target.tri(p0,q1,q0,color,center-p0)
				for s in [-1,1]:
					var idx := 0 if s<0 else 4
					var a := prev[idx]
					var b := floor_ends[idx]
					walk.wall(a,b,7.0 if in_cuff else 1.28,.04 if in_cuff else .105)
					if in_cuff:
						continue
					g.quad(a,b,b-Vector3.UP*18,a-Vector3.UP*18,L.SLATE,side*s)
					if not open_hall and i>4:
						continue
					g.beam(a+Vector3.UP*.2,b+Vector3.UP*.2,.26,.4,L.ROCK)
					g.cable(a+Vector3.UP*.99,b+Vector3.UP*.99,.052,L.ROPE,5)
					g.beam(a-Vector3.UP*.34,a+Vector3.UP*1.18,.21,.21,L.DEEP)
					var middle := a.lerp(b,.5)
					g.beam(middle-Vector3.UP*.34,middle+Vector3.UP*1.18,.21,.21,L.DEEP)
			if last_section and i==path.size()-2:
				first_section = floor_ends
			if not last_section and not free_join and not in_cuff and i>=4:
				_landmark(g,small,center,side,half,sense,ix,i,total,open_hall,color)
			if last_section and i==path.size()-1:
				var mesh := mural.place(root,book.mat,"deep_slate_01_"+id,300)
				profiles[id] = {"edge":floor_ends,"arch":arch,"landing":first_section,"normal":Vector3.UP,
					"material":"deep_slate_01","mesh":mesh,"axis":side,"center":center}
		if R.LINKS.has(center) and is_gate:
			_crossing(g,center,ix)
		if (i%10==0 and i>0) or i==path.size()-1:
			var batch := Node3D.new()
			batch.name = "22_岭"+str(ix)+"_"+str(page)
			root.add_child(batch)
			if not g.points.is_empty():
				g.place(batch,book.mat,"岩面",442)
			if not small.points.is_empty():
				var ornament := small.place(batch,book.mat,"路脉",168,false)
				detail_roads.append(ornament)
			pages.append([batch,(center+start_page)*.5,R.address(center+R.ZERO)])
			start_page = center
			page += 1
			g = L.new()
			small = L.new()
		prev = floor_ends
		previous_rock = arch
		old = center
	if is_gate:
		_stop(id)
	walk.commit(root,"岩廊"+str(ix))

func _landmark(g: L, small: L, p: Vector3, side: Vector3, width: float, s: int, branch: int, k: int, length: float, open: bool, color: Color) -> void:
	var across := Vector3.UP.cross(side)
	var c := p+side*s*(width-.32)
	var pulse := sin(length*.013+branch)
	if open:
		var bank := p+side*s*(width+17+7*cos(length*.041))
		var water_edge := c-Vector3.UP*(12+1.67*pulse)
		var bank_high := bank+Vector3.UP*(46+16*sin(length*.044))
		var bank_low := bank-Vector3.UP*27
		g.quad(bank_high-across*10,bank_high+across*10,bank_low+across*11,bank_low-across*11,color,-side*s)
		g.quad(water_edge-across*9,water_edge+across*9,water_edge+across*12+side*43*s,water_edge-across*12+side*43*s,
			L.WATER if branch in [0,3,5,6] else L.ROCK,Vector3.UP)
		if k%3==0:
			_needle(g,bank_high,7.3+rng.randf()*5.1,47.0+8*pulse,color,-side*s*7.8,7)
			_needle(small,bank_high-side*s*4.0,3.5,32.6+6.1*pulse,L.SPAR,-side*s*6.4,6)
	if k%4==branch%4:
		var lamp := c-side*s*.31
		g.cable(lamp,lamp+Vector3.UP*2.17,.147,L.DEEP,6,true,.11)
		g.cable(lamp+Vector3.UP*1.81,lamp+Vector3.UP*2.28,.21,L.GLOW,8,true,.16)
		g.cable(lamp+Vector3.UP*2.29,lamp+Vector3.UP*2.51,.34,L.MOSS,8,true,.021)
		for j in range(1+branch%4):
			var base := lamp+Vector3.UP*(1.18-j*.19)
			small.cable(base,base+Vector3.UP*.08,.17,L.BRONZE,7)
	elif k%3==1:
		for j in 5:
			var foot := c+across*rng.randf_range(-1.44,1.44)+side*s*rng.randf_range(-.14,.19)
			small.cable(foot-Vector3.UP*.14,foot+Vector3.UP*rng.randf_range(.35,1.14)+side*.31*s,.118,
				L.ORE if branch%2==0 else L.SPAR,5,true,.011)
	if k%11==6:
		var land := c+side*s*5.32
		var tag: String = ["斜层盐洞","铜脉石廊","悬晶涧","岸灯滩","旧盐路","回音湾","退水尺"][branch]
		ledges.append([p,tag])
		if open:
			for i in 3:
				var low := land+across*(i-1)*2.6
				g.beam(low-Vector3.UP*14,low+Vector3.UP*(4.7-i*.9),.46,.45,L.DEEP,true)
				for j in 4:
					var band := low+Vector3.UP*(1+j*.52)
					small.cable(band,band+Vector3.UP*.17,.353,L.BRONZE,8,true)

func _stop(id: String) -> void:
	var out: Vector3 = R.PORTS[id][1]
	var p: Vector3 = R.PORTS[id][0]-R.ZERO-out*10
	var side := out.cross(Vector3.UP)
	var g := L.new()
	var post := StaticBody3D.new()
	post.name = "22_止步_"+id
	post.position = p
	post.collision_layer = 1
	post.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = Vector3(.38,7,12.0) if absf(out.x)>.5 else Vector3(12,7,.38)
	var child := CollisionShape3D.new()
	child.shape = shape
	child.position.y = 3.5
	post.add_child(child)
	for s in [-1,1]:
		var base: Vector3 = s*side*5.59
		g.beam(base,base+Vector3.UP*6.26,.4,.4,L.CIN,true)
		g.cable(base,base+Vector3.UP*.61,.378,L.MOSS,8,true,.26)
		g.cable(base+Vector3.UP*4.93,base+Vector3.UP*5.37,.348,L.GLOW,8,true)
	for j in range(-5,6):
		var center := side*j
		var tip := center+Vector3.UP*(2.73+.52*cos(j*.48))
		g.beam(center,tip,.2,.2,L.DEEP,true)
		g.cable(tip,tip+Vector3.UP*.32,.19,L.BRONZE,6,true,.04)
	for h in [.49,1.64,2.19,5.56]:
		g.beam(Vector3.UP*h-side*5.86,Vector3.UP*h+side*5.86,.31,.25,L.ELM,true)
	g.place(post,book.mat,"歇脚栏",190)
	book.mount(post,"余音铃",Vector3.UP*5.48,1.49,0,100)
	root.add_child(post)
	seals[id] = post
	activated[id] = false

func open(id: String, enabled: bool) -> void:
	if activated.has(id):
		activated[id] = enabled
		var stop: StaticBody3D = seals[id]
		stop.visible = not enabled
		stop.collision_layer = 0 if enabled else 1

func stopped(local: Vector3) -> bool:
	for id in R.PORTS:
		if activated[id]:
			continue
		var axis: Vector3 = R.PORTS[id][1]
		var d: Vector3 = local+R.ZERO-R.PORTS[id][0]
		if d.dot(axis)>-10.51 and absf(d.dot(axis.cross(Vector3.UP)))<6.42:
			return true
	return false

func focus(p: Vector3, low: bool) -> void:
	var cell := Vector2i(floori(p.x/48.0),floori(p.z/48.0))
	if cell==last_page:
		return
	last_page = cell
	for item in pages:
		var center: Vector3 = item[1]
		item[0].visible = center.distance_squared_to(p-R.ZERO)<(148225 if low else 309136)

func low_detail(enabled: bool, p: Vector3) -> void:
	for ornament in detail_roads:
		ornament.visible = not enabled
	last_page = Vector2i(-1000,-1000)
	focus(p,enabled)
