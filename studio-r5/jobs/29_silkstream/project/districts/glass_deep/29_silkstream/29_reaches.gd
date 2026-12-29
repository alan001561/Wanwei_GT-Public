extends RefCounted
const M = preload("29_mesh.gd")
const Props = preload("29_craft.gd")
const Ways = preload("29_waterway.gd")
const Dye = preload("29_finishes.gd")

const BASALT := [Color("536976"),Color("485f70"),Color("5f6675"),Color("665562"),Color("586876"),Color("45696e"),Color("425d6c"),Color("777160"),Color("5e616a"),Color("466765"),Color("556572")]
const PAVERS := [Color("a28b73"),Color("808d86"),Color("928b83"),Color("a28c78"),Color("809497"),Color("859583"),Color("aa8e6c"),Color("ac936e"),Color("8a8278"),Color("879482"),Color("a97952")]
const FOG_RANGE := 414.0
var w: Ways
var dye: Dye
var bank: Node3D
var screens := {}
var rock_batches := []
var highlights := []
var last := Vector3.INF
var closed_above := {}
var build_count := 0
var active_pages := 0
var chapters := []
var gates_root: Node3D
var panel_surface_ids := {}

func setup(parent: Node3D,road: Ways,paint: Dye) -> void:
	w = road
	dye = paint
	bank = M.group(parent,"崖路与洞天")
	gates_root = M.group(bank,"四隘")
	_decks()
	for id in Ways.SIDES:
		_concourse(id)
	_cross_valley()

func _decks() -> void:
	var floor_faces := PackedVector3Array()
	var rail_faces := PackedVector3Array()
	var b := M.new()
	var curb := M.new()
	var current := -1
	var lo := 0
	var route_no := -1
	var cnt := 0
	for panel in w.panels:
		var idx: int = panel[5]
		if idx!=current or cnt>=12:
			if cnt>0:
				b.create(bank, "石路_%03d" % lo,dye.mat)
				lo += 1
				if current>=0 and w.strips[current].kind<10:
					_add_page(current,route_no-cnt,route_no)
				b = M.new()
				cnt = 0
			if idx!=current:
				route_no = 0
			current = idx
		var a: Vector3 = panel[0]
		var e: Vector3 = panel[1]
		var c: Vector3 = panel[2]
		var d: Vector3 = panel[3]
		var kind: int = panel[4]
		var mat := M.PATH
		var color := Color("9d9082")
		var tc := []
		if kind>=0:
			color = PAVERS[kind]
			if panel[7] == Ways.SEAM_MAT:
				mat = M.SEAM
				color = M.SLATE
				panel_surface_ids[w.strips[idx].gate] = [a,e,c,d,dye.mat[mat].resource_name]
			if kind==10:
				mat = M.WOOD
				color = M.TEA.darkened(0.02*(route_no%3))
			var meter: float = panel[6]
			var nxt: float = w.strips[idx].distances[route_no+1]
			tc = [Vector2(0,meter),Vector2(a.distance_to(e),meter),Vector2(c.distance_to(d),nxt),Vector2(0,nxt)]
		b.quad(a,e,c,d,color,mat,Vector3.UP,tc)
		M.face4(floor_faces,a,e,c,d)
		if kind>=0:
			for lip in w.strips[idx].lips[route_no]:
				var j: Vector3 = lip[0]
				var k: Vector3 = lip[1]
				M.face4(rail_faces,j-Vector3.UP*0.08,k-Vector3.UP*0.08,k+Vector3.UP*1.02,j+Vector3.UP*1.02)
		cnt+=1
		route_no+=1
	if cnt>0:
		b.create(bank,"石路_%03d" % lo,dye.mat)
		_add_page(current,route_no-cnt,route_no)
	for lip in w.city_limits:
		var j: Vector3 = lip[0]
		var k: Vector3 = lip[1]
		var is_channel := (absf(j.x+5)<0.01 or absf(j.x+13)<0.01) and absf(k.x-j.x)<0.001
		var h := 0.48 if is_channel else 1.03
		M.face4(rail_faces,j-Vector3.UP*0.08,k-Vector3.UP*0.08,k+Vector3.UP*h,j+Vector3.UP*h)
		curb.quad(j,k,k-Vector3.UP*3.5,j-Vector3.UP*3.5,M.SLATE,M.STONE,lip[2])
		var anchored: bool = absf(j.z+17.0)<4 and is_channel
		if not anchored:
			curb.beam(j+Vector3.UP*0.066,k+Vector3.UP*0.066,0.26,0.145,M.SLATE.lightened(0.27),M.STONE)
			curb.spindle(j,j+Vector3.UP*h,0.086,M.CEDAR if is_channel else M.SLATE,M.WOOD if is_channel else M.STONE,8)
			curb.beam(j+Vector3.UP*(h-0.076),k+Vector3.UP*(h-0.076),0.086,0.085,M.TEA)
			if not is_channel:
				curb.beam(j+Vector3.UP*0.51,k+Vector3.UP*0.51,0.054,0.061,M.CEDAR)
	curb.create(bank,"埠头石驳与分水栏",dye.mat)
	M.hull(bank,"同面路基",floor_faces)
	M.hull(bank,"崖缘与驳岸",rail_faces)

