extends SceneTree

# --plan39 只验机位、五态和镜头净空。--slot39 由总控在获排期的本组复验副本运行。
# 图形样本为定机位实景，准备状态由本区业务动作产生，不计入按键实走证据。
const Play=preload("res://tests/39_guest.gd")
const T=preload("res://districts/glass_deep/39_bronzespring/39_topology.gd")
const K=preload("res://districts/glass_deep/39_bronzespring/39_kitchen.gd")
var visitor:Play
var app
var shots:Array[Dictionary]=[]
var report:Array[Dictionary]=[]
var plan:=true
var path:=""
var metric_ok:=false
var clockfile:FileAccess
var camera:Camera3D
var frames:=0

func _initialize() -> void:
	check.call_deferred()

func _shot(tag:String,at:Vector3,towards:Vector3,light:int,phase:="fresh",low:=false,ui:="off",fov:=59.) -> void:
	shots.append({"id":"39_"+tag,"eye":at,"aim":towards,"light":light,"phase":phase,"low":low,"ui":ui,"fov":fov})

func _list() -> void:
	var base:=T.BASE
	var palace=app.part.palace
	var place:Vector3=palace.fill_position
	var meal:Vector3=palace.seat_position
	var front:=base+Vector3(0,1.50,.0)
	var gaze:=base+Vector3(.0,2.95,-18.3)
	for i in 5:_shot("01_gate_%02d"%i,front,gaze,i)
	_shot("02_gate_low",front,gaze,0,"fresh",true)
	_shot("03_gate_hud",front,gaze,0,"fresh",false,"walk")
	_shot("04_map_close",front,gaze,0,"fresh",false,"map")
	_shot("05_wheel",base+Vector3(-2.21,1.50,-6.01),base+T.STAND+Vector3(-.81,1.12,.41),0,"valve")
	_shot("06_tool",base+T.SHELF+Vector3(-.52,1.50,1.81),base+T.SHELF+Vector3(0,.99,.0),3)
	_shot("07_waterline",place+Vector3(.432,.485,.617),place+Vector3(0,.104,0),0,"pour",false,"off",37.)
	_shot("08_waterline_low",place+Vector3(.432,.485,.617),place+Vector3(0,.104,0),0,"pour",true,"off",37.)
	var fire:Vector3=palace.cookers[0].pot
	_shot("09_heat",fire+Vector3(1.25,.591,.596),fire+Vector3(0,.074,0),3,"fire",false,"off",38.)
	_shot("10_empty",meal+Vector3(.284,.704,2.18),meal+Vector3(0,.125,0),3,"fresh")
	_shot("11_served",meal+Vector3(.284,.704,2.18),meal+Vector3(0,.125,0),3,"served")
	_shot("12_table_close",meal+Vector3(.349,.379,.629),meal+Vector3(0,.073,0),4,"served",false,"off",39.)
	_shot("13_return",base+Vector3(.75,1.50,.19),base+Vector3(0,2.17,10.82),4,"served")
	var hall:Dictionary=palace.halls[0]
	_shot("14_outside",hall.door+Vector3(1.08,1.50,5.23),hall.door+Vector3(-.61,1.61,0),2)
	_shot("15_inside",hall.door+Vector3(1.39,1.50,-2.15),hall.door+Vector3(.78,1.36,3.97),1)
	_shot("16_lintel",hall.door+Vector3(1.732,1.50,-.427),hall.door+Vector3(2.52,.49,1.21),3)
	_shot("17_bath",hall.door+Vector3(-.371,1.50,-.738),hall.bath+Vector3(0,.639,0),4)
	_shot("18_under",base+Vector3(-21,-6.25,-130),base+Vector3(.0,3.,-130.),3)
	_shot("19_bridge",base+Vector3(0,9.61,-130.),base+Vector3(0,5.78,-22.56),0,"served",false,"off",43.)
	for gate in T.GATES:
		var item:Array=T.GATES[gate]
		_shot("20_"+gate,item[0]-item[1]*15.4+Vector3.UP*1.5,item[0]-item[1]*10.+Vector3.UP*1.64,4)

