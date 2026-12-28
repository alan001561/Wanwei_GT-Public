extends RefCounted
## 从实际物理形状反读接缝。故障注入只改测试实例，结束时回写原始面并再次比对。
const HEAD := Vector3(-8192,-228,4096)
const EXPECTED := {
	"D26_27":[Vector3(-6144,-288,3552),Vector3.RIGHT,Vector3.BACK,"26_throat0"],
	"D21_26":[Vector3(-7520,-288,2048),Vector3.FORWARD,Vector3.RIGHT,"26_throat1"],
	"D26_31":[Vector3(-7520,-300,6144),Vector3.BACK,Vector3.RIGHT,"26_throat2"]}
const ARCH := [Vector2(-6,0),Vector2(-6,7),Vector2(-4,9),Vector2(0,10),Vector2(4,9),Vector2(6,7),Vector2(6,0)]
const PUBLIC := ["set_focus","set_night","set_low_detail","floor_height","blocked","anchors","set_gate_open","snapshot","restore"]
var errors := []
var count := 0
var world: Node3D

func check(ok: bool, what: String) -> void:
	count+=1
	if not ok:
		errors.append(what)
		printerr("失败 · ",what)

func fetch(body: Node3D, prefix: String) -> ConcavePolygonShape3D:
	for shape in body.get_children():
		if str(shape.name).begins_with(prefix+"_"):
			return shape.shape
	return null

func gate_errors(id: String) -> PackedStringArray:
	var req: Array = EXPECTED[id]
	var p: Vector3 = req[0]-HEAD
	var axis: Vector3 = req[1]
	var tangent: Vector3 = req[2]
	var bad:=PackedStringArray()
	var floor_shape:=fetch(world.art.terrain.ground,req[3])
	var wall_shape:=fetch(world.art.terrain.solid,req[3])
	if floor_shape==null or wall_shape==null:
		bad.append(id+" 物理剖面丢失")
		return bad
	var mesh: ArrayMesh=world.art.read_mesh(req[3])
	var deep:=false
	for n in mesh.get_surface_count():
		if mesh.surface_get_material(n).resource_name=="deep_slate_01":
			deep=true
	if not deep: bad.append(id+" 板岩材质标识不符")
	var ground:=floor_shape.get_faces()
	var wall:=wall_shape.get_faces()
	for inward in [0.,5.,10.,16.]:
		for along in [-6,-3,0,3,6]:
			var target: Vector3=p+tangent*along-axis*inward
			var seen:=false
			for vertex in ground:
				var q:=vertex-target
				if absf(q.x)<.0002 and absf(q.z)<.0002:
					seen=true
					if absf(q.y)>.0002:
						bad.append("%s 内进 %.1f 偏移 %d 高差 %.3f m"%[id,inward,along,q.y])
						break
			if not seen: bad.append("%s 缺少地坪样本 %s"%[id,target])
		for point in ARCH:
			var goal: Vector3=p-axis*inward+point.x*tangent+point.y*Vector3.UP
			if not wall.has(goal):
				bad.append(id+" 缺少拱面端点 "+str(goal))
	for i in range(0,ground.size(),3):
		var a:=ground[i]
		var b:=ground[i+1]
		var c:=ground[i+2]
		var normal:=(c-a).cross(b-a).normalized()
		if normal.dot(Vector3.UP)<.9999999:
			bad.append(id+" 路心坡度或法线错误")
			break
	return bad

func ray(p: Vector3, q: Vector3, mask: int) -> Dictionary:
	var query:=PhysicsRayQueryParameters3D.create(p,q,mask)
	query.hit_back_faces=true
	return world.get_world_3d().direct_space_state.intersect_ray(query)

