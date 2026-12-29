extends SceneTree
## 31 玉乳飞瀑。载入 project.godot 指定的真实主场景，独立档隔离，没有 UI 自动化依赖。
## 不进行导入、渲染或全程重跑。每组案例只在入口安置控制器，动作按 60 Hz 逐步推进。

const DT:=1./60.
const OWNER:="31_jadefalls/"
const ORIGINAL:="faff77d32dc89217a8aeda0852d66b1755dbba129abd13633b3d16be0d7624a8"
const ARCHIVE:="cd51fc0b1d95d5ac77809a9d1dc3decbbc4dc542a9403c7cd8f7bdda08184fde"
const ROOT:="res://districts/glass_deep/31_jadefalls/"
const SPAWN:=Vector3(-8192,-228,8192)
const GATES:={"D31_32":[Vector3(-6144,-300,7648),Vector3.RIGHT,Vector3.BACK],
	"D26_31":[Vector3(-7520,-300,6144),Vector3.FORWARD,Vector3.RIGHT]}
var app
var zone
var body
var trip
var main_path: String
var home: String
var results: Array=[]
var failures: Array=[]
var observations: Dictionary={}
var injected: Dictionary={}
var ready_to_test:=false
var starting:=0
var exit_status:=1
var action_poses: Dictionary={}
var datum: Dictionary={}
var events:=0
var stage:=0
var timed_out:=false
var reclosed: Dictionary={}
var pending_gate: Dictionary={}
var capsule:=PhysicsShapeQueryParameters3D.new()
var clearance: Dictionary={}
var contact_count:=0
var checks_done: Array[int]=[]
var pad_events:=0
var touch_events:=0
var run_id:=""

func _initialize() -> void:
	home=ProjectSettings.globalize_path("res://").trim_suffix("/").get_base_dir()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--safety-run="):
			var token:=arg.trim_prefix("--safety-run=")
			if token.length()!=32 or not token.is_valid_hex_number(false):
				printerr("无效的本地验收编号")
				quit(2)
				return
			run_id=token
	starting=Time.get_ticks_msec()
	_launch.call_deferred()

func _launch() -> void:
	main_path=ProjectSettings.get_setting("application/run/main_scene","")
	check("入口","存在可直接运行的主场景",ResourceLoader.exists(main_path),main_path)
	if not failures.is_empty():
		_finish()
		return
	var scene=load(main_path)
	app=scene.instantiate()
	if not app.has_method("simulate"):
		check("入口","主脚本装配",false,main_path)
		_finish()
		return
	app.isolated=true
	root.add_child(app)
	current_scene=app
	await physics_frame
	await physics_frame
	if not app.ready_for_input:
		check("入口","主场景就绪",false,"检查主脚本和依赖")
		_finish()
		return
	zone=app.district
	body=app.walker
	trip=body.travel
	capsule.shape=body.get_child(0).shape
	capsule.collision_mask=body.collision_mask
	capsule.exclude=[body.get_rid()]
	zone.travel_pose.connect(_record_pose)
	datum=zone.snapshot()
	ready_to_test=true

func _record_pose(pose:String, u:float, p:Vector3, _hand:Vector3) -> void:
	action_poses[pose]=int(action_poses.get(pose,0))+1
	if pose not in ["grip","climb","vault","zip","lift"] and not (pose=="walk" and trip.busy()):
		return
	# 跟踪实际动作输出，覆盖正走、折返、下索和连续短线。以运行胶囊和地形碰撞层查询净空。
	var key: String=trip.current.id.trim_prefix(OWNER)
	if not clearance.has(key):
		clearance[key]={"samples":0,"sweeps":0,"poses":{},"hits":{},"first":{}}
	var row: Dictionary=clearance[key]
	row.samples+=1
	row.poses[pose]=int(row.poses.get(pose,0))+1
	capsule.transform=Transform3D(body.global_basis,body.get_parent().to_global(p))*body.get_child(0).transform
	var space: PhysicsDirectSpaceState3D=zone.get_world_3d().direct_space_state
	capsule.motion=Vector3.ZERO
	var overlaps: Array=space.intersect_shape(capsule,4)
	for hit in overlaps:
		contact_count+=1
		var obstacle: String=zone.surface.obstacle(p,body.RADIUS,body.HEIGHT)
		var id: String=str(hit.collider.name)+"/"+pose+"/"+obstacle
		row.hits[id]=int(row.hits.get(id,0))+1
		if not row.first.has(id):
			row.first[id]={"p":str(p),"u":snappedf(u,.00001),"mode":trip.mode,"direction":trip.direction}
	# travel_pose 在步进函数回填位置之前发出。用上一步的实际位置扫到本步，补上采样点之间的间隔。
	var delta: Vector3=p-body.position
	if delta.length_squared()>.000001:
		capsule.transform=body.get_child(0).global_transform
		capsule.motion=delta
		var sweep:=space.cast_motion(capsule)
		row.sweeps+=1
		if sweep.size()!=2 or sweep[0]<1.:
			contact_count+=1
			var id:="扫掠/"+pose
			row.hits[id]=int(row.hits.get(id,0))+1
			if not row.first.has(id):
				row.first[id]={"from":str(body.position),"to":str(p),"u":u,"sweep":str(sweep)}

