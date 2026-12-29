extends SceneTree

## 独立加载回归。通过 Viewport 投送实体键事件，角色由真实物理帧和 move_and_slide 推进。
const L=preload("res://districts/glass_deep/42_inkreef/42_layout.gd")
const Traverse=preload("42_traverse.gd")
const Life=preload("42_life.gd")
const MOD:="res://districts/glass_deep/42_inkreef/module.tscn"
const MAIN:="res://demo/42_guest.tscn"
const PORTS:=["set_focus","set_night","set_low_detail","floor_height","blocked","anchors","set_gate_open","snapshot","restore"]
const EXPECT:={
	"D41_42":[Vector3(-6144,-300,-7456),Vector3.LEFT,Vector3.BACK],
	"D42_43":[Vector3(-2048,-264,-7968),Vector3.RIGHT,Vector3.BACK],
	"D37_42":[Vector3(-4448,-312,-10240),Vector3.FORWARD,Vector3.RIGHT]
}
var good:=0
var errors:Array=[]
var guest
var district
var traveled:=0.
var start_ms:=0
var slot_id:=""

func _initialize() -> void:
	call_deferred("run")

func expect(ok:bool,what:String) -> void:
	if ok:
		good+=1
		print("通过　",what)
	else:
		errors.append(what)
		printerr("失败　",what)

func _ticks(n:int) -> void:
	for i in n: await physics_frame

func _key(code:int,down:bool) -> void:
	var event:=InputEventKey.new()
	event.physical_keycode=code
	event.keycode=code
	event.pressed=down
	root.push_input(event,true)

func _tap(code:int) -> void:
	_key(code,true)
	await _ticks(2)
	_key(code,false)
	await _ticks(1)

func _walk(code:int,goal:float,axis:int,direction:float,max_ticks:=280) -> void:
	var steps:=0
	var p:Vector3=guest.body.position
	_key(code,true)
	while direction*(goal-guest.body.position[axis])>.28 and steps<max_ticks:
		await physics_frame
		var now:Vector3=guest.body.position
		traveled+=now.distance_to(p)
		p=now
		steps+=1
	_key(code,false)
	await _ticks(12)
	print("按键 ",OS.get_keycode_string(code)," 物理步数 ",steps," 相对位置 ",guest.body.position-L.S)
	expect(steps<max_ticks and absf(guest.body.position[axis]-goal)<.55,"按键位移到达 %s"%OS.get_keycode_string(code))

func _ray(a:Vector3,b:Vector3,layer:int) -> Dictionary:
	var query:=PhysicsRayQueryParameters3D.create(a,b,layer)
	query.hit_back_faces=true
	return district.get_world_3d().direct_space_state.intersect_ray(query)

func _seam(id:String) -> String:
	var m:Marker3D=district.get_node(id)
	var ref:Array=EXPECT[id]
	var e:Vector3=ref[0]
	var u:Vector3=ref[2]
	if m.position.distance_to(e)>.0001: return id+" 中心偏差 %.6f 米"%m.position.distance_to(e)
	if (-m.basis.z).distance_to(ref[1])>.0001: return id+" 外向法线"
	var a:Dictionary=district.ground.mouths[id]
	if a.normal!=Vector3.UP or a.material!="deep_slate_01": return id+" 地面法线或材质"
	if a.start!=e-ref[1]*16. or a.end!=e: return id+" 平坡长度"
	var expected:=[[ -6,0],[-6,7],[-4,9],[0,10],[4,9],[6,7],[6,0]]
	for i in 7:
		var p:Vector3=e+u*expected[i][0]+Vector3.UP*expected[i][1]
		if a.profile[i].distance_to(p)>.0001: return id+" 拱端点 "+str(i)
	for j in 5:
		var p:=e+u*(j-2)*3.
		if a.line[j].distance_to(p)>.0001: return id+" 底边点 "+str(j)
		for d in [.5,8.,15.5]:
			var x:Vector3=p-ref[1]*d
			if absf(district.floor_height(x)-e.y)>.0001: return id+" 平坡高差"
	return ""

