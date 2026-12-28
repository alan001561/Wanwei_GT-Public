extends SceneTree
## 场景级测试。交互经演示层，行进经同一 stride，存档只在 tests/.21test/ 下。
const Demo = preload("res://demo/21_guest.tscn")
const Land = preload("res://districts/glass_deep/21_mossdelta/21_land.gd")
const Trip = preload("res://districts/glass_deep/21_mossdelta/21_catch.gd")
const Court = preload("res://districts/glass_deep/21_mossdelta/21_court.gd")
const Routes = preload("res://tests/21_routes.gd")
const O := Land.O
var guest
var z
var checks := 0
var failures := 0
var wading := 0.
var total := 0.
var steps := 0
var tally := {}
var tag:="run_%d_%d"%[int(Time.get_unix_time_from_system()),Time.get_ticks_usec()]
var start := 0
var water_probes := 0
var actor_samples := 0
var voices:=[]
var max_depth := 0.
var min_depth := 999.
var missing := 0

func _initialize() -> void:
	call_deferred("run")

func expect(cond:bool,reason:String) -> bool:
	checks+=1
	if not cond:
		failures+=1
		if failures<=24:print("失败 | ",reason)
	return cond

func boot() -> void:
	guest=Demo.instantiate()
	guest.test_mode=true
	guest.save.testing(tag)
	root.add_child(guest)
	z=guest.zone
	guest.set_physics_process(false)
	z.set_physics_process(false)
	await physics_frame
	await physics_frame
	expect(guest.feet.position==O,"新实例初始坐标")
	expect(z.catch.stage==0,"新实例启动时不偷读进度")
	expect(z.court.trap.is_inside_tree(),"实物笼未进树")
	for stream in guest.audio.sounds.values(): voices.append(weakref(stream))

func close_guest() -> void:
	guest.audio.release_voices()
	await process_frame
	guest.queue_free()
	await process_frame
	await process_frame
	guest=null
	z=null

func run() -> void:
	start=Time.get_ticks_msec()
	print("21 · 碧苔洄泽 | GT-D1.0 | ",Engine.get_version_info().string," / ",DisplayServer.get_name())
	print("自动测试使用独立演示实场景、真实网格射线和本次唯一测试档。无 GPU 与真人画面。")
	await boot()
	print("启动耗时 %d ms，静态内存 %.2f MiB"%[Time.get_ticks_msec()-start,OS.get_static_memory_usage()/1048576.])
	var saved:Dictionary=guest.save.read_saved()
	expect(saved.is_empty() and guest.save.last_error=="没有本地旅程","空档应提示新旅程")
	contracts()
	await collision()
	expect(Routes.new().run(z),"三口实走、六棚、双季短线")
	shores()
	await journey()
	await controls()
	await close_guest()
	var until:=Time.get_ticks_msec()+1000
	while Time.get_ticks_msec()<until and voices.any(func(a):return a.get_ref()!=null):
		await create_timer(.045,true,false,true).timeout
	var alive:int=voices.filter(func(a):return a.get_ref()!=null).size()
	print("场景退场 | ",voices.size()," 个声音弱引用，释放后仍在 ",alive)
	expect(alive==0,"声音对象仍在")
	var done:=Time.get_ticks_msec()-start
	print("结束 | 断言 %d，异常 %d，已实际步进 %d 次，短线 %.3f m，耗时 %d ms，峰值静态分配 %.2f MiB"%[checks,failures,steps,total,done,OS.get_static_memory_peak_usage()/1048576.])
	print("21_VERIFY_OK" if failures==0 else "21_VERIFY_FAILED")
	quit(0 if failures==0 else 1)

