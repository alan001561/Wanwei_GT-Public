extends SceneTree
## 唯一验收入口。步行和做菜只经输入系统；物理查询、断面和坏档另作独立反例。
const Survey = preload("45_seam_check.gd")
const Traverse = preload("45_traverse.gd")
const Guest = preload("res://demo/45_guest.tscn")
const Slots = preload("res://demo/45_slots.gd")
const Service = preload("res://districts/glass_deep/45_banquetware/45_service.gd")
const HOME := Vector3(8192,-228,-8192)
const AT := "res://districts/glass_deep/45_banquetware/module.tscn"
var demo
var m
var s
var checks := 0
var errors: Array[String] = []
var event_count := 0
var frames := 0
var started := 0
var stop := false
var gate_ticks := 0
var trace := []
var local_path := 0.
var mem := 0
var used := {}

func _initialize():
	Engine.max_fps = 120
	started = Time.get_ticks_msec()
	call_deferred("_run")

func _process(_delta: float) -> bool:
	frames += 1
	if not stop and (Time.get_ticks_msec()-started>320000 or frames>360000):
		print("45_VERIFY_FAIL | 超时，中止未完成的无窗口核验")
		quit(3)
	return false

func check(value: bool, reason: String):
	checks += 1
	if not value:
		errors.append(reason)
		print("45_FAIL | ",reason)

func _post(ev: InputEvent):
	event_count += 1
	Input.parse_input_event(ev)
	Input.flush_buffered_events()

func _button(key: int,down: bool,echo := false):
	var e := InputEventKey.new()
	e.keycode = key as Key
	e.physical_keycode = key as Key
	e.pressed = down
	e.echo = echo
	_post(e)

func tap(key: int):
	_button(key,true)
	_button(key,false)

func joy(key: int):
	for val in [true,false]:
		var e := InputEventJoypadButton.new()
		e.button_index = key as JoyButton
		e.pressed = val
		_post(e)

func touch(i: int,pos: Vector2,pressed: bool):
	var ev := InputEventScreenTouch.new()
	ev.index = i
	# 虚拟触屏也必须发窗口像素。Godot 在传给 _input 前会逆变换到画布坐标。
	ev.position = root.get_final_transform() * pos
	ev.pressed = pressed
	_post(ev)

func ticks(n: int):
	for j in n:
		await physics_frame
	mem = maxi(mem,OS.get_static_memory_usage())

func here() -> Vector3:
	return demo.walker.position - HOME

func walk(axis: int,goal: float,reason: String):
	var old := here()
	var distance := absf(goal - old[axis])
	if distance < .054:
		return
	var sign0 := signf(goal - old[axis])
	var k := KEY_D if sign0>0 else KEY_A
	if axis == 2:
		k = KEY_S if sign0>0 else KEY_W
	var counter := 0
	var prev := old
	var stalls := 0
	_button(k,true)
	while (goal-here()[axis])*sign0 > .158 and counter<ceil(36*distance)+40:
		await physics_frame
		counter += 1
		var p := here()
		stalls = stalls+1 if absf(p[axis]-prev[axis]) < .001 else 0
		if counter % 7 == 0:
			trace.append([snappedf(p.x,.001),snappedf(p.z,.001)])
		prev = p
		if stalls>18:
			break
	_button(k,false)
	await ticks(11)
	var current := here()
	check(absf(current[axis]-goal)<.147, "%s 未到 %s，实到 %s" % [reason,goal,current])
	check(absf(current.y)<.029 and demo.walker.is_on_floor(),reason+" 偏离真实地坪")
	var d := Vector2(current.x-old.x,current.z-old.z).length()
	local_path += d
	print("45_WALK | ",reason," | ",current.snapped(Vector3.ONE*.001)," | 物理帧 ",counter)

func follow_lamp(reason: String):
	# 使用玩家访问的循灯键决定方向，随后只按前行。照明提示和行走采用同一路标。
	var dest: Vector3 = demo.waypoint()-HOME
	var begin := here()
	tap(KEY_H)
	_button(KEY_W,true)
	var remaining := begin.distance_to(dest)
	var limit := ceili(remaining*27.)+31
	var i := 0
	while remaining>.205 and i<limit:
		await physics_frame
		remaining = here().distance_to(dest)
		i+=1
	_button(KEY_W,false)
	await ticks(10)
	var p := here()
	check(p.distance_to(dest)<.171,reason+" 循灯偏离 "+str(dest)+"，实际 "+str(p))
	check(demo.walker.is_on_floor() and not m.blocked(demo.walker.position),"循灯碰进廊柱")
	local_path += p.distance_to(begin)
	print("45_WALK | H+W ",reason," | ",p.snapped(Vector3.ONE*.001)," | 物理帧 ",i)

