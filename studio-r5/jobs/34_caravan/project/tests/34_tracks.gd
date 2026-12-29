extends SceneTree
const R=preload("res://districts/glass_deep/34_caravan/34_roads.gd")
const Ground=preload("res://districts/glass_deep/34_caravan/34_ground.gd")

func _initialize() -> void:
	var t:=Time.get_ticks_usec()
	var net:=R.new()
	var ground:=Ground.new(net)
	print("构建 %d 三角，分为 %d 路段页，%.1f 毫秒"%[ground.triangles,ground.pages.size(),(Time.get_ticks_usec()-t)*.001])
	var bad:=0
	var total:=0
	var drop:=0.
	for k in net.edges:
		var e: Dictionary=net.edges[k]
		for lane in [-3.25,-1.32,0.,1.32,3.25]:
			var prev_y: float=e.path[0].y
			for i in ceili(e.length):
				var p:=R.sample(e,i,lane)
				var y:=ground.floor_at(p)
				if not is_finite(y) or absf(y-p.y)>.21 or absf(y-prev_y)>.30:
					if bad<12: print("断面 ",k," ",i," ",lane," ",p," ",y)
					bad+=1
				drop=maxf(drop,absf(y-p.y))
				total+=1
				prev_y=y
	print("五列 %d 点，异常 %d 点，最大高度差 %.4f 米，直辙 %.3f 米，弯辙 %.3f 米"%[total,bad,drop,ground.min_bend_depth,ground.max_bend_depth])
	print("主桥 ",ground.floor_at(Vector3(4096,-228,8088))," 旧盐路 ",ground.floor_at(Vector3(4096,-256,8088)))
	quit(1 if bad else 0)
