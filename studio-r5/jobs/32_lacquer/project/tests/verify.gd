extends SceneTree

# 从工程入口开始。只用 Archive 的独立测试令牌，不读取或覆盖玩家档。
const ENTRY:="res://demo/32_guest.tscn"
const REGION:="res://districts/glass_deep/32_lacquer/module.tscn"
const METHODS:=["set_focus","set_night","set_low_detail","floor_height","blocked","anchors","set_gate_open","snapshot","restore"]
const SPAWN:=Vector3(-4096,-228,8192)
var guest
var zone
var state
var checks:=0
var failures: Array[String]=[]
var steps:=0
var metres:=0.
var leg_metres:=0.
var clock_start:=0
var bridge_camera:=INF

func _initialize() -> void:
	clock_start=Time.get_ticks_msec()
	call_deferred("run")

func ok(condition: bool,message: String,extra: Variant="") -> bool:
	checks+=1
	if not condition:
		var note:=message+"　"+str(extra)
		failures.append(note)
		print("失败　",note)
	return condition

func finish() -> void:
	if is_instance_valid(guest):
		guest.free()
	print("独立试玩检查共 %d 项，失败 %d 项。无窗口总耗时 %d 毫秒。" % [checks,failures.size(),Time.get_ticks_msec()-clock_start])
	print("32_VERIFY_PASS" if failures.is_empty() else "32_VERIFY_FAIL")
	quit(0 if failures.is_empty() else 1)

func run() -> void:
	var path: String=ProjectSettings.get_setting("application/run/main_scene","")
	if not ok(path==ENTRY,"工程主场景不符",path):
		finish()
		return
	var src: PackedScene=load(path)
	if not ok(src!=null and src.can_instantiate(),"主场景未能加载",path):
		finish()
		return
	guest=src.instantiate()
	if not ok(guest.get_script()!=null and guest.get_script().resource_path=="res://demo/32_guest.gd","主场景脚本未绑定"):
		finish()
		return
	guest.check_mode=true
	root.add_child(guest)
	current_scene=guest
	await physics_frame
	await physics_frame
	await process_frame
	zone=guest.get_node_or_null("32_lacquer")
	if not ok(is_instance_valid(zone) and zone.scene_file_path==REGION and zone.active and guest.ready_for_input,"演示层或运行层初始化失败"):
		finish()
		return
	state=zone.journey
	# 之后用显式步长驱动同一组输入、移动与船体更新，避免机器帧率影响距离。
	guest.set_physics_process(false)
	guest.set_process(false)
	zone.set_process(false)
	if not verify_start():
		finish()
		return
	verify_controls()
	verify_gates()
	verify_houses()
	verify_boat_input()
	if failures.is_empty():
		verify_route()
	if failures.is_empty():
		verify_voyage()
	if failures.is_empty():
		verify_return()
	if failures.is_empty():
		verify_faults()
	if failures.is_empty():
		await verify_reopen(src)
	finish()

