extends RefCounted

const T=preload("res://districts/glass_deep/39_bronzespring/39_topology.gd")
const K=preload("res://districts/glass_deep/39_bronzespring/39_kitchen.gd")
const Play=preload("res://tests/39_guest.gd")
const Contact=preload("res://tests/39_contact.gd")
const EXTERN:={
	"D38_39":[Vector3(2048,-288,-12896),Vector3.LEFT,Vector3.BACK],
	"D39_40":[Vector3(6144,-312,-11808),Vector3.RIGHT,Vector3.BACK],
	"D39_44":[Vector3(4320,-300,-10240),Vector3.BACK,Vector3.RIGHT]}
const OUTLINE:=[Vector2(-6,0),Vector2(-6,7),Vector2(-4,9),Vector2(0,10),Vector2(4,9),Vector2(6,7),Vector2(6,0)]
var test:Play
var part
var space:PhysicsDirectSpaceState3D
var _features:Dictionary={}

func _init(user:Play) -> void:
	test=user
	part=test.app.part
	space=part.get_world_3d().direct_space_state

func expect(valid:bool,label:String) -> void:
	test.expect(valid,label)

func ray(from:Vector3,to:Vector3,mask:int) -> Dictionary:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(from,to,mask))

func contract() -> void:
	# 在低档切换和补全材质检查之前记录实际装配。预读的目录条目不算实例。
	var inventory:Dictionary={"models":part.library.unique_instantiated.keys(),"textures":part.library.textures.keys(),"materials":part.library.surfaces.keys(),"sound":test.app.sounds.waves.keys()}
	for key in inventory:inventory[key].sort()
	print("39_INVENTORY ",JSON.stringify(inventory))
	var methods:=["set_focus","set_night","set_low_detail","floor_height","blocked","anchors","set_gate_open","snapshot","restore"]
	for method in methods:expect(part.has_method(method),"接口 "+method)
	expect(part.transform==Transform3D.IDENTITY,"模块根零位不加主机变换")
	expect(part.find_children("*","Camera3D",true,false).is_empty(),"模块内部无主相机")
	expect(part.find_children("*","WorldEnvironment",true,false).is_empty(),"模块不设全局环境")
	expect(part.get_node("Spawn") is Marker3D and part.get_node("Spawn").position==Vector3(4096,-228,-12288),"独立 Spawn")
	var back:Vector3=part.get_node("Return").position
	expect(part.get_node("Return") is Marker3D and back.distance_to(T.BASE)>=4. and back.distance_to(T.BASE)<=12.,"Return 安全间距")
	var faults:=0
	var count:=0
	for i in 33:
		for j in 33:
			var d:=Vector3(i-16,0,j-16)*.25
			if d.length()>4.:continue
			var p:=T.BASE+d
			if absf(part.floor_height(p)-p.y)>.001 or part.blocked(p):faults+=1
			count+=1
	for j in 41:
		for i in 13:
			var p:=T.BASE+Vector3((i-6)*.25,0,j*.25)
			if part.blocked(p):faults+=1
			count+=1
	expect(faults==0,"安全地坪及三米入口实采")
	var cells:Dictionary={}
	for i in range(16):
		for j in range(16):
			var p:=Vector3(2048+256*i,-228,-14336+256*j)
			var key:=T.address(p)
			expect(key==Vector2i(72+i,8+j) and T.in_bounds(p),"地址 "+str(key))
			cells[key]=true
	for p in [Vector3(6144,-312,-11808),Vector3(4320,-300,-10240),Vector3(2047.9,-288,-12896),Vector3(4096,-96,-12288),Vector3(4096,-680.1,-12288),Vector3(4096,-228,-13932)]:
		expect(part.floor_height(p)== -INF and part.blocked(p),"半开边界或岩体无落脚面 "+str(p))
	expect(cells.size()==256 and T.address(Vector3(2048.,0.,-14336.01))==Vector2i(72,7),"含首尾寻址与负向取整")
	var ids:Dictionary={}
	for item in part.anchors():
		expect(item.has("kind") and item.has("position") and item.has("id"),"锚点必要字段")
		expect(item.id in EXTERN or item.id.begins_with(K.PREFIX),"锚点归属 "+item.id)
		expect(not ids.has(item.id),"锚点唯一 "+item.id)
		ids[item.id]=item
	for gate in EXTERN:expect(ids.has(gate),"登记通口 "+gate)
	var before:Dictionary=part.snapshot()
	var copy:=before.duplicate(true)
	copy.fires[1]=41.
	expect(part.snapshot().fires[1]==22.,"快照嵌套值无引用泄漏")
	part.set_gate_open("D00_00",true)
	expect(part.topology.gates_open.size()==3,"无未知通口")
	print("契约 · 九接口，锚点 %d，地址 %d，实际地层分块 %d，安全坪与进出线 %d 样本，异常 %d"%[ids.size(),cells.size(),part.land.land_meshes.size(),count,faults])

