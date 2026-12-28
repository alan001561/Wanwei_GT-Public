extends SceneTree

const Scene := preload("res://districts/glass_tide/modules/12_salt/module.tscn")
const R := preload("res://districts/glass_tide/modules/12_salt/relief.gd")
const O := R.ORIGIN
var salt = Scene.instantiate()
var failures := 0

func _initialize() -> void:
	call_deferred("survey")

func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func tile_survey() -> void:
	var tiles := {}
	var headers := {}
	var mismatch := 0
	var max_diff := 0
	var worst := Vector2i.ZERO
	var source: String = get_script().resource_path
	var root_dir := source.get_base_dir().path_join("../delivery/tiles").simplify_path()
	for key in ["x023_z104","x024_z104","x023_z105","x024_z105"]:
		var path := root_dir.path_join(key)
		var data := FileAccess.get_file_as_bytes(path.path_join("height_mm.i32")).to_int32_array()
		tiles[key] = data
		headers[key] = JSON.parse_string(FileAccess.get_file_as_string(path.path_join("edges.json")).trim_prefix("\ufeff"))
		expect(data.size()==257*257,key)
		var ox: int = int(headers[key].origin_xz_m[0])-int(O.x)
		var oz: int = int(headers[key].origin_xz_m[1])-int(O.z)
		for j in 256:
			for i in 256:
				var diff := absi(data[j*257+i]-roundi(salt.land.height(ox+i,oz+j)*1000))
				if diff > 1:
					mismatch += 1
				if diff > max_diff:
					max_diff = diff
					worst = Vector2i(ox+i,oz+j)
		print(key," height_mm_sha256=",FileAccess.get_sha256(path.path_join("height_mm.i32")))
	print("historical tiles vs runtime (read only) | differing_gt_1mm=",mismatch,"/262144 worst_mm=",max_diff," local=",worst," origin_mm=",tiles.x024_z105[0]," runtime_mm=",roundi(salt.land.height(0,0)*1000))
	for pair in [["x023_z104","x024_z104","E","W"],["x023_z105","x024_z105","E","W"],
			["x023_z104","x023_z105","S","N"],["x024_z104","x024_z105","S","N"]]:
		var a: Dictionary = headers[pair[0]].edges[pair[2]]
		var b: Dictionary = headers[pair[1]].edges[pair[3]]
		var differs := 0
		for i in 257:
			var left := 257*i+256 if pair[2]=="E" else 256*257+i
			var right := 257*i if pair[2]=="E" else i
			if tiles[pair[0]][left]!=tiles[pair[1]][right]:
				differs += 1
		print(a.edge_id," height_mismatches=",differs,"/257 normal_equal=",a.normal_sha256==b.normal_sha256," material_equal=",a.material_sha256==b.material_sha256," roads_equal=",a.roads==b.roads," waterways_equal=",a.waterways==b.waterways)
		expect(differs==0 and a.edge_id==b.edge_id,"height edge")

func geometry() -> void:
	for low in [false,true]:
		salt.set_low_detail(low)
		var triangles := 0
		var surfaces := 0
		for node: MeshInstance3D in salt.site.find_children("*","MeshInstance3D",true,false):
			if not node.is_visible_in_tree():
				continue
			expect(node.material_override is ShaderMaterial,node.name)
			surfaces += node.mesh.get_surface_count()
			triangles += node.mesh.surface_get_array_index_len(0)/3
		print("low=",low," visible_surfaces=",surfaces," triangles=",triangles," physics_shapes=",salt.body.get_child_count())
	salt.set_low_detail(false)

func bridge_height(arrays: Array,x: float,z: float) -> float:
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var origin := Vector3(x,10,z)
	var y := -INF
	for k in range(0,indices.size(),3):
		var hit = Geometry3D.ray_intersects_triangle(origin,Vector3.DOWN,verts[indices[k]],verts[indices[k+1]],verts[indices[k+2]])
		if hit!=null:
			y = maxf(y,hit.y)
	return y

func sluices() -> void:
	var water: Array = salt.site.get_node("BrineMirrors").mesh.surface_get_arrays(0)
	var flag: Array = salt.site.get_node("FlagstoneWays").mesh.surface_get_arrays(0)
	var paper: Array = salt.site.get_node("AmberLattice").mesh.surface_get_arrays(0)
	var lit := 0
	for v: Vector3 in paper[Mesh.ARRAY_VERTEX]:
		if v.x < -10 and v.z < 25:
			lit += 1
	print("paper vertices over pans=",lit)
	for z: float in R.ROWS:
		var drop := 0
		var outlet := 0
		var nearest_water := INF
		for v: Vector3 in water[Mesh.ARRAY_VERTEX]:
			if absf(v.z-z)>1.0:
				continue
			if absf(v.x+96)<1.8:
				nearest_water = minf(nearest_water,absf(v.y-R.brine(0)))
				if v.y>R.brine(0)+0.01 and v.y<R.brine(0)+0.43:
					drop += 1
			if v.x > -14 and v.x < -10.21:
				outlet += 1
		print("row ",z," feed intermediate vertices=",drop," closest_to_water_m=",nearest_water," outlet intermediate vertices=",outlet)
		for x: float in [-71,-41]:
			var p := Vector3(x+0.3,0,z+0.12)
			var err: float = bridge_height(flag,p.x,p.z)-salt.floor_height(O+p)
			print("deck ",p," offset_mm=",snappedf(err*1000,0.01))
			if OS.get_cmdline_user_args()[0]=="after":
				expect(absf(err)<0.01,"deck")
		if OS.get_cmdline_user_args()[0]=="after":
			expect(drop>0 and nearest_water<0.01 and outlet>0 and lit>0,"flow and lamps")

func drive() -> void:
	var moving: Array[String] = []
	var pose := {}
	for node: MeshInstance3D in salt.site.find_children("*","MeshInstance3D",true,false):
		pose[node] = node.global_transform
	salt._process(1.0)
	for node: MeshInstance3D in pose:
		if not pose[node].is_equal_approx(node.global_transform):
			moving.append(node.name)
	print("moving after 1s=",moving)
	if OS.get_cmdline_user_args()[0]=="after":
		expect("RunnerStone" in moving,"driven stone")

func survey() -> void:
	root.add_child(salt)
	salt.set_process(false)
	await physics_frame
	tile_survey()
	geometry()
	sluices()
	drive()
	print("SURVEY_OK" if failures==0 else "SURVEY_FAILED")
	quit(0 if failures==0 else 1)
