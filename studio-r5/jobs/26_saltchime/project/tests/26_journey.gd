extends SceneTree
## 跨页帧时间测试。常规 --headless 只试两档短程。总控图形排期才可追加 --scheduled。
## 走同一条路时固定每步仿真 1/60 秒，每步等待真实绘制完成，保留每一帧的原始间隔。
const Demo=preload("res://demo/26_walk.tscn")
const TICK:=1./60.
const ROUTES:=[
	["startE","eastA","eastB","tail0","-tail0","-eastB","-eastA","-startE"],
	["startN","bridge","northA","northB","tail1","-tail1","-northB","-northA","-bridge","-startN"],
	["startS","southA","southB","tail2","-tail2","-southB","-southA","-startS"],
	["startW","low","-bridge","-startN"],
	["startN","bridge","northA","upper","-eastA","-startE"],
	["startE","eastA","lower","-southA","-startS"]]
const PROBE:=[["startN","bridge","-bridge","-startN"]]
var game: Node3D
var rows:=[]
var failed:=[]
var scheduled:=false
var directory:=""
var routes:={}
var visited:={}
var steps:=0
var last_draw:=0
var between: Array=[]
var travel:=0.
var page:=Vector2i(-1,-1)
var raw: FileAccess
var current_id:=""
var slow_at:=""
var worst:=0
var peak:=0
var max_loaded:=0
var max_video:=0.

func _init() -> void:
	call_deferred("drive")

func page_for(p: Vector3) -> Vector2i:
	return Vector2i(floori((p.x+16384.)/256.),floori((p.z+16384.)/256.))

func record_frame() -> void:
	var t:=Time.get_ticks_usec()
	var elapsed:=t-last_draw
	last_draw=t
	var pos: Vector3=game.player.feet()
	page=page_for(pos)
	visited[page]=true
	var memory:=OS.get_static_memory_usage()
	var loaded: int=game.region.art.active.size()
	peak=maxi(peak,memory)
	max_loaded=maxi(max_loaded,loaded)
	if not scheduled: return
	var calls:=int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var video:=int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))
	max_video=maxf(max_video,video)
	if elapsed>worst:
		worst=elapsed
		slow_at=str(pos)
	between.append(elapsed)
	raw.store_csv_line(PackedStringArray([str(steps),current_id,str(int(game.region.low)),str(game.region.night),
		str(pos.x),str(pos.y),str(pos.z),str(page.x),str(page.y),str(loaded),str(memory),str(video),str(calls),str(elapsed)]))

func route(label: String) -> bool:
	current_id=label
	var reverse:=label.begins_with("-")
	var route_data: Dictionary=routes[label.trim_prefix("-")]
	var line: PackedVector3Array=route_data.line.duplicate()
	if reverse: line.reverse()
	var old_count:=steps
	var initial:=travel
	between.clear()
	worst=0
	slow_at=""
	peak=0
	max_loaded=0
	max_video=0.
	if game.player.feet().distance_to(game.region.HOME+line[0])>.21:
		failed.append(label+" 起点断开 "+str(game.player.feet()))
		return false
	if scheduled:
		await RenderingServer.frame_post_draw
		last_draw=Time.get_ticks_usec()
	for p in line:
		var goal: Vector3=game.region.HOME+p
		var iterations:=0
		while true:
			var v: Vector3=goal-game.player.feet()
			v.y=0.
			if v.length()<.012: break
			iterations+=1
			var speed:=11.9 if maxf(absf(p.x),absf(p.z))>63. else 7.3
			var moved: float=game.player.go(v.limit_length(speed*TICK))
			if moved<.0002 or iterations>380:
				failed.append(label+" 行走阻塞 "+str(game.player.feet()))
				return false
			steps+=1
			travel+=moved
			game.player.locomotion(moved/TICK,v.normalized(),TICK)
			game.region.set_focus(game.player.feet())
			game.yaw=lerp_angle(game.yaw,atan2(-v.x,-v.z),.167)
			game.pitch=.184+.109*sin(travel*.048)
			game.rig(TICK)
			if steps%6==0: game.refresh()
			if scheduled:
				await RenderingServer.frame_post_draw
				record_frame()
			else:
				record_frame()
				if steps%120==0: await physics_frame
	var row:={"路段":label,"方向":route_data.path.name,"轻装":game.region.low,"夜":game.region.night,
		"距离米":travel-initial,"步数":steps-old_count,"引擎静态内存峰字节":peak,"网格峰":max_loaded}
	if scheduled:
		var n:=between.size()
		if n<1:
			failed.append(label+" 未取得帧")
			return false
		between.sort()
		row["绘制间隔微秒"]={"中位":between[n/2],"P95":between[floori(n*.95)],"P99":between[floori(n*.99)],"最大":worst}
		row["最慢帧脚点"]=slow_at
		row["显存报告峰字节"]=max_video
		raw.flush()
	rows.append(row)
	print("长测分段 · ",row)
	return true

