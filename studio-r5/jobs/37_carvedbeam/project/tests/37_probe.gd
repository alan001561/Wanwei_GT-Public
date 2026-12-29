extends SceneTree

func _initialize() -> void:
	call_deferred("_probe")

func _probe() -> void:
	var scene:=load("res://districts/glass_deep/37_carvedbeam/module.tscn") as PackedScene
	var mod: Node=scene.instantiate()
	if not mod.has_method("floor_height"):
		mod.free()
		quit(1)
		return
	root.add_child(mod)
	await physics_frame
	await physics_frame
	print("37 模块加载  ",mod.anchors().size()," 个锚点  素材 ",mod.fabric.forms.size(),"  页 ",mod.fabric.active.size())
	print("37 入口地坪 ",mod.floor_height(mod.START)," 阻挡 ",mod.blocked(mod.START))
	print("37 快照 ",JSON.stringify(mod.snapshot()))
	var bridge:=Vector3(-4096,-219.6,-12356)
	var prior:float=mod.floor_height(bridge)
	var cache:int=mod.fabric.made
	mod.set_night(1.3)
	mod.set_low_detail(true)
	print("37 高廊 高档 %.9f 低档 %.9f 输入 %.9f 模式 "%[prior,mod.floor_height(bridge),bridge.y],
		mod.low_detail," 材质 ",mod.fabric.surface.get_shader_parameter("simple")," 昼夜 ",mod.night,
		" 页构建 ",cache,"→",mod.fabric.made)
	mod.set_low_detail(false)
	var damage:bool=not mod.fabric.last_error.is_empty() or not mod.fabric.shader_ready or mod.blocked(mod.START)
	mod.queue_free()
	await process_frame
	quit(1 if damage else 0)
