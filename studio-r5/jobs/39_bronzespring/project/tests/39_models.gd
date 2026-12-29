extends SceneTree

const Library=preload("res://districts/glass_deep/39_bronzespring/39_library.gd")
func _initialize() -> void:
	var lib=Library.new()
	var names:=DirAccess.get_files_at(Library.ROOT+"art/")
	var count:=0
	var variants:=0
	var failures:=0
	for path in names:
		if not path.ends_with(".39mesh") or path.ends_with("_low.39mesh"):continue
		var key:=path.trim_prefix("39_").trim_suffix(".39mesh")
		for low in [false,true]:
			var model:ArrayMesh=lib.mesh(key,low)
			var data:Dictionary=lib.info(key+("_low" if low else ""))
			var actual:=model.get_aabb().size
			var size:=Vector3(data.size[0],data.size[1],data.size[2])
			if actual.distance_to(size)>.0002 or model.get_surface_count()!=data.slots.size():
				print("尺寸或材质组不符 ",key," 期望 ",size," 实际 ",actual)
				failures+=1
			for i in range(model.get_surface_count()):
				if model.surface_get_material(i)==null:failures+=1
			variants+=1
		count+=1
	print("Godot 运行网格回读，原件 %d，高低档 %d，材质 %d，纹理组 %d，失败 %d"%[count,variants,lib.surfaces.size(),lib.textures.size(),failures])
	quit(0 if failures==0 and count>=49 else 1)
