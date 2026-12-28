extends SceneTree

# 使用真正的物理帧、胶囊和滑动求解，不逐点传送，不替代总装的角色控制器。
const Scene := preload("res://districts/glass_tide/modules/08_kiln/module.tscn")
const Ring := preload("res://districts/glass_tide/modules/08_kiln/ring.gd")
const Tea := preload("res://districts/glass_tide/modules/08_kiln/tea_path.gd")
const Festival := preload("res://districts/glass_tide/modules/08_kiln/festival/landmark.gd")
const SPEED := 5.2
const HALF := 0.86
var kiln = Scene.instantiate()
var walker := CharacterBody3D.new()
var ticks := 0
var grounded := 0
var walked := 0.0
var worst := 0.0
var errors := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool,what: String) -> void:
	if ok: return
	if errors<6: print("FAIL ",what," ",walker.position-Ring.ORIGIN," 帧=",ticks)
	errors+=1

func run() -> void:
	root.add_child(kiln)
	root.add_child(Festival.new())
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius=0.32
	capsule.height=HALF*2
	shape.shape=capsule
	walker.add_child(shape)
	walker.floor_snap_length=0.21
	walker.safe_margin=0.003
	walker.position=Ring.ORIGIN+Ring.at(Ring.FORK,HALF+0.045)
	root.add_child(walker)
	await physics_frame
	walker.apply_floor_snap()
	var path: PackedVector2Array = Ring.paths()[3].points
	var mid := Vector2(Tea.TABLE.x,path[1].y)
	var trip := [path[1],mid,Tea.TABLE+Vector2(0,-1.38),mid,path[2],path[3],path[2],path[1],path[0]]
	var stopped := false
	for index in trip.size():
		if index==6:
			kiln.set_low_detail(true)
			kiln.set_night(1)
		var goal: Vector2 = trip[index]
		for step in 680:
			var to_goal := goal-here()
			if to_goal.length()<=0.07: break
			await physics_frame
			var wall := advance(to_goal.normalized()*minf(SPEED,to_goal.length()*60))
			check(not wall,"支路被阻")
			if wall: break
		check(here().distance_to(goal)<=0.07,"未抵达 "+str(goal))
		if index==2:
			# 从桌前向桌沿走，必须碰停；原路退出后继续到休息点。
			for attempt in 12:
				await physics_frame
				if advance(Vector2(0,3.5)):
					stopped=true
					break
			var edge := Tea.TABLE.y-here().y
			check(stopped and edge>0.97 and edge<1.08,"分饭桌阻挡")
			print("桌前碰停=",stopped," 离桌心米=",edge)
	check(grounded==ticks and worst<=0.03 and walked>201 and stopped,"连续通行或贴地")
	print("60Hz 实体胶囊往返米=",walked," 贴地帧=",grounded,"/",ticks," 脚底最大离地米=",worst,
		" 回岔口误差米=",here().distance_to(Ring.FORK))
	print("R5_MOTION_COMPLETE errors=",errors)
	quit(0 if errors==0 else 1)

func here() -> Vector2:
	var q := walker.position-Ring.ORIGIN
	return Vector2(q.x,q.z)

func advance(input: Vector2) -> bool:
	var last := here()
	walker.velocity=Vector3(input.x,-0.19,input.y)
	walker.move_and_slide()
	ticks+=1
	if walker.is_on_floor(): grounded+=1
	walked+=here().distance_to(last)
	var p := walker.position-Vector3.UP*HALF
	kiln.set_focus(walker.position)
	worst=maxf(worst,absf(p.y-kiln.floor_height(p)))
	check(not kiln.blocked(p) and kiln.hazard_at(p).is_empty(),"走入障碍或火线")
	return walker.is_on_wall()