func _add_page(idx: int,start: int,end: int) -> void:
	var s: Dictionary = w.strips[idx]
	var p: Vector3 = s.center[start]
	var q: Vector3 = s.center[end]
	rock_batches.append({"idx":idx,"a":start,"z":end,"at":(p+q)*0.5,"radius":p.distance_to(q)*0.5,
		"shell":null,"detail":null,"number":rock_batches.size()})

func _concourse(id: String) -> void:
	var g: Array = Ways.SIDES[id]
	var origin: Vector3 = g[0]
	var out: Vector3 = g[1]
	var cross_axis: Vector3 = g[2]
	var b := M.new()
	var section := []
	var f := PackedVector3Array()
	for pt in Ways.SECTION:
		section.append(origin+cross_axis*pt.x+Vector3.UP*pt.y)
	for j in 6:
		var a: Vector3 = section[j]
		var d: Vector3 = section[j+1]
		var hint := origin+Vector3.UP*2.0-(a+d)*0.5
		b.quad(a,d,d-out*16,a-out*16,M.SLATE,M.SEAM,hint)
		M.face4(f,a,d,d-out*16,a-out*16)
		var middle := origin-out*16
		var far := origin-out*32
		var e := far+(d-origin)*1.34
		var v := far+(a-origin)*1.34
		b.quad(a-out*16,d-out*16,e,v,M.SLATE.lightened(j%2*0.034),M.ROCK,hint)
		M.face4(f,a-out*16,d-out*16,e,v)
		for h in [18.0,23.0]:
			b.beam(middle+(a-origin)*1.07-out*(h-16),middle+(d-origin)*1.07-out*(h-16),0.32,0.28,M.CEDAR)
	b.create(gates_root,id+"_接岩",dye.mat)
	M.hull(gates_root,id+"_净空",f)
	closed_above[id] = section
	var root := M.group(gates_root,id+"_独立终点")
	var stop := M.new()
	var bar := origin-out*10
	for k in [-1,1]:
		var p: Vector3 = bar+cross_axis*k*5.32
		stop.spindle(p,p+Vector3.UP*3.9,0.17,M.RED,M.WOOD,12,0.12)
		stop.spindle(p,p+Vector3.UP*0.57,0.29,M.SLATE,M.STONE,8,0.24)
		Props.lamp(stop,p+Vector3.UP*3.51-out*0.43,1.42)
	stop.beam(bar-cross_axis*5.76+Vector3.UP*3.58,bar+cross_axis*5.76+Vector3.UP*3.58,0.23,0.26,M.TEA)
	for y in [0.64,1.32]:
		var pts := []
		for i in 17:
			pts.append(bar + cross_axis*(i-8)*0.666+Vector3.UP*(y-0.32*sin(PI*i/16.0)))
		stop.cord(pts,0.046,M.GOLD,M.ROPE,7)
	for i in range(-4,5):
		var top := bar+cross_axis*i*1.03+Vector3.UP*(1.36-0.32*cos(i*0.29))
		stop.spindle(top,top-Vector3.UP*0.12,0.064,M.GOLD,M.COPPER,8)
		stop.spindle(top-Vector3.UP*0.12,top-Vector3.UP*0.49,0.038,M.RED,M.ROPE,8,0.07)
	stop.create(root,id+"_结绳",dye.mat)
	var cap := PackedVector3Array()
	M.face4(cap,bar-cross_axis*6,bar+cross_axis*6,bar+cross_axis*6+Vector3.UP*7,bar-cross_axis*6+Vector3.UP*7)
	var body := M.hull(root,id+"_防越界",cap)
	screens[id] = [root,body]

