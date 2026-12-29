extends SceneTree
const Floor40=preload("res://districts/glass_deep/40_bluecloth/40_ground.gd")
const Store40=preload("res://districts/glass_deep/40_bluecloth/40_objects.gd")
const Market40=preload("res://districts/glass_deep/40_bluecloth/40_market.gd")
const Life40=preload("res://districts/glass_deep/40_bluecloth/40_life.gd")

func _initialize() -> void:
	call_deferred("visit")

func visit() -> void:
	var stage:=Node3D.new()
	root.add_child(stage)
	var store=Store40.new()
	var site=Floor40.new()
	var market=Market40.new()
	var life=Life40.new(store.library)
	site.build(stage,store.material)
	market.build(stage,site,store)
	var fails:=PackedStringArray()
	for name in site.walks:
		var route:PackedVector3Array=site.walks[name]
		var bad:=0
		for j in range(1,route.size()):
			var d:=route[j-1].distance_to(route[j])
			var count:=maxi(1,ceili(d/.29))
			for k in count:
				var p:=route[j-1].lerp(route[j],float(k)/count)
				p.y=site.floor_at(p)
				if not is_finite(p.y) or site.stops(p):
					if bad<2:print("路中障碍 ",name," ",p)
					bad+=1
		if bad>0:fails.append(name+" 通行 "+str(bad))
	var acted:=0
	for stop:Dictionary in life.stops:
		life.state.stage=4 if stop.kind=="rack" else 0
		var ok:=false
		for i in 16:
			var p:Vector3=stop.pos+Vector3(cos(i*PI/8),0,sin(i*PI/8))*1.31
			if site.stops(p):continue
			if life.near(p).has(stop):
				ok=true
				break
		if not ok:fails.append(stop.id+" 无交互面")
		else:acted+=1
	print("40 已实例化 ",store.count_by_key.size()," 种器物，",market.hearts.size()," 盏可控灯，",market.fabrics.size()," 幅伞帘，",market.bodies.size()," 个室内，",acted," 处有交互面")
	fails.append_array(store.ensure_assigned())
	print("40 市街缺陷 ",fails)
	stage.queue_free()
	await process_frame
	quit(0 if fails.is_empty() else 1)
