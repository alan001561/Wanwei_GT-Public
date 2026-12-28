extends Node3D
class_name SaltVillageModule

const Land := preload("relief.gd")
const Craft := preload("craft.gd")
const Millwork := preload("millwork.gd")
const Finish := preload("salt.gdshader")
const FOCUS := Land.ORIGIN
const CREAM := Color("f3e4c8")
const SLATE := Color("897769")
const OAK := Color("78442d")
const LACQUER := Color("413033")
const VERDIGRIS := Color("307776")
const TILE := Color("b95637")
const AMBER := Color("ffbc59")
const SALT := Color("fff6eb")
# 器物沿用原有合批；A 通道分辨竹篾、釉陶、木柄、包铜。
const REED := Color("d5a052",0.125)
const CELADON := Color("29827b",0.25)
const HAFT := Color("9c5934",0.50)
const BRASS := Color("d79544",0.75)
const ROAD_TOP := 0.055
const APPROACH := [Vector2(-76,-68),Vector2(-44,-36)]

var land := Land.new()
var site := Node3D.new()
var detail := Node3D.new()
var body := StaticBody3D.new()
var blocks: Array[Rect2] = []
var hooks: Array[Dictionary] = []
var finishes := {}
var grit := Craft.new()
var stone := Craft.new()
var wood := Craft.new()
var plaster := Craft.new()
var clay := Craft.new()
var glass := Craft.new()
var water := Craft.new()
var trim := Craft.new()
var wheel := Node3D.new()
var sails := Node3D.new()
var drive := Node3D.new()
var runner := Node3D.new()
var _phase := 0.0
var _lift_phase := 0.0
var _incline := Basis.IDENTITY
var _focus := FOCUS
var _night := 0.0
var _low := false

func _ready() -> void:
	site.position = FOCUS
	site.name = "GuimiTerraces"
	add_child(site)
	body.name = "StoneAndTimber"
	site.add_child(body)
	detail.name = "NearCarving"
	site.add_child(detail)
	for key in ["limestone", "oak", "clay", "plaster", "paving", "window", "liquid", "fabric"]:
		var mat := ShaderMaterial.new()
		mat.shader = Finish
		if key in ["liquid","fabric","window","paving"]:
			mat.set_shader_parameter(key, true)
		if key == "liquid":
			mat.set_shader_parameter("pan_size", Land.PAN)
			mat.set_shader_parameter("cut_corner", Land.CORNER)
		mat.set_shader_parameter("simple", not detail.visible)
		mat.set_shader_parameter("grain", 0.21 if key in ["limestone","paving","oak"] else 0.095)
		mat.set_shader_parameter("polish", 0.54 if key in ["oak","clay"] else 0.88)
		finishes[key] = mat
	var terrain := MeshInstance3D.new()
	terrain.name = "FourQuarters"
	terrain.mesh = land.ground_mesh()
	terrain.material_override = finishes.limestone
	site.add_child(terrain)
	_shape(terrain.mesh.create_trimesh_shape(), Vector3.ZERO)
	_roads()
	_salterns()
	_hamlet()
	_mill()
	_workshop()
	_orchard()
	_register()
	grit.finish(site, "FlagstoneWays", finishes.paving)
	stone.finish(site, "SeaDikes", finishes.limestone)
	wood.finish(site, "TimberAndTools", finishes.oak)
	plaster.finish(site, "WhitewashedWalls", finishes.plaster)
	clay.finish(site, "PantileRoofs", finishes.clay)
	glass.finish(site, "AmberLattice", finishes.window)
	water.finish(site, "BrineMirrors", finishes.liquid).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trim.finish(detail, "SaltBloomAndFittings", finishes.plaster)
	set_night(_night)
	set_focus(_focus)

func _process(delta: float) -> void:
	# 主轮转两圈、从轮转三圈才同相复位。远处停转不追帧，不累积矩阵误差。
	_phase = fposmod(_phase+0.31*delta,TAU*2.0)
	_lift_phase = fposmod(_lift_phase+0.48*delta,TAU)
	sails.basis = Basis(Vector3.UP,-PI/2)*Basis(Vector3.BACK,-_phase)
	drive.basis = _incline*Basis(Vector3.UP,_phase*Millwork.RATIO)
	runner.basis = Basis(Vector3.UP,_phase*Millwork.RATIO)
	wheel.basis = Basis(Vector3.BACK,-_lift_phase)

func set_focus(p: Vector3) -> void:
	_focus = p
	var distance := (p - FOCUS).length_squared()
	var near_carving := not _low and distance < 380.0 * 380.0
	if detail.visible != near_carving:
		detail.visible = near_carving
		for mat: ShaderMaterial in finishes.values():
			mat.set_shader_parameter("simple", not near_carving)
	set_process(distance < 550.0 * 550.0)

func set_night(amount: float) -> void:
	_night = clampf(amount, 0.0, 1.0)
	for mat: ShaderMaterial in finishes.values():
		mat.set_shader_parameter("dusk", _night)

func set_low_detail(enabled: bool) -> void:
	_low = enabled
	set_focus(_focus)

func floor_height(p: Vector3) -> float:
	var v := p - FOCUS
	if not Land.contains(v.x, v.z):
		return -INF
	if _on_pier(v.x, v.z):
		return Land.BASE + ROAD_TOP
	var y := land.height(v.x,v.z)
	if y < 0.0:
		return -INF
	if v.x >= -100 and v.x <= 142 and absf(v.z-40) <= 5.0:
		return y + ROAD_TOP
	if v.z>34 and v.z<35 and _dike_opening(v.x):
		return y+ROAD_TOP*(v.z-34.0)
	if v.x >= 0 and v.x <= 142 and (absf(v.z) <= 3 or absf(v.z+54) <= 2):
		return y + ROAD_TOP
	return y

func blocked(p: Vector3) -> bool:
	var v := p - FOCUS
	if not Land.contains(v.x, v.z):
		return false
	var q := Vector2(v.x,v.z)
	for box in blocks:
		if box.has_point(q):
			return true
	if q.distance_squared_to(Land.MILL) <= 5.4 * 5.4:
		return true
	if v.x < -10 and v.x > -102:
		for x: float in Land.BASINS:
			for z: float in Land.ROWS:
				var d := (q - Vector2(x,z)).abs() - Land.PAN
				if d.x <= 0.7 and d.y <= 0.7 and d.x + d.y <= 1.4 - Land.CORNER:
					return true
	return false

func anchors() -> Array:
	return hooks.duplicate(true)

func _shape(shape: Shape3D, at: Vector3) -> void:
	var c := CollisionShape3D.new()
	c.shape = shape
	c.position = at
	body.add_child(c)

