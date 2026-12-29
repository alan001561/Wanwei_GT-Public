extends SceneTree
## 主路长测。按演示用角色控制器及 60 Hz 的 move_and_slide 移动，不沿曲线改写坐标。
## 一帧内连续发出最多 120 个物理移动请求，避免把墙钟耗时误计作真机帧速。
const Scene := preload("res://districts/glass_deep/31_jadefalls/module.tscn")
const Walker := preload("res://demo/31_walker.gd")
const ORDER := [1,-4,5,6,7,-8,9,7,10,11,12,13,20,21,25,-25,-21,-24,23,26,-26,-23,-22,17,18,-18,19,-19,-17,-16,-15,-14,-13,-12,-11,-10,-7,-6,-5,-3,-2]
const DT := 1./60.
var zone
var body
var ready_to_walk:=false
var idx:=-1
var step_index:=1
var road: Array[Vector3]=[]
var distance:=0.
var initial_distance:=0.
var total:=0.
var length_by_road: Dictionary={}
var seen: Dictionary={}
var stalls:=0
var best:=INF
var issues: Array=[]
var trace: Array=[]
var summary: Array=[]
var next_log:=0.
var start:=0
var done:=false
var final_code:=1
var wall_frames:=0
var peaks:=0
var route_id:=""

func _initialize() -> void:
	launch.call_deferred()

func launch() -> void:
	start=Time.get_ticks_msec()
	zone=Scene.instantiate()
	root.add_child(zone)
	body=Walker.new()
	root.add_child(body)
	body.setup(zone)
	body.can_play_steps=false
	await physics_frame
	await physics_frame
	ready_to_walk=true
	_next()

func _next() -> void:
	if idx>=0:
		var actual:=total-initial_distance
		var credited:=minf(distance,actual)
		if not length_by_road.has(route_id):
			length_by_road[route_id]=credited
		var entry:={"leg":idx,"road":route_id,"m":snappedf(actual,.001),"steps":body.steps,
				   "at":[body.position.x,body.position.y,body.position.z],"recovered":body.recoveries}
		summary.append(entry)
		print("31 实走 %02d  %s  %.2f m  到达 %s"%[idx+1,route_id,actual,body.position])
	idx+=1
	if idx>=ORDER.size():
		finish()
		return
	var leg: int=ORDER[idx]
	var route: Dictionary=zone.atlas.routes[absi(leg)-1]
	route_id=route.name
	road.clear()
	for p in route.points:
		road.append(zone.point(p))
	if route.kind=="seam":
		road[-1]=road[-1].lerp(road[-2],10.38/16.)
	if leg<0:
		road.reverse()
	if body.position.distance_to(road[0])>.52:
		issues.append("线路未接回 "+route_id+" 当前 "+str(body.position)+" 应为 "+str(road[0]))
		finish()
		return
	step_index=1
	initial_distance=total
	stalls=0
	best=INF
	distance=0.
	for i in range(1,road.size()):
		distance+=road[i].distance_to(road[i-1])

func _physics_process(_dt: float) -> bool:
	if done or not ready_to_walk:
		return false
	wall_frames+=1
	peaks=maxi(peaks,OS.get_static_memory_usage())
	for substep in 120:
		if done:
			break
		var p: Vector3=body.position
		var diff:=road[step_index]-p
		var range_2d:=Vector2(diff.x,diff.z).length()
		if range_2d<.215 and absf(diff.y)<.37:
			step_index+=1
			stalls=0
			best=INF
			if step_index>=road.size():
				_next()
			continue
		if range_2d<best-.027:
			stalls=0
			best=range_2d
		else:
			stalls+=1
		var intent:=Vector3(diff.x,0,diff.z).normalized()*minf(1.,sqrt(2.*19.*range_2d)/8.4)
		body.step(DT,intent,true,false)
		var walk:=p.distance_to(body.position)
		if stalls>110 or body.recoveries>0 or walk>.227 or body.steps>310000:
			var hits: Array=[]
			for i in body.get_slide_collision_count():
				var h=body.get_slide_collision(i)
				hits.append([str(h.get_collider().name),str(h.get_position()),str(h.get_normal())])
			var info:={"road":route_id,"waypoint":step_index,"at":str(p),"want":str(road[step_index]),
				"after":str(body.position),"move":walk,"recovered":body.recoveries,
				"near":zone.surface.obstacle(p,.405),"floor":str(zone.floor_height(p)),"contacts":hits}
			issues.append(info)
			finish()
			break
		total+=walk
		# 分层 0.5 m 体素统计第二份保守去重证据。每格最多只记累计通过它的 0.5 米。
		var key:=Vector3i((body.position*2.).floor())
		seen[key]=minf(.5,float(seen.get(key,0.))+walk)
		if total>=next_log:
			trace.append([body.steps,idx,snappedf(total,.001),snappedf(body.position.x,.001),
						snappedf(body.position.y,.001),snappedf(body.position.z,.001),body.is_on_floor()])
			next_log=total+5.0
			zone.set_focus(body.position)
	return false

func finish() -> void:
	if done:
		return
	done=true
	var once:=0.
	var coverage:=0.
	for v in length_by_road.values():
		once+=v
	for v in seen.values():
		coverage+=v
	if idx>=ORDER.size() and (once<6000 or body.position.distance_to(zone.place("桥头"))>.55 or length_by_road.size()!=26):
		issues.append("去重路线长度、回到入口或覆盖段数未达标")
	final_code=int(not issues.is_empty())
	var report:={"engine":Engine.get_version_info().string,"headless":DisplayServer.get_name(),
		"steps":body.steps,"recoveries":body.recoveries,"distance_m":total,"unique_route_m":once,
		"voxel_0_5m_capped_m":coverage,"route_totals":length_by_road,"completed":summary,
		"engine_frames":wall_frames,"batch_limit":120,"sim_step_s":DT,"wall_ms":Time.get_ticks_msec()-start,
		"static_peak_sample_bytes":peaks,"issues":issues,"trace_step_road_distance_xyz_floor":trace}
	print("31 长路 | 实际 %.3f m  分段单计 %.3f m  半米格限长 %.3f m  恢复 %d  问题 "%[total,once,coverage,body.recoveries],issues)
	var base:=ProjectSettings.globalize_path("res://").trim_suffix("/").get_base_dir()
	var folder:=base.path_join("proof/headless")
	DirAccess.make_dir_recursive_absolute(folder)
	var f:=FileAccess.open(folder.path_join("31_traverse.json"),FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(report,"\t"))
		f.close()
	else:
		final_code=1
	_stop.call_deferred()

func _stop() -> void:
	body.queue_free()
	zone.queue_free()
	await process_frame
	quit(final_code)
