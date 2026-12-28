extends RefCounted

# 演示层闭口退路和宿主开口双向各验一次。所有移动使用同一角色净空体，严禁踏出本区。
const P = preload("res://districts/glass_deep/19_emberkiln/19_plan.gd")
const Walker = preload("19_walker.gd")
const Edges = preload("19_edges.gd")
const Y := Vector3.UP
var case: SceneTree
var demo: Node3D
var zone: Node3D
var feet: CharacterBody3D
var limit := 0.0
var steps := 0
var headroom := 0

func _expect(ok: bool, label: String) -> bool:
	return case.expect(ok,label)

func _travel(target: Vector3, id: String, credit := false) -> bool:
	demo.refresh(true)
	case.tap(KEY_SPACE)
	var origin: float = feet.travelled
	var n := 0
	var separate := 0.0
	while demo.walking_guide and n<9900:
		var start: float = feet.travelled
		var p := feet.position
		demo._physics_process(1.0/15.0)
		n += 1
		# 三片互斥的外段。扣去全部坊内接入、主街头部、支路和折返。
		if credit:
			var west := p.x<P.O.x-61.0 and p.z<P.O.z+520.0
			var east := p.x>P.O.x+61.0 and p.z<P.O.z+520.0
			var south := p.z>P.O.z+61.0 and (absf(p.x-P.O.x)<61.0 or p.z>P.O.z+520.0)
			if (id=="D18_19" and west) or (id=="D19_20" and east) or (id=="D19_24" and south):
				separate += feet.travelled-start
	steps += n
	demo.refresh(true)
	limit += separate
	print("  循路 ",id," · 到 ",feet.position,"，实走 %.3f m，互斥外段 %.3f m" % [feet.travelled-origin,separate])
	return _expect(n<9900 and not demo.walking_guide and feet.position.distance_to(target)<0.10,"闭口引路 "+id+" 终点 "+str(feet.position)+" "+demo.note)

func _barrier(id: String, open: bool) -> bool:
	var along := P.along(id)
	var normal: Vector3 = P.SEAMS[id][1]
	var space := zone.get_world_3d().direct_space_state
	for lateral: float in [-5.69,-3.0,0.0,3.0,5.69]:
		var from := P.inward(id,15.91)+along*lateral
		var to := P.inward(id,0.30)+along*lateral
		for y: float in [0.039,1.71,3.59,6.97]:
			var ray := PhysicsRayQueryParameters3D.create(from+Y*y,to+Y*y,2)
			var hit := space.intersect_ray(ray)
			if not _expect(hit.is_empty()==open,"通口 %s 状态 %s 偏 %.2f 高 %.2f" % [id,open,lateral,y]):
				return false
			if not open:
				var at: Vector3 = hit.position
				if not _expect(absf((at-P.inward(id)).dot(normal)+0.09)<0.001,"物理挡板内距 10 米 "+id):
					return false
			headroom += 1
		for depth: float in [0.31,1.5,5.54,9.1,10.1,11.66,14.45,15.999]:
			var point := P.inward(id,depth)+along*lateral
			if not _expect(absf(zone.floor_height(point)-point.y)<0.0002,"接应段等高 "+id):
				return false
			if not _expect(zone.blocked(point)==(not open and depth<10.39),"脚下开闭 "+id):
				return false
	return true

func _gate(i: int) -> bool:
	var id: String = P.SEAMS.keys()[i]
	var before: Dictionary = zone.snapshot()
	if not _expect(feet.position.distance_to(P.O)<0.09,"从 Spawn 起行 "+id):
		return false
	demo.set_route(0)
	for j in range(i+2):
		case.tap(KEY_TAB)
	if not _expect(demo.destination==i+2,"实际换路 "+id) or not _travel(P.inward(id,11.4),id,true):
		return false
	var stopper: Array = zone.ground.doors[id]
	if not _expect(Edges.audit(zone.ground,id).is_empty() and demo.gate_id==id and demo.accepting and stopper[0].visible and not stopper[1].disabled,"独立闭口 "+id):
		return false
	if not _barrier(id,false):
		return false
	case.tap(KEY_E)
	_expect(demo.destination==1 and not demo.completed and demo.note.contains("来路"),"闭口交互只标回程 "+id)
	zone.set_gate_open("19_不存在",true)
	_expect(zone.ground.open.size()==3 and not zone.ground.open[id],"未知口不得解锁")
	for _repeat in range(2):
		zone.set_gate_open(id,true)
	await case.physics_frame
	await case.physics_frame
	demo.refresh(true)
	if not _expect(demo.gate_id=="" and not stopper[0].visible and stopper[1].disabled,"显式激活 "+id) or not _barrier(id,true):
		return false
	for other in P.SEAMS:
		_expect(zone.ground.open[other]==(other==id),"不连带打开 "+other)
	var walker := Walker.new(zone,feet)
	var outward := PackedVector3Array([P.inward(id,10.5),P.inward(id,9.1),P.inward(id,4.0),P.inward(id,0.31)])
	if not _expect(walker.path(outward,false,id+" 开口向外") and P.inside(feet.position),"开口走到本侧 0.31 m "+id):
		return false
	var margin := feet.position.distance_to(P.SEAMS[id][0])
	outward.reverse()
	outward.append(P.inward(id,11.4))
	if not _expect(walker.path(outward,false,id+" 开口向内"),"开口原路走回 "+id):
		return false
	zone.set_gate_open(id,false)
	await case.physics_frame
	await case.physics_frame
	demo.refresh(true)
	if not _expect(stopper[0].visible and not stopper[1].disabled and demo.gate_id==id and zone.blocked(P.inward(id,9.9)),"重闭 "+id):
		return false
	print("  ",id," · 挡板内距 10 m，宿主开口往返 ",walker.steps," 步，最近保留 %.4f m，重闭" % margin)
	case.tap(KEY_E)
	if not _travel(P.HOME,id+" 返归灯") or not _expect(demo.on_return and zone.snapshot()==before,"返程无异地结算 "+id):
		return false
	case.tap(KEY_E)
	_expect(demo.completed,"终点结束 "+id)
	case.tap(KEY_E)
	zone.set_process(false)
	if not _expect(not demo.completed,"直接续行 "+id):
		return false
	if not _expect(walker.path(PackedVector3Array([P.O]),false,"归灯回出生"),"归灯步行回 Spawn "+id):
		return false
	demo.refresh(true)
	return true

func run(test: SceneTree) -> bool:
	case = test
	demo = case.guest
	feet = demo.feet
	zone = demo.district
	for i in range(3):
		if not await _gate(i):
			return false
	print("三口按键往返 · 循路推进 ",steps," 步，接应纵射线 ",headroom,"，脚下射线 ",feet.grounded,"，落空 ",feet.ungrounded,"，回程不计，互斥下限 %.3f m" % limit)
	return _expect(headroom==120 and feet.ungrounded==0 and feet.discrepancy<0.002 and limit>=6000.0,"互斥外段六公里与三口净空")
