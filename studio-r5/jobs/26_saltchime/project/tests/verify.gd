extends SceneTree
## 本组独立无窗口验收。默认执行所有非渲染项目。出现任何断言错误返回非零。
const Scene = preload("res://districts/glass_deep/26_saltchime/module.tscn")
const Kitchen = preload("res://tests/26_kitchen.gd")
const Route = preload("res://tests/26_route.gd")
const Contract = preload("res://tests/26_contract.gd")
const Facilities = preload("res://tests/26_facilities.gd")
const GuestCheck = preload("res://tests/26_guest_check.gd")
const Contents = preload("res://tests/26_contents.gd")
const Compass = preload("res://tests/26_compass.gd")
const Archive = preload("res://tests/26_archive.gd")
var failures := []
var flags:=OS.get_cmdline_user_args()

func _init() -> void:
	call_deferred("run")

func run() -> void:
	var start:=Time.get_ticks_usec()
	var memory:=OS.get_static_memory_usage()
	var module:=Scene.instantiate()
	root.add_child(module)
	module.set_process(false)
	await physics_frame
	await physics_frame
	if not module.get("loaded"):
		printerr("模块未就绪")
		quit(2)
		return
	print("26_saltchime · GT-D1.0 · ",Engine.get_version_info().string," · ",DisplayServer.get_name())
	print("加载含两帧等待 ",(Time.get_ticks_usec()-start)/1000.," ms · 实例化内存增量 ",OS.get_static_memory_usage()-memory," 字节")
	print("母件 ",module.art.defs.size()," · 放置 ",module.art.objects.size()," · 入口活跃 ",module.art.active.size()," · 行走与挡面三角 ",module.art.terrain.collision_count)
	failures.append_array(Kitchen.new().run())
	var spec:=Contract.new()
	failures.append_array(await spec.run(module))
	failures.append_array(Archive.new().run(module))
	var walk:=Route.new()
	walk.start(root,module)
	await physics_frame
	walk.short_route()
	failures.append_array(walk.notes)
	walk.walker.queue_free()
	module.restore(module.workshop.fresh())
	await physics_frame
	var facility:=Facilities.new()
	failures.append_array(await facility.run(root,module))
	var catalog:=Contents.new()
	failures.append_array(await catalog.run(module))
	var compass:=Compass.new()
	failures.append_array(await compass.run(root,module,not "--short" in flags))
	if not "--short" in flags:
		var trek:=Route.new()
		trek.start(root,module)
		await physics_frame
		await trek.long_routes(true)
		failures.append_array(trek.notes)
		trek.walker.queue_free()
	module.queue_free()
	await process_frame
	await process_frame
	var guest:=GuestCheck.new()
	failures.append_array(await guest.run(root))
	print("本进程静态内存峰值 ",OS.get_static_memory_peak_usage()," 字节 · 总耗时 ",snappedf((Time.get_ticks_usec()-start)/1000000.,.001)," s")
	print("26_saltchime 结束 · 失败 ",failures.size()," · ",("短测" if "--short" in flags else "全量无窗口"))
	quit(0 if failures.is_empty() else 1)