func _mesh_points() -> Dictionary:
	var actual:Dictionary={}
	for k in EXTERN:actual[k]={}
	for node in part.land.land_meshes.values():
		var mesh:ArrayMesh=node.mesh
		for s in mesh.get_surface_count():
			if mesh.surface_get_name(s)!="39_deep_slate_01":continue
			var mat:StandardMaterial3D=mesh.surface_get_material(s)
			expect(mat.resource_name=="39_deep_slate_01","冻结截面实材质槽")
			var verts:PackedVector3Array=mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
			for v in verts:
				var here:Vector3=v+node.position
				for id in EXTERN:
					if here.distance_to(EXTERN[id][0])<22.:actual[id][here]=true
	return actual

func seams() -> void:
	var actual:=_mesh_points()
	var ref:Dictionary=part.land.seams
	var original:Array=part.land.check_seams()
	expect(original.is_empty(),"冻结断面初次检查 "+str(original))
	for id in EXTERN:
		var gate:Marker3D=part.get_node(id)
		var edge:Vector3=EXTERN[id][0]
		var outside:Vector3=EXTERN[id][1]
		var transverse:Vector3=EXTERN[id][2]
		expect(gate.position==edge and (-gate.basis.z).is_equal_approx(outside),id+" 原点与朝向")
		var tested:=0
		for d in [0.,10.,16.]:
			var centre:Vector3=edge-outside*d
			for offset in [-6,-3,0,3,6]:
				var p:Vector3=centre+transverse*offset
				expect(actual[id].has(p),id+" 真实贴图地面顶点 "+str(p))
				tested+=1
			for j in OUTLINE:
				var p:Vector3=centre+transverse*j.x+Vector3.UP*j.y
				expect(actual[id].has(p),id+" 真实顶拱端点 "+str(p))
				tested+=1
		for d in [.12,1.,4.,8.,11.,13.,15.6]:
			for offset in [-5.928,-3.,.0,3.,5.928]:
				var p:Vector3=edge-outside*d+transverse*offset
				expect(absf(part.floor_height(p)-edge.y)<.0002,id+" 同高平缓接应段 "+str(p))
				var down:=ray(p+Vector3.UP*.598,p-Vector3.UP*.6,1)
				expect(not down.is_empty() and absf(down.position.y-edge.y)<.00021 and down.normal.dot(Vector3.UP)>.9999,id+" 实测物理地坪及法线")
				if absf(d-10.)>=2.:
					var up:=ray(p+Vector3.UP*.126,p+Vector3.UP*6.98,2)
					expect(up.is_empty(),id+" 七米净空")
		expect(part.blocked(edge-outside*10.) and part.blocked(edge-outside*3.),id+" 默认封口")
		expect(not part.blocked(edge-outside*11.) and part.land.gate_stops[id].visible,id+" 本侧可折返")
		var inside:=edge-outside*12.+Vector3.UP*1.1
		var direct:=ray(inside,inside+outside*4.,2)
		expect(not direct.is_empty(),id+" 实体界绳")
		part.set_gate_open(id,true)
		await test.tree.physics_frame
		expect(not part.blocked(edge-outside*10.) and not part.blocked(edge-outside*.691),id+" 宿主启用通口")
		expect(ray(inside,inside+outside*4.,2).is_empty() and not part.land.gate_stops[id].visible,id+" 开口视觉及实体同时解除")
		var s:Dictionary=part.snapshot()
		part.set_gate_open(id,false)
		await test.tree.physics_frame
		expect(part.restore(s) and part.blocked(edge-outside*10.),id+" 读档不能冒充宿主开口")
		print("接缝 ",id," · 真实网格 %d 处，地坪 35 处，归零坡度、净高、默认关闭、宿主开关与返回"%tested)
	# 直接改检查器的输入副本。误差进入同一定位器，现场数据不被永久破坏。
	var altered:Dictionary=ref.duplicate(true)
	altered.D39_40.end.floor[2]+=Vector3.UP*.001
	var faults:Array=part.land.check_seams(altered)
	expect(faults.size()==1 and faults[0].begins_with("D39_40.end.floor[2]"),"毫米反例精确定位")
	print("反例 · 抬升 1.000 毫米，浮点实测 ",faults,"。回读原截面剩余 ",part.land.check_seams().size()," 项")
	expect(part.land.check_seams().is_empty(),"毫米反例恢复")