func ray(a: Vector3,b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a,b,1)
	q.hit_back_faces = true
	return m.get_world_3d().direct_space_state.intersect_ray(q)

func boot(keep=null):
	demo = Guest.instantiate()
	demo.isolate = true
	if keep != null:
		demo.slots = keep
	root.add_child(demo)
	m = demo.yard
	s = demo.service
	await ticks(8)
	check(m.meshes_built and m.art.failures.is_empty(),"独立入口资源")
	check(demo.eye.is_current(),"主视点")
	check(demo.slots.folder.begins_with("res://.45_local/test_"),"测试目录隔离")

func retire():
	for k in m.art.opened:
		used[k] = true
	demo.queue_free()
	await process_frame
	await process_frame
	demo = null
	s = null
	m = null

func contracts():
	check(ProjectSettings.get_setting("application/run/main_scene")=="res://demo/45_guest.tscn","默认场景路径")
	check(ProjectSettings.get_setting("rendering/renderer/rendering_method")=="gl_compatibility","兼容渲染")
	check(m.scene_file_path==AT and m.transform==Transform3D.IDENTITY,"模块原点和入口")
	check(m.find_children("*","Camera3D",true,false).is_empty(),"模块不应拥有相机")
	check(m.find_children("*","WorldEnvironment",true,false).is_empty(),"模块不应拥有环境")
	for id in ["set_focus","set_night","set_low_detail","floor_height","blocked","anchors","set_gate_open","snapshot","restore"]:
		check(m.has_method(id),"缺接口 "+id)
	check(m.get_node("Spawn").position==HOME and m.get_node("Return").position==HOME+Vector3.BACK*8,"标记位置")
	var ids := {}
	for rec in m.anchors():
		check(rec.has("id") and rec.has("kind") and rec.position is Vector3,"锚点字段")
		check(not ids.has(rec.id),"锚点重复")
		ids[rec.id] = rec.position
	check(ids.size()==69 and ids.has("D44_45") and ids.has("D40_45"),"锚点数量 "+str(ids.size()))
	for j in 48:
		var point := HOME + Vector3(cos(TAU*j/48),0,sin(TAU*j/48))*4.
		check(not m.blocked(point) and m.floor_height(point)==-228,"安全圈第 "+str(j)+" 点")
	for x in [-1.49,0.,1.49]:
		for z in [0.,2.,4.,6.,8.]:
			check(not m.blocked(HOME+Vector3(x,0,z)),"归处净宽")
	check(m.floor_height(Vector3(10240,-228,-8192))==-INF and m.floor_height(Vector3(8192,-96,-8192))==-INF,"半开边界")
	check(m.floor_height(HOME+Vector3(-62.,0.,0.))==-INF,"无地面不得返回虚假高度")
	check(m.blocked(Vector3(NAN,0,0)) and m.floor_height(Vector3.INF)==-INF,"非法向量")
	check(m.blocked(HOME+s.base.board) and m.blocked(HOME+s.base.hearth),"灶具实体")
	for loc in s.stands:
		var p: Vector3 = HOME+s.stands[loc]
		check(not m.blocked(p),loc+" 操作线不通")
		var floor_hit := ray(p+Vector3.UP*1.63,p-Vector3.UP*.14)
		check(not floor_hit.is_empty() and floor_hit.normal.y>.999 and absf(floor_hit.position.y-p.y)<.002,"地面碰撞 "+loc+" 预期 "+str(p)+" 实测 "+str(floor_hit))
	var board_hit := ray(HOME+s.base.board+Vector3.UP*1.81,HOME+s.base.board)
	check(not board_hit.is_empty() and absf(board_hit.position.y-HOME.y-.904)<.003,"案板碰撞高度")
	print("45_SITE | 入口、九接口、",ids.size()," 锚点、4 米安全圈、3 米通路和地面碰撞已核")
	var reason := Survey.survey(m)
	check(reason=="","接缝 "+reason)
	for id in Survey.PORTS:
		var center: Vector3 = Survey.PORTS[id][0]
		var inward: Vector3 = Survey.PORTS[id][1]
		var along: Vector3 = Survey.PORTS[id][2]
		check(m.blocked(center+inward*10.) and not m.blocked(center+inward*13.),"默认屏障 "+id)
		var from := center+14.*inward+Vector3.UP*1.36
		var to := center+inward+Vector3.UP*1.36
		check(not ray(from,to).is_empty(),"实物终点关闭 "+id)
		m.set_gate_open(id,true)
		await ticks(3)
		check(not m.blocked(center+inward*10.) and ray(from,to).is_empty(),"宿主开口 "+id)
		for offset in [-5.98,-3.,0.,3.,5.98]:
			for run in [.03,1.,8.,15.99]:
				var p: Vector3 = center+inward*run+along*offset
				var h := ray(p+Vector3.UP*6.99,p-Vector3.UP*.11)
				check(not h.is_empty() and absf(h.position.y-p.y)<.001 and h.normal.y>.999,id+" 物理剖面")
				gate_ticks += 1
		m.set_gate_open(id,false)
		await ticks(3)
		check(m.blocked(center+inward*10.) and not ray(from,to).is_empty(),"再次封口 "+id)
	var seam: Array = m.yard.gates[0].samples[2]
	var y: float = seam[1]
	seam[1] = y+.001
	var fault := Survey.survey(m)
	check("D44_45" in fault and "地坪[2].Y" in fault,"一毫米错误未定位")
	seam[1] = y
	check(Survey.survey(m)=="","一毫米反例回退")
	print("45_NEGATIVE | ",fault," | 还原后剖面通过；物理采样 ",gate_ticks,"。通行另计。")