func _box_shape(center: Vector3, size: Vector3, obstacle := true) -> void:
	var box := BoxShape3D.new()
	box.size = size
	_shape(box,center)
	if obstacle:
		var span := Vector2(size.x,size.z)
		blocks.append(Rect2(Vector2(center.x,center.z) - span*0.5,span))

func _hook(suffix: String, kind: String, x: float, z: float) -> void:
	var p := FOCUS + Vector3(x,0,z)
	p.y = floor_height(p)
	hooks.append({"id":"12_salt_" + suffix,"kind":kind,"position":p})

func _register() -> void:
	_hook("focus_crossing","tile_focus",0,0)
	_hook("salt_dock","cargo_dock",-116,40)
	_hook("wide_cargo_route","road",4,40)
	_hook("windmill","windmill",26,-6)
	_hook("indoor_corridor","indoor_corridor",80,0)
	_hook("moon_tea","tea_platform",136,0)
	_hook("mochi_workshop","production",54,8)
	_hook("harvest","salt",-26,26)
	_hook("osmanthus","honey",52,28)
	_hook("quern","milling",17,-12)
	_hook("granary","warehouse",-50,48)
	_hook("market","stall",-3,32)
	_hook("inn","inn",110,9)
	_hook("return","old_dike",90,-54)
	_hook("waterwheel","brine_lift",-100,-31)
	for gate in [["WS",-9344,4096],["SW",-4096,10496]]:
		hooks.append({"id":"12_salt_"+str(gate[0]).to_lower()+"_gate","kind":"water_gate",
			"position":Vector3(gate[1],0,gate[2]),"edge_id":"gt_gate_"+gate[0],"width_m":128})

func _on_pier(x: float, z: float) -> bool:
	return x >= -124 and x < -100 and absf(z-40) <= 5

func _dike_opening(x: float) -> bool:
	for opening: Vector2 in APPROACH:
		if x>=opening.x and x<opening.y:
			return true
	return false

func _roads() -> void:
	for lane: Vector2 in Land.LANES:
		var start := -100 if lane.y == 5 else 0
		for x in range(start,142,2):
			var a := Vector3(x,land.height(x,lane.x)+ROAD_TOP,lane.x)
			var b := Vector3(x+2,land.height(x+2,lane.x)+ROAD_TOP,lane.x)
			for j in int(lane.y):
				if lane.x==40 and x < -38 and j==0:
					grit.beam(a+Vector3(0,-0.06,-3.5),b+Vector3(0,-0.06,-3.5),0.986,0.12,Color("cbb59b"))
					continue
				var offset := Vector3.BACK * (j*2 - lane.y + 1)
				grit.beam(a+offset-Vector3.UP*0.06,b+offset-Vector3.UP*0.06,1.986,0.12,
					Color("cbb59b").darkened(0.028*posmod(x+3*j,5)))
		for side in [-1,1]:
			var z: float = lane.x + side * (lane.y+0.32)
			for x in range(start,142,4):
				var end := mini(x+4,142)
				if lane.x==40 and side<0 and _dike_opening(x):
					continue
				stone.stone(Vector3(x,land.height(x,z)+0.16,z),Vector3(end,land.height(end,z)+0.16,z),0.54,0.38,SLATE)
		var top := Land.BASE + ROAD_TOP
		var slope := atan((Land.TOP-Land.BASE)/136.0)
		var ramp := BoxShape3D.new()
		ramp.size = Vector3(136/cos(slope),0.14,lane.y*2)
		_shape(ramp, Vector3(68,(Land.BASE+Land.TOP)*0.5+ROAD_TOP-0.07/cos(slope),lane.x))
		body.get_child(-1).rotation.z = slope
		_box_shape(Vector3(139,Land.TOP+ROAD_TOP-0.07,lane.x),Vector3(6,0.14,lane.y*2),false)
		if start < 0:
			_box_shape(Vector3(-50,top-0.07,lane.x),Vector3(100,0.14,lane.y*2),false)
	_road_apron()
	var deck := Land.BASE+ROAD_TOP
	_box_shape(Vector3(-112,deck-0.18,40),Vector3(24,0.36,10),false)
	for i in 48:
		var p := Vector3(-123.75+i*0.5,deck-0.12,40)
		wood.beam(p-Vector3.BACK*5,p+Vector3.BACK*5,0.481,0.24,OAK.lightened((i%5)*0.05))
	for z in [35.4,44.6]:
		wood.beam(Vector3(-124,1.51,z),Vector3(-100,1.51,z),0.44,0.52,LACQUER)
		for x in range(-123,-99,5):
			wood.spindle(Vector3(x,-5,z),Vector3(x,2.65,z),0.34,0.25,OAK)
			wood.spindle(Vector3(x,2.34,z),Vector3(x,2.54,z),0.28,0.28,CREAM)
			_box_shape(Vector3(x,0,z),Vector3(0.62,5.3,0.62))
	# 每道挡土墙在三条路上各留一处贯通切口。
	for i in Land.LIFTS.size():
		var x: int = Land.LIFTS[i]
		for span: Vector2 in [Vector2(-64,-58),Vector2(-50,-5),Vector2(5,33),Vector2(47,62)]:
			var h := Land.BASE + Land.RISE*(i+1)
			_box_shape(Vector3(x,h-2.08,(span.x+span.y)*0.5),Vector3(4,4.64,span.y-span.x))
			for tier in 4:
				var a := span.x
				while a < span.y:
					var b := minf(span.y,a+3.8+sin(a*3.7+tier)*0.65)
					if span.y-b < 1.0:
						b = span.y
					var y := h-3.15+tier*1.14
					var u := x-1.48+tier*0.39
					stone.stone(Vector3(u,y,a),Vector3(u,y,b),1.44,1.24,SLATE.lightened(0.1+0.08*cos(a*5.3)))
					a = b

func _road_apron() -> void:
	# 货路北缘 z=35 切过 2 m 网格的对角线，z=36 才落到旧水平承台。
	# 保留原承台；仅给尚未落平的 1 m 石裙补同剖分支承。
	var faces := PackedVector3Array()
	for x in range(-100,-38,2):
		var a := _foot(x,35,ROAD_TOP)
		var m := _foot(x+1,35,ROAD_TOP)
		var b := _foot(x+2,35,ROAD_TOP)
		var c := _foot(x,36,ROAD_TOP)
		var d := _foot(x+2,36,ROAD_TOP)
		var tone := Color("cbb59b").darkened(0.028*posmod(x,5))
		var panel := PackedVector3Array([a,m,d,a,d,c,m,b,d])
		faces.append_array(panel)
		for i in [0,3,6]:
			grit.triangle(panel[i],panel[i+1],panel[i+2],tone,Vector3.UP)
		if not _dike_opening(x):
			for p: Vector3 in [a,m]:
				var q := m if p==a else b
				grit.face(p,q,q-Vector3.UP*0.065,p-Vector3.UP*0.065,SLATE,Vector3.FORWARD)
	for opening: Vector2 in APPROACH:
		for x in range(int(opening.x),int(opening.y),2):
			var a := _foot(x,34,0.0)
			var b := _foot(x+2,34,0.0)
			var c := _foot(x,35,ROAD_TOP)
			var m := _foot(x+1,35,ROAD_TOP)
			var d := _foot(x+2,35,ROAD_TOP)
			var lip := PackedVector3Array([a,b,m,m,b,d,a,m,c])
			faces.append_array(lip)
			for i in [0,3,6]:
				grit.triangle(lip[i],lip[i+1],lip[i+2],Color("ac9883"),Vector3.UP)
	var support := ConcavePolygonShape3D.new()
	support.set_faces(faces)
	_shape(support,Vector3.ZERO)