func _clearance() -> void:
	observations["clearance"]=clearance
	for key in ["climb/0","climb/1","climb/2","lower/0","lower/1","lower/2","zip","lift/0","lift/1"]:
		var row: Dictionary=clearance.get(key,{})
		var enough: bool=row.get("samples",0)>500 and row.get("sweeps",0)>450
		if key.begins_with("climb") or key.begins_with("lower"):
			enough=enough and row.get("poses",{}).get("vault",0)>50
		check("动作净空",key+" 全程胶囊未穿入台面或岩壳",enough and row.hits.is_empty(),row.get("first",{}))

func check(group: String,case_name: String,ok: bool,value: Variant=null) -> void:
	var row:={"group":group,"case":case_name,"pass":ok}
	if value!=null:
		row["value"]=value
	results.append(row)
	if not ok:
		failures.append(row)
		print("未通过 | ",group," · ",case_name,"  ",value)

func _physics_process(_dt: float) -> bool:
	if not ready_to_test:
		return false
	var i:=stage
	stage+=1
	# 如果某个子例抛出脚本错误，最后一行不可达，次帧强制报告失败。
	if timed_out:
		check("运行","案例抛出未捕获错误",false,i-1)
		_finish()
		return false
	timed_out=true
	match i:
		0:_entry()
		1:_interfaces()
		2:
			_check_gate_close()
			_zip()
		3,4,5:_climb(i-3)
		6:_basket()
		7:_water()
		8:_camera_input()
		9:_ledger()
		10:_journey()
		11:_original()
		12:_safety_input()
		13:_angles()
		14:_clearance()
		_:
			_finish()
			return false
	checks_done.append(i)
	timed_out=false
	return false

func position_of(key: String) -> Vector3:
	for row in zone.actions:
		if row.id==OWNER+key:
			return row.position
	return Vector3.INF

func stroke(k: Key, pressed:=true, echo:=false) -> void:
	var ev:=InputEventKey.new()
	ev.keycode=k
	ev.physical_keycode=k
	ev.pressed=pressed
	ev.echo=echo
	root.push_input(ev,true)
	events+=1

func tap(k: Key) -> void:
	stroke(k)
	stroke(k,false)
	advance(1)

func touch(verb: String,pressed: bool,index:=3) -> void:
	var ev:=InputEventScreenTouch.new()
	ev.index=index
	ev.pressed=pressed
	ev.position=app.controls.touch_buttons(root.get_visible_rect().size)[verb]
	root.push_input(ev,true)
	touch_events+=1

func pad(button: JoyButton,pressed: bool) -> void:
	var ev:=InputEventJoypadButton.new()
	ev.button_index=button
	ev.pressed=pressed
	root.push_input(ev,true)
	pad_events+=1

func advance(n: int) -> void:
	for i in n:
		app.simulate(DT)

func motion_step(i:int) -> void:
	# 动作控制器每物理步更新。长动作中每 12 步还更新一次随行镜头和界面。
	if i%12==0:
		app.simulate(DT)
	else:
		body.step(DT,Vector3.ZERO,false,false)

func until(target: float) -> void:
	var count:=0
	while trip.busy() and trip.ratio<target and count<1400:
		motion_step(count)
		count+=1

func settle() -> bool:
	var count:=0
	while trip.busy() and count<1500:
		motion_step(count)
		count+=1
	advance(6)
	return not trip.busy() and body.is_on_floor()

func fixture(p: Vector3,clear:=true) -> void:
	app.ended=false
	app.hud.help=false
	app.set_suspended(false)
	app.controls.clear()
	trip.interrupt()
	if clear:
		zone.restore(datum)
	body.stand(p)
	app.camera.snap=true
	app.camera.yaw=0.
	app.camera.pitch=.14
	advance(9)

func on_ground(goal: Vector3,tolerance:=.073) -> bool:
	var p: Vector3=body.position
	return body.is_on_floor() and is_finite(zone.floor_height(p)) and not zone.blocked(p) and not zone.in_water(p) and p.distance_to(goal)<tolerance

func _entry() -> void:
	var p: Vector3=zone.get_node("Spawn").position
	var ret: Vector3=zone.get_node("Return").position
	advance(12)
	check("入口","主相机、主环境、原控制器",app.camera.is_current() and app.get_node("31_洞天").environment==app.atmosphere and body is CharacterBody3D and zone.installed)
	check("入口","出生即贴地",p==SPAWN and on_ground(SPAWN),str(body.position))
	check("入口","归碗处距入口 4 至 12 米",ret.distance_to(p)>=4 and ret.distance_to(p)<=12 and not zone.blocked(ret),ret.distance_to(p))
	var valid:=0
	for i in 36:
		for r in [1.,2.,3.,4.]:
			var v: Vector3=SPAWN+Vector3.RIGHT.rotated(Vector3.UP,TAU*i/36.)*r
			if not zone.blocked(v) and absf(zone.floor_height(v)-SPAWN.y)<.001:
				valid+=1
	check("入口","半径四米地坪 144 点",valid==144,valid)
	stroke(KEY_W)
	advance(43)
	stroke(KEY_W,false)
	advance(12)
	check("入口","按键出发与松手停步",body.position.z<8189. and body.velocity.length()<.05 and body.is_on_floor(),str(body.position))
	check("入口","独立模块无主相机或环境",zone.find_children("*","Camera3D",true,false).is_empty() and zone.find_children("*","WorldEnvironment",true,false).is_empty())
	check("入口","原始网格与材质实际实例化",zone._land.get_child_count()>100 and zone.parts.basket.mesh!=null and zone.parts.basket.material_override is ShaderMaterial,zone._land.get_child_count())
	check("入口","访客档、正式独立档均与测试隔离",app.slot.folder.get_file().begins_with("31_test_") and app.slot.folder.begins_with(home.path_join("_local")))

