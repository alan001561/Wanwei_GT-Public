extends SceneTree

## 只读演示 HUD 使用的方向和交互提示。摇杆、择路、转向、读档和确认均进入 SceneTree。
const DEMO:=preload("res://demo/36_guest.tscn")
const DT:=1./24.
var guest
var faults:=0
var events:=0
var ticks:=0
var last:=Vector2.ZERO
var turns:=0
var aims:=0

func _initialize() -> void:
	call_deferred("_run")

func check(good: bool,msg: String) -> void:
	if good:return
	faults+=1
	print("寻路失配 ",msg,"，岛内 ",guest.avatar.global_position,"，提示 ",guest.info,"，正前 ",guest.hud.heading())

func post(e: InputEvent) -> void:
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	events+=1

func key(code: Key) -> void:
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.pressed=down
		e.keycode=code
		e.physical_keycode=code
		post(e)

func pad(code: JoyButton) -> void:
	for down in [true,false]:
		var e:=InputEventJoypadButton.new()
		e.pressed=down
		e.button_index=code
		post(e)

func axis(index: JoyAxis,n: float) -> void:
	var event:=InputEventJoypadMotion.new()
	event.axis=index
	event.axis_value=n
	post(event)

func stick(direction: Vector2) -> void:
	if direction.distance_squared_to(last)<.000002 and not direction.is_zero_approx():return
	axis(JOY_AXIS_LEFT_X,direction.x)
	axis(JOY_AXIS_LEFT_Y,direction.y)
	last=direction

func tick() -> void:
	guest.step(DT)
	guest.area._process(DT)
	ticks+=1

func stop() -> void:
	stick(Vector2.ZERO)
	axis(JOY_AXIS_TRIGGER_RIGHT,0.)
	axis(JOY_AXIS_RIGHT_X,0.)
	for k in range(11):tick()

func aim(key36:String) -> void:
	pad(JOY_BUTTON_Y)
	check(guest.mode=="map","进埠图")
	for k in range(7):
		pad(JOY_BUTTON_DPAD_UP)
		if guest.area.trail==key36 and not guest.area.return_guide:break
	check(guest.area.trail==key36 and not guest.area.return_guide,"择路 "+key36)
	pad(JOY_BUTTON_B)
	check(guest.mode=="play","回行走")
	aims+=1

func walk_to(dest: String, prompt: String) -> bool:
	var begin: float=guest.avatar.odometer
	var stuck:=0
	var last_turn:=0
	axis(JOY_AXIS_TRIGGER_RIGHT,1.)
	for i in range(17100):
		if (prompt!="" and guest.info.get("id","")==prompt) or (prompt=="" and guest.area.trail==""):
			stop()
			print(dest,"　里程 %.3f 米"%(guest.avatar.odometer-begin),"　岛内 ",guest.avatar.global_position,"　指引 ",guest.area.current_goal())
			if prompt!="":check(guest.info.get("id","")==prompt,"松杆后仍可确认 "+dest)
			return true
		# 定期偏转相机，让操作方向与 HUD 方向都受当前镜头影响。
		if i-last_turn>821:
			last_turn=i
			axis(JOY_AXIS_RIGHT_X,.62 if turns%2==0 else -.83)
			turns+=1
		if i-last_turn==11:axis(JOY_AXIS_RIGHT_X,0.)
		var arrow: Vector2=guest.hud.heading()
		stick(arrow)
		var old: float=guest.avatar.odometer
		tick()
		stuck=stuck+1 if guest.avatar.odometer-old<.0001 else 0
		if stuck>21 or guest.avatar.odometer-begin>3300.:
			break
	check(false,dest+" 停步或绕行 "+guest.avatar.hit+" 路径 "+str(guest.guide.slice(0,5)))
	stop()
	return false

func trip() -> void:
	for id in ["D36_37","D36_41"]:
		aim(id)
		if id=="D36_37":
			key(KEY_F5)
			aim("under")
			key(KEY_F9)
			check(guest.area.trail==id,"择路写入并还原")
			tick()
		if not walk_to(id,id):return
		pad(JOY_BUTTON_A)
		check(guest.area.return_guide and guest.area.trail=="" and not guest.area.ground.opening[id],"终点引导与保留关闭 "+id)
		if not walk_to(id+" 逆行回埠","home"):return
		pad(JOY_BUTTON_A)
		check(guest.mode=="rest" and guest.rest_saved,"到埠存档")
		pad(JOY_BUTTON_A)
		check(guest.mode=="play","歇脚后继续")
	for id in ["rainhall","under","fork_e","fork_s"]:
		aim(id)
		if not walk_to(id,""):return
		check(guest.avatar.global_position.distance_to(guest.area.BASE+guest.area._points[id])<2.46,"到达正确层 "+id)
	key(KEY_G)
	if not walk_to("分水埠回家","home"):return
	check(guest.area.stage==0 and guest.area.notes.is_empty(),"全程自由，不强制接取")
	print("自由游历 %.3f 米，未接委托，转镜 %d 次。"%[guest.avatar.odometer,turns])
	pad(JOY_BUTTON_A)
	pad(JOY_BUTTON_A)
	check(guest.mode=="play" and not guest.area.return_guide,"恢复委托路线")
	var first: float=guest.avatar.odometer
	for goal in ["take","steam","share","home"]:
		if not walk_to("循箭头送笋 "+goal,goal):return
		pad(JOY_BUTTON_A)
		if goal=="steam":
			check(guest.area.stage==2,"等蒸笼")
			for i in range(120):tick()
			pad(JOY_BUTTON_A)
		check(guest.area.stage=={"take":1,"steam":3,"share":4,"home":5}[goal],"顺序结算 "+goal)
	print("纯摇杆循路送笋 %.3f 米，阶段 %d。"%[guest.avatar.odometer-first,guest.area.stage])

func _run() -> void:
	guest=DEMO.instantiate()
	guest.set_meta("_36_isolated",true)
	root.add_child(guest)
	await physics_frame
	await physics_frame
	check(guest.test_driver and guest.files.folder.contains("test36_"),"隔离槽")
	if not faults:trip()
	print("依照 HUD 指向行走 %.3f 米，择路 %d 次，转镜 %d 次，注入事件 %d，逻辑时步 %d，异常 %d"%[
			guest.avatar.odometer,aims,turns,events,ticks,faults])
	print("摇杆事件由脚本生成。没有连接实体手柄，未额外计入长路去重长度。")
	await guest.audio.drain()
	guest.queue_free()
	await process_frame
	await process_frame
	quit(0 if faults==0 else 1)
