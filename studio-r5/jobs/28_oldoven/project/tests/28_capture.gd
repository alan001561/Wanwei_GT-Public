extends SceneTree

# 只在总控拿到真实绘制时段后使用。无真实图形设备时停止，不填入替代画面。
const Scene=preload("res://demo/28_walk.tscn")
const Shots=preload("28_shots.gd")
const Stats=preload("28_stats.gd")
const LONG_VIEWS=["28_02_open","28_04_lite","28_22_table","28_24_roof","28_26_roof_lite"]
var demo
var rig
var output:=""
var rows:=[]
var benchmark:=false
var has_actor:=false

func _initialize() -> void:
	_run.call_deferred()

func _fail(text:String) -> void:
	printerr("28 真绘未完成 · ",text)
	if is_instance_valid(demo):demo.free()
	quit(2)

func _timed(view:Dictionary,count:int) -> Dictionary:
	var times:=[]
	var calls:=[]
	var verts:=[]
	var start:=Time.get_ticks_usec()
	for frame in count:
		if view.stage==8:
			demo.yaw=rig.worst_yaw+TAU*frame/count*4.
			demo._camera(1./60.)
		elif view.stage==0:
			demo.cam.rotation.y=sin(TAU*frame/count*2.)*1.23
		else:demo.cam.rotation.y=sin(TAU*frame/count)*.585
		demo.zone.advance(1./60.)
		await RenderingServer.frame_post_draw
		var now:=Time.get_ticks_usec()
		times.append(now-start)
		start=now
		calls.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		verts.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	var stats:=Stats.timing(times)
	stats["max_calls"]=calls.max()
	stats["max_primitives"]=verts.max()
	stats["engine"]=Stats.memory()
	stats["video_bytes_if_reported"]=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)
	var csv:String=output+"/"+view.key+"_frame_us.csv"
	var file:=FileAccess.open(csv,FileAccess.WRITE)
	if not file:return {}
	file.store_line("frame,post_draw_us,reported_calls,reported_primitives")
	for i in count:file.store_line("%d,%d,%d,%d"%[i,times[i],calls[i],verts[i]])
	file.close()
	stats["csv_sha256"]=FileAccess.get_sha256(csv)
	return stats

func _run() -> void:
	var flags:=OS.get_cmdline_user_args()
	if DisplayServer.get_name()=="headless" or "--28-slot" not in flags or "--28-proof" not in flags:
		_fail("请留待总控错峰，必须有真实设备和专用选项")
		return
	if RenderingServer.get_current_rendering_method()!="gl_compatibility":
		_fail("本组对照要求 Compatibility")
		return
	benchmark="--28-bench" in flags
	output="res://.28_review/take_%d_%d"%[int(Time.get_unix_time_from_system()),OS.get_process_id()]
	if DirAccess.dir_exists_absolute(output) or DirAccess.make_dir_recursive_absolute(output)!=OK:
		_fail("不能新建独立现场证据目录")
		return
	demo=Scene.instantiate()
	demo.dry_run=true
	root.add_child(demo)
	if "--28-actor" in flags:
		# 仅由总控在其可丢弃的测试副本内放入已授权、脚底为原点的参考场景。
		var actor_path:="res://tests/28_permitted_actor.tscn"
		if not ResourceLoader.exists(actor_path):
			_fail("未提供已获许可的隔离演员")
			return
		var model=load(actor_path).instantiate()
		if not model is Node3D or model.find_children("*","Skeleton3D",true,false).is_empty() or not model.find_children("*","Camera3D",true,false).is_empty():
			model.free()
			_fail("参考件须含既有骨骼并移除主相机")
			return
		demo.zone.contact_marker.add_child(model)
		has_actor=true
	rig=Shots.new(demo)
	for view in rig.views:
		if not await rig.prepare(view,self):
			_fail(view.name+" "+rig.error)
			return
		# 食物特写及沿途第一视角的光心过于靠近头部，演员对照只取专门留身位的镜头。
		if has_actor and not view.actor_view:continue
		for frame in 14:await RenderingServer.frame_post_draw
		var img:Image=root.get_texture().get_image()
		if img==null or img.is_empty() or img.get_width()<320 or img.get_height()<180:
			_fail("视窗未成功回读 "+view.name)
			return
		var label:String=view.key+("_actor" if has_actor else "_empty")+".png"
		var path:=output+"/"+label
		if img.save_png(path)!=OK:
			_fail("不能写入 "+label)
			return
		var row:Dictionary=rig.receipt(view)
		row["actor_attached"]=has_actor
		row["file"]=label
		row["sha256"]=FileAccess.get_sha256(path)
		row["pixels"]=[img.get_width(),img.get_height()]
		if benchmark and view.key in LONG_VIEWS:
			row["post_draw"]=await _timed(view,600)
			if row.post_draw.is_empty():
				_fail("帧时间记录失败")
				return
		rows.append(row)
		print("28 设备回读 ",label," ",img.get_size())
	if rows.size()!=(16 if has_actor else 38):
		_fail("未采足预定机位")
		return
	var stream:=FileAccess.open(output+"/28_review.json",FileAccess.WRITE)
	if not stream:
		_fail("无法写入采集目录索引")
		return
	var report:={"owner":"28_oldoven","contract":demo.zone.CONTRACT,"version":ProjectSettings.get_setting("application/config/version"),
		"actor_supplied":has_actor,"benchmark":benchmark,"views":rows,
		"device":RenderingServer.get_video_adapter_name(),"method":RenderingServer.get_current_rendering_method(),
		"engine":Engine.get_version_info().string,"note":"PNG 为原始视窗输出，帧间隔含交换等待。画面和角色接触由总控复核。"}
	stream.store_string(JSON.stringify(report,"\t",true,true))
	stream.close()
	demo.free()
	print("28 现场回读结束 ",output,"，待人工看片")
	quit(0)