func _sample_down(p: Vector3) -> float:
	var args:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*1.5,p-Vector3.UP*1.7,1)
	var hit: Dictionary=zone.get_world_3d().direct_space_state.intersect_ray(args)
	return float(hit.position.y) if hit.has("position") else -INF

func _seam_faults(id:String,rows:Array) -> Array:
	var spec: Array=GATES[id]
	var profile:=[[ -6,0],[-6,7],[-4,9],[0,10],[4,9],[6,7],[6,0]]
	var errors: Array=[]
	for item in rows:
		var center: Vector3=spec[0]-spec[1]*float(item.d)
		for kind in ["deck","arch"]:
			var n:=5 if kind=="deck" else 7
			for i in n:
				var offset: float=i*3.-6. if kind=="deck" else profile[i][0]
				var y: float=0. if kind=="deck" else profile[i][1]
				var expected: Vector3=center+spec[2]*offset+Vector3.UP*y
				var actual: Vector3=zone.point(item[kind][i])
				if expected.distance_to(actual)>.00024:
					errors.append("%s/%s/%d/%d，偏差 %.3f 毫米"%[id,kind,int(item.d),i,expected.distance_to(actual)*1000.])
		if item.material!="deep_slate_01" or zone.Index.vec(item.normal)!=Vector3.UP:
			errors.append(id+" 地坪材质或法线")
	return errors

func _interfaces() -> void:
	var methods:=[]
	for k in ["set_focus","set_night","set_low_detail","floor_height","blocked","anchors","set_gate_open","snapshot","restore"]:
		if zone.has_method(k):
			methods.append(k)
	check("冻结接口","九接口均可调用",methods.size()==9,methods)
	check("冻结接口","零偏移与半开区间",zone.position==Vector3.ZERO and zone.Index.contains(Vector3(-10240,-680,6144)) and not zone.Index.contains(Vector3(-6144,-300,7648)) and not zone.Index.contains(Vector3(-7500,-96,7400)) and not zone.Index.contains(Vector3(-7230,-150,10240)))
	var addresses: Dictionary={}
	for x in 16:
		for z in 16:
			var a: Vector2i=zone.Index.address(Vector3(-10240+256*x,-228,6144+256*z))
			addresses[a]=true
	check("冻结接口","寻址 256 格",addresses.size()==256 and addresses.has(Vector2i(24,88)) and addresses.has(Vector2i(39,103)))
	check("冻结接口","无可行面返回负无穷",zone.floor_height(Vector3(-10041,-325,9784))==-INF)
	for height in [-228.,-237.]:
		var p:=Vector3(-8192,height,8168)
		var h: float=zone.floor_height(p)
		var ray:=_sample_down(p)
		check("冻结接口","桥面与下穿层 %.0f"%height,absf(h-height)<.001 and absf(ray-height)<.002,[h,ray])
	var regs: Dictionary={}
	for a in zone.anchors():
		regs[a.id]=a
	check("冻结接口","锚点 ID 唯一",regs.size()==zone.anchors().size(),regs.size())
	for id in GATES:
		var spec: Array=GATES[id]
		var pos: Vector3=spec[0]
		var forward: Vector3=spec[1]
		check("冻结接口",id+" 标记和朝向",zone.get_node(id).position==pos and regs[id].position==pos and regs[id].kind=="gate" and regs[id].facing==forward)
		var rows: Array=zone.atlas.arches[id]
		var issues:=_seam_faults(id,rows)
		var mesh: Array=zone.Data.models["窟口·"+id].surface_get_arrays(0)
		var vertices: PackedVector3Array=mesh[Mesh.ARRAY_VERTEX]
		var hits:=0
		var support:=0
		for r in rows:
			for q in r.deck+r.arch:
				if vertices.has(zone.Index.vec(q)):
					hits+=1
			for width in [-5.99,-3.,0.,3.,5.99]:
				var pt: Vector3=pos+spec[2]*width-forward*maxf(.02,r.d)
				if absf(zone.floor_height(pt)+300)<.0002 and absf(_sample_down(pt)+300)<.002:
					support+=1
		check("冻结接口",id+" 三排剖面、实物顶点与物理射线",issues.is_empty() and hits==36 and support==15,[hits,support,issues])
		var injected_rows:=rows.duplicate(true)
		injected_rows[2].deck[2][1]+=.001
		var detection:=_seam_faults(id,injected_rows)
		injected[id]=detection
		check("故障注入",id+" 毫米错位定位，原件复查",detection.size()==1 and detection[0].contains(id+"/deck/0/2") and _seam_faults(id,rows).is_empty(),detection)
		var limit: Vector3=pos-forward*10.
		var test: Vector3=pos-forward*7.
		var cast:=PhysicsRayQueryParameters3D.create(limit-forward*1.2+Vector3.UP,test+Vector3.UP,4)
		var space: PhysicsDirectSpaceState3D=zone.get_world_3d().direct_space_state
		var closed: bool=zone.blocked(test) and not zone.blocked(limit) and zone.nearest(limit).kind=="gate" and not space.intersect_ray(cast).is_empty()
		zone.set_gate_open(id,true)
		zone.set_gate_open(id,true)
		var opened: bool=not zone.blocked(test) and zone.nearest(limit).is_empty() and space.intersect_ray(cast).is_empty()
		zone.set_gate_open(id,false)
		pending_gate[id]=cast
		reclosed[id]=[closed,opened,zone.blocked(test),not space.intersect_ray(cast).is_empty()]
	var before: Dictionary=zone.snapshot()
	zone.set_focus(SPAWN)
	var high: int=zone.live_decorations
	zone.set_low_detail(true)
	var low: int=zone.live_decorations
	zone.set_night(1.)
	var active: bool=zone.materials.fall.get_shader_parameter("night")==1. and zone.materials.surface.get_shader_parameter("lean")
	zone.set_low_detail(false)
	zone.set_night(0.)
	check("冻结接口","高低档与昼夜往返不影响状态和分层",active and high>low and high==zone.live_decorations and before==zone.snapshot() and zone.floor_height(SPAWN)==SPAWN.y,[high,low,zone.live_decorations])

