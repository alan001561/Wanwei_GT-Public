extends SceneTree

## 从启动场景逐帧行走。只派送输入事件。地坪、速度、位置、碰撞、镜头和朝向由演示层处理。
const Guest := preload("res://demo43/43_guest.gd")
const Road := preload("res://districts/glass_deep/43_hearthwheel/43_paths.gd")
const StoragePaths := preload("res://demo43/43_store.gd")
const O := Road.ORIGIN
var guest: Guest
var bad := 0
var checks := 0
var frames := 0
var metres := 0.0
var biggest := 0.0
var worst_floor := 0.0
var off_floor := 0
var off_streak := 0
var foot := O
var stick := Vector2.ZERO
var running := false
var port := ""
var inbound := false
var next_plane := 0.0
var cuts := PackedVector3Array()
var starts := {"D42_43":96,"D43_44":96,"D38_43":192}
var ends := {"D42_43":2024,"D43_44":2024,"D38_43":2024}
var samples := PackedInt32Array()
var clock_at := 0
var start := 0
var peak := 0
var passes := {}
var rested := {}

func _initialize() -> void:
	start = Time.get_ticks_msec()
	call_deferred("_run")

func want(ok: bool,msg: String) -> bool:
	checks += 1
	if not ok:
		bad += 1
		printerr("43 实走失败  ",msg,"  ",guest.walker.position-O if is_instance_valid(guest) else O,"  帧 ",frames)
	return ok

func boot() -> bool:
	if DisplayServer.get_name()!="headless":
		printerr("只在无窗口模式验证")
		return false
	var scene: PackedScene = load(ProjectSettings.get_setting("application/run/main_scene"))
	guest = scene.instantiate()
	root.add_child(guest)
	await physics_frame
	await physics_frame
	await physics_frame
	clock_at = Time.get_ticks_usec()
	return want(guest.first_ready and not guest.allow_save and guest.walker.position.distance_to(O)<.02 and guest.walker.is_on_floor(),"从隔离主入口出生")

