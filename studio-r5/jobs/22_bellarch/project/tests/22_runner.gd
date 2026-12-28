extends SceneTree

const Stage = preload("res://districts/glass_deep/22_bellarch/module.tscn")
const Route = preload("res://districts/glass_deep/22_bellarch/22_routes.gd")
const District = preload("res://districts/glass_deep/22_bellarch/22_module.gd")
const Pilot = preload("res://demo/22_walk.gd")
const DT := 1.0/60
var world: District
var controller: Pilot
var notes: Array[String] = []
var checks := 0
var stalled := false
var ticking := false
var samples := 0
var max_drift := 0.0
var max_y_error := 0.0
var air_frames := 0
var tick_usec := PackedInt64Array()
var total_usec := 0
var first_usec := 0
var peak_bytes := 0
var roads_seen := {}
var streamed_cells := {}
var ground_count := 0
var distinct := 0.0
var name_of_test := "22_步行"

func _initialize() -> void:
	call_deferred("_boot")

func _boot() -> void:
	world = Stage.instantiate()
	root.add_child(world)
	world.manual_step = true
	controller = Pilot.new()
	root.add_child(controller)
	controller.setup(world)
	world.audio.mute(true)
	await physics_frame
	for i in 4:
		await idle_tick()
	print("22_行测 ",Engine.get_version_info().string," 引擎 ",ProjectSettings.get_setting("physics/3d/physics_engine")," 胶囊半径/高度 ",Pilot.RADIUS,"/",Pilot.HEIGHT," 单步秒 ",DT," 构建毫秒 ",snappedf(world.boot_usec*.001,.01))
	first_usec = Time.get_ticks_usec()
	await run_tests()
	finish()

func run_tests() -> void:
	await physics_frame

func expect(value: bool, text: String) -> void:
	checks += 1
	if not value:
		notes.append(text)
		if notes.size()<13:
			print("22_FAIL ",text)

func idle_tick(wish := Vector3.ZERO, fast := false, precise := true) -> void:
	await physics_frame
	var start := Time.get_ticks_usec()
	if ticking:
		world.advance(DT)
	controller.step(wish,DT,fast,precise)
	var cost := Time.get_ticks_usec()-start
	total_usec += cost
	tick_usec.push_back(cost)
	samples += 1
	if not controller.grounded:
		air_frames += 1
	else:
		ground_count += 1
	var y := world.floor_height(controller.position)
	var dy := absf(controller.position.y-y)
	max_y_error = maxf(max_y_error,dy)
	if samples%25==0:
		streamed_cells[Route.address(controller.position)] = true
		peak_bytes = maxi(peak_bytes,int(Performance.get_monitor(Performance.MEMORY_STATIC)))

func current() -> Vector3:
	return controller.position-Route.ZERO

func follow(data: PackedVector3Array, why: String, measure := false, fast := true) -> void:
	if stalled:
		return
	var prior := current()
	var distance_at_start := controller.travel
	for k in data.size():
		var point := data[k]
		var start := controller.travel
		var stationary := 0
		var loops := 0
		var shortest := INF
		var bound := ceili((point-current()).length()/(DT*3.0))+100
		while true:
			var diff := point-current()
			var aim := Vector3(diff.x,0,diff.z)
			var remaining := aim.length()
			if remaining<.061:
				break
			if remaining<shortest-.004:
				shortest = remaining
				stationary = 0
			else:
				stationary += 1
			loops += 1
			if stationary>16 or loops>bound or controller.recoveries>0:
				var candidate := current()+aim.normalized()*(Pilot.SPRINT if fast else Pilot.CRUISE)*DT
				print("22_停点复核 试行脚点 ",candidate," 面 ",world.floors.height(candidate)," 栈墙 ",world.floors.obstructed(candidate)," 门 ",world.lift.blocked(candidate)," 旅终 ",world.tunnels.stopped(candidate))
				for span in world.floors.spans:
					var planar: Vector3 = Geometry3D.get_closest_point_to_segment(candidate,span[0],span[1])
					if Vector2(planar.x-candidate.x,planar.z-candidate.z).length()<float(span[3])+.51 and candidate.y>planar.y-2.0 and candidate.y<planar.y+float(span[2])+.15:
						print("22_阻挡证据 ",span)
				var hit := "无"
				if controller.get_slide_collision_count()>0:
					var last := controller.get_last_slide_collision()
					hit = str(last.get_collider().name," ",last.get_normal())
				expect(false,"%s #%d 停滞 %s → %s 脚下 %s 阻挡 %s 最近碰撞 %s"%[why,k,current(),point,world.floor_height(controller.position),world.blocked(controller.position),hit])
				stalled = true
				return
			var rate := (Pilot.SPRINT if fast else Pilot.CRUISE)*(0.84 if world.holder=="手提" else 1.0)
			var wish := aim.normalized()*minf(1,remaining/(rate*DT))
			await idle_tick(wish,fast,true)
		var gap := absf(current().y-point.y)
		if gap>.092:
			expect(false,"%s #%d 高差 %.4f %s → %s"%[why,k,gap,current(),point])
			stalled = true
			return
		if measure and k>0:
			var ia := str(data[k-1])
			var ib := str(point)
			var key := ia+"|"+ib if ia<ib else ib+"|"+ia
			if not roads_seen.has(key):
				# 首次走完一段，里程取实际位移与设计长的较小值。反走用同一键。
				var sampled := minf(controller.travel-start,prior.distance_to(point))
				roads_seen[key] = sampled
				distinct += sampled
		prior = point
	print("22_走完 ",why,"  实走米 ",snappedf(controller.travel-distance_at_start,.01)," 到 ",current()," 去重累计 ",snappedf(distinct,.01))

func reverse_path(a: PackedVector3Array) -> PackedVector3Array:
	var b := a.duplicate()
	b.reverse()
	return b

func finish() -> void:
	expect(controller.recoveries==0,"发生安全回撤")
	var elapsed := (Time.get_ticks_usec()-first_usec)*.000001
	tick_usec.sort()
	var p50 := tick_usec[floori(tick_usec.size()*.5)]
	var p95 := tick_usec[floori(tick_usec.size()*.95)]
	var p99 := tick_usec[floori(tick_usec.size()*.99)]
	print("22_位移统计  轨迹米 %.3f  去重米 %.3f  去重段 %d  经过地址 %d  物理帧 %d  离地帧 %d  脚高差峰值米 %.6f  回撤 %d"%[controller.travel,distinct,roads_seen.size(),streamed_cells.size(),samples,air_frames,max_y_error,controller.recoveries])
	print("22_性能  无窗口含物理循环墙钟秒 %.3f  单帧平均墙钟毫秒 %.4f  控制段微秒 P50/P95/P99 %d/%d/%d  静态内存采样峰 MiB %.2f  画面帧时未验"%[elapsed,1000*elapsed/maxi(1,samples-4),p50,p95,p99,peak_bytes/1048576.0])
	print("22_断言 ",checks," 失败 ",notes.size())
	controller.free()
	world.free()
	print("22_RESULT ","PASS" if notes.is_empty() else "FAIL"," ",name_of_test)
	quit(0 if notes.is_empty() else 1)
