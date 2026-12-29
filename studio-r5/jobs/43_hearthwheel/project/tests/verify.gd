extends SceneTree

## 入口回归。即使引擎对丢失的 ext_resource 返回成功，本测试仍会拒收。
const ENTRY := "res://districts/glass_deep/43_hearthwheel/module.tscn"
const GUEST := "res://demo43/43_guest.tscn"
const Road := preload("res://districts/glass_deep/43_hearthwheel/43_paths.gd")
const Store := preload("res://demo43/43_store.gd")
const O := Vector3(0,-228,-8192)
const NINE := {"set_focus":1,"set_night":1,"set_low_detail":1,"floor_height":1,"blocked":1,"anchors":0,"set_gate_open":2,"snapshot":0,"restore":1}
const MOUTHS := {
	"D42_43":[Vector3(-2048,-264,-7968),Vector3.LEFT,Vector3.BACK],
	"D43_44":[Vector3(2048,-288,-8800),Vector3.RIGHT,Vector3.BACK],
	"D38_43":[Vector3(736,-276,-10240),Vector3.FORWARD,Vector3.RIGHT]
}
var bad := 0
var checks := 0
var start := 0

func _initialize() -> void:
	start = Time.get_ticks_msec()
	call_deferred("_run")

func want(yes: bool,message: String) -> bool:
	checks += 1
	if not yes:
		bad += 1
		printerr("不通过  ",message)
	return yes

func _instantiate(path: String,script_name: String) -> Node3D:
	var packed := load(path)
	if not want(packed is PackedScene,"找不到 "+path):
		return null
	var obj = packed.instantiate()
	if not want(obj is Node3D and obj.get_script()!=null,"实际没有挂载脚本 "+path):
		if obj!=null:
			obj.free()
		return null
	if not want(obj.get_script().resource_path.ends_with(script_name),"脚本归属 "+path):
		obj.free()
		return null
	return obj

func _hit(m: Node3D,p: Vector3,h:=1.1,mask:=1) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(p+Vector3.UP*h,p-Vector3.UP*.62,mask)
	ray.hit_back_faces = true
	return m.get_world_3d().direct_space_state.intersect_ray(ray)

func _match_surface(m: Node3D,p: Vector3,name: String) -> void:
	var hit := _hit(m,p)
	if want(not hit.is_empty(),name+" 缺物理地坪 "+str(p)):
		want(absf(hit.position.y-m.floor_height(p))<.002,name+" 查询与物理地坪不一致")
		want(hit.normal.y>.95,name+" 法线朝向")

func _seam_error(id: String,row: Dictionary) -> String:
	var data: Array = MOUTHS[id]
	var offsets := [-6,-3,0,3,6]
	var arch := [Vector2(-6,0),Vector2(-6,7),Vector2(-4,9),Vector2(0,10),Vector2(4,9),Vector2(6,7),Vector2(6,0)]
	if row.material!="deep_slate_01" or row.normal!=Vector3.UP:
		return id+" 材质或法线"
	if row.floor.size()!=5 or row.arch.size()!=7:
		return id+" 端点数"
	for i in 5:
		var expected: Vector3 = data[0]+data[2]*offsets[i]
		var d: float = row.floor[i].distance_to(expected)
		if d>.00049:
			return "%s 地坪[%d] 偏差 %.3f 毫米" % [id,i,1000*d]
	for i in 7:
		var aim: Vector3 = data[0]+data[2]*arch[i].x+Vector3.UP*arch[i].y
		if row.arch[i].distance_to(aim)>.00049:
			return id+" 拱端["+str(i)+"]"
	return ""