func contracts() -> void:
	for name in ["set_focus","set_night","set_low_detail","floor_height","blocked","anchors","set_gate_open","snapshot","restore"]:
		expect(z.has_method(name),"未实现 "+name)
	expect(z.position==Vector3.ZERO,"宿主偏移不应出现在本区根")
	expect(z.get_node("Spawn") is Marker3D and z.get_node("Return") is Marker3D,"二个入口标记")
	var d:float=z.get_node("Return").position.distance_to(O)
	expect(d>=4. and d<=12.,"返回点距离")
	for j in range(96):
		for r in [0.,1.,2.,3.,4.]:
			var p:=O+Vector3(cos(TAU*j/96.),0,sin(TAU*j/96.))*float(r)
			expect(absf(z.floor_height(p)-O.y)<.0001 and not z.blocked(p),"安全地坪 %s"%p)
	for i in range(45):
		for x in [-1.5,0.,1.5]:
			var p:=O+Vector3(x,0,float(i)/5.)
			expect(not z.blocked(p),"渡口进出线 %s"%p)
	var cells:={}
	for ix in range(24,40):
		for iz in range(56,72):
			var p:=Vector3(ix*256-16384,-228,iz*256-16384)
			var c:=Land.address(p)
			expect(c==Vector2i(ix,iz) and Land.inside(p),"半开寻址 %s"%c)
			cells[c]=true
	expect(cells.size()==256,"地址总数")
	for bad in [Vector3(-6144.,-228.,0.),Vector3(-10000.,-228.,2048.),Vector3(-8192.,-96.,0.),Vector3(-8192.,-680.1,0.),Vector3(-9999.,-210.,-1650.),Vector3(NAN,-216.,0.)]:
		expect(z.floor_height(bad)==-INF and z.blocked(bad),"区外或封岩不得落地 %s"%bad)
	var anchors:Dictionary={}
	for a in z.anchors():
		expect(a.has("id") and a.has("position") and a.has("kind"),"锚点缺项")
		expect(not anchors.has(a.id),"锚点重复 "+a.id)
		if a.kind!="gate": expect(a.id.begins_with("21_mossdelta/"),"业务锚点前缀")
		anchors[a.id]=a.position
	for id in Land.GATES:
		expect(anchors.has(id) and anchors[id]==Land.GATES[id][0]+O,"边口位置 "+id)
		expect(z.get_node(id) is Marker3D,"边口标记 "+id)
		var out:Vector3=-z.get_node(id).basis.z
		expect(out.distance_to(Land.GATES[id][1])<.0001,"方向 "+id)
		expect(not z.land.gate_open[id],"边口初始状态 "+id)
		var err:=seam(id)
		expect(err=="","接缝不符 "+err)
		var p:Vector3=O+Land.GATES[id][0]-Land.GATES[id][1]*4.0
		expect(z.blocked(p),"默认边界保护 "+id)
		z.set_gate_open(id,true)
		expect(not z.blocked(p) and not z.water.stops[id][0].visible,"开关未解除 "+id)
		z.set_gate_open(id,false)
		expect(z.blocked(p),"关闭后未恢复 "+id)
	var chosen="D21_22"
	var part:MeshInstance3D=z.water.path_meshes[chosen][-1]
	var rim:MeshInstance3D=part.get_parent().get_node("21_蚀拱")
	var good_mesh:ArrayMesh=rim.mesh
	var arrays:=good_mesh.surface_get_arrays(0)
	var before:Vector3=z.water.ends[chosen][3]
	var points:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX].duplicate()
	var moved:=-1
	for j in range(points.size()):
		if points[j].distance_to(before)<.0001:
			moved=j
			points[j]+=Vector3.UP*.001
	expect(moved>=0,"缺少待故障注入的实拱顶点")
	arrays[Mesh.ARRAY_VERTEX]=points
	var bent:=ArrayMesh.new()
	bent.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	bent.surface_set_material(0,good_mesh.surface_get_material(0))
	rim.mesh=bent
	var msg:=seam(chosen)
	var measured_mm:float=before.distance_to(rim.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX][moved])*1000.
	expect(msg.contains("D21_22") and msg.contains("[3]") and absf(measured_mm-1.0)<.002,"未定位毫米故障 "+msg)
	rim.mesh=good_mesh
	expect(seam(chosen).is_empty(),"毫米故障未恢复")
	print("接口 | 九接口、%d 地址、%d 锚点、净坪与三口。测试中替换末段拱顶网格注错 %s，已恢复。"%[cells.size(),anchors.size(),msg])