func _check_gate_close() -> void:
	# 关闭当步检查 blocked；另在下一真实物理帧复查重新插入的碰撞体。
	for id in pending_gate:
		var ray: Dictionary=zone.get_world_3d().direct_space_state.intersect_ray(pending_gate[id])
		var enabled: bool=not ray.is_empty() and ray.collider.name=="31_止步_"+id
		var states: Array=reclosed[id]
		check("冻结接口",id+" 默认关闭、开口及下一物理帧关回",states[0] and states[1] and states[2] and enabled,
			{"default":states[0],"opened":states[1],"blocked_now":states[2],"same_tick_ray":states[3],"next_physics_ray":enabled})

func _zip() -> void:
	var start:=position_of("zip")
	var end: Vector3=zone.point(zone.atlas.zip.end)
	fixture(start)
	tap(KEY_E)
	until(.428)
	check("索道","已离开起点且梭车移动",trip.mode=="zip" and trip.ratio>=.428 and zone.slide>.1,zone.slide)
	tap(KEY_X)
	var foot: Vector3=body.position
	var hand: Vector3=trip.hand
	var car: Vector3=zone.parts.car.position
	var progress: float=trip.ratio
	var slide: float=zone.slide
	stroke(KEY_X,true,true)
	stroke(KEY_W)
	advance(90)
	stroke(KEY_W,false)
	var drift:=[foot.distance_to(body.position),hand.distance_to(trip.hand),car.distance_to(zone.parts.car.position),absf(trip.ratio-progress),absf(zone.slide-slide)]
	check("索道","急停 90 步，脚、手、梭车、进度和索位无漂移",trip.frozen and drift.max()<.00001 and body.velocity==Vector3.ZERO,drift)
	app.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	stroke(KEY_E)
	advance(12)
	app.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	advance(20)
	check("索道","失焦清键，回到窗口仍制动",trip.frozen and not app.suspended and body.position==foot and app.controls.move()==Vector2.ZERO)
	tap(KEY_E)
	advance(20)
	check("索道","明确继续后才前进",not trip.frozen and progress<trip.ratio and body.position.distance_to(foot)>1.)
	var finished:=settle()
	check("索道","正常落地无恢复",finished and on_ground(end) and body.recoveries==0,str(body.position))
	fixture(start)
	tap(KEY_E)
	until(.68)
	tap(KEY_X)
	tap(KEY_X)
	advance(12)
	var back: bool=trip.returning and trip.direction<0 and not trip.frozen
	var rollback: Vector3=body.position
	tap(KEY_X)
	advance(23)
	check("索道","收索途中仍能急停",trip.frozen and body.position==rollback,[str(rollback),str(body.position)])
	if trip.frozen:
		tap(KEY_E)
	finished=settle()
	check("索道","二次取消后沿索回到出发台",back and finished and on_ground(start) and zone.slide==0 and zone.snapshot()==datum,str(body.position))
	fixture(start)
	tap(KEY_SPACE)
	advance(5)
	var airborne: bool=not body.is_on_floor()
	tap(KEY_E)
	check("索道","悬空时不能把错误原点记成安全台",airborne and not trip.busy(),[airborne,trip.mode])

func _climb(i: int) -> void:
	var start:=position_of("climb/"+str(i))
	var end:=position_of("lower/"+str(i))
	var name: String=zone.atlas.action_paths[i].label
	fixture(start)
	tap(KEY_E)
	var tied: Dictionary=zone.snapshot()
	check("攀缘",name+" 实物挂索",zone.parts["rope/"+str(i)].visible and tied.ropes==1<<i and not trip.busy())
	tap(KEY_E)
	until(.527)
	var up: float=body.position.y-start.y
	tap(KEY_X)
	tap(KEY_X)
	var reversed: bool=trip.returning
	var completed:=settle()
	check("攀缘",name+" 半途取消及重复取消",completed and up>21 and reversed and on_ground(start) and zone.snapshot()==tied,[up,str(body.position)])
	tap(KEY_E)
	until(.934)
	var at_lip: bool=trip.pose=="vault"
	tap(KEY_X)
	completed=settle()
	check("攀缘",name+" 翻越临界掉头",at_lip and completed and on_ground(start) and zone.snapshot()==tied)
	action_poses.clear()
	tap(KEY_E)
	completed=settle()
	check("攀缘",name+" 握绳、攀缘、翻越连续落地",completed and on_ground(end) and action_poses.has_all(["grip","climb","vault"]),[action_poses.duplicate(),str(body.position)])
	tap(KEY_E)
	until(.41)
	var descent: bool=trip.mode=="lower"
	tap(KEY_X)
	completed=settle()
	check("攀缘",name+" 下索取消回到上端",completed and descent and on_ground(end))
	tap(KEY_E)
	completed=settle()
	check("攀缘",name+" 下索回到下端",completed and on_ground(start) and zone.snapshot()==tied)

