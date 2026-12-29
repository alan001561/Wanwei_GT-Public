extends SceneTree
## 只采地基，不把架空的桥、栈道、屋顶写成海床。每块多采一圈供中心差分。
const Shore = preload("res://districts/glass_tide/modules/05_celadon/shore.gd")
const Basin = preload("res://districts/glass_tide/modules/07_glacier/basin.gd")
const Ring = preload("res://districts/glass_tide/modules/08_kiln/ring.gd")
const Arch = preload("res://districts/glass_tide/modules/09_arch/module.gd")
const Reef = preload("res://districts/glass_tide/modules/10_abyss/reef_layout.gd")
const Harbor = preload("res://districts/glass_tide/modules/02_harbor/terrain_profile.gd")
var isle
var module

func _initialize() -> void:
	run.call_deferred()

func height(id: int, x: int, z: int) -> float:
	match id:
		2:
			return module.floor_height(Vector3(clampi(x,-1024,1023),0,clampi(z,-1024,1023))) if x<1024 and z<1024 else Harbor.floor_height(Vector3(x,0,z))
		5: return Shore.height(x+10240,z)
		6: return module._bed(x+9472,z+10240)
		7: return Basin.ground(x,z)
		8: return Ring.height(Vector2(x-10496,z+10496))
		9,10:
			var step := 4 if id==9 else 8
			var u := posmod(x,step)
			var v := posmod(z,step)
			var a := x-u
			var b := z-v
			var mid := sample_vertex(id,a+(step if u>=v else 0),b+(step if u<v else 0))
			return (sample_vertex(id,a,b)*(step-maxi(u,v))+mid*absi(u-v)+sample_vertex(id,a+step,b+step)*mini(u,v))/step
		11: return module._terrain_height(x,z)
		12: return module.land.height(clampf(x+10240,-256,255.99999),clampf(z-10496,-256,255.99999))
	return NAN

func sample_vertex(id: int,x: int,z: int) -> float:
	return Arch.seabed(x-10240,z-512) if id==9 else Reef.bed(x,z)

func fail(reason: String) -> void:
	push_error(reason)
	quit(1)

func store(path: String, raw: PackedByteArray) -> bool:
	var f := FileAccess.open(path,FileAccess.WRITE)
	if not f:
		return false
	f.store_buffer(raw)
	f.flush()
	var valid := f.get_error()==OK and f.get_length()==raw.size()
	f.close()
	return valid and FileAccess.get_file_as_bytes(path)==raw

func measure_rims(output: String) -> bool:
	var rows:={}
	for id:String in ["02","06","07","08"]:
		var spec: Array={
			"02":[Vector2.ZERO,1024,"Ground"],
			"06":[Vector2(-9472,-10240),256,"四块连坡"],
			"07":[Vector2(0,-9728),256,"Snowline"],
			"08":[Vector2(10496,-10496),256,"CalderaGround"]
		}[id]
		var center:Vector2=spec[0]
		var data:={}
		var region:Node3D=isle.get_module_by_id(id)
		for part:MeshInstance3D in region.find_children(spec[2],"MeshInstance3D",true,false):
			var tr:Transform3D=isle.global_transform.affine_inverse()*part.global_transform
			var arrays:=part.mesh.surface_get_arrays(0)
			var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
			for i in vertices.size():
				var p:=tr*vertices[i]
				if maxf(absf(p.x-center.x),absf(p.z-center.y))!=spec[1]:
					continue
				var up:Vector3=(tr.basis*normals[i]).normalized()
				data[Vector2(p.x,p.z)]=[p.x,p.z,p.y,up.x,up.y,up.z]
		if data.size()<=400:
			return false
		rows[id]=data.values()
		print("RIM ",id," points=",data.size())
	return not FileAccess.file_exists(output) and store(output,JSON.stringify(rows,"",true,true).to_utf8_buffer())

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() not in [1,2] or not DirAccess.dir_exists_absolute(args[0]):
		fail("请指定独立的空采样目录")
		return
	var out := args[0]
	if not DirAccess.get_files_at(out).is_empty() or not DirAccess.get_directories_at(out).is_empty():
		fail("采样目录不为空，已保护既有成果")
		return
	var script_path: String=get_script().resource_path
	var plan_path:=script_path.get_base_dir().path_join("survey_plan.json")
	var plan: Variant = JSON.parse_string(FileAccess.get_file_as_string(plan_path))
	if not plan is Dictionary or plan.get("schema")!=1 or plan.get("tile_size_m")!=256 or plan.get("halo_m")!=1:
		fail("地形规划无效")
		return
	var receipt := {"schema":1,"engine":Engine.get_version_info().string,
		"plan":FileAccess.get_sha256(plan_path),"sampler":FileAccess.get_sha256(script_path),
		"sources":{},"samples":{}}
	isle=load("res://districts/glass_tide/island.tscn").instantiate()
	root.add_child(isle)
	for site in plan.sites:
		var id:=int(site.id)
		module=isle.get_module_by_id("%02d"%id)
		if not is_instance_valid(module):
			fail("缺失地形模块 %02d"%id)
			return
		for rel in site.source:
			var hash_value := FileAccess.get_sha256("res://districts/glass_tide/modules/"+rel)
			if hash_value.is_empty():
				fail("缺失采样源件 "+rel)
				return
			receipt.sources[rel]=hash_value
		var rect: Array=site.rect
		for iz in range(rect[1],rect[1]+rect[3]):
			for ix in range(rect[0],rect[0]+rect[2]):
				var name := "%02d_x%03d_z%03d.bin"%[id,ix,iz]
				if ix<0 or iz<0 or ix>=128 or iz>=128 or receipt.samples.has(name):
					fail("重复或越界采样 "+name)
					return
				var heights := PackedInt32Array()
				heights.resize(259*259)
				for v in range(-1,258):
					for u in range(-1,258):
						var h := height(id,(ix-64)*256+u,(iz-64)*256+v)
						if not is_finite(h) or absf(h)>1000:
							push_error("地形无效 %s"%[Vector2i(ix,iz)])
							quit(1)
							return
						heights[(v+1)*259+u+1]=roundi(h*1000)
				var path:=out.path_join(name)
				if not store(path,heights.to_byte_array()):
					fail("采样写入失败 "+name)
					return
				receipt.samples[name]=FileAccess.get_sha256(path)
		print("SURVEY ",id)
	if args.size()==2 and not measure_rims(args[1]):
		fail("缺少真实地形网格外缘，停止本批采样")
		return
	if not store(out.path_join("complete.json"),JSON.stringify(receipt,"\t",true).to_utf8_buffer()):
		fail("未能写入完整采样凭据")
		return
	print("SURVEY PASS samples=",receipt.samples.size())
	quit()
