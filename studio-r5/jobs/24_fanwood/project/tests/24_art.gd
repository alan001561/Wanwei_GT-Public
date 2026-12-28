extends SceneTree
const Scene=preload("res://districts/glass_deep/24_fanwood/module.tscn")
const A=preload("res://districts/glass_deep/24_fanwood/24_atlas.gd")
const P=preload("res://districts/glass_deep/24_fanwood/24_places.gd")

func _initialize() -> void:
	call_deferred("go")

func go() -> void:
	var zon=Scene.instantiate()
	var tick:=Time.get_ticks_msec()
	root.add_child(zon)
	print("首次建景毫秒 ",Time.get_ticks_msec()-tick)
	await physics_frame
	await physics_frame
	print("实例统计 ",zon.craft.installed)
	print("群落批次 ",zon.grove.n_cells," 近距页 ",zon.grove.nearby.size()," 远近摆位 ",zon.grove.n_samples)
	print("地表参数 ",zon.craft.mats.slate.shader.get_shader_uniform_list().map(func(d):return d.name))
	print("水面参数 ",zon.craft.mats.river.shader.get_shader_uniform_list().map(func(d):return d.name))
	print("挂点 ",zon.anchors().size()," 节点 ",get_node_count()," 内存 ",OS.get_static_memory_usage())
	print("安全点 ",zon.blocked(A.START)," 峡底 ",zon.blocked(A.at("low"))," 返回 ",zon.blocked(zon.get_node("Return").position))
	var blocked:=0
	for id in A.NODES:
		if zon.blocked(A.at(id)):
			print("平台中心碰撞 ",id)
			blocked+=1
	for id in P.STOPS:
		var p:=P.point(id)
		var places:=0
		for i in 16:
			var test:Vector3=p+Vector3(cos(TAU*i/16),0,sin(TAU*i/16))*2.02
			if not zon.blocked(test) and zon.near(test)==id:
				places+=1
		if places==0:
			print("互动无落点 ",id)
			blocked+=1
	for row in zon.land.roads:
		var pts=zon.land.polyline(row.a,row.b)
		var bad:=0
		for j in pts.size()-1:
			var n:=ceili(pts[j].distance_to(pts[j+1])/.19)
			for k in n:
				var p:Vector3=pts[j].lerp(pts[j+1],float(k)/n)
				if A.GATES.has(row.b) and p.distance_to(A.at(row.b))<11: continue
				if zon.blocked(p):
					if bad==0:
						var hits:=root.world_3d.direct_space_state.intersect_shape(zon._body_query,12)
						print("路心挡道 ",row.a," → ",row.b," ",p-A.START," ",hits.map(func(v):return v.collider.get_path()))
					bad+=1
		blocked+=bad
	print("抽查挡道 ",blocked)
	zon.queue_free()
	await process_frame
	await process_frame
	quit(0 if blocked==0 else 1)