func _ports() -> void:
	for interface_name in PORTS: expect(district.has_method(interface_name),"接口 "+interface_name)
	expect(district.position==Vector3.ZERO and district.get_node("Spawn").position==L.S and district.get_node("Return").position==L.R,"根节点与本区两个标记")
	var registered:={}
	for a in district.anchors(): registered[a.id]=a
	expect(registered.size()==district.anchors().size(),"登记点编号唯一")
	for id in EXPECT:
		var g:Array=EXPECT[id]
		var p:Vector3=g[0]-g[1]*11.
		var q:Vector3=g[0]-g[1]*9.
		var at:Vector3=g[0]-g[1]*10.
		expect(registered.has(id) and registered[id].position==g[0] and registered[id].kind=="gate" and _seam(id)=="","冻结接缝 "+id+" 位置、剖面、法线、材质与 16 米平坡")
		expect(district.blocked(q) and not district.blocked(p) and district.nearest(p).position==at and district.ground.gate_rails[id].visible,id+" 本侧 10 米默认拦停及交互")
		expect(not _ray(p+Vector3.UP,q+Vector3.UP,L.SHUT).is_empty(),id+" 默认物理拦索")
		district.set_gate_open(id,true)
		await _ticks(1)
		expect(not district.blocked(q) and not district.ground.gate_rails[id].visible and _ray(p+Vector3.UP,q+Vector3.UP,L.SHUT).is_empty(),id+" 显式打开同步物理和可见性")
		var regular:Dictionary=district.snapshot()
		regular["open"]={"D41_42":false,"D42_43":true,"D37_42":true}
		district.restore(regular)
		expect(not district.blocked(q) and district.nearest(p).is_empty(),id+" 存档不改变宿主开口权，开口后屏蔽终点")
		district.set_gate_open(id,false)
		await _ticks(1)
		district.restore(regular)
		expect(district.blocked(q) and district.ground.gate_rails[id].visible and not _ray(p+Vector3.UP,q+Vector3.UP,L.SHUT).is_empty(),id+" 可关闭恢复")
		var full_clearance:=true
		for side in [-5.92,-3.,0.,3.,5.92]:
			for inset in [.22,3.7,8.,12.4,15.86]:
				var origin:Vector3=g[0]+g[2]*side-g[1]*inset
				var floorhit:=_ray(origin+Vector3.UP*.2,origin-Vector3.UP*.32,L.SURFACE)
				if floorhit.is_empty() or absf(floorhit.position.y-origin.y)>.001 or floorhit.normal.y<.9999: full_clearance=false
				if not _ray(origin+Vector3.UP*.06,origin+Vector3.UP*6.998,L.SOLID|L.LOW_ROOF).is_empty(): full_clearance=false
		expect(full_clearance,id+" 两侧各六米内 25 处实面取高和七米净空")
	# 在当前运行实例注入 1 毫米，文件从未修改。
	var marker:Marker3D=district.get_node("D41_42")
	var saved:=marker.position
	marker.position.y+=.001
	var msg:=_seam("D41_42")
	marker.position=saved
	expect(msg.begins_with("D41_42 中心偏差") and _seam("D41_42").is_empty(),"一毫米反例已拦截并复原　"+msg)
	expect(district.floor_height(Vector3(-2048,-264,-7968))==-INF and district.floor_height(Vector3(NAN,-228,0))==-INF and district.blocked(L.S+Vector3.UP*8.),"半开边界、非数与无可达面")
	for side in [-18.,18.]:
		var top:=L.p(side,-126.,.5)
		var bottom:=L.p(side,-126.,-9.12)
		var high:float=district.floor_height(top)
		var low:float=district.floor_height(bottom)
		var rays:=true
		for a:Vector3 in [top,bottom]:
			var hit:=_ray(a+Vector3.UP,a-Vector3.UP,L.SURFACE)
			if hit.is_empty() or absf(hit.position.y-district.floor_height(a))>.001: rays=false
		var ceiling:=_ray(bottom+Vector3.UP,bottom+Vector3.UP*6.,L.LOW_ROOF)
		expect(high-low>9. and rays and not ceiling.is_empty(),"桥廊双层查高与实体顶拱 X=%s　%.3f / %.3f"%[side,high,low])