func unlock(id: String,enabled: bool) -> void:
	if not screens.has(id):
		return
	w.unlocked[id] = enabled
	screens[id][0].visible = not enabled
	screens[id][1].collision_layer = 0 if enabled else 1

func _cross_valley() -> void:
	var b := M.new()
	var down := Vector3.DOWN
	# 木桥骑水，中心双拱梁下净高超过七米。
	for s in w.strips:
		if s.kind not in [0,10]:
			continue
		for i in range(1,s.center.size()):
			var a: Vector3 = s.left[i-1]
			var c: Vector3 = s.right[i-1]
			var dir: Vector3 = (s.center[i]-s.center[i-1]).normalized()
			if s.kind==10:
				b.beam(a+down*0.12,c+down*0.12,0.14,0.19,M.DARK)
				b.beam(a+Vector3.UP*0.005,c+Vector3.UP*0.005,0.025,0.015,M.TEA)
			for u in [s.left,s.right]:
				var v: Vector3 = u[i-1]
				var t: Vector3 = u[i]
				b.beam(v+down*0.21,t+down*0.21,0.28,0.39,M.DARK)
				b.beam(v+Vector3.UP*0.88,t+Vector3.UP*0.88,0.12,0.11,M.RED)
				b.beam(v+Vector3.UP*0.49,t+Vector3.UP*0.49,0.069,0.068,M.CEDAR)
				b.spindle(v+down*0.12,v+Vector3.UP*1.07,0.083,M.CEDAR,M.WOOD,8)
				b.spindle(v+Vector3.UP*1.0,v+Vector3.UP*1.13,0.111,M.GOLD,M.COPPER,8,0.065)
				if s.kind==0 and absf(v.x+63)>8 and i%2==0:
					b.spindle(v+down*14.0,v+down*0.18,0.86,M.SLATE,M.STONE,8,0.55)
					b.beam(v+down*3.0,v+dir*2.6+down*0.31,0.33,0.36,M.DARK)
	for z in [-3.25,3.25]:
		var prev := Vector3.ZERO
		for i in 17:
			var t := PI*i/16.0
			var loc := Vector3(-63+10.0*cos(t),-9.74+8.72*sin(t),z)
			if i>0:
				b.beam(prev,loc,0.59,0.48,M.SLATE,M.STONE)
			if i%2==0 and i>1 and i<16:
				b.spindle(loc,Vector3(loc.x,-0.17,z),0.137,M.RED,M.WOOD,7)
			prev = loc
	b.create(bank,"双桥挑梁与飞拱",dye.mat)
	var body := M.new()
	body.quad(Vector3(-60,-9.84,-49),Vector3(-51,-9.84,-49),Vector3(-51,-9.84,34),Vector3(-60,-9.84,34),Color("28797d"),M.WATER,Vector3.UP)
	body.create(bank,"低渠",dye.mat)

func _wall_point(c: Vector3,side: Vector3,dist: float,h: float) -> Vector3:
	var p := c+side*dist+Vector3.UP*h
	p.x = clampf(p.x,-2047.91,2047.91)
	p.z = clampf(p.z,-2047.91,2047.91)
	return p