func verify_start() -> bool:
	for name in METHODS:
		ok(zone.has_method(name),"缺少运行接口",name)
	if not failures.is_empty():
		return false
	ok(zone.get_node("Spawn").position==SPAWN and state.pos==Vector3.ZERO,"冻结出生点",state.pos)
	ok(zone.get_node("Return").position.distance_to(SPAWN)==8.,"归灯距离")
	ok(zone.route_addresses.size()==256 and zone.route_addresses[0]=="40_88" and zone.route_addresses[-1]=="55_103","寻址范围")
	ok(zone.anchors().size()>=5 and zone.walk.gate_open.values().count(false)==3,"三口默认关闭")
	ok(guest.camera!=null and guest.camera.current and guest.camera==root.get_camera_3d(),"主相机未接管演示视口")
	ok(zone.find_children("*","Camera3D",true,false).is_empty() and zone.find_children("*","WorldEnvironment",true,false).is_empty(),"运行区混入演示环境")
	ok(guest.get_children().filter(func(n):return n is WorldEnvironment).size()==1,"缺少独立环境")
	ok(guest.camera.global_position.distance_to(SPAWN)<9. and guest.camera.is_position_in_frustum(SPAWN+Vector3.UP),"镜头未覆盖出生点")
	ok(guest.dial.model.lead==state.invitation() and guest.dial.model.dest=="桐木栈","初始指引")
	ok(guest.archive.token.begins_with("test_") and not guest.restore_saved(false),"缺档未安全开局")
	ok(guest.archive.diagnostics.size()==2 and guest._only_missing(),"缺档诊断",guest.archive.diagnostics)
	guest.prepare_reflection()
	guest._update_mirror()
	ok(guest.reflection.render_target_update_mode==SubViewport.UPDATE_DISABLED and guest.mirrored.get_viewport()==guest.reflection,"无窗口镜面视口应保持停绘")
	ok(guest.camera.current and guest.mirrored.cull_mask & zone.basin.canal.layers==0,"倒影视口不得递归采样水面")
	print("工程入口 ",guest.scene_file_path," 运行场景 ",zone.scene_file_path," 九接口及启动检查 ",failures.size()," 个问题")
	var safe:=true
	for radius in [0.,1.,2.,3.,4.]:
		for i in 36:
			var p: Vector3=SPAWN+Vector3(cos(i*TAU/36.),0,sin(i*TAU/36.))*radius
			safe=safe and not zone.blocked(p) and absf(zone.floor_height(p)-SPAWN.y)<.001
	ok(safe,"出生点半径四米地坪")
	ok(zone.floor_height(Vector3(-6000,-228,10100))==-INF and zone.blocked(Vector3(-6000,-228,10100)),"无面返回值")
	var bridge:=SPAWN+Vector3(0,2.42,-69.)
	var under:=SPAWN+Vector3(0,-.92,-69.)
	ok(absf(zone.floor_height(bridge)-bridge.y)<.001 and absf(zone.floor_height(under)-under.y)<.001,"桥面与渠水分层")
	var space: PhysicsDirectSpaceState3D=guest.get_world_3d().direct_space_state
	for p: Vector3 in [SPAWN,bridge,SPAWN+Vector3(-9,0,-9.35)]:
		var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*.63,p-Vector3.UP*.31,1))
		ok(not hit.is_empty() and p.distance_to(hit.position)<.001,"实际物理步面缺失",p)
	var soffit:=PhysicsRayQueryParameters3D.create(under,bridge,2)
	soffit.hit_back_faces=true
	var ceiling:=space.intersect_ray(soffit)
	ok(not ceiling.is_empty() and absf(ceiling.position.y-SPAWN.y-1.78)<.001,"桥底实面",ceiling)
	print("出生坪 180 点，地坪、桥面、桥下净高和案台前物理射线已取样")
	return failures.is_empty()

func key(code: Key,down: bool,repeat:=false) -> void:
	var e:=InputEventKey.new()
	e.keycode=code
	e.pressed=down
	e.echo=repeat
	guest._input(e)

func tap(code: Key) -> void:
	key(code,true)
	key(code,false)

func tick(dt: float) -> void:
	guest.simulate(dt)
	guest._process(dt)
	zone._process(dt)
	steps+=1