func _stage(phase:String) -> void:
	var part=app.part
	var k=part.kitchen
	visitor.expect(part.restore(K.fresh()),"机位的起始档")
	if phase=="fresh":return
	for action in ["mix","mix","flow"]:
		visitor.expect(k.use(action),action)
	if phase=="valve":return
	for i in 3:visitor.expect(k.use("shelf",-1),"选用琥珀回口钵")
	visitor.expect(k.use("shelf"),"借器")
	visitor.expect(k.use("pour"),"接泉")
	for j in (76 if phase=="pour" else 158):k.advance(1./60.,true)
	if phase=="pour":return
	for i in 9:
		visitor.expect(k.use("cook%d"%i),"第 %d 灶"%i)
		for j in (24 if phase=="fire" else 96):k.advance(1./60.,true)
		if phase=="fire":return
	visitor.expect(k.use("seat"),"现场摆席")

func _prepare(s:Dictionary) -> void:
	app.hud.menu("walk")
	app.hud.visible=s.ui!="off"
	app.hud.feedback_hold=0.
	var floor_pos:Vector3=s.eye-Vector3.UP*1.5
	var floor_height:float=app.part.floor_height(floor_pos)
	visitor.expect(is_finite(floor_height),"机位下方有对应层 "+s.id)
	if is_finite(floor_height):floor_pos.y=floor_height
	if s.phase=="pour":floor_pos=app.part.palace.options.pour.position
	if s.phase=="fire":floor_pos=app.guide._stance("cook0")
	if s.id=="39_12_table_close":floor_pos=app.guide._stance("seat")
	visitor.expect(app.part.topology.can_step(floor_pos),"机位相应站位可站立 "+s.id)
	app.walk.position=floor_pos
	app.walk.yaw=atan2(s.eye.x-s.aim.x,s.eye.z-s.aim.z)
	app._sync_visitor()
	_stage(s.phase)
	app.sky.set_mode(s.light)
	app._apply_detail(s.low)
	app.part.palace.frame(0.,floor_pos,app.walk.yaw,true)
	app.guide.stop()
	app.guide.refresh(floor_pos,app.walk.yaw)
	app.hud.update_time(0.)
	if s.ui=="map":
		app.hud.menu("map")
		app.hud.atlas.zoom(1)
	camera.global_position=s.eye
	camera.look_at(s.aim,Vector3.UP)
	camera.fov=s.fov
	app.sky._rain(floor_pos)
	var query:=PhysicsShapeQueryParameters3D.new()
	var sphere:=SphereShape3D.new()
	sphere.radius=.076
	query.shape=sphere
	query.transform=Transform3D(Basis.IDENTITY,s.eye)
	query.collision_mask=3
	var space:PhysicsDirectSpaceState3D=app.part.get_world_3d().direct_space_state
	var overlaps:=space.intersect_shape(query,1)
	visitor.expect(overlaps.is_empty(),"镜头近裁面净空 "+s.id)
	var d:Vector3=s.aim-s.eye
	var trace:=PhysicsRayQueryParameters3D.create(s.eye,s.eye+d.normalized()*minf(.22,d.length()*.4),3)
	visitor.expect(space.intersect_ray(trace).is_empty(),"镜头中心贴近处无遮挡 "+s.id)
	visitor.expect(app.sky.world.environment.tonemap_exposure==1.,"曝光固定 "+s.id)
	if s.phase=="pour":visitor.expect(app.part.palace.short_jet.visible,"机位有短泉流")
	if s.phase=="served":visitor.expect(app.part.palace.dining.visible,"机位有席灯")
	if s.phase=="fire":visitor.expect(app.part.kitchen.hot_index==0,"机位有在煨的首灶")

func _init_output() -> bool:
	if plan:return true
	path="res://.guest39/39_captures/"+Time.get_datetime_string_from_system().replace(":","-")+"_"+str(Time.get_ticks_usec())
	if DirAccess.make_dir_recursive_absolute(path)!=OK:return false
	clockfile=FileAccess.open(path.path_join("39_frames.csv"),FileAccess.WRITE)
	if clockfile==null:return false
	clockfile.store_csv_line(["机位","序号","绘制间隔毫秒","视口CPU毫秒","视口GPU毫秒","Godot静态分配字节","绘制调用","图元数"])
	metric_ok=RenderingServer.has_method("viewport_set_measure_render_time") and RenderingServer.has_method("viewport_get_measured_render_time_cpu") and RenderingServer.has_method("viewport_get_measured_render_time_gpu")
	if metric_ok:RenderingServer.call("viewport_set_measure_render_time",root.get_viewport_rid(),true)
	return true