func _salterns() -> void:
	for col in 3:
		var x: float = Land.BASINS[col]
		var y := Land.brine(col)
		for row in 3:
			var z: float = Land.ROWS[row]
			var mid := Vector3(x,y,z)
			# 顶点色 A 仅作工序标签（井 0、沟 0.2、三列池 0.5/0.75/1），不混透明。
			var tint: Color = [Color("228e8d"),Color("c45c68"),Color("e49582")][col]
			_pool(mid,Color(tint.lightened(row*0.036),0.5+0.25*col))
			if col < 2:
				_crossing(x+15,z,y)
			else:
				_tail_gate(z,y)
			if col == 0:
				var lip := mid+Vector3(-10,0.44,0)
				_flume(Vector3(-101,3.92-(z+40)*0.003,z),lip)
				_cascade(lip,mid+Vector3(-9.18,0,0))
	for pair in [[-101,3.92,3.749],[-9,1.98,1.8375]]:
		_flume(Vector3(pair[0],pair[1],-40),Vector3(pair[0],pair[2],17))
	for z in range(-40,18,5):
		wood.spindle(Vector3(-101,land.height(-101,z)-0.28,z),Vector3(-101,3.55-0.003*(z+40),z),0.22,0.18,OAK)
	_waterlift()

func _crossing(x: float,z: float,y: float) -> void:
	# 闸下行水，堤上通行。石板沿原高度场两个三角形的剖分铺，不叠加路面碰撞。
	for side in [-1.0,1.0]:
		var h: float = y if side < 0 else y-0.48
		var p := Vector3(x+side*3.52,h,z)
		var bar := p+Vector3.UP*(0.48 if side>0 else 0.32)
		wood.beam(bar-Vector3.BACK*1.1,bar+Vector3.BACK*1.1,0.23,0.22,LACQUER)
		var sill := Vector3(x+side*3.04,h+(0.27 if side>0 else 0.075),z)
		stone.stone(sill-Vector3.BACK*0.65,sill+Vector3.BACK*0.65,0.20,0.51,SLATE)
		for s in [-1.0,1.0]:
			var post: Vector3 = p+Vector3.BACK*s*0.91
			wood.spindle(post-Vector3.UP*0.44,post+Vector3.UP*0.89,0.13,0.105,HAFT,8)
			trim.spindle(post+Vector3.UP*0.78,post+Vector3.UP*0.91,0.119,0.115,BRASS,8,false,true)
			if s<0:
				_gauge(post,side)
			elif side>0:
				_octave_lamp(post)
	_cover(x-3,x+3,z)
	_cascade(Vector3(x+3.12,y-0.21,z),Vector3(x+4.13,y-0.48,z))

func _gauge(post: Vector3,side: float) -> void:
	# 朝向堤心。每格 8 厘米；下游的长铜线对齐上游水位。
	var face := post-Vector3.RIGHT*side*0.13
	var w := Vector3.BACK*0.134
	var high := Vector3.UP*0.79
	wood.face(face-w,face+w,face+w+high,face-w+high,CREAM,Vector3.LEFT*side)
	for tick in range(1,10):
		var p := face-Vector3.RIGHT*side*0.006+Vector3.UP*(tick*0.08)
		var h := Vector3.UP*(0.032 if tick==6 else 0.014)
		var u := w*(0.95 if tick==6 else (0.67 if tick%3==0 else 0.42))
		trim.face(p-u,p+u,p+u+h,p-u+h,BRASS if tick==6 else LACQUER,Vector3.LEFT*side)

func _octave_lamp(post: Vector3) -> void:
	# 枝头八瓣桂灯。共享窗纸批次，UV.x 偏置区分灯与室内窗格。
	var bulb := post+Vector3.UP*2.01
	wood.spindle(post+Vector3.UP*0.89,bulb-Vector3.UP*0.33,0.085,0.057,HAFT,8,false,false)
	wood.spindle(bulb-Vector3.UP*0.41,bulb-Vector3.UP*0.31,0.115,0.238,BRASS,8)
	for k in 8:
		var a := Vector3.RIGHT.rotated(Vector3.UP,k*TAU/8.0)
		var b := a.rotated(Vector3.UP,TAU/8.0)
		for side: float in [-1.0,1.0]:
			var end := bulb+Vector3.UP*0.31*side
			var tint := Color(AMBER,0.08+0.12*sin(post.z)*sin(post.z))
			glass.face(bulb+a*0.32,bulb+b*0.32,end+b*0.21,end+a*0.21,tint,a+b)
			glass.uv.append_array(PackedVector2Array([Vector2(3,0),Vector2(5,0),Vector2(5,side),Vector2(3,side)]))
			trim.spindle(bulb+a*0.32,end+a*0.21,0.014,0.011,LACQUER,4,false,false)
	clay.spindle(bulb+Vector3.UP*0.31,bulb+Vector3.UP*0.505,0.405,0.09,CELADON,8)
	wood.spindle(bulb+Vector3.UP*0.5,bulb+Vector3.UP*0.631,0.096,0.026,BRASS,8)

func _foot(x: float,z: float,offset: float) -> Vector3:
	return Vector3(x,land.height(x,z)+offset,z)

func _cover(start: float,end: float,z: float) -> void:
	# 每块跨距内地面只沿 X 变化。湿缝下沉，盖板与邻板共边，避免远景穿漏。
	var a := start
	while a<end:
		var b := minf(end,2.0*(floorf(a*0.5)+1.0))
		for k in 4:
			var v := z-1.1+k*0.55
			var p := _foot(a,v,0.005)
			var q := _foot(b,v,0.005)
			var seam := Vector3.BACK*0.025
			var span := Vector3.BACK*0.55
			var tone := Color("aea493").darkened(0.05*posmod(int(a)+k,3))
			grit.face(p,q,q+seam,p+seam,SLATE.darkened(0.28),Vector3.UP)
			grit.face(p+seam,q+seam,q+span,p+span,tone,Vector3.UP)
		a = b