func verify_controls() -> void:
	key(KEY_W,true)
	for i in 6: tick(.05)
	ok(state.pos.z<-.5 and absf(state.pos.x)<.001,"W 无法从初始位置移动",state.pos)
	guest._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	var parked: Vector3=state.pos
	ok(guest.held.is_empty() and guest.speed_xy==Vector2.ZERO and not guest.focused,"失焦残留")
	guest._physics_process(.05)
	ok(state.pos==parked,"失焦时移动")
	guest._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	for axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:
		var e:=InputEventJoypadMotion.new()
		e.axis=axis
		e.axis_value=-.7
		guest._input(e)
	tick(.05)
	ok(state.pos.x<parked.x and state.pos.z<parked.z,"左摇杆模拟")
	guest.clear_input()
	var press:=InputEventMouseButton.new()
	press.button_index=MOUSE_BUTTON_RIGHT
	press.pressed=true
	guest._input(press)
	var pan:=InputEventMouseMotion.new()
	pan.relative=Vector2(12.,-7.)
	guest._input(pan)
	ok(guest.pointer_drag and guest.heading>.035 and guest.pitch<.114,"右键环视")
	press.pressed=false
	guest._input(press)
	ok(not guest.pointer_drag,"松开环视键")
	var first:=InputEventScreenTouch.new()
	first.index=0
	first.position=Vector2(132,391)
	first.pressed=true
	guest._input(first)
	var second:=InputEventScreenTouch.new()
	second.index=1
	second.position=Vector2(775,287)
	second.pressed=true
	guest._input(second)
	var drag:=InputEventScreenDrag.new()
	drag.index=0
	drag.position=first.position+Vector2(49.,-43.)
	guest._input(drag)
	var prior_heading: float=guest.heading
	drag.index=1
	drag.position=second.position+Vector2(30.,8.)
	drag.relative=Vector2(30.,8.)
	guest._input(drag)
	ok(guest.touch_stick.x>.4 and guest.touch_stick.y>.4 and guest.heading>prior_heading,"双指分区输入")
	first.pressed=false
	second.pressed=false
	guest._input(first)
	guest._input(second)
	ok(guest.gestures.is_empty() and guest.touch_stick==Vector2.ZERO,"多指释放")
	guest.dial.touch=false
	guest.heading=0.
	guest.pitch=.125
	guest.clear_input()
	tap(KEY_ESCAPE)
	ok(guest.paused and guest.held.is_empty(),"暂停清键")
	tap(KEY_ESCAPE)
	ok(not guest.paused,"暂停返回")
	var original: bool=zone.is_low
	tap(KEY_L)
	ok(zone.is_low!=original and zone.craft.get_shader_parameter("reduced"),"精简档")
	tap(KEY_L)
	ok(zone.is_low==original,"还原档")
	tap(KEY_N)
	ok(zone.darkness>.85 and guest.env.fog_light_energy<.4,"夜间环境联动")
	tap(KEY_N)
	ok(zone.darkness<.25,"晨间环境联动")
	tap(KEY_M)
	ok(guest.chime.muted and guest.chime.ambient.volume_db<=-79.,"静音")
	tap(KEY_M)
	ok(not guest.chime.muted and guest.chime.ambient.volume_db> -79.,"恢复声音")
	for s in [guest.chime.ambient.stream,guest.chime.music.stream,guest.chime.movement.stream]:
		var bytes: PackedByteArray=s.data
		ok(not s.stereo and s.loop_end*2==bytes.size() and bytes.decode_s16(0)==0 and bytes.decode_s16(bytes.size()-2)==0,"单声道循环端点")
	guest.clear_input()
	print("键鼠、手柄和双指事件、焦点、暂停、夜色、细节、静音及三路音频端点已检查")

func verify_gates() -> void:
	ok(zone.walk.seam_report().is_empty(),"冻结边口",zone.walk.seam_report())
	var bad: Dictionary=zone.walk.profiles["D31_32"]
	var good: Vector3=bad.floor[2]
	bad.floor[2]=good+Vector3.UP*.001
	var diag: Array=zone.walk.seam_report()
	ok(diag.size()==1 and "D31_32" in diag[0] and "[2]" in diag[0],"毫米故障未定位",diag)
	bad.floor[2]=good
	ok(zone.walk.seam_report().is_empty(),"毫米故障复原")
	print("受控接缝偏移 ",diag," 已还原")
	for a: Dictionary in zone.anchors():
		if a.kind!="gate":
			continue
		var p: Vector3=a.position-a.normal*8.
		ok(zone.blocked(p),a.id+" 未拦截")
		zone.set_gate_open(a.id,true)
		ok(not zone.blocked(p),a.id+" 开启失败")
		zone.set_gate_open(a.id,false)
		ok(zone.blocked(p),a.id+" 关闭失败")

