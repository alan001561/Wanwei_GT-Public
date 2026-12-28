extends SceneTree

## 仅在隔离测试场景中运行：脚底是角色原点，所有前进、倒退、转弯交给物理。
const ENTRY := preload("res://districts/glass_tide/modules/03_streets/module.tscn")
const OFFSET := Vector3(287.25,-.15,95.5)
const WALK := [Vector2(-95.5,64),Vector2(-94,64),Vector2(-94,60.54),
	Vector2(-92.7,60.35),Vector2(-94,60.54),Vector2(-94,64),Vector2(-94,67.46),
	Vector2(-93.08,67.96),Vector2(-93.08,64),Vector2(-83,64),Vector2(-72,64),
	Vector2(-66,64),Vector2(-16,45)]
var body: CharacterBody3D
var street
var fail := 0
var ticks := 0
var meters := 0.
var worst_floor := 0.
var rise := 0.
var checks := 0
var hit_count := 0


func verify(ok: bool,msg: String) -> void:
	checks+=1
	if ok:
		return
	if fail<12:
		print("FAIL: ",msg," foot=",_foot()," tick=",ticks)
	fail+=1


func _spawn(p: Vector2) -> void:
	street=ENTRY.instantiate()
	street.position=OFFSET
	root.add_child(street)
	var foot := Vector3(p.x,0,p.y)
	foot.y=street.floor_height(foot)
	body=CharacterBody3D.new()
	body.collision_layer=2
	body.collision_mask=1
	body.floor_snap_length=.20
	body.floor_constant_speed=true
	var holder := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.height=1.8
	capsule.radius=.35
	holder.shape=capsule
	holder.position.y=.9
	body.add_child(holder)
	street.add_child(body)
	body.position=foot+Vector3.UP*.008
	await physics_frame
	await physics_frame
	for i in 3:
		await _tick(Vector2.ZERO)
	print("spawn=",_foot()," radius=",capsule.radius," height=",capsule.height," shifted=",street.position)


func _foot() -> Vector3:
	return body.global_position-OFFSET


func _xz() -> Vector2:
	var p := _foot()
	return Vector2(p.x,p.z)


func _tick(v: Vector2) -> void:
	await physics_frame
	var prev := _foot()
	body.velocity=Vector3(v.x,-1.2,v.y)
	body.move_and_slide()
	ticks+=1
	var foot := _foot()
	street.set_focus(foot)
	meters+=foot.distance_to(prev)
	rise=maxf(rise,absf(foot.y-prev.y))
	var error := absf(foot.y-street.floor_height(foot))
	worst_floor=maxf(worst_floor,error)
	verify(body.is_on_floor(),"lost support")
	verify(error<.065,"physical floor vs floor_height mismatch")
	verify(absf(foot.y-prev.y)<.08,"abrupt curb")
	verify(not street.blocked(foot+Vector3.UP*.9),"inside solid")


func _go(goal: Vector2,back := false,collision := false) -> void:
	var allowance := ceili(_xz().distance_to(goal)/.08)+22
	for step in allowance:
		var delta := goal-_xz()
		if delta.length()<.025:
			verify(not collision,"expected a blocker at "+str(goal))
			return
		var face := delta.normalized()*(-1.0 if back else 1.0)
		body.rotation.y=atan2(-face.x,-face.y)
		await _tick((delta*60.).limit_length(4.8))
		if collision and body.is_on_wall():
			hit_count+=1
			print("blocked as expected: ",_foot()," target=",goal)
			return
		if fail>20:
			return
	verify(false,"route stalled toward "+str(goal))


func _turn(id: String) -> void:
	var origin: Vector3 = street._doors[id]
	var p := Vector2(origin.x,origin.z)
	await _go(p+Vector2(0,1.75))
	await _go(p+Vector2(1.335,1.75))
	await _go(p+Vector2(1.335,-.5),false,true)
	await _go(p+Vector2(1.335,1.62),true)
	await _go(p+Vector2(.81,1.62))
	await _go(p+Vector2(.81,0.))
	# 在门槛边缘回头，正退各一次，再掉头入门，穿过内开扇的全扫掠深度。
	for angle in range(0,181,15):
		body.rotation.y=deg_to_rad(angle)
		await _tick(Vector2.ZERO)
	await _go(p+Vector2(.81,1.06))
	await _go(p+Vector2(.81,-2.7),true)
	for i in range(1,13):
		var a := i*PI/12.
		await _go(p+Vector2(.81*cos(a),-2.7-.81*sin(a)))
	await _go(p+Vector2(-.81,1.06))
	await _go(p+Vector2(0,1.5))
	await _go(p)
	print("threshold ",id," foot=",_foot()," y_ref=",origin.y)
	verify(absf(_foot().y-origin.y)<.012,id+" y")
	verify(_xz().distance_to(p)<.025,id+" center")


func _reload() -> void:
	var folder: String = get_script().resource_path.get_base_dir().get_base_dir()
	var path := folder.path_join("build/r5/foot_test.bin")
	var out := FileAccess.open(path,FileAccess.WRITE)
	if not out:
		verify(false,"test pose write")
		return
	out.store_var([_foot(),body.rotation.y])
	out.close()
	var anchors: Array = street.anchors()
	street.queue_free()
	await process_frame
	await process_frame
	var f := FileAccess.open(path,FileAccess.READ)
	var state: Array = f.get_var()
	f.close()
	var p: Vector3 = state[0]
	await _spawn(Vector2(p.x,p.z))
	body.rotation.y=state[1]
	street.set_low_detail(true)
	street.set_night(1.0)
	street.rain(true)
	verify(_foot().distance_to(p)<.01,"test pose drift")
	verify(anchors==street.anchors(),"reload anchors")
	print("reload from local probe delta=",_foot().distance_to(p)," low+night+rain")


func _initialize() -> void:
	await process_frame
	await _spawn(WALK[0])
	street.set_night(1.)
	for i in range(1,WALK.size()):
		await _go(WALK[i])
		if i==3:
			await _go(Vector2(-92.70,59.26),false,true)
			await _go(WALK[i],true)
			verify(street._lights.any(func(l): return l.visible and l.position.distance_to(_foot())<l.omni_range),"loading light")
			print("lamp loading=",_foot())
	await _turn("H01")
	await _reload()
	await _go(Vector2(-16,45),true)
	await _go(Vector2(44,31))
	await _turn("H02")
	await _go(Vector2(44,31),true)
	await _go(Vector2(-16,45),true)
	for i in range(WALK.size()-2,-1,-1):
		await _go(WALK[i],true)
	verify(_xz().distance_to(WALK[0])<.025,"return to dock")
	verify(hit_count==3,"cargo and two jamb controls")
	print("ticks=",ticks," distance_m=%.3f max_step_m=%.5f worst_floor_m=%.5f"%[meters,rise,worst_floor]," contacts=",hit_count," end=",_foot())
	print("R5_WALK_","PASS" if fail==0 else "FAIL"," checks=",checks," failures=",fail)
	quit(1 if fail else 0)
