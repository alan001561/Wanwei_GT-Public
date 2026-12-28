extends SceneTree

const Ring := preload("res://districts/glass_tide/modules/08_kiln/ring.gd")
const Scene := preload("res://districts/glass_tide/modules/08_kiln/module.tscn")
var district = Scene.instantiate()
var errors := 0

func _initialize() -> void:
	call_deferred("run")

func expect(ok: bool,where: String) -> void:
	if ok: return
	if errors<10: print("FAIL ",where)
	errors+=1

func run() -> void:
	root.add_child(district)
	district.set_process(false)
	await physics_frame
	var meshes := district.find_children("*","MeshInstance3D",true,false)
	for part in meshes: audit(part)
	for e in district._embers:
		expect(e.amount==6 and e.one_shot and e.mesh.surface_get_material(0)==district._flame,"火星材质或数量")
	for row in [[28,false,2,130000,17],[255,false,1,110000,14],[424,false,0,90000,10],[28,true,0,90000,10]]:
		district.set_low_detail(row[1])
		district.set_focus(Ring.ORIGIN+Ring.AIM+Vector3.RIGHT*row[0])
		var faces := 0
		var surfaces := 0
		for m in meshes:
			if not m.is_visible_in_tree(): continue
			surfaces+=m.mesh.get_surface_count()
			faces+=m.mesh.surface_get_array_index_len(0)/3
		print("距离=",row[0]," 强制低配=",row[1]," 可见三角面=",faces," 可见静动网格表面数=",surfaces)
		expect(district._tier==row[2] and faces<=row[3] and surfaces<=row[4],"超出本组回归预算")
	print("R5_GEOMETRY_COMPLETE errors=",errors)
	quit(0 if errors==0 else 1)

func audit(part: MeshInstance3D) -> void:
	var mesh := part.mesh
	var m := part.get_active_material(0) as StandardMaterial3D
	expect(mesh is ArrayMesh and mesh.get_surface_count()==1 and part.get_aabb().is_finite(),part.name)
	expect(m!=null and m.vertex_color_use_as_albedo and m.vertex_color_is_srgb and not m.no_depth_test,part.name)
	var arr := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var indices: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	expect(vertices.size()==normals.size() and colors.size()==vertices.size() and indices.size()%3==0,part.name)
	var invalid := 0
	var flat := 0
	var smallest := INF
	for i in vertices.size():
		var color := colors[i]
		if not vertices[i].is_finite() or not normals[i].is_finite() or absf(normals[i].length_squared()-1.0)>0.01:
			invalid+=1
		if not is_finite(color.r+color.g+color.b+color.a) or color.a<0.0 or color.a>1.0: invalid+=1
	for i in range(0,indices.size(),3):
		var a := vertices[indices[i]]
		var b := vertices[indices[i+1]]
		var c := vertices[indices[i+2]]
		var area := (b-a).cross(c-a).length()*0.5
		smallest=minf(smallest,area)
		if area<1e-9: flat+=1
	expect(invalid==0 and flat==0,"%s 异常顶点=%d 退化三角=%d"%[part.name,invalid,flat])
	if part.name=="FaultHeat": check_heat(vertices,indices)
	print(part.name," 顶点=",vertices.size()," 三角面=",indices.size()/3," 最小面积=",smallest)

func check_heat(vertices: PackedVector3Array,indices: PackedInt32Array) -> void:
	# 取每片的顶点、三边中点与重心，查跨原三角剖分的落地风险，不改地形。
	var smallest := INF
	var count := 0
	var clips := 0
	var worst := Vector3.ZERO
	for i in range(0,indices.size(),3):
		var a := vertices[indices[i]]
		var b := vertices[indices[i+1]]
		var c := vertices[indices[i+2]]
		for p in [a,b,c,(a+b)/2,(a+c)/2,(b+c)/2,(a+b+c)/3]:
			var lift: float = p.y-Ring.height(Vector2(p.x,p.z))
			if lift<smallest:
				smallest=lift
				worst=p
			if lift<0.02: clips+=1
			count+=1
	print("熔缝对地剖检=",count," 低于2cm=",clips," 最小间隙米=",smallest," 位置=",worst)
	expect(clips==0,"熔缝与地面穿插或共面")