func _art() -> void:
	expect(district.building.root.get_child_count()>12 and district.ground.ground_body!=null,"真实建筑、路面与物理已挂接")
	expect(district.decor.features.size()==35 and district.decor.live_count>20,"母件目录 35 种，出生点实装 %d 个近景实例"%district.decor.live_count)
	var levels:=[]
	for i in 6: levels.append(L.tide(i,district.seconds))
	var valid:bool=district.pools.pool_meshes.size()==6
	for i in 6:
		var inst:MeshInstance3D=district.pools.pool_meshes[i]
		valid=valid and inst.mesh.get_surface_count()==1 and inst.mesh.surface_get_material(0)==district.palette.water[i] and district.pools.water_faces[i]>0 and levels.count(levels[i])==1
	expect(valid,"六座潮池有六个独立水位和非空网格　"+str(district.pools.water_faces))
	var all_sitting:=true
	for item in district.building.contacts:
		if absf(item[0].y-item[1])>.04: all_sitting=false
	expect(all_sitting and district.building.contacts.size()==12,"六处亭前柱脚与三角面接触")
	for key in ["shell","leaf"]:
		var p:Vector3=district.layout.places[key].position
		expect(absf(p.y-district.floor_height(p))<.00005,key+" 采集点顺坡贴地")
	var shell:Vector3=district.layout.places.shell.position
	var peak:=L.tide(0,.25*L.TIDE_SECONDS)
	var trough:=L.tide(0,.75*L.TIDE_SECONDS)
	expect(peak>shell.y+.11 and trough<shell.y-.08,"入口栉扇随潮露出，低水 %.3f，壳根 %.3f，满潮 %.3f"%[trough,shell.y,peak])
	var first:Dictionary=district.snapshot()
	district.set_focus(L.p(18,-136,-9.12))
	district.set_low_detail(true)
	var low_enabled:bool=not district.pools.upper.visible and not district.building.near.visible and district.decor.live_count>0
	for name in district.decor.live: low_enabled=low_enabled and name.ends_with("_L")
	district.set_night(.72)
	district.set_focus(L.S)
	district.set_low_detail(false)
	expect(low_enabled and district.pools.upper.visible and district.palette.night==.72 and district.snapshot()==first,"焦点、明暗与高低档切换保留潮时和玩法")
	district.set_night(0.)
	expect(district.building.page_count>50 and district.building.tunnels.stations.size()==8,"远路按三角面分段，八条洞路拥有独立地层与沟渠")
	print("42 岩相　",JSON.stringify(district.building.tunnels.stations))
	expect(district.motion.rain_count==216 and not district.motion.weather.visible,"四座浅池雨滴初始化，晴天不落雨")
	district.set_rain(.88)
	var full_rain:int=district.motion.weather.multimesh.visible_instance_count
	district.set_low_detail(true)
	var lite_rain:int=district.motion.weather.multimesh.visible_instance_count
	expect(district.motion.weather.visible and full_rain>lite_rain and lite_rain>0 and district.decor.bell.mesh.resource_name.ends_with("_L"),"低档雨滴减量且互动铜铃保留低档实物")
	district.set_rain(0.)
	district.set_low_detail(false)
	var clean:Dictionary=district.snapshot()
	for fields in [["owner","not_42"],["version",3],["seconds",NAN],["seconds",INF],["seconds",-1.],["visits",["mend","mend"]],["visits",["kitchen"]],["served",true],["cooked",true],["shell",1]]:
		var bad:=clean.duplicate(true)
		bad[fields[0]]=fields[1]
		district.restore(bad)
		expect(not district.last_restore_error.is_empty() and district.snapshot()==clean,"拒绝不合法状态且无部分写入　"+district.last_restore_error)
	district.restore(clean)
	expect(district.last_restore_error.is_empty() and district.snapshot()==clean,"反例完成后恢复好档")