func detach() -> void:
	var parent:=world.get_parent()
	var tree:=world.get_tree()
	var original: Dictionary=world.snapshot()
	var home: Vector3=world.HOME
	var total:=world.get_child_count()
	var n: int=world.art.terrain.faces.size()
	var focus: Vector3=EXPECTED.D26_27[0]-Vector3.RIGHT*15.
	world.interact(home+Vector3(-7.,0.,1.1),"draw",0,1)
	var sip: Dictionary=world.snapshot()
	check(sip.pail==0,"卸载前接卤")
	parent.remove_child(world)
	check(not world.loaded and not world.art.has_opened,"卸载后关闭压缩库")
	world.set_night(.82)
	world.set_low_detail(true)
	world.set_gate_open("D26_27",true)
	world.set_focus(focus)
	# 仅在测试树移动临时父节点，岛内输入和返回值不得重复换算。
	var probe:=Node3D.new()
	probe.name="26_宿主偏移自测"
	probe.position=Vector3(-13.125,2.,3.375)
	parent.add_child(probe)
	probe.add_child(world)
	await tree.physics_frame
	check(world.loaded and world.art.has_opened and world.art.meshes.has("26_throat0"),"再次挂入")
	check(world.snapshot()==sip and world.low and is_equal_approx(world.night,.82),"工序与显示意向保留")
	check(not world.blocked(EXPECTED.D26_27[0]-Vector3.RIGHT*.3),"宿主显式开启")
	check(world.get_child_count()==total and world.art.terrain.faces.size()==n,"重挂不重复建立碰撞和挂点")
	check(world.position==Vector3.ZERO and world.anchors()[0].position==home and world.floor_height(home)==home.y,"查询仍用岛内坐标")
	var center:=home+probe.position
	var hit:=ray(center+Vector3.UP,center-Vector3.UP,1)
	check(not hit.is_empty() and hit.position.distance_to(center)<.001,"父节点偏移后物理位置")
	check(world.art.finish(0).get_shader_parameter("origin_m")==center,"材质随父节点移动")
	probe.position=Vector3(-9.,1.,2.)
	await tree.process_frame
	await tree.physics_frame
	check(world.art.finish(0).get_shader_parameter("origin_m")==home+probe.position,"挂入后再平移")
	probe.remove_child(world)
	world.restore(original)
	world.set_low_detail(false)
	world.set_night(0.)
	world.set_gate_open("D26_27",false)
	world.set_focus(home)
	parent.add_child(world)
	probe.queue_free()
	await tree.physics_frame
	check(world.loaded and world.snapshot()==original and world.get_node("Spawn").global_position==home and world.art.finish(0).get_shader_parameter("origin_m")==home,"归位后恢复")
	print("分层重挂 · 同一实例两次离树、两次重挂 · 子节点 ",total," · 检索顶点 ",n)