func _ports(m: Node3D) -> void:
	var ids := {}
	for anchor in m.anchors():
		want(not ids.has(anchor.id),"重复标记 "+anchor.id)
		want(anchor.id in MOUTHS or anchor.id.begins_with("43_hearthwheel/"),"非本组业务编号")
		ids[anchor.id] = anchor
	for id in MOUTHS:
		var gate: Array = MOUTHS[id]
		var p: Vector3 = gate[0]
		var n: Vector3 = gate[1]
		var node: Marker3D = m.get_node(id)
		want(node.position==p and (-node.basis.z).is_equal_approx(n),id+" 冻结位置或朝向")
		want(ids.has(id) and ids[id].kind=="gate" and ids[id].position==p and not ids[id].open,id+" 入口登记")
		want(_seam_error(id,m.road.profile[id])=="",id+" 剖面")
		for distance in [15.9,12.4,8.0,.0625]:
			for side in [-5.87,-3.0,0.0,3.0,5.87]:
				var point: Vector3 = p-n*distance+gate[2]*side
				want(absf(m.floor_height(point)-p.y)<.0003,id+" 接应段坡度")
				_match_surface(m,point,id)
		var closed := p-n*10
		want(m.blocked(closed) and not m.blocked(p-n*11.35),id+" 末端止步位置")
		want(m.nearby(p-n*11.35)==id,id+" 返程交互")
		var ray := PhysicsRayQueryParameters3D.create(closed-n*1.35+Vector3.UP,closed+n*1.35+Vector3.UP,2)
		want(not m.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(),id+" 物理止步")
		m.set_gate_open(id,true)
		await process_frame
		await physics_frame
		want(not m.blocked(closed) and m.ground.gates[id].disabled,id+" 主机解缆")
		want(m.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(),id+" 解除物理止步")
		want(not m.works.ends[id][0].visible and m.nearby(p-n*11.35)=="",id+" 开口后撤走缆牌")
		m.set_gate_open(id,false)
		await process_frame
		await physics_frame
		want(m.blocked(closed) and not m.ground.gates[id].disabled,id+" 重新闭口")
		print("43 接应段  ",id,"  五点四排地坪与关、开、再关已检查")
	var original: Dictionary = m.road.profile.D42_43
	var damaged := original.duplicate(true)
	var floor_copy: PackedVector3Array = original.floor.duplicate()
	floor_copy[2] += Vector3.UP*.001
	damaged.floor = floor_copy
	var msg := _seam_error("D42_43",damaged)
	want(msg.begins_with("D42_43 地坪[2]") and _seam_error("D42_43",original)=="","一毫米反例未隔离")
	print("43 预期拒收  ",msg,"  原剖面复核 ",_seam_error("D42_43",original)=="")
	m.set_gate_open("Dxx",true)
	want(m.road.limits_open.size()==3,"陌生口不激活")