func _play() -> void:
	var slot=guest.storage
	expect(guest.body.is_on_floor() and guest.body.position.distance_to(L.S)<.04 and not district.blocked(guest.body.position),"出生无需读档且物理站稳")
	expect(not slot.has_slot() and slot.read_slot(district).is_empty(),"独立核验目录缺档安全")
	await _walk(KEY_W,L.S.z-8.12,2,-1.)
	await _walk(KEY_A,L.S.x-2.16,0,-1.)
	expect(district.nearest(guest.body.position).get("key")=="shell","实际按键可接近栉扇")
	await _tap(KEY_E)
	expect(district.taken_shell and guest.last_event=="shell" and not district.decor.switches.shell and district.decor.switches.shell_chip,"E 拾贝并留下碎壳")
	await _tap(KEY_E)
	expect(district.taken_shell and guest.last_event.is_empty(),"重复拾取不再结算")
	await _tap(KEY_F5)
	var save:Dictionary=slot._valid(district,0)
	expect(not save.is_empty() and save.district.shell and not save.district.leaf,"F5 将首个采集结果写入隔离档")
	if save.is_empty(): return
	await _walk(KEY_D,L.S.x+.36,0,1.)
	await _walk(KEY_W,L.S.z-19.16,2,-1.)
	await _walk(KEY_D,L.S.x+2.56,0,1.)
	await _tap(KEY_E)
	expect(district.taken_leaf and guest.last_event=="leaf","键盘通过浅滩拾藻")
	await _tap(KEY_F5)
	# 故意使新的一代存档少一个字段，验证回退时不会出现跨代混合。
	var bad:Dictionary=slot._parse(1)
	if bad.is_empty():
		expect(false,"第二代隔离档存在")
		return
	bad.position=[bad.position.x,bad.position.y,bad.position.z]
	bad.district.erase("shell")
	var fp:=FileAccess.open(slot._path(1),FileAccess.WRITE)
	fp.store_string(JSON.stringify(bad))
	fp.close()
	var old:Dictionary=district.snapshot()
	district.restore(bad.district)
	expect(district.last_restore_error.contains("shell") and old==district.snapshot(),"缺字段反例定位且无部分写入　"+district.last_restore_error)
	expect(slot._valid(district,1).is_empty() and slot.error.contains("shell"),"落盘坏档被识别　"+slot.error)
	await _tap(KEY_F9)
	expect(district.taken_shell and not district.taken_leaf and guest.body.position.distance_to(save.position)<.12 and absf(district.seconds-save.district.seconds)<.17,"F9 自动回到前代位置、采集与水位")
	await _tap(KEY_F5)
	expect(not slot._valid(district,1).is_empty(),"修复不可用的一代并回读")
	await _walk(KEY_D,L.S.x+.25,0,1.)
	await _walk(KEY_W,L.S.z-19.16,2,-1.)
	await _walk(KEY_D,L.S.x+2.56,0,1.)
	await _tap(KEY_E)
	expect(district.taken_leaf and district.taken_shell,"从前代恢复后可以重新获得未保存的鲜藻")
	await _walk(KEY_A,L.S.x,0,-1.)
	await _walk(KEY_S,L.S.z-2.92,2,1.)
	await _walk(KEY_D,L.S.x+11.24,0,1.)
	await _tap(KEY_E)
	expect(district.cooked and guest.last_event=="cook" and not district.served,"前往粥铺并熬成鲜粥")
	await _tap(KEY_E)
	expect(guest.last_event=="already" and not district.served,"重复按键不重复烹煮")
	await _walk(KEY_A,L.S.x,0,-1.)
	await _walk(KEY_S,L.R.z-.34,2,1.)
	expect(guest.body.position.distance_to(L.R)<1. and district.nearest(guest.body.position).get("key")=="return","采集后可从干路逆向返回共食案")
	await _tap(KEY_E)
	expect(district.served and district.decor.switches.served and district.building.guide["return"].visible,"共食后碗和桌灯同步出现")
	await _tap(KEY_E)
	expect(guest.last_event=="return" and district.served,"共食结算只触发一次")
	await _tap(KEY_F5)
	var saved_clock:float=district.seconds
	var saved_pos:Vector3=guest.body.position
	var old_id:int=guest.get_instance_id()
	# 释放整个演示场景后重新实例化。只保留用于核验的数值和隔离文件后缀。
	guest.queue_free()
	await _ticks(3)
	expect(not is_instance_id_valid(old_id),"旧主场景完成释放")
	await _boot()
	expect(not district.served and not district.taken_shell and guest.body.position.distance_to(L.S)<.04,"新场景从 Spawn 和空行囊启动")
	await _tap(KEY_F9)
	expect(district.served and district.cooked and district.taken_shell and district.taken_leaf and district.decor.switches.served and district.building.guide["return"].visible,"新实例从磁盘重建成品与共食痕迹")
	expect(absf(district.seconds-saved_clock)<.18 and guest.body.position.distance_to(saved_pos)<.08,"新实例恢复水位和归庭落点")
	await _tap(KEY_L)
	await _tap(KEY_N)
	expect(district.lite and district.dark==1. and district.served and not district.decor.switches.shell,"读档后的输入可切换档位和明暗，采集状态不变")
	print("本用例累计按键移动 %.2f 米，不计为全区去重里程。"%traveled)
	# 只清理由本用例唯一后缀创建的两个微型测试文件。
	for i in 2:
		if slot.test_mode and slot.suffix.is_valid_int() and FileAccess.file_exists(slot._path(i)):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(slot._path(i)))

