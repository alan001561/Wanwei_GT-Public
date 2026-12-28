extends SceneTree

const Root := "res://districts/glass_deep/16_cloudwell/"

func _initialize() -> void:
	var path := ProjectSettings.globalize_path("res://").path_join("../.local16/16_work.bin").simplify_path()
	var file := FileAccess.open(path, FileAccess.READ)
	if not file:
		printerr("请先从本组工作根运行 node sources/16_build.mjs")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Root+"models"))
	var desc: Array = JSON.parse_string(file.get_buffer(file.get_32()).get_string_from_utf8())
	var count := 0
	for item in desc:
		var mesh := ArrayMesh.new()
		mesh.resource_name = "16_" + item.name
		for s in item.surfaces:
			var n := int(s[1])
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = file.get_buffer(12*n).to_vector3_array()
			arrays[Mesh.ARRAY_NORMAL] = file.get_buffer(12*n).to_vector3_array()
			arrays[Mesh.ARRAY_TEX_UV] = file.get_buffer(8*n).to_vector2_array()
			arrays[Mesh.ARRAY_COLOR] = file.get_buffer(16*n).to_color_array()
			arrays[Mesh.ARRAY_INDEX] = file.get_buffer(4*int(s[2])).to_int32_array()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			mesh.surface_set_name(mesh.get_surface_count()-1,s[0])
		var output := Root+"models/16_"+str(item.name)+".res"
		if ResourceSaver.save(mesh, output, ResourceSaver.FLAG_COMPRESS) != OK:
			printerr("写入失败 ", output)
			quit(1)
			return
		var check := ResourceLoader.load(output,"ArrayMesh",ResourceLoader.CACHE_MODE_IGNORE) as ArrayMesh
		if not check or check.get_surface_count() != item.surfaces.size() or check.get_faces().size() != int(item.faces)*3:
			printerr("面数回读失败 ", item.name)
			quit(1)
			return
		count += int(item.faces)
	print("网格资源写入并逐件回读 · ",desc.size()," 件，",count," 面，缓存读至末尾 ",file.get_position()==file.get_length())
	var end := file.get_position()==file.get_length()
	file.close()
	quit(0 if end and pack_audio() else 1)

func pack_audio() -> bool:
	var src := ProjectSettings.globalize_path("res://").path_join("../.local16/16_music.bin").simplify_path()
	var file := FileAccess.open(src,FileAccess.READ)
	if not file:
		return false
	var directory := Root+"audio/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
	var desc: Dictionary = JSON.parse_string(file.get_buffer(file.get_32()).get_string_from_utf8())
	for name in desc:
		var data: Dictionary = desc[name]
		var clip := AudioStreamWAV.new()
		clip.format = AudioStreamWAV.FORMAT_16_BITS
		clip.stereo = false
		clip.mix_rate = int(data.hz)
		clip.data = file.get_buffer(int(data.samples)*2)
		if data.loop:
			clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
			clip.loop_begin = 0
			clip.loop_end = int(data.samples)
		clip.resource_name = "16_"+name
		var output := directory+"16_"+str(name)+".res"
		if ResourceSaver.save(clip,output,ResourceSaver.FLAG_COMPRESS)!=OK:
			return false
		var restored := ResourceLoader.load(output,"AudioStreamWAV",ResourceLoader.CACHE_MODE_IGNORE) as AudioStreamWAV
		if not restored or restored.data!=clip.data:
			return false
	print("原始单声道音频逐样本回读 · ",desc.size()," 项")
	return file.get_position()==file.get_length()