func run(region: Node3D) -> Array:
	world=region
	check(region.position==Vector3.ZERO and region.is_class("Node3D"),"模块根")
	check(region.find_children("*","Camera3D",true,false).is_empty(),"模块有镜头")
	check(region.find_children("*","WorldEnvironment",true,false).is_empty(),"模块有环境")
	for method in PUBLIC:
		check(region.has_method(method),"接口 "+method)
	check(region.get_node("Spawn") is Marker3D and region.get_node("Spawn").position==HEAD,"入口坐标")
	var ret: Marker3D=region.get_node("Return")
	var dist:=ret.position.distance_to(HEAD)
	check(dist>=4. and dist<=12. and region.nearby(ret.position).kind=="return","归程石")
	var ids:={}
	for data in region.anchors():
		check(data.has("id") and data.has("kind") and data.has("position") and not ids.has(data.id),"挂点 "+str(data))
		ids[data.id]=data
	for n in 48:
		for r in [0.,1.,2.,3.,4.]:
			var p: Vector3=HEAD+Vector3(cos(n*TAU/48.),0,sin(n*TAU/48.))*r
			check(is_equal_approx(region.floor_height(p),HEAD.y) and not region.blocked(p),"出生安全半径 "+str(p))
	for dx in range(-3,4):
		for j in 16:
			var p:=HEAD+Vector3(dx*.5,0,j*.5)
			check(not region.blocked(p),"归程净宽 "+str(p))
	for p in [Vector3(-10240.01,-228,4096),Vector3(-6144,-228,4096),Vector3(-7600,-228,6144),Vector3(-7500,-228,2047.99),Vector3(-7500,-96,4000),Vector3(-7500,-680.1,4000),Vector3(-10066,-234,2300)]:
		check(region.floor_height(p)==-INF and region.blocked(p),"边界或无可达面 "+str(p))
	var addresses:={}
	for x in range(-10240,-6144,256):
		for z in range(2048,6144,256):
			addresses[Vector2i(floori((x+16384.)/256.),floori((z+16384.)/256.))]=true
	check(addresses.size()==256 and addresses.has(Vector2i(24,72)) and addresses.has(Vector2i(39,87)),"装载地址")
	for id in EXPECTED:
		var spec: Array=EXPECTED[id]
		var marker:=region.get_node(id) as Marker3D
		check(marker!=null and marker.position==spec[0] and (-marker.basis.z).distance_to(spec[1])<.00001,"口标记 "+id)
		check(ids.has(id) and ids[id].kind=="gate" and ids[id].position==marker.position and not ids[id].open,"挂点 "+id)
		var bad:=gate_errors(id)
		check(bad.is_empty(),"接缝 "+id+str(bad))
		var a: Vector3=spec[0]-spec[1]*12.31
		var b: Vector3=spec[0]-spec[1]*.24
		var from:=a+Vector3.UP
		var to:=b+Vector3.UP
		check(not ray(from,to,2).is_empty() and region.blocked(b) and not region.blocked(a),"未激活封缆 "+id)
		region.set_gate_open(id,true)
		await region.get_tree().physics_frame
		check(ray(from,to,2).is_empty() and not region.blocked(b),"激活 "+id)
		for i in range(1,17):
			for side in [-5.9,-3.,0.,3.,5.9]:
				var q: Vector3=spec[0]-spec[1]*i+spec[2]*side
				check(is_equal_approx(region.floor_height(q),q.y),"接应段 "+id)
				check(ray(q+Vector3.UP*.069,q+Vector3.UP*6.99,2).is_empty(),"净空 "+id)
		region.set_gate_open(id,false)
		await region.get_tree().physics_frame
		check(region.blocked(b) and not ray(from,to,2).is_empty(),"重新封缆 "+id)
		print("接缝 ",id," · 物理剖面检查 ",bad.size()," 项偏差 · 终点、激活、复闭已执行")
	var fake:=fetch(world.art.terrain.ground,"26_throat1")
	var faces:=fake.get_faces()
	var changed:=faces.duplicate()
	var address:=Vector3(675,-60,-2048)
	var hits:=0
	for i in changed.size():
		if changed[i]==address:
			changed[i]+=Vector3.UP*.001
			hits+=1
	fake.set_faces(changed)
	var broken:=gate_errors("D21_26")
	fake.set_faces(faces)
	var recovered:=gate_errors("D21_26")
	check(hits>0 and str(broken).contains("偏移 3 高差 0.001") and recovered.is_empty(),"毫米故障 "+str(broken))
	print("接缝故障注入 · ",broken," · 恢复后偏差 ",recovered.size())
	for x in [-1.9,0.,1.9]:
		var lo:=HEAD+Vector3(x,-12.,-112.)
		var hi:=HEAD+Vector3(x,1.2,-112.)
		var under: float=region.floor_height(lo)
		var over: float=region.floor_height(hi)
		check(over-under>12. and absf(under-lo.y)<.009 and not region.blocked(lo) and not region.blocked(hi),"桥上桥下")
		for p in [lo,hi]:
			var surface:=ray(p+Vector3.UP*.74,p-Vector3.UP*.72,1)
			check(not surface.is_empty() and absf(surface.position.y-region.floor_height(p))<.002,"分层射线")
		check(ray(lo+Vector3.UP*.2,lo+Vector3.UP*5.,2).is_empty(),"桥下净空")
	await detach()
	print("接口与边界 · ",count," 项断言，失败 ",errors.size()," · 挂点 ",ids.size()," · 寻址 ",addresses.size())
	return errors
