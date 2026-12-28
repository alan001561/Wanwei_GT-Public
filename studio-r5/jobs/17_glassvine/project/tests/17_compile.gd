extends SceneTree

# 将母件编译成原生 ArrayMesh。正式运行不读临时目录。
const AREA = "res://districts/glass_deep/17_glassvine/"
const RAW = "res://.17_build/"

func _initialize() -> void:
	var records = JSON.parse_string(FileAccess.get_file_as_string(RAW + "index.json"))
	if not records is Array:
		push_error("未找到临时母件索引，请先在制作根构建。")
		quit(1)
		return
	var ok := true
	for record in records:
		ok = _make_mesh(record) and ok
	print("原生网格编译与回读 ", records.size(), "　", "通过" if ok else "失败")
	var audio = JSON.parse_string(FileAccess.get_file_as_string(RAW+"audio.json"))
	if not audio is Array:
		quit(1)
		return
	for record in audio:
		ok = _make_sound(record) and ok
	print("原生音频编译与回读 ",audio.size(),"　","通过" if ok else "失败")
	quit(0 if ok else 1)

func _make_sound(rec:Dictionary) -> bool:
	var output:=AudioStreamWAV.new()
	output.resource_name="17_"+str(rec.key)
	output.format=AudioStreamWAV.FORMAT_16_BITS
	output.mix_rate=int(rec.rate)
	output.stereo=false
	output.data=FileAccess.get_file_as_bytes(RAW+output.resource_name+".pcm")
	if output.data.size()!=int(rec.samples)*2:return false
	if rec.loop:
		output.loop_mode=AudioStreamWAV.LOOP_FORWARD
		output.loop_begin=0
		output.loop_end=int(rec.samples)
	var path:=AREA+"sound/"+output.resource_name+".res"
	if ResourceSaver.save(output,path,ResourceSaver.FLAG_COMPRESS)!=OK:return false
	var check=ResourceLoader.load(path,"AudioStreamWAV",ResourceLoader.CACHE_MODE_IGNORE)
	return check is AudioStreamWAV and check.data==output.data and check.loop_end==output.loop_end

func _make_mesh(rec:Dictionary) -> bool:
	var name17:String = "17_" + str(rec.key)
	var file := FileAccess.open(RAW + name17 + ".bin", FileAccess.READ)
	if file == null:
		push_error("母件缺失 " + name17)
		return false
	var v := file.get_32()
	var f := file.get_32()
	if v != int(rec.verts) or f != int(rec.faces):
		push_error("顶点数或面数不符 " + name17)
		return false
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = file.get_buffer(12*v).to_vector3_array()
	data[Mesh.ARRAY_NORMAL] = file.get_buffer(12*v).to_vector3_array()
	data[Mesh.ARRAY_TEX_UV] = file.get_buffer(8*v).to_vector2_array()
	data[Mesh.ARRAY_TEX_UV2] = file.get_buffer(8*v).to_vector2_array()
	data[Mesh.ARRAY_COLOR] = file.get_buffer(16*v).to_color_array()
	data[Mesh.ARRAY_INDEX] = file.get_buffer(12*f).to_int32_array()
	if file.get_position()!=file.get_length():
		push_error("母件尾部不完整 " + name17)
		return false
	file.close()
	var mesh := ArrayMesh.new()
	mesh.resource_name = name17
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	var path := AREA + "assets/" + name17 + ".res"
	if ResourceSaver.save(mesh,path,ResourceSaver.FLAG_COMPRESS) != OK:
		push_error("编译失败 " + name17)
		return false
	var readback = ResourceLoader.load(path,"ArrayMesh",ResourceLoader.CACHE_MODE_IGNORE)
	if not readback is ArrayMesh or readback.surface_get_array_index_len(0)!=f*3 or readback.surface_get_array_len(0)!=v:
		push_error("回读网格不一致 " + name17)
		return false
	return true
