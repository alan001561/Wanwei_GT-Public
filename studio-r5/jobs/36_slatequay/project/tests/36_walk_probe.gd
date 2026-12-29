extends SceneTree

## 首段实走工装。不跳点、不改坐标，所有行进均调用演示运动体。
const MODULE := preload("res://districts/glass_deep/36_slatequay/module.tscn")
const WALKER := preload("res://demo/36_walker.gd")
const STORE := preload("res://demo/36_store.gd")
var scene
var actor
var failures := 0
var ticks := 0
var changes := 0
var drops := 0
var rises := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, what: String) -> void:
	if not ok:
		print("失配 ",what)
		failures+=1

func walk_to(x: float,z: float) -> bool:
	var waited:=0
	for j in range(2800):
		var p: Vector3=actor.global_position-scene.BASE
		var offset:=Vector3(x-p.x,0,z-p.z)
		var gap:=offset.length()
		var speed:=sqrt(maxf(0,32*gap))
		var move:=offset.normalized()*minf(1,speed/actor.FAST) if gap>.035 else Vector3.ZERO
		var old: float=actor.odometer
		var y: float=actor.global_position.y
		actor.advance(move,true,1.0/60)
		scene._process(1.0/60)
		ticks+=1
		var rise: float=actor.global_position.y-y
		if absf(rise)>.135:
			changes+=1
			if rise<0:drops+=1
			else:rises+=1
		if actor.odometer-old<.00001:
			waited+=1
		else:
			waited=0
		if gap<.097 and actor.velocity.length()<.15:
			return true
		if waited>30:
			break
	print("未抵达目标 ",Vector2(x,z)," 停步 ",actor.global_position-scene.BASE," 原因 ",actor.hit)
	failures+=1
	return false

func route(waypoints: Array) -> bool:
	for q in waypoints:
		if not walk_to(q[0],q[1]):
			return false
	print("抵达 ",actor.global_position-scene.BASE," 累计平距 %.3f 米"%actor.odometer)
	return true

func meal(what: String) -> void:
	check(scene.interact(actor.global_position)==what, "交互 "+what+"，提示 "+str(scene.prompt(actor.global_position)))

func finish() -> void:
	print("短环实际运动 %.3f 米，步数 %d，升阶 %d，降阶 %d，帧步 %d，异常 %d"%[actor.odometer,actor.walked_steps,rises,drops,ticks,failures])
	quit(0 if failures==0 else 1)

func _run() -> void:
	scene=MODULE.instantiate()
	root.add_child(scene)
	actor=WALKER.new()
	root.add_child(actor)
	actor.start(scene,scene.BASE)
	await physics_frame
	await physics_frame
	var saves:=STORE.new()
	saves.attach(scene,STORE.test_name("short"))
	check(saves.load_latest().is_empty(),"缺档")
	if not route([[0,-24.5]]):return finish()
	meal("meal")
	check(scene.stage==1,"第一筐")
	check(saves.save(actor.global_position,0),"存档 "+saves.last_issue)
	var loaded:=saves.load_latest()
	check(not loaded.is_empty() and scene.stage==1,"重进")
	if not route([[30,-24],[60,-24],[103,-24],[103,-32.45]]):return finish()
	meal("meal")
	meal("wait")
	for j in range(291):
		scene._process(1.0/60)
	meal("meal")
	if not route([[103,-24],[106,-24],[106,-15.52]]):return finish()
	meal("meal")
	if not route([[106,-24],[96,-24],[96,24],[80,24],[66,24],[58,20],[51,5],[37,0],[0,0],[-6,2]]):return finish()
	meal("meal")
	check(scene.stage==5,"已带回")
	meal("rest")
	check(not scene.guide_line(actor.global_position).is_empty(),"回程引导")
	check(saves.save(actor.global_position,0),"归档")
	check(saves.save(actor.global_position,.5),"轮换")
	check(saves.load_latest().get("serial",0)==3,"双槽再开")
	if not route([[0,0],[0,-24.48],[0,0]]):return finish()
	check(drops>=60 and rises>=60,"落阶与升阶")
	finish()