func walk_line(a: Vector3,b: Vector3,label: String) -> bool:
	var vector:=b-a
	vector.y=0.
	var point: Vector3=zone.walk.step(a,vector)
	if point.distance_to(b)>.021:
		ok(false,label+" 通行中断",[a,point,b])
		return false
	return true

func verify_houses() -> void:
	var count:=0
	for h: Array in zone.Chart.HOUSES:
		var target: Vector3=state.locations[h[2]][0]
		var gate: Vector3=h[0]+Basis(Vector3.UP,h[1])*Vector3(0,0,5.48)
		if walk_line(gate,target,h[3]+" 进") and walk_line(target,gate,h[3]+" 出"):
			if ok(state.nearest(target)==h[2],h[3]+" 交互半径"):
				count+=1
	ok(count==9,"工棚进出",count)
	print("实面步进可进可出工棚 ",count)

func verify_boat_input() -> void:
	# 附加输入试验使用独立动力实例，绝不改动试玩档的货单。
	for kind in 3:
		var k=guest.Keel.new()
		k.kind=kind
		k.fittings.fill(1)
		k.cargo=k.capacity()
		k.moored=-1
		k.pos=Vector2(0.,-36.)
		for i in 120:
			k.integrate(.04,.58,.88,false)
			if k.last_contact!="":
				break
		ok(k.last_contact=="" and absf(k.yaw)>1. and k.pos.x>2. and absf(k.roll)<.07,"满载回转",k.pack())
		var yaw: float=k.yaw
		var angle: float=k.pos.x
		k.tie(1)
		k.moored=-1
		k.pos=Vector2(0.,-109.)
		k.yaw=PI*.5
		for i in 180:
			k.integrate(.04,1.,0.,false)
			if k.last_contact!="": break
		ok(k.last_contact=="浅滩" and k.speed==0. and k.health<100 and k.constraint(k.pos,k.yaw)=="","擦滩后停在可行水域",k.pack())
		var shoal: float=k.pos.x
		for i in 42: k.integrate(.04,-1.,0.,false)
		ok(k.pos.x<shoal-1. and k.last_contact=="","倒桨脱滩",k.pack())
		k.tie(0)
		k.moored=-1
		for i in 90:
			k.integrate(.04,-1.,0.,false)
			if k.last_contact!="": break
		ok(k.last_contact=="岸壁" and k.speed==0. and k.constraint(k.pos,k.yaw)=="","失速不穿岸",k.pack())
		k.tie(1)
		k.moored=-1
		k.pos=Vector2(10.9,-82.)
		for i in 160:
			k.integrate(.04,1.,0.,false)
			if k.last_contact!="": break
		ok(k.last_contact=="桥墩" and k.speed==0. and k.constraint(k.pos,k.yaw)=="","桥墩止碰",k.pack())
		print("%s　满载 %d 捆，转向 %.2f 弧度，横移 %.2f 米，浅滩止于 X %.2f，倒桨脱开，岸壁与桥墩止碰已检查"%[guest.Keel.TYPES[kind][0],k.capacity(),yaw,angle,shoal])

