extends SceneTree
## 本批只验真实入口，不把局部测试计作驮队或全区验收。
const MODULE:="res://districts/glass_deep/34_caravan/module.tscn"
const MAIN:="res://demo/34_guest.tscn"
const SPAWN:=Vector3(4096,-228,8192)
const BACK:=Vector3(4096,-228,8200)
const GATES:={
	"D33_34":[Vector3(2048,-288,8608),Vector3.LEFT,Vector3.BACK],
	"D34_35":[Vector3(6144,-324,8352),Vector3.RIGHT,Vector3.BACK],
	"D29_34":[Vector3(3808,-324,6144),Vector3.FORWARD,Vector3.RIGHT]
}
const NINE:=["set_focus","set_night","set_low_detail","floor_height","blocked","anchors","set_gate_open","snapshot","restore"]
var issues:=PackedStringArray()
var checks:=0
var rays:=0
var deadline:=Time.get_ticks_msec()+18000
var meters:=0.
var completed:=false
var phases:=0
var attached_meshes:={}
var isolated_meshes:={}

func _initialize() -> void:
	call_deferred("_run")

func _process(_delta: float) -> bool:
	if Time.get_ticks_msec()>deadline and not completed:
		printerr("34 | 入口检查未完成，可能存在脚本异常。")
		quit(2)
	return false

func _expect(good: bool,detail: String) -> bool:
	checks+=1
	if not good:
		issues.append(detail)
		printerr("34 | 失败 ",detail)
	return good

func _ray(world: World3D,a: Vector3,b: Vector3,mask: int) -> Dictionary:
	rays+=1
	var query:=PhysicsRayQueryParameters3D.create(a,b,mask)
	query.hit_back_faces=true
	return world.direct_space_state.intersect_ray(query)

func _floor(m,p: Vector3,label: String) -> void:
	var y: float=m.floor_height(p)
	_expect(absf(y-p.y)<.002,label+" 查询高度 "+str(y))
	var hit:=_ray(m.get_world_3d(),m.to_global(p+Vector3.UP*1.85),m.to_global(p-Vector3.UP*1.85),1)
	if _expect(not hit.is_empty(),label+" 缺少实体路面"):
		var touch: Vector3=m.to_local(hit.position)
		_expect(absf(touch.y-y)<.002,label+" 物理射线与查询冲突 "+str(touch))
		_expect(hit.normal.y>.95,label+" 法线 "+str(hit.normal))

func _seam_issue(anchor: Dictionary) -> String:
	var id: String=anchor.id
	var expected: Array=GATES[id]
	if anchor.position!=expected[0] or anchor.out!=expected[1]: return id+" 中心或方向"
	if anchor.normal!=Vector3.UP or anchor.material!="deep_slate_01": return id+" 法线或材质"
	for i in 5:
		var goal: Vector3=expected[0]+expected[2]*((i-2)*3)
		var err: float=goal.distance_to(anchor.floor[i])
		if err>.0002: return "%s 地面[%d] 偏移 %.3f 毫米"%[id,i,err*1000.]
	var shape:=[[-6,0],[-6,7],[-4,9],[0,10],[4,9],[6,7],[6,0]]
	for i in 7:
		var goal: Vector3=expected[0]+expected[2]*shape[i][0]+Vector3.UP*shape[i][1]
		if goal.distance_to(anchor.arch[i])>.0002: return id+" 拱线[%d]"%i
	return ""

func _anchor(m,id: String) -> Dictionary:
	for a in m.anchors():
		if a.id==id: return a
	return {}

func _inventory(node: Node,guest: bool) -> void:
	for placement in node.find_children("*","MeshInstance3D",true,false):
		if not placement.mesh or not placement.is_visible_in_tree(): continue
		var path: String=placement.mesh.resource_path
		if not path.begins_with("res://districts/glass_deep/34_caravan/art/34_"): continue
		var code:=path.get_file().get_basename()
		attached_meshes[code]=true
		if guest: isolated_meshes[code]=true