func _workshop(m: Node3D) -> void:
	want(m.position==Vector3.ZERO and m.get_node("Spawn").position==O,"原点及 Spawn")
	want(m.get_node("Return").position==O+Vector3.BACK*7.0,"Return")
	var unique := {}
	for ix in range(56,72):
		for iz in range(24,40):
			var corner := Vector3(ix*256-16384,-680,iz*256-16384)
			var last := corner+Vector3(255.99,583.99,255.99)
			var address := Road.address(corner)
			want(Road.valid(corner) and Road.valid(last) and address==Vector2i(ix,iz) and Road.address(last)==address,"半开地址 "+str(address))
			unique[address] = true
	want(unique.size()==256,"加载地址去重")
	for out in [Vector3(-2048.01,-228,-8192),Vector3(2048,-228,-8192),Vector3(0,-228,-6144),Vector3(0,-228,-10240.01),Vector3(0,-680.01,-8192),Vector3(0,-96,-8192),Vector3.INF]:
		want(not Road.valid(out) and m.blocked(out) and m.floor_height(out)==-INF,"边界或不可达面 "+str(out))
	print("43 半开寻址  ",unique.size()," 个地址  [56,24] 至 [71,39]  坐标不叠加宿主偏移")
	for i in 32:
		var pt := O+Vector3.RIGHT.rotated(Vector3.UP,TAU*i/32.0)*4.0
		want(not m.blocked(pt) and m.floor_height(pt)==-228.0,"出生半径 "+str(i))
	for row in [-1.50,0.0,1.50]:
		for i in range(-48,49):
			want(not m.blocked(O+Vector3(i*.25,0,7.0+row)),"栈口三米横向过道")
	want(m.floor_height(Vector3(2048,-288,-8800))==-INF,"东界半开")
	want(m.floor_height(Vector3(-2048,-264,-7968))==-264,"西界含小")
	want(m.floor_height(Vector3(0,-30,-8192))==-INF,"不可达面")
	want(m.blocked(O+Vector3(-3.1,0,-8.05)),"闸架实物阻挡")
	var under := O+Vector3(0,0,-86)
	var above := under+Vector3.UP*5.76
	_match_surface(m,O,"出生")
	_match_surface(m,under,"桥下")
	_match_surface(m,above,"桥上")
	want(absf(m.floor_height(above)-m.floor_height(under)-5.76)<.001,"桥上桥下分层")
	for key in m.road.stops:
		var p: Vector3 = m.road.stops[key][0]
		want(not m.blocked(p),"工位被挡 "+key+" "+m.road.inside_obstacle(p))
		want(m.nearby(p)==key,"交互选择 "+key+" 实际 "+m.nearby(p))
	for key in m.road.shops:
		var room: Array = m.road.shops[key]
		var c: Vector3 = room[0]
		var towards := Vector3.BACK.rotated(Vector3.UP,room[1])
		_match_surface(m,c+3.23*towards,key+" 门内")
		for i in 25:
			var p := c+towards*(i*.2)
			want(not m.blocked(p),"作坊门内外 "+key+" "+str(p))
		want(m.blocked(c-towards*3.89),key+" 后墙碰撞")
	var hi: ArrayMesh = m.works.gear.wheel.mesh
	m.set_low_detail(true)
	var lo: ArrayMesh = m.works.gear.wheel.mesh
	want(lo!=hi and lo.surface_get_array_len(0)<hi.surface_get_array_len(0),"实物低档减面")
	want(not m.works.removable[0].visible,"近景卸下")
	m.set_low_detail(false)
	want(m.works.gear.wheel.mesh==hi and m.works.removable[0].visible,"高档回切")
	m.set_focus(O+Vector3(0,Road.RISE,-120))
	want(m.works.gear.wheel.mesh==lo,"远距低档")
	m.set_focus(O)
	m.set_night(1.3)
	want(m.art.surface.get_shader_parameter("dusk")==1.0,"夜色钳制")
	m.set_night(0.0)
	want(m.art.surface.get_shader_parameter("dusk")==0.0,"白昼恢复")
	want(m.art.history.size()>=30 and m.works.assets.size()>100,"已有母件没有实际实例化")
	var any_default := false
	for item in m.works.assets:
		if item.mesh==null or item.mesh.surface_get_material(0)==null:
			any_default = true
	want(not any_default,"母件缺少指定材质")
	print("43 实例  ",m.works.assets.size()," 件  原件去重 ",m.art.history.size(),"  轮叶顶点高低 ",hi.surface_get_array_len(0),"/",lo.surface_get_array_len(0))

func _assembled_trails(m: Node3D) -> void:
	# 装配地坪之后才出现的障碍物也要抽查。仅作路径抽样，不计入长路实走。
	for id in MOUTHS:
		var route: PackedVector3Array = m.road.trails[id]
		var failures := 0
		var samples := 0
		var objects := {}
		for i in route.size()-1:
			var a := route[i]
			var b := route[i+1]
			var steps := ceili(a.distance_to(b)/.36)
			for j in steps:
				var p := a.lerp(b,float(j)/steps)
				samples += 1
				if m.blocked(p) or absf(m.floor_height(p)-p.y)>.14:
					failures += 1
					var obstacle: String = m.road.inside_obstacle(p)
					if not objects.has(obstacle):
						objects[obstacle] = p-O
		want(failures==0,id+" 装配后通道受阻 "+str(objects))
		print("43 装配后路径抽样  ",id,"  抽样点 ",samples,"  受阻 ",failures)

