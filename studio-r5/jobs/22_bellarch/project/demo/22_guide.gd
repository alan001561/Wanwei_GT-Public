extends RefCounted
## 只在演示层给行脚人指路。引导沿真实楼梯转折，不驱动角色或改写剧情。
const R = preload("res://districts/glass_deep/22_bellarch/22_routes.gd")
const D = preload("res://districts/glass_deep/22_bellarch/22_module.gd")
const Lift = preload("res://districts/glass_deep/22_bellarch/22_lift.gd")
const HEADINGS := ["看一趟早驳","餐箱在催饭","升起一笼香","带饭回桥街","留一盏席灯"]
const DIRECTIONS := ["东","东南","南","西南","西","西北","北","东北"]

var world: D
var visible := true
var stage := 0
var title := ""
var hint := ""
var target := R.ZERO
var distance := 0.0
var place := "听驳桥"
var cue := ""
var last_code := ""
var points: Array = []
var cursor := 0
var pin := ""
var route_was := ""
var target_road := ""
var readout := ""

func _init(own: D) -> void:
	world = own

static func heading(yaw: float) -> String:
	return DIRECTIONS[posmod(roundi(yaw*4/PI),8)]

func _mark(p: Vector3, caption: String, threshold := 1.45) -> void:
	points.append([p,caption,threshold])

func _main_bridge() -> void:
	_mark(Vector3(8.2,0,0),"穿过挂大铃的桥门")
	_mark(Vector3(32,R.bridge_y(32),0),"听到驳铃，留意桥边的观船提示",3.1)
	_mark(Vector3(67,0,0),"过听驳桥，到东岸货栈",2.4)
	_mark(Vector3(84,0,0),"直行到东岸柱廊")
	_mark(Vector3(84,0,7),"右转，找灯柱带两道铜箍的外梯口",1.26)

func _stair(index: int, ascending: bool) -> void:
	var x := 94.725 if index%2==0 else 97.275
	var y: float = R.STATIONS[index]
	var end_z := 7.0 if index%2==0 else 45.0
	var start_z := 52.0-end_z
	var a := ["上行","下行"][int(not ascending)] as String
	var b: String = R.TITLES[index+1 if ascending else index].get_slice(" · ",0)
	var path := [Vector3(x,y,start_z),Vector3(x,y,42 if start_z>20 else 10),
		Vector3(x,y+6,26),Vector3(x,y+12,42 if end_z>20 else 10),Vector3(x,y+12,end_z)]
	if not ascending:
		path.reverse()
	for j in 5:
		var caption: String = ["走到外梯"+a+"口","沿木梯"+a,"直行经过半层接人板","前往"+b+"层","折向仓楼，离开外梯"][j]
		_mark(path[j],caption,.91 if j==0 or j==4 else 1.54)
	_mark(Vector3(84,path[4].y,path[4].z),"走进"+b+"层",1.46)

func _south_bridge() -> void:
	_mark(Vector3(84,0,62),"沿灯廊向南，找第二座索桥",1.82)
	_mark(Vector3(63.5,0,62),"从南面的归驳桥返席",1.9)
	_mark(Vector3(37,R.bridge_y(37),62),"顺着桥索回西岸",3.0)
	_mark(Vector3(5,0,62),"过大铃，到西岸转角",1.15)
	_mark(Vector3(5,0,0),"沿两间仓楼外的纵街往北",1.4)

func _rack() -> void:
	_mark(Vector3(68,-12,45),"沿码头走到提食架一侧")
	_mark(Vector3(68,-12,26),"穿过下面一排灯笼")
	_mark(Vector3(69,-12,23.55),"听听提梁在催什么",.67)

func _pier() -> void:
	_mark(Vector3(69,-12,26),"往升降台的西门走",1.24)
	_mark(Vector3(71.18,-12,26),"等绛栏打开，再登台",.91)
	_mark(Vector3(76,-12,26),"到轿台中央，把提梁扣上",1.35)

func _table() -> void:
	_mark(Vector3(0,0,-5.26),"回入口旁，找留空的长桌",1.0)
	_mark(Vector3(-4.6,0,-5.28),"在长凳前摆上梅子饭",.77)