func _tail_gate(z: float,level: float) -> void:
	var gate := Vector3(-14.22,level+0.21,z)
	wood.beam(gate-Vector3.BACK*0.92,gate+Vector3.BACK*0.92,0.24,0.19,HAFT)
	var end := 1.98-(z+40)*0.0025
	# 出池闸和排渠各留一截可见槽。中间是老堤的有压暗涵，不在通道上架明渠。
	_cascade(Vector3(-14.06,level,z),Vector3(-13.42,2.022,z),false)
	_cover(-13.3,-10.7,z)
	_flume(Vector3(-10.2,2.005,z),Vector3(-9,end,z))
	_cascade(Vector3(-10.51,2.013,z),Vector3(-10.2,2.005,z),false)
	for x: float in [-13.4,-10.58]:
		var lip := Vector3(x,2.065,z)
		stone.stone(lip-Vector3.BACK*0.75,lip+Vector3.BACK*0.75,0.17,0.64,SLATE)
		for s: float in [-1,1]:
			var post := lip+Vector3.BACK*0.59*s
			wood.spindle(_foot(x,post.z,-0.085),post+Vector3.UP*0.37,0.092,0.077,HAFT,7)

func _cascade(a: Vector3,b: Vector3,foam := true) -> void:
	# 一张折带表示连续卤水，局部 UV 沿弧长走，末端压到池面，不用粒子或透明层。
	var prev := a
	var r := Vector3.BACK*0.47
	var run := 0.0
	for k in range(1,7):
		var t := k/6.0
		var next := a.lerp(b,t)
		next.y = lerpf(a.y,b.y,t*t)
		var s := Vector3.BACK*(0.47-0.075*sin(t*PI)+0.045*t)
		var stop := run+prev.distance_to(next)
		var tint := Color("a7d6bf",0.30) if foam else Color("b57560",0.2)
		water.face(prev-r,next-s,next+s,prev+r,tint,Vector3.UP)
		water.uv.append_array(PackedVector2Array([Vector2(run,-1),Vector2(stop,-1),Vector2(stop,1),Vector2(run,1)]))
		prev = next
		r = s
		run = stop
	for side: float in [-1,1]:
		var lip := a+Vector3.BACK*0.48*side
		trim.spindle(lip-Vector3.UP*0.115,lip+Vector3.UP*0.12,0.058,0.044,BRASS,6)

func _flume(a: Vector3,b: Vector3) -> void:
	var side := (b-a).cross(Vector3.UP).normalized()
	stone.beam(a-Vector3.UP*0.22,b-Vector3.UP*0.22,1.0,0.36,SLATE)
	for sign_side in [-1,1]:
		var offset: Vector3 = side*0.54*sign_side
		wood.beam(a+offset,b+offset,0.16,0.4,OAK)
	var run := a.distance_to(b)
	water.face(a-side*0.47,b-side*0.47,b+side*0.47,a+side*0.47,Color("489b99",0.2),Vector3.UP)
	water.uv.append_array(PackedVector2Array([Vector2(0,-1),Vector2(run,-1),Vector2(run,1),Vector2(0,1)]))
	var mid := (a+b)*0.5
	_box_shape(mid-Vector3.UP*0.25,Vector3(absf(b.x-a.x)+1,0.92,absf(b.z-a.z)+1))

func _pool(mid: Vector3, tint: Color) -> void:
	var w := Land.PAN.x
	var d := Land.PAN.y
	var c := Land.CORNER
	var ring := [Vector3(-w+c,0,-d),Vector3(w-c,0,-d),Vector3(w,0,-d+c),Vector3(w,0,d-c),
		Vector3(w-c,0,d),Vector3(-w+c,0,d),Vector3(-w,0,d-c),Vector3(-w,0,-d+c)]
	var hull := PackedVector3Array()
	for i in 8:
		var a: Vector3 = mid + ring[i]
		var b: Vector3 = mid + ring[(i+1)%8]
		var edge := Vector3.UP.cross(b-a).normalized()
		water.triangle(mid,a,b,tint,Vector3.UP)
		water.uv.append_array(PackedVector2Array([Vector2.ZERO,Vector2(a.x-mid.x,a.z-mid.z),Vector2(b.x-mid.x,b.z-mid.z)]))
		for y in [-0.55,0.38]:
			hull.append(ring[i] + Vector3(signf(ring[i].x)*0.7,y,signf(ring[i].z)*0.7))
		if i==2 or i==6:
			var center := (a+b)*0.5
			var gap := a.direction_to(b)*0.64
			_bank(a,center-gap,edge,i)
			_bank(center+gap,b,edge,i+1)
		else:
			_bank(a,b,edge,i)
	var shape := ConvexPolygonShape3D.new()
	shape.points = hull
	_shape(shape,mid)

func _bank(a: Vector3,b: Vector3,edge: Vector3,key: int) -> void:
	var count := ceili(a.distance_to(b)/3.45)
	for j in count:
		var p := a.lerp(b,float(j)/count)
		var q := a.lerp(b,float(j+1)/count)
		var cap := edge*0.27+Vector3.UP*0.24
		stone.stone(p+cap,q+cap,0.87,0.67,Color(Color("c4a991").lightened(0.08*sin(j+key)),0.94))

func _waterlift() -> void:
	wheel.name = "TidalNoria"
	wheel.position = Vector3(-108,1.77,-38)
	site.add_child(wheel)
	var rim := Craft.new()
	var axis := Vector3.BACK
	rim.spindle(-axis*1.56,axis*1.56,0.21,0.21,OAK)
	for i in 16:
		var p := Vector3.RIGHT.rotated(axis, i*TAU/16)
		var q := p.rotated(axis,TAU/16)
		for k in [-0.67,0.67]:
			rim.beam(p*2.28+axis*k,q*2.28+axis*k,0.18,0.18,OAK)
			if i%2 == 0:
				rim.beam(axis*k,p*2.28+axis*k,0.12,0.15,LACQUER)
		rim.beam(p*2.24-axis*0.76,p*2.24+axis*0.76,0.38,0.15,Color("bd7951"))
		rim.spindle(p*2.00,p*2.19+(q-p)*0.34,0.13,0.23,VERDIGRIS,8)
	rim.finish(wheel,"Dippers",finishes.oak)
	for k in [-1.26,1.26]:
		var axle: Vector3 = wheel.position+axis*k
		wood.spindle(axle-Vector3.UP*7,axle+Vector3.UP*0.45,0.26,0.18,OAK)
		wood.beam(axle,axle+Vector3(5,0,0),0.34,0.33,LACQUER)
		wood.beam(axle-Vector3.UP*1.2,axle+Vector3(3,0,0),0.23,0.23,OAK)
	_box_shape(wheel.position,Vector3(5.3,5.3,3.2))
	_flume(Vector3(-106.4,4.02,-38),Vector3(-101,3.914,-38))
	for x in [-104,-101]:
		wood.spindle(Vector3(x,-1,-38),Vector3(x,3.75,-38),0.26,0.18,OAK)
	# 末池卤水经南侧暗涵穿过低堰，在西侧出海。
	_flume(Vector3(-9,1.8375,17),Vector3(-9,1.815,26))
	_flume(Vector3(-102,1.12,27),Vector3(-112,0.2,27))
	for z in [26.0,28.0]:
		stone.stone(Vector3(-104,1.62,z),Vector3(-111,0.66,z),0.86,1.76,SLATE)