func seam(id:String) -> String:
	var p:Vector3=Land.GATES[id][0]
	var axis:=Vector3.BACK if id=="D21_22" else Vector3.RIGHT
	var row:Array=z.water.ends[id]
	var parts:Array=z.water.path_meshes[id]
	var shell:MeshInstance3D=parts[-1].get_parent().get_node("21_蚀拱")
	var drawn:PackedVector3Array=shell.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var collision_pts:PackedVector3Array=shell.get_node("21_实体/21_同面").shape.get_faces()
	var curve:=[Vector2(-6,0),Vector2(-6,7),Vector2(-4,9),Vector2(0,10),Vector2(4,9),Vector2(6,7),Vector2(6,0)]
	for j in range(7):
		var expected:Vector3=p+axis*curve[j].x+Vector3.UP*curve[j].y
		var dist:=INF
		var closest:=-1
		for k in range(drawn.size()):
			var test:=expected.distance_to(drawn[k])
			if test<dist:
				dist=test
				closest=k
		if dist>.00025:return "%s 实网格剖面[%d] 顶点 %d 偏差 %.3f mm"%[id,j,closest,dist*1000.]
		if expected.distance_to(row[j])>.00025 or not collision_pts.has(expected):return "%s 碰撞剖面[%d] 不一致"%[id,j]
	var mesh:ArrayMesh=parts[-1].mesh
	var a:=mesh.surface_get_arrays(0)
	if mesh.surface_get_material(0).resource_name!="deep_slate_01":return id+" 材质"
	for offset in [-6,-3,0,3,6]:
		var v:Vector3=p+axis*offset
		var index:int=a[Mesh.ARRAY_VERTEX].find(v)
		if index<0:return id+" 边缘错位 "+str(offset)
		if a[Mesh.ARRAY_NORMAL][index].distance_to(Vector3.UP)>.0004:return id+" 法线 "+str(offset)
		for inward in [0.01,3.,7.,10.,16.]:
			var x:Vector3=v-Land.GATES[id][1]*inward
			if absf(z.land.floor_local(x)-p.y)>.00026:return id+" 平坡 "+str(inward)
	return ""

func ray(from:Vector3,to:Vector3) -> Dictionary:
	return z.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,to,1))

func collision() -> void:
	for id in Land.GATES:
		var n:Vector3=Land.GATES[id][1]
		var p:Vector3=O+z.land.landing[id]+Vector3.UP
		var h:=ray(p-n*1.5,p+n*1.5)
		expect(not h.is_empty(),"终点静态防护 "+id)
		z.set_gate_open(id,true)
		await physics_frame
		expect(ray(p-n*1.5,p+n*1.5).is_empty(),"开门未解除碰撞 "+id)
		z.set_gate_open(id,false)
		await physics_frame
		expect(not ray(p-n*1.5,p+n*1.5).is_empty(),"重锁缺碰撞 "+id)
	for b in z.land.bridges:
		var p:=O+Vector3(b.mid,0.,b.z)
		var top:float=O.y+z.land.deck(b,b.mid)
		var bed:float=O.y+z.land.grid(b.mid,b.z)
		var u:=Vector3(p.x,top,p.z)
		var d:=Vector3(p.x,bed,p.z)
		expect(absf(z.floor_height(u)-u.y)<.0005 and absf(z.floor_height(d)-d.y)<.0005,"桥上桥下选层")
		var above:=ray(u+Vector3.UP*1.3,u-Vector3.UP*.23)
		var below:=ray(d+Vector3.UP*1.52,d-Vector3.UP*.12)
		var under:=ray(d+Vector3.UP*1.7,u-Vector3.UP*.06)
		expect(not above.is_empty() and absf(above.position.y-u.y)<.019,"桥面可见面 "+str(u))
		expect(not below.is_empty() and absf(below.position.y-d.y)<.002,"桥下床面 "+str(d))
		expect(not under.is_empty() and absf(under.position.y-top+.16)<.009,"桥底实体厚度")
		var q:=Vector3(b.mid,0.,b.z-3.)
		q.y=z.land.grid(q.x,q.z)
		var done:=false
		# 先在枯水季检验桥下可通行层。
		for j in range(52):
			var n:Vector3=z.stride(q+O,Vector3.BACK*.125,false)-O
			if n==q: break
			if absf(n.y-z.land.grid(n.x,n.z))>.003:failures+=1;break
			q=n
			if q.z>b.z+2.8:done=true;break
		expect(done,"桥下通行受阻 "+str(b.z))
		print("桥 | Z %s m，上下层差 %.3f m，桥下徒涉 %s"%[b.z,top-bed,done])
	var sill:Vector3=O+z.land.huts[0].p+Vector3.UP
	expect(not ray(sill,sill+Vector3.FORWARD*5.).is_empty(),"蒸棚后壁缺实体")
	expect(not ray(sill,sill+Vector3.UP*6.).is_empty(),"蒸棚挑空上方缺屋顶")
	expect(not z.blocked(sill-Vector3.UP),"蒸棚门内不可落脚")
	var hearth:Vector3=sill+Vector3.FORWARD*1.26
	expect(z.blocked(hearth-Vector3.UP),"竹甑占位失效")

