extends SceneTree

## 从两个原始入口加载，不能用文件存在性或进程退出码替代真实挂树。
const MOD := "res://districts/glass_deep/44_mirrorcourt/"
const SCENE := MOD+"module.tscn"
const GUEST := "res://demo/44_guest.tscn"
const START := Vector3(4096,-228,-8192)
const NINE := ["set_focus","set_night","set_low_detail","floor_height","blocked","anchors","set_gate_open","snapshot","restore"]
const SEAMS := {
	"D43_44":[Vector3(2048,-288,-8800),Vector3.LEFT,Vector3.BACK],
	"D44_45":[Vector3(6144,-312,-7712),Vector3.RIGHT,Vector3.BACK],
	"D39_44":[Vector3(4320,-300,-10240),Vector3.FORWARD,Vector3.RIGHT]}
const SECTION := [[-6,0],[-6,7],[-4,9],[0,10],[4,9],[6,7],[6,0]]
var player
var district
var failures: Array[String] = []
var assertions := 0
var movement := 0.0
var saved: Dictionary
var slot := "user://44_probe_"+str(Time.get_ticks_usec())+"_"+str(OS.get_process_id())
var completed := false
var began := Time.get_ticks_msec()

func _initialize() -> void:
	call_deferred("_run")

func _process(_delta: float) -> bool:
	if not completed and Time.get_ticks_msec()-began>165000:
		printerr("44 回归超时，不能视为通过")
		quit(3)
	return false

func _check(condition: bool, reason: String) -> bool:
	assertions += 1
	if not condition:
		failures.append(reason)
		printerr("44 失败  ",reason)
	return condition

func _instance(path: String, script: String) -> Node:
	if not _check(FileAccess.file_exists(script),script+" 直接引用缺失"):return null
	var resource := load(path) as PackedScene
	if not _check(resource!=null,path+" 场景载入失败"):return null
	var obj := resource.instantiate()
	if not _check(obj!=null and obj.get_script()!=null and obj.get_script().resource_path==script,path+" 未附着原脚本"):
		if obj!=null:obj.free()
		return null
	root.add_child(obj)
	if not _check(obj.get("ready_for_play")==true,path+" 未完成挂树"):
		obj.queue_free()
		return null
	return obj

func _finish() -> void:
	if is_instance_valid(player):player.queue_free()
	elif is_instance_valid(district):district.queue_free()
	await process_frame
	await process_frame
	completed = true
	print("44 回归结论  检查 ",assertions," 项  失败 ",failures.size(),"  用时毫秒 ",Time.get_ticks_msec()-began)
	if failures.is_empty():print("44_VERIFY_PASS")
	quit(0 if failures.is_empty() else 1)

func _run() -> void:
	print("44 验证  ",Engine.get_version_info().string,"  显示 ",DisplayServer.get_name(),"  主场景 ",ProjectSettings.get_setting("application/run/main_scene"))
	_check(ProjectSettings.get_setting("application/run/main_scene")==GUEST,"默认入口改变")
	_check(ProjectSettings.get_setting("rendering/renderer/rendering_method")=="gl_compatibility","渲染方式改变")
	district = _instance(SCENE,MOD+"44_court.gd")
	if district==null:
		await _finish()
		return
	await physics_frame
	await physics_frame
	_check_module()
	await _check_gates()
	_check_profiles()
	district.queue_free()
	await process_frame
	await process_frame
	if not failures.is_empty():
		await _finish()
		return
	player = _instance(GUEST,"res://demo/44_guest.gd")
	if player==null:
		await _finish()
		return
	district = player.court
	player._save_prefix = slot
	await physics_frame
	await physics_frame
	_check(player.lens.current and player.lens.is_inside_tree(),"主镜头未激活")
	_check(player.island_position().distance_to(START)<0.01,"未从出生点开局")
	_check(not player.load_trip() and "没有记录" in player.last_notice,"缺档未保持新档")
	if await _journey():
		await _reload()
	await _finish()