func _hamlet() -> void:
	# 房基留出各级石墙与雨水明沟。白墙、底层木廊和高窗交替。
	for row in [[-50,57,17,13,1],[-27,59,12,12,1],[6,21,7,12,1],
			[25,18,12,13,2],[28,-36,13,10,1],[54,17,13,14,2],[50,-20,10,11,2],
			[57,-37,12,10,1],[82,19,14,15,2],[84,-26,12,17,2],
			[111,18,13,13,3],[107,-15,11,12,1],[113,-36,11,10,2],
			[132,19,8,13,1],[132,-24,8,11,2]]:
		var x: float = row[0]
		var z: float = row[1]
		_house(Vector3(x,land.height(x,z),z),row[2]*0.5,row[3]*0.5,row[4])
	_passage()

func _house(p: Vector3, a: float, b: float, levels: int) -> void:
	var h := levels*3.72+0.64
	_box_shape(p+Vector3.UP*(h*0.5-0.32),Vector3(a*2,h+0.64,b*2))
	var wash := CREAM.lerp(Color("ebc99a"),0.24+0.21*sin(p.z))
	for side in [-1.0,1.0]:
		var end := p+Vector3(0,0,b*side)
		var front := p+Vector3(a*side,0,0)
		stone.beam(end-Vector3(a,0.16,0),end+Vector3(a,-0.16,0),0.62,1.55,SLATE)
		stone.beam(front-Vector3(0,0.16,b),front+Vector3(0,-0.16,b),0.62,1.55,SLATE)
		var u := Vector3.RIGHT*a
		var v := Vector3.BACK*b
		var high := Vector3.UP*h
		plaster.face(end-u,end+u,end+u+high,end-u+high,wash,Vector3.BACK*side)
		plaster.triangle(end+high-u,end+high+u,end+high+Vector3.UP*2.2,wash,Vector3.BACK*side)
		plaster.face(front-v,front+v,front+v+high,front-v+high,wash,Vector3.RIGHT*side)
		for corner in [-1.0,1.0]:
			var post: Vector3 = front+v*corner
			wood.spindle(post,post+high,0.23,0.17,LACQUER,8)
		for f in levels:
			var sill := Vector3.UP*(0.6+3.72*f)
			wood.beam(front+sill-v,front+sill+v,0.4,0.26,OAK)
			wood.beam(end+sill-u,end+sill+u,0.4,0.26,OAK)
			for j in [-1.0,0.0,1.0]:
				var center := front+sill+Vector3(0.07*side,1.69,b*j*0.62)
				if side < 0 and j == 0 and f == 0:
					wood.beam(center-Vector3.UP*2.26,center+Vector3.UP*0.55,2.1,0.26,OAK)
					wood.spindle(center+Vector3(-0.23,0.03,0),center+Vector3(-0.23,0.19,0),0.12,0.12,AMBER)
				else:
					_lattice(center,Vector3.BACK)
			for j in [-0.46,0.46]:
				_lattice(end+sill+Vector3(a*j,1.65,side*0.07),Vector3.RIGHT)
		if side < 0 and levels > 1:
			var balcony := front+Vector3(-1.52,4.26,0)
			wood.beam(balcony-v,balcony+v,0.36,0.32,LACQUER)
			wood.beam(balcony-v+Vector3.UP,balcony+v+Vector3.UP,0.15,0.14,OAK)
			for j in range(-int(b),int(b)+1):
				var joist := balcony+Vector3.BACK*j
				wood.beam(joist,joist+Vector3.RIGHT*1.65,0.97,0.16,OAK)
				wood.beam(joist,joist+Vector3.UP,0.1,0.1,OAK)
				if j%3 == 0:
					wood.beam(joist,joist+Vector3(1.52,-1.3,0),0.18,0.17,OAK)
	_roof(p+Vector3.UP*h,a+1.3,b+1.2,2.32)

func _lattice(p: Vector3, axis: Vector3) -> void:
	var u := axis*0.92
	var h := Vector3.UP*0.83
	var light := 0.5+0.5*sin(p.x*1.73+p.z*2.51+p.y*0.63)
	glass.face(p-u-h,p+u-h,p+u+h,p-u+h,Color(AMBER,light),axis.cross(h))
	glass.uv.append_array(PackedVector2Array([Vector2(-1,-1),Vector2(1,-1),Vector2.ONE,Vector2(-1,1)]))
	for k in [-1.0,0.0,1.0]:
		wood.beam(p+u*k-h,p+u*k+h,0.12,0.12,LACQUER)
		wood.beam(p+h*k-u,p+h*k+u,0.12,0.11,OAK)

func _roof(p: Vector3, a: float, b: float, h: float) -> void:
	var color := TILE.lerp(Color("653938"),0.36+0.27*sin(p.x))
	var count := ceili(2*b/0.78)
	for i in count:
		var z0 := -b+2*b*i/count
		var z1 := -b+2*b*(i+1)/count
		for s in [-1.0,1.0]:
			var a0 := p+Vector3(0,h,z0)
			var a1 := p+Vector3(0,h,z1)
			for k in [0.54,1.0]:
				var y: float = h*pow(1.0-k,1.5)
				var b0 := p+Vector3(s*a*k,y+0.56*k*pow(z0/b,6),z0)
				var b1 := p+Vector3(s*a*k,y+0.56*k*pow(z1/b,6),z1)
				clay.face(a0,a1,b1,b0,color.lightened(0.028*(i%4)),Vector3.UP)
				clay.beam(a0,b0,0.14,0.15,color.lightened(0.15))
				if k == 1.0:
					wood.beam(b0-Vector3.UP*0.13,b1-Vector3.UP*0.13,0.23,0.29,LACQUER)
				a0=b0
				a1=b1
	var peak := p+Vector3.UP*h
	clay.spindle(peak-Vector3.BACK*(b+0.35),peak+Vector3.BACK*(b+0.35),0.26,0.26,color,8)