func _probe_water() -> void:
	for mesh in z.water.basins:
		var data:Array=mesh.mesh.surface_get_arrays(0)
		var vertices:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
		var dd:PackedVector2Array=data[Mesh.ARRAY_TEX_UV2]
		for i in range(0,vertices.size(),13):
			var v:=vertices[i]
			var h:float=z.land.surface(v.x,v.z)
			if not is_finite(h):continue
			var flood:=.39 if z.catch.wet else 0.
			expect(absf(v.y+flood-h)<.0003,"水位顶点 "+str(v))
			expect(absf(maxf(dd[i].x+flood,0.)-z.land.depth_at(v.x,v.z))<.004,"渲染深度 "+str(v))
			water_probes+=1

func _animal_probe(t:float) -> void:
	z.shoal.update(t,Vector3.ZERO,false,true)
	for tuple in z.shoal.swimmers:
		var shape:MeshInstance3D=tuple[0]
		if not shape.visible:missing+=1; continue
		var p:=shape.position
		var s:float=tuple[3]
		for offset in [Vector3.ZERO,Vector3(.295,.074,0),Vector3(-.258,-.076,0),Vector3(.08,0,.132),Vector3(.08,0,-.132)]:
			var v:Vector3=p+shape.basis*offset
			var lower:float=z.land.grid(v.x,v.z)
			var upper:float=z.land.surface(v.x,v.z)
			expect(v.y>lower+.002 and v.y<upper-.002,"鱼虾越过水岸 "+str(v))
		expect(s>0.,"鱼虾比例")
		actor_samples+=1

