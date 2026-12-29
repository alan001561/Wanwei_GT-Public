extends SceneTree
const Scene=preload("res://districts/glass_deep/38_orchidshade/module.tscn")
func _initialize():
	run.call_deferred()
func run():
	var z=Scene.instantiate()
	root.add_child(z)
	await physics_frame
	print("实例 ",z.name,"　状态 ",z.snapshot(),"　地面三角 ",z.land.triangles.size()/3,"　模型 ",z.forms.used.size())
	print("触点 ",z.anchors().size(),"　出生 ",z.floor_height(z.O),"　阻挡 ",z.blocked(z.O))
	for j in z.land.paths.size():
		var p=z.land.paths[j]
		var bad:=0
		var length:=0.
		for i in range(1,p.size()):
			length+=p[i-1].distance_to(p[i])
			if z.blocked(p[i]+z.O):
				bad+=1
				if bad<4:
					print("阻塞点 ",p[i])
		print(z.Land.ROUTE_NAMES[j]," ",p.size(),"点，长 ",length," 未通 ",bad)
	for v in [Vector3(1.47,0,-6.9),Vector3(-6,2.55,-16.5),Vector3(2.52,0,-11.58),Vector3(5,0,-11.58),Vector3(7.48,0,-11.58),Vector3(0,0,7)]:
		print(v," 地高 ",z.floor_height(v+z.O)," 可用 ",z.target(v+z.O).get("label","空")," 阻挡 ",z.blocked(v+z.O))
	z.queue_free()
	await process_frame
	quit()