func _verify_area(m) -> void:
	_inventory(m,false)
	_expect(m.transform==Transform3D.IDENTITY,"根节点坐标不为岛内原点")
	_expect(m.get_node("Spawn").position==SPAWN and m.get_node("Return").position==BACK,"出生点或返回点改变")
	_expect(m.find_children("*","Camera3D",true,false).is_empty(),"可移植场景持有相机")
	_expect(m.find_children("*","WorldEnvironment",true,false).is_empty(),"可移植场景持有环境")
	_expect(not m.is_processing_input() and not m.is_processing_unhandled_input(),"模块接管输入")
	var distinct:={}
	for a in m.anchors():
		_expect(a.has("id") and a.has("kind") and a.has("position"),"缺少锚点字段")
		_expect(not distinct.has(a.id),"重复锚点 "+str(a.id))
		_expect(GATES.has(a.id) or a.id.begins_with("34_caravan/"),"非本区业务编号")
		distinct[a.id]=true
	_expect(_anchor(m,"34_caravan/spawn").position==SPAWN and _anchor(m,"34_caravan/return").position==BACK,"出生或返回锚点")
	_floor(m,SPAWN,"出生坪")
	_floor(m,BACK,"回灯石")
	for j in 16:
		var q:=SPAWN+Vector3(cos(TAU*j/16),0,sin(TAU*j/16))*4.
		_expect(not m.blocked(q),"四米地坪受阻 "+str(q))
		_floor(m,q,"地坪外沿")
	for bad in [Vector3(2047,-288,8608),Vector3(6144,-324,8352),Vector3(4096,-96,8192),Vector3(4096,-228,10240),Vector3(4096,-235,8088)]:
		_expect(m.floor_height(bad)==-INF and m.blocked(bad),"半开边界或悬空位置可走 "+str(bad))
	var desk:=SPAWN+Vector3(-5.95,0,-7.18)
	_expect(m.blocked(desk) and not m.blocked(m.sites.spots.fruit.position),"枣脯案不能靠近或可穿过")
	var obstacle:=_ray(m.get_world_3d(),desk+Vector3(1.9,.72,0),desk+Vector3(0,.72,0),2)
	_expect(not obstacle.is_empty(),"枣脯案无物理阻挡")
	_expect(m.stage.live.has("site_yard"),"未装配回灯坪")
	_expect(m.stage.catalog.has("preserves") and m.stage.catalog.has("hall"),"缺少装箱案或驿馆网格")
	var forms:=0
	for mesh in m.find_children("*","MeshInstance3D",true,false):
		if mesh.mesh==null or mesh.mesh.get_surface_count()==0:
			_expect(false,"空网格 "+str(mesh.name))
		elif mesh.get_active_material(0)!=m.stage.coat:
			_expect(false,"物件未绑定专用材质 "+str(mesh.name))
		else: forms+=1
	_expect(forms>=25,"入口实物未挂载")
	print("34 | 原点、九接口、%d 个锚点，入口 %d 个有效网格，4 米地坪与案前碰撞"%[distinct.size(),forms])
	phases+=1

func _verify_bridge(m) -> void:
	var high:=Vector3(4096,-228,8088)
	var low:=Vector3(4096,-256,8088)
	m.set_focus(high)
	await physics_frame
	await physics_frame
	_floor(m,high,"主桥")
	_floor(m,low,"旧盐路")
	_expect(not m.blocked(high) and not m.blocked(low),"桥上或桥下被封")
	var count: int=m.stage.live.size()
	m.set_low_detail(true)
	m.set_night(1.1)
	await physics_frame
	await physics_frame
	_floor(m,high,"低档主桥")
	_floor(m,low,"低档旧盐路")
	_expect(m.night==1. and m.low and m.stage.coat.get_shader_parameter("sparse")==true,"夜色或低配材质未切换")
	_expect(m.stage.live.size()<=count,"低档仍使用远距页")
	_inventory(m,false)
	_expect(not m.find_children("34_lantern_far_*","MeshInstance3D",true,false).is_empty(),"低档灯具未装配")
	m.set_night(-.22)
	m.set_low_detail(false)
	await physics_frame
	_expect(m.night==0. and not m.low and m.stage.coat.get_shader_parameter("sparse")==false,"高档恢复失败")
	print("34 | 同一 XZ 桥面 -228 米、桥下 -256 米，高低档重复射线")
	phases+=1