func _passage() -> void:
	var ceiling := Land.ramp(91)+4.1
	for side in [-1.0,1.0]:
		var z: float = side*3.86
		var a := Vector3(71,Land.ramp(71)-0.35,z)
		var b := Vector3(91,Land.ramp(91)-0.35,z)
		var c := Vector3(91,ceiling,z)
		var d := Vector3(71,ceiling,z)
		plaster.face(a,b,c,d,CREAM,Vector3.BACK*side)
		_box_shape((a+c)*0.5,Vector3(20,ceiling-a.y,0.48))
		wood.beam(d,c,0.68,0.53,OAK)
		for x in range(71,92,4):
			var p := Vector3(x,Land.ramp(x),z)
			wood.spindle(p-Vector3.UP*0.34,Vector3(x,ceiling,z),0.34,0.22,OAK)
			if x<91:
				_lattice(p+Vector3(2,2.48,-side*0.12),Vector3.RIGHT)
	for x in [71,79,87,91]:
		wood.beam(Vector3(x,ceiling,-4.3),Vector3(x,ceiling,4.3),0.4,0.46,OAK)
	_roof(Vector3(81,ceiling,0),11.45,5.1,2.56)
	_box_shape(Vector3(81,ceiling+0.3,0),Vector3(22,0.55,10),false)
	# 顶台留出中轴步道，餐桌面向盐田。
	_roof(Vector3(137,Land.TOP+4.65,0),7.6,7.5,2.45)
	for x in [131,143]:
		for z in [-6,6]:
			var p := Vector3(x,land.height(x,z),z)
			wood.spindle(p-Vector3.UP*0.45,Vector3(x,Land.TOP+4.72,z),0.32,0.24,OAK)
			_box_shape(p+Vector3.UP*2,Vector3(0.62,5,0.62))
	for z in [-4.5,4.5]:
		var p := Vector3(137,land.height(137,z),z)
		wood.spindle(p,p+Vector3.UP*0.87,0.42,0.26,OAK)
		wood.spindle(p+Vector3.UP*0.87,p+Vector3.UP,1.12,1.16,LACQUER,16)
		_box_shape(p+Vector3.UP*0.5,Vector3(2.15,1,2.15))
		_shared_plate(p+Vector3.UP,z<0)
		for k in 5:
			var cup := p+Vector3.UP+Vector3.RIGHT.rotated(Vector3.UP,k*TAU/5)*0.74
			trim.spindle(cup,cup+Vector3.UP*0.18,0.09,0.15,CREAM)
			trim.spindle(cup+Vector3.UP*0.18,cup+Vector3.UP*0.19,0.12,0.12,OAK)

func _shared_plate(base: Vector3,salted: bool) -> void:
	# 五瓣分席，青釉盘沿在杯圈内；咸口露夹心，甜口收一层薄桂蜜。
	var rim := base+Vector3.UP*0.064
	clay.spindle(base,rim,0.34,0.499,CELADON,20,false,true)
	clay.spindle(rim,rim+Vector3.UP*0.017,0.5,0.51,BRASS,20,false,false)
	clay.spindle(rim+Vector3.UP*0.017,rim+Vector3.UP*0.023,0.51,0.482,CELADON,20,false,false)
	clay.spindle(rim+Vector3.UP*0.023,rim,0.482,0.455,CELADON,20,false,false)
	for k in 5:
		var dir := Vector3.RIGHT.rotated(Vector3.UP,TAU*k/5)
		var center := rim+dir*0.263
		var middle := center+Vector3.UP*0.058
		var top := center+Vector3.UP*0.132
		var honey := Color("eaa249") if not salted else Color("c37a53")
		clay.spindle(center,middle,0.132,0.143,CREAM,10,false,false)
		clay.spindle(middle,middle+Vector3.UP*0.022,0.143,0.14,honey,10,false,false)
		clay.spindle(middle+Vector3.UP*0.022,top,0.14,0.123,SALT if salted else Color("f8ce85"),10,false,true)
		for petal in 4:
			var blade := dir.rotated(Vector3.UP,PI*petal*0.5)
			trim.spindle(top+blade*0.048,top+blade*0.038+Vector3.UP*0.015,0.033,0.023,honey,6,false,true)

func _mill() -> void:
	var p := Vector3(Land.MILL.x, land.height(Land.MILL.x,Land.MILL.y), Land.MILL.y)
	stone.spindle(p-Vector3.UP*0.86,p+Vector3.UP*2,5.44,5.05,SLATE,20)
	plaster.spindle(p+Vector3.UP*2,p+Vector3.UP*18,5.05,3.3,CREAM,20)
	for h in [2.2,9.8,17.55]:
		var r: float = 5.47-h*0.11
		wood.spindle(p+Vector3.UP*h,p+Vector3.UP*(h+0.32),r,r-0.08,OAK,20)
	clay.spindle(p+Vector3.UP*17.97,p+Vector3.UP*21.8,4.54,0.38,TILE,20)
	wood.spindle(p+Vector3.UP*21.7,p+Vector3.UP*23.2,0.22,0.1,AMBER)
	var core := CylinderShape3D.new()
	core.height = 20
	core.radius = 5.4
	_shape(core,p+Vector3.UP*9.8)
	sails.name = "CanvasWindmill"
	sails.position = p+Vector3(-5.9,16,0)
	sails.rotation.y = -PI/2
	site.add_child(sails)
	var blades := Craft.new()
	var fabric := Craft.new()
	var mill := Vector3(17,land.height(17,-16),-16)
	var apex := Vector3(mill.x,sails.position.y,sails.position.z)
	var knee := mill+Vector3.UP*3.12
	var axis := knee.direction_to(apex)
	var tip := sails.basis.inverse()*(apex-sails.position)
	blades.spindle(Vector3.BACK*0.77,tip-Vector3.BACK*0.61,0.203,0.161,HAFT,12)
	Millwork.gear(blades,tip,Vector3.FORWARD,sails.basis.inverse()*-axis,true)
	_drive_train(mill,knee,apex,axis)
	blades.spindle(Vector3(0,0,-3.2),Vector3(0,0,0.86),0.64,0.85,OAK,14)
	for i in 4:
		var dir := Vector3.UP.rotated(Vector3.BACK,i*PI/2+0.34)
		var crossbar := dir.cross(Vector3.BACK)
		blades.beam(dir*0.1,dir*11.2,0.24,0.28,LACQUER)
		for j in 6:
			var a := dir*(2+1.46*j)
			var b := a+dir*1.46
			var u := crossbar*(1.36+0.21*j)
			var v := u+crossbar*0.21
			blades.beam(a,a+u+crossbar*0.16,0.12,0.1,OAK)
			fabric.face(a,b,b+v+Vector3.BACK*0.32,a+u+Vector3.BACK*0.32,
				VERDIGRIS if j==4 else CREAM,Vector3.BACK)
	blades.finish(sails,"RadialFrame",finishes.oak)
	var canvas := fabric.finish(sails,"ReefedCanvas",finishes.fabric)
	canvas.extra_cull_margin = 0.14 # 着色器沿帆轴鼓起 ±0.12 m。
	for h in [4.8,12]:
		_lattice(p+Vector3(-5.49+h*0.11,h,0),Vector3.BACK)

