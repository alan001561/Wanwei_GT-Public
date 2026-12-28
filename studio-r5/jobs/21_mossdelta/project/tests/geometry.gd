extends SceneTree

const Land = preload("res://districts/glass_deep/21_mossdelta/21_land.gd")

func _initialize() -> void:
	var t := Time.get_ticks_msec()
	var land = Land.new()
	land.initialise()
	var faults := 0
	var length := 0.0
	print("21 · 三维地貌剖面   ", Engine.get_version_info().string)
	for id in Land.GATES:
		var rings:Array = land.roads[id]
		var peak := 0.0
		var bad := 0
		var p:Vector3 = rings[0].p
		for r in rings:
			if p.distance_to(r.p)>0.0:
				peak = maxf(peak,absf(r.p.y-p.y)/p.distance_to(r.p))
			var h:float = land.floor_local(r.p)
			if not is_finite(h) or absf(h-r.p.y)>0.002: bad+=1
			p = r.p
		print(id,"  路长 %.3f m，最大纵坡 %.2f%%，断面 %d，脱地 %d" % [rings[-1].d,peak*100.0,rings.size(),bad])
		faults+=bad
		length+=rings[-1].d
	print("三条岔路中心线 %.3f m，未计入渡口及回程" % length)
	for b in land.bridges:
		print("桥跨 ",b.mid,",",b.z," 桥面 %.3f 底床 %.3f" % [land.deck(b,b.mid),land.grid(b.mid,b.z)])
	for z in [-22,-36,-55,51]:
		var i := 2 if z==51 else 1
		var x := Land.axis(i,z)
		var data := PackedStringArray()
		for dx in [-7,-4,-3,-2,0,3,5,7,10,13]:
			data.append("%.2f" % land.depth_at(x+dx,z))
		print("水深 x=%.2f z=%.2f " % [x,z]," / ".join(data))
	for j in range(360):
		if absf(land.grid(cos(j)*4.0,sin(j)*4.0))>0.0001: faults+=1
	for z in range(-144,144):
		for i in range(3):
			if Land.waterline(i,z,false)<=Land.waterline(i,z+1,false): faults+=1
	print("地貌检查耗时 ", Time.get_ticks_msec()-t," ms，异常 ",faults)
	quit(0 if faults==0 and length>=6000 else 1)
