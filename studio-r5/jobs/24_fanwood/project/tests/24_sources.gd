extends SceneTree
## 只在内存解包母件与 RSCC 数据，核验路径、互异拓扑、UV、法线和实际实例。
const Area=preload("res://districts/glass_deep/24_fanwood/module.tscn")
const Model=preload("res://districts/glass_deep/24_fanwood/24_module.gd")
const Portable=preload("24_portable.gd")
const PACKAGE:="res://districts/glass_deep/24_fanwood/24_workshop.res"
var issues:=0
var begin:=0
var max_normal:=0.
var all_names:=PackedStringArray()
var findings:=PackedInt32Array()

func _initialize() -> void: call_deferred("_exercise")

func _process(_dt:float) -> bool:
	if begin and Time.get_ticks_msec()-begin>60000:
		printerr("失败  原件核验超时")
		quit(3)
	return false

func _check(b:bool,label:String) -> bool:
	if not b:
		issues+=1
		if issues<=12: printerr("失败  ",label)
	return b

func _paths(buf:PackedByteArray,label:String) -> void:
	var hits:=0
	var i:=buf.find(58,1)
	while i>0 and i+3<buf.size():
		# 二进制数值偶有相同字节，要求后接可识别的目录串。只输出位置，不记录机器名。
		var letter:=buf[i-1]|32
		if letter>=97 and letter<=122 and buf[i+1] in [47,92] and buf[i+2]!=47:
			var stop:=buf.find(0,i)
			if stop>i+5 and stop-i<=1200:
				var text:=buf.slice(i+2,stop)
				if text.find(92)>=0 or text.find(47)>=0:
					var clean:=true
					var ascii:=true
					for b in text:
						if b<32: clean=false; break
						if b>126: ascii=false
					if clean:
						hits+=1
						findings.append(i-1)
						print("本地路径警报  ",label,"  字节偏移 ",i-1,"  长度 ",stop-i+1,"  可打印 ASCII ",ascii)
		i=buf.find(58,i+1)
	print("解码核对  ",label,"  字节 ",buf.size(),"  可识别盘符目录 ",hits)
	_check(hits==0,label+" 含机器路径")

func _res_check() -> void:
	var buf:=FileAccess.get_file_as_bytes(PACKAGE)
	if not _check(buf.slice(0,4).get_string_from_ascii()=="RSCC" and buf.decode_u32(4)==FileAccess.COMPRESSION_ZSTD,"引擎网格容器"): return
	var page:=buf.decode_u32(8)
	var size:=buf.decode_u32(12)
	if not _check(page>=256 and size<12*1024*1024,"块大小或总量"): return
	var count:=size/page+1
	var cursor:=16+count*4
	var raw:=PackedByteArray()
	for k in count:
		var length:=buf.decode_u32(16+k*4)
		var chunk:=buf.slice(cursor,cursor+length).decompress(page,FileAccess.COMPRESSION_ZSTD)
		raw.append_array(chunk)
		cursor+=length
	_check(size==raw.size() and cursor+4==buf.size(),"引擎网格解码长度")
	_paths(raw,"24_workshop.res")
	_check(ResourceLoader.get_dependencies(PACKAGE).is_empty(),"运行原件存在外部依赖")

func _blend_check() -> void:
	var base:=ProjectSettings.globalize_path("res://").path_join("..").simplify_path()
	var data:=Portable.prepare(base,OS.get_cmdline_user_args().has("--24-portable"))
	if not _check(data.size()>4096 and data.decode_u32(0)==0xfd2fb528,"母件缺失或格式错误"): return
	var raw:=data.decompress(24*1024*1024,FileAccess.COMPRESSION_ZSTD)
	if not _check(raw.size()>512 and raw.slice(0,12).get_string_from_ascii()=="BLENDER-v405","母件文件头"): return
	_paths(raw,"24_workshop.blend")
	var cursor:=12
	var blocks:=0
	var meshes:=0
	var models:=0
	var names:=PackedStringArray()
	var finished:=false
	while cursor+24<=raw.size():
		var tag:=raw.slice(cursor,cursor+4).get_string_from_ascii()
		var length:=raw.decode_u32(cursor+4)
		cursor+=24
		if not _check(cursor+length<=raw.size(),"Blender 块越界"): break
		blocks+=1
		for pos in findings:
			if cursor<=pos and pos<cursor+length: print("告警所在块  ",tag,"  块内偏移 ",pos-cursor,"  块长 ",length)
		if tag=="ME": meshes+=1
		if tag=="OB":
			models+=1
			# 在本组对象的 ID 头中读名称，避免假设不同 Blender 补丁版的 ID 头固定长度。
			for off in range(16,112,8):
				var obj:=raw.slice(cursor+off,cursor+off+66).get_string_from_ascii()
				if obj.begins_with("OB24_"):
					names.append(obj.trim_prefix("OB"))
					break
		if tag=="ENDB":
			finished=true
			break
		cursor+=length
	names.sort()
	_check(finished and meshes==37 and models==37 and names==all_names,"编辑母件与运行库对象名或数量不一致")
	print("母件回读  ",raw.slice(0,12).get_string_from_ascii(),"  块数 ",blocks,"  网格 ",meshes,"  物件 ",models,"  匹配命名 ",names.size(),"  完整尾块 ",finished)