func _save(m: Node3D) -> void:
	var store := Store.new(true)
	var permitted := Store.work_root()
	if not want(store.folder.get_base_dir().simplify_path()==permitted and store.folder.get_file().begins_with("43_test_readback_"),"测试目录越界"):
		return
	want(store.read_best(m).is_empty() and store.reason=="","缺档从新档起步")
	var empty: Dictionary = m.snapshot()
	var first: Dictionary = m.use_near(m.road.stops.sluice[0],1)
	want(first.ok and m.snapshot().sluice,"实体闸门动作")
	want(not m.use_near(m.road.stops.sluice[0],1).ok and m.snapshot().sluice,"动作去重")
	m.kitchen.tick(4.6)
	want(m.use_near(m.road.stops["catch"][0],2).ok,"接米")
	m.kitchen.tick(.7)
	var mid: Dictionary = m.snapshot()
	want(store.write(m,O,.13,.24),"第一代存档 "+store.reason)
	m.kitchen.tick(.4)
	want(store.write(m,O,.13,.24),"第二代存档 "+store.reason)
	var best := store.read_best(m)
	want(not best.is_empty() and best.seq==2 and best.mill.progress>mid.progress,"读取新代次")
	if best.is_empty():
		return
	best.mill.erase("hand")
	var before: Dictionary = m.snapshot()
	want(not m.restore(best.mill) and m.restore_error=="缺字段 hand","定位手持物缺字段")
	want(m.snapshot()==before,"拒绝坏档不允许改变现存工位")
	var f := FileAccess.open(store._path(0),FileAccess.WRITE)
	f.store_string(JSON.stringify(best))
	f.close()
	var prior := store.read_best(m)
	want(store.recovered and prior.seq==1 and store.reason=="缺字段 hand","坏档回退上一代")
	want(m.restore(prior.mill) and m.snapshot().work=="catch" and absf(m.snapshot().progress-mid.progress)<.00001,"接米恢复进度")
	print("43 预期拒收  ",store.reason,"  回退代次 ",store.sequence,"  工位 ",m.snapshot().work)
	want(m.restore(empty),"恢复入场")

func _run() -> void:
	print("43 独立加载回归  ",Engine.get_version_info().string,"  ",DisplayServer.get_name())
	if not want(DisplayServer.get_name()=="headless","请无窗口运行独立检查"):
		quit(1)
		return
	if not want(ProjectSettings.get_setting("application/run/main_scene")==GUEST,"主入口发生漂移"):
		quit(1)
		return
	var module := _instantiate(ENTRY,"/43_module.gd")
	if module==null:
		quit(1)
		return
	for method in NINE:
		want(module.has_method(method) and module.get_method_argument_count(method)==NINE[method],"接口 "+method)
	if bad:
		module.free()
		quit(1)
		return
	root.add_child(module)
	await physics_frame
	await physics_frame
	if not want(module.running and module.get_child_count()>12,"模块并未实际挂载"):
		quit(1)
		return
	want(module.find_children("*","Camera3D").is_empty() and module.find_children("*","WorldEnvironment").is_empty(),"宿主相机或环境被抢占")
	_workshop(module)
	_assembled_trails(module)
	await _ports(module)
	_save(module)
	module.queue_free()
	await process_frame
	await process_frame
	var scene := _instantiate(GUEST,"/43_guest.gd")
	if scene==null:
		quit(1)
		return
	root.add_child(scene)
	await physics_frame
	await physics_frame
	want(scene.first_ready and scene.mill.running and scene.camera.current,"主场景启动")
	want(scene.walker.position.distance_to(O)<.012 and scene.walker.is_on_floor(),"出生贴地")
	want(not scene.allow_save,"无窗口不碰玩家档")
	want(scene.get_node("Walker/ActorMount").get_child_count()==0,"不可自建角色")
	scene.queue_free()
	await process_frame
	await process_frame
	print("43 验收完成  断言 ",checks,"  失败 ",bad,"  总用时 ",Time.get_ticks_msec()-start," 毫秒（无窗口）")
	quit(1 if bad else 0)