func inputs():
	check(demo.slots.read(m).is_empty() and demo.slots.report.is_empty(),"无档开场")
	check(here().length()<.03 and s.stage==0,"从 Spawn 起步")
	tap(KEY_E)
	check(s.stage==0 and s.action=="","远距离隔空触发")
	_button(KEY_W,true)
	touch(6,demo.hud.control_center("move")+Vector2(41,0),true)
	touch(7,Vector2(861,311),true)
	var joy_axis := InputEventJoypadMotion.new()
	joy_axis.axis = JOY_AXIS_LEFT_X
	joy_axis.axis_value = .6
	_post(joy_axis)
	check(demo.finger_look==7 and demo.finger_move==6 and not demo.axes.is_empty(),"多指与摇杆输入 %s %s %s，界面 %s" % [demo.finger_look,demo.finger_move,demo.axes,demo.hud.size])
	demo.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	check(demo.controls.is_empty() and demo.axes.is_empty() and demo.touch_walk.is_zero_approx() and demo.finger_look==-1,"失焦未释放")
	touch(6,Vector2.ZERO,false)
	touch(7,Vector2.ZERO,false)
	_button(KEY_W,false)
	tap(KEY_L)
	check(m.low and s.pieces.heart.mesh.resource_name=="45_d00_heart_1" and s.pieces.crown.mesh!=null,"低档主材分层")
	tap(KEY_L)
	check(not m.low and s.pieces.heart.mesh.resource_name=="45_d00_heart_0","高档回切")
	tap(KEY_N)
	tap(KEY_G)
	tap(KEY_V)
	check(m.night==1 and m.rain==1 and m.rainline.visible and demo.reverse_light,"光照与湿痕")
	tap(KEY_N)
	tap(KEY_G)
	tap(KEY_V)
	check(m.night==0 and not m.rainline.visible and not demo.reverse_light,"晴回切")
	tap(KEY_M)
	check(demo.sound.muted,"静音")
	tap(KEY_M)
	check(not demo.sound.muted and demo.sound.clips.size()>=6,"分路恢复")
	for audio in demo.sound.clips.values():
		check(not audio.stereo and audio.get_length()>.31 and audio.data.size()>13000,"动作音频有效")
	print("45_INPUT | 多指、摇杆、失焦、缺档、高低档、环境切换和音频样本已核；未实录外放")

func close_check():
	var threads: MeshInstance3D = s.pieces.bite
	var vertices: PackedVector3Array = threads.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var d := INF
	for p in vertices:
		d = minf(d,p.distance_to(s.tip))
	check(d < .00219,"夹取挂点与面股距离过大")
	var vertices2: PackedVector3Array = s.grip.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for sign0 in [-1,1]:
		var smallest := INF
		for p in vertices2:
			if p.y<.001 and p.x*sign0>.001:
				var tip: Vector3 = s.grip.transform*p
				for v in vertices:
					smallest = minf(smallest,tip.distance_to(v))
		check(smallest<.0036,"真实筷尖未触到面束")
		print("45_CONTACT | 档 ",int(m.low)," 侧 ",sign0," | 筷尖到面股最近顶点 ",snappedf(smallest*1000,.001)," 毫米")