func _ray(p: Vector3) -> float:
	var world: World3D = district.get_world_3d()
	var ray := PhysicsRayQueryParameters3D.create(p+Vector3.UP*0.94,p-Vector3.UP*0.5,1)
	var result := world.direct_space_state.intersect_ray(ray)
	if result.is_empty():return -INF
	return result.position.y

func _check_module() -> void:
	for id in NINE:_check(district.has_method(id),"缺少接口 "+id)
	_check(district.position==Vector3.ZERO,"模块偏移重复")
	_check(district.find_children("*","Camera3D",true,false).is_empty(),"模块擅自创建相机")
	_check(district.find_children("*","WorldEnvironment",true,false).is_empty(),"模块擅自创建环境")
	_check(district.get_node("Spawn") is Marker3D and district.get_node("Spawn").position==START,"出生点冻结值")
	var distance: float = district.get_node("Return").position.distance_to(START)
	_check(distance>=4 and distance<=12,"返回点间距")
	_check(district.display.assets.size()>0 and district.display.chunks.size()>0,"空场景")
	_check(district.display._pages.size()==256,"地址数")
	_check(district.display.address==Vector2i(80,32),"出生地址")
	_check(district.surface.body.get_shape_owners().size()>800,"缺少静态物理形体")
	_check(district.library.catalog.size()>=36,"实物库缺项")
	var good := true
	for i in 40:
		var t := i*TAU/40
		for r in [0.0,1.0,2.0,3.0,4.0]:
			var p: Vector3 = START+Vector3(cos(t),0,sin(t))*r
			good = good and not district.blocked(p) and absf(district.floor_height(p)-START.y)<0.001
	_check(good,"四米安全圆被占")
	for y in [-2.4,2.4]:
		var q := START+Vector3(1.3,y,-23.1)
		_check(absf(district.floor_height(q)-q.y)<0.001,"桥面层选择 "+str(y))
		_check(absf(_ray(q)-q.y)<0.002,"物理射线桥层 "+str(y))
		_check(not district.blocked(q),"桥层碰撞 "+str(y))
	for p in [Vector3(6144,-312,-7712),Vector3(4100,-228,-6144),Vector3(4096,-96,-8192),START+Vector3(19,0,-18)]:
		_check(district.floor_height(p)==-INF and district.blocked(p),"不可达面 "+str(p))
	for key in ["harvest_bowl","pod","home_roof","home_lamp","window_0_l"]:
		_check(district.display.marks.has(key),"交互挂点缺失 "+key)
	_check(district.display.live.has("pod"),"莲房没有实物")
	print("模块挂树  九接口 ",NINE.size(),"  地址 ",district.display._pages.size(),"  物理形体 ",district.surface.body.get_shape_owners().size(),"  首屏实例 ",district.display.assets.size(),"  桥上下射线 ",_ray(START+Vector3(1.3,2.4,-23.1))," / ",_ray(START+Vector3(1.3,-2.4,-23.1)))

func _difference(id: String,g: Dictionary) -> String:
	var center: Vector3 = SEAMS[id][0]-START
	var normal: Vector3 = SEAMS[id][1]
	var axis: Vector3 = SEAMS[id][2]
	if _v(g.center)!=center or _v(g.out)!=normal or _v(g.axis)!=axis:return id+".center/out/axis"
	if g.ground!="deep_slate_01":return id+".ground"
	if g.deck.size()!=5 or g.normals.size()!=5:return id+".deck 数量"
	for j in 5:
		if _v(g.deck[j]).distance_to(center+axis*(j*3-6))>0.00025:return id+".deck[%d]"%j
		if _v(g.normals[j])!=Vector3.UP:return id+".normals[%d]"%j
	for which in ["section","inner"]:
		if g[which].size()!=7:return id+"."+which+" 数量"
		for j in 7:
			var point: Vector3 = center+axis*SECTION[j][0]+Vector3.UP*SECTION[j][1]
			if which=="inner":point-=normal*16.0
			if _v(g[which][j]).distance_to(point)>0.00025:return id+"."+which+"[%d]"%j
	if _v(g.stop)!=center-normal*10:return id+".stop"
	return ""