func _safety_input() -> void:
	var start:=position_of("zip")
	fixture(start)
	var before: int=body.recoveries
	tap(KEY_E)
	until(.231)
	stroke(KEY_X)
	stroke(KEY_ESCAPE)
	stroke(KEY_X,false)
	stroke(KEY_ESCAPE,false)
	advance(2)
	check("制动输入","同一步的两种急停键只制动一次",trip.frozen and not trip.returning,[trip.frozen,trip.returning])
	fixture(start)
	tap(KEY_E)
	until(.242)
	# 两个不同设备同帧操作，继续键不能抵消刚按下的急停。
	pad(JOY_BUTTON_B,true)
	touch("interact",true)
	touch("interact",false)
	advance(2)
	var stop: Vector3=body.position
	pad(JOY_BUTTON_B,true)
	advance(15)
	pad(JOY_BUTTON_B,false)
	check("制动输入","手柄制动优先于同帧误触，长按不反向",trip.frozen and not trip.returning and body.position==stop,[trip.frozen,trip.returning])
	touch("interact",true)
	touch("interact",false)
	advance(8)
	check("制动输入","换手后触屏松闸能继续前进",not trip.frozen and not trip.returning and body.position.distance_to(stop)>.3)
	touch("cancel",true)
	advance(14)
	touch("cancel",true)
	advance(8)
	touch("cancel",false)
	check("制动输入","同一触点重复按下仍保持锁止",trip.frozen and not trip.returning and app.hud.hint.contains("握") and app.hud.hint.contains("退"),app.hud.hint)
	touch("cancel",true)
	touch("cancel",false)
	advance(5)
	var backing: bool=trip.returning
	var arrived:=settle()
	check("制动输入","松手再按才退回，落地不触发恢复",arrived and backing and on_ground(start) and body.recoveries==before and zone.snapshot()==datum)
	fixture(start)
	tap(KEY_E)
	until(.309)
	stop=body.position
	app.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	app.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	app.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	tap(KEY_E)
	advance(13)
	var still_stopped: bool=app.suspended and trip.frozen and body.position==stop
	app.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	advance(12)
	check("制动输入","应用仍暂停时单独恢复窗口焦点不能松闸",still_stopped and not app.suspended and trip.frozen and body.position==stop,[still_stopped,trip.frozen])
	fixture(position_of("lift/0"))
	tap(KEY_E)
	until(.369)
	stop=body.position
	var frozen_station: float=zone.station
	tap(KEY_TAB)
	app.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	app.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	stroke(KEY_W)
	advance(28)
	var held: bool=app.hud.help and trip.pause_on_blur and body.position==stop and zone.station==frozen_station
	stroke(KEY_W,false)
	tap(KEY_ESCAPE)
	advance(8)
	check("制动输入","手记与失焦叠加，关闭手记才恢复吊篮",held and not app.hud.help and not trip.pause_on_blur and zone.station>frozen_station,[held,zone.station])
	tap(KEY_X)
	arrived=settle()
	var returned: bool=arrived and on_ground(position_of("lift/0")) and zone.station==0 and zone.snapshot()==datum
	var from: Vector3=body.position
	app.camera.yaw=0.
	stroke(KEY_A)
	advance(21)
	stroke(KEY_A,false)
	advance(16)
	check("制动输入","吊篮取消后仍能正常行走",returned and body.is_on_floor() and body.position.distance_to(from)>1. and body.velocity.length()<.05 and body.recoveries==before,body.position.distance_to(from))

func _basket() -> void:
	var top:=position_of("lift/0")
	var bottom:=position_of("lift/1")
	fixture(top)
	tap(KEY_E)
	until(.462)
	var started: bool=zone.station>.26 and zone.parts.filled.visible
	tap(KEY_X)
	var completed:=settle()
	check("吊篮","载人取消，吊篮、绳长、泉水不结算",started and completed and on_ground(top) and zone.station==0 and not zone.parts.filled.visible and zone.snapshot()==datum,zone.station)
	tap(KEY_E)
	completed=settle()
	var lower: Dictionary=zone.snapshot()
	check("吊篮","下放后送水只结算一次",completed and on_ground(bottom) and lower.basket_low and lower.water and zone.book.inventory()[OWNER+"清泉"]==1)
	tap(KEY_E)
	completed=settle()
	check("吊篮","回桥后仍保持已送水",completed and on_ground(top) and not zone.snapshot().basket_low and zone.snapshot().water)
	fixture(bottom)
	tap(KEY_E)
	until(.529)
	var calling: bool=trip.mode=="call" and zone.station>.37
	tap(KEY_X)
	completed=settle()
	check("吊篮","召篮取消不移动旅人、不误结算",calling and completed and on_ground(bottom) and zone.station==0 and zone.snapshot()==datum)
	tap(KEY_E)
	completed=settle()
	check("吊篮","召空篮不增添清泉",completed and on_ground(bottom) and zone.station==1. and not zone.book.values.water)

