extends "verify.gd"

const Story = preload("res://districts/glass_deep/19_emberkiln/19_memories.gd")
const Sight = preload("19_sight.gd")
const Walker = preload("19_walker.gd")
const Y := Vector3.UP
var frames := 0
var shortest := INF
var worst := {}
var blocked_eyes: Array = []
var probes: PhysicsShapeQueryParameters3D

func _here(pos: Vector3) -> void:
	# 固定机位独立于实走核算，先核地坪，绝不将定位计入路线。
	guest.feet.position = pos
	guest.district.set_focus(pos)
	guest.refresh(true)
	guest.feet.velocity = Vector3.ZERO
	guest._clear_controls()
	guest.story_view = -1
	guest.close_view = false
	guest.lamp_view = false
	guest.near_blend = 0.0
	expect(not guest.district.blocked(pos),"选点可达 "+str(pos))

func _clear(caption: String) -> bool:
	var eye: Camera3D = guest.eye
	probes.transform = Transform3D(Basis.IDENTITY,eye.global_position)
	var result := eye.get_world_3d().direct_space_state.intersect_shape(probes,1)
	if not eye.transform.is_finite() or not result.is_empty():
		if blocked_eyes.size()<8:
			var note := ""
			if not result.is_empty():
				var object: CollisionObject3D = result[0].collider
				note = str(object.shape_owner_get_owner(object.shape_find_owner(result[0].shape)).name)
			blocked_eyes.append([caption,guest.yaw,guest.pitch,guest.distance,eye.global_position,note])
		return false
	frames += 1
	if guest.distance<shortest:
		shortest = guest.distance
		worst = {"name":caption,"脚":guest.feet.position,"镜":eye.position,"偏航":guest.yaw,"俯仰":guest.pitch}
	return true

func _angles() -> void:
	var collisions := 0
	var n := 0
	for i in range(7):
		for offset: float in [-1.1,0.0,1.1]:
			var position := P.site(P.WORK[i])*Vector3(offset,0,1.67)
			if guest.district.blocked(position):
				continue
			_here(position)
			for angle: float in [-0.94,-0.21,0.39]:
				for j in range(32):
					guest.orbit = 5.8
					guest.distance = 5.8
					guest.yaw = wrapf(j*TAU/32.0,-PI,PI)
					guest.pitch = angle
					guest._pose(0.16,true)
					n += 1
					if not _clear(P.WORK[i][1]):
						collisions += 1
	guest.orbit = 3.24
	print("急转扫球 · ",n," 姿态，半径 0.074 m 复查重叠 ",collisions,"，最短镜距 %.4f m " % shortest,worst)
	if not blocked_eyes.is_empty():
		print("镜头碰撞样本 ",blocked_eyes)
	expect(collisions==0 and n>=1600,"七坊急转镜头无入墙")

func _vista() -> void:
	var z = guest.district
	_here(Story.stop(6))
	tap(KEY_C)
	tick(75)
	expect(guest.story_view==6 and z.memories.tokens[6].visible,"八火更牌可读")
	tap(KEY_C)
	tick(153)
	var eye: Camera3D = guest.eye
	var screen := eye.get_viewport().get_visible_rect()
	var sight := Sight.new(z)
	var count := 0
	var fire := 0
	var chimney := 0
	var lanterns := 0
	var visible := []
	var extent := Rect2()
	for i in range(8):
		var kiln: Node3D = z.stairs.stacks[i]
		var seen := ""
		var hidden := []
		for aim: Vector3 in [Vector3(0,1.26,0.334),Vector3(0,4.86 if i==0 else 3.83,0.302),Vector3(0.67,4.66,0.174),Vector3(0.33,7.26,-3.29)]:
			var target := kiln.to_global(aim)
			var pixel := eye.unproject_position(target)
			var obstacle := sight.trace(eye.global_position,target,kiln)
			var inside := screen.has_point(pixel) and not eye.is_position_behind(target)
			if inside and obstacle.is_empty():
				var part := "口" if aim.y<2 else ("灯" if aim.x==0.0 else ("瓦" if aim.y<6 else "囱"))
				seen += part
				if part=="口":
					fire += 1
				if part=="囱":
					chimney += 1
				if part=="灯":
					lanterns += 1
				if extent==Rect2():
					extent = Rect2(pixel,Vector2.ZERO)
				else:
					extent = extent.expand(pixel)
			else:
				hidden.append([aim.y,obstacle.get("name","画幅外"),obstacle.get("p",pixel)])
				if i>=6 and obstacle.has("face"):
					print("  岩壁近面 ",obstacle.face)
		visible.append(seen)
		if seen!="":
			count += 1
		if hidden.size()>0:
			print("  阶窑 ",i+1," 未通视 ",hidden)
	print("桥上回望 · ",eye.global_position,"，视角 %.2f°，可辨 %d/8，窑口 %d，烟囱 %d，三角求交 %d，投影 " % [eye.fov,count,fire,chimney,sight.narrow],extent,"，可见部位 ",visible)
	print("八火更牌所对拱心灯通视 ",lanterns,"/8")
	expect(guest.overlook and count==8 and fire>=7 and lanterns==8 and extent.size.x>183.0,"回望八盏拱灯无遮挡")
	expect(_clear("回焰桥"),"回望镜头净空")
	_key(KEY_W,true)
	tick(3)
	_key(KEY_W,false)
	tick(130)
	expect(not guest.overlook and guest.eye.fov>57.7,"自行离开回望镜头")

