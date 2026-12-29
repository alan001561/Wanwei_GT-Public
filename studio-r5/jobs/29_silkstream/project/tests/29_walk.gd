extends SceneTree
const Ways = preload("res://districts/glass_deep/29_silkstream/29_waterway.gd")

func _initialize() -> void:
	var start := Time.get_ticks_msec()
	var w := Ways.new()
	print("建路毫秒 ",Time.get_ticks_msec()-start," 三角 ",w.triangles.size()," 接点 ",w.branches.size())
	print("缝 ",w.seam_report()," 双层 ",w.floor_y(Vector3(-63,0,0))," / ",w.floor_y(Vector3(-63,-9,0)))
	for g in w.SIDES:
		w.unlocked[g] = true
	var errors := 0
	for s in w.strips:
		var old: Vector3 = s.center[0]
		var n := 0
		var dist := 0.0
		for i in range(1,s.center.size()):
			var dest: Vector3 = s.center[i]
			if not s.gate.is_empty() and i == s.center.size()-1:
				dest -= w.SIDES[s.gate][1]*0.4
			var q := w.walk(old,dest-old)
			if q.distance_to(dest)>0.05:
				if n < 2:
					print("偏差 ", s.title," ",i," ",old," 到 ",dest," 实 ",q)
				n += 1
				q = dest
			dist += old.distance_to(q)
			old = q
		errors += n
		print(s.title, " 走测米 ",snappedf(dist,0.01)," 偏差数 ",n)
	quit(1 if errors > 0 else 0)
