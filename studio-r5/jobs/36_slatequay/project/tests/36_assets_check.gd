extends SceneTree

const REGION:=preload("res://districts/glass_deep/36_slatequay/module.tscn")
const ART:=preload("res://districts/glass_deep/36_slatequay/36_present.gd")
var fails:=0
var faces:=0
var checked:=0
var live:={}

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	if not ok:
		fails+=1
		if fails<=12:print("失配 ",label)

func inspect_mesh(id: String, m: ArrayMesh, row: Array) -> void:
	if m==null or m.get_surface_count()!=1:
		check(false,id+" 无网格")
		return
	var min_t:=Vector3(row[4][0][0],row[4][0][1],row[4][0][2])
	var max_t:=Vector3(row[4][1][0],row[4][1][1],row[4][1][2])
	var box:=m.get_aabb()
	check(box.position.distance_to(min_t)<.00065 and box.end.distance_to(max_t)<.00065,id+" 包围")
	check(m.surface_get_material(0) is ShaderMaterial,id+" 缺少定制材质")
	check(m.surface_get_array_len(0)==int(row[2]),id+" 顶点")
	check(m.surface_get_array_index_len(0)==int(row[3]),id+" 面")
	faces+=int(row[3])/3
	checked+=1

func _run() -> void:
	var area:=REGION.instantiate()
	root.add_child(area)
	area.bind_presentation(ART.new())
	var scene=area.view
	var bank=scene.bank
	check(bank.materials.size()==32,"物性数")
	check(bank.materials[0].key=="deep_slate_01","接缝材质")
	check(bank.shaders.size()==4,"着色材质")
	for sh in bank.shaders:
		var count: int=sh.shader.get_shader_uniform_list().size()
		print("材质 ",sh.resource_name," 参数数 ",count)
		check(count>=7,"着色参数 "+sh.resource_name)
	var floor_count:=0
	var count_hero:=0
	for id in bank.models:
		for suffix in ["","~"]:
			var mesh: ArrayMesh=bank.model(id,suffix!="")
			inspect_mesh(id+suffix,mesh,bank.kit[id+suffix])
		var item: Dictionary=bank.models[id]
		check(item.triangles[0]>item.triangles[1],id+" 简化比例")
		if item.family in ["石阶","桥构","路沿","汀步","排水沟"]:
			floor_count+=1
		if not item.hooks.is_empty():
			count_hero+=1
	for id in bank.land:
		var patch: MeshInstance3D=bank.patch(id)
		inspect_mesh(id,patch.mesh,bank.land[id])
		patch.free()
	check(bank.faults.is_empty(),"载入器 "+str(bank.faults))
	print("原模 ",bank.models.size(),"　可装配地面与桥构 ",floor_count,"　有挂点 ",count_hero,"　环境簇 ",bank.land.size())
	print("实载网格 ",checked,"　三角 ",faces,"　只计解包，未做 GPU 绘制")
	var n_high: int=scene.groups.size()
	var p_high: int=scene.patches.size()
	area.set_low_detail(true)
	await process_frame
	var n_low: int=scene.groups.size()
	var p_low: int=scene.patches.size()
	check(n_low<n_high and p_low<p_high,"低档裁剪")
	area.set_low_detail(false)
	await process_frame
	check(scene.groups.size()==n_high and scene.patches.size()==p_high,"恢复高档")
	print("出生点高档批次 ",n_high,"，地形簇 ",p_high,"。低档批次 ",n_low,"，地形簇 ",p_low)
	for key in ["home","quay","rise","landing","under","pier","fork_s","fork_e","D36_37","D36_41"]:
		area.set_focus(area.BASE+area._points[key])
		await process_frame
		for node in scene.groups.values():
			for obj in node.get_children():
				if obj is MultiMeshInstance3D and obj.multimesh.instance_count>0:
					live[obj.multimesh.mesh.resource_name.trim_prefix("36_").trim_suffix("~")]=true
		for key36 in scene.refs:
			live[scene.refs[key36]]=true
	var missing:=[]
	for id in bank.models:
		if not live.has(id):missing.append(id)
	print("实摆实例唯一原件 ",live.size(),"，漏项 ",missing)
	check(missing.is_empty(),"未实例化")
	area.set_focus(area.BASE)
	var fx=scene.effects
	fx.on_foot(area.BASE,1,"街坪",1.0,0)
	check(fx.spots.size()==1,"湿鞋出水后不凭空出水环")
	fx.dry(8.11)
	for pool in area.layout.puddles:
		var q: Vector3=area.ground.v(pool.q)
		check(area.film_at(q)>q.y+.012 and area.film_at(q)>area.film_at(q+Vector3.RIGHT*pool.rx*.73),"水膜有抬高 "+pool.name)
		check(area.film_at(q+Vector3.BACK*pool.rz*1.8)==-INF,"水膜岸外 "+pool.name)
		fx.on_foot(area.BASE+q,1,"街坪",1.0,0)
		check(fx.spots.size()==2,"实际水环 "+pool.name)
		fx.dry(8.11)
	fx.on_foot(area.BASE+area.ground.v(area.layout.puddles[0].q),1,"街坪",1.0,0)
	check(fx.spots.size()==2,"湿足与踏水")
	fx.dry(.36)
	check(fx.spots.size()==1,"短水环")
	fx.dry(4.0)
	check(fx.spots[0][1].get_shader_parameter("freshness")<.6,"半干")
	fx.dry(4.0)
	check(fx.spots.is_empty(),"足印干涸")
	var front:=Vector3(0,0,-8.535)
	fx.on_foot(area.BASE+front,-1,"石阶",.84,.05)
	var print36: MeshInstance3D=fx.spots[0][0]
	var piece:=print36.mesh.surface_get_arrays(0)
	var indices: PackedInt32Array=piece[Mesh.ARRAY_INDEX]
	check(indices.size()>0 and indices.size()<6*12*6,"阶缘裁切")
	var check_count:=0
	for idx in indices:
		var pos: Vector3=print36.position+piece[Mesh.ARRAY_VERTEX][idx]
		var height: float=area.ground.sample(pos)
		check(height!=-INF and absf(pos.y-height-.01)<.0001,"鞋底越级")
		check_count+=1
	print("四处水膜进出与脚印干涸已检，阶缘保留索引 ",check_count," / ",6*12*6,"，可见顶点均落在本阶。")
	for pair in [[Vector3(80,-3.2,-24),true],[Vector3(80,-3.2,-35),false],[Vector3(45,0,-45),true],[Vector3(103,3.2,-32.45),true],[Vector3(0,0,0),false]]:
		fx.weather_focus(pair[0])
		check(fx.current_shelter==pair[1],"避雨 "+str(pair[0]))
	for stage in range(6):
		var state: Dictionary=area.snapshot()
		state.stage=stage
		area.restore(state)
		check(scene.moving["满筐"].visible==(stage==0),"取筐")
		check(scene.moving["上菜0"].visible==(stage>=4),"留饭")
		check(scene.moving["带回"].visible==(stage==5),"带回")
		fx.weather_focus(Vector3(106,3.2,-15.5))
		fx._process(.021)
		check(fx.clouds[10][0].visible==(stage>=4),"分食后热气")
		fx.weather_focus(Vector3(-6,0,2))
		fx._process(.021)
		check(fx.clouds[18][0].visible==(stage==5),"带回后热气")
	for gid in ["D36_37","D36_41"]:
		area.set_gate_open(gid,true)
		check(not scene.gate_props[gid].visible,"撤栅")
		area.set_gate_open(gid,false)
		check(scene.gate_props[gid].visible,"复位")
	await process_frame
	print("解包及节点检查异常 ",fails,"，无窗口静态内存峰值 ",OS.get_static_memory_peak_usage())
	quit(0 if fails==0 else 1)
