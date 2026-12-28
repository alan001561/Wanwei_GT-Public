extends SceneTree
## 静止测量，专查实走途中暴露的地面碰撞。所有射线均不计入玩家里程。
const R=preload("24_routes.gd")
const Area=preload("res://districts/glass_deep/24_fanwood/module.tscn")
const EAST:=Vector3(5918.765,-295.1913,189.519)
const SOUTH:=Vector3(4094.6079101563,-264.2719116211,734.7885131836)
var max_diff:=0.

func _initialize() -> void:
	call_deferred("_inspect")

func _cast(p:Vector3) -> Dictionary:
	var q:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.68,p-Vector3.UP*.68,1)
	q.hit_back_faces=true
	return root.world_3d.direct_space_state.intersect_ray(q)

func _check_faces(zone:Node3D) -> bool:
	# 比较实际挂入碰撞体的顶点与 floor_height 使用的原三角表。每个索引须恰好出现一次。
	var land:R.Geo=zone.land
	var seen:=PackedByteArray()
	seen.resize(land.faces.size())
	var worst:=0.
	var count:=0
	var host:=zone.get_node("24_分层足下")
	for part:Dictionary in land.collision_ranges:
		var anchor:=host.get_node_or_null("24_路床_"+part.name)
		if anchor==null or anchor.get_child_count()!=1: return false
		var body:=anchor.get_child(0) as StaticBody3D
		if body==null or body.collision_layer!=1 or body.get_child_count()!=1: return false
		var shape:=body.get_child(0) as CollisionShape3D
		if shape==null or not shape.shape is ConcavePolygonShape3D: return false
		var actual:PackedVector3Array=shape.shape.get_faces()
		var next:=0
		for span:Vector2i in part.ranges:
			if span.x%3!=0 or span.y%3!=0 or span.y>seen.size(): return false
			for index in range(span.x,span.y):
				if next>=actual.size() or seen[index]!=0: return false
				var p:=zone.to_local(shape.to_global(actual[next]))
				worst=maxf(worst,p.distance_to(land.faces[index]))
				seen[index]=1
				count+=1
				next+=1
		if next!=actual.size(): return false
	print("实体三角表  原始 ",land.faces.size()/3,"  碰撞 ",count/3,"  独立碰撞体 ",land.collision_ranges.size(),
		"  顶点最大偏差 %.8f 米  未分配索引 "%worst,seen.count(0))
	return count==land.faces.size() and worst<=.0001