func shores() -> void:
	var before:Dictionary=z.snapshot()
	var stance:Vector2=z.SHORT[2]
	var launch:=O+Vector3(stance.x,z.land.grid(stance.x,stance.y),stance.y)
	expect(z.act(launch,"drop").changed,"浅深往返前应在挑架放下真笼")
	for tween in z.court.clips:
		if tween.is_valid():tween.custom_step(1.)
	var deployed:Dictionary=z.snapshot()
	var capture:=0.
	var crosses:=0
	var basin_seasons:=[]
	for wet in [false,true]:
		var st:=deployed.duplicate(true)
		st.wet=wet
		expect(z.restore(st),"回水改季")
		var dry_count:=0
		for i in [1,2]:
			var zz:float=-55. if i==1 else 51.
			var cx:=Land.axis(i,zz)
			for dx in range(8,19):
				if z.land.depth_at(cx+dx,zz)>.02:dry_count+=1
		basin_seasons.append(dry_count)
		_probe_water()
		var original:Vector3=z.court.basket_floor
		var highest:float=z.land.surface(original.x,original.z)
		expect(highest>original.y+.50,"笼腹应入水")
		expect(absf(original.y-z.land.grid(original.x,original.z)-.025)<.0001,"笼底与河床")
		if not wet:capture=highest
		else:expect(absf(highest-capture-.39)<.0001,"丰枯水位差")
		for lap in range(5):
			var p:=O+Vector3(8.,z.land.grid(8.,-55.),-55.)
			var stopped:=false
			var approached:=false
			var samples:=0
			var shallow:=p
			for j in range(131):
				var q:Vector3=z.stride(p,Vector3.LEFT*.096,false)
				var wet_info:Dictionary=z.foot_info(p)
				min_depth=minf(min_depth,wet_info.depth)
				max_depth=maxf(max_depth,wet_info.depth)
				approached=approached or wet_info.depth>.89
				if q==p:
					stopped=true
					expect(z.land.depth_at(p.x-O.x-.13,p.z)>z.LIMIT,"应在深水临界停步")
					break
				samples+=1
				p=q
				z.set_focus(p)
				if j==1:z.set_low_detail(lap%2==1)
				if j%7==0:_animal_probe(lap*23.+j*.13+(11. if wet else 0.))
			expect(stopped and approached,"未试到深潭边")
			for j in range(samples):
				p=z.stride(p,Vector3.RIGHT*.096,false)
			expect(p.distance_to(shallow)<.04,"临界处未能退回浅滩 "+str(p-shallow))
			expect(z.court.basket_floor==original and z.court.trap.position.distance_to(original)<.0001,"往返后笼位漂移")
			expect(z.court.tether.visible and not z.court.cord_node.visible,"水面往返时索具状态")
			var real_bounds:AABB=z.court.trap.transform*z.court.trap.mesh.get_aabb()
			expect(absf(real_bounds.position.y-z.land.grid(original.x,original.z))<.012,"高低档笼底接触")
			expect(not z.act(launch,"lift").changed and z.catch.stage==1 and z.catch.grant()==0,"不能在来回涉水时反复领虾")
			crosses+=1
	expect(basin_seasons[1]>basin_seasons[0],"两处季节滩没有淹没变化")
	expect(actor_samples>500,"水生物采样不足")
	expect(z.restore(before),"未恢复季节")
	z.set_low_detail(false)
	var fry:Dictionary={}
	for row in z.shoal.swimmers:fry[row[1]]=true
	print("水线 | 放笼后双季往返 %d 次，脚下 %.3f 至 %.3f m，水面顶点 %d，淹没采样 %s。逐次核网格落点、湿索、提前起笼和空收获。"%[crosses,min_depth,max_depth,water_probes,basin_seasons])
	print("鱼虾 | 群落 %d，活动样本 %d，因空间不足自动隐去 %d，按躯干、尾鳍、须端核对。"%[fry.size(),actor_samples,missing])

func walk(path:Array,title:String) -> bool:
	var before:=total
	for item in path:
		var target:Vector2=item
		var counter:=0
		while true:
			var p:Vector3=guest.feet.position
			var d:=target-Vector2(p.x-O.x,p.z)
			if d.length()<.002:break
			var q:Vector3=z.stride(p,Vector3(d.x,0,d.y).limit_length(.11),false)
			if q==p or counter>650:
				expect(false,"路线受阻 "+title+" 地点 "+str(p-O)+" 目标 "+str(target))
				return false
			guest.feet.position=q
			z.set_focus(q)
			z._physics_process(.025)
			guest._update_guide()
			total+=p.distance_to(q)
			steps+=1
			counter+=1
			if z.foot_info(q).wet:wading+=p.distance_to(q)
			if steps%6==0:
				var hit:=ray(q+Vector3.UP*.18,q-Vector3.UP*.185)
				expect(not hit.is_empty() and absf(hit.position.y-q.y)<.06,"短线脚底 "+str(q-O))
	print("实走 | ",title," %.3f m  落点 "%(total-before),guest.feet.position-O)
	return true

