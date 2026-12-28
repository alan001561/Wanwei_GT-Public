extends SceneTree
const Geo=preload("res://districts/glass_deep/24_fanwood/24_strata.gd")
const A=preload("res://districts/glass_deep/24_fanwood/24_atlas.gd")

func _initialize() -> void:
	var start:=Time.get_ticks_msec()
	var land:=Geo.new()
	land.build()
	print("路段 ",land.roads.size()," 带状弧长 ",land.total," 坡峰 ",land.max_grade," 地表三角 ",land.faces.size()/3," 页面 ",land.terrain.size()," 生成毫秒 ",Time.get_ticks_msec()-start)
	print("接缝检查 ",land.trouble)
	var fail:=0
	for road in land.roads:
		var n:=0
		var delta:=0.0
		for k in road.p.size()-1:
			var h:Vector3=road.p[k+1]-road.p[k]
			if absf(h.y)>Geo.flat(h).length()*0.435:
				print("坡峰 ",road.a," ",road.b," ",road.p[k]-A.START," → ",road.p[k+1]-A.START)
		for j in ceili(road.length*2.0):
			var q:Dictionary=land.sample(road,0.50*j)
			var h:=land.height(q.p)
			if is_inf(h):
				n+=1
			else:
				delta=maxf(delta,absf(h-q.p.y))
		print("%s→%s 路床 %.2f 米，空脚 %d，中心差 %.4f 米"%[road.a,road.b,road.length,n,delta])
		fail+=n
	for g in A.GATES:
		print("入口至 ",g," ",land.shortest("home",g))
	print("桥下分层 ",land.levels(A.START+Vector3(-20,0,-126)))
	for w in land.winds:
		print(w.name," 风道长度 ",snappedf(w.t-w.f,0.001))
	print("API ",Engine.get_version_info().string," / ",RenderingServer.get_current_rendering_method())
	for cls in ["GeometryInstance3D","MultiMeshInstance3D","Camera3D","CharacterBody3D","AudioStreamWAV"]:
		var props:PackedStringArray=[]
		for info in ClassDB.class_get_property_list(cls,true):
			if info.name.begins_with("visibility_range") or info.name in ["multimesh","floor_snap_length","near","loop_mode","data"]:
				props.append(info.name)
		print(cls," ",props)
	quit(0 if fail==0 and land.trouble.is_empty() else 1)
