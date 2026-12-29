extends SceneTree

## 独立入口的跨地址回归。与输入相同的 advance() 逐步扫掠行走胶囊。
## 不重设角色坐标，不按导航点瞬移，回程与园内路只计原始里程。
const GUEST := "res://demo/44_guest.tscn"
const APPROACH := {"D43_44":["west_home"],"D44_45":["east_home"],"D39_44":["upper","north_home"]}
var demo
var court
var pages := {}
var peak := 0.0
var total := 0.0
var counted := 0.0
var edges := {}
var passed := 0
var reason := ""
var t0 := Time.get_ticks_msec()
var step_count := 0
var models := {}
var collars := 0

func _initialize() -> void:
	call_deferred("_run")

func _process(_dt: float) -> bool:
	if Time.get_ticks_msec()-t0>160000:
		printerr("44 跨地址回归超时")
		quit(3)
	return false

func _run() -> void:
	var entry := load(GUEST) as PackedScene
	if entry==null:
		printerr("未能载入 ",GUEST)
		quit(1)
		return
	print("44 远端加载  ",Engine.get_version_info().string,"  ",DisplayServer.get_name(),"  运动路径由真实行走胶囊逐步推进")
	var links_only := "--links" in OS.get_cmdline_user_args()
	for gate in APPROACH:
		if not is_instance_valid(demo):
			demo = entry.instantiate()
			root.add_child(demo)
			if demo.get("ready_for_play")!=true:
				printerr("独立挂树失败")
				quit(2)
				return
			court = demo.court
			await physics_frame
			await physics_frame
		if links_only:break
		if await _trip(gate):
			passed += 1
		else:
			printerr("44 跨页失败 ",gate," ",reason)
			demo.queue_free()
			await process_frame
			await process_frame
		if is_instance_valid(demo):models.merge(court.display.seen)
	var ok_links := false
	if is_instance_valid(demo) and (links_only or passed==3):
		ok_links = await _connectors()
		if not ok_links:printerr("44 连通支路失败 ",reason)
		models.merge(court.display.seen)
	if is_instance_valid(demo):demo.queue_free()
	await process_frame
	await process_frame
	if not links_only:
		print("连续往返 ",passed,"/3  访问地址 ",pages.size(),"  原始累计米 ",snappedf(total,0.01),"  仅三个独立干道正向去重米 ",snappedf(counted,0.01))
	print("实例款数 ",models.size(),"  行走步 ",step_count,"  引擎静态内存采样峰值 MiB ",snappedf(peak,0.1),"  总耗时毫秒 ",Time.get_ticks_msec()-t0,"  无窗口，不作渲染帧率")
	var codes:=models.keys()
	codes.sort()
	print("44_实路造型 ",JSON.stringify(codes))
	var valid := ok_links and (links_only or (passed==3 and collars==3 and counted>=6000.0))
	if valid:print("44_LINKS_PASS" if links_only else "44_TRAVERSE_PASS")
	quit(0 if valid else 1)

func _both_ways(route: Array, label: String) -> bool:
	var base := total
	for j in 2:
		for v in route:
			if not await _one_segment(Vector3(v[0],v[1],v[2])):return false
		if demo.walker.position.length()>0.035:
			reason="支路未闭合 "+str(demo.walker.position)
			return false
		route.reverse()
	print(label,"  正逆闭环米 ",snappedf(total-base,0.01),"  此项不计主路去重")
	return true

func _connectors() -> bool:
	var data: Dictionary = court.library.terrain.paths
	var left_index: int = data.D43_44.find(data.link_w[0])
	var north_start: int = data.D39_44.find(data.link_w.back())
	var north_end: int = data.D39_44.find(data.link_e[0])
	var right_index: int = data.D44_45.find(data.link_e.back())
	if mini(mini(left_index,right_index),north_start)<0 or north_end<=north_start:
		reason="会合点不一致"
		return false
	var route: Array = data.west_home.duplicate()
	route.append_array(data.D43_44.slice(0,left_index+1))
	route.append_array(data.link_w)
	route.append_array(data.D39_44.slice(north_start,north_end+1))
	route.append_array(data.link_e)
	var tail: Array = data.east_home+data.D44_45.slice(0,right_index+1)
	tail.reverse()
	route.append_array(tail)
	if not await _both_ways(route,"西北东联络径"):return false
	var lower: Array = data.west_home.slice(0,data.west_home.find([-47.0,0.0,-12.0])+1)
	lower.append([-47.0,0.0,-23.1])
	lower.append_array(data.under)
	lower.append([47.0,0.0,-23.1])
	var end: Array = data.east_home.slice(0,data.east_home.find([47.0,0.0,-12.0])+1)
	end.reverse()
	lower.append_array(end)
	return await _both_ways(lower,"桥下听水")

