extends SceneTree

## 全程只经触点与拖动事件走演示场景。按画布现有热区点击，沿 HUD 所示方向推杆。
## 途中不重置位置、不调用交互接口、不改委托或天气字段。此处无真机、无显示器采样。
const DEMO:=preload("res://demo/36_guest.tscn")
const DT:=1./30.
var game
var events:=0
var clicks:=0
var ticks:=0
var failures:=0
var start_pad:=Vector2.ZERO
var finger:=Vector2.ZERO
var turning:=0
var wet_stone:=0
var roof_wood:=0
var bridge:=0
var down:=0
var up:=0
var steps:=0
var checked_steps:=0
var max_error:=0.

func _initialize() -> void:
	call_deferred("_run")

func check(ok:bool,text:String) -> void:
	if ok:return
	failures+=1
	if failures<=10:
		print("触控失配 ",text,"，位置 ",game.avatar.global_position-game.area.BASE,"，提示 ",game.info)

func post(e:InputEvent) -> void:
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	events+=1

func touch(index:int,xy:Vector2,down36:bool,cancel:=false) -> void:
	var e:=InputEventScreenTouch.new()
	e.index=index
	e.pressed=down36
	e.canceled=cancel
	e.position=root.get_screen_transform()*xy
	post(e)

func drag(index:int,xy:Vector2,change:Vector2) -> void:
	var e:=InputEventScreenDrag.new()
	e.index=index
	e.position=root.get_screen_transform()*xy
	e.relative=root.get_screen_transform().basis_xform(change)
	check(Rect2(Vector2.ZERO,game.hud.size).has_point(xy),"拖动超出画布")
	post(e)

func submit() -> void:
	game.hud.queue_redraw()
	await process_frame
	await process_frame

func click(id:String) -> void:
	await submit()
	if not game.touchzones.has(id):
		check(false,"没有热区 "+id)
		return
	var xy:Vector2=game.touchzones[id].get_center()
	touch(7,xy,true)
	touch(7,xy,false)
	clicks+=1
	await submit()

func foot(_where:Vector3,_side:int,kind:String,damp:float,_angle:float) -> void:
	steps+=1
	var sound:String=game.audio.last_tap
	if kind=="木廊" and game.area.view.effects.current_shelter:
		roof_wood+=1
		check(sound.begins_with("wood"),"避雨时应为木廊脚音")
	if kind=="石阶" and damp>.51:
		wet_stone+=1
		check(sound.begins_with("wet"),"湿阶脚音")
	if kind=="桥上":bridge+=1

func tick() -> void:
	var previous:Vector3=game.avatar.global_position
	game.step(DT)
	game.area._process(DT)
	game.area.view._process(DT)
	game.area.view.effects._process(DT)
	var p:Vector3=game.avatar.global_position
	ticks+=1
	if absf(p.y-previous.y)<.12:return
	check(absf(absf(p.y-previous.y)-.16)<.0001,"单阶高差")
	var ray:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.308,p-Vector3.UP*.351,1)
	var hit:Dictionary=game.get_world_3d().direct_space_state.intersect_ray(ray)
	check(not hit.is_empty(),"逐级落脚射线")
	if hit.is_empty():return
	checked_steps+=1
	max_error=maxf(max_error,absf(hit.position.y-p.y))
	check(max_error<.001,"阶面与落脚点不同高")
	if p.y<previous.y:down+=1
	else:up+=1

func begin_drag() -> void:
	start_pad=Vector2(153,game.hud.size.y-156.)
	finger=start_pad
	touch(1,finger,true)
	check(game.keys.touch_left==1,"触下移动杆")

func stick(d:Vector2) -> void:
	var q:Vector2=start_pad+game.keys.TOUCH_RADIUS*d
	drag(1,q,q-finger)
	finger=q

func stop() -> void:
	touch(1,finger,false)
	for j in range(12):tick()
	check(game.keys.movement().is_zero_approx() and game.avatar.velocity.is_zero_approx(),"松指停步")

func turn() -> void:
	var p:Vector2=game.hud.size*Vector2(.69,.48)
	var v:=Vector2(53. if turning%2==0 else -46.,0)
	touch(2,p,true)
	drag(2,p+v,v)
	touch(2,p+v,false)
	turning+=1
	check(game.keys.touch_left==1 and game.keys.touch_right<0 and absf(game.keys.aim.x)>.15,"双指独立转镜")

func travel(id:String) -> bool:
	var begin:float=game.avatar.odometer
	var stalled:=0
	begin_drag()
	for i in range(3300):
		var reached:bool=game.area.trail=="" if id=="rainhall" else game.info.get("id","")==id
		if reached:
			stop()
			if id=="rainhall":
				check(game.area.view.effects.current_shelter,"抵达廊中仍在檐下")
			else:check(game.info.get("id","")==id,"停步后仍能操作 "+id)
			print("触控抵达 ",id,"　实走 %.3f 米"%(game.avatar.odometer-begin),"　岛内 ",game.avatar.global_position)
			return failures==0
		if i%307==111:turn()
		var dir:Vector2=game.hud.heading()
		stick(dir)
		var before:float=game.avatar.odometer
		tick()
		stalled=stalled+1 if game.avatar.odometer-before<.0001 else 0
		if stalled>30 or game.avatar.odometer-begin>230. or failures>0:break
	stop()
	check(false,"未到达 "+id+"，障碍 "+game.avatar.hit)
	return false