func verify_route() -> void:
	var links: Array=zone.Chart.connections()
	var route_index:=0
	for id: String in zone.Chart.GATES:
		var chain:=PackedVector3Array(links[route_index])
		if route_index==2:
			chain=PackedVector3Array(links[1])
			chain.append_array(PackedVector3Array(links[2].slice(1)))
		route_index+=1
		var path: PackedVector3Array=zone.walk.routes[id]
		for i in range(1,path.size()-2):
			chain.append(path[i])
		chain.append(path[-2].move_toward(path[-3],1.))
		var terminal:=chain[-1]
		var total:=0.
		for pass_index in 2:
			for i in range(1,chain.size()):
				if not walk_line(chain[i-1],chain[i],id+" 第 %d 段"%i):
					return
				if pass_index==0:
					total+=chain[i-1].distance_to(chain[i])
			chain.reverse()
		ok(state.nearest(terminal)==id,id+" 终点交互",terminal)
		# 里程只统计三个互不重叠的远端单程，剔除公共近坞步道和回程。
		var outer:=0.
		for i in range(1,path.size()-2):
			outer+=path[i-1].distance_to(path[i])
		outer+=path[-3].distance_to(terminal)
		ok(outer<=total and outer>0.,id+" 长度不能超过整段单程",[outer,total])
		leg_metres+=outer
		print(id," 出生坪至本侧终点再回出生坪，单程 %.2f 米，计入去重 %.2f 米"%[total,outer])
	ok(leg_metres>=6000.,"远端去重长度",leg_metres)

func approach(x: float,z: float) -> bool:
	var target:=Vector3(x,0.,z)
	var start: Vector3=state.pos
	for i in 350:
		var delta: Vector3=target-state.pos
		delta.y=0.
		if delta.length()<.003:
			guest._process(.23)
			zone._process(.23)
			return true
		var old: Vector3=state.pos
		zone.move_local(delta.normalized(),.05,minf(6.6,delta.length()/.05))
		steps+=1
		metres+=state.pos.distance_to(old)
		if state.pos.distance_to(old)<.0001:
			break
	return ok(false,"试玩步行受阻",[start,state.pos,target])

func press_here(id: String,alt:=false) -> bool:
	if not ok(state.nearest(state.pos)==id,"交互点不符 "+id,[state.pos,state.nearest(state.pos)]):
		return false
	var revision: int=state.revision
	var code:=KEY_Q if alt else KEY_E
	key(code,true)
	key(code,true,true)
	key(code,false)
	var result:=ok(state.revision==revision+1,"指令未生效或按键重复 "+id,[state.notice,state.pos])
	guest._process(.24)
	zone._process(.24)
	return result

func sail_leg(to_north: bool) -> bool:
	var k=state.boat
	var end: Vector2=zone.Chart.WHARF if to_north else zone.Chart.HOME
	var mid_save:=false
	var passed:=false
	key(KEY_W,true)
	for i in 1150:
		var v: float=absf(k.speed)
		var decel: float=6.25/(1.+.53*k.load_ratio())
		if k.pos.distance_to(end)<v*v/(2.*decel)+1.25:
			key(KEY_W,false)
			key(KEY_SPACE,true)
		tick(.04)
		if not ok(k.last_contact=="","航行碰撞",[k.pos,k.last_contact]):
			return false
		if absf(k.pos.y+69.)<2.:
			passed=true
			guest.place_camera(.04)
			bridge_camera=minf(bridge_camera,SPAWN.y+1.78-guest.camera.global_position.y)
			if not ok(k.fold>.99 and k.mast_height()<2.70,"桥下未收帆",k.pos):
				return false
			if not to_north and not mid_save:
				mid_save=true
				var saved: Dictionary=zone.snapshot()
				if not ok(guest.save_local(),"满载途中存档",guest.error_reason): return false
				key(KEY_W,false)
				tick(.04)
				if not ok(guest.restore_saved(),"满载途中恢复",guest.error_reason): return false
				if not ok(k.cargo==k.capacity() and k.pos.distance_to(Vector2(saved.foot[0],saved.foot[2]))<.001,"桥下恢复偏移",k.pos): return false
				key(KEY_W,true)
		if k.can_land() and absf(k.speed)<.001:
			key(KEY_W,false)
			key(KEY_SPACE,false)
			break
	if not ok(passed and k.can_land() and k.nearest_port()==(1 if to_north else 0),"低桥或停车失败",[k.pos,k.speed]):
		return false
	if not ok(bridge_camera>.15,"桥下相机越梁",bridge_camera):
		return false
	if not press_here("aboard"): return false
	return ok(not state.aboard() and zone.walk.can_stand(state.pos),"离舟位置不安全",state.pos)

