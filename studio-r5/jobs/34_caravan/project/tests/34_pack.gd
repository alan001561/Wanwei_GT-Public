extends SceneTree
## 制作管线专用。输入位于本组隐藏的中转目录，运行时无此依赖。
const DEST = "res://districts/glass_deep/34_caravan/art/"
var directory: String

func _initialize() -> void:
	directory = ProjectSettings.globalize_path("res://").path_join("../.local/art34/").simplify_path()
	var listing := FileAccess.get_file_as_string(directory.path_join("34_names.txt")).replace("\r","")
	assert(not listing.is_empty(), "先执行本组的 Blender 工艺脚本")
	var tris := 0
	for item in listing.split("\n",false):
		var count := build(item)
		if count<=0:
			quit(3)
			return
		tris += count
	print("34 | 已回读网格 %d 件 | 三角 %d" % [listing.split("\n",false).size(),tris])
	quit()

func build(item: String) -> int:
	var src := FileAccess.open(directory.path_join("34_"+item+".loom"), FileAccess.READ)
	assert(src!=null, "无法打开 "+item)
	assert(src.get_buffer(4).get_string_from_ascii()=="LM34")
	var nv := src.get_32()
	var ni := src.get_32()
	var payload := src.get_buffer(nv*56).to_float32_array()
	var ids := src.get_buffer(ni*4).to_int32_array()
	assert(src.get_position()==src.get_length() and ni%3==0)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var col := PackedColorArray()
	var uv := PackedVector2Array()
	var channel := PackedVector2Array()
	for i in range(0,payload.size(),14):
		v.append(Vector3(payload[i],payload[i+1],payload[i+2]))
		var normal := Vector3(payload[i+3],payload[i+4],payload[i+5])
		assert(normal.is_normalized() or absf(normal.length()-1.0)<0.0001, "法线错误 "+item)
		n.append(normal)
		col.append(Color(payload[i+6],payload[i+7],payload[i+8],payload[i+9]))
		uv.append(Vector2(payload[i+10],payload[i+11]))
		channel.append(Vector2(payload[i+12],payload[i+13]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=v
	arrays[Mesh.ARRAY_NORMAL]=n
	arrays[Mesh.ARRAY_COLOR]=col
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_TEX_UV2]=channel
	arrays[Mesh.ARRAY_INDEX]=ids
	var mesh := ArrayMesh.new()
	mesh.resource_name="34_"+item
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var filename := DEST+"34_"+item+".res"
	assert(ResourceSaver.save(mesh,filename,ResourceSaver.FLAG_COMPRESS)==OK)
	var check: ArrayMesh = ResourceLoader.load(filename,"ArrayMesh", ResourceLoader.CACHE_MODE_IGNORE)
	assert(check.surface_get_array_len(0)==nv and check.surface_get_array_index_len(0)==ni)
	assert(check.get_aabb().is_equal_approx(mesh.get_aabb()))
	return ni/3
