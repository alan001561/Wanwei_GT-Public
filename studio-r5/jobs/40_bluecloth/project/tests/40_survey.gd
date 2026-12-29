extends SceneTree

const Ground = preload("res://districts/glass_deep/40_bluecloth/40_ground.gd")
const PathData = preload("res://districts/glass_deep/40_bluecloth/40_paths.gd")
const Works = preload("res://districts/glass_deep/40_bluecloth/40_objects.gd")

func _initialize() -> void:
	call_deferred("_measure")

func _measure() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var ground = Ground.new()
	var pool=Works.new()
	ground.build(stage,pool.material)
	var failed := 0
	print("40 几何测量，三角 ",ground.total_faces," 坡面 ",ground.slope_count," 网格桶 ",ground.surfaces.size())
	for key in ground.walks:
		var route:PackedVector3Array=ground.walks[key]
		var length:=0.
		var missed:=0
		var samples:=0
		for i in range(1,route.size()):
			var d:=route[i-1].distance_to(route[i])
			length+=d
			var n:=maxi(1,ceili(d/.32))
			for s in n:
				var q:=route[i-1].lerp(route[i],float(s)/n)
				var h:float=ground.floor_at(q)
				if not is_finite(h) or ground.stops(Vector3(q.x,h,q.z)):
					if missed<5: print("支承缺口 ",key,"  ",q," -> ",h)
					missed+=1
				samples+=1
		print("线路 %s 空间折线 %.2f 米，单向采样 %d / 失效 %d"%[key,length,samples,missed])
		failed+=missed
	print("接缝异常 ",ground.validate_ports())
	failed+=ground.validate_ports().size()
	stage.queue_free()
	await process_frame
	quit(1 if failed>0 else 0)
