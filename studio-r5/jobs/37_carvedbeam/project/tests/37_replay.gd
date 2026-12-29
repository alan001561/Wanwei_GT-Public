extends RefCounted
## 仅产生输入事件。逐帧调用与演示相同的物理移动，路线坐标只用于控制按键和核对落点。
const Walk:=preload("res://districts/glass_deep/37_carvedbeam/37_walk.gd")
const STEP_DT:=1.0/60.0
var guest
var land
var rider
var ticks:=0
var misses:=0
var ray_samples:=0
var stops: Array=[]
var last_msg:=""
var keyboard_events:=0
var turns:=0
var step_lengths: Array[float]=[]
var turn_hits:=0
var physics_ray_mismatches: Array=[]
var errors: Array=[]
var measurements: Array=[]
var manual_steps:=0
var max_rise:=0.0
var max_drop:=0.0
var measures:=false
var span_meter:=0.0
var save_points: Array=[]
var step_max:=0.0
var walked: PackedVector3Array=[]
var recording:=false
var length3:=0.0
var count_frames:=false
var times: Array[int]=[]
var first_frame_usec:=0

func bind(node) -> void:
	guest=node
	land=node.land
	rider=node.rider
	guest.set_physics_process(false)
	land.set_physics_process(false)
	guest.clear_controls()
	guest.blocked_inputs=false

func where() -> Vector3:
	return rider.position-land.START

func send(ev: InputEvent) -> void:
	Input.parse_input_event(ev)
	Input.flush_buffered_events()

func key(k: int,pressed: bool) -> void:
	var ev:=InputEventKey.new()
	ev.keycode=k
	ev.physical_keycode=k
	ev.pressed=pressed
	send(ev)
	keyboard_events+=1

func tap(k: int) -> void:
	key(k,true)
	key(k,false)

func pad(k: int,pressed: bool) -> void:
	var e:=InputEventJoypadButton.new()
	e.button_index=k
	e.pressed=pressed
	send(e)

func aim(yaw: float, pitch: float=-.139) -> void:
	var ev:=InputEventMouseMotion.new()
	ev.relative=Vector2(-angle_difference(rider.yaw,yaw),rider.pitch-pitch)/.00261
	ev.screen_relative=ev.relative
	send(ev)
	if OS.get_cmdline_user_args().has("--angles37") and turns<16:
		print("  转镜目标 ",yaw," 实际 ",rider.yaw," 窗口 ",guest.get_viewport().get_screen_transform())
	turns+=1

func sample_floor() -> void:
	var p:Vector3=rider.position
	var query:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.207,p+Vector3.DOWN*.245,1)
	query.hit_back_faces=true
	var result:Dictionary=rider.get_world_3d().direct_space_state.intersect_ray(query)
	ray_samples+=1
	if result.is_empty() or absf(result.position.y-p.y)>.018:
		misses+=1
		if physics_ray_mismatches.size()<12:
			physics_ray_mismatches.append([str(where()),"无" if result.is_empty() else str(result.position.y-p.y)])

func step(camera:=true) -> float:
	var started:=Time.get_ticks_usec()
	var old:=where()
	var distance:float=guest.tick(STEP_DT,camera)
	land.advance(STEP_DT)
	if camera and rider.last_camera_hit:turn_hits+=1
	ticks+=1
	if distance>.0001:
		var pos:=where()
		max_rise=maxf(max_rise,pos.y-old.y)
		max_drop=maxf(max_drop,old.y-pos.y)
		length3+=distance
		step_max=maxf(step_max,distance)
		if recording: walked.append(pos)
		if ticks%64==9:sample_floor()
	if count_frames:times.append(Time.get_ticks_usec()-started)
	return distance

func idle(count:int) -> void:
	for j in count:step()

func hit() -> Dictionary:
	tap(KEY_E)
	idle(27)
	return guest.last_result

func _fail(msg:String) -> bool:
	last_msg=msg
	errors.append(msg)
	print("✘ ",msg)
	return false