func _angles() -> void:
	# 直接从桩侧经过原交互半径。不能只保证从标记中心起步是安全的。
	for test in [["zip",Vector3(2.1,0,-.08)],["zip",Vector3(-2.02,0,0)],
			["climb/0",Vector3(-1.95,0,-.23)],["lift/0",Vector3(0,0,.86)]]:
		var key: String=test[0]
		var start: Vector3=position_of(key)+test[1]
		fixture(start)
		var contacts:=contact_count
		var before: int=body.recoveries
		var valid:=on_ground(start) and str(zone.nearest(body.position).get("id",""))==OWNER+key
		if key=="climb/0":
			tap(KEY_E)
		var initial: Dictionary=zone.snapshot()
		tap(KEY_E)
		until(.161)
		var moved: bool=trip.busy() and trip.ratio>=.161
		tap(KEY_X)
		if key=="zip":
			tap(KEY_X)
		var done:=settle()
		var clean:=contact_count==contacts
		check("斜向起步",key+" 从 "+str(test[1])+" 接入再退回原脚点",
			valid and moved and done and clean and on_ground(start) and body.recoveries==before and zone.snapshot()==initial,
			{"from":str(start),"end":str(body.position),"valid":valid,"moved":moved,"clean":clean})
	var edge:=position_of("zip")+Vector3(1.65,0,1.54)
	fixture(edge)
	var can_see: bool=on_ground(edge) and zone.nearest(body.position).get("id","")==OWNER+"zip"
	tap(KEY_E)
	advance(25)
	check("斜向起步","桩柱隔在脚点与握位之间，保留位置并提示绕行",
		can_see and not trip.busy() and on_ground(edge) and app.hud.words.contains("绕") and zone.slide==0.,
		[can_see,str(body.position),trip.mode,app.hud.words])
	var side:=position_of("zip")+Vector3.RIGHT*2.1
	fixture(side)
	var rescues: int=body.recoveries
	tap(KEY_E)
	advance(12)
	var midway: bool=trip.approaching() and body.position.distance_to(side)>.14 and zone.slide==0.
	tap(KEY_X)
	var at: Vector3=body.position
	advance(19)
	var steady: bool=trip.frozen and body.position==at and trip.ratio==0.
	tap(KEY_X)
	var back:=settle()
	check("斜向起步","尚未握索也能锁止和按原路取消",midway and steady and back and on_ground(side) and zone.slide==0. and body.recoveries==rescues,[midway,steady,str(body.position)])

func _water() -> void:
	# 起点比真实水位高 1.11 米，让重力推动胶囊跌入实际体积。
	var water: Vector3=zone.point(zone.atlas.volumes[3].center)
	fixture(SPAWN)
	var dry:=SPAWN+Vector3.RIGHT*2.
	body.stand(water+Vector3.UP*1.11)
	body.safe=dry
	var before: int=body.recoveries
	var airborne:=0
	while body.recoveries==before and airborne<80:
		advance(1)
		airborne+=1
	advance(48)
	check("落水","无休息记录时只恢复一次，落在最近干地",airborne>1 and airborne<80 and body.recoveries==before+1 and on_ground(dry),[airborne,str(body.position),body.recoveries-before])
	stroke(KEY_W)
	advance(20)
	stroke(KEY_W,false)
	advance(15)
	check("落水","离水后可再次行走和停步",body.position.distance_to(dry)>1. and body.is_on_floor() and body.recoveries==before+1,body.position.distance_to(dry))
	for i in 8:
		var rest:=position_of("rest/"+str(i))
		fixture(rest)
		tap(KEY_E)
		tap(KEY_E)
		var state: Dictionary=zone.snapshot()
		before=body.recoveries
		body.position=water
		advance(45)
		check("落水","歇脚台 %d 归处有效且不连环恢复"%(i+1),state.camp==i and on_ground(rest) and body.recoveries==before+1 and zone.snapshot()==state,[state.camp,str(body.position),body.recoveries-before])
	for i in zone.atlas.volumes.size():
		var pool: Dictionary=zone.atlas.volumes[i]
		var c: Vector3=zone.point(pool.center)
		check("落水",pool.label+" 水面上下分界",zone.in_water(c) and not zone.in_water(c+Vector3.UP*.52))
	fixture(SPAWN)
	body.safe=Vector3(-10127.,-319.,9717.)
	before=body.recoveries
	body.position=water
	advance(57)
	check("落水","无效记录退回出生点",on_ground(SPAWN) and body.recoveries==before+1)
	fixture(SPAWN)
	body.safe=dry+Vector3.UP*1.87
	body.position=water
	advance(1)
	check("落水","回位当帧消除悬空高度",absf(body.position.y-SPAWN.y)<.035,str(body.position))
	fixture(position_of("zip"))
	tap(KEY_E)
	until(.36)
	tap(KEY_X)
	before=body.recoveries
	body.position=water
	advance(27)
	check("落水","制动中意外入水能解除动作并清理索位",not trip.busy() and body.recoveries==before+1 and on_ground(position_of("zip")) and zone.slide==0.,[trip.mode,body.recoveries-before,str(body.position)])
	for id in ["lift/0","lift/1","climb/2"]:
		var origin:=position_of(id)
		fixture(origin)
		if id.begins_with("climb"):
			tap(KEY_E)
		var state: Dictionary=zone.snapshot()
		tap(KEY_E)
		until(.412)
		tap(KEY_X)
		advance(8)
		var rolling_back: bool=trip.returning and trip.busy()
		before=body.recoveries
		body.position=water
		stroke(KEY_W)
		advance(33)
		stroke(KEY_W,false)
		check("落水",id+" 退回中入水只恢复一次，清键且无额外结算",
			rolling_back and body.recoveries==before+1 and on_ground(origin) and not trip.busy() and zone.station==0. and not zone.parts.filled.visible and zone.snapshot()==state,
			[body.recoveries-before,str(body.position),zone.station])

