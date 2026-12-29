extends SceneTree

const Layout=preload("res://districts/glass_deep/39_bronzespring/39_topology.gd")
func _initialize() -> void:
	var t=Layout.new()
	var total:=0.0
	var failures:=0
	for line in t.links:
		var longest:=0.
		var samples:=0
		for i in range(1,line.pts.size()):
			var a:Vector3=line.pts[i-1]
			var b:Vector3=line.pts[i]
			longest=maxf(longest,absf(b.y-a.y)/Layout.xz(b-a).length())
			var count:=ceili(a.distance_to(b)/.25)
			for k in range(count):
				var p:=a.lerp(b,float(k)/count)
				var h:float=t.floor_y(p)
				if not is_finite(h) or absf(h-p.y)>.003:
					if failures<10:print("高差超限 ",line.name,p," 取高 ",h)
					failures+=1
				samples+=1
		print("%s  %.2f 米，最大坡度 %.3f，%d 个采样点"%[line.name,line.length,longest,samples])
		total+=line.length
	var bridge:=Layout.BASE+Vector3(0,8.11,-130)
	var bottom:=Layout.BASE+Vector3(0,-7.75,-130)
	if absf(t.floor_y(bridge)-bridge.y)>.002 or absf(t.floor_y(bottom)-bottom.y)>.002:failures+=1
	print("可寻地路网 %.2f 米，仅为设计中心线。地面三角形 %d，失败 %d"%[total,t.triangles.size(),failures])
	quit(0 if failures==0 else 1)