func _make(code: String, local: Vector3) -> void:
	points.clear()
	cursor = 0
	last_code = code
	if code.begins_with("port/"):
		var road_id := code.substr(5)
		var sequence: PackedVector3Array = world.tunnels.roads[road_id]
		for j in range(sequence.size()-2,-1,-1):
			_mark(sequence[j],"沿来时的岩廊回桥街",3.3)
		var lane := R.access(road_id)
		lane.reverse()
		for j in lane.size():
			_mark(lane[j],"回入口的归铃旁",2.8)
		_mark(Vector3(-7,0,3),"摇铃，存下这趟旅程")
	elif code=="起程":
		_main_bridge()
		_stair(0,false)
		_rack()
	elif code=="水脚":
		_rack()
		_pier()
	elif code=="桥街":
		_mark(Vector3(84,0,7),"先走出外梯的转弯坪")
		_south_bridge()
		_table()
	elif code=="炊层":
		_mark(Vector3(68,12,26),"走西门，下升降台",1.07)
		_mark(Vector3(68,12,10),"往热饭廊门前走",1.4)
		_mark(Vector3(84,12,10),"绕开吊索，贴着灯廊返回",1.53)
		_mark(Vector3(84,12,45),"沿柱廊向南，到外梯另一头",1.26)
		_stair(1,false)
		_south_bridge()
		_table()
	elif code=="归铃":
		_mark(Vector3(-4.6,0,2),"从长桌前走回桥头")
		_mark(Vector3(-7,0,3),"摇铃存退，或继续逛仓楼",1.65)
	elif code=="三层回家":
		_mark(Vector3(84,24,7),"从顶层东侧走外梯")
		_stair(2,false)
		_stair(1,false)
		_south_bridge()
		_table()
	# 从侧路返回或重读时，先找最近的可达线段，再对准其前端。
	var best := INF
	for j in range(1,points.size()):
		var a: Vector3 = points[j-1][0]
		var b: Vector3 = points[j][0]
		if a==b:
			continue
		var hit := Geometry3D.get_closest_point_to_segment(local,a,b)
		var gap := hit.distance_to(local)+absf(hit.y-local.y)*1.74
		if gap<best:
			best = gap
			cursor = j if hit.distance_to(a)>1.18 or local.distance_to(a)<2 else j-1
	if not points.is_empty() and points[0][0].distance_to(local)>best+2.5:
		return
	cursor = 0

func _choose(code: String, local: Vector3) -> void:
	if code!=last_code or points.is_empty():
		_make(code,local)
	if points.is_empty():
		return
	for i in range(cursor+1,mini(cursor+6,points.size())):
		var nearest: Vector3 = points[i][0]
		if nearest.distance_to(local)<float(points[i][2]) and absf(nearest.y-local.y)<.94:
			cursor = i
	while cursor+1<points.size():
		var p: Vector3 = points[cursor][0]
		var r: float = points[cursor][2]
		var next: Vector3 = points[cursor+1][0]
		var along := next-p
		var ahead := (local-p).dot(along)>0 and Geometry3D.get_closest_point_to_segment(local,p,next).distance_to(local)<1.25
		if p.distance_to(local)>r and not ahead:
			break
		cursor += 1
	var chosen: Array = points[cursor]
	_point(chosen[0],chosen[1])

func _point(to: Vector3, info: String) -> void:
	target = R.ZERO+to
	hint = info
	distance = target.distance_to(world.focus)

func can_watch() -> bool:
	# 仅在船身露出桥面遮挡时邀请。船按潮次照常行进，路人可以直接走过。
	var p := world.focus-R.ZERO
	var z := absf(world.city.hull.position.z)
	return p.x>=21.0 and p.x<=52.0 and absf(p.z)<3.67 and absf(p.y-R.bridge_y(p.x))<.22 and z>4.25 and z<45.0

func _current_place(p: Vector3) -> String:
	for info in R.HOUSES:
		var d: Vector3 = (info[0]-p).abs()
		if d.y<1.15 and d.x<6.5 and d.z<6:
			return info[2]
	if p.x>9 and p.x<64 and p.y> -3:
		if absf(p.z)<6:
			return "听驳桥"
		if absf(p.z-62)<5:
			return "归驳桥"
	if p.x>90 and p.x<101 and p.z>3 and p.z<49:
		return "三折外梯"
	if world.lift.holds(p,.0):
		return "四索升降台"
	if p.x>45 and p.x<91 and p.z> -30 and p.z<77:
		for i in 4:
			if absf(p.y-R.STATIONS[i])<1.0:
				return R.TITLES[i].get_slice(" · ",0)
		return "临停栈板"
	if p.x>=-18 and p.x<10 and p.z> -14 and p.z<77:
		return "西岸栈街"
	for item in world.tunnels.ledges:
		if item[0].distance_squared_to(p)<14641:
			return item[1]
	return "洄潮岩廊"