func _small() -> void:
	var panel = guest.hud
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	panel.touch_mode = true
	_here(P.O)
	for size: Vector2 in [Vector2(1360,765),Vector2(854,480),Vector2(640,360),Vector2(480,270)]:
		panel.size = size
		for atlas in [false,true]:
			panel.map_open = atlas
			panel.queue_redraw()
			await process_frame
			await process_frame
			var n := 0
			var screen := Rect2(Vector2.ZERO,panel.viewport_size)
			var overlaps := 0
			var previous: Array[Rect2] = []
			for id in panel.regions:
				var box: Rect2 = panel.regions[id]
				if not screen.encloses(box) or panel.hit_at(box.get_center()*panel.scale_ui)!=id:
					n += 1
				for earlier in previous:
					if earlier.intersects(box):
						overlaps += 1
						print("  交叠 ",id," ",box," 与 ",earlier)
				previous.append(box)
			print("行笺模拟 ",size," · ",("行路图" if atlas else "触屏")," 可点 ",panel.regions.size(),"，越界或命中错位 ",n,"，热区交叠 ",overlaps)
			expect(n==0 and overlaps==0 and panel.regions.has("map") and (panel.regions.has("story_11") if atlas else panel.regions.has("walk_top")),"行笺热区 "+str(size))
			if not atlas:
				for id in ["night","detail"]:
					if not expect(panel.regions.has(id),"触屏有明暗和细节开关 "+id):
						return
					var hit: Vector2 = panel.regions[id].get_center()*panel.scale_ui
					finger(5,hit,true)
					finger(5,hit,false)
				tick(92)
				expect(guest.dark and guest.district.night>0.99 and guest.district.low and not guest.sun.shadow_enabled,"触摸切夜火和低档 "+str(size))
				expect(guest.finger_left==-1 and guest.finger_look==-1 and guest.feet.position==P.O,"触摸开关不抢步行 "+str(size))
				pad(JOY_BUTTON_DPAD_UP)
				pad(JOY_BUTTON_DPAD_DOWN)
				tick(92)
				expect(not guest.dark and guest.district.night<0.01 and not guest.district.low and guest.sun.shadow_enabled,"手柄还原岩光和高档 "+str(size))
			else:
				var cursor: int = guest.map_cursor
				pad(JOY_BUTTON_DPAD_UP)
				expect(guest.map_cursor==posmod(cursor-1,12) and not guest.dark and not guest.district.low,"图内上下只选地点 "+str(size))
				pad(JOY_BUTTON_DPAD_DOWN)
	panel.map_open = false
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _run() -> void:
	if DisplayServer.get_name()!="headless":
		quit(2)
		return
	scene = load(DemoPath)
	key = str(Time.get_unix_time_from_system()*1000.0 as int)+str(OS.get_process_id()%10000)
	probes = PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.074
	probes.shape = sphere
	probes.collision_mask = 3
	if await boot():
		_angles()
		_vista()
		await _small()
	await close_guest()
	print("机位几何 · 核验 ",checks," 项 · 失败 ",issues.size()," · ",issues)
	if issues.is_empty() and frames>0:
		print("19_FRAMING_OK")
		quit(0)
	else:
		quit(1)
