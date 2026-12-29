extends SceneTree
const Path = preload("res://districts/glass_deep/29_silkstream/29_waterway.gd")
const Reach = preload("res://districts/glass_deep/29_silkstream/29_reaches.gd")
const Art = preload("res://districts/glass_deep/29_silkstream/29_finishes.gd")

func _initialize() -> void:
	call_deferred("_go")

func _go() -> void:
	var ms := Time.get_ticks_msec()
	var parent := Node3D.new()
	root.add_child(parent)
	var road := Path.new()
	var d := Art.new()
	var land := Reach.new()
	land.setup(parent,road,d)
	print("固定层毫秒 ",Time.get_ticks_msec()-ms," 分片 ",land.rock_batches.size())
	var failed := 0
	var pts := [Vector3.ZERO]
	for g in Path.SIDES:
		pts.append(Path.SIDES[g][0]-Path.SIDES[g][1]*12)
	for q in pts:
		ms = Time.get_ticks_msec()
		land.refresh(q)
		await process_frame
		await process_frame
		var high := Vector3(-INF,-INF,-INF)
		var low := Vector3(INF,INF,INF)
		var triangles := 0
		for m: MeshInstance3D in parent.find_children("*","MeshInstance3D",true,false):
			var box: AABB = m.global_transform*m.get_aabb()
			low = low.min(box.position)
			high = high.max(box.end)
			for i in m.mesh.get_surface_count():
				triangles+=int(m.mesh.surface_get_array_index_len(i)/3)
			if box.end.x>2048.0004 or box.end.z>2048.0004 or box.position.x< -2048.0004 or box.position.z< -2048.0004:
				print("越界 ",m.name," ",box)
				failed+=1
		print("采样 ",q," 加载毫秒 ",Time.get_ticks_msec()-ms," 活页 ",land.active_pages," 三角 ",triangles," 坐标 ",low," — ",high)
	parent.free()
	quit(1 if failed>0 else 0)