func story_walk():
	await walk(2,-3.4,"走入院内")
	await walk(2,-5.88,"量斗前")
	check(demo.current_point=="story_1","器物阅读位置")
	tap(KEY_E)
	tap(KEY_E)
	check(s.read_bits==2 and s.stage==0,"读物重复操作")
	await walk(2,-3.32,"退回双行道")
	await walk(0,-3.36,"对准案板")
	await walk(2,-6.384,"抵达案板")
	check(demo.current_point=="board","案板近距")
	_button(KEY_W,true)
	await ticks(27)
	_button(KEY_W,false)
	await ticks(8)
	check(here().z>=-6.699 and here().z< -6.575,"案板正碰被穿越或太早停住 "+str(here()))
	await walk(2,-6.18,"临界掉头")
	if not errors.is_empty():
		return
	tap(KEY_E)
	_button(KEY_E,true,true)
	_button(KEY_E,false)
	tap(KEY_E)
	await ticks(17)
	check(s.action=="chop" and s.stage==0 and s.knife.position!=s.blade,"备料未动刀")
	await ticks(38)
	check(s.stage==1 and s.slices.visible and not s.greens.visible,"葱花没有替换")
	tap(KEY_E)
	check(s.stage==1 and s.action=="","重复切葱不能越级")
	check(demo.sound.played.get("board",0)==1,"重复请求不能重播刀声")
	await walk(0,-5.7,"移至灶口")
	joy(JOY_BUTTON_A)
	await ticks(43)
	var blend: float = s.dough.get_blend_shape_value(0)
	check(s.action=="boil" and blend>0. and blend<1.,"抻面无连续形变 "+str(blend))
	check(s.fireflies[0].visible and s.pan.visible,"起锅反馈")
	await ticks(77)
	check(s.stage==2 and s.hot() and s.dough.get_blend_shape_value(0)>.999,"起锅结果")
	await walk(0,-8.08,"到西侧瓷台")
	touch(2,demo.hud.control_center("act"),true)
	touch(2,demo.hud.control_center("act"),false)
	await ticks(76)
	check(s.stage==3 and s.pieces.heart.visible and s.pieces.liquid.visible and not s.dough.visible,"摆盘分层")
	check(s.bowl.position.distance_to(s.placement)<.0001,"碗底未落装盘位")
	if not errors.is_empty():
		return
	# 装盘跟拍的缓出结束后，才取稳定的行走机位作对照。
	await ticks(22)
	var before: Transform3D = demo.eye.global_transform
	tap(KEY_F)
	await ticks(23)
	check(demo.inspect and s.tendrils[0].visible,"新出锅近看")
	var shot: Transform3D = demo.eye.global_transform
	var frame0: Dictionary = demo.sampler.metadata(demo)
	check(frame0.kind=="出锅" and demo.sampler.count==0,"出锅机位元数据")
	check(shot.origin.distance_to(s.bowl.global_position)<.49,"近景机位太远")
	var liquid0: float = s.pieces.liquid.position.y
	tap(KEY_E)
	await ticks(31)
	check(s.grip.visible and s.action=="taste" and not s.eaten,"夹面时机")
	close_check()
	tap(KEY_L)
	close_check()
	tap(KEY_L)
	await ticks(52)
	check(s.eaten and not s.pieces.bite.visible and s.pieces.heart.visible,"入口后缺少的面股")
	var frame1: Dictionary = demo.sampler.metadata(demo)
	check(frame1.kind=="入口后" and frame1.position==frame0.position and frame1.fov==frame0.fov,"入口后对照")
	check(shot.is_equal_approx(demo.eye.global_transform) and s.pieces.liquid.position.y < liquid0-.0012,"入口后机位或液面")
	tap(KEY_E)
	check(s.action=="" and s.eaten,"一口重复扣除")
	tap(KEY_F5)
	check(demo.slots.revision==1,"出锅存档")
	# 使用独立场景内的正常时间推进。只加快时钟，不替换餐品阶段与年龄。
	var scale_before := Engine.time_scale
	Engine.time_scale = 8.
	var waited := 0
	while s.hot() and waited<950:
		await physics_frame
		waited += 1
	Engine.time_scale = scale_before
	await ticks(3)
	check(not s.hot() and is_equal_approx(s.age,Service.COLD_AFTER),"自然凉透")
	check(not s.tendrils[0].visible and shot.is_equal_approx(demo.eye.global_transform),"凉透蒸气或机位异常")
	var frame2: Dictionary = demo.sampler.metadata(demo)
	check(frame2.kind=="凉透" and frame2.position==frame0.position and frame2.z==frame0.z and demo.sampler.count==0,"凉透对照和无窗口禁截图")
	print("45_POSE | 无图机位核验 ",frame0.position," 朝向轴 ",frame0.z," 视场 ",frame0.fov," | 三态一致")
	print("45_DISH | 抻面中间值 ",snappedf(blend,.001)," | 热汤液面差 ",snappedf(liquid0*1000,.001),
		  " 毫米 | 入口后面股消失 | 同角度凉透 ",s.age," 秒，热气停止")
	joy(JOY_BUTTON_B)
	await ticks(25)
	var after: Transform3D = demo.eye.global_transform
	check(not demo.inspect and before.origin.distance_to(after.origin) < .005 and before.basis.is_equal_approx(after.basis),"退出特写未还原姿态 "+str(before)+" -> "+str(after))
	tap(KEY_E)
	check(s.stage==4 and s.tray.visible,"端菜未显示托盘")
	tap(KEY_E)
	check(s.stage==4,"装盘位重复交互")
	await follow_lamp("端碗出檐廊")
	await follow_lamp("循灯至第一席")
	# 在桌边按回望，朝向长桌，再从同一边退出。
	tap(KEY_H)
	await ticks(22)
	check(absf(demo.yaw)<.001,"席边回望没有对准瓷碗")
	check(demo.current_point=="table","宴席近距")
	check(s.bowl.position.distance_to(here())<1.55,"托盘未随行")
	tap(KEY_E)
	tap(KEY_E)
	check(s.stage==5 and s.wick.visible and m.bell.visible and not s.tray.visible,"合席需持久点亮且只结算一次")
	check(demo.sound.played.get("table",0)==1,"重复请求不能重复响席铃")
	check(s.bowl.position.distance_to(s.seat)<.0001,"上菜插槽")
	check(not s.pieces.bite.visible and not s.tendrils[0].visible,"合席重置了入口或温度")
	tap(KEY_F)
	await ticks(20)
	check(demo.inspect and not s.hot(),"桌上近看")
	tap(KEY_ESCAPE)
	await ticks(22)
	check(not demo.inspect,"合席后退出近看")
	# 直接返回的客人可从席边折到院心。自测额外逆序走完刚才的备餐线路。
	await walk(0,-8.08,"倒走 · 长桌退回西廊")
	await walk(2,-6.18,"倒走 · 瓷台")
	check(demo.current_point=="plate","倒走瓷台近距")
	await walk(0,-5.7,"倒走 · 炉前")
	check(demo.current_point=="hearth","倒走灶口近距")
	await walk(0,-3.36,"倒走 · 案板")
	check(demo.current_point=="board","倒走案板近距")
	tap(KEY_E)
	check(s.served() and s.eaten and s.wick.visible,"回到案板重复操作不能重置结算")
	await walk(2,-3.4,"倒走 · 回主通道")
	await walk(0,0.,"逆向回到院心线")
	await walk(2,0.,"回到出生点")
	await walk(2,8.,"回程至双灯")
	check(demo.current_point=="return","归处入口")
	tap(KEY_E)
	check(demo.finished and demo.slots.revision==2 and not m.is_processing(),"存退没有第二槽或结算后仍在计时")
	check(demo.sound.played.has("board") and demo.sound.played.has("hearth") and demo.sound.played.has("taste"),"声音事件缺项")
	print("45_ROUTE | 无改坐标，模拟输入行进分段净位移之和 ",snappedf(local_path,.01),
		" 米，含折返。累计物理移动 ",snappedf(demo.travel,.01)," 米，独立于多公里路线验收。")

