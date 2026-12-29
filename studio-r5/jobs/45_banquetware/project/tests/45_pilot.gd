extends RefCounted
## 隔离测试只发引擎输入事件。绝不赋值玩家位置、速度、任务阶段、门或读档数据。
const HOME := Vector3(8192,-228,-8192)
const Guest=preload("res://demo/45_guest.tscn")
const LIMIT:=5.23
var tree: SceneTree
var guest
var mod
var service
var event_count:=0
var ticks:=0
var checks:=0
var failed:=false
var errors:Array[String]=[]
var peak:=0
var worst_step:=0.
var highest_gap:=0.
var peak_drift:=0.
var route_ticks:=0
var track_on:=false
var track:=PackedVector3Array()
var left:=Vector2.ZERO
var joy_down:=false
var last_elapsed:=0
var elapsed:=PackedInt32Array()
var boot_usec:=0
var at_load:Dictionary={}
var max_delta:=.068
var actual:={}
var pace_counter:=0
var mark:=""
var start_rescues:=0

func _init(t:SceneTree):
	tree=t

func start(use=null):
	guest=Guest.instantiate()
	guest.isolate=true
	if use!=null:
		guest.slots=use
	var before:=Time.get_ticks_usec()
	tree.root.add_child(guest)
	mod=guest.yard
	service=guest.service
	at_load=mod.snapshot()
	boot_usec=Time.get_ticks_usec()-before
	await wait(7)
	check(mod.meshes_built and mod.art.failures.is_empty(),"独立演示资源加载")
	check(guest.slots.folder.begins_with("res://.45_local/test_"),"隔离脚本档")
	start_rescues=guest.rescues

func release():
	for k in mod.art.opened:
		actual[k]=true
	guest.queue_free()
	await tree.process_frame
	await tree.process_frame
	guest=null
	mod=null
	service=null

func check(ok:bool,reason:String):
	checks+=1
	if ok:
		return
	failed=true
	errors.append(reason)
	if errors.size()<=10:
		print("45_RUN_FAIL | ",mark," | ",reason)

func wait(n:int):
	for j in n:
		await tree.physics_frame
		ticks+=1
	peak=maxi(peak,OS.get_static_memory_usage())
	last_elapsed=Time.get_ticks_usec()

func here()->Vector3:
	return guest.walker.position-HOME

func post(event:InputEvent):
	event_count+=1
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func key(code:int,value:bool):
	var e:=InputEventKey.new()
	e.keycode=code as Key
	e.physical_keycode=code as Key
	e.pressed=value
	post(e)

func tap(code:int):
	key(code,true)
	key(code,false)

func joy_button(code:int,down:bool):
	var e:=InputEventJoypadButton.new()
	e.button_index=code as JoyButton
	e.pressed=down
	post(e)

func pad(code:int):
	joy_button(code,true)
	joy_button(code,false)

func joy_axis(code:int,value:float):
	var e:=InputEventJoypadMotion.new()
	e.axis=code as JoyAxis
	e.axis_value=value
	post(e)

func touch_at(i:int,p:Vector2,on:bool):
	var e:=InputEventScreenTouch.new()
	e.index=i
	e.position=tree.root.get_final_transform()*p
	e.pressed=on
	post(e)

func touch(id:String):
	var p: Vector2=guest.hud.control_center(id)
	touch_at(3,p,true)
	touch_at(3,p,false)

func drag(delta: Vector2):
	var e:=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_RIGHT
	e.pressed=true
	post(e)
	var m:=InputEventMouseMotion.new()
	m.relative=delta
	post(m)
	var up:=InputEventMouseButton.new()
	up.button_index=MOUSE_BUTTON_RIGHT
	up.pressed=false
	post(up)

func steer(dir:Vector2,speed:float):
	# 从玩家此刻的朝向换算摇杆，按正常死区反算拨幅。没有修改朝向或移动数据。
	var val:=Vector2.ZERO
	if speed>.01:
		var local:=Vector3(dir.x,0.,dir.y).rotated(Vector3.UP,-guest.yaw)
		val=Vector2(local.x,local.z).normalized()*(.189+.811*minf(1.,speed/LIMIT))
	if left.distance_to(val)<.00047 and not val.is_zero_approx():
		return
	if not joy_down:
		joy_button(JOY_BUTTON_LEFT_STICK,true)
		joy_down=true
	joy_axis(JOY_AXIS_LEFT_X,val.x)
	joy_axis(JOY_AXIS_LEFT_Y,val.y)
	left=val