func gesture(verb:String,target:int,changed:bool) -> bool:
	var info:Dictionary=z.context(guest.feet.position)
	if not expect(info.get("verb","")==verb,"期望 "+verb+" 实际 "+str(info)):return false
	var result:Dictionary=guest.interact()
	var valid:bool=result.get("ok",false) and result.get("changed",false)==changed and z.catch.stage==target
	expect(valid,"操作 "+verb+" 得到 "+str(result)+" 进度 "+str(z.catch.stage))
	if result.get("changed",false):tally[verb]=int(tally.get(verb,0))+1
	print("交互 | ",verb," → ",z.catch.stage,"  改变 ",result.get("changed",false),"  ",result.get("text",""))
	return valid

func journey() -> void:
	guest.new_trip()
	expect(not z.act(O,"lift").ok and z.catch.grant()==0,"隔空起笼")
	var short:Array=z.SHORT.duplicate()
	if not walk(short.slice(0,3),"入口至灯下"):return
	if not gesture("drop",1,true):return
	# 以真实 Tween 前进，检查水下网格，之后在新实例中恢复笼位。
	for tween in z.court.clips: tween.custom_step(1.)
	expect(z.court.trap.position.distance_to(z.court.basket_floor)<.001,"放笼网格没有入水")
	expect(z.court.tether.visible and not z.court.cord_node.visible,"下笼绳索状态")
	expect(not z.act(guest.feet.position,"drop").ok,"重发下笼动作")
	gesture("lift",1,false)
	expect(guest.store(),"存下水笼 "+guest.save.last_error)
	await close_guest()
	await boot()
	expect(guest.load_saved() and z.catch.stage==1,"下笼存退重进 "+guest.save.last_error)
	expect(z.court.trap.position.distance_to(z.court.basket_floor)<.001,"读档笼位")
	if not walk(short.slice(3),"跨砂洲到叶背"):return
	gesture("watch",2,true)
	gesture("watch",2,false)
	expect(z.court.caged.visible,"青虾未入笼")
	expect(z.court.caged.get_child_count()==3,"笼中三尾")
	var back:=short.slice(2)
	back.reverse()
	if not walk(back,"回水带倒走返笼"):return
	gesture("lift",3,true)
	gesture("lift",3,false)
	for _j in range(10):expect(not z.act(guest.feet.position,"lift").changed and z.catch.grant()==1,"重复收获")
	expect(guest.store(),"起笼时存档 "+guest.save.last_error)
	var original:Dictionary=z.snapshot()
	var bad:=original.duplicate(true)
	bad.erase("plates")
	expect(not z.restore(bad) and z.snapshot()==original and z.catch.last_error.contains("plates"),"缺字段时内存不应变动")
	print("注错 | 内存读档 ",z.catch.last_error,"  保持原状态")
	expect(guest.store(),"保存冗余代")
	expect(guest.save.inject_missing_field("harvests"),"故障注入失败")
	await close_guest()
	await boot()
	expect(guest.load_saved() and z.catch.stage==3 and guest.save.last_error.contains("harvests"),"磁盘缺字段回退 "+guest.save.last_error)
	print("注错 | ",guest.save.last_error,"  剩余收获 ",z.catch.grant())
	gesture("lift",3,false)
	if not walk(z.COOK,"入棚找竹甑"):return
	gesture("cook",4,true)
	gesture("cook",4,false)
	z._physics_process(1.24)
	expect(guest.store(),"保存蒸制中的剩余时间 "+guest.save.last_error)
	await close_guest()
	await boot()
	expect(guest.load_saved() and z.catch.stage==4 and absf(z.catch.elapsed-1.24)<.0001,"蒸时重进 "+guest.save.last_error)
	z._physics_process(2.2)
	expect(z.catch.stage==4,"提前出锅")
	z._physics_process(.17)
	expect(z.catch.stage==5 and z.court.hot.visible and not z.court.dish.visible,"未出锅")
	expect(z.court.hot.get_child_count()==4 and z.court.dish.get_child_count()==4,"甑上、桌上同为一盘三尾")
	if not walk([Vector2(23,-53)],"出锅后暂离蒸棚"):return
	expect(not z.act(guest.feet.position,"take").ok and not z.catch.packed and z.court.hot.visible,"离棚不能隔空取菜")
	expect(not z.act(O+Vector3(-1.72,0,7.62),"serve").changed and z.catch.stage==5,"没取菜不能上席")
	expect(guest.store(),"待取菜存档")
	await close_guest()
	await boot()
	expect(guest.load_saved() and z.catch.stage==5 and z.court.hot.visible and not z.catch.packed,"读档后热虾应仍在蒸甑上")
	if not walk([Vector2(23,-58)],"回到甑前取菜"):return
	gesture("take",5,true)
	gesture("take",5,false)
	expect(z.catch.packed and not z.court.hot.visible and not z.court.dish.visible,"提篓与灶台同时出现成品")
	expect(guest.store() and guest.load_saved() and z.catch.packed and not z.court.hot.visible,"携带中恢复")
	gesture("take",5,false)
	if not walk(z.HIGH,"北桥高路归席"):return
	gesture("serve",6,true)
	gesture("serve",6,false)
	expect(z.court.dish.visible and z.court.table_lamp.visible and not z.court.hot.visible,"食案或留灯没有改变")
	expect(z.read_note(guest.feet.position)!="","归席手记")
	expect(walk([Vector2(0,7)],"食案回渡口"),"渡口不可达")
	gesture("return",6,false)
	var end:Dictionary=guest.interact()
	expect(end.get("verb","")=="end" and end.get("ok",false),"二次确认未存退")
	await close_guest()
	await boot()
	expect(guest.load_saved() and z.catch.stage==6,"归席终档无法载入 "+guest.save.last_error)
	expect(z.snapshot().harvests==1 and z.snapshot().plates==1 and z.court.dish.visible and z.court.table_lamp.visible and "0" in z.catch.notes,"终档物品、次数或留灯")
	expect(tally=={"drop":1,"watch":1,"lift":1,"cook":1,"take":1,"serve":1},"结算计数 "+str(tally))
	print("存退 | 重建演示场景五次。读回归席 ",z.snapshot(),"，涉水 %.3f m"%wading)

