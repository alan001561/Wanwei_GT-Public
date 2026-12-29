extends SceneTree

const Scene=preload("res://demo/28_walk.tscn")
const Survey=preload("28_survey.gd")
const Journey=preload("28_journey.gd")
const House=preload("28_house.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var t:=Time.get_ticks_usec()
	var m0:=OS.get_static_memory_usage()
	var demo=Scene.instantiate()
	demo.dry_run=true
	root.add_child(demo)
	demo.set_physics_process(false)
	var district=demo.zone
	var initial:Dictionary=district.snapshot()
	var tests:=Survey.new(district)
	await physics_frame
	var m1:=OS.get_static_memory_usage()
	print("28 GT-D1.0 · ",Engine.get_version_info().string,"，显示后端 ",DisplayServer.get_name())
	tests.contract()
	await tests.sections(self)
	tests.walk_network()
	var journey:=Journey.new()
	journey.run(demo)
	tests.check(tests.complete and tests.passed_ports==4 and tests.closed_loops==6,"路测完整")
	tests.check(district.recipe.phase==11 and district.recipe.homecoming and journey.actions.size()==10,"第一炉归门")
	district.restore(initial)
	var house:=House.new(demo)
	await house.run(self)
	tests.check(house.done,"穿门上楼完整")
	var count:=tests.checks+journey.checks+house.checks
	var failures:=tests.errors.size()+journey.errors.size()+house.errors.size()
	var end:=OS.get_static_memory_usage()
	print("28 引擎静态内存字节 · 建场前 ",m0,"，建场后 ",m1,"，实走采样最大 ",tests.peak,"，流程后 ",end,"，进程统计峰值 ",OS.get_static_memory_peak_usage())
	print("28 无窗口校验耗时 %.3f 秒。非真绘、非设备帧率。"%((Time.get_ticks_usec()-t)/1000000.))
	demo.free()
	await process_frame
	print("28 总验 ",("通过" if failures==0 else "失败")," · 断言 ",count,"，失败 ",failures)
	quit(0 if failures==0 else 1)