func _camera_input() -> void:
	var house: Vector3=zone.point(zone.atlas.huts[0].p)
	fixture(house+Vector3(2.41,0,.46))
	var camera=app.camera
	camera.yaw=PI*.5
	camera.pitch=0.
	camera.snap=true
	advance(2)
	var contracted: float=camera.reach
	var hit: bool=camera.last_hit
	var across:=PhysicsRayQueryParameters3D.create(camera.pivot,camera.position,7)
	var clean: bool=zone.get_world_3d().direct_space_state.intersect_ray(across).is_empty()
	camera.yaw=PI*1.5
	advance(2)
	var partial: float=camera.reach
	advance(65)
	check("输入镜头","贴墙收臂，镜头与肩之间无墙，离墙渐放",hit and clean and contracted<.95 and contracted>.17 and partial>contracted and camera.reach>3.73,[contracted,partial,camera.reach])
	fixture(SPAWN)
	var controls=app.controls
	stroke(KEY_W)
	var button:=InputEventMouseButton.new()
	button.button_index=MOUSE_BUTTON_RIGHT
	button.pressed=true
	root.push_input(button,true)
	var axis:=InputEventJoypadMotion.new()
	axis.axis=JOY_AXIS_RIGHT_X
	axis.axis_value=.69
	root.push_input(axis,true)
	for i in 2:
		var t:=InputEventScreenTouch.new()
		t.index=i
		t.pressed=true
		t.position=Vector2(100+i*600,213)
		root.push_input(t,true)
	var fingers: bool=controls.fingers.size()==2 and controls.dragging and controls.move().length()>.5 and controls.look_stick.length()>.1
	app.set_suspended(true)
	var released: bool=controls.fingers.is_empty() and controls.move()==Vector2.ZERO and not controls.dragging and controls.look_stick==Vector2.ZERO and controls.held.is_empty()
	app.set_suspended(false)
	check("输入镜头","多指、手柄、键鼠在失焦时清空",fingers and released,[fingers,released])
	var gain: float=app.sound.fall_gain
	camera.yaw+=PI
	app.sound.tick(0.,body.position,trip)
	var same: bool=app.sound.fall_gain==gain
	tap(KEY_M)
	var quiet: bool=app.sound.muted
	for key in app.sound.loops:
		quiet=quiet and app.sound.loops[key].volume_db<=-79.
	tap(KEY_M)
	check("输入镜头","旋转相机不跳变水声，三路静音可恢复",same and quiet and not app.sound.muted and app.sound.banks.size()==3 and zone.Data.clips.size()==12)

func _ledger() -> void:
	fixture(SPAWN)
	check("隔离档","缺档不覆盖当前状态",not app.load_local() and zone.snapshot()==datum,app.slot.notes.duplicate())
	var broken: Dictionary=zone.snapshot()
	broken.erase("water")
	zone.restore(broken)
	injected["state"]=zone.book.diagnostics.duplicate()
	check("故障注入","缺字段可定位并补全",not zone.book.values.water and str(zone.book.diagnostics).contains("water") and zone.snapshot()==datum,injected.state)
	var typo: Dictionary=zone.snapshot()
	typo.camp=6
	typo.ropes=1024
	zone.restore(typo)
	check("隔离档","非法休息台与绳索掩码不生效",zone.snapshot().camp==-1 and zone.snapshot().ropes==0,zone.book.diagnostics.duplicate())
	fixture(position_of("hut/curd"))
	tap(KEY_E)
	until(.692)
	tap(KEY_X)
	check("隔离档","点卤中断无多发",not zone.book.values.curd and not zone.parts.curd.visible and not trip.busy())
	tap(KEY_E)
	var ready:=settle()
	tap(KEY_E)
	var completed: Dictionary=zone.snapshot()
	check("隔离档","豆花完成后重复操作仍只得两碗",ready and completed.curd and zone.book.inventory()[OWNER+"豆花"]==2 and zone.parts.curd.visible)
	fixture(position_of("zip"),false)
	tap(KEY_E)
	until(.538)
	tap(KEY_X)
	tap(KEY_F5)
	var saved:=int(app.slot.revision)>0
	tap(KEY_F9)
	advance(12)
	check("隔离档","索上存读只恢复已结算账本，回到桥头",saved and not trip.busy() and on_ground(SPAWN) and zone.snapshot()==completed and zone.slide==0.)
	fixture(position_of("hut/share"),false)
	tap(KEY_E)
	ready=settle()
	tap(KEY_E)
	var served: Dictionary=zone.snapshot()
	check("隔离档","合席留一碗且只结算一次",ready and served.served and zone.book.inventory()[OWNER+"豆花"]==1 and zone.parts.shared.visible and not zone.parts.curd.visible)
	fixture(zone.get_node("Return").position,false)
	tap(KEY_E)
	var saved_end: bool=app.ended and app.slot.revision>=2
	tap(KEY_E)
	advance(12)
	check("隔离档","归碗结束及重新进入",saved_end and not app.ended and zone.snapshot()==served and on_ground(SPAWN))
	var latest: String=app.slot.path(app.slot.current)
	if latest.get_base_dir().get_file().begins_with("31_test_"):
		var file:=FileAccess.open(latest,FileAccess.WRITE)
		if file:
			file.store_string("{")
			file.close()
		# JSON 数字先经正式 restore 校正为账本整数，按游戏实际读取后的完整字典比较。
		var restored: bool=app.load_local()
		check("隔离档","仅破坏测试最新档，前一档可回退",restored and zone.snapshot()==completed and app.slot.revision==1 and not app.slot.notes.is_empty(),[app.slot.notes.duplicate(),zone.snapshot()])
	else:
		check("隔离档","拒绝非隔离路径故障注入",false)