func _rake(head: Vector3) -> void:
	var grip := head+Vector3(-0.6,2.51,0.35)
	var along := head.direction_to(grip)
	wood.spindle(head,grip,0.062,0.047,HAFT,7,false,true)
	wood.beam(head-Vector3.RIGHT*0.53,head+Vector3.RIGHT*0.53,0.12,0.16,HAFT.darkened(0.24))
	for i in 7:
		var pin := head+Vector3.RIGHT*(i-3)*0.14
		trim.spindle(pin,pin+Vector3(0,-0.129,0.17),0.04,0.019,Color(VERDIGRIS.darkened(0.25),0.75),5,false,true)
	trim.spindle(head+along*0.065,head+along*0.24,0.093,0.071,BRASS,8,false,true)
	trim.spindle(grip-along*0.56,grip-along*0.09,0.063,0.058,REED,7)
	for s in [-1,1]:
		var start := head+Vector3(0.26*s,0.045,0)
		trim.beam(start,head+along*0.33,0.046,0.046,HAFT.darkened(0.38))

func _drive_train(mill: Vector3,knee: Vector3,apex: Vector3,axis: Vector3) -> void:
	# 斜轴跨过帆心和磨眼的三米横向错位，轴脚套在上磨石的短轴上。
	_incline = Basis(Vector3.RIGHT,axis,Vector3.RIGHT.cross(axis))
	drive.name = "RakingSpindle"
	drive.position = knee
	drive.basis = _incline
	site.add_child(drive)
	var link := Craft.new()
	var height := knee.distance_to(apex)
	Millwork.gear(link,Vector3.UP*height,Vector3.DOWN,Vector3.RIGHT,false)
	link.spindle(Vector3.ZERO,Vector3.UP*(height-1.05),0.144,0.135,HAFT,10)
	for f: float in [0.08,0.36,0.69,0.83]:
		var center := Vector3.UP*height*f
		link.spindle(center,center+Vector3.UP*0.104,0.163,0.163,BRASS,10)
	var ridge := Vector3.RIGHT*0.14
	link.spindle(ridge+Vector3.UP*0.33,ridge+Vector3.UP*(height-1.7),0.022,0.018,CREAM,5)
	link.finish(drive,"DrivenCogs",finishes.oak)
	runner.name = "QuernShaft"
	runner.position = mill
	site.add_child(runner)
	var cut := Craft.new()
	cut.spindle(Vector3.UP*0.714,Vector3.UP*1.18,1.17,1.11,Color("b9aa8a"),24)
	cut.spindle(Vector3.UP*1.18,Vector3.UP*3.12,0.167,0.13,HAFT,10)
	cut.spindle(Vector3.UP*2.91,Vector3.UP*3.15,0.165,0.262,BRASS,10)
	cut.spindle(Vector3.UP*3.15,Vector3.UP*3.31,0.262,0.18,CELADON,10)
	_dress_quern(Vector3.ZERO,cut)
	cut.finish(runner,"RunnerStone",finishes.limestone)
	Millwork.frame(wood,trim,mill,knee,apex)

func _dress_quern(mill: Vector3,cut: Craft) -> void:
	var center := mill+Vector3.UP*1.18
	cut.spindle(center,center+Vector3.UP*0.081,0.305,0.235,BRASS,12,false,true)
	# 磨眼外的弧形放射槽，以阴面和薄亮边配对。
	for i in 12:
		var dir := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/12)
		var inner := center+dir*0.33+Vector3.UP*0.012
		var outer := center+dir.rotated(Vector3.UP,0.29)*1.04+Vector3.UP*0.012
		var lip := (outer-inner).normalized().cross(Vector3.UP)*0.029
		cut.face(inner,outer,outer+lip,inner+lip,LACQUER,Vector3.UP)
		cut.face(inner-lip,outer-lip,outer,inner,CREAM,Vector3.UP)

