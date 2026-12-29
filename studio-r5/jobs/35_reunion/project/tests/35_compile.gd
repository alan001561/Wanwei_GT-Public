extends SceneTree

## 仅在重制母件时执行。输入留在项目之外，发布时只载入压缩资源。
const DEST := "res://districts/glass_deep/35_reunion/mesh/"

func _initialize() -> void:
	var src := ProjectSettings.globalize_path("res://").path_join("../.sandbox/models").simplify_path()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DEST))
	var paths := DirAccess.get_files_at(src)
	var totals := Vector3i.ZERO
	var manifest: Array = JSON.parse_string(FileAccess.get_file_as_string(src.path_join("35_build.json")))
	for item: Dictionary in manifest:
		var stem: String = item.name
		if not stem.begins_with("35_") or not paths.has(stem + ".m35"):
			printerr("缺少母件 ",stem)
			quit(2)
			return
		var f := FileAccess.open(src.path_join(stem + ".m35"), FileAccess.READ)
		assert(f.get_buffer(4).get_string_from_ascii() == "M35A")
		var n := f.get_32()
		var ni := f.get_32()
		var ve := _vec3(f,n)
		var no := _vec3(f,n)
		var uv := _vec2(f,n)
		var tags := _vec2(f,n)
		var raw := f.get_buffer(n * 16).to_float32_array()
		var colors := PackedColorArray()
		colors.resize(n)
		for i in n:
			colors[i] = Color(raw[i*4],raw[i*4+1],raw[i*4+2],1.0)
		var idx := f.get_buffer(ni * 4).to_int32_array()
		assert(f.get_position() == f.get_length() and ni % 3 == 0)
		f.close()
		for i in range(0,ni,3):
			var b := idx[i+1]
			idx[i+1] = idx[i+2]
			idx[i+2] = b
		var a: Array = []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = ve
		a[Mesh.ARRAY_NORMAL] = no
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_TEX_UV2] = tags
		a[Mesh.ARRAY_COLOR] = colors
		a[Mesh.ARRAY_INDEX] = idx
		var model := ArrayMesh.new()
		model.resource_name = stem
		model.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
		if stem.ends_with("_deck"):
			model.surface_set_name(0,"deep_slate_01")
			model.set_meta("material_id","deep_slate_01")
		assert(model.get_surface_count() == 1)
		var err := ResourceSaver.save(model, DEST + stem + ".res",ResourceSaver.FLAG_COMPRESS)
		if err != OK:
			printerr("资源保存失败 ",stem," ",error_string(err))
			quit(3)
			return
		totals += Vector3i(1,n,ni/3)
	print("35 编译完成　母件与地形分件 ",totals.x,"　顶点 ",totals.y,"　面 ",totals.z)
	quit(0)

func _vec3(f: FileAccess,n: int) -> PackedVector3Array:
	var src := f.get_buffer(n*12).to_float32_array()
	var out := PackedVector3Array()
	out.resize(n)
	for i in n:
		out[i] = Vector3(src[i*3],src[i*3+1],src[i*3+2])
	return out

func _vec2(f: FileAccess,n: int) -> PackedVector2Array:
	var src := f.get_buffer(n*8).to_float32_array()
	var out := PackedVector2Array()
	out.resize(n)
	for i in n:
		out[i] = Vector2(src[i*2],src[i*2+1])
	return out
