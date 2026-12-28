extends "res://demo/test_abyss.gd"

## 仅供回归：不用施工高度驱动角色。只在各工况初次下水放置一次，随后
## 用固定 60 Hz、浮力限位、重力和 move_and_slide 连续往返，禁止逐点传送。
const O := Vector3(9482,0,10182)
var actor := CharacterBody3D.new()
var frames := 0

func _run() -> void:
	stage = Scene.instantiate()
	root.add_child(stage)
	var body := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.42
	shape.height = 1.80
	body.shape = shape
	body.position.y = 0.90
	actor.add_child(body)
	actor.floor_snap_length = 0.22
	actor.floor_constant_speed = true
	actor.safe_margin = 0.003
	root.add_child(actor)
	await physics_frame
	await physics_frame
	for side in [-1,1]:
		for level in [-0.62,0.48]:
			await _travel(side,level)
		await _travel(side,-0.62,true)
	print("连续试走完成 物理帧 ",frames," 异常 ",fails)
	quit(0 if fails.is_empty() else 1)

func _travel(side: int, level: float, moving_tide := false) -> void:
	var along: Vector3 = L.F * side
	var water := O - L.R*8.0
	var start := water + along*7.0
	var foot := start + L.R*3.30
	var turn := O + along*21.5 - L.R*4.7
	var dry := O + along*21.5
	stage.set_tide(level)
	stage.set_focus(water)
	actor.position = water + UP*(level - 1.05)
	actor.velocity = Vector3.ZERO
	await physics_frame
	var landed := false
	var steps := 0
	var worst := 0.0
	var route := [start,foot,turn,dry,turn,foot,start,water]
	var pivot := foot + along*5.45
	if moving_tide:
		route = [start,foot,pivot,foot,turn,dry,turn,foot,start,water]
	var last_floor := false
	var changes := 0
	for target in route:
		var reached := false
		for i in 380:
			var pos := actor.position
			var delta: Vector3 = (target - pos) * Vector3(1,0,1)
			if delta.length() < 0.06:
				reached = true
				break
			if moving_tide:
				# 压缩时间只供压力测试：第一次踩坡接近满潮，重试经历退潮。
				var minute := 96.0*steps/270.0 if steps <= 270 else minf(160.0,96.0+(steps-270)*0.08)
				stage.set_tide_minute(minute)
				level = stage.get_node("Channel").position.y
			var velocity := delta.normalized() * 3.6
			var buoyancy: float = (level - 1.05 - pos.y) * 60.0
			velocity.y = clampf(maxf(actor.velocity.y - 9.8 / 60.0,buoyancy),-7.0,2.0)
			actor.velocity = velocity
			actor.move_and_slide()
			if last_floor != actor.is_on_floor():
				changes += 1
				last_floor = actor.is_on_floor()
			worst = maxf(worst,absf(actor.position.y - pos.y))
			steps += 1
			frames += 1
			await physics_frame
		if not reached:
			print("卡住：方向 ",side," 水位 ",level," 目标 ",target," 实际 ",actor.position)
			check(false,"角色连续移动",actor.position)
			return
		if target == dry:
			landed = actor.is_on_floor() and actor.position.y > level + 0.9
			check(landed,"登上干路",actor.position)
		if moving_tide and target == pivot:
			check(actor.is_on_floor() and level > 0.45,"满潮湿坡急转",actor.position)
		if target == foot:
			check(not actor.is_on_floor(),"坡脚恢复浮力",actor.position)
		if target == water:
			check(not actor.is_on_floor() and absf(actor.position.y - level + 1.05) < 0.035,"回到水槽",actor.position)
	check(worst < 0.09,"单帧高度突变",actor.position)
	check(changes == (4 if moving_tide else 2),"浮沉反复切换",actor.position)
	print("方向 ",side," 海面 ",level," 着地 ",landed," 返回脚高 ",actor.position.y,
		" 帧数 ",steps," 单帧最高差 ",worst," 动潮 ",moving_tide," 水陆切换 ",changes)