func save_cases():
	var slots = demo.slots
	var backup: Dictionary = m.snapshot()
	var valid: Dictionary = slots.read(m)
	check(not valid.is_empty(),"存档未落盘")
	await retire()
	await boot(slots)
	check(s.stage==5 and s.served() and s.eaten and not s.hot(),"重进未还原成品")
	check(s.wick.visible and m.bell.visible and not s.pieces.bite.visible,"重进未还原环境")
	check(s.read_bits==2 and here().distance_to(Vector3(0,0,8))<.146,"回程落点或故事进度不符")
	check(m.snapshot()==backup,"独立读档与原快照不等")
	var broken := backup.duplicate(true)
	broken.erase("eaten")
	m.restore(broken)
	check("eaten" in m.last_issue and m.snapshot()==backup,"模块缺字段应无损拒绝")
	broken = backup.duplicate(true)
	broken.seconds = NAN
	m.restore(broken)
	check("seconds" in m.last_issue and m.snapshot()==backup,"无效时间")
	broken = backup.duplicate(true)
	broken.stage = 2.5
	m.restore(broken)
	check("stage" in m.last_issue and m.snapshot()==backup,"非整数阶段")
	var draft := valid.duplicate(true)
	draft.foot = [6144,-312,-7712]
	check("foot" in slots.validate(draft,m),"不得读取端屏外侧为开场")
	# 对本进程新建的备用测试档做可恢复的缺字段注入。哈希仍然正确。
	var idx: int = slots.slot
	var bad := valid.duplicate(true)
	bad.trip.erase("eaten")
	var path: String = slots.filename(idx)
	var f := FileAccess.open(path,FileAccess.WRITE)
	f.store_string(slots.envelope(bad))
	f.close()
	tap(KEY_F9)
	check(slots.recovered and "eaten" in " ".join(slots.report),"缺字段诊断和回退")
	check(s.stage==3 and s.eaten and s.hot() and not s.pieces.bite.visible,"回退槽内容失真")
	print("45_NEGATIVE | ",slots.report," | 回退序号 ",slots.revision,"，已入口的面股仍缺，热汤恢复")
	f = FileAccess.open(path,FileAccess.WRITE)
	f.store_string(slots.envelope(valid))
	f.close()
	tap(KEY_F9)
	check(m.snapshot()==backup and not slots.recovered and slots.revision==2,"坏档还原未复原进度")
	check(s.served() and s.wick.visible,"恢复应亮灯")
	var legacy:Dictionary=backup.duplicate(true)
	legacy.schema=1
	legacy.erase("banquet")
	m.restore(legacy)
	check(m.last_issue=="" and m.snapshot()==backup and s.banquet.size()==1,"旧小院存档迁移缺失")
	m.restore(backup)
	check(m.last_issue=="" and m.snapshot()==backup,"重复恢复改变已上桌的菜")
	print("45_SAVE | 缺档开局、两槽回读、新实例重进、缺字段反例、坏槽还原、首席旧档迁移完成")