func _verify_ports(m) -> void:
	var changed: Dictionary=_anchor(m,"D33_34")
	changed.floor[2]+=Vector3.UP*.001
	var cause:=_seam_issue(changed)
	_expect(cause.begins_with("D33_34 地面[2]"),"未定位一毫米反例")
	_expect(_seam_issue(_anchor(m,"D33_34")).is_empty(),"锚点快照污染原件")
	print("34 | 故障注入 ",cause,"，重新取样已恢复")
	for id in GATES:
		var q: Array=GATES[id]
		var anchor:=_anchor(m,id)
		_expect(_seam_issue(anchor).is_empty() and not anchor.open and anchor.kind=="gate",id+" 接缝不符")
		var inside: Vector3=q[0]-q[1]*11.75
		var outside: Vector3=q[0]-q[1]*8.
		m.set_focus(inside)
		await physics_frame
		await physics_frame
		_expect(not m.stage.live.has("site_yard"),id+" 未卸载远处回灯坪")
		_expect(not m.blocked(inside) and m.blocked(outside),id+" 默认关闭")
		_expect(m.nearby(inside)=="border_"+id,id+" 缺少返程提示")
		var stop:=_ray(m.get_world_3d(),inside+Vector3.UP,outside+Vector3.UP,2)
		_expect(not stop.is_empty() and absf(stop.position.distance_to(q[0]+Vector3.UP)-10.)<.002,id+" 十米阻挡位置错误")
		for depth in [1.,7.,11.,15.8]:
			for side in [-5.9,-3.,0.,3.,5.9]:
				_floor(m,q[0]-q[1]*depth+q[2]*side,id+" 接应段")
		m.set_gate_open(id,true)
		await physics_frame
		_expect(not m.blocked(outside) and _anchor(m,id).open,id+" 显式解禁失败")
		_expect(m.nearby(inside)=="",id+" 开放后仍有拦截提示")
		_expect(_ray(m.get_world_3d(),inside+Vector3.UP,outside+Vector3.UP,2).is_empty(),id+" 开放后实体仍阻拦")
		m.set_gate_open(id,false)
		await physics_frame
		_expect(m.blocked(outside) and not _ray(m.get_world_3d(),inside+Vector3.UP,outside+Vector3.UP,2).is_empty(),id+" 复闭失败")
		print("34 | ",id," 内侧 16 米平接，10 米处默认拦停、放行、再关闭")
	m.set_focus(SPAWN)
	await physics_frame
	await physics_frame
	_floor(m,SPAWN,"换页返回")
	_expect(m.stage.holds.is_empty(),"卸载后仍残留边口实体")
	var initial_light: Vector3=m.stage.coat.get_shader_parameter("pool_a")
	m.position=Vector3(128.,-2.,-64.)
	m.set_focus(SPAWN)
	await physics_frame
	await physics_frame
	_floor(m,SPAWN,"外部平移")
	_expect(m.get_node("Spawn").position==SPAWN,"平移后岛内坐标被重复换算")
	var moved_light: Vector3=m.stage.coat.get_shader_parameter("pool_a")
	_expect(moved_light.distance_to(initial_light+m.position)<.002,"宿主移动时灯池未随实物更新")
	print("34 | 宿主平移后地面与灯光同移，岛内 Spawn 原值保留")
	phases+=1

func _walk(demo,goal: Vector3) -> bool:
	for frame in 480:
		var start: Vector3=demo.cart.position
		var wish:=goal-start
		wish.y=0.
		if wish.length()<.12:
			for j in 18: demo.drive(Vector3.ZERO,false,1./60.)
			return demo.cart.position.distance_to(goal)<.25
		demo.drive(wish,false,1./60.)
		var p: Vector3=demo.cart.position
		if demo.district.blocked(p) or not is_finite(p.y) or start.distance_to(p)>.12: return false
		meters+=start.distance_to(p)
	return false

func _press(demo,key: Key,down: bool) -> void:
	var ev:=InputEventKey.new()
	ev.keycode=key
	ev.pressed=down
	demo._unhandled_input(ev)

func _hold(demo,keys: Array,count: int) -> void:
	for key in keys: _press(demo,key,true)
	for j in count: demo._physics_process(1./60.)
	for key in keys: _press(demo,key,false)
	for j in 16: demo._physics_process(1./60.)

