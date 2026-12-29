extends SceneTree

const Scene=preload("res://demo/28_walk.tscn")
const Stats=preload("28_stats.gd")
var demo
var failures:=0
var sample_count:=0

func _initialize() -> void:
	_run.call_deferred()

func _turn(low:bool) -> void:
	demo.zone.set_low_detail(low)
	demo.zone.set_night(1. if low else 0.)
	demo.dark_target=demo.zone.darkness
	demo._lighting(true)
	var batch:=[]
	var interval:=[]
	for i in 12:await physics_frame
	var prev:=Time.get_ticks_usec()
	for i in 90:
		await physics_frame
		var now:=Time.get_ticks_usec()
		interval.append(now-prev)
		prev=now
		demo._look(Vector2(-.082 if i%18 else PI,.02*sin(.276*i)))
		demo._physics_process(1./60.)
		batch.append(Time.get_ticks_usec()-now)
		if not demo.cam.transform.is_finite() or demo.zone.blocked(demo.feet):failures+=1
	sample_count+=batch.size()
	print("28 ",("轻量夜" if low else "细景昼")," 模拟转镜单步脚本耗时 ",JSON.stringify(Stats.timing(batch)))
	print("28 同段物理回调间隔（含调度和限速） ",JSON.stringify(Stats.timing(interval)))
	print("28 同段引擎进程计数 ",JSON.stringify(Stats.memory()))

func _run() -> void:
	if DisplayServer.get_name()!="headless":
		printerr("仅供无窗口测逻辑")
		quit(2)
		return
	print("28 建场前 ",JSON.stringify(Stats.memory()))
	var begin:=Time.get_ticks_usec()
	demo=Scene.instantiate()
	demo.dry_run=true
	root.add_child(demo)
	demo.set_physics_process(false)
	print("28 独立场景入树耗时 ",(Time.get_ticks_usec()-begin)*.001," 毫秒")
	await _turn(false)
	await _turn(true)
	demo.free()
	for i in 3:await process_frame
	print("28 卸载后三个空闲帧 ",JSON.stringify(Stats.memory()))
	print("28 无窗口逻辑采样 ",sample_count,"，异常 ",failures,"。不表示 GPU 帧、整机占用或真机性能。")
	quit(0 if sample_count==180 and failures==0 else 1)
