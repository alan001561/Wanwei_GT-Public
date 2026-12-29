extends SceneTree

const Gallery=preload("res://districts/glass_deep/28_oldoven/forms/28_gallery.gd")
func _initialize() -> void:
	var bank=Gallery.new()
	var num := 0
	var tri := 0
	for file in DirAccess.get_files_at(Gallery.BANK):
		if file.ends_with(".m28"):
			var key := file.trim_prefix("28_").trim_suffix(".m28")
			var mesh=bank.get_form(key)
			if not mesh or mesh.get_surface_count()!=1 or mesh.surface_get_material(0)!=bank.material:
				printerr("28 母件读取失败 "+file)
				quit(1)
				return
			tri+=mesh.surface_get_array_index_len(0)/3
			num+=1
	print("28 无窗口读取 %d 网格 / %d 三角面" % [num,tri])
	quit(0 if num>=69 else 1)