func _workshop() -> void:
	for center: Vector2 in [Vector2(-117,43),Vector2(-52,51),Vector2(-25,28)]:
		var x := center.x
		var z := center.y
		var origin := Vector3(x,floor_height(FOCUS+Vector3(x,0,z)),z)
		for i in 6:
			var p := origin + Vector3(1.03*((i%3)-1),floorf(i/3.0)*1.14,0)
			wood.spindle(p,p+Vector3.UP*0.47,0.42,0.56,Color("ceab79"),10,true,false)
			wood.spindle(p+Vector3.UP*0.47,p+Vector3.UP,0.56,0.24,CREAM,10,false,false)
			wood.spindle(p+Vector3.UP,p+Vector3.UP*1.08,0.26,0.26,OAK)
			trim.spindle(p+Vector3.UP*1.08,p+Vector3.UP*1.2,0.18,0.37,CREAM)
		_box_shape(origin+Vector3.UP*1.14,Vector3(3.14,2.28,1.1))
	# 海堤的木耙、晾盐锥和山脚石磨。
	for x in [-84,-76,-62,-49,-32,-17]:
		var p := Vector3(x,land.height(x,28),28)
		stone.spindle(p,p+Vector3.UP*1.58,1.63,0.24,SALT,13)
		_box_shape(p+Vector3.UP*0.77,Vector3(2.6,1.54,2.6))
		_rake(p+Vector3(1.32,0.14,0.76))
	var mill := Vector3(17,land.height(17,-16),-16)
	stone.spindle(mill,mill+Vector3.UP*0.68,1.38,1.24,SLATE,16)
	stone.spindle(mill+Vector3.UP*0.679,mill+Vector3.UP*0.714,1.19,1.18,LACQUER,24,false,false)
	_box_shape(mill+Vector3.UP*0.71,Vector3(2.62,1.42,2.62))
	# 桂花糕坊的榫架、压杆、三层蒸笼与桂蜜陶罐。
	var bench := Vector3(49,land.height(49,8),8)
	wood.beam(bench+Vector3(-1.9,0.95,0),bench+Vector3(1.9,0.95,0),1.44,0.2,OAK)
	_box_shape(bench+Vector3.UP*0.8,Vector3(3.84,1.72,1.56))
	for x in [-1.64,1.64]:
		for z in [-0.51,0.51]:
			var leg := bench+Vector3(x,0,z)
			wood.beam(leg-Vector3.UP*0.6,leg+Vector3.UP*(2.1 if x<0 else 0.9),0.15,0.15,LACQUER)
	var pivot := bench+Vector3(-1.64,1.89,0)
	wood.beam(pivot,bench+Vector3(0.42,1.56,0),0.22,0.2,HAFT)
	wood.spindle(pivot-Vector3.BACK*0.64,pivot+Vector3.BACK*0.64,0.07,0.07,BRASS,8)
	for s in [-1,1]:
		var washer: Vector3 = pivot+Vector3.BACK*(0.59*s)
		trim.spindle(washer,washer+Vector3.BACK*(0.034*s),0.132,0.11,CELADON,8)
	var mold := bench+Vector3(-0.76,1.05,0)
	wood.spindle(mold,mold+Vector3.UP*0.09,0.52,0.47,LACQUER,12,false,true)
	wood.spindle(mold+Vector3.UP*0.09,mold+Vector3.UP*0.73,0.38,0.13,HAFT.lightened(0.15),10,false,true)
	trim.spindle(mold+Vector3.UP*0.132,mold+Vector3.UP*0.18,0.38,0.36,BRASS,10)
	for tier in 3:
		var basket := bench+Vector3(1.05,1.05+tier*0.25,0)
		wood.spindle(basket,basket+Vector3.UP*0.2,0.54,0.56,REED,16,false,false)
		wood.spindle(basket+Vector3.UP*0.2,basket+Vector3.UP*0.25,0.58,0.58,HAFT.darkened(0.22),16)
		for j in 4:
			var seam := Vector3.RIGHT.rotated(Vector3.UP,TAU*(j*0.25+tier*0.0625))
			trim.beam(basket+seam*0.536,basket+seam*0.56+Vector3.UP*0.205,0.049,0.033,REED.lightened(0.45))
	var lid := bench+Vector3(1.05,1.80,0)
	trim.spindle(lid,lid+Vector3.UP*0.105,0.55,0.36,REED.lightened(0.13),16,false,true)
	_handle(lid+Vector3.UP*0.1,Vector3.RIGHT*0.18,Vector3.UP*0.155,HAFT)
	for x in [48,49.25,50.5]:
		var jar := Vector3(x,land.height(x,28),28)
		clay.spindle(jar,jar+Vector3.UP*0.65,0.31,0.53,CELADON,12,true,false)
		clay.spindle(jar+Vector3.UP*0.65,jar+Vector3.UP*1.04,0.53,0.26,CELADON,12,false,false)
		clay.spindle(jar+Vector3.UP*1.04,jar+Vector3.UP*1.13,0.33,0.3,TILE,12)
		clay.spindle(jar+Vector3.UP*1.13,jar+Vector3.UP*1.15,0.255,0.25,AMBER,12,false,true)
		for s in [-1,1]:
			_handle(jar+Vector3(0,0.81,s*0.398),Vector3(0,0.144,-s*0.104),Vector3(0,0.086,s*0.152),CELADON.lightened(0.18))
		_box_shape(jar+Vector3.UP*0.51,Vector3(1.02,1.1,1.02))

func _handle(center: Vector3, span: Vector3, bow: Vector3, tint: Color) -> void:
	# 相邻弧段共用截面，转角不露开口。
	var across := span.cross(bow).normalized()
	var prev := PackedVector3Array()
	var last := center-span
	for k in 6:
		var t := PI*k/5.0
		var tip := center-span*cos(t)+bow*sin(t)
		var outward := across.cross(span*sin(t)+bow*cos(t)).normalized()
		var ring := PackedVector3Array()
		for j in 6:
			var angle := TAU*j/6.0
			ring.append(tip+(cos(angle)*outward+sin(angle)*across)*0.034)
		if k > 0:
			for j in 6:
				var n := (j+1)%6
				trim.face(prev[j],prev[n],ring[n],ring[j],tint,prev[j]+prev[n]-last*2)
		prev = ring
		last = tip

func _orchard() -> void:
	# 甜水井与种植畦均在第二道堤上，和西侧盐沟分开。
	var well := Vector3(61,land.height(61,27),27)
	stone.spindle(well-Vector3.UP*0.3,well+Vector3.UP*0.83,1.74,1.57,SLATE,16)
	for i in 16:
		var a := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/16)
		var b := a.rotated(Vector3.UP,TAU/16)
		var p := well+Vector3.UP*0.85
		water.triangle(p,p+a*1.46,p+b*1.46,Color("296679",0.0),Vector3.UP)
		water.uv.append_array(PackedVector2Array([Vector2.ZERO,Vector2(a.x,a.z),Vector2(b.x,b.z)]))
		stone.stone(p+a*1.42+Vector3.UP*0.25,p+b*1.42+Vector3.UP*0.25,0.39,0.39,CREAM)
	_box_shape(well+Vector3.UP*0.53,Vector3(3.2,1.08,3.2))
	for x in [54,56,58]:
		var a := Vector3(x,land.height(x,26),26)
		var b := Vector3(x,land.height(x,31),31)
		grit.beam(a,b,1.64,0.24,Color("8d6040"))
		for j in 9:
			var root := a.lerp(b,(0.5+j)/9.0)
			for side in [-1.0,1.0]:
				var leaf := root+Vector3(side*0.54,0.56+0.15*cos(j*4.7),0)
				trim.spindle(root,leaf,0.175,0.03,Color("92ae59"),5)
	for point: Vector2 in [Vector2(19,28),Vector2(33,10),Vector2(45,25),Vector2(63,12),
			Vector2(74,-15),Vector2(90,28),Vector2(117,27),Vector2(129,-9),Vector2(146,9),
			Vector2(4,-16),Vector2(31,-26),Vector2(88,-41),Vector2(57,56),Vector2(20,53)]:
		var root := Vector3(point.x,land.height(point.x,point.y),point.y)
		var fork := root+Vector3(0.38,2.65+0.52*sin(point.x),0.1)
		wood.spindle(root-Vector3.UP*0.42,fork,0.36,0.24,OAK,7)
		_box_shape(root+Vector3.UP*1.46,Vector3(0.81,3.15,0.81))
		for i in 5:
			var dir := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/5+point.x)
			var center := fork+dir*1.48+Vector3.UP*(1.76+0.97*sin(i*4.3+point.y))
			wood.spindle(fork-Vector3.UP*0.34,center,0.19,0.09,OAK,6)
			var hue := Color("578457").lerp(Color("aabd53"),0.5+0.4*sin(i*8.4+point.x))
			plaster.spindle(center-Vector3.UP*1.34,center,0.43,1.97,hue.darkened(0.21),7)
			plaster.spindle(center,center+Vector3.UP*1.52,1.97,0.67,hue,7)
			for j in 6:
				var flower := center+dir.rotated(Vector3.UP,(j-3)*0.34)*1.86+Vector3.UP*0.18
				trim.spindle(flower,flower+Vector3.UP*0.16,0.18,0.09,AMBER,5)