func _keyboard_route(demo) -> void:
	# 不调用目标跟随或读写车位，始终走演示的按键、镜头及碰撞分支。
	var m=demo.district
	_hold(demo,[KEY_W],114)
	_hold(demo,[KEY_A],63)
	var at_table: Vector3=demo.cart.position
	_expect(m.nearby(at_table)=="fruit" and not m.blocked(at_table),"键盘不能到枣脯案 "+str(at_table))
	_hold(demo,[KEY_A],67)
	var stop: Vector3=demo.cart.position
	_expect(m.nearby(stop)=="fruit" and stop.x<at_table.x and stop.x>SPAWN.x-4.81 and not m.blocked(stop),"持续推车穿过枣脯案 "+str(stop))
	_hold(demo,[KEY_A],22)
	_expect(demo.cart.position.distance_to(stop)<.01,"前轮抵住桌案时仍在滑动")
	_hold(demo,[KEY_E],1)
	_expect(m.parcel=="wrapped" and demo.parcel_box.visible,"键盘装车失败")
	_hold(demo,[KEY_D],84)
	_hold(demo,[KEY_S],256)
	var at_return: Vector3=demo.cart.position
	_expect(m.nearby(at_return)=="return","键盘返程不能到双灯 "+str(at_return))
	_hold(demo,[KEY_E],1)
	_expect(m.parcel=="returned" and m.stage.stamps.site_yard.visible,"按键交还失败")
	_expect(demo.eye.position.is_finite() and demo.eye.position.distance_to(at_return)>1.,"返回时镜头位置异常")
	print("34 | 键盘 WASD 与 E 实测，案前刹停 ",stop,"，回灯 ",at_return)
	phases+=1

func _roundtrip(demo) -> void:
	var m=demo.district
	_inventory(demo,true)
	_expect(demo.cart.position==SPAWN and demo.eye.current and root.get_camera_3d()==demo.eye,"独立场景非出生坪或主相机失效")
	_expect(demo.wheels.size()==2 and not demo.parcel_box.visible,"食车初始装配")
	_expect(not demo.resume_at_spawn() and m.parcel=="empty","缺档未保留新局")
	_expect(not demo.save_at_return(),"在出生点提前保存")
	_expect(not m.stage.stamps.site_yard.visible and not demo.get_node("34_relight").visible,"初始回灯提前出现")
	_expect(m.interact(SPAWN)=="" and m.parcel=="empty","远距取物")
	_press(demo,KEY_W,true)
	for j in 5: demo._physics_process(1./60.)
	_expect(demo.cart.position.z<SPAWN.z and absf(demo.wheels[0].rotation.x)>.01,"W 键或车轮不工作")
	demo.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	var pause: Vector3=demo.cart.position
	demo._physics_process(1./60.)
	_expect(demo.cart.position==pause and demo.velocity.is_zero_approx(),"失焦后持续前进")
	demo.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	_press(demo,KEY_W,false)
	_expect(_walk(demo,SPAWN+Vector3(-3.41,0,-6.61)),"不能靠近枣脯案 "+str(demo.cart.position))
	_floor(m,demo.cart.position,"案前停靠")
	_press(demo,KEY_E,true)
	_press(demo,KEY_E,false)
	_expect(m.parcel=="wrapped" and demo.parcel_box.visible,"取物后食车未装箱")
	_inventory(demo,true)
	var before: Dictionary=m.snapshot()
	demo.interact()
	_expect(before==m.snapshot(),"重复取物")
	_expect(_walk(demo,BACK),"实际推车不能带回枣脯 "+str(demo.cart.position))
	_expect(not demo.save_at_return(),"未交还物品即存退")
	demo.interact()
	_expect(m.parcel=="returned" and m.stage.stamps.site_yard.visible and not demo.parcel_box.visible and demo.get_node("34_relight").visible,"回灯变化缺失")
	var done: Dictionary=m.snapshot()
	demo.interact()
	_expect(m.snapshot()==done,"重复交还改变结果")
	_press(demo,KEY_F,true)
	_press(demo,KEY_F,false)
	_press(demo,KEY_N,true)
	_press(demo,KEY_N,false)
	_expect(m.low and m.night>.9 and m.stage.stamps.site_yard.visible,"换档时丢失回灯")
	_inventory(demo,true)
	_expect(demo.save_at_return(),"保存失败 "+demo.slot.note)
	print("34 | 实际食车积分 %.2f 米，案前装箱、返回亮灯、重复操作、失焦和回读"%meters)
	phases+=1