func _journey() -> void:
	# 下面由同一个控制器从桥头出发，串联各案的真实接点。
	var route=load("res://tests/31_short_trip.gd").new()
	fixture(SPAWN)
	var summary: Dictionary=route.run(app)
	observations["short_trip"]=summary
	check("实物短线","吊篮、三道绳、点卤、滑索、合席及归碗",summary.ok,summary.get("error","已走通"))
	var saved_rev: int=app.slot.revision
	touch("interact",true)
	touch("interact",false)
	advance(12)
	check("实物短线","归碗后触屏重进桥头，绳、席面和碗数保持",summary.ok and not app.ended and on_ground(SPAWN) and app.slot.revision==saved_rev and summary.state==zone.snapshot() and summary.inventory==zone.book.inventory() and zone.parts.shared.visible)

func _original() -> void:
	var path:=home.path_join("proof/headless/31_traverse.json")
	if FileAccess.file_exists(path):
		var report: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path))
		var old_sha:=FileAccess.get_sha256(path)
		check("原证据","原 41 段报告未覆盖",old_sha==ORIGINAL and report.completed.size()==41 and report.issues.is_empty() and report.recoveries==0 and report.steps==117926,old_sha)
		observations["prior_read_only"]={"legs":report.completed.size(),"steps":report.steps,"unique_m":report.unique_route_m,"recoveries":report.recoveries}
	else:
		observations["prior_read_only"]="仅复制 project 时无历史报告，未复核"
	var actual:=FileAccess.get_sha256(ROOT+"art/31_district.res")
	check("原证据","原编译资产摘要未变",actual==ARCHIVE,actual)
	# 直接从项目正在使用的 .res 回读。按顶点与索引去重，不按名称、颜色或摆放次数计数。
	var geometry: Dictionary={}
	var clips: Dictionary={}
	var unique: Dictionary={}
	for key in zone.atlas.masters:
		var geo: Array=zone.Data.models[key].surface_get_arrays(0)
		var vertices: PackedVector3Array=geo[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array=geo[Mesh.ARRAY_INDEX]
		var hash_ctx:=HashingContext.new()
		hash_ctx.start(HashingContext.HASH_SHA256)
		hash_ctx.update(vertices.to_byte_array())
		hash_ctx.update(indices.to_byte_array())
		var digest:=hash_ctx.finish().hex_encode()
		geometry[key]={"sha256":digest,"vertices":vertices.size(),"triangles":indices.size()/3}
		unique[digest]=true
	check("主场景素材","编译工艺母件的几何数据互异",geometry.size()==36 and unique.size()==36,[geometry.size(),unique.size()])
	unique.clear()
	for key in zone.Data.clips:
		var wav: AudioStreamWAV=zone.Data.clips[key]
		var ctx:=HashingContext.new()
		ctx.start(HashingContext.HASH_SHA256)
		ctx.update(wav.data)
		var digest:=ctx.finish().hex_encode()
		clips[key]={"pcm_sha256":digest,"rate":wav.mix_rate,"channels":2 if wav.stereo else 1}
		unique[digest]=true
	check("主场景素材","编译音源按实际采样数据去重",clips.size()==12 and unique.size()==12,[clips.size(),unique.size()])
	observations["assets"]={"masters":geometry,"clips":clips,"mesh_count":zone.Data.models.size(),"instances":zone.atlas.instances.size()}

func _finish() -> void:
	ready_to_test=false
	if checks_done.size()!=15:
		check("运行","全套案例执行完毕",false,checks_done)
	exit_status=0 if failures.is_empty() and results.size()>=117 else 1
	var report:={"engine":Engine.get_version_info().string,"driver":DisplayServer.get_name(),"run_id":run_id,
		"scope":"主场景无窗口物理与输入。未实绘、未真机、无外接人物。",
		"main":main_path,"tests":results,"count":results.size(),"failed":failures.size(),
		"observations":observations,"injected":injected,"key_events":events,
		"pad_buttons":pad_events,"touch_buttons":touch_events,"stages":checks_done.size(),
		"ms":Time.get_ticks_msec()-starting,"static_bytes_at_end":OS.get_static_memory_usage(),
		"exit":exit_status}
	var folder:=home.path_join("proof/headless")
	if not run_id.is_empty():
		folder=home.path_join("_local/31_check_"+run_id)
	DirAccess.make_dir_recursive_absolute(folder)
	var out:=FileAccess.open(folder.path_join("31_verify.json"),FileAccess.WRITE)
	if out:
		out.store_string(JSON.stringify(report,"\t"))
		out.close()
	else:
		exit_status=1
	print("31 独立复测 | ",results.size()," 项 | 失败 ",failures.size()," | 键事件 ",events," | 返回码 ",exit_status)
	_stop.call_deferred()

func _stop() -> void:
	if is_instance_valid(app):
		if app.has_method("shut_down") and app.ready_for_input:
			app.shut_down(exit_status)
			return
		app.queue_free()
	await process_frame
	quit(exit_status)
