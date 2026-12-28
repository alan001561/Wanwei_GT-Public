extends RefCounted
## 巡检各分片的实际 MeshInstance3D、材质、切换后可见性及装载地址。
var errors := []
var seen := {}
var exposed := {}
var finishes := {}
var checked := 0
var worst_active := 0
var peak_estimate := 0
var highwater := {}
var samples := 0

func check(value: bool, note: String) -> void:
	checked+=1
	if not value:
		errors.append(note)
		printerr("母件失败 · ",note)

func scan(region: Node3D) -> void:
	var art: RefCounted=region.art
	var visible_triangles:=0
	samples+=1
	for index in art.active:
		var mesh_instance: MeshInstance3D = art.active[index]
		var name: String=art.objects[index][0]
		var mesh: ArrayMesh=mesh_instance.mesh
		if not seen.has(name):
			check(mesh_instance.is_inside_tree() and mesh!=null,name+" 未实例化")
			var surfaces: Array=art.defs[name][0]
			check(mesh.get_surface_count()==surfaces.size(),name+" 分面计数")
			var count:=0
			for i in mesh.get_surface_count():
				var finish: Material=mesh.surface_get_material(i)
				check(finish is ShaderMaterial and (finish as ShaderMaterial).shader!=null,name+" 缺材质")
				check((finish as ShaderMaterial).shader.resource_path.begins_with("res://districts/glass_deep/26_saltchime/"),name+" 着色路径")
				finishes[finish.resource_name]=true
				count+=int(surfaces[i][2]/3)
			seen[name]=count
		if mesh_instance.is_visible_in_tree():
			visible_triangles+=seen[name]
			exposed[name]=true
	worst_active=maxi(worst_active,art.active.size())
	if visible_triangles>peak_estimate:
		peak_estimate=visible_triangles
		highwater={"at":region.focus,"low":region.low}

func run(region: Node3D) -> Array:
	var timer:=Time.get_ticks_usec()
	var base: Dictionary=region.snapshot()
	var view: Dictionary=region.art.layout
	var before: int=region.art.terrain.faces.size()
	var shots: Dictionary={}
	for item in view.views:
		var eye: Vector3=region.HOME+Vector3(item[1][0],item[1][1],item[1][2])
		var point: Vector3=region.HOME+Vector3(item[2][0],item[2][1],item[2][2])
		check(region.inside(eye) and region.inside(point) and point.distance_to(eye)>.16,"机位 "+item[0])
		shots[item[0]]=true
	check(shots.size()==view.views.size(),"重复机位")
	for route in view.paths:
		# 采样路中与路端，交错观看两个方向。物理常驻，近景按焦点装入。
		var line: Array=route.points
		for j in range(0,line.size(),9):
			var p: Array=line[j]
			region.set_focus(region.HOME+Vector3(p[0],p[1],p[2]))
			scan(region)
			if samples%8==0: await region.get_tree().process_frame
		var p: Array=line[-1]
		region.set_focus(region.HOME+Vector3(p[0],p[1],p[2]))
		scan(region)
	for q in [Vector3(-27,0,29),Vector3(42,0,-34),Vector3.ZERO]:
		region.set_focus(region.HOME+q)
		scan(region)
	# 同一台账推进所有可变场景，逐一确认每类网格真实出现过。
	var k: RefCounted=region.workshop
	for i in 9:
		for op in ["draw","cut","pour"]:
			var result: Dictionary=k.transact(op,i,k.s.serial+1)
			check(result.ok,"巡检 "+op+str(i))
	region.art.sync(k.s)
	scan(region)
	region.advance_time(21.)
	scan(region)
	for i in 2:
		if i==0: check(k.transact("build",0,k.s.serial+1).ok,"支灶")
		check(k.transact("draw",0,k.s.serial+1).ok,"接卤")
		check(k.transact("boil",i,k.s.serial+1).ok,"煎盐")
		region.art.sync(k.s)
		scan(region)
		region.advance_time(11.)
		scan(region)
		check(k.transact("lift",0,k.s.serial+1).ok,"灶晶")
		for f in 2:
			for op in ["pick","pickle","serve"]:
				check(k.transact(op,f if op=="pick" else 2*i+f,k.s.serial+1).ok,"巡检四味 "+op)
				region.art.sync(k.s)
				scan(region)
	for name in region.art.defs:
		check(seen.has(name),"母件未巡到 "+name)
		check(exposed.has(name),"网格未显示 "+name)
	check(finishes.size()==region.layout.kinds.size(),"材质族数目")
	check(region.art.terrain.faces.size()==before,"巡检后碰撞改变")
	var uniforms:=PackedStringArray()
	for u in region.art.finish(0).shader.get_shader_uniform_list():
		uniforms.append(u.name)
	region.restore(base)
	region.set_focus(region.HOME)
	print("资源巡检 · ",seen.size()," 份网格实例化，",exposed.size()," 份曾置为可见，",finishes.size()," 种材质，",shots.size()," 个同机位 · 累计采样 ",samples," · 失败 ",errors.size())
	print("实例化峰值 ",worst_active," 个 · 视锥裁剪前可见标志三角峰值 ",peak_estimate," · ",highwater," · 巡检毫秒 ",(Time.get_ticks_usec()-timer)/1000.)
	print("无窗口着色器参数反射 ",uniforms," · 此项不验证显卡编译或画面")
	return errors