func _run():
	if DisplayServer.get_name() != "headless":
		print("请使用 --headless 执行隔离验证。")
		quit(2)
		return
	print("45_VERIFY | ",Engine.get_version_info().string," | ",DisplayServer.get_name()," / ",AudioServer.get_driver_name()," | 无画面验收")
	root.size = Vector2i(1280,720)
	await boot()
	await contracts()
	inputs()
	if errors.is_empty():
		await story_walk()
	if errors.is_empty():
		await save_cases()
	var material_count: int = m.art.library.size()
	await retire()
	if errors.is_empty():
		# 基本验收入口亲自跑两口，完整全边正逆与轨迹归档另用 walk.gd。
		var survey=Traverse.new(self)
		var passed: bool=await survey.prove(false,true)
		check(passed,"入口至西、北两口往返 "+str(survey.errors))
		checks+=survey.checks
		event_count+=survey.event_count
		mem=maxi(mem,survey.peak)
		for k in survey.actual:
			used[k]=true
	print("45_ASSETS | 本轮独立场景实例键去重 ",used.size(),"；单实例已装材质 ",material_count,
		"。含高低档和分层，不计作独立美术原件。")
	var keys := used.keys()
	keys.sort()
	print("45_LOADED | ", " ".join(keys))
	print("45_COST | 无窗口抽样引擎静态内存最大值 ",snappedf(mem/1048576.,.01)," MiB，事件 ",event_count,"，引擎帧 ",frames)
	if errors.is_empty():
		print("45_VERIFY_OK | ",checks," 项断言 | 无 GPU、无实体手柄及真机结论")
	else:
		print("45_VERIFY_FAIL | ",errors.size()," / ",checks," | ",errors)
	stop = true
	quit(0 if errors.is_empty() else 1)