func send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func key(code: Key,down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	send(event)

func tap(code: Key) -> void:
	key(code,true)
	key(code,false)

func button(code: JoyButton,held: bool) -> void:
	var btn := InputEventJoypadButton.new()
	btn.button_index = code
	btn.pressed = held
	send(btn)

func steer(world: Vector2,sprint: bool) -> void:
	# Godot 绕 Y 正向旋转，在 XZ 平面相当于逆时针转负角。
	var aim := world.rotated(guest.yaw)
	if sprint!=running:
		button(JOY_BUTTON_RIGHT_SHOULDER,sprint)
		running = sprint
	for axis in 2:
		if not is_equal_approx(stick[axis],aim[axis]):
			var event := InputEventJoypadMotion.new()
			event.axis = JOY_AXIS_LEFT_X if axis==0 else JOY_AXIS_LEFT_Y
			event.axis_value = aim[axis]
			send(event)
	stick = aim

func _chain(p: Vector3) -> float:
	if port=="D38_43":
		return O.z-p.z
	return -p.x if port=="D42_43" else p.x

func _mark_crossing(p: Vector3) -> void:
	# 西、东按离开中庭的 X 距离切片，北按负 Z。三块由两条对角线和中庭隔开。
	# 每个横断面只收首次穿越的插值落脚，正反各一次。相邻切片的弦长小于等于实走弧长。
	var a := _chain(foot)
	var b := _chain(p)
	if b>=starts[port] and b<=ends[port]:
		var north := O.z-p.z
		if (port=="D38_43" and north<=absf(p.x)+50) or (port!="D38_43" and north>=absf(p.x)+50):
			want(false,"独占走廊相交 "+port)
			return
	if next_plane<starts[port] or next_plane>ends[port]:
		return
	if (a<=next_plane and b>next_plane and not inbound) or (a>=next_plane and b<next_plane and inbound):
		cuts.append(foot.lerp(p,(next_plane-a)/(b-a)))
		next_plane += -8 if inbound else 8

func frame() -> void:
	await physics_frame
	var now := Time.get_ticks_usec()
	var elapsed := now-clock_at
	clock_at = now
	frames += 1
	if frames%8==0:
		samples.append(elapsed)
		if frames%240==0:
			peak = maxi(peak,OS.get_static_memory_usage())
	var p := guest.walker.position
	var step := p.distance_to(foot)
	biggest = maxf(biggest,step)
	var gap := absf(p.y-guest.mill.floor_height(p))
	worst_floor = maxf(worst_floor,gap)
	if guest.walker.is_on_floor():
		off_streak = 0
	else:
		off_streak += 1
		off_floor += 1
	if not p.is_finite() or step>.17 or gap>.065 or guest.mill.blocked(p) or off_streak>2:
		want(false,"跳步 %.4f 或离地 %.4f 持续 %d，障碍 %s" % [step,gap,off_streak,guest.mill.road.inside_obstacle(p)])
		return
	if port!="":
		_mark_crossing(p)
	metres += step
	foot = p

func settle(n:=17) -> void:
	steer(Vector2.ZERO,false)
	for j in n:
		if bad:
			return
		await frame()

func walk(p: Vector3,stop:=true) -> void:
	if bad:
		return
	var last := Road.flat(p-foot).length()
	var limit := ceili(last*18.0+148.0)
	var still := 0
	var acceptable := .092 if stop else .72
	while last>acceptable and not bad:
		var gap := Road.flat(p-foot)
		var throttle := clampf(last*1.65,.24,1.0) if stop else 1.0
		steer(gap.normalized()*throttle,not stop or last>2.08)
		await frame()
		var d := Road.flat(p-foot).length()
		still = still+1 if d>=last-.0002 else 0
		last = d
		limit -= 1
		if limit<0 or still>52:
			want(false,"阻在 %s 前，尚差 %.3f，前方 %s" % [str(p-O),d,guest.mill.road.inside_obstacle(foot+Vector3(gap.x,0,gap.y).normalized()*.19)])
			return
	if stop and not bad:
		await settle()
		want(p.distance_to(foot)<.28,"精停 "+str(p-O))

func _travel(id: String,back: bool) -> PackedVector3Array:
	var path: PackedVector3Array = guest.mill.road.trails[id].duplicate()
	if back:
		path.reverse()
	port = id
	inbound = back
	next_plane = ends[id] if back else starts[id]
	cuts = PackedVector3Array()
	var begin := metres
	var f := frames
	for k in range(1,path.size()):
		if bad:
			return cuts
		var stop := k==path.size()-1
		if not stop:
			stop = path[k-1].direction_to(path[k]).dot(path[k].direction_to(path[k+1]))<.88
		var halt := ""
		if not back:
			for key in guest.mill.ground.gallery.alcoves:
				var record: Array = guest.mill.ground.gallery.alcoves[key]
				if record[0]==id and path[k].distance_to(record[2])<.012:
					halt = key
					break
		await walk(path[k],stop or halt!="")
		if halt!="" and not bad:
			# 旁移、驻足与回到路心均不纳入去重。每个小栈都实按两次，改向后再继续外出。
			port = ""
			await walk(guest.mill.road.stops[halt][0])
			if not want(guest.last_stop==halt,"外廊歇脚 "+halt):
				return cuts
			tap(KEY_E)
			want(guest.guide==id and guest.last_result.key==halt,"歇脚点引回本廊")
			print("43 歇脚  ",id,"  ",halt,"  ",foot,"  ",guest.last_result.text)
			tap(KEY_E)
			want(guest.guide=="" and guest.chosen==id,"再次按键沿路续行")
			rested[halt] = true
			await walk(path[k])
			port = id
		if k%44==0:
			tap(KEY_L)
			print("43 过点  ",id,"  ","返" if back else "往","  ",k,"  ",foot.snapped(Vector3.ONE*.01),"  细节 ",not guest.mill.low)
	want(cuts.size()==1+int((ends[id]-starts[id])/8.0),id+" 横断面不完整")
	port = ""
	print("43 单程  ",id,"  ","返" if back else "往","  落脚 ",foot,"  帧 ",frames-f,"  实际 %.3f 米  截面 %d" % [metres-begin,cuts.size()])
	if back:
		cuts.reverse()
	return cuts

func _port(id: String) -> float:
	if bad:
		return 0.0
	want(foot.distance_to(O)<.28,id+" 出发")
	var outward := await _travel(id,false)
	if bad:
		return 0
	want(guest.last_stop==id,id+" 终点交互")
	var n: Vector3 = Road.PORTS[id][1]
	var end: Vector3 = Road.PORTS[id][0]
	steer(Road.flat(n),true)
	for j in 49:
		await frame()
		if bad:
			return 0
	await settle()
	var distance := (end-foot).dot(n)
	want(distance>=10.439 and distance<10.65 and guest.last_stop==id,id+" 独立终点应在实物止步缆前")
	tap(KEY_E)
	want(guest.last_result.get("guide",false) and guest.guide==id and not guest.mill.road.limits_open[id],id+" 保持关闭并发出回程引导")
	var heading := Vector3.FORWARD.rotated(Vector3.UP,guest.yaw)
	want(heading.dot(n)<-.95,id+" 实际转向栈口")
	print("43 终点  ",id,"  顶缆止步 %.4f 米  引导方向 " % distance,heading)
	# 在接应段临界处掉头、再到达，排除整个重试段。
	await walk(end-n*15.55)
	await walk(end-n*11.45)
	tap(KEY_E)
	want(guest.guide==id,id+" 临界重试")
	# 独立演示仍以闭缆为终点。仅在测试中模拟宿主解缆，行至本侧余 0.82 米后原路返回。
	# 此时 port 为空，临界重试和本段都不进横断面计距。
	guest.mill.set_gate_open(id,true)
	await settle(3)
	if not want(guest.mill.ground.gates[id].disabled and guest.last_stop=="",id+" 解缆后撤终点"):
		return 0
	await walk(end-n*.82)
	var margin := (end-foot).dot(n)
	want(margin>.5 and margin<1.19 and guest.walker.is_on_floor() and Road.valid(foot),id+" 未越过冻结界线")
	await walk(end-n*11.45)
	guest.mill.set_gate_open(id,false)
	await settle(3)
	want(not guest.mill.ground.gates[id].disabled and guest.last_stop==id,id+" 再收缆后恢复本侧交互")
	print("43 模拟宿主解缆  ",id,"  本侧余 %.4f 米  同口逆走再收缆，不计距" % margin)
	var back := await _travel(id,true)
	if bad:
		return 0
	want(foot.distance_to(O)<.28 and guest.guide.is_empty(),id+" 回到出生地并结束引导")
	var credited := 0.0
	var worst := 0.0
	for i in outward.size():
		worst = maxf(worst,outward[i].distance_to(back[i]))
		if i>0:
			credited += minf(outward[i-1].distance_to(outward[i]),back[i-1].distance_to(back[i]))
	want(worst<2.3,id+" 双向走廊偏差 %.3f" % worst)
	print("43 去重  ",id,"  独占轴距 ",starts[id]," 至 ",ends[id]," 米  每 8 米取双向较短弦  %.3f 米  最大错位 %.3f 米" % [credited,worst])
	passes[id] = [outward,back]
	return credited

func report() -> void:
	if not samples.is_empty():
		samples.sort()
		print("43 无窗口步间隔  固定模拟 60 Hz  每八步采样 ",samples.size(),"  微秒 P50/P95/P99 ",samples[floori(samples.size()*.50)],"/",samples[floori(samples.size()*.95)],"/",samples[floori(samples.size()*.99)],"  引擎静态分配采样峰值 ",peak," 字节  总耗时 ",Time.get_ticks_msec()-start," 毫秒")
	print("43 落脚记录  物理帧 ",frames,"  距离含回头路 %.3f 米  最大步长 %.4f 米  最大地坪误差 %.5f 米  未贴地帧 %d" % [metres,biggest,worst_floor,off_floor])

func _record() -> void:
	if not OS.get_cmdline_user_args().has("--trace43"):
		return
	var folder := StoragePaths.work_root()
	var file := FileAccess.open(folder.path_join("43_transects.csv"),FileAccess.WRITE)
	if not want(file!=null,"横断面记录写入"):
		return
	file.store_line("口,轴距米,往X,往Y,往Z,返X,返Y,返Z")
	for id in passes:
		var track: Array = passes[id]
		for i in track[0].size():
			var a: Vector3 = track[0][i]
			var b: Vector3 = track[1][i]
			file.store_line("%s,%d,%.7f,%.7f,%.7f,%.7f,%.7f,%.7f" % [id,starts[id]+i*8,a.x,a.y,a.z,b.x,b.y,b.z])
	file.flush()
	want(file.get_error()==OK,"横断面记录刷新")
	file.close()

func _run() -> void:
	if not await boot():
		quit(1)
		return
	print("43 三口实走  手柄左杆、右肩与键盘 E  仅按移动控制器落脚计距")
	var credited := 0.0
	for id in Road.PORTS:
		credited += await _port(id)
		if bad:
			break
	if not bad:
		want(credited>=6000.0 and passes.size()==3 and rested.size()==9,"三口、九栈或双向保守去重不足六公里")
		_record()
		await walk(guest.mill.get_node("Return").position)
		tap(KEY_E)
		want(guest.finished and guest.mill.snapshot().finished,"三条外廊后可在栈口结束")
	report()
	print("43 长路结束  保守去重 %.3f 米  断言 %d  失败 %d" % [credited,checks,bad])
	guest.queue_free()
	await process_frame
	quit(1 if bad else 0)