func refresh() -> void:
	var feet := world.focus
	var p := feet-R.ZERO
	var winch := world.lift
	var station := winch.station()
	var slot := winch.dock()
	var on := winch.holds(p)
	var near := winch.nearest_landing(p)
	place = _current_place(p)
	cue = world.action(feet)
	if cue=="" and can_watch():
		cue = "倚栏望驳"
	readout = ""
	if on or near>=0:
		var index := winch.target
		var label: String = R.TITLES[index/2] if index%2==0 else "半层 · 接人"
		if world.lift.guarded and winch.target!=slot:
			readout = winch.brake_for+"，让出门口再走"
		elif slot!=index:
			readout = ("上行" if Lift.LEVELS[index]>winch.center_y else "下行")+"  ·  "+label
		else:
			readout = "靠站  ·  "+label
	if not world.active_wayback.is_empty():
		title = "归途  ·  "+R.PORTS[world.active_wayback][2]
		if p.length()>10.0:
			_choose("port/"+world.active_wayback,p)
			return
		world.active_wayback = ""
	stage = 4 if world.holder=="席间" else (3 if world.hot and world.holder=="手提" else (2 if world.holder=="挂钩" else (1 if world.holder=="手提" else 0)))
	title = HEADINGS[stage]
	if stage==4:
		_choose("归铃",p)
		return
	if stage==0 and cue=="捧起餐箱":
		_point(R.RACK,"提梁说，‘今天该轮到我上楼了吧？’")
		return
	if stage==3 and cue=="摆上共桌":
		_point(R.TABLE,"还有一桌人在等这一笼热饭")
		return
	if stage==0 and not on:
		_choose("起程",p)
		return
	if stage==3 and not on:
		var code := last_code
		if code not in ["炊层","桥街","三层回家"]:
			# 读档时先识别外梯的空间范围。踏到桥街标高后还要走完转弯坪，
			# 否则低处几级台阶会直接指向南索，隔着护栏把人带回上一层。
			var at_stair := p.x>=89.9 and p.x<=100.1 and p.z>=3.9 and p.z<=48.1
			if p.y>12.10:
				code = "三层回家"
			elif p.y>.10 or at_stair:
				code = "炊层"
			else:
				code = "桥街"
		_choose(code,p)
		return
	if on:
		var message := "按 1，回水脚层"
		if stage==3:
			message = "走西门，沿外梯手提返回" if station==2 else "按 2 回桥街，或走东侧外梯"
		elif stage==2:
			if station==2:
				message = ("取回热饭" if winch.at_hook(p) else "回到台心的铜钩旁") if world.hot else "等笼里冒出白汽"
			elif winch.target==4:
				message = "随箱到炊层，留意两声高铃"
			else:
				message = "按 3，送到炊层"
		elif station==0:
			message = ("把提梁挂到铜钩上" if winch.at_hook(p) else "走到台心，靠近北侧铜钩") if stage==1 else "从西门到码头取餐箱"
		if station==2 and stage==3:
			_point(Vector3(68,12,26),message)
			last_code = ""
		elif (station==0 and stage==1) or (station==2 and stage==2):
			_point(R.PIER+Lift.HANDOVER+Vector3.UP*winch.center_y,message)
		else:
			_point(R.PIER+Vector3.UP*winch.center_y,message)
		return
	if stage==1 and p.y< -10.9 and p.x<72.5:
		_choose("水脚",p)
		if near==0 and slot!=0:
			hint = "先在绛栏外唤台"
		return
	if near>=0:
		_point(R.PIER+Vector3.UP*Lift.LEVELS[near],"沿开门一侧回轿台" if slot==near else "在绛栏外叫回升降台")
		return
	var layer := clampi(roundi((p.y+12.0)/6.0),0,6)
	var gate_pos := Vector3(81.25 if p.x>76 or layer%2==1 else 70.52,Lift.LEVELS[layer],26)
	_point(gate_pos,"到最近的候门唤台")
