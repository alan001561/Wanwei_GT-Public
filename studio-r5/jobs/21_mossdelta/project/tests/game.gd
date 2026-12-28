extends SceneTree
## 仅用演示层收到的按键行走，按 R 微调朝向，不给角色写坐标，不写任务阶段。
const Demo=preload("res://demo/21_guest.tscn")
const Land=preload("res://districts/glass_deep/21_mossdelta/21_land.gd")
var scene
var fails:=0
var steps:=0
var stopped:=0
var nearest:=INF
var walked:=0.
var peak_us:=0
var samples:=PackedInt32Array()
var watched:=0
var clips:=0
var dt:=1./60.
var rays:=0
var first_clips:={}
var foreground:=0
var align_every:=4

func _initialize() -> void:
	call_deferred("run")

func key(k:int,down:bool) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=k
	e.pressed=down
	scene._input(e)

func tap(k:int) -> void:
	key(k,true)
	key(k,false)

func frame() -> void:
	var before:=Time.get_ticks_usec()
	var last:Vector3=scene.feet.position
	scene.zone._physics_process(dt)
	scene._physics_process(dt)
	for tween in scene.zone.court.clips:
		if tween.is_valid(): tween.custom_step(dt)
	var elapsed:=Time.get_ticks_usec()-before
	samples.append(elapsed)
	peak_us=maxi(peak_us,elapsed)
	var dist:float=scene.feet.position.distance_to(last)
	walked+=dist
	stopped=stopped+1 if dist<.0001 else 0
	steps+=1
	nearest=minf(nearest,scene.boom)
	if scene.boom<.39:
		clips+=1
		var tag:String="%d/%s/%d"%[scene.zone.catch.stage,scene.handoff_key,scene.cursor]
		if not first_clips.has(tag):
			first_clips[tag]=true
			print("镜距诊断 ",tag," 脚 ",scene.feet.position-Land.O," 机 ",scene.view.position-Land.O," 余秒 ",scene.handoff_view)
	if steps%40==0:
		rays+=1
		var v:Vector3=scene.feet.position
		var q:=PhysicsRayQueryParameters3D.create(v+Vector3.UP*.10,v-Vector3.UP*.10)
		var hit:Dictionary=scene.get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty() or absf(hit.position.y-v.y)>.035:
			fails+=1
			if fails<=8:print("落脚异常 ",v-Land.O)

func walk_to(verb:String) -> bool:
	var prev:float=walked
	var budget:=4000
	stopped=0
	tap(KEY_R)
	key(KEY_W,true)
	while budget>0:
		var pos:Vector3=scene.feet.position
		var goal:Vector2=scene.trail[-1]
		var here:=Vector2(pos.x-Land.O.x,pos.z)
		var info:Dictionary=scene.zone.context(pos)
		if here.distance_to(goal)<.62 and info.get("verb","")==verb:break
		if steps%align_every==0 or stopped>0:tap(KEY_R)
		frame()
		budget-=1
		if stopped>30:break
	key(KEY_W,false)
	for j in range(12):frame()
	var now:Vector3=scene.feet.position
	var action:Dictionary=scene.zone.context(now)
	var ok:bool=action.get("verb","")==verb and budget>0 and stopped<31
	print("按键引路  ",verb,"  %.2f m"%[walked-prev],"  实际 ",action.get("verb","无"),"  位置 ",now-Land.O,"  目标 ",scene.marker-Land.O,"  游标 ",scene.cursor)
	if not ok:
		print("异常 | 路上停滞或错过实物。当前阶段 ",scene.zone.catch.stage,", 已停 ",stopped," 帧，水深 ",scene.zone.foot_info(now).depth)
		fails+=1
	return ok

func journey() -> void:
	for pair in [["drop",1],["watch",2],["lift",3],["cook",4],["serve",6],["return",6]]:
		if not walk_to(pair[0]):return
		tap(KEY_E)
		if scene.zone.catch.stage!=pair[1]:
			fails+=1
			print("操作后阶段异常 ",pair[0]," ",scene.zone.catch.stage)
			return
		for j in range(246 if pair[0]=="cook" else 63):
			frame()
			if j==43 and pair[0]!="return":
				var obj:Vector3=scene.zone.sites[scene.handoff_key].point+Land.O+Vector3.UP*.51
				if scene.handoff_key=="trap":obj=scene.zone.court.trap.position+Land.O+Vector3.UP*.25
				if not scene.view.is_position_in_frustum(obj):
					fails+=1
					print("物体不在动作取景范围 ",scene.handoff_key," ",scene.view.position-Land.O," 目标 ",obj-Land.O)
				else:watched+=1
				var query:=PhysicsRayQueryParameters3D.create(scene.view.position,obj,1)
				var hit:Dictionary=scene.get_world_3d().direct_space_state.intersect_ray(query)
				if not hit.is_empty() and hit.position.distance_to(obj)>.73:
					foreground+=1
					print("视线前景 ",scene.handoff_key," ",hit.collider.get_parent().name," 位置 ",hit.position-Land.O," 目标 ",obj-Land.O)
		if pair[0]=="cook" and scene.zone.catch.stage!=5:
			fails+=1
			print("候汽失败")
			return
		if pair[0]=="cook":
			if scene.zone.catch.packed or not scene.zone.court.hot.visible:
				fails+=1
				print("出锅后不应自动带走")
			tap(KEY_E)
			if not scene.zone.catch.packed or scene.zone.court.hot.visible:
				fails+=1
				print("未能从甑上收进提篓")
				return
			print("按键取菜  take  实物已离甑，提篓记一份")
	tap(KEY_E)
	if not scene._confirmed_quit or scene.zone.snapshot().plates!=1:fails+=1

func run() -> void:
	scene=Demo.instantiate()
	scene.test_mode=true
	scene.save.testing("play_%s_%d"%[int(Time.get_unix_time_from_system()),Time.get_ticks_usec()])
	root.add_child(scene)
	scene.zone.set_physics_process(false)
	scene.set_physics_process(false)
	scene.has_focus=true
	await physics_frame
	await physics_frame
	print("模拟 60 Hz 键盘，W 移动，R 对向，E 交互。未调用图形渲染。")
	journey()
	samples.sort()
	if samples.size()>0:
		print("实测逻辑步，不含渲染或显示器 | 样本 ",steps," P50 ",samples[samples.size()/2]," µs，P95 ",samples[int(samples.size()*.95)]," µs，最慢 ",peak_us," µs。")
	print("键盘路径 %.3f m，脚底射线 %d，取景范围命中 %d，交互前景遮挡 %d，最近镜距 %.3f m，低于 0.39 m %d 帧，异常 %d。"%[walked,rays,watched,foreground,nearest,clips,fails])
	scene.audio.release_voices()
	scene.queue_free()
	await process_frame
	await create_timer(.33,true,false,true).timeout
	var passed:=fails==0 and watched==5 and clips==0 and foreground==0
	print("21_GAME_OK" if passed else "21_GAME_FAILED")
	quit(0 if passed else 1)
