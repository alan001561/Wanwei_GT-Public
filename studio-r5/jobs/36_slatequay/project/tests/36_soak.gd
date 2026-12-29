extends RefCounted

## 只给获准真绘时段的长程采样。无窗口入口只核验导行函数，不生成帧数据。
const PATH:=["D36_37","fork_s","D36_41","home"]
var leg:=0
var elapsed:=0.
var stationary:=0.
var start_m:=0.
var last_m:=0.
var issue:=""
var passed:=[]

func aim(game) -> void:
	var target: String=PATH[leg]
	game.area.trail=target if target!="home" else ""
	game.area.return_guide=target=="home"
	game._guide_dt=0.
	game._update_status(1.)

static func prepare(game,low:bool,short_walk:=false) -> void:
	# 先从上一机位或上一档复位。两档的首帧不继承人物对照的碗、上次的湿足迹或相机。
	game.change_mode("play")
	game.camera_test=false
	game._ready36=false
	game.set_physics_process(false)
	game.hints=true
	game.hud.visible=true
	game.avatar.place(game.area.BASE)
	game.avatar.facing=0.
	game.avatar.socket.rotation.y=0.
	game.area.restore({"schema":1,"owner":game.area.REGION,"stage":0,"steam":0.,"rain":.86 if short_walk else .87,
		"damp":.94,"night":.70 if short_walk else .66,"guide":false,"notes":[]})
	game.area.set_process(true)
	game.area.set_low_detail(low)
	game.yaw=0.
	game.pitch=-.221 if short_walk else -.255
	game.current_distance=3.18
	game.desired_distance=3.18
	game.keylight.rotation_degrees=Vector3(-43,119,0)
	game.hud.remaining=0.
	if game.area.view!=null:
		game.area.view.effects.set_process(true)
		game.area.view._weather()
	game.sync_sun()
	game._camera(1.)
	game._update_status(1.)

func start(game,low:bool) -> void:
	prepare(game,low)
	start_m=game.avatar.odometer
	last_m=start_m
	aim(game)

func steer(game,dt:float) -> bool:
	var target: String=PATH[leg]
	var arrived: bool=game.info.get("id","")==target if target!="fork_s" else game.area.trail==""
	if arrived:
		if target.begins_with("D36_"):
			if game.area.interact(game.avatar.global_position)!="guide":
				issue="边口交互失败 "+target
				return true
		passed.append({"id":target,"metres":game.avatar.odometer-start_m,"at":str(game.avatar.global_position)})
		leg+=1
		if leg==PATH.size():return true
		aim(game)
	var direction: Vector2=game.hud.heading()
	var input:=Vector3(direction.x,0.,direction.y).rotated(Vector3.UP,game.yaw)
	var step:=clampf(dt,.0001,.05)
	elapsed+=step
	game.avatar.advance(input,true,step)
	if input.length_squared()>.2:
		game.yaw=lerp_angle(game.yaw,atan2(-input.x,-input.z),1.-exp(-4.63*step))
	game._camera(step)
	game._update_status(step)
	stationary=stationary+step if game.avatar.odometer-last_m<.00002 else 0.
	last_m=game.avatar.odometer
	if stationary>2.1 or last_m-start_m>10800. or elapsed>2400.:
		issue="长程未完成 "+str(target)+"，停步 "+game.avatar.hit+"，位置 "+str(game.avatar.global_position)
		return true
	return false

func measure(game,folder:String,low:bool) -> Dictionary:
	if DisplayServer.get_name()=="headless":return {"issue":"无窗口不采集帧数据"}
	start(game,low)
	var name36: String="36_soak_low.csv" if low else "36_soak_high.csv"
	var file:=FileAccess.open(folder+name36,FileAccess.WRITE)
	if not file:return {"issue":"长程日志不可写"}
	file.store_line("帧序,相邻帧间隔毫秒,下一目标,绘制调用,图元,静态内存字节,报告显存字节,场景节点,陈设簇,地形簇,岛内X,岛内Y,岛内Z,累计米")
	for j in range(60):await RenderingServer.frame_post_draw
	var last:=Time.get_ticks_usec()
	var times:=PackedFloat32Array()
	var peak_memory:=0
	var peak_video:=0
	for i in range(260000):
		await RenderingServer.frame_post_draw
		var now:=Time.get_ticks_usec()
		var ms:=float(now-last)*.001
		last=now
		times.append(ms)
		var q: Vector3=game.avatar.global_position
		var mem:=OS.get_static_memory_usage()
		var display:=int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))
		peak_memory=maxi(peak_memory,mem)
		peak_video=maxi(peak_video,display)
		file.store_line("%d,%.4f,%s,%d,%d,%d,%d,%d,%d,%d,%.4f,%.4f,%.4f,%.4f"%[i,ms,PATH[leg],
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),mem,display,game.get_tree().get_node_count(),
			game.area.view.groups.size(),game.area.view.patches.size(),q.x,q.y,q.z,game.avatar.odometer-start_m])
		if i%600==0:file.flush()
		if steer(game,ms*.001):break
	file.close()
	if passed.size()!=PATH.size() and issue.is_empty():issue="到达采样帧数上限，保留已采部分。"
	times.sort()
	var n:=times.size()
	return {"file":name36,"sha256":FileAccess.get_sha256(folder+name36),"low":low,"frames":n,
		"static_peak_bytes":peak_memory,"reported_video_peak_bytes":peak_video,
		"video_note":"显存计数为 0 时视为设备没有返回数据。","visits":passed,"issue":issue,
		"median_ms":times[n/2],"p95_ms":times[floori(n*.95)],"p99_ms":times[floori(n*.99)],"maximum_ms":times[-1]}
