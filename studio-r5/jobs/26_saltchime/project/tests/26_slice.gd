extends SceneTree

const Scene = preload("res://districts/glass_deep/26_saltchime/module.tscn")
var failures := 0

func _init() -> void:
	call_deferred("go")

func go() -> void:
	var before := Time.get_ticks_msec()
	var district := Scene.instantiate()
	root.add_child(district)
	await physics_frame
	await physics_frame
	if not district.get("loaded"):
		printerr("首程未加载")
		quit(1)
		return
	print("首程加载毫秒 ",Time.get_ticks_msec()-before," · 网格母件 ",district.art.meshes.size()," · 碰撞三角 ",district.art.terrain.collision_count)
	district.set_process(false)
	for item in [
		[-7.,1.1,"draw",0],[-7.,-5.42,"cut",0],[-7.,-5.42,"pour",0],[-7.,-5.42,"rake",0],
		[11.,-13.78,"build",0],[11.,-13.78,"cook",0],[11.,-13.78,"lift",0],
		[23.5,-12.6,"pick",0],[37.6,-16.12,"pickle",0],[-7.8,11.42,"serve",0]]:
		var p: Vector3 = district.HOME+Vector3(item[0],0,item[1])
		if item[2] in ["rake","lift"]:
			district.advance_time(21.)
		var answer: Dictionary = district.interact(p,item[2],item[3],district.workshop.s.serial+1)
		print(item[2]," ",district.floor_height(p)," ",district.blocked(p)," ",answer)
		if not answer.ok or district.blocked(p):
			failures+=1
	print("首程失败 ",failures)
	district.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)
