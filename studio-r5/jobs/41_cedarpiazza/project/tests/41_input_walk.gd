extends RefCounted
const R = preload("41_routes.gd")
const Views=preload("41_views.gd")
const DELTA := 1.0/60.0
var entry
var avatar
var district
var events:=0
var frames:=0
var checks:=0
var failure: Array[String]=[]
var run_meters:=0.0
var stage_stops: Array=[]
var engaged:=false
var main_events:=0
var main_ticks:=0
var work_views:=[]
var caster:=Views.new()

func attach(scene) -> void:
	entry=scene
	avatar=scene.pawn
	district=scene.city

func check(value: bool, message: String) -> bool:
	checks+=1
	if not value:
		failure.append(message)
		print("【输入失败】",message)
	return value

func event(e: InputEvent) -> void:
	events+=1
	# Input 接收窗口像素。无窗口驱动常用 64×64，需要先把设计坐标映回窗口。
	var to_window: Transform2D=entry.get_viewport().get_screen_transform()
	if e is InputEventScreenTouch or e is InputEventScreenDrag:
		e.position=to_window*e.position
	if e is InputEventMouseMotion or e is InputEventScreenDrag:
		e.relative=to_window.basis_xform(e.relative)
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func key(code: int, pressed: bool) -> void:
	var e:=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=pressed
	event(e)

func press(code: int) -> void:
	key(code,true)
	key(code,false)

func button(code: int) -> void:
	for down in [true,false]:
		var e:=InputEventJoypadButton.new()
		e.button_index=code
		e.pressed=down
		event(e)

func _touch(index: int, at: Vector2, pressed: bool) -> void:
	var e:=InputEventScreenTouch.new()
	e.index=index
	e.position=at
	e.pressed=pressed
	event(e)

func hold(ticks: int) -> void:
	for i in ticks:
		entry._physics_process(DELTA)
		frames+=1

func _turn(vector: Vector2) -> void:
	var angle:=atan2(-vector.x,-vector.y)
	var turn:=wrapf(avatar.yaw-angle,-PI,PI)
	if absf(turn)<.00001:return
	var motion:=InputEventMouseMotion.new()
	motion.button_mask=MOUSE_BUTTON_MASK_LEFT
	motion.relative=Vector2(turn/.00285,0)
	event(motion)

func _gap(point: Vector2) -> Vector2:
	var q: Vector3=avatar.position-district.ORIGIN
	return point-Vector2(q.x,q.z)

func drive(rows: Array) -> bool:
	for q in R.path(rows):
		var offset:=_gap(q)
		if offset.length()<.103:continue
		_turn(offset)
		key(KEY_W,true)
		var budget:=ceili(offset.length()/avatar.WALK/DELTA)+24
		var last: Vector3=avatar.position
		var stuck:=0
		for i in budget:
			var now:=_gap(q)
			if now.length()<.202 or now.dot(offset)<0:break
			if i%12==0:_turn(now)
			hold(1)
			if avatar.position.distance_to(last)<.0001:stuck+=1
			else:stuck=0
			if stuck>8:break
			last=avatar.position
		key(KEY_W,false)
		hold(9)
		if not check(_gap(q).length()<.13,"按键步行未到 %s，停在 %s，原因 %s"%[q,avatar.position-district.ORIGIN,avatar.stop_reason]):
			return false
	return true

func _view_work(spot:String,node:MeshInstance3D) -> void:
	var lens:Camera3D=avatar.lens
	var eye:=lens.global_position
	var faces:=node.mesh.get_faces()
	var models:=caster.sight._visible_near(district,eye,14.)
	var n:=int(faces.size()/3.)
	var total:=mini(80,n)
	var hits:={}
	var visible:=0
	var name:String=node.mesh.resource_name
	for j in total:
		var index:=int(float(j)*n/total)*3
		var v:=node.global_transform*((faces[index]+faces[index+1]+faces[index+2])/3.)
		if not lens.is_position_in_frustum(v):continue
		var route:=caster.hits_between(district,eye,v+(v-eye).normalized()*.006,models)
		if route.is_empty():continue
		var hit:String=route[0].mesh
		hits[hit]=hits.get(hit,0)+1
		if hit==name:visible+=1
	work_views.append({"site":spot,"object":name,"eye":Views.xyz(eye-district.ORIGIN),"visible":visible,"probes":total,"hits":hits})
	check(node.visible and visible>=3,"工序前向看不到 "+spot+" "+name+" "+str(hits))