func _shape(s: Dictionary,index: int,signum: int) -> Array:
	var v: Vector3 = s.center[index]
	var axis: Vector3 = (s.right[index]-s.left[index]).normalized()*signum
	var p: Vector3 = (s.right[index] if signum==1 else s.left[index])
	var dist: float = s.distances[index]
	var depth: float = s.length-dist
	var deep: bool = not s.gate.is_empty() and depth < 78
	var curve := sin(dist*0.015+s.kind*0.97+signum*1.62)
	var fall := sin(dist*0.051+signum*2.5)
	var stony := 1.0-smoothstep(-0.71,0.91,curve)
	var onset := smoothstep(42,145,Vector2(v.x,v.z).length())
	if s.kind in [0,1]:
		onset = 0.0
	if deep:
		stony = 0.0
	var recess := lerpf(47.0,lerpf(8.2,43.0,stony),onset)+3.62*fall
	var head := lerpf(13.0,29.0+9.5*fall+16.0*stony,onset)
	if deep:
		recess = lerpf(3.6,recess,smoothstep(30.0,85.0,depth))
		head = lerpf(10.4,head,smoothstep(30.0,85.0,depth))
	var ext := -14.0-absf(5.2*fall)
	var side := [p,p+Vector3.DOWN*0.57,p+Vector3.DOWN*0.72+axis*0.49,
		_wall_point(p,axis,0.78+sin(dist*0.13)*0.49,ext),
		_wall_point(p,axis,recess+3.5,ext),
		_wall_point(p,axis,recess*0.9,2.0+fall*3.8),
		_wall_point(p,axis,recess*1.047,head*0.46),
		_wall_point(p,axis,recess*0.79,head*0.72),
		_wall_point(p,axis,recess*0.46,head),
		_wall_point(v,axis,0.0,head+3.0)]
	return side

func _rocks(pg: Dictionary) -> MeshInstance3D:
	var s: Dictionary = w.strips[pg.idx]
	var b := M.new()
	var tone: Color = BASALT[s.kind]
	var rand := RandomNumberGenerator.new()
	rand.seed = pg.number*9281+829
	var cl: Color = tone.lightened(0.077)
	for side in [-1,1]:
		for i in range(pg.a,pg.z):
			if not s.gate.is_empty() and i==s.center.size()-2:
				continue
			var u := _shape(s,i,side)
			var v := _shape(s,i+1,side)
			var cross_dir: Vector3 = (s.right[i]-s.left[i]).normalized()*side
			var p: Vector3 = s.center[i]
			var near: bool = p.length()<92 or s.kind<=1
			var junction := false
			for knot in w.branches:
				if p.distance_squared_to(knot)<3400:
					junction = true
					break
			for k in range(9):
				if k > 2 and (near or junction):
					continue
				var col := cl.darkened(rand.randf_range(0.035,0.22)) if k<4 else tone.darkened(rand.randf_range(0.01,0.29))
				var hint := cross_dir if k<=2 else -cross_dir
				if k>6:
					hint = Vector3.DOWN
				if k==3:
					var a: Vector3 = u[2]
					var q: Vector3 = v[2]
					a.y = p.y-5.1
					q.y = s.center[i+1].y-5.1
					var a2: Vector3 = u[5]
					var q2: Vector3 = v[5]
					a2.y = a.y
					q2.y = q.y
					b.quad(a,q,q2,a2,Color("286971").lerp(tone,0.33),M.WATER,Vector3.UP)
					continue
				b.quad(u[k],v[k],v[k+1],u[k+1],col,M.ROCK,hint)
			if not near and not junction and i%2==0 and p.length()>135 and maxf(absf(p.x),absf(p.z))<1982.0:
				var loc: Vector3 = u[5]
				loc.y = p.y-9.2
				var h := rand.randf_range(15.0,41.0)
				b.crag(loc,Vector3(4.42,h,4.65),i*23+side,tone,7,4)
			if s.kind<2 or junction:
				continue
			# 从断层手凿出来的低护壁，支路口必须留出横穿空隙。
			if i%2==1 and not near:
				b.spindle(u[0]-Vector3.UP*0.2,u[0]+Vector3.UP*1.04,0.186,cl,M.STONE,7,0.128)
	if s.kind>=2:
		for i in range(pg.a,pg.z):
			if not s.gate.is_empty() and i==s.center.size()-2:
				continue
			for lip in s.lips[i]:
				var start: Vector3 = lip[0]
				var end: Vector3 = lip[1]
				var h := Vector3.UP*0.78
				b.quad(start,end,end+Vector3.UP*0.38,start+Vector3.UP*0.38,tone,M.STONE,-lip[2])
				b.quad(start+h,end+h,end+h*1.18,start+h*1.18,M.TEA,M.WOOD,-lip[2])
				b.quad(start+h*1.18,end+h*1.18,end+h*1.18+lip[2]*0.085,start+h*1.18+lip[2]*0.085,M.CEDAR,M.WOOD,Vector3.UP)
				b.quad(start+Vector3.UP*0.33,start+Vector3.UP*0.96,start+Vector3.UP*0.96+start.direction_to(end)*0.104,start+Vector3.UP*0.33+start.direction_to(end)*0.104,M.CEDAR,M.WOOD,-lip[2])
	var result := b.create(bank, "岩廊_%03d" % pg.number,dye.mat)
	result.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return result

