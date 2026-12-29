extends SceneTree

# 格子只用于在验收时找路。正式运行使用原始三角面，所有相邻步都再经过区块行走接口。
const Scene=preload("res://districts/glass_deep/28_oldoven/module.tscn")
const Routes=preload("res://districts/glass_deep/28_oldoven/land/28_routes.gd")
const Contact=preload("res://districts/glass_deep/28_oldoven/land/28_contact.gd")
const TILE:=.8
var graph:=AStarGrid2D.new()
var zone
var checks:=0
var errors:=[]
var foot:=Routes.START
var walked:=0.
var rooms:=0
var notes:=0
var rests:=0
var pieces:=0
var done:=false

func _initialize() -> void:
	_run.call_deferred()

func ck(value:bool,msg:String) -> bool:
	checks+=1
	if not value:
		if errors.size()<18:printerr("28 寻访失败 · ",msg)
		errors.append(msg)
	return value

func _grid(p:Vector3) -> Vector2i:
	return Vector2i(roundi(p.x/TILE),roundi((p.z-4096.)/TILE))

func _local(c:Vector2i) -> Vector3:
	return Routes.local(c.x*TILE,c.y*TILE)

func _graph() -> void:
	graph.region=Rect2i(-105,-109,210,202)
	graph.cell_size=Vector2.ONE*TILE
	graph.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_NEVER
	graph.default_compute_heuristic=AStarGrid2D.HEURISTIC_MANHATTAN
	graph.default_estimate_heuristic=AStarGrid2D.HEURISTIC_MANHATTAN
	graph.update()
	for x in range(graph.region.position.x,graph.region.end.x):
		for z in range(graph.region.position.y,graph.region.end.y):
			var id:=Vector2i(x,z)
			var p:=_local(id)
			if absf(p.x-62.)<=5. and absf(p.z-4096.)>8. and absf(p.z-4096.)<58.:
				graph.set_point_solid(id)
				continue
			p.y=zone.contact.pick_floor(p+Vector3.UP*2.)
			if not p.is_finite() or zone.contact.obstacle(p,.518,Contact.HEIGHT)!="":
				graph.set_point_solid(id)

func _step(dest:Vector3,label:String) -> bool:
	var d:=dest-foot
	d.y=0
	if d.length()<.0003:return true
	var n:=ceili(d.length()/.166)
	for i in n:
		d=(dest-foot)/(n-i)
		d.y=0
		var q:Vector3=zone.walk(foot,d,false)
		if Vector2(q.x-foot.x-d.x,q.z-foot.z-d.z).length()>.003:
			return ck(false,label+" 在 "+str(foot)+" 受阻于 "+zone.contact.obstacle(foot+d))
		walked+=foot.distance_to(q)
		foot=q
	zone.set_focus(foot)
	return true

func _to(dest:Vector3,label:String) -> bool:
	var from:=_grid(foot)
	var to:=_grid(dest)
	var path:=graph.get_id_path(from,to)
	if not ck(not path.is_empty(),"找不到路 "+label+" "+str(from)+" → "+str(to)):return false
	for id in path:
		if not _step(_local(id),label):return false
	return _step(dest,label)

func _visit_room(t:Dictionary) -> bool:
	if not _to(t.path[0],t.title):return false
	for p in t.path:
		if not _step(p,t.title):return false
		if not ck(foot.distance_to(p)<.03,t.title+" 门槛高度"):return false
	var item:Dictionary=zone.candidate(foot,(t.position-foot).normalized())
	if not ck(item.get("id","")==t.id,t.title+" 选中案台"):return false
	var result:Dictionary=zone.use(t.id,foot)
	ck(result.ok or t.action in ["give","mill","proof"],t.title+" 回应 "+result.message)
	if t.action=="supper":ck(zone.village.dinner.visible,"汤罐出现")
	if t.action=="loom":ck(zone.village.cloth.visible,"补完纬线")
	var rev:Array=t.path.duplicate()
	rev.reverse()
	for p in rev:
		if not _step(p,t.title+" 出"):return false
	rooms+=1
	print("28 登堂 ",t.title,"　",result.message)
	return true