func verify_voyage() -> void:
	if not approach(-9.,-1.8) or not approach(-9.,-9.35): return
	if not press_here("wood",true) or not press_here("wood"): return
	ok(state.index==1 and state.entry().stage==1,"选木和取材")
	if not approach(-9.,-1.8) or not approach(-21.,-1.8) or not approach(-21.,-9.35): return
	if not press_here("joint",true) or not press_here("joint"): return
	if not approach(-21.,-1.8) or not approach(0.,-1.8) or not approach(0.,-16.15): return
	if not press_here("slip"): return
	ok(zone.work.ship.visible and zone.work.ship.has_node("32_舷壳"),"拼舷后未显示船壳")
	if not approach(0.,-1.8) or not approach(9.,-1.8) or not approach(9.,-9.35): return
	if not press_here("coat",true) or not press_here("coat"): return
	if not approach(9.,-1.8) or not approach(0.,-1.8) or not approach(0.,-16.15): return
	if not press_here("slip"): return
	ok(not guest.command("use") and not state.aboard(),"下水中重复登船")
	zone._process(.94)
	guest._process(.94)
	if not approach(0.,-1.8) or not approach(21.,-1.8) or not approach(21.,-9.35): return
	for i in 6:
		if not press_here("gear"): return
		ok(state.boat.fittings[i]==1 and zone.work.ship.has_node("32_舵桨灯架"),"船具替换",i)
		if not press_here("gear"): return
		ok(state.boat.fittings[i]==0,"船具复原",i)
		if not press_here("gear",true): return
	if not approach(21.,-1.8) or not approach(0.,-1.8) or not approach(0.,-16.15): return
	if not press_here("slip"): return
	if not sail_leg(true): return
	if not approach(0.,-156.85) or not press_here("load"): return
	var load_count: int=state.boat.cargo
	var stale: int=state.revision-1
	ok(not zone.interact("load",false,stale) and not zone.interact("load") and state.boat.cargo==load_count,"重复装木")
	if not approach(0.,-145.85) or not press_here("north"): return
	if not sail_leg(false): return
	if not press_here("slip"): return
	ok(not zone.interact("slip",false,state.revision-1) and state.delivery==load_count and state.boat.cargo==0 and state.voyages==1,"重复卸货")
	ok(zone.work.changes.has_node("32_岸上香木"),"卸货后未码上岸")
	print("双向过梁、满载中途恢复、低速离舟、装卸防重，交付 %d 捆，桥下相机最小余量 %.3f 米"%[state.delivery,bridge_camera])

func verify_return() -> void:
	if not approach(0.,4.) or not approach(-12.,4.) or not approach(-12.,17.85): return
	if not press_here("repair"): return
	ok(state.boat.health==100,"修补舟身")
	if not approach(-12.,4.) or not approach(12.,4.) or not approach(12.,17.85): return
	if not press_here("meal"): return
	ok(state.meals==1 and state.consumed==1 and zone.work.changes.has_node("32_一饭相邀"),"开席未留环境变化")
	if not approach(12.,-1.8) or not approach(33.,-1.8) or not approach(33.,-9.35): return
	if not press_here("sail"): return
	ok(state.entry().pattern==1,"更换帆纹")
	if not approach(33.,-1.8) or not approach(-33.,-1.8) or not approach(-33.,-9.35): return
	if not press_here("store"): return
	ok(state.entry().stored and not zone.work.ship.visible and zone.work.changes.has_node("32_归架_1"),"实艇未归架")
	if not approach(-33.,4.) or not approach(0.,4.) or not approach(0.,8.): return
	if not press_here("end"): return
	ok(guest.ended and guest.archive.generation>=2,"归灯结束与存档",guest.error_reason)
	ok(guest.command("resume") and not guest.ended,"继续游览")
	key(KEY_W,true)
	for i in 10: tick(.05)
	key(KEY_W,false)
	guest.clear_input()
	ok(guest.session_dirty and state.pos.distance_to(Vector3(0,0,8))>1.,"走离归灯后标记进度",state.pos)
	ok(not guest.command("load") and guest.pending_load>0.,"未保存进度的回读确认")
	ok(guest.command("load") and state.pos.distance_to(Vector3(0,0,8))<.001 and state.meals==1 and state.delivery==4,"读回归灯进度")
	print("修补、同席、换纹、收纳、归灯存退与回读，近坞步行 %.2f 米，模拟步数 %d"%[metres,steps])