func controls() -> void:
	guest.new_trip()
	var e:=InputEventKey.new()
	e.pressed=true
	e.physical_keycode=KEY_W
	guest.has_focus=true
	guest._input(e)
	for i in range(44):guest._physics_process(1./60.)
	expect(guest.feet.position.z<-1.,"键盘行走")
	guest._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	var last:Vector3=guest.feet.position
	guest._physics_process(.1)
	expect(guest.feet.position==last and guest.held.is_empty() and guest.axes.is_empty(),"失焦持续移动")
	guest._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	guest._command(KEY_L)
	expect(z.low and z.court.trap.mesh.resource_name=="21_trap_lo" and z.water.basins[0].visible,"精简档缺关键物件")
	guest._command(KEY_N)
	expect(z.catch.night==1. and guest.day_amt==1. and z.materials.river.get_shader_parameter("dusk")==1.,"夜间切换")
	guest._command(KEY_L)
	expect(not z.low and z.court.trap.mesh.resource_name=="21_trap","精细档未恢复")
	guest._command(KEY_N)
	guest._command(KEY_B)
	for stream in guest.audio.loops.values():expect(stream.stream_paused,"静音未停止循环")
	guest._command(KEY_B)
	for stream in guest.audio.sounds.values():
		expect(not stream.stereo and stream.get_length()>.1 and stream.mix_rate==24000,"音频格式")
	var models:Array=z.court.used.keys()
	models.sort()
	print("母件 | 已挂场景的模型去重 ",models.size()," 件 ",models)
	expect(models.size()==23,"原创资源实际挂载计数")
	guest._command(KEY_M)
	expect(guest.hud.map_open,"泽图")
	await process_frame
	guest._command(KEY_ESCAPE)
	expect(not guest.hud.map_open and guest.touch.is_empty(),"收图未清理触摸")
	print("演示 | 键盘、失焦、泽图、昼夜、高低档与静音开关。音频 ",guest.audio.sounds.size(),"，手记 ",Court.TRACES.size(),"。")
