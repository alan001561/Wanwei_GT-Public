extends SceneTree

const Scene = preload("res://districts/glass_deep/19_emberkiln/module.tscn")
const P = preload("res://districts/glass_deep/19_emberkiln/19_plan.gd")
const Batch = preload("res://districts/glass_deep/19_emberkiln/19_batch.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func assert19(v: bool, label: String) -> void:
	if not v:
		failures += 1
		printerr("失败 · ",label)

func _run() -> void:
	var start := Time.get_ticks_usec()
	var zone := Scene.instantiate()
	root.add_child(zone)
	zone.set_process(false)
	await physics_frame
	print("无窗口实例化含首帧等待 ",(Time.get_ticks_usec()-start)*0.001," ms，节点 ",zone.find_children("*","",true,false).size(),"，静态内存 ",OS.get_static_memory_usage()," bytes")
	assert19(zone.stairs.stacks.size()==8 and zone.rooms.benches.size()==7,"建筑")
	zone.tray_pose(Transform3D(Basis.IDENTITY,P.O),true)
	for i in range(7):
		var row: Array = P.WORK[i]
		var standing := P.site(row)*Vector3(0,0,1.42)
		zone.set_focus(standing)
		assert19(not zone.blocked(standing),"工位可达 "+row[1])
		assert19(zone.act(P.PREFIX+row[0],zone.batch.revision),"提交 "+row[1])
		assert19(not zone.act(P.PREFIX+row[0],zone.batch.revision),"连按 "+row[1])
		print("触发 ",row[1]," · ",zone.batch.phase," 物件 ",zone.workpiece.position," 可见 ",zone.workpiece.visible)
		if i==1:
			var before: AABB = zone.workpiece.mesh.get_aabb()
			zone.advance_local(0.7)
			print("手轮角 ",zone.rooms.wheel.rotation.y," 起始包围 ",before," 当前 ",zone.workpiece.mesh.get_aabb())
			assert19(absf(zone.rooms.wheel.rotation.y)>0.025,"手轮旋转")
			assert19(before!=zone.workpiece.mesh.get_aabb(),"坯形变化")
			zone.advance_local(1.65)
		if i==2 or i==5:
			zone.advance_local(0.72)
		if i==3:
			zone.advance_local(9.55)
			assert19(zone.batch.phase==Batch.Phase.REST and zone.rooms.glint.visible,"余温")
			zone.advance_local(4.8)
			assert19(zone.batch.phase==Batch.Phase.READY and not zone.rooms.glint.visible,"可取")
			assert19(zone.workpiece.position.distance_to(P.site(P.WORK[4])*Vector3(0,0.899,0.046))<0.001,"冷却台落点")
	assert19(zone.batch.served==1 and zone.served_dishes.size()==1 and zone.rooms.new_seam.visible,"添席、锔瓦")
	var snapshot: Dictionary = zone.snapshot()
	zone.queue_free()
	await process_frame
	var next := Scene.instantiate()
	next.restore(snapshot)
	root.add_child(next)
	next.set_process(false)
	assert19(next.served_dishes.size()==1 and not next.workpiece.visible,"先恢复再入树")
	print("复入 · ",next.snapshot(),"，失败 ",failures)
	next.sound.stop_all()
	next.queue_free()
	await preload("19_drain.gd").settle(self)
	if failures==0:
		print("19_SMOKE_OK")
	quit(int(failures>0))