func _interact(spot: String, expected: int, gamepad:=false) -> bool:
	if not check(district.nearest(avatar.position)==spot,"位置没有命中 "+spot):return false
	entry._refresh()
	press(KEY_R)
	hold(10)
	match expected:
		1:_view_work(spot,district.view.bowl)
		2:_view_work(spot,district.view.mill)
		4:_view_work(spot,district.view.food)
		5:_view_work(spot,district.view.crafts.hardware[-1])
	if gamepad:button(JOY_BUTTON_A)
	else:press(KEY_E)
	if not check(district.journey.step==expected,"工序停在 %s，预期 %s"%[district.journey.step,expected]):return false
	var voice:String=entry.music.TASK[expected]
	check(entry.music.last_action==voice and entry.music.triggers.get(voice,0)==1,"工序声音缺失或重复 "+voice)
	match expected:
		1:check(not district.view.bowl.visible,"买粉后袋子没有取走")
		2:check(district.view.turn_left>0.,"磨盘没有起转")
		3:check(district.view.food.visible and district.view.food.scale.y<.5,"生坯没有送到窑台")
		4:check(not district.view.food.visible and entry.music.triggers.get("baked",0)==1,"出炉提醒或取饼消隐异常")
		5:check(district.view.crafts.anim.has("bell"),"剧场没有摇铃")
		6:
			check(district.view.food.visible and district.view.extra_food.size()==4 and district.view.extra_food.all(func(n):return n.visible),"长台没有五枚饼")
			_view_work(spot,district.view.food)
		7:
			check(district.view.crafts.returning.visible and district.view.crafts.light.visible,"归客饼与灯未出现")
			_view_work(spot,district.view.crafts.returning)
	var q: Vector3=avatar.position-district.ORIGIN
	stage_stops.append([spot,expected,snappedf(q.x,.001),snappedf(q.z,.001),district.journey.bag()])
	return true

func controls() -> void:
	press(KEY_E)
	check(district.journey.step==0,"不能在出生点远程买粉")
	button(JOY_BUTTON_Y)
	check(entry.menu=="map","手柄打不开路线图")
	button(JOY_BUTTON_DPAD_UP)
	check(entry.guide.zoom_step==1,"手柄缩放地图失败")
	press(KEY_TAB)
	check(entry.way.cue=="return","地图不能改变路标")
	button(JOY_BUTTON_DPAD_LEFT)
	button(JOY_BUTTON_B)
	check(entry.menu=="" and entry.way.selection==0,"不能从地图恢复")
	press(KEY_ESCAPE)
	press(KEY_DOWN)
	check(entry.menu=="pause" and entry.cursor==1,"菜单焦点没有移动")
	press(KEY_ESCAPE)
	key(KEY_W,true)
	key(KEY_C,true)
	_touch(3,Vector2(103,467),true)
	_touch(6,Vector2(867,437),true)
	var move:=InputEventScreenDrag.new()
	move.index=3
	move.position=Vector2(103,375)
	move.relative=Vector2(0,-92)
	event(move)
	check(entry.finger==3 and entry.eyes==6 and entry.touch_motion.length()>.97,"两个触点未分开")
	entry.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(entry.paused_input and entry.keys.is_empty() and entry.finger==-1 and entry.eyes==-1 and entry.touch_motion.is_zero_approx() and not avatar.auto_walk,"失焦仍在行走")
	key(KEY_W,false)
	key(KEY_C,false)
	_touch(3,Vector2(103,375),false)
	_touch(6,Vector2(867,437),false)
	entry.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	hold(5)
	check(avatar.position.distance_to(district.ORIGIN)<.01,"恢复焦点后有残留移动")
	check(entry.SUN.size()==6,"天色档数应为六")
	for i in entry.SUN.size():
		press(KEY_T)
		check(entry.weather==(i+1)%6 and absf(district.dusk-entry.SUN[entry.weather][10])<.0001,"天色输入和模块不一致")
	press(KEY_L)
	check(district.low_detail and district.view.economical and not entry.get_node("Sun").shadow_enabled,"未进入低档")
	press(KEY_L)
	check(not district.low_detail and not district.view.economical,"未恢复近景档")
	print("输入预检  键盘、手柄事件、双指、失焦、六种照明参数、细节切换  异常 ",failure.size())

