extends SceneTree

# 默认只测物理视线与导出机位。真绘仅由总装在已获排期的图形环境显式调用。
const Demo = preload("demo.gd")
var demo: Demo

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var shoot := OS.get_cmdline_user_args().has("render-approved")
	if shoot and DisplayServer.get_name()=="headless":
		push_error("无窗口自测不能当作真实画面。")
		quit(1)
		return
	demo = load("res://main.tscn").instantiate()
	root.add_child(demo)
	demo._status_label.get_parent().visible = false
	await physics_frame
	await physics_frame
	var records := []
	var folder := ProjectSettings.globalize_path("res://../build/r5/").simplify_path()
	DirAccess.make_dir_recursive_absolute(folder)
	var blocked := 0
	for i in demo._views.size():
		var view: Dictionary = demo._views[i]
		var eye: Vector3 = view.camera
		var target: Vector3 = view.target
		var query := PhysicsRayQueryParameters3D.create(eye,eye.lerp(target,0.96))
		var hit := root.world_3d.direct_space_state.intersect_ray(query)
		var above := eye.y-float(demo._module.floor_height(eye))
		if above<0.2 or not hit.is_empty():
			print("需核机位 ",view.name," 脚下差 ",above," 遮挡 ",hit.get("position"))
			blocked += 1
		records.append({"id":i+1,"name":view.name,"eye":[eye.x,eye.y,eye.z],
			"target":[target.x,target.y,target.z],"fov":demo._camera.fov,"height_above_floor":above})
		for state in [[false,false,false],[true,false,true],[true,true,false],[false,true,true]]:
			demo._night_enabled = state[0]
			demo._low_detail = state[1]
			demo._module.set_low_detail(state[1])
			demo._module.set_gate(state[2])
			demo._light()
			demo._set_view(i)
			if shoot:
				for j in 30:
					await process_frame
				await RenderingServer.frame_post_draw
				var image := root.get_texture().get_image()
				var label := "v%02d_n%d_low%d_gate%d.png"%[i+1,int(state[0]),int(state[1]),int(state[2])]
				if image==null or image.is_empty() or image.save_png(folder.path_join(label))!=OK:
					push_error("无法保存真实画面 "+label)
					quit(1)
					return
	var file := FileAccess.open(folder.path_join("views.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(records,"\t"))
	file.close()
	print("机位 ",records.size()," × 4 组切换；碰撞视线异常 ",blocked,"；真绘 ",shoot)
	if blocked>0:
		quit(1)
		return
	print("06 机位检查完成")
	quit()