func dual_layers() -> void:
	var top:=T.BASE+Vector3(0,8.11,-130.)
	var bottom:=T.BASE+Vector3(0,-7.75,-130.)
	for p in [top,bottom]:
		expect(absf(part.floor_height(p+Vector3.UP*1.56)-p.y)<.002,"上下层选择 "+str(p))
		expect(not part.blocked(p),"上下层均可走 "+str(p))
		var hit:=ray(p+Vector3.UP*1.75,p-Vector3.UP,1)
		expect(not hit.is_empty() and absf(hit.position.y-p.y)<.003,"物理层与返回高度一致")
		expect(ray(p+Vector3(0,1.56,-1.5),p+Vector3(0,1.56,1.5),2).is_empty(),"横穿层高不封死")
	expect(part.floor_height((top+bottom)*.5)== -INF,"半空不可落脚")
	var bad:=0
	for j in range(361):
		var z:float=lerpf(-12059.,-12073.,j/360.)
		var p:=Vector3(4096,-234.,z)
		var hit:=ray(p+Vector3.UP,p-Vector3.UP,1)
		if hit.is_empty() or absf(hit.position.y-part.floor_height(p))>.002:bad+=1
	expect(bad==0,"沿 x=4096 斜坡复测")
	print("双层 · 梁面 %.3f，梁下 %.3f，垂差 %.3f 米。地址中线 361 次密测漏检 %d"%[top.y,bottom.y,top.y-bottom.y,bad])

func model_changes() -> void:
	expect(part.palace.dings.size()==9 and part.palace.halls.size()==6 and part.palace.cookers.size()==9,"九鼎九灶六院")
	expect(part.palace.story_lights.size()==12 and part.palace.vessels.size()==12,"十二器十二札")
	expect(part.library.unique_instantiated.size()==49,"原件 49 全部实例化")
	var pos:Vector3=part.palace.vessels[0].position
	var prior:Dictionary=part.snapshot()
	part.set_focus(pos)
	part.set_night(1.)
	part.set_low_detail(true)
	var lost:=0
	for model in part.library.placements:
		if not model[0].mesh.resource_name.ends_with("_low"):lost+=1
	expect(lost==0,"全部单件切换低档")
	expect(not part.palace.strip.visible and not part.land.details.visible,"低档拆除饰件")
	expect(part.library.surfaces.paper.emission_energy_multiplier>1.35,"夜间灯纸渐亮")
	part.set_low_detail(false)
	part.set_night(0.)
	expect(not part.palace.vessels[0].mesh.resource_name.ends_with("_low") and part.palace.vessels[0].position==pos,"恢复高档且位置不动")
	expect(part.palace.strip.visible and part.land.details.visible,"精细装饰恢复")
	expect(part.snapshot()==prior,"细节与夜色不改变汤与交付")
	part.set_focus(T.BASE)
	var count:=0
	for key in part.library.recipes:
		var mat:StandardMaterial3D=part.library.material(key)
		if mat.normal_enabled and mat.albedo_texture!=null and mat.normal_texture!=null and mat.roughness_texture!=null:count+=1
	expect(count==part.library.recipes.size(),"所有材质带色、粗糙度、法线")
	expect(part.library.material("wet").roughness<part.library.material("bluestone").roughness,"干湿实材质分离")
	print("模型 · %d 件原件，%d 次放置，低档错配 %d，材质 %d，成对贴图 %d"%[part.library.unique_instantiated.size(),part.library.placements.size(),lost,count,part.library.textures.size()])

func invalid_states() -> void:
	var before:Dictionary=part.snapshot()
	var cases:=[["mix",-1],["mix",2.75],["flow",8],["water_ml",421],["fires",[1,2]],["fires",[NAN,22,22,22,22,22,22,22,22]],["water_c",INF],["servings",7],["schema",45],["touched",4],["delivered",true],["vessel","2"],["owner","other"],["stories",4096]]
	for item in cases:
		var s:Dictionary=before.duplicate(true)
		s[item[0]]=item[1]
		expect(not part.restore(s) and part.snapshot()==before,"坏状态拒绝 "+item[0])
	for k in before:
		var s:Dictionary=before.duplicate(true)
		s.erase(k)
		expect(not part.restore(s) and part.last_restore_error.contains(k),"缺字段定位 "+k)
	expect(part.restore(before),"好档可恢复")
	print("存档防错 · %d 组越界、非数、类型或分支反例，以及 %d 种逐字段缺失"%[cases.size(),before.size()])

func execute() -> void:
	contract()
	await seams()
	dual_layers()
	model_changes()
	Contact.run(test)
	invalid_states()