func _other_contacts(land:R.Geo,walked:Dictionary,centers:Dictionary) -> bool:
	# 物理面分组也牵连了同区另外七条支路，只检查它们的原有地面，不向四口里程加数。
	var count:=0
	var gaps:=0
	for name:String in R.A.NODES:
		for d:Vector3 in [Vector3.ZERO,Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
			if centers.has(name) and d==Vector3.ZERO: continue
			var p:=R.A.at(name)+d*.001
			var h:=_cast(p)
			count+=1
			if h.is_empty() or absf(h.position.y-p.y)>.015: gaps+=1
	for r:Dictionary in land.roads:
		if walked.has(r.id): continue
		for j in r.p.size():
			for shift in [-.001,0.,.001]:
				var p:Vector3=r.p[j]+r.d[j]*shift
				p.y=land.height(p)
				var h:=_cast(p)
				count+=1
				if h.is_empty() or not is_finite(p.y) or absf(h.position.y-p.y)>.015: gaps+=1
	print("额外静态复核  其余支路 ",land.roads.size()-walked.size()," 与平台近邻合计 ",count,"  落空或高度异常 ",gaps)
	return gaps==0

func _pad_contacts() -> bool:
	# 走回房心时可能只差一个单精度步长，覆盖真正失败的足点及各屋、各平台同类位置。
	var probes:=0
	var missing:Dictionary={}
	for id:String in R.A.NODES:
		var c:=R.A.at(id)
		for x in range(-3,4):
			for z in range(-16,17):
				var p:=c+Vector3(x/2048.,0,z*maxf(1.,pow(2.,floorf(log(maxf(1.,absf(c.z)))/log(2.))))/8388608.)
				var hit:=_cast(p)
				probes+=1
				if hit.is_empty() or absf(hit.position.y-p.y)>.015:
					missing[id]=int(missing.get(id,0))+1
	var mill:=_cast(Vector3(4005.,-223.,-105.9999923706))
	print("磨坊旧失测点  命中 ",not mill.is_empty(),"  全部平台中心细查 ",probes,"  落空或异常 ",missing)
	return not mill.is_empty() and missing.is_empty()

func _road_contacts(land:R.Geo) -> bool:
	# 保留南路返程实走的原脚点和光线长度。再沿所有路心取样，检验共边。
	var exact:=_cast(SOUTH)
	var misses:=0
	var worst:=0.
	var cases:=0
	for x in range(-12,13):
		for z in range(-24,25):
			var p:=SOUTH+Vector3(x/4096.,0,z/16384.)
			p.y=land.height(p)
			var hit:=_cast(p)
			cases+=1
			if hit.is_empty() or not is_finite(p.y):
				misses+=1
			else:
				worst=maxf(worst,absf(p.y-hit.position.y))
	print("南线返程旧失测点  %.10f %.10f %.10f  命中 "%[SOUTH.x,SOUTH.y,SOUTH.z],not exact.is_empty(),
		"  微区射线 ",cases,"  落空 ",misses,"  最大高差 %.8f 米"%worst)
	var reach:=not exact.is_empty() and misses==0 and worst<.015
	cases=0
	misses=0
	var failed:Dictionary={}
	var height_delta:=0.
	var wrong:=0
	for r:Dictionary in land.roads:
		for j in r.p.size()-1:
			var steps:=maxi(4,ceili(r.p[j].distance_to(r.p[j+1])/.125))
			for k in steps:
				var p:Vector3=r.p[j].lerp(r.p[j+1],(k+.5)/steps)
				var h:=_cast(p)
				cases+=1
				if h.is_empty():
					misses+=1
					failed[r.id]=int(failed.get(r.id,0))+1
					if misses<=5: print("路心共边落空  路号 ",r.id,"  折线 ",j,"  %.10f %.10f %.10f"%[p.x,p.y,p.z])
				else:
					worst=maxf(worst,absf(p.y-h.position.y))
					var y:=land.height(p)
					if not is_finite(y) or absf(y-h.position.y)>.001: wrong+=1
					height_delta=maxf(height_delta,absf(y-h.position.y))
	print("全网路心静态射线  路床 ",land.roads.size(),"  采样间距不超过 0.125 米  射线 ",cases,
		"  落空 ",misses,"  逐路 ",failed,"  相对折线最大高差 %.8f 米"%worst,
		"  相对取高最大差 %.8f 米"%height_delta,"  超出一毫米 ",wrong,"  不计里程")
	return reach and misses==0 and wrong==0 and worst<.015

func _toggle_gates(zone:Node3D) -> bool:
	# 只查本侧距边 9.5 至 11 米的实体与触发。此处没有创建或移动玩家。
	for id:String in R.GATES:
		var normal:Vector3=R.GATES[id][1]
		var end:=R.A.end_of_trip(id)
		var approach:=end-normal*.8
		var inside:=end+normal*.5
		if not R.A.owns(inside) or not R.A.owns(approach): return false
		var evidence:=PackedStringArray()
		for phase in 3:
			var opened:=phase==1
			if phase>0: zone.set_gate_open(id,opened)
			await physics_frame
			await physics_frame
			var q:=PhysicsRayQueryParameters3D.create(end-normal+Vector3.UP*1.1,inside+Vector3.UP*1.1,4)
			q.hit_back_faces=true
			var hit:=root.world_3d.direct_space_state.intersect_ray(q)
			var expected:="" if opened else id
			if zone.gate_state.get(id)!=opened or hit.is_empty()!=opened: return false
			if not opened and hit.collider!=zone.craft.gate_nodes[id][1]: return false
			if zone.stop_gate(end)!=expected or zone.near(approach)!=expected or zone.stop_gate(approach,1.)!=expected: return false
			if zone.blocked(inside)==opened or zone.blocked(approach) or not zone.stop_gate(approach).is_empty(): return false
			if absf(zone.floor_height(inside)-end.y)>.003 or zone.gate_state.values().count(true)!=int(opened): return false
			evidence.append("解除" if opened else "封闭")
		print("本侧静态开闭  ",id,"  "," → ".join(evidence),"  界帘碰撞、止步、提示、地坪一致")
	return true

func _inspect() -> void:
	if DisplayServer.get_name()!="headless":
		quit(2)
		return
	var zone:=Area.instantiate()
	root.add_child(zone)
	await physics_frame
	await physics_frame
	var exact:=_check_faces(zone)
	if not exact:
		printerr("失败  地面碰撞分配或三角形位置异常")
		quit(1)
		return
	var visited:Dictionary={}
	var hits:=0
	var gaps:=0
	var sample_count:=0
	var tiles:=0
	var at_tiles:=0
	var ends:=0
	var end_gaps:=0
	var junctions:Dictionary={}
	print("碰撞复核  东线失测点附近  岛内米 ",EAST)
	var road:Dictionary=zone.land.roads[zone.land.link_id("e3","D24_25")]
	for i in range(11,15):
		print("路心点  ",i,"  ",road.p[i],"  与失测点相距 %.6f 米"%EAST.distance_to(road.p[i]))
	for delta in [-.01,-.001,0.,.001,.01]:
		var p:Vector3=EAST+road.d[12]*delta
		var h:=_cast(p)
		print("邻域  %.4f 米  "%delta,p,"  三角面 ",zone.floor_height(p),"  射线 ",
			"落空" if h.is_empty() else str(h.position)+"  "+str(zone.get_path_to(h.collider)))
	var micro:=0
	for x in range(-2,3):
		for z in range(-32,33):
			var p:=EAST+Vector3(x/2048.,0,z/65536.)
			p.y=zone.floor_height(p)
			if _cast(p).is_empty():
				micro+=1
				if micro<=5: print("东线细查落空  %.10f %.10f %.10f"%[p.x,p.y,p.z])
	print("东线细查  325 个相邻单精度坐标  落空 ",micro)
	for g:String in R.PATHS:
		var path:Array=R.PATHS[g]
		for id:String in path:
			if not R.GATES.has(id): junctions[id]=true
		for section in path.size()-1:
			var id:int=zone.land.link_id(path[section],path[section+1])
			if visited.has(id): continue
			visited[id]=true
			var r:Dictionary=zone.land.roads[id]
			for j in r.p.size():
				# len 为单精度，末点与双精度弧长可能差几个万分之一米。
				if r.len[j]>R.usable(r)+.0001: continue
				var v:Vector3=r.p[j]
				var on_pad:bool=j==0 or j==r.p.size()-1
				if on_pad: ends+=1
				var change:=not on_pad and R.Geo.flat(r.p[j-1]/R.Geo.PAGE).floor()!=R.Geo.flat(v/R.Geo.PAGE).floor()
				if change: tiles+=1
				for shift in [-.001,0.,.001]:
					var p:Vector3=v+r.d[j]*shift
					var h:=_cast(p)
					sample_count+=1
					if h.is_empty():
						if gaps<5: print("射线落空  ",id,"  ",j,"  ",p,"  分页 ",change,"  偏移 ",shift)
						gaps+=1
						if change: at_tiles+=1
						if on_pad: end_gaps+=1
					else:
						hits+=1
						max_diff=maxf(max_diff,absf(zone.floor_height(p)-h.position.y))
	print("静态射线汇总  路段 ",visited.size(),"  内部折点 ",sample_count/3-ends,"  分页处 ",tiles,"  平台接口 ",ends,
		"  射线 ",sample_count,"  命中 ",hits,"  落空 ",gaps,"  其中分页处 ",at_tiles,"  其中平台接口 ",end_gaps,
		"  最大高差 %.6f 米"%max_diff)
	var missing:=PackedStringArray()
	for name:String in junctions:
		var p:=R.A.at(name)
		var h:=_cast(p)
		if h.is_empty() or absf(h.position.y-p.y)>.015: missing.append(name)
	print("平台中心  ",junctions.size(),"  落空或高度异常 ",missing)
	var ok:=gaps==0 and micro==0 and missing.is_empty() and max_diff<.015 and visited.size()==24 and ends==44 and not _cast(EAST).is_empty()
	ok=_other_contacts(zone.land,visited,junctions) and ok
	ok=_pad_contacts() and ok
	ok=_road_contacts(zone.land) and ok
	if not await _toggle_gates(zone):
		printerr("失败  本侧界帘开闭契约异常")
		ok=false
	zone.queue_free()
	await process_frame
	await process_frame
	if ok: print("24_fanwood 地面射线通过")
	quit(0 if ok else 1)