func drive() -> void:
	scheduled="--scheduled" in OS.get_cmdline_user_args()
	var dummy:=DisplayServer.get_name()=="headless"
	var driver:=RenderingServer.get_current_rendering_driver_name()
	if (scheduled and (dummy or not driver.begins_with("opengl3"))) or (not scheduled and not dummy):
		printerr("跨页脚本只允许无窗口短程或总控排期后的 OpenGL3 长测。")
		quit(2)
		return
	var name:="26_road_gpu_" if scheduled else "26_road_probe_"
	directory="res://.salt26_tests/"+name+str(OS.get_process_id())+"_"+str(Time.get_ticks_usec())+"/"
	if DirAccess.make_dir_recursive_absolute(directory)!=OK:
		printerr("跨页记录目录不可写")
		quit(2)
		return
	if scheduled:
		raw=FileAccess.open(directory+"26_frames.csv",FileAccess.WRITE)
		if not raw:
			printerr("无法创建帧记录")
			quit(2)
			return
		raw.store_csv_line(PackedStringArray(["序号","路段","轻装","夜","X","Y","Z","IX","IZ","活跃实例","静态内存字节","报告显存字节","绘制调用","帧间隔微秒"]))
	game=Demo.instantiate()
	game.test_mode=true
	root.add_child(game)
	game.active_input=false
	game.set_physics_process(false)
	game.score.silence(true)
	await physics_frame
	await physics_frame
	for data in game.guide.routes: routes[data.path.id]=data
	var tours:=ROUTES if scheduled else PROBE
	for low in [false,true]:
		game.region.set_low_detail(low)
		game.region.set_focus(game.region.HOME)
		game.yaw=.737
		game.rig(TICK,true)
		for n in tours.size():
			game.target_night=float(n%2)
			game.region.set_night(game.target_night)
			game.apply_lighting()
			if scheduled:
				for i in 36: await RenderingServer.frame_post_draw
			for key in tours[n]:
				if not await route(key): break
			if game.player.feet().distance_to(game.region.HOME)>.09: failed.append("回路未闭合")
			if not failed.is_empty(): break
		if not failed.is_empty(): break
	if scheduled:
		raw.close()
		if travel<40000. or visited.size()<35: failed.append("长测未覆盖计划路段")
	elif travel<880. or visited.size()<2:
		failed.append("短程未跨页")
	var report:={"版本":Engine.get_version_info().string,"实际图形长测":scheduled,"驱动":driver,"步数":steps,
		"总里程米":travel,"寻址单元":visited.size(),"分段":rows,"失败":failed}
	var f:=FileAccess.open(directory+"26_road.json",FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(report,"\t",true,true))
		f.close()
	else:
		failed.append("无法写入测试报告")
	game.score.stop_streams()
	await create_timer(.19).timeout
	game.score.shutdown()
	game.queue_free()
	await process_frame
	await process_frame
	print("26_road · ",directory,"26_road.json")
	print("跨页",("图形长测" if scheduled else "无窗口短程")," · ",steps," 步 · ",snappedf(travel,.01)," m · 地址 ",visited.size()," · 失败 ",failed.size())
	for reason in failed: printerr(reason)
	quit(0 if failed.is_empty() else 1)