func _check_gates() -> void:
	var anchor_list: Array = district.anchors()
	var ids := {}
	for item in anchor_list:
		_check(item.has("position") and item.has("kind") and item.has("id"),"锚点字段")
		ids[item.id]=item.position
	for id in SEAMS:
		var center: Vector3 = SEAMS[id][0]
		var out: Vector3 = SEAMS[id][1]
		var axis: Vector3 = SEAMS[id][2]
		_check(ids.get(id)==center and district.get_node(id) is Marker3D,id+" 登记")
		_check((-district.get_node(id).basis.z).distance_to(out)<0.00001,id+" 朝向")
		var actual: Dictionary = district.library.terrain.gates[id]
		_check(_difference(id,actual)=="",id+" 冻结截面不符")
		district.set_focus(center-out*12)
		await physics_frame
		for t in [0.032,2.0,8.0,15.98]:
			for d in [-5.99,-3.0,0.0,3.0,5.99]:
				var p: Vector3 = center-out*t+axis*d
				_check(absf(district.floor_height(p)-p.y)<0.0002,id+" 地坪高度 "+str(p))
				_check(absf(_ray(p)-p.y)<0.0002,id+" 地坪射线 "+str(p))
		var end := center-out*10
		_check(district.blocked(end) and district.display.live.has("stop_"+id),id+" 缺省未封")
		_check(district.interact(center-out*12.34).kind=="turn",id+" 返程交互")
		district.set_gate_open(id,true)
		district.set_gate_open(id,true)
		_check(not district.blocked(end) and not district.display.live.has("stop_"+id),id+" 激活后未撤")
		district.set_gate_open(id,false)
		_check(district.blocked(end) and not district.blocked(center-out*12.34),id+" 复位失败")
		print("接缝 ",id,"  剖面及内段一致 ",_difference(id,actual).is_empty(),"  双向开闭后封口 ",district.blocked(end),"  页 ",district.display.address)
	var sample: Dictionary = district.library.terrain.gates.D43_44.duplicate(true)
	sample.deck[2][1] += 0.001
	var found := _difference("D43_44",sample)
	_check(found=="D43_44.deck[2]","未定位一毫米偏差")
	sample.deck[2][1] -= 0.001
	_check(_difference("D43_44",sample)=="","接缝反例还原失败")
	print("接缝副本 +1 毫米  定位 ",found,"  恢复后重新比较 ",_difference("D43_44",sample).is_empty())
	district.set_focus(START)

func _check_profiles() -> void:
	district.set_night(1.0)
	district.set_rain(1.0)
	var n: int = district.display.assets.size()
	district.set_low_detail(true)
	var low: int = district.display.assets.size()
	var lowest := 3
	for obj in district.display.assets.values():
		lowest = mini(lowest,int(obj.get_meta(&"mc44_lod",-1)))
	_check(low<n and lowest>=1,"低档未生效")
	_check(not district.blocked(START) and district.display.live.has("pod"),"低档丢失交互")
	district.set_low_detail(false)
	_check(district.display.assets.size()==n,"高档复位错误")
	_check(district.snapshot().night==1 and district.snapshot().wet==1,"夜雨状态丢失")
	var sample: Dictionary = district.snapshot()
	var raw: Dictionary = district.snapshot()
	sample.erase("windows")
	district.restore(sample)
	_check("windows" in district.last_error and raw==district.snapshot(),"坏档未定位或部分写入")
	print("缺字段反例  ",district.last_error,"  原状态未变 ",raw==district.snapshot())
	district.restore(raw)
	_check(district.last_error=="" and district.snapshot()==raw,"有效快照恢复失败")
	print("细节切换 ",n," → ",low," → ",district.display.assets.size(),"  低配最精细层 ",lowest)