func _verify_reopen(main: PackedScene,store) -> void:
	var demo=main.instantiate()
	demo.slot=store
	root.add_child(demo)
	demo.set_physics_process(false)
	await physics_frame
	await physics_frame
	var m=demo.district
	_expect(m.parcel=="empty" and not m.low,"新实例串档")
	_keyboard_route(demo)
	_expect(demo.resume_at_spawn(),"无法重进 "+store.note)
	_expect(m.parcel=="returned" and m.low and m.stage.stamps.site_yard.visible and m.night>.9,"载入后实物或明暗不一致")
	_expect(m.get_node("Spawn").position==demo.cart.position and not demo.parcel_box.visible,"读档落点或载物错误")
	m.set_focus(GATES.D29_34[0]+Vector3.BACK*14.)
	await physics_frame
	_expect(not m.stage.stamps.has("site_yard"),"离开后回灯网格未释放")
	m.set_focus(SPAWN)
	await physics_frame
	_expect(m.stage.stamps.has("site_yard") and m.stage.stamps.site_yard.visible,"重建回灯坪时丢失回灯")
	_floor(m,BACK,"重新装配的回灯坪")
	print("34 | 北口换页后返回，回灯仍亮，地坪碰撞已恢复")
	var good: Dictionary=m.snapshot()
	var faulty:=good.duplicate(true)
	faulty.erase("parcel")
	m.restore(faulty)
	_expect(m.last_problem.contains("parcel") and m.snapshot()==good,"缺字段覆盖活状态")
	m.restore(good)
	_expect(m.last_problem.is_empty(),"合法状态未修复诊断")
	# 此处只改本次新建的隔离乙档。先存第二代，再使其缺字段，验证磁盘回退。
	_expect(store.save(good),"写第二代测试档失败")
	var b: String=store.path(1)
	if _expect(b.begins_with("res://tests/.34_slots/34_test_") and FileAccess.file_exists(b),"测试档路径异常"):
		var record=JSON.parse_string(FileAccess.get_file_as_string(b))
		record.record.erase("parcel")
		var output:=FileAccess.open(b,FileAccess.WRITE)
		output.store_string(JSON.stringify(record))
		output.close()
		_expect(demo.resume_at_spawn() and store.note.contains("parcel") and m.snapshot()==good,"坏档未回退完好的甲档")
		print("34 | 故障注入 ",store.note)
		_expect(store.save(good) and store.recover().parcel=="returned" and store.note.is_empty(),"回退后未修复存档")
	demo.queue_free()
	await process_frame
	await process_frame
	phases+=1

func _run() -> void:
	print("34 | 入口阶段串行轻测 | ",Engine.get_version_info().string)
	var configured: String=ProjectSettings.get_setting("application/run/main_scene","")
	if not _expect(configured==MAIN,"主入口引用错误 "+configured):
		_finish()
		return
	var module:=load(MODULE) as PackedScene
	if not _expect(module!=null,"模块无法加载"):
		_finish()
		return
	var m=module.instantiate()
	for method in NINE:
		if not _expect(m.has_method(method),"缺接口 "+method):
			m.free()
			_finish()
			return
	root.add_child(m)
	await physics_frame
	await physics_frame
	_verify_area(m)
	await _verify_bridge(m)
	await _verify_ports(m)
	m.queue_free()
	await process_frame
	await process_frame
	var main:=load(configured) as PackedScene
	if not _expect(main!=null,"主场景加载失败"):
		_finish()
		return
	var demo=main.instantiate()
	var store=load("res://demo/34_slot.gd").new(true)
	var fixtures: Array[String]=[]
	for index in 2:
		var test_path: String=store.path(index)
		if not _expect(test_path.begins_with("res://tests/.34_slots/34_test_") and not FileAccess.file_exists(test_path),"拒绝覆盖已有文件"):
			demo.free()
			_finish()
			return
		fixtures.append(test_path)
	demo.slot=store
	root.add_child(demo)
	demo.set_physics_process(false)
	await physics_frame
	await physics_frame
	_roundtrip(demo)
	demo.queue_free()
	await process_frame
	await process_frame
	await _verify_reopen(main,store)
	# 仅清理本次确认为不存在、且由测试创建的两份临时样本。
	for test_path in fixtures:
		if FileAccess.file_exists(test_path):
			_expect(DirAccess.remove_absolute(ProjectSettings.globalize_path(test_path))==OK,"未清理本次隔离样本")
	_finish()

func _finish() -> void:
	completed=true
	var meshes:=isolated_meshes.keys()
	meshes.sort()
	print("34 | 可见节点所引用的原网格去重，全部实例 %d 份，独立演示 %d 份"%[attached_meshes.size(),meshes.size()])
	print("34 | 演示网格 ",", ".join(meshes))
	print("34 | 完成 %d 组，断言 %d，物理射线 %d，失败 %d"%[phases,checks,rays,issues.size()])
	if issues.is_empty() and phases==6 and checks>400 and rays>80 and meters>20.:
		print("34_ENTRY_PASS")
		quit(0)
	else:
		printerr("34_ENTRY_FAIL")
		quit(1)
