extends SceneTree
const PATH := "res://districts/glass_deep/41_cedarpiazza/module.tscn"
func _initialize() -> void:
	call_deferred("smoke")
func smoke() -> void:
	var packed:=load(PATH) as PackedScene
	if packed==null: quit(2);return
	var module:=packed.instantiate()
	root.add_child(module)
	await physics_frame
	if not ("ready_to_walk" in module and module.ready_to_walk):quit(3);return
	print("41 启动 ",Engine.get_version_info().string," 层叠面 ",module.ground.face_count," 加载批次 ",module.view.active_groups," 网格数 ",module.view.library.objects.size())
	print("出生高度 ",module.floor_height(module.ORIGIN)," 受阻 ",module.blocked(module.ORIGIN)," 锚点 ",module.anchors().size())
	print("快照 ",module.snapshot())
	var failures: Array=module.view.library.failures
	print("网格错误 ",failures)
	module.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)