func _take(s:Dictionary) -> void:
	if plan:return
	var span:Array[float]=[]
	var start:=Time.get_ticks_usec()
	var gpu_present:=0
	for i in 65:
		app.sky._phase+=1./60.
		app.sky._rain(app.walk.position)
		await RenderingServer.frame_post_draw
		var now:=Time.get_ticks_usec()
		var ms:float=(now-start)*.001
		start=now
		if i<17:continue
		span.append(ms)
		var cpu:float=0.
		var gpu:float=0.
		if metric_ok:
			cpu=RenderingServer.call("viewport_get_measured_render_time_cpu",root.get_viewport_rid())
			gpu=RenderingServer.call("viewport_get_measured_render_time_gpu",root.get_viewport_rid())
		if gpu>0.:gpu_present+=1
		clockfile.store_csv_line([s.id,str(i-16),"%.5f"%ms,"%.5f"%cpu if cpu>0. else "","%.5f"%gpu if gpu>0. else "",str(OS.get_static_memory_usage()),str(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))),str(int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))])
		frames+=1
	clockfile.flush()
	span.sort()
	var image:=root.get_texture().get_image()
	if not visitor.expect(image!=null and not image.is_empty() and image.get_width()>=640,"有实绘缓冲 "+s.id):return
	var file:=path.path_join(s.id+".png")
	if not visitor.expect(image.save_png(file)==OK,"写入真绘文件 "+s.id):return
	var record:=s.duplicate()
	record["eye"]=[s.eye.x,s.eye.y,s.eye.z]
	record["aim"]=[s.aim.x,s.aim.y,s.aim.z]
	record["呈现间隔中位毫秒"]=span[23]
	record["呈现间隔P95毫秒"]=span[45]
	record["视口GPU有效帧"]=gpu_present
	record["sha256"]=FileAccess.get_sha256(file)
	record["尺寸"]=[image.get_width(),image.get_height()]
	report.append(record)
	print("定机位输出 ",s.id," · 48 帧，视口 GPU 有效读数 ",gpu_present)

func check() -> void:
	var args:=OS.get_cmdline_user_args()
	plan="--plan39" in args
	if not plan and ("--slot39" not in args or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="gl_compatibility"):
		print("未生成图像。需总控排期、图形显示和 Compatibility 后端。")
		quit(2)
		return
	visitor=Play.new(self)
	await visitor.start()
	app=visitor.app
	app.sky.cinema=true
	camera=app.sky.camera
	_list()
	if not _init_output():
		await visitor.close()
		quit(2)
		return
	for s in shots:
		_prepare(s)
		if plan:print("机位结构 ",s.id," · ",app.sky.SKY[s.light]," · ",s.eye," → ",s.aim)
		else:await _take(s)
	if not plan:
		clockfile.close()
		var file:=FileAccess.open(path.path_join("39_views.json"),FileAccess.WRITE)
		if visitor.expect(file!=null,"取样清单可写"):
			file.store_string(JSON.stringify({"设备":RenderingServer.get_video_adapter_name(),"显示":DisplayServer.get_name(),"引擎":Engine.get_version_info().string,"渲染器":RenderingServer.get_current_rendering_method(),"说明":"定机位取样，不代替走路证据。呈现间隔含等待，GPU 列空白表示无有效读数。人物和手掌仍需授权原件。","机位":report},"\t"))
			file.close()
		visitor.expect(report.size()==shots.size(),"实绘样本齐全")
		print("图像与逐帧样本 ",path)
	await visitor.close()
	var ok:=visitor.errors.is_empty()
	print("机位 %d，检查 %d，失败 %d，实绘采样 %d 帧"%[shots.size(),visitor.checks,visitor.errors.size(),frames])
	if ok:print("39_PLAN_ONLY_PASS" if plan else "39_CAPTURE_DONE")
	quit(0 if ok else 1)
