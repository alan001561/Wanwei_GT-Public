extends SceneTree
## 保留主场景的原生 _physics_process，按帧投递键鼠输入。
## --fixed-fps 60 只用于消除无窗口显示驱动的节拍差异。
const Guest:=preload("res://demo/37_guest.tscn")
const Replay:=preload("37_replay.gd")
const Journal:=preload("res://demo/37_journal.gd")
var game
var events:=Replay.new()
var failed:=false
var log_items: Array=[]
var sample_us:=PackedInt64Array()
var began:=0
var previous:=0
var processed:=0
var last_action:=""
var saw_work:=false
var saw_chips:=false
var took_cut:=false
var served:=false
var walking_stages:=[]

func _initialize() -> void:
	call_deferred("_run")

func _tick() -> void:
	await physics_frame
	processed+=1
	var now:=Time.get_ticks_usec()
	if previous>0:sample_us.append(now-previous)
	previous=now
	if game.land.is_joining():
		saw_work=saw_work or (game.land._samples.visible and not game.rider.item.visible)
		saw_chips=saw_chips or game.land._curls.visible
	if game.land.stage==1:
		took_cut=took_cut or not game.land._wood_stock.get_child(game.land.selected).visible
	if game.land.stage==3 and game.air.vapour.visible:
		served=true

func _fail_at(msg:String) -> void:
	print("✘ ",msg,"，实到 ",events.where())
	failed=true

func _walk_to(point:Vector3) -> void:
	if failed:return
	var heading:=point-events.where()
	var max_frames:=roundi(heading.length()*22)+110
	events.aim(atan2(-heading.x,-heading.z))
	events.key(KEY_W,true)
	var stuck:=0
	var pos:=events.where()
	var initial:=processed
	for k in max_frames:
		await _tick()
		var p:=events.where()
		var dst:=point-p
		dst.y=0
		var speed:float=game.rider.speed.length()
		if dst.length()<.056+speed*speed/57.0:break
		if k%8==0:events.aim(atan2(-dst.x,-dst.z))
		if p.distance_to(pos)<.0004:stuck+=1
		else:stuck=0
		if stuck>16:break
		pos=p
	events.key(KEY_W,false)
	for j in 13:await _tick()
	var end:=events.where()
	if point.distance_to(end)>.269:_fail_at("在帧更新中未到达目标 "+str(point))
	log_items.append({"target":[point.x,point.y,point.z],"actual":[end.x,end.y,end.z],"frames":processed-initial})

func _hit(expected:String) -> void:
	if failed:return
	events.tap(KEY_E)
	for n in 35:await _tick()
	last_action=game.last_result.get("kind","")
	if last_action!=expected:_fail_at("真实事件应触发 "+expected+"，实得 "+last_action)
	if not walking_stages.has(game.land.stage):walking_stages.append(game.land.stage)
	print("  正常物理回调 ",expected,"，状态 ",game.land.stage,"，输入累计 ",game.event_count)

func _run() -> void:
	game=Guest.instantiate()
	game.testing=true
	game.journal=Journal.new("live_"+str(Time.get_ticks_usec())+"_"+str(OS.get_process_id()))
	root.add_child(game)
	events.guest=game
	events.land=game.land
	events.rider=game.rider
	await physics_frame
	await physics_frame
	began=Time.get_ticks_usec()
	if not game.is_physics_processing() or not game.land.is_physics_processing():_fail_at("物理回调关闭")
	await _walk_to(Vector3(0,0,-9.76))
	events.tap(KEY_R)
	await _hit("wood")
	await _walk_to(Vector3(0,0,-17.44))
	await _hit("door")
	await _walk_to(Vector3(0,0,-24.53))
	await _hit("join")
	for z in [-29.41,-41.4]:
		await _walk_to(Vector3(0,0,z))
		await _hit("door")
	for p in [[0,0,-45.69],[5.8,0,-45.69],[5.8,4.2,-57.45],[2.5,4.2,-57.45],[2.5,8.4,-45.52],[0,8.4,-45.52],[0,8.4,-59.48]]:
		await _walk_to(Vector3(p[0],p[1],p[2]))
	await _hit("door")
	await _walk_to(Vector3(0,8.4,-75.44))
	await _hit("door")
	await _walk_to(Vector3(-.327,8.4,-85.841))
	await _hit("dinner")
	await _walk_to(Vector3(0,8.4,-93.5))
	await _hit("door")
	for p in [[0,8.4,-101],[-34,8.4,-101],[-34,8.4,-67],[-34,0,-5.35],[-26,0,-1.76],[0,0,-1.76],[0,0,7.5]]:
		await _walk_to(Vector3(p[0],p[1],p[2]))
	await _hit("return")
	await _hit("end")
	if game.hud.menu=="end":events.tap(KEY_ENTER)
	for n in 5:await _tick()
	if game.hud.menu!="rest" or game.journal.serial!=1 or game.land.selected!=2 or game.land.stage!=4:_fail_at("归程或木色不完整")
	if not saw_work or not saw_chips or not took_cut or not served:_fail_at("实物反馈缺失")
	sample_us.sort()
	var report:={"headless":DisplayServer.get_name()=="headless","physics_callbacks":processed,"events":game.event_count,
		"travel_metres":game.rider.travel,"stage":game.land.stage,"verified_stages":walking_stages,"wood":game.land.selected,
		"cut_removed":took_cut,"closed_case":saw_work,"shavings":saw_chips,"steam":served,"checkpoints":log_items,
		"static_memory_bytes":OS.get_static_memory_usage(),"wall_seconds":float(Time.get_ticks_usec()-began)/1e6,"ok":not failed,
		"cpu_loop_p50_us":sample_us[sample_us.size()/2],"cpu_loop_p95_us":sample_us[floori(sample_us.size()*.95)],"cpu_loop_p99_us":sample_us[floori(sample_us.size()*.99)]}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/.37_output"))
	var out:=FileAccess.open("res://tests/.37_output/37_live.json",FileAccess.WRITE)
	out.store_string(JSON.stringify(report,"\t")+"\n")
	out.close()
	print("37 原生固定步 ",processed,"，里程 ",snappedf(game.rider.travel,.01),"，木片 ",took_cut,"，合匣 ",saw_work,"，刨花 ",saw_chips,"，热饭蒸汽 ",served)
	print("37 无窗口循环耗时（微秒） ",report.cpu_loop_p50_us," / ",report.cpu_loop_p95_us," / ",report.cpu_loop_p99_us,"，通过 ",not failed)
	game.queue_free()
	await process_frame
	quit(1 if failed else 0)
