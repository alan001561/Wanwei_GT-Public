extends SceneTree

const Entry=preload("res://districts/glass_deep/39_bronzespring/module.tscn")
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var art:=Entry.instantiate()
	root.add_child(art)
	await physics_frame
	await physics_frame
	var errors:=0
	if art.assembled:
		print("运行件 %d，九鼎 %d，汤院 %d，灶 %d，餐具 %d，故事 %d，锚点 %d，实体障碍 %d"%[art.library.unique_instantiated.size(),art.palace.dings.size(),art.palace.halls.size(),art.palace.cookers.size(),art.palace.vessels.size(),art.palace.story_lights.size(),art.anchors().size(),art.topology.obstacles.size()])
		for k in art.palace.options:
			var p:Vector3=art.palace.options[k].position
			art.set_focus(p)
			if art.nearby()!=k:
				print("交互目标有歧义 ",k," 读到 ",art.nearby())
				errors+=1
		for command in ["mix","flow","shelf","pour","cook0","cook1","cook2","cook3","cook4","cook5","cook6","cook7","cook8","seat"]:
			art.set_focus(art.palace.options[command].position)
			if not art.interact():errors+=1
			for j in 33:art.run_moment(.1)
		print("业务单测 注水 %.1f，九味 %d，交付 %d，异常 %d"%[art.kitchen.state.water_ml,art.kitchen.taste_count(),art.kitchen.state.servings,errors])
		if art.kitchen.state.servings!=1:errors+=1
	else:errors+=1
	art.free()
	quit(1 if errors else 0)