func controls(dim:Vector2i) -> void:
	root.size=dim
	await submit()
	begin_drag()
	stick(Vector2(.024,0))
	check(game.keys.movement().is_zero_approx(),"拇指静置")
	stick(Vector2(.78,0))
	check(not game.keys.running() and game.keys.movement().x>.65,"内圈步行")
	stick(Vector2(0,-1.))
	check(game.keys.running() and game.keys.movement().y<-.99,"外圈快步")
	touch(1,finger,false,true)
	check(game.keys.touch_left<0 and game.keys.movement().is_zero_approx(),"系统取消清指")
	begin_drag()
	stick(Vector2(0,-1.))
	await click("map")
	check(game.mode=="map" and game.keys.movement().is_zero_approx(),"切图清指")
	drag(1,finger+Vector2(4.,3.),Vector2(4.,3.))
	touch(1,finger,false)
	check(game.keys.map_pull.is_zero_approx(),"旧指拖动不移图")
	await click("map")
	check(game.mode=="play","合图恢复")
	print("触控校准　视口 ",dim,"，画布 ",game.hud.size,"，摇杆半径 ",game.keys.TOUCH_RADIUS)

func journey() -> void:
	await controls(Vector2i(844,390))
	await click("menu")
	await click("rain")
	await click("rain")
	await click("dismiss")
	check(game.area.rain>.8 and game.mode=="play","菜单切入降雨")
	if not travel("take"):return
	await click("use")
	check(game.area.stage==1,"触控取笋")
	await controls(Vector2i(360,800))
	await click("map")
	for i in range(3):await click("trail")
	check(game.area.trail=="rainhall","择路听雨廊")
	await click("map")
	if not travel("rainhall"):return
	await click("menu")
	await click("quality")
	await click("save")
	await click("dismiss")
	check(game.area.low_detail and game.files.generation==1,"廊中降档与隔离存储")
	if not travel("steam"):return
	await click("use")
	await click("use")
	check(game.area.stage==2 and game.area.steam_left>0.,"触控提前揭盖应等待")
	for j in range(146):tick()
	await click("use")
	check(game.area.stage==3,"触控揭盖")
	if not travel("share"):return
	await click("use")
	for j in range(23):tick()
	check(game.area.stage==4 and game.area.view.moving["上菜3"].visible,"触控分食")
	await click("menu")
	await click("quality")
	await click("dismiss")
	check(not game.area.low_detail,"回程恢复精细档")
	if not travel("home"):return
	await click("use")
	check(game.area.stage==5 and game.area.view.moving["留饭灯"].visible,"触控留灯")
	await click("use")
	check(game.mode=="rest" and game.rest_saved and game.files.generation==2,"歇脚存档")
	await click("continue")
	# 存好后再走几步，保留湿足迹。重读时这些脚印和旧的手指输入都应清空。
	var saved_at:Vector3=game.avatar.global_position
	var at_rest:float=game.avatar.odometer
	begin_drag()
	stick(Vector2.RIGHT.rotated(game.yaw))
	for j in range(16):tick()
	stop()
	check(game.avatar.global_position.distance_to(saved_at)>1. and not game.area.view.effects.spots.is_empty(),"读档前的雨中足迹")
	await click("menu")
	await click("load")
	check(game.mode=="play" and game.area.stage==5 and game.area.view.moving["带回"].visible,"触控重读留饭")
	check(game.avatar.global_position.distance_to(saved_at)<.001 and game.area.view.effects.spots.is_empty(),"复位到档案位置且不带回未来足迹")
	check(game.avatar.velocity.is_zero_approx() and game.avatar.damp==0. and game.keys.movement().is_zero_approx(),"读回清空运动与余湿")
	print("触控送至留灯 %.3f 米，存后另走 %.3f 米，重读返回保存点，遗留鞋印 "%[at_rest,game.avatar.odometer-at_rest],game.area.view.effects.spots.size())
	check(roof_wood>50 and wet_stone>40 and bridge>45,"木廊、湿阶及往返过桥")
	check(down==60 and up==20 and checked_steps==80,"去程下二十阶，回程下四十阶再上二十阶")

func _run() -> void:
	game=DEMO.instantiate()
	game.set_meta("_36_isolated",true)
	root.add_child(game)
	await physics_frame
	await physics_frame
	check(game.area.view!=null and game.test_driver and game.files.folder.contains("test36_"),"仅限隔离测试且带场景节点")
	if failures==0:
		# 逻辑时钟由 tick 驱动，画布重绘所花的墙钟时间不改变蒸制进度。
		game.area.set_process(false)
		game.area.view.set_process(false)
		game.area.view.effects.set_process(false)
		game.avatar.foot.connect(foot)
		await journey()
	print("足音　檐下木廊 ",roof_wood,"，湿阶 ",wet_stone,"，桥上步数 ",bridge,"，总步数 ",steps)
	print("逐级射线 ",checked_steps,"，升 ",up,"，降 ",down,"，最大高度差 %.6f 米"%max_error)
	print("触控独立送笋 %.3f 米，点击 %d，转镜 %d，注入事件 %d，逻辑时步 %d，触控异常 %d"%[
		game.avatar.odometer,clicks,turning,events,ticks,failures])
	print("触点由脚本注入引擎，未使用实体手机、手柄或桌面鼠标。里程不另计。")
	await game.audio.drain()
	game.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures==0 else 1)