func _library(z:Model) -> void:
	var total:=0
	var unique:Dictionary={}
	var digest:Dictionary={}
	var materials:Dictionary={}
	var lib:=z.craft.LIB
	for index in lib.get_item_list():
		var mesh:=lib.get_item_mesh(index)
		var key:=lib.get_item_name(index).trim_prefix("24_")
		var base:=key.trim_suffix("_far")
		var arr:=mesh.surface_get_arrays(0)
		var v:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
		var normals:PackedVector3Array=arr[Mesh.ARRAY_NORMAL]
		var uv:PackedVector2Array=arr[Mesh.ARRAY_TEX_UV]
		var uv2:PackedVector2Array=arr[Mesh.ARRAY_TEX_UV2]
		var colors:PackedColorArray=arr[Mesh.ARRAY_COLOR]
		var ids:PackedInt32Array=arr[Mesh.ARRAY_INDEX]
		_check(mesh.surface_get_primitive_type(0)==Mesh.PRIMITIVE_TRIANGLES and ids.size()%3==0 and ids.size()>0,"三角面 "+key)
		_check(v.size()==normals.size() and v.size()==colors.size() and v.size()==uv.size() and v.size()==uv2.size(),"顶点属性 "+key)
		_check(z.craft.installed.get(key,0)>0,"未实例化 "+key)
		var bounds:=AABB(v[0],Vector3.ZERO)
		for j in v.size():
			bounds=bounds.expand(v[j])
			max_normal=maxf(max_normal,absf(normals[j].length()-1.))
			_check(v[j].is_finite() and normals[j].is_finite() and uv[j].is_finite() and uv2[j].is_finite(),"非有限顶点 "+key)
			materials[roundi(uv2[j].x)]=true
		var box:=mesh.get_aabb()
		_check(box.position.distance_to(bounds.position)<.001 and box.end.distance_to(bounds.end)<.001,"原件包围 "+key)
		var hash:=HashingContext.new()
		hash.start(HashingContext.HASH_SHA256)
		hash.update(v.to_byte_array())
		hash.update(ids.to_byte_array())
		var fingerprint:=hash.finish().hex_encode()
		_check(not digest.has(fingerprint),"重复拓扑与坐标 "+key)
		digest[fingerprint]=key
		unique[base]=true
		all_names.append(lib.get_item_name(index))
		total+=ids.size()/3
		print("网格  ",key,"  归并 ",base,"  顶点 ",v.size(),"  面 ",ids.size()/3,"  建景实例 ",z.craft.installed.get(key,0),"  位置索引摘要 ",fingerprint)
	all_names.sort()
	_check(total==57302 and unique.size()==35 and max_normal<.001,"合并数量或单位法线")
	print("原件账  网格档 ",digest.size(),"  合并后 ",unique.size(),"  面 ",total,"  材质族 ",materials.size(),"  法线长度最大误差 %.9f"%max_normal)

func _exercise() -> void:
	begin=Time.get_ticks_msec()
	var z:Model=Area.instantiate()
	root.add_child(z)
	await physics_frame
	await physics_frame
	_library(z)
	z.queue_free()
	await process_frame
	await process_frame
	_blend_check()
	_res_check()
	print("原件校验异常 ",issues)
	if issues==0: print("24_fanwood 原件通过")
	quit(0 if issues==0 else 1)