func brake():
	steer(Vector2.ZERO,0.)
	joy_button(JOY_BUTTON_LEFT_STICK,false)
	joy_down=false
	left=Vector2.ZERO
	await wait(6)

func go_to(dest:Vector3,finish:=true,tolerance:=.106):
	if failed:return
	var prev:=here()
	var original:=prev
	var budget:=ceili(prev.distance_to(dest)*48.)+72
	var stalls:=0
	var consecutive_air:=0
	while budget>0 and not failed:
		var off:=dest-here()
		var d:=Vector2(off.x,off.z)
		var remain:=d.length()
		if remain<tolerance:break
		var speed:=minf(LIMIT,minf(sqrt(27.*remain)*.89,remain/max_delta*.84))
		steer(d,speed)
		await tree.physics_frame
		ticks+=1
		route_ticks+=1
		var now:=Time.get_ticks_usec()
		if last_elapsed>0 and route_ticks%4==0:
			elapsed.append(now-last_elapsed)
		last_elapsed=now
		var at:=here()
		var step:=prev.distance_to(at)
		worst_step=maxf(worst_step,step)
		var height: float=mod.floor_height(guest.walker.position)
		var gap:=absf(height-guest.walker.position.y)
		highest_gap=maxf(highest_gap,gap)
		var drift:=Geometry3D.get_closest_point_to_segment(at,original,dest).distance_to(at)
		peak_drift=maxf(peak_drift,drift)
		stalls=stalls+1 if step<.00032 else 0
		consecutive_air=0 if guest.walker.is_on_floor() else consecutive_air+1
		if not is_finite(gap) or gap>.18 or consecutive_air>3 or guest.rescues!=start_rescues or step>.42 or stalls>12:
			check(false,"中断，目标 %s 实到 %s 每步 %.4f 离地 %.4f 滞步 %s 脱地 %s 回退 %d"%[
				dest,at,step,gap,stalls,consecutive_air,guest.rescues])
			break
		if track_on and guest.walker.is_on_floor():
			track.append(at)
		if route_ticks%90==0:
			peak=maxi(peak,OS.get_static_memory_usage())
		prev=at
		budget-=1
	if finish:
		await brake()
	var end:=here()
	check(budget>0 and end.distance_to(dest)<maxf(.178,tolerance+.106),"目标 %s 终点 %s"%[dest,end])
	check(guest.walker.is_on_floor() and not mod.blocked(guest.walker.position),"落点与物理不符 "+str(end))

func follow(points:PackedVector3Array):
	for j in points.size():
		if failed:return
		if j+1<points.size() and here().distance_to(points[j])<.126:
			continue
		await go_to(points[j],j+1==points.size())

func navigate(id:String):
	if failed:return
	var points: PackedVector3Array=mod.routes.path_from(here(),id)
	check(not points.is_empty() and points[-1].distance_to(mod.routes.coords[id])<.01,"指路到 "+id)
	await follow(points)

func stats():
	elapsed.sort()
	if elapsed.size()>0:
		print("45_CPU | 无窗口物理回调间隔每四次抽一，",elapsed.size()," 样本 | 中位 ",elapsed[elapsed.size()/2],
			" 微秒 | P95 ",elapsed[floori(elapsed.size()*.95)]," 微秒 | P99 ",elapsed[floori(elapsed.size()*.99)],
			" 微秒 | 最大 ",elapsed[-1]," 微秒 | 不含真绘，非显示帧率")
	print("45_RUN | 事件 ",event_count," 行走物理帧 ",route_ticks," 总等待物理帧 ",ticks,
		  " 单步最大 %.4f 米，距地最大 %.4f 米，偏离目标线最大 %.4f 米"%[worst_step,highest_gap,peak_drift],
		  " | 抽样静态内存 %.2f MiB"%(peak/1048576.)," | 最近启动 %.2f 毫秒"%(boot_usec/1000.))
	print("45_STREAM | 视觉页切换 ",mod.stream.page_swaps,"，活动实例峰值 ",mod.stream.peak,
		" / ",mod.stream.models.size()," | 实际见过布局实例 ",mod.stream.seen.size()," | 回退次数 ",guest.rescues)

func keys_used():
	var names:=actual.keys()
	names.sort()
	print("45_LOADED | "," ".join(names))
