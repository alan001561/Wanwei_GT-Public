extends SceneTree
const Library := preload("res://districts/glass_deep/33_flamehorn/33_library.gd")
const Valley := preload("res://districts/glass_deep/33_flamehorn/33_ground.gd")
func _initialize():call_deferred("test")
func test():
	var parent:=Node3D.new();root.add_child(parent)
	var lib := Library.new()
	var start:=Time.get_ticks_msec()
	var valley := Valley.new(lib,parent)
	print("pre ",Time.get_ticks_msec()-start)
	var p:=Vector3(0,-228,8192)
	valley.focus(p,false)
	print("near ",Time.get_ticks_msec()-start)
	while not valley.pending.is_empty():valley.stream_one()
	print("full ",Time.get_ticks_msec()-start)
	await physics_frame
	await physics_frame
	var ray:=PhysicsRayQueryParameters3D.create(p+Vector3.UP,p+Vector3.DOWN*5.)
	var hit:=root.world_3d.direct_space_state.intersect_ray(ray)
	print("33_VERIFY_GROUND ",valley.sample(p.x,p.z)," ",hit)
	parent.free()
	quit(0 if hit else 1)