func go(dest: Vector3, backwards:bool=false, sprint:bool=false, view:bool=true) -> bool:
	var start:=where()
	var travel_key:=KEY_S if backwards else KEY_W
	var heading:=dest-start
	heading.y=0
	var before:float=rider.travel
	var start_tick:=ticks
	var stuck:=0
	var pushed:=false
	var running:=false
	var last_turn:=0.0
	var turn_count:=0
	var limit:=int(160+heading.length()*26)
	for j in range(limit):
		var delta:=dest-where()
		delta.y=0
		var left:=delta.length()
		var current:float=rider.speed.length()
		if left<.123 and current<.065:break
		var brake:=current*current/57.0
		var press:=left>maxf(.055,brake+.026) and (left>.073 or current>.1)
		if press and left>.058:
			var desired:=atan2(-delta.x,-delta.z)+(PI if backwards else 0.0)
			if turn_count==0 or absf(angle_difference(last_turn,desired))>.012:
				aim(desired,-.247 if backwards else -.118)
				last_turn=desired
				turn_count+=1
		if press!=pushed:
			key(travel_key,press)
			pushed=press
		if sprint and not running and press:
			key(KEY_SHIFT,true)
			running=true
		var moved:=step(view or j%17==0)
		if moved<.00048 and left>.174:
			stuck+=1
			if stuck>18: break
		else:stuck=0
	if pushed:key(travel_key,false)
	if running:key(KEY_SHIFT,false)
	if rider.speed.length()>.065:idle(19)
	var at:=where()
	var error:=dest-at
	var missed:=absf(error.y)>.283 or Vector2(error.x,error.z).length()>.247
	if view or missed:
		stops.append([str(dest),str(at),ticks-start_tick,snappedf(rider.travel-before,.001),backwards])
	if missed:
		return _fail("移动受阻 %s → %s，实到 %s，转镜 %d，按键 %d，阻挡 %s，菜单 %s"%[
			start,dest,at,turn_count,keyboard_events,str(land.blocked(rider.position)),guest.hud.menu])
	return true

func chain(points: Array, backwards:=false, sprint:=false, view:=true) -> bool:
	for target in points:
		var q: Vector3=Walk.vec(target) if target is Array else target
		if not go(q,backwards,sprint,view):return false
	return true

func do_at(desired: String) -> bool:
	var answer:=hit()
	if answer.get("kind","")!=desired:
		return _fail("交互期望 %s，实得 %s，在 %s"%( [desired,str(answer),where()] ))
	return true

func course() -> bool:
	var origin:Vector3=rider.position
	if not go(Vector3(0,0,-9.88)):return false
	tap(KEY_Q)
	if land.selected!=0:return _fail("换木事件未到达，输入计数 "+str(guest.event_count))
	if not do_at("wood"):return false
	if not do_at("guide"):return false
	print("  挑木  ",where(),"  ",land.TIMBER[land.selected])
	if not go(Vector3(0,0,-17.38)) or not do_at("door"):return false
	if not go(Vector3(0,0,-24.45)) or not do_at("join"):return false
	if not do_at("guide"):return false
	if not rider.item.visible:return _fail("持匣没有显示")
	print("  合榫  ",where(),"  随身物 ",rider.item.name)
	if not go(Vector3(0,0,-29.41)) or not do_at("door"):return false
	if not go(Vector3(0,0,-41.4)) or not do_at("door"):return false
	if not chain([[0,0,-45.67],[5.8,0,-45.67],[5.8,4.2,-57.514],[2.5,4.2,-57.514],
			[2.5,8.4,-45.55],[0,8.4,-45.55],[0,8.4,-59.38]]):return false
	if not do_at("door"):return false
	if not go(Vector3(0,8.4,-75.46)) or not do_at("door"):return false
	if not go(Vector3(-.282,8.4,-85.838)) or not do_at("dinner"):return false
	if not do_at("guide"):return false
	if land.snapshot().meals!=1 or land.lit_count!=10 or not land._meal.visible:
		return _fail("宴席环境状态缺失")
	print("  开席  ",where(),"  亮灯 ",land.lit_count)
	if not go(Vector3(0,8.4,-93.37)) or not do_at("door"):return false
	if not chain([[0,8.4,-101],[-34,8.4,-101],[-34,8.4,-67],[-34,0,-5.35],[-26,0,-1.76],[0,0,-1.76],[0,0,7.5]]):return false
	if not do_at("return"):return false
	if not land._case_at_rest.visible or rider.item.visible:return _fail("空匣未归位")
	if not do_at("end") or guest.hud.menu!="end":return _fail("未到达归程菜单")
	tap(KEY_ENTER)
	if guest.hud.menu!="rest":return _fail("归程写入未成功 "+guest.journal.message)
	print("  归还  ",where(),"  ",guest.journal.message,"  已行 %.2f 米"%rider.travel)
	tap(KEY_ENTER)
	if guest.hud.menu!="" or origin!=land.START:return _fail("未能继续行走或入口错误")
	return true

func reverse_course() -> bool:
	return chain([[0,0,-1.76],[-26,0,-1.76],[-34,0,-5.35],[-34,8.4,-67],[-34,8.4,-101],
			[0,8.4,-101],[0,8.4,-85.838],[0,8.4,-45.55],[2.5,8.4,-45.55],[2.5,4.2,-57.514],
			[5.8,4.2,-57.514],[5.8,0,-45.67],[0,0,-45.67],[0,0,0]],true)