func _one_segment(to: Vector3) -> bool:
	# 从当前实位出发，按最大 0.19 米推进，不在失败后吸附到路点。
	for i in 1000:
		var p: Vector3 = demo.walker.position
		var delta := to-p
		delta.y = 0.0
		if delta.length()<0.012:
			if absf(to.y-p.y)>0.135:
				reason = "高程不符 "+str(p)+" → "+str(to)
				return false
			return true
		var travel: float = demo.advance(delta.limit_length(0.19))
		var actual: Vector3 = demo.walker.position
		if travel<0.0001 or travel>0.231 or not actual.is_finite():
			reason = "受阻 "+str(p)+" → "+str(to)+"  步进 "+str(travel)+"  页 "+str(court.display.address)
			var sample := p+delta.limit_length(0.19)
			print("诊断 目标 ",sample," 地面 ",court.surface.floor_at(sample)," 步面 ",court.surface.walkable(sample)," 占用 ",court.surface.occupied(sample))
			sample.y=court.surface.floor_at(sample)
			if is_finite(sample.y):
				var rim := []
				for side in [Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
					rim.append(court.surface.floor_at(sample+side*0.276))
				print("四向支承 ",rim)
				var hit: KinematicCollision3D = demo.walker.move_and_collide(sample-p,true,0.0015)
				if hit:print("胶囊碰撞 ",hit.get_position()-court.START," 法线 ",hit.get_normal()," 碰撞序号 ",hit.get_collider_shape_index())
			return false
		total+=travel
		step_count+=1
		pages[court.display.address]=true
		if step_count%207==0:
			peak=maxf(peak,Performance.get_monitor(Performance.MEMORY_STATIC)/1048576.0)
			await physics_frame
			if court.display.assets.is_empty() or court.display.chunks.is_empty():
				reason = "焦点附近地景或实物缺失 "+str(actual)
				return false
	reason = "本段步数超限 "+str(to)
	return false

func _trip(id: String) -> bool:
	var path: Array[Vector3] = [Vector3.ZERO]
	var layout: Dictionary = court.library.terrain
	for branch in APPROACH[id]:
		for p in layout.paths[branch]:
			path.append(Vector3(p[0],p[1],p[2]))
	var first := path.size()
	for p in layout.paths[id]:
		path.append(Vector3(p[0],p[1],p[2]))
	var start := total
	var inc := 0.0
	for k in range(1,path.size()):
		var prev := total
		if not await _one_segment(path[k]):return false
		if k>first:
			# 无序端点去重，每段用实际前进量和端点直线距离中的较短者。
			var pair := [str(path[k-1].snapped(Vector3.ONE*0.01)),str(path[k].snapped(Vector3.ONE*0.01))]
			pair.sort()
			var key := "|".join(pair)
			if not edges.has(key):
				edges[key] = true
				inc += minf(total-prev,path[k-1].distance_to(path[k]))
	await physics_frame
	var end: Vector3 = demo.walker.position
	if court.nearby(demo.island_position()).get("id","")!=id or not court.display.live.has("stop_"+id):
		reason="缺少实物终点或返程动作 "+str(end)
		return false
	var out := Vector3.ZERO
	var gate: Dictionary = layout.gates[id]
	out = Vector3(gate.out[0],gate.out[1],gate.out[2])
	var expected: Vector3 = end+out*2.34
	var step: float = demo.advance(out*3.0)
	total+=step
	if step>=2.34 or (demo.walker.position-expected).dot(out)>=0:
		reason="未激活的通口被穿越"
		return false
	var press := InputEventKey.new()
	press.keycode = KEY_E
	press.pressed = true
	Input.parse_input_event(press)
	var release := press.duplicate() as InputEventKey
	release.pressed = false
	Input.parse_input_event(release)
	Input.flush_buffered_events()
	if demo.last_action!="turn":
		reason="无法触发返程提示"
		return false
	# 只由宿主接口显式打开，沿本区可支承边界掉头，不触碰邻区。
	if not await _collar(id,end,out,gate):return false
	var outward := total-start
	var far_page: Vector2i = court.display.address
	path.reverse()
	for p in path:
		if not await _one_segment(p):return false
	await physics_frame
	if demo.walker.position.length()>0.035 or not court.display.live.has("pod"):
		reason = "返回出生点后首景未恢复"
		return false
	counted+=inc
	print(id,"  终点 ",end+court.START,"  远页 ",far_page,"  去程米 ",snappedf(outward,0.01),"  回程米 ",snappedf(total-start-outward,0.01),"  计入米 ",snappedf(inc,0.01),"  返程误差米 ",snappedf(demo.walker.position.length(),0.001))
	return true

func _collar(id:String,end:Vector3,out:Vector3,gate:Dictionary) -> bool:
	var center:=Vector3(gate.center[0],gate.center[1],gate.center[2])
	var along:=Vector3(gate.axis[0],gate.axis[1],gate.axis[2])
	var before:=total
	var frozen:Dictionary=court.snapshot()
	court.set_gate_open(id,true)
	court.restore(frozen)
	await physics_frame
	if court.blocked(court.START+center-out*10) or court.display.live.has("stop_"+id) or not court.last_error.is_empty():
		reason="宿主开口状态被存档回退"
		return false
	# 站到距界 0.38 米，保留 0.31 米实体半径。按真实方向横走及反向过止步线。
	for p in [center-out*.38,center-out*.38+along*5.51,center-out*.38-along*5.51,center-out*.38,end]:
		if not await _one_segment(p):return false
	var world:World3D=court.get_world_3d()
	var clear:=0
	for depth in [.03,4.0,10.0,15.98]:
		for lateral in [-5.99,-3.0,0.0,3.0,5.99]:
			var origin:Vector3=court.START+center-out*depth+along*lateral
			var ray:=PhysicsRayQueryParameters3D.create(origin+Vector3.UP*.02,origin+Vector3.UP*6.996,1)
			if not world.direct_space_state.intersect_ray(ray).is_empty():
				reason="接应段净空不足 "+str([depth,lateral])
				return false
			clear+=1
	court.set_gate_open(id,false)
	court.set_gate_open(id,false)
	court.restore(frozen)
	await physics_frame
	if not court.blocked(court.START+center-out*10) or not court.display.live.has("stop_"+id):
		reason="关闭后未恢复终点"
		return false
	collars+=1
	print(id,"  开口至距界 0.38 米，横穿和逆向退回  净高射线 ",clear,"  额外实走米 ",snappedf(total-before,.01),"  不计去重，读档不改变开口")
	return true