func _detail(pg: Dictionary) -> Node3D:
	var s: Dictionary = w.strips[pg.idx]
	var b := M.new()
	var parent := M.group(bank,"近岸_%03d" % pg.number)
	var rng := RandomNumberGenerator.new()
	rng.seed = pg.number*1934+743
	for i in range(pg.a,pg.z):
		if not s.gate.is_empty() and i>=s.center.size()-2:
			continue
		var p: Vector3 = s.center[i]
		var signum := 1 if i%2==0 else -1
		var side: Vector3 = (s.right[i]-s.left[i]).normalized()*signum
		var j: Vector3 = s.right[i] if signum==1 else s.left[i]
		if w.floor_y(j+side*1.3)!=-INF:
			continue
		if i%4==1:
			Props.post_lamp(b,j+side*0.086,-side,1.12,s.kind in [3,8])
		if i%2==0:
			Props.grass(b,j+side*0.04,pg.idx+i,1.36,s.kind in [5,9])
		if i%4==2 and p.length()>81:
			var tone: Color = BASALT[s.kind]
			b.crag(j+side*2.35-Vector3.UP*2.35,Vector3(1.97,2.96,1.88),pg.idx*531+i,tone,7,3)
			if s.kind in [4,7,5,2,6]:
				Props.bamboo(b,j+side*2.41,i*3842+pg.idx,1.06,s.kind in [2,7])
			elif s.kind in [3,8]:
				var q := j+side*1.35
				for k in 3:
					var t := q+Vector3.UP*(2.1+k*1.25)+side*k*0.24
					b.spindle(q,t,0.048,M.RED,M.WOOD,6)
					Props.lamp(b,t,0.74+k*0.12,k%2==0)
		if i%7==3 and p.length()>130:
			var at := j+side*0.3
			var fwd: Vector3 = p.direction_to(s.center[i+1])
			var tip := at+Vector3.UP*4.3
			b.spindle(at-Vector3.UP*0.45,tip,0.121,M.BAMBOO,M.WOOD,8,0.067)
			b.spindle(tip-fwd*0.18,tip+fwd*1.62,0.056,M.TEA,M.WOOD,6)
			var banner := dye.fabric(parent,"路引绫_%d"%i,tip+fwd*0.77-Vector3.UP*0.062,1.48,1.84,s.kind%6,(s.kind+i)%4)
			banner.rotation.y = atan2(-fwd.z,fwd.x)
	if not b.parts.is_empty():
		b.create(parent,"拾级灯与林",dye.mat)
	return parent

func refresh(q: Vector3,force: bool=false) -> void:
	if not force and last.distance_squared_to(q)<225:
		return
	last = q
	active_pages = 0
	for pg in rock_batches:
		var d: float = q.distance_to(pg.at)-pg.radius
		var horizon := 275.0 if dye.low else FOG_RANGE
		if d<horizon:
			active_pages+=1
			if pg.shell==null:
				pg.shell = _rocks(pg)
				build_count+=1
		elif d>horizon+46 and pg.shell!=null:
			pg.shell.queue_free()
			pg.shell=null
		if d<(72.0 if dye.low else 153.0):
			if pg.detail==null:
				pg.detail = _detail(pg)
		elif d>(86.0 if dye.low else 177.0) and pg.detail!=null:
			pg.detail.queue_free()
			pg.detail=null