func _visit_object(t:Dictionary) -> bool:
	var center:=_grid(t.position)
	var possible:=[]
	for i in range(-3,4):
		for j in range(-3,4):
			var id:=center+Vector2i(i,j)
			if graph.is_point_solid(id):continue
			var p:=_local(id)
			p.y=zone.contact.pick_floor(p+Vector3.UP*2.)
			if p.distance_to(t.position)>2.11:continue
			if zone.candidate(p,(t.position-p).normalized()).get("id","")==t.id:possible.append(p)
	possible.sort_custom(func(a,b):return foot.distance_squared_to(a)<foot.distance_squared_to(b))
	if not ck(not possible.is_empty(),t.title+" 没有可操作位置"):return false
	if not _to(possible[0],t.title):return false
	var item:Dictionary=zone.candidate(foot,(t.position-foot).normalized())
	if not ck(item.get("id","")==t.id,t.title+" 候选"):return false
	var answer:Dictionary=zone.use(t.id,foot,"visit/"+t.id)
	if not ck(answer.ok and answer.event=="read" and answer.message==t.body,t.title+" 故事"):return false
	var count:int=zone.recipe.seen.size()
	ck(not zone.use(t.id,foot,"visit/"+t.id).ok and zone.recipe.seen.size()==count,"重复请求 "+t.id)
	if t.kind=="story":notes+=1
	print("28 细看 ",t.title,"　落脚 ",foot)
	return true

func _streets() -> void:
	_graph()
	if not _visit_object(zone.sites["28_oldoven_sample"]):return
	for item in zone.village.interiors:
		if not _visit_room(item):return
	for item in zone.village.notes:
		if not _visit_object(item):return
	if not _to(Routes.START,"回晒麦坪"):return
	ck(zone.recipe.seen.size()==12 and notes==12 and rooms==8,"近景与进出")
	print("28 村内从出生连续进出再归坪 %.3f 米，含折返，不并入主路里程"%walked)

func _stops() -> void:
	var labels:={}
	var all_edges:={}
	var max_delta:=0.
	var stations:=[]
	for node in zone.land.ornaments.get_children():
		if node.name.begins_with("28_路歇_"):stations.append(node)
	if not ck(stations.size()==zone.map.camps.size(),"路亭对象数"):return
	for i in stations.size():
		var t:Dictionary=zone.map.camps[i]
		foot=t.path
		foot.y=zone.contact.pick_floor(foot)
		var dir:Vector3=t.position-foot
		dir.y=0.
		dir=dir.normalized()
		var start:=foot
		zone.set_focus(foot)
		await physics_frame
		await physics_frame
		var marker:=false
		var object:=false
		for mesh in stations[i].get_children():
			if not mesh is MeshInstance3D:continue
			if mesh.mesh.resource_name.begins_with("28_行迹_"):
				pieces+=1
				continue
			var target:Vector3=mesh.position
			var delta:=absf(zone.floor_height(target)-target.y)
			max_delta=maxf(max_delta,delta)
			ck(delta<.002,t.title+" 器物贴地 "+mesh.name)
			if mesh.mesh.resource_name=="28_way":marker=true
			if mesh.mesh.resource_name=="28_"+t.ornament:object=true
		ck(marker and object,t.title+" 配套器物")
		var ray:=PhysicsRayQueryParameters3D.create(t.position+Vector3.UP*.6-dir,t.position+Vector3.UP*.6+dir)
		ck(not zone.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(),t.title+" 实体路牌")
		if not _step(t.position-dir*1.564,t.title):return
		var target:Dictionary=zone.candidate(foot,dir)
		if not ck(target.get("id","")==t.id,t.title+" 候选"):return
		var result:Dictionary=zone.use(t.id,foot)
		ck(result.ok and result.event=="rest" and zone.recipe.visited.has(t.id),t.title+" 路歇")
		labels[t.title]=true
		all_edges[t.edge]=true
		rests+=1
		if not _step(start,t.title+" 回主路"):return
	ck(labels.size()==rests and all_edges.size()==17 and pieces==17,"行迹和路歇覆盖")
	print("28 从各路段中心分别步入路歇 ",rests,"，独立路牌题名 ",labels.size(),"，特色断面 ",pieces,"，地坪采样最大差 ",max_delta," 米")
	var prev:Dictionary=zone.snapshot()
	zone.restore(prev)
	ck(zone.snapshot()==prev and zone.last_restore_error.is_empty(),"旧物与歇脚状态复原")
	done=true

func _run() -> void:
	zone=Scene.instantiate()
	zone.set_gate_open("D27_28",true)
	zone.set_night(.38)
	zone.set_low_detail(true)
	root.add_child(zone)
	zone.clock_enabled=false
	ck(zone.gates["D27_28"] and zone.low_detail and is_equal_approx(zone.darkness,.38),"挂树前设置")
	zone.set_gate_open("D27_28",false)
	zone.set_low_detail(false)
	zone.set_night(0.)
	await physics_frame
	_streets()
	await _stops()
	ck(done and rooms==8 and notes==12 and rests==zone.map.camps.size(),"连续进出及路歇完成")
	print("28 全区寻访 · 断言 ",checks,"，失败 ",errors.size())
	zone.free()
	quit(0 if errors.is_empty() else 1)
