extends SceneTree

const T=preload("res://districts/glass_deep/39_bronzespring/39_topology.gd")
const Library=preload("res://districts/glass_deep/39_bronzespring/39_library.gd")
const Land=preload("res://districts/glass_deep/39_bronzespring/39_land.gd")

func _initialize() -> void:
	check.call_deferred()

func check() -> void:
	var start:=Time.get_ticks_msec()
	var map=T.new()
	var lib=Library.new()
	lib.focus=T.BASE
	var land=Land.new()
	var room:=Node3D.new()
	root.add_child(room)
	land.build(room,map,lib)
	land.install_solids()
	await physics_frame
	await physics_frame
	var failures:=0
	var tests:=0
	var errors:=land.check_seams()
	for e in errors:print(e)
	failures+=errors.size()
	var space:=room.get_world_3d().direct_space_state
	for path in map.links:
		for i in range(1,path.pts.size()):
			var p:Vector3=path.pts[i-1].lerp(path.pts[i],.579)
			var ray:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*1.7,p-Vector3.UP*2.,1)
			var result:=space.intersect_ray(ray)
			tests+=1
			if result.is_empty() or absf(result.position.y-map.floor_y(p))>.006:
				if failures<8:print("碰撞高差 ",path.name,p," 碰撞 ",result.get("position",null))
				failures+=1
	print("独立地层构建，分块 %d，路地形三角面 %d，障碍 %d，物理射线 %d，失败 %d，含建场与装载 %d 毫秒"%[land.land_meshes.size(),land._stone_count,map.obstacles.size(),tests,failures,Time.get_ticks_msec()-start])
	room.free()
	quit(0 if failures==0 else 1)
