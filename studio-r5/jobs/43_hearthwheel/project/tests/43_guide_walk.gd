extends "res://tests/43_walk.gd"

## 不向行走函数传入目标坐标。仅反复按 R、W 和 E，检查实际得到的提示和落脚。
var arm_min := INF
var arm_max := 0.0
var turns := 0
var seen := 0

func _arm() -> void:
	if bad:
		return
	var cam := guest.camera
	var center := guest.walker.position+Vector3.UP*1.53
	var length := cam.position.distance_to(center)
	arm_min = minf(arm_min,length)
	arm_max = maxf(arm_max,length)
	var ray := PhysicsRayQueryParameters3D.create(center,cam.position,3)
	ray.hit_back_faces = true
	var hit := guest.get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty() or absf(length-guest.range_now)>.002 or length>3.70:
		want(false,"镜头穿墙或臂长错误 "+str(hit.get("position",length)))
	seen += 1

func _turns() -> void:
	if bad:
		return
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_RIGHT
	down.pressed = true
	send(down)
	for j in 24:
		var motion := InputEventMouseMotion.new()
		motion.screen_relative = Vector2(PI/.004*7/12,197 if j%4<2 else -197)
		motion.relative = motion.screen_relative
		send(motion)
		await frame()
		_arm()
		turns += 1
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_RIGHT
	up.pressed = false
	send(up)
	want(not guest.dragging,"环顾松开右键")

func _next(k: String) -> void:
	if bad:
		return
	var count := 0
	var stale := 0
	var previous := foot
	var recent := []
	key(KEY_W,true)
	while guest.last_stop!=k and not bad:
		if count%6==0:
			tap(KEY_R)
			var goal: Vector3 = guest._goal().p
			if recent.is_empty() or recent.back()!=goal-O:
				recent.append(goal-O)
				if recent.size()>6:
					recent.pop_front()
		await frame()
		if count%4==0:
			_arm()
		stale = stale+1 if previous.distance_to(foot)<.002 else 0
		previous = foot
		count += 1
		if count>2580 or stale>42:
			want(false,k+" 引导受阻 "+str(recent)+" 当前提示 "+guest.last_stop+" 目标 "+guest.dial.target)
	key(KEY_W,false)
	await settle()
	if bad:
		return
	want(guest.last_stop==k,"松键后仍在工位 "+k)
	print("43 只靠引导  ",k,"  ",foot-O,"  步数 ",count)

func _target(k: String) -> void:
	if bad:
		return
	tap(KEY_M)
	var index := guest.atlas.ORDER.find(k)
	for j in posmod(index-guest.atlas.cursor,guest.atlas.ORDER.size()):
		tap(KEY_DOWN)
	tap(KEY_ENTER)
	want(guest.chosen==k and not guest.atlas.visible,"行旅图选择 "+k)

func _side(id: String) -> void:
	_target(id)
	if bad:
		return
	var start_point := foot
	key(KEY_W,true)
	var elapsed := 0
	while not bad and (guest._outside()!=id or foot.distance_to(start_point)<80):
		if elapsed%6==0:
			tap(KEY_R)
		await frame()
		elapsed += 1
		if elapsed>2360:
			want(false,"岔口未实际出发 "+id+" "+str(guest._goal().p-O))
	key(KEY_W,false)
	await settle()
	if bad:
		return
	want(guest._outside()==id,"已沿箭头离开中庭 "+id)
	print("43 选路后折返  ",id,"  ",foot-O)
	_target("return")
	await _next("return")

func _run() -> void:
	if not await boot():
		quit(1)
		return
	var nav := guest.guidance
	want(nav.invalid.is_empty(),"不可达节点 "+str(nav.invalid))
	print("43 行旅引导  实际节点 ",nav.points.size(),"  目的地 ",nav.destinations.size(),"  不可达 ",nav.invalid)
	for k in nav.destinations:
		for j in nav.destinations:
			var path := nav.graph.get_id_path(nav.destinations[k],nav.destinations[j])
			want(not path.is_empty(),"两点接回 "+k+"/"+j)
	for k in ["sluice","catch","grind","steam","send0","inn","return"]:
		await _next(k)
		if bad:
			break
		if k in ["catch","steam","inn"]:
			await _turns()
		tap(KEY_E)
		want(guest.last_result.ok and guest.last_result.key==k,"未能靠引导操作 "+k)
		if k in ["catch","grind","steam"]:
			await settle(251)
		if k=="send0":
			await settle(37)
	if not bad:
		want(guest.finished and guest.mill.snapshot().taken==1,"引导完成送糕")
		tap(KEY_ENTER)
		for id in Road.PORTS:
			if bad:
				break
			await _side(id)
	if not bad:
		want(arm_min<2.4 and arm_max>3.5 and turns==72,"验证收放和转头")
		print("43 镜头  快转 ",turns,"  检查 ",seen,"  臂长 %.3f 至 %.3f 米" % [arm_min,arm_max])
	report()
	print("43 跟随引导完成  断言 ",checks,"  失败 ",bad)
	guest.queue_free()
	await process_frame
	quit(1 if bad else 0)
