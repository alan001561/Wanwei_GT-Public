extends SceneTree
const Lib := preload("res://districts/glass_deep/44_mirrorcourt/44_library.gd")
const Surface := preload("res://districts/glass_deep/44_mirrorcourt/44_surface.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var lib = Lib.new()
	lib.load_all()
	var n := 0
	for code in lib.catalog:
		var prev := 99999999
		for i in 3:
			var mesh: ArrayMesh = lib.form(code,i)
			var faces := int(lib.catalog[code].lod[i].triangles)
			if mesh.get_surface_count()!=1 or mesh.surface_get_material(0)!=lib.material or faces>=prev or mesh.surface_get_array_index_len(0)!=faces*3:
				printerr("44 模型异常 ",code," 档 ",i)
				quit(1)
				return
			prev = faces
			n += faces
	var stage := Node3D.new()
	root.add_child(stage)
	var floor44 := Surface.new()
	floor44.attach(stage,lib)
	print("三档解码 ",lib.catalog.size()," 款，总三角 ",n," 地面 ",floor44.faces.size()/3," 块数 ",lib.terrain.chunks.size())
	print("交叠层 ",floor44.floor_at(Vector3(1.3,2.4,-23.1))," / ",floor44.floor_at(Vector3(1.3,-2.4,-23.1)))
	var all := 0
	for i in lib.terrain.chunks.size():
		var g: ArrayMesh = lib.ground(i)
		var expected:ShaderMaterial=lib.water if lib.terrain.chunks[i].water else lib.material
		if g.get_surface_count()==1 and g.surface_get_material(0)==expected and g.surface_get_array_index_len(0)==int(lib.terrain.chunks[i].triangles)*3:
			all += 1
	print("地景网格逐块解码 ",all)
	await physics_frame
	var ok := 0
	for name in lib.terrain.paths:
		var pts: Array = lib.terrain.paths[name]
		var count := 0
		var first := Vector3.ZERO
		var last := Vector3.ZERO
		for j in range(1,pts.size()):
			var a := Surface.vec(pts[j-1])
			var b := Surface.vec(pts[j])
			var seg := ceili(a.distance_to(b)/0.445)
			for k in range(seg+1):
				var p := a.lerp(b,k/float(seg))
				var y := floor44.floor_at(p)
				if not is_finite(y) or floor44.blocked_at(p) or absf(y-p.y)>.18:
					if count==0:first=p
					last=p
					count+=1
		if count>0:
			print("导线需修 ",name," ",count," 处，首末 ",first," 到 ",last)
		else:
			ok+=1
	print("逐线静态查询 ",ok," / ",lib.terrain.paths.size())
	stage.queue_free()
	await process_frame
	var valid:bool=ok==lib.terrain.paths.size() and ok==30 and all==lib.terrain.chunks.size() and all==389
	valid=valid and lib.catalog.size()==61 and floor44.faces.size()==8250*3 and lib.terrain.props.size()==1731
	valid=valid and lib.terrain.boxes.size()==801 and lib.terrain.stories.size()==13 and lib.terrain.views.size()==16
	valid=valid and lib.material.get_shader_parameter("pattern")!=null and lib.material.get_shader_parameter("micro")!=null
	if valid:print("44_LIBRARY_PASS")
	else:printerr("44 运行库数量、材质或导线不符")
	quit(0 if valid else 1)