static func _v(data: Array) -> Vector3:
	return Vector3(data[0],data[1],data[2])

func _press(k: int, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = k as Key
	e.physical_keycode = k as Key
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _tap(k: int) -> void:
	_press(k,true)
	_press(k,false)

func _joystick(v: Vector2) -> void:
	for idx in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:
		var event := InputEventJoypadMotion.new()
		event.axis = idx
		event.axis_value = v.x if idx==JOY_AXIS_LEFT_X else v.y
		Input.parse_input_event(event)
	Input.flush_buffered_events()

func _walk_to(point: Vector3) -> bool:
	var target := Vector2(point.x,point.z)
	var stuck := 0
	var before: Vector3 = player.walker.position
	for step in 430:
		var here: Vector3 = player.walker.position
		var delta := target-Vector2(here.x,here.z)
		if delta.length()<0.087:
			_joystick(Vector2.ZERO)
			for j in 5:await physics_frame
			movement+=here.distance_to(player.walker.position)
			return _check(absf(player.walker.position.y-point.y)<0.12,"到达层有误 "+str(point)+" 实际 "+str(player.walker.position))
		_joystick(delta.normalized()*clampf(delta.length()*1.6,0.29,1.0))
		await physics_frame
		var dist := before.distance_to(player.walker.position)
		movement += dist
		stuck = stuck+1 if dist<0.0004 else 0
		before = player.walker.position
		if stuck>16:break
	_joystick(Vector2.ZERO)
	return _check(false,"实走受阻  目标 "+str(point)+"  当前 "+str(player.walker.position)+"  输入 "+str(player._pad_move))

func _walk_line(coords: Array) -> bool:
	for xyz in coords:
		if not await _walk_to(_v(xyz)):return false
	return true

func _journey() -> bool:
	_press(KEY_W,true)
	for i in 11:await physics_frame
	_press(KEY_W,false)
	for i in 10:await physics_frame
	if not _check(player.walker.position.z< -0.22,"W 按键未推动实物胶囊"):return false
	movement+=player.walker.position.length()
	print("W 按键起步 ",player.walker.position)
	if not await _walk_to(Vector3(-1.82,0,-2.96)):return false
	_tap(KEY_E)
	if not _check(player.last_action=="take" and district.snapshot().harvested and not district.display.live.has("pod"),"输入采莲失败 "+str(player.last_notice)):return false
	_tap(KEY_E)
	_check(district.snapshot().harvested and player.last_action!="take","重复采莲结算")
	var bridge: Array = district.library.terrain.paths.upper.duplicate(true)
	if not await _walk_line(bridge):return false
	print("采莲并正向走过九曲桥  ",player.walker.position,"  累计米 ",snappedf(movement,0.01))
	if not await _walk_line([[0,0,-45.48],[-3.32,0,-49.72]]):return false
	_tap(KEY_Q)
	_check(player._mode=="view" and player._view_index==0,"窗外借景未启动")
	_tap(KEY_Q)
	var at_window := START+Vector3(-3.32,0,-51.5)
	_check(district.blocked(at_window),"窗前碰撞未闭合")
	_tap(KEY_E)
	if not _check(player.last_action=="window","开窗输入未命中 "+str(player.last_notice)):return false
	for j in 37:await physics_frame
	if not _check(not district.blocked(at_window),"开启后未释放门槛"):return false
	if not await _walk_to(Vector3(-3.32,0,-53.06)):return false
	_tap(KEY_Q)
	_check(player._mode=="view" and player._view_index==1,"窗内借景未启动")
	_tap(KEY_ESCAPE)
	if not await _walk_line([[0,0,-53.06],[0,0,-55.919],[3.298,0,-55.919]]):return false
	_tap(KEY_E)
	if not _check(player.last_action=="cook" and district.snapshot().held==0,"制糕输入未命中 "+str(player.last_notice)):return false
	_tap(KEY_E)
	_check(player.last_action=="wait" and district.snapshot().held==0,"持糕时重复结算")
	print("首厅窗内外借景  进入、调糕  ",player.walker.position,"  手持口味 ",district.snapshot().held)
	if not await _walk_line([[0,0,-55.919],[0,0,-53.06],[-3.32,0,-53.06],[-3.32,0,-49.72],[0,0,-45.48]]):return false
	bridge.reverse()
	if not await _walk_line(bridge):return false
	if not await _walk_line([[0,0,0],[7.916,0,0],[7.916,0,2.978]]):return false
	_tap(KEY_E)
	if not _check(player._mode=="seat","未进入摆席 "+str(player.last_notice)):return false
	_tap(KEY_ESCAPE)
	_check(district.snapshot().held==0 and is_instance_valid(player._held_cake),"摆席取消后手持未恢复")
	_tap(KEY_E)
	_press(KEY_RIGHT,true)
	for j in 14:await physics_frame
	_press(KEY_RIGHT,false)
	_tap(KEY_Q)
	_tap(KEY_E)
	if not _check(player.last_action=="place" and district.snapshot().plates.size()==1 and district.snapshot().held==-1,"实物摆席失败 "+str(player.last_notice)):return false
	_check(district.snapshot().plates[0].x>0.08 and district.snapshot().plates[0].turn==1,"摆席坐标与旋转未生效")
	_check(district.display.live.has("home_lamp") and district._dishes.size()==1,"席灯或实体糕碟缺失")
	_check(absf(district._dishes[0].position.y-0.805)<0.0001,"糕碟未接触案面")
	print("逆行过窗、返桥、回席  ",district.snapshot().plates,"  席灯 ",district.display.live.has("home_lamp"))
	if not await _walk_line([[7.916,0,0],[0,0,0],[0,0,8]]):return false
	_tap(KEY_E)
	if not _check(player._mode=="return","归程钟未响应"):return false
	_tap(KEY_E)
	if not _check(player._mode=="walk" and FileAccess.file_exists(slot+"_0.json"),"归程保存失败 "+str(player.last_notice)):return false
	saved = district.snapshot()
	_tap(KEY_T)
	_tap(KEY_F5)
	if not _check(FileAccess.file_exists(slot+"_1.json"),"第二轮写入未轮换"):return false
	print("回到 Return  ",player.island_position(),"  键鼠及手柄事件行走累计米（含回程） ",snappedf(movement,0.01))
	return true

func _reload() -> void:
	player.queue_free()
	await process_frame
	await process_frame
	player = _instance(GUEST,"res://demo/44_guest.gd")
	if player==null:return
	player._save_prefix = slot
	district = player.court
	await physics_frame
	_tap(KEY_F9)
	_check(district.snapshot().night>0.5 and district.snapshot().windows[0] and district.snapshot().plates.size()==1,"重进后未恢复最新档")
	var path := slot+"_1.json"
	var value: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var content: Dictionary = JSON.parse_string(value.data)
	content.state.erase("windows")
	value.data = JSON.stringify(content)
	value.sha256 = value.data.sha256_text()
	var f := FileAccess.open(path,FileAccess.WRITE)
	f.store_string(JSON.stringify(value))
	f.close()
	_tap(KEY_F9)
	if district.snapshot()!=saved:
		for key in saved:
			if district.snapshot()[key]!=saved[key]:
				printerr("回读不一致字段 ",key,"  期望 ",JSON.stringify(saved[key],"",true,true),"  得到 ",JSON.stringify(district.snapshot()[key],"",true,true))
	_check("windows" in player.last_notice and district.snapshot()==saved,"缺字段文件没有恢复上一档 "+str(player.last_notice))
	_check(district.display.live.has("home_lamp") and district._dishes.size()==1 and not district.blocked(START+Vector3(-3.32,0,-51.5)),"读档后场景未同步")
	print("销毁后重载，故意缺字段且摘要重算  ",player.last_notice,"  原窗扇与席案恢复 ",district.snapshot()==saved)
