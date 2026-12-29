extends SceneTree
## 排期后才由主控调用。真实取景写到组内独立目录，不覆盖旧证据。
const Scene=preload("res://demo/30_journey.tscn")
const Map=preload("res://districts/glass_deep/30_honeyreef/play/30_places.gd")
const B=Map.BASE
const P=Map.NS
const VIEWS:=[
	["入口",Vector3(0,2.17,4.14),Vector3(0,1.35,-12.)],
	["远景回望",Vector3(0,3.75,-107.),Vector3(0,12.9,-61.)],
	["中景花架",Vector3(-4.2,2.64,-1.93),Vector3(2.11,1.13,-10.49)],
	["近景巢脾",Vector3(1.81,1.43,-9.04),Vector3(2.75,.817,-10.5)],
	["灶房转角",Vector3(9.21,1.9,-17.39),Vector3(11.43,1.01,-21.43)],
	["低路仰望",Vector3(-126,-12.21,17.),Vector3(-126,-3.1,0)],
	["返桌糖盘",Vector3(6.45,1.48,2.33),Vector3(6.4,.914,3.66)]
]
var game
var output:=""
var results:=[]
var issues:=[]

func _initialize() -> void:
	call_deferred("start")

func start() -> void:
	var args:=OS.get_cmdline_user_args()
	if DisplayServer.get_name()=="headless" or (not args.has("--shots") and not args.has("--bench")):
		printerr("排期脚本仅供主控的图形复验，请在本地轻测中运行 verify.gd。")
		quit(2)
		return
	var suffix:="scheduled_%d_%d"%[int(Time.get_unix_time_from_system()),OS.get_process_id()]
	output="res://.30_tests/"+suffix
	if DirAccess.dir_exists_absolute(output) or DirAccess.make_dir_recursive_absolute(output)!=OK:
		printerr("无法创建新证据册，保留已有输出。")
		quit(2)
		return
	game=Scene.instantiate()
	game.test_id=suffix
	game.can_quit=false
	root.add_child(game)
	game.set_physics_process(false)
	game.region.set_physics_process(false)
	game.hud.visible=false
	await physics_frame
	if args.has("--shots"): await take_views()
	if args.has("--bench"): await measure()
	var report:=FileAccess.open(output+"/30_scheduled.json",FileAccess.WRITE)
	if report==null:
		printerr("无法写入排期记录。")
		quit(1)
		return
	report.store_string(JSON.stringify({"引擎":Engine.get_version_info().string,"后端":RenderingServer.get_current_rendering_driver_name(),
		"输出":results,"异常":issues,"需人工复核":["光色、可读性、闪动、遮脸","实机扬声器","外部获准人体脚底接触"]},"\t",true,true))
	report.close()
	print("取景册 ",output,"  文件或记录 ",results.size(),"  异常 ",issues.size())
	quit(0 if issues.is_empty() else 1)

func camera_at(row: Array) -> void:
	game.region.set_focus(B+row[1])
	game.lens.global_position=B+row[1]
	game.lens.look_at(B+row[2],Vector3.UP)
	game.region.village.animate(.0)

func take_views() -> void:
	# 仅为同机位布景使用游玩结算，不直接注入库存。
	var sim=game.region.sim
	sim.act("use",P+"first")
	sim.act("use",P+"marten")
	sim.advance(9.)
	sim.act("use",P+"arch")
	sim.act("use",P+"fire")
	sim.act("use",P+"meal")
	sim.advance(9.)
	for cheap in [false,true]:
		game._set_detail(cheap)
		for night in [0.,1.]:
			game._set_day(night)
			for row in VIEWS:
				camera_at(row)
				for i in 4: await RenderingServer.frame_post_draw
				var frame:=root.get_texture().get_image()
				var file:="30_%s_%s_%s.png"%[row[0],"低" if cheap else "高","夜" if night>0. else "昼"]
				if frame==null or frame.is_empty() or frame.save_png(output.path_join(file))!=OK:
					issues.append("无法取得 "+file)
				else:
					results.append({"文件":file,"宽":frame.get_width(),"高":frame.get_height(),"机位":str(row[1]),"朝向":str(row[2])})

func measure() -> void:
	for cheap in [false,true]:
		game._set_detail(cheap)
		for row in VIEWS:
			camera_at(row)
			var times:Array[float]=[]
			var peak:=0.
			var us:=Time.get_ticks_usec()
			var slow_count:=0
			for j in 780:
				game.region.village.animate(1./60.)
				var base:Vector3=row[2]-row[1]
				game.lens.look_at(game.lens.position+base.rotated(Vector3.UP,.26*sin(j*.026)),Vector3.UP)
				await RenderingServer.frame_post_draw
				var now:=Time.get_ticks_usec()
				if j>=60:
					var ms:=float(now-us)*.001
					times.append(ms)
					peak=maxf(peak,Performance.get_monitor(Performance.MEMORY_STATIC))
					if ms>33.34: slow_count+=1
				us=now
			times.sort()
			results.append({"点":row[0],"低配":cheap,"样本":times.size(),"P50毫秒":times[360],"P95毫秒":times[683],
				"P99毫秒":times[712],"最慢毫秒":times[-1],"超过33毫秒":slow_count,"引擎静态内存峰值字节":int(peak)})