func pilgrimage() -> bool:
	var odometer: float=avatar.step_total
	var initial_events:=events
	var initial_ticks:=frames
	var wallet: int=district.snapshot().coins
	if not drive(R.START) or not _interact("buy",1):return false
	press(KEY_E)
	check(district.snapshot().coins==wallet-1 and district.journey.step==1,"重复扣麦钱")
	if not drive(R.TO_MILL) or not _interact("mill",2,true):return false
	if not drive(R.TO_OVEN) or not _interact("oven",3):return false
	press(KEY_E)
	check(district.journey.step==3 and district.journey.remaining>0.0,"窑炉允许立即取饼")
	# 只加速推进原区块的时间回调，工序状态不在测试侧赋值。
	for j in 241:district._process(DELTA)
	check(district.journey.remaining==0.0,"烘烤倒计时没有结束")
	district.view._process(DELTA)
	check(district.view.food.scale.y>1. and district.view.baking>.99,"炉时到，面坯没有鼓起")
	if not _interact("oven",4):return false
	if not drive(R.TO_SIDE) or not _interact("side",5):return false
	if not drive(R.TO_TABLE) or not _interact("table",6):return false
	press(KEY_E)
	check(district.snapshot().set_table and district.journey.step==6 and district.view.extra_food.all(func(n):return n.visible),"摆席未留痕，或二次取用改变了进度")
	if not drive(R.HOME) or not _interact("return",7):return false
	run_meters=avatar.step_total-odometer
	main_events=events-initial_events
	main_ticks=frames-initial_ticks
	engaged=true
	print("工序实走  ",snappedf(run_meters,.01)," 米  输入事件 ",main_events,"  运动回调 ",main_ticks)
	print("到站记录  ",stage_stops)
	print("工序与脚步声音请求  ",entry.music.triggers)
	print("工序按 R 看向器物  ",work_views.size(),"  各 80 条网格射线")
	return true

func save_checks() -> void:
	var stay=entry.stay
	var state: Dictionary=district.snapshot()
	check(stay.latest(district.journey).is_empty() and stay.report=="尚无归程记录","新测试目录应为缺档")
	press(KEY_E)
	check(entry.menu=="rest","歇脚处未打开存退菜单")
	press(KEY_ENTER)
	check(stay.version==1 and entry.menu=="","存档未通过回读 "+stay.report)
	press(KEY_E)
	press(KEY_ENTER)
	check(stay.version==2 and stay.latest(district.journey)==state,"双槽交替存档失败 "+stay.report)
	var scratch: String=stay.restored_from
	if not check(scratch.contains("/scratch/41_checks/"),"反例不在隔离测试目录"):return
	var broken:=state.duplicate(true)
	broken.erase("meal")
	district.restore(broken)
	check(district.journey.issue.contains("meal") and district.snapshot()==state,"内存缺字段反例未定位或破坏当前状态")
	var out:=FileAccess.open(scratch,FileAccess.WRITE)
	if not check(out!=null,"无法写入隔离坏档反例"):return
	out.store_string(JSON.stringify({"revision":2,"state":broken}))
	out.close()
	press(KEY_F9)
	press(KEY_DOWN)
	press(KEY_ENTER)
	hold(1)
	check(stay.recovered and stay.report.contains("meal") and stay.version==1 and district.journey.issue=="" and district.snapshot()==state,"损坏最新槽后未从旧槽正确恢复 "+stay.report)
	print("缺字段反例  ",stay.report,"  保留席位 ",district.snapshot().set_table,"  回退到序号 ",stay.version)
	press(KEY_E)
	press(KEY_ENTER)
	check(stay.latest(district.journey)==state and not stay.recovered,"坏槽修复后回读失败")
