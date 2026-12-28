extends SceneTree
## 轻量定位器。直接跑可移植场景，不依赖演示相机。
const ENTRY = preload("res://districts/glass_deep/20_saffron/module.tscn")
func _initialize() -> void:
	call_deferred("_probe")

func _probe() -> void:
	var t := Time.get_ticks_msec()
	var area = ENTRY.instantiate()
	root.add_child(area)
	print("20_saffron 冷建模块毫秒 ",Time.get_ticks_msec()-t," 几何面 ",area.total_faces," 物理面 ",area.physics_faces," 驻留组 ",area._visual.size()," 数组字节 ",area.cached_bytes)
	await physics_frame
	await physics_frame
	print("地坪 ",area.floor_height(area.ORIGIN)," 标签 ",area.active_tags()," 锚点 ",area.anchors().size()," 引擎内存 ",OS.get_static_memory_usage())
	var missed := 0
	for f in area.sites.values():
		var near = area.site_at(f.stand)
		if near.get("id","")!=f.id or area.blocked(f.stand):
			print("落点异常 ",f.id," 邻近 ",near.get("id","")," 阻挡 ",area.blocked(f.stand)," ",f.stand)
			missed += 1
	for name in area.index.walks:
		var points = area.index.walks[name]
		var before := false
		var errors := 0
		for i in range(1,points.size()):
			var a: Vector3 = area.island(points[i-1])
			var b: Vector3 = area.island(points[i])
			var n := ceili(a.distance_to(b)/.18)
			for j in n+1:
				var p := a.lerp(b,j/float(n))
				var fail: bool = area.blocked(p) or absf(area.floor_height(p)-p.y)>.033
				if fail:
					if not before:
						print("路点异常 ",name," ",p-area.ORIGIN," 高度 ",area.floor_height(p))
					errors += 1
				before = fail
		print(name," 异常数 ",errors)
		missed += errors
	area.queue_free()
	await process_frame
	quit(1 if missed>0 else 0)
