extends SceneTree
## 只从本组可编辑母件的中间流生成原生资源。运行游戏和移植场景都不需要此脚本。

const ROOT := "res://districts/glass_deep/31_jadefalls/"
const Archive := preload("res://districts/glass_deep/31_jadefalls/31_archive.gd")

func _initialize() -> void:
	var home := ProjectSettings.globalize_path("res://").trim_suffix("/").get_base_dir()
	var file := FileAccess.open(home.path_join("_local/31_district.jdm"), FileAccess.READ)
	if not file:
		printerr("缺少制图流，需先从本组来源执行地貌工序。")
		quit(2)
		return
	var meta: Dictionary = JSON.parse_string(blob(file).get_string_from_utf8())
	var pack := Archive.new()
	var triangles := 0
	var models: Dictionary = {}
	var shaders: Dictionary = {}
	for rule in meta.mesh_list:
		var name: String = rule[0]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vectors(blob(file))
		arrays[Mesh.ARRAY_NORMAL] = vectors(blob(file))
		arrays[Mesh.ARRAY_TEX_UV] = texcoords(blob(file))
		var bytes := blob(file)
		var colors := PackedColorArray()
		colors.resize(bytes.size() >> 2)
		for i in colors.size():
			colors[i] = Color8(bytes[4*i],bytes[4*i+1],bytes[4*i+2],bytes[4*i+3])
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = blob(file).to_int32_array()
		var mesh := ArrayMesh.new()
		mesh.resource_name = "31_" + name
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		if mesh.get_surface_count()!=1 or mesh.get_aabb().size.length() <= 0.0:
			printerr("模型无法编入 ",name)
			quit(3)
			return
		models[name] = mesh
		shaders[name] = rule[1]
		triangles += arrays[Mesh.ARRAY_INDEX].size()/3
	pack.models=models
	pack.shaders=shaders
	for key in meta.blocks:
		var faces := vectors(blob(file))
		if key == "floor":
			pack.floor_faces=faces
		else:
			pack.cliff_faces=faces
	if file.get_position()!=file.get_length():
		printerr("中间流尾部长度不符。")
		quit(4)
		return
	file.close()
	meta.erase("mesh_list")
	meta.erase("blocks")
	pack.atlas=meta
	var clips: Dictionary = {}
	var wave_root := home.path_join("sources/audio/wav")
	if DirAccess.dir_exists_absolute(wave_root):
		for name in DirAccess.get_files_at(wave_root):
			if not name.ends_with(".wav"):
				continue
			var track := AudioStreamWAV.load_from_buffer(FileAccess.get_file_as_bytes(wave_root.path_join(name)))
			if not track:
				printerr("波形载入失败 ",name)
				quit(5)
				return
			track.resource_name=name.get_basename()
			if name.contains("_loop"):
				track.loop_mode=AudioStreamWAV.LOOP_FORWARD
				track.loop_begin=0
				track.loop_end=track.data.size()/(4 if track.stereo else 2)
			clips[name.get_basename().trim_prefix("31_")]=track
	pack.clips=clips
	var error := ResourceSaver.save(pack,ROOT+"art/31_district.res",ResourceSaver.FLAG_COMPRESS)
	print("31 编译 | 母网格 ",models.size()," | 三角形 ",triangles," | 声音 ",clips.size()," | ",error_string(error))
	quit(error)

func blob(f: FileAccess) -> PackedByteArray:
	var n := f.get_32()
	return f.get_buffer(n)

func vectors(bytes: PackedByteArray) -> PackedVector3Array:
	var a := bytes.to_float32_array()
	var out := PackedVector3Array()
	out.resize(a.size()/3)
	for i in out.size():
		out[i]=Vector3(a[3*i],a[3*i+1],a[3*i+2])
	return out

func texcoords(bytes: PackedByteArray) -> PackedVector2Array:
	var a := bytes.to_float32_array()
	var out := PackedVector2Array()
	out.resize(a.size()/2)
	for i in out.size():
		out[i]=Vector2(a[2*i],a[2*i+1])
	return out
