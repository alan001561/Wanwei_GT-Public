extends SceneTree
## RV27 是作者机生成的临时纯数值数组。原始文件不进游戏，禁用对象解码。
const BASE := "res://districts/glass_deep/27_rootvault/"
const TEMP := "res://../local/scratch/raw/"

func packed(f: FileAccess, tag: int, count: int, stride: int) -> Variant:
	var raw := PackedByteArray()
	raw.resize(8)
	raw.encode_u32(0,tag)
	raw.encode_u32(4,count)
	raw.append_array(f.get_buffer(count * stride))
	return bytes_to_var(raw)

func _initialize() -> void:
	var root := ProjectSettings.globalize_path("res://").trim_suffix("/").get_base_dir().path_join("local/scratch/raw")
	var total := 0
	var faces := 0
	var bytes := 0
	var audio := 0
	for fname in DirAccess.get_files_at(root):
		if not fname.begins_with("27_"):
			continue
		var path := root.path_join(fname)
		var out := BASE+"art/"+fname.get_basename()+".res"
		if fname.ends_with(".rvmesh"):
			var f := FileAccess.open(path,FileAccess.READ)
			assert(f.get_buffer(4).get_string_from_ascii()=="RV27")
			var n := f.get_32()
			var i := f.get_32()
			assert(n>0 and n<=4000000 and i>0 and i<=24000000)
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = packed(f, TYPE_PACKED_VECTOR3_ARRAY,n,12)
			arr[Mesh.ARRAY_NORMAL] = packed(f, TYPE_PACKED_VECTOR3_ARRAY,n,12)
			arr[Mesh.ARRAY_COLOR] = packed(f, TYPE_PACKED_COLOR_ARRAY,n,16)
			arr[Mesh.ARRAY_TEX_UV] = packed(f, TYPE_PACKED_VECTOR2_ARRAY,n,8)
			arr[Mesh.ARRAY_TEX_UV2] = packed(f, TYPE_PACKED_VECTOR2_ARRAY,n,8)
			arr[Mesh.ARRAY_INDEX] = f.get_buffer(i*4).to_int32_array()
			assert(f.get_position()==f.get_length())
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
			mesh.resource_name=fname.get_basename()
			assert(mesh.get_surface_count()==1)
			if ResourceSaver.save(mesh,out,ResourceSaver.FLAG_COMPRESS)!=OK:
				push_error("无法写入 "+out)
				quit(1)
				return
			var check := load(out) as ArrayMesh
			assert(check and check.surface_get_array_len(0)==n and check.surface_get_array_index_len(0)==i)
			faces+=int(i/3.0)
			total+=1
		elif fname.ends_with(".wav"):
			var sound := AudioStreamWAV.load_from_file(path)
			assert(sound != null)
			sound.resource_name=fname.get_basename()
			if "loop" in fname:
				sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
				sound.loop_end = int(round(sound.get_length()*sound.mix_rate))
			assert(ResourceSaver.save(sound,out,ResourceSaver.FLAG_COMPRESS)==OK)
			audio+=1
		else:
			continue
		bytes+=FileAccess.open(out,FileAccess.READ).get_length()
	print("27 资源回读　网格 ",total,"　三角面 ",faces,"　声音 ",audio,"　字节 ",bytes)
	quit(0)
