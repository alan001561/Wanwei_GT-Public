extends SceneTree
## 结构取样。只移动模块关注点，不创建行走体，不记里程，不估算实际 GPU 帧时。
const Module=preload("res://districts/glass_deep/45_banquetware/module.tscn")
const Hud=preload("res://demo/45_hud.gd")
var m
var checks:=0
var failures:=0
var peak:=0
var materials:={}
var err:=0.
var checked_items:=0
var checked_groups:=0
var counters:={}
var reads:=0
var dummy:=0

func _initialize():
	call_deferred("run")

func check(ok:bool,why:String):
	checks+=1
	if ok:return
	if failures<8:
		print("45_BUDGET_FAIL | ",why)
	failures+=1

func inspect_mesh(mesh:Mesh):
	var name:String=mesh.resource_name
	if counters.has(name):return counters[name]
	var surfaces:=mesh.get_surface_count()
	var count:=0
	for j in surfaces:
		var desc=m.art.index[name].s[j]
		var mat:StandardMaterial3D=mesh.surface_get_material(j)
		check(is_instance_valid(mat) and mat.albedo_texture!=null and mat.vertex_color_use_as_albedo,
			"材质或纹理缺失 "+name)
		materials[desc[0]]=true
		count+=int(desc[2])/3
	counters[name]=[count,surfaces]
	return counters[name]

func measure(k:String,lite:bool)->Array:
	var s=m.stream
	var geom:={}
	var pieces:=0
	var surfaces:=0
	var before:=0
	var triangles:=0
	var batches:=0
	var checked:=0
	for i in s.active:
		var row:Array=s.active[i]
		var spec:Array=s.models[i]
		var obj:GeometryInstance3D=row[0]
		var mesh:Mesh=obj.multimesh.mesh if row.size()==3 else obj.mesh
		var key:String=spec[0]+("_"+str(row[1]) if row[1]>=0 else "")
		check(mesh.resource_name==key and obj.is_visible_in_tree(),"模型名或可见性 "+key)
		var counts:Array=inspect_mesh(mesh)
		triangles+=counts[0]
		before+=counts[1]
		if not geom.has(obj):
			geom[obj]=true
			surfaces+=counts[1]
		pieces+=1
		if row.size()==3:
			batches+=1
		else:
			check(obj.position.distance_to(spec[1])<.0002,"单件定位 "+key)
		if lite and row[1]>=0:
			check(row[1]>0,"低档不应调用精细模型 "+key)
	for label in s.clusters:
		var rec:Array=s.clusters[label]
		var obj:MultiMeshInstance3D=rec[0]
		var mm:=obj.multimesh
		var bbox:=mm.custom_aabb
		check(geom.has(obj) and mm.instance_count==rec[1].size() and mm.instance_count>0,"合并件数 "+str(label))
		var n:=0
		for id in rec[1]:
			var spec:Array=s.models[id]
			var world:Vector3=spec[1]
			var t:Transform3D=s.bundled[id][1]
			var generated:Transform3D=mm.get_instance_transform(n)
			if not generated.is_equal_approx(t) and generated==Transform3D.IDENTITY:
				dummy+=1
			else:
				check(generated.is_equal_approx(t),"多重网格回读 "+str(label))
				reads+=1
			var d:float=world.distance_to(t.origin+obj.position)
			err=maxf(err,d)
			check(d<.0002 and t.basis.is_equal_approx(Basis(Vector3.UP,spec[2])*Basis.from_scale(spec[3])),
				"偏航、缩放或脚点 "+str(id))
			var local_box:=t*mm.mesh.get_aabb()
			check(bbox.encloses(local_box),"剔除边界 "+str(label))
			n+=1
		checked+=n
		checked_groups+=1
	check(checked==batches and pieces==s.managed.size() and s.dirty.is_empty(),"遗留批次")
	check(surfaces<=before and pieces>=geom.size() and triangles>0,"面组或三角统计异常")
	checked_items+=checked
	peak=maxi(peak,OS.get_static_memory_usage())
	print("45_COST_POINT | ",k," | ",("简" if lite else "精")," | 实例 ",pieces," → 节点 ",geom.size(),
			" | 未合批面组 ",before," → 节点面组 ",surfaces," | 三角 ",triangles)
	return [geom.size(),triangles,surfaces]

func ratios():
	var pairs:=[["米白与墨青",Hud.PAPER,Hud.INK],["金与墨青",Hud.LIGHT,Hud.INK],
		["米白与柿红",Hud.PAPER,Hud.TEA],["米白与青绿",Hud.PAPER,Hud.JADE],
		["地图文字与纸",Hud.MAP_LIGHT,Hud.MAP_INK],["地图终点与纸",Hud.MAP_LIGHT,Hud.MAP_HOT],
		["选项焦点",Hud.LIGHT,Hud.JADE]]
	for row in pairs:
		var a:float=row[1].srgb_to_linear().get_luminance()
		var b:float=row[2].srgb_to_linear().get_luminance()
		var ratio:float=(maxf(a,b)+.05)/(minf(a,b)+.05)
		print("45_CONTRAST | ",row[0]," %.3f 比 1"%ratio)
		check(ratio>=4.5,"对比度 "+str(row[0]))

func run():
	if DisplayServer.get_name()!="headless":
		quit(2)
		return
	m=Module.instantiate()
	root.add_child(m)
	await process_frame
	ratios()
	var state:Dictionary=m.snapshot()
	for label in ["Spawn","rs","D","W","F","P","D44_45_turn","D40_45_turn","B","A"]:
		var point:Vector3=m.routes.coords[label]
		m.set_focus(point+m.HOME)
		var full:Array=[]
		for lite in [false,true]:
			m.set_low_detail(lite)
			await process_frame
			var results:=measure(label,lite)
			if lite:
				check(results[1]<full[1],"切到低档后三角面没有减少 "+label)
			else:
				full=results
			check(m.snapshot()==state and not m.blocked(point+m.HOME),"切档影响档案或行走面")
	m.set_low_detail(false)
	check(m.art.failures.is_empty(),"材料或模型读取异常")
	print("45_BATCH | 合计核对 ",checked_groups," 批次，",checked_items," 个静态实例变换，CPU 重组位置最大差 %.7f 米"%err,
		  " | 引擎回读相符 ",reads,"，虚拟驱动只回单位矩阵 ",dummy," | 实际材质种数 ",materials.size())
	print("45_BUDGET | 10 个关注点 × 2 档，含视野外活跃切片，排除独立服务、常驻口和轮子 | 静态内存抽样 %.2f MiB"%(peak/1048576.),
		  " | 未取得 GPU 可见面数、提交次数、显存和显示帧时")
	var used:Array=m.art.opened.keys()
	used.sort()
	print("45_LOADED | "," ".join(used))
	m.queue_free()
	await process_frame
	await process_frame
	print("45_BUDGET_OK" if not failures else "45_BUDGET_FAIL"," | ",checks," 项，失败 ",failures)
	quit(1 if failures else 0)