func verify_faults() -> void:
	var stable: Dictionary=zone.snapshot()
	var bad:=stable.duplicate(true)
	bad.fleet[1].boat.erase("gear")
	zone.restore(bad)
	ok("fleet[1].boat.gear" in zone.error_report and zone.snapshot()==stable,"字段诊断或原状态保护",zone.error_report)
	if not ok(guest.save_local(),"故障注入前备份"): return
	var archive=guest.archive
	if not ok(archive.token.begins_with("test_"),"拒绝写入非测试档"): return
	var f:=FileAccess.open(archive.path(archive.loaded_slot),FileAccess.WRITE)
	if not ok(f!=null,"测试格不可写"): return
	f.store_string(archive.encode(bad,archive.generation))
	f.close()
	ok(guest.restore_saved() and state.delivery==4 and state.voyages==1,"上一格恢复",archive.diagnostics)
	ok("fleet[1].boat.gear" in str(archive.diagnostics),"损坏存档定位",archive.diagnostics)
	print("受控缺字段 ",archive.diagnostics," 恢复第 ",archive.generation," 次有效留档")
	ok(guest.save_local(),"重新留档")
	var repaired: Dictionary=archive.latest(state,zone.walk)
	ok(not repaired.is_empty() and archive.diagnostics.is_empty(),"双格完整性复原")

func verify_reopen(scene: PackedScene) -> void:
	var isolated_token: String=guest.archive.token
	if not ok(isolated_token.begins_with("test_"),"重进测试必须使用独立格"):
		return
	var saved_rev: int=state.revision
	var old_id: int=guest.get_instance_id()
	current_scene=null
	state=null
	zone=null
	guest.free()
	guest=null
	await process_frame
	ok(not is_instance_id_valid(old_id),"上个场景仍被持有")
	guest=scene.instantiate()
	guest.check_mode=true
	root.add_child(guest)
	current_scene=guest
	zone=guest.get_node("32_lacquer")
	state=zone.journey
	guest.set_physics_process(false)
	zone.set_process(false)
	ok(state.revision==0 and state.pos==Vector3.ZERO,"初始场景复用旧状态")
	guest.archive.token=isolated_token
	guest.resume_on_start()
	await physics_frame
	guest.place_camera(.02)
	ok(guest.resumed and state.revision==saved_rev and state.pos.distance_to(Vector3(0.,0.,8.))<.001,"新场景未从隔离档恢复")
	ok(state.voyages==1 and state.delivery==4 and state.consumed==1 and state.meals==1,"新场景重复结算")
	ok(zone.work.changes.has_node("32_归架_1") and zone.work.changes.has_node("32_一饭相邀"),"新场景未恢复归架和灶席")
	ok(guest.ready_for_input and guest.camera.current and guest.camera.global_position.distance_to(SPAWN+state.pos)<9.,"新场景相机和控制权")
	print("已释放前一主场景，用同一隔离档重建独立实例并恢复归灯、归架和同席。")
