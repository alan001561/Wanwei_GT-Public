extends SceneTree
## 单进程无窗口测试。包含场景逻辑、移动、相机、罗盘、音量更新和分片加载。
## 每个真实 physics_frame 手动推进同一份演示脚本一次，帧间隔含 60 Hz 等待。
const Guest=preload("res://demo/26_walk.tscn")
const TICKS:=300
const DT:=1./60.
var game: Node3D
var errors:=[]
var report:=[]

func _init() -> void:
	call_deferred("profile")

func stats(samples: Array) -> Dictionary:
	var s:=samples.duplicate()
	s.sort()
	return {"最小":s[0],"中位":s[s.size()/2],"P95":s[floori(.95*s.size())],"P99":s[floori(.99*s.size())],"最大":s[-1]}

func measure(low: bool) -> void:
	game.clear_input()
	var start: Vector3=game.region.HOME+Vector3(0.,0.,-47.)
	game.player.feet_at(start)
	game.region.set_focus(start)
	game.region.set_low_detail(low)
	game.yaw=0.
	game.pitch=.235
	game.apply_lighting()
	game.rig(DT,true)
	game.active_input=true
	for i in 6: await physics_frame
	var walk: float=game.player.walked
	var ray_start: int=game.rays
	var memory:=OS.get_static_memory_usage()
	var cpu:=[]
	var period:=[]
	var nodes:=[]
	var active:=[]
	var bytes:=[]
	var prior:=0
	game.keys={KEY_W:true,KEY_SHIFT:true}
	for j in TICKS:
		await physics_frame
		var t:=Time.get_ticks_usec()
		if j>0: period.append(t-prior)
		prior=t
		game._physics_process(DT)
		game.region._process(DT)
		game._process(DT)
		cpu.append(Time.get_ticks_usec()-t)
		bytes.append(OS.get_static_memory_usage())
		nodes.append(get_node_count())
		active.append(game.region.art.active.size())
	game.clear_input()
	var distance: float=game.player.walked-walk
	var rays: int=game.rays-ray_start
	var pos: Vector3=game.player.feet()
	var title:="轻" if low else "全"
	if distance<48. or not is_finite(game.region.floor_height(pos)) or rays!=5*TICKS:
		errors.append(title+" 距离或相机射线数错误")
	var summary:={"档":title,"位移起":str(start),"位移止":str(pos),"实走米":distance,"相机射线":rays,
		"无窗口CPU工作微秒":stats(cpu),"含调度间隔微秒":stats(period),"起始静态内存字节":memory,
		"静态内存字节":stats(bytes),"节点数":stats(nodes),"活跃网格":stats(active),
		"原始工作微秒":cpu,"原始含调度间隔微秒":period,"原始静态内存字节":bytes}
	report.append(summary)
	print("无窗口 CPU · ",title," · 实走 ",snappedf(distance,.01)," m · ",TICKS," 步 · 单步工作 μs ",summary["无窗口CPU工作微秒"]," · 静态内存峰 ",summary["静态内存字节"]["最大"]," 字节")
	print("含 60 Hz 等待的物理回调间隔 μs ",summary["含调度间隔微秒"]," · 相机射线 ",rays)

func profile() -> void:
	if DisplayServer.get_name()!="headless":
		printerr("本脚本限无窗口模式")
		quit(2)
		return
	game=Guest.instantiate()
	game.test_mode=true
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.region.set_process(false)
	await physics_frame
	for low in [false,true]:
		await measure(low)
	if absf(report[0]["实走米"]-report[1]["实走米"])>.002: errors.append("同起点高低档距离不等")
	var base:="res://.salt26_tests/26_profile_"+str(OS.get_process_id())+"_"+str(Time.get_ticks_usec())+"/"
	if DirAccess.make_dir_recursive_absolute(base)!=OK: errors.append("无法创建本组量测目录")
	var f:=FileAccess.open(base+"26_cpu.json",FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"版本":Engine.get_version_info().string,"显示":DisplayServer.get_name(),
			"物理每秒":Engine.physics_ticks_per_second,"样本数每档":TICKS,"GPU执行":false,"测量":report,"失败":errors},"\t",true,true))
		f.close()
		print("26_cpu · ",base,"26_cpu.json")
	else:
		errors.append("量测文件写入失败")
	game.score.shutdown()
	game.queue_free()
	await process_frame
	await process_frame
	print("26_saltchime 无窗口量测结束 · 失败 ",errors.size()," · 不含绘制或显卡帧时")
	for msg in errors: printerr(msg)
	quit(0 if errors.is_empty() else 1)
