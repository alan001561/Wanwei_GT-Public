extends SceneTree

const Base := "res://districts/glass_deep/16_cloudwell/"
const S = preload(Base+"16_surface.gd")
const Plan = preload(Base+"16_plan.gd")
var errors := 0

func _initialize() -> void:
	var s := S.new()
	s.build()
	print("步面三角形 ",s.faces.size()/3," · 网格桶 ",s.bins.size())
	for name in Plan.ROADS:
		var road: Array = Plan.ROADS[name]
		var n := 0
		var worst := 0.0
		var length := 0.0
		var bad := 0
		for i in range(1,road.size()):
			var p: Vector3 = road[i-1]
			var q: Vector3 = road[i]
			var samples := ceili(p.distance_to(q)/0.23)
			length += p.distance_to(q)
			for j in samples+1:
				var want := p.lerp(q,float(j)/samples)
				var actual: float = s.height_local(want)
				var why: String = s.obstruction(want,actual)
				var err := absf(actual-want.y)
				if (err > .10 or why) and bad < 3:
					printerr("定位 · ",name," ",want," 地高 ",actual," 障碍 ",why)
				if err > .10 or why:
					bad += 1
				n += 1
				worst = maxf(worst,err)
		errors += bad
		print(name, " · %.3f 米，%d 点，最大差 %.5f，失败 %d" % [length,n,worst,bad])
	print("桥面 ",s.height_local(Vector3(-25,0,-47))," · 桥下 ",s.height_local(Vector3(-25,-9,-47)))
	quit(1 if errors else 0)