func run() -> void:
	start_ms=Time.get_ticks_msec()
	print("42_inkreef　独立启动回归　",Engine.get_version_info().string,"　",DisplayServer.get_name())
	expect(ProjectSettings.get_setting("rendering/renderer/rendering_method")=="gl_compatibility","Compatibility 项目设置")
	expect(ProjectSettings.get_setting("application/run/main_scene")==MAIN,"主场景指向 42_guest.tscn")
	for file in [MAIN,MOD,"res://districts/glass_deep/42_inkreef/42_module.gd"]:
		expect(FileAccess.file_exists(file),"文件存在 "+file)
	if not errors.is_empty(): _finish(); return
	var bare:PackedScene=load(MOD)
	if bare==null: expect(false,"单区场景可读取"); _finish(); return
	district=bare.instantiate()
	root.add_child(district)
	await _ticks(3)
	if not district.has_method("anchors") or not district.active:
		expect(false,"模块已初始化")
		_finish()
		return
	expect(district.find_children("*","Camera3D",true,false).is_empty() and district.find_children("*","WorldEnvironment",true,false).is_empty(),"运行模块无相机与全局环境")
	await _ports()
	_art()
	district.queue_free()
	await _ticks(2)
	slot_id=str(Time.get_ticks_usec())+str(OS.get_process_id())
	await _boot()
	expect(guest.get_viewport().get_camera_3d()==guest.get_node("Camera") and guest.get_node("Weather").environment!=null,"演示层独占相机和环境")
	await _play()
	guest.queue_free()
	await _ticks(2)
	if not OS.get_cmdline_user_args().has("--short42") and errors.is_empty():
		await _routes()
	_finish()

func _routes() -> void:
	# 只在自动测试进程调快无窗口时钟。每步仍按 1/60 秒，可在 -- 后指定 --normal-clock42。
	var speed:=1 if OS.get_cmdline_user_args().has("--normal-clock42") else 8
	var old_rate:=Engine.physics_ticks_per_second
	var old_speed:=Engine.time_scale
	var old_max:=Engine.max_physics_steps_per_frame
	Engine.max_physics_steps_per_frame=16
	Engine.physics_ticks_per_second=60*speed
	Engine.time_scale=float(speed)
	await _boot()
	print("长程步长　",guest.get_physics_process_delta_time(),"　测试时钟倍率 ",speed)
	expect(absf(guest.get_physics_process_delta_time()-1./60.)<.00001,"实走使用 60 Hz 物理步长")
	if errors.is_empty():
		var road:=Traverse.new(self,guest)
		var report:=await road.execute()
		expect(report.errors.is_empty() and report.gates.size()==3 and report.unique_m>=6000.,"三口由真实输入抵达、试开、退回、复封、回到入口，去重超过六公里")
		expect(report.route_counts.size()==34 and report.emergency_resets==0,"十五路双向、长短环双向回接且无拉回")
	guest.queue_free()
	await _ticks(3)
	Engine.physics_ticks_per_second=old_rate
	Engine.time_scale=old_speed
	Engine.max_physics_steps_per_frame=old_max
	if errors.is_empty():
		await _boot()
		var life:=Life.new(self,guest)
		var report:=await life.execute()
		expect(report.errors.is_empty() and report.stories.size()==12 and report.spaces.size()==6,"六处使用后离开、十二叙事、双沉窗、涨潮撤离与回程")
		expect(report.models_seen.size()==35 and report.bell_pivot and report.bursts.size()==9,"三十五种原件曾进入独立场景，铃身与短反馈回读")
		guest.queue_free()
		await _ticks(3)

func _boot() -> void:
	var main:PackedScene=load(ProjectSettings.get_setting("application/run/main_scene"))
	if main==null: expect(false,"主场景可读取"); _finish(); return
	guest=main.instantiate()
	guest.storage.test_mode=true
	guest.storage.suffix=slot_id
	root.add_child(guest)
	current_scene=guest
	district=guest.get_node("District")
	await _ticks(8)

func _finish() -> void:
	print("42 启动回归汇总　通过 ",good,"　失败 ",errors.size(),"　用时毫秒 ",Time.get_ticks_msec()-start_ms)
	if not errors.is_empty(): printerr(errors)
	quit(0 if errors.is_empty() else 1)
