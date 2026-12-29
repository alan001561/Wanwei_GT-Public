extends SceneTree
const Atlas=preload("res://districts/glass_deep/30_honeyreef/play/30_atlas.gd")
const Ground=preload("res://districts/glass_deep/30_honeyreef/play/30_ground.gd")

func _initialize() -> void:
	call_deferred("do_test")

func do_test() -> void:
	var r:=Node3D.new()
	root.add_child(r)
	var atlas:=Atlas.new()
	atlas.start(r)
	atlas.focus(Vector3.ZERO)
	print("已载几何 ",atlas.cache.size(),"/",atlas.stock.size()," 分区 ",atlas.active.size()," / ",atlas.groups.size())
	var bad:=0
	for name in atlas.stock:
		var m:=atlas.mesh(name)
		if m.get_surface_count()!=1 or m.surface_get_material(0)==null or m.get_aabb().size.length()<=0: bad+=1
	var ground:=Ground.new()
	ground.build(r)
	for key in ground.open:
		var issue:=ground.gate_profile(key)
		if issue!="":
			printerr(issue)
			bad+=1
	for h in [0,-14]:
		var sample:=Vector3(-126,h,0)
		print("交叉层 ",sample," → ",ground.height(sample))
		if ground.height(sample)!=h: bad+=1
	for route in atlas.country.routes:
		for a in route.p:
			var p:=Atlas.vec(a)
			if absf(ground.height(p)-p.y)>.003:
				if bad<8: printerr(route.label," 路心 ",p," 采到 ",ground.height(p))
				bad+=1
	atlas.dispose()
	r.queue_free()
	await process_frame
	print("曲面与路心失败数 ",bad)
	quit(1 if bad else 0)
