extends SceneTree
## 低分辨率输入与控件边界、校准挂点、遮墙和损坏槽。没有人物模型或图形采样。
const Guest:=preload("res://demo/37_guest.tscn")
const Replay:=preload("37_replay.gd")
const Journal:=preload("res://demo/37_journal.gd")
const Walk:=preload("res://districts/glass_deep/37_carvedbeam/37_walk.gd")
var demo
var area
var bot:=Replay.new()
var checks:=[]
var errors:Array[String]=[]
var layouts:=[]
var grip_distances:=[]
var rejected:=[]
var original:={}
var lamps:=[]
var visits:=[]
var output:="res://tests/.37_output/"

func _initialize() -> void:
	call_deferred("_run")

func expect(ok:bool,title:String) -> void:
	checks.append([ok,title])
	if not ok:errors.append(title)
	print("✓ " if ok else "✘ ",title)

func _write(file:String,text:String) -> void:
	var fp:=FileAccess.open(file,FileAccess.WRITE)
	if fp==null:
		errors.append("不能写入隔离测试文件")
		return
	fp.store_string(text)
	fp.close()

func _data_cases() -> void:
	var journal=demo.journal
	var p:Vector3=demo.rider.position
	var first:bool=journal.save(area,demo.rider)
	var older:int=journal.source_slot
	var fresh:bool=journal.save(area,demo.rider)
	var latest:int=journal.source_slot
	expect(first and fresh and older!=latest,"隔离槽建立并轮换")
	var path:String=journal.path(latest)
	var initial:=FileAccess.get_file_as_string(path)
	var other:=FileAccess.get_file_as_string(journal.path(older))
	var record:Dictionary=JSON.parse_string(JSON.parse_string(initial).body)
	var gate:String="37_carvedbeam_gate_02_0_front"
	var at:Vector3=area.doors[gate].base+area.START
	var invalid:=record.duplicate(true)
	invalid.position=[at.x,at.y,at.z]
	var body:=JSON.stringify(invalid,"",true,true)
	var form:=JSON.stringify({"body":body,"sha256":body.sha256_text()})
	var missed:=false
	for pair in [[form,"门扇"],["{\"body\":","封套"],[JSON.stringify({"sha256":"00","body":body}),"摘要"],["零".repeat(11000),"长度"]]:
		_write(path,pair[0])
		var accepted:bool=journal.resume(area,demo.rider)
		rejected.append(journal.message)
		missed=missed or not (accepted and journal.source_slot==older and journal.message.contains(pair[1]) and demo.rider.position==p)
	expect(not missed,"重算摘要后的闭门落点、截断、错摘要、超长分别定位并回读原槽")
	invalid.area.doors=[gate]
	body=JSON.stringify(invalid,"",true,true)
	_write(path,JSON.stringify({"body":body,"sha256":body.sha256_text()}))
	var door_open:bool=journal.resume(area,demo.rider)
	expect(door_open and journal.source_slot==latest and not area.blocked(at) and demo.rider.position==at,
		"当前闭门时仍按存档里的已开门姿态读入")
	_write(path,"{")
	_write(journal.path(older),"[]")
	var a:=FileAccess.get_sha256(path)
	var b:=FileAccess.get_sha256(journal.path(older))
	var state:Dictionary=area.snapshot()
	var denied:bool=not journal.resume(area,demo.rider) and not journal.save(area,demo.rider)
	expect(denied and a==FileAccess.get_sha256(path) and b==FileAccess.get_sha256(journal.path(older)) and state==area.snapshot(),
		"双槽破损禁止覆盖，两个字节流和当前状态均保留")
	_write(path,initial)
	_write(journal.path(older),other)
	expect(journal.resume(area,demo.rider) and journal.source_slot==latest and area.snapshot()==original and demo.rider.position==p,
		"归还原测试字节后按有效序号重入")

func _calibration() -> void:
	# 只借用已有的行走控制节点和测量标记。此检查不创造角色，不能验收真实手型。
	var grip:=Marker3D.new()
	grip.name="37_GripGauge"
	demo.rider.add_child(grip)
	grip.position=Vector3(.392,1.073,-.159)
	grip.rotation=Vector3(.133,-.417,.047)
	var unrelated:bool=not area.bind_actor(demo.rider,area.get_node("Spawn"))
	var bound:bool=area.bind_actor(demo.rider,grip)
	demo.rider.teleport_pose(area.START+Vector3(0,0,-9.76),0,-.126)
	var hit:Dictionary=area.actor_interact()
	expect(unrelated and bound and hit.kind=="wood" and area.stage==1,"外接操作采用现有控制节点的位置，拒绝不属于它的掌心挂点")
	var good:=true
	for n in 3:
		for low in [false,true]:
			var snap:Dictionary=original.duplicate(true)
			snap.stage=2
			snap.wood=n
			area.set_low_detail(low)
			area.restore(snap)
			grip.rotation.y+=.317
			area._process(.016)
			var real:Vector3=area._host_item.to_global(Vector3(0,.49,0))
			var delta:=real.distance_to(grip.global_position)
			grip_distances.append({"wood":n,"low":low,"metres":delta})
			var actual:String=area._host_item.mesh.resource_name
			good=good and delta<.0018 and area._host_item.visible and actual=="37_box%d_%d"%[n,int(low)]
	expect(good,"三种木色与两档掌心挂点的变换对位")
	area.set_low_detail(false)
	area.bind_actor(null)
	expect(not is_instance_valid(area._host_item) and area.actor_interact().is_empty(),"解绑仅撤本区携带物")
	grip.free()
	area.restore(original)
	var note:Dictionary
	for mark in area.district.marks:
		if mark.id=="37_carvedbeam_note_0":note=mark
	var near:=Walk.vec(note.p)
	var beyond:=near+Vector3.LEFT*2.2
	beyond.y=0
	var solid:bool=not area._line_clear(beyond,near)
	var focus:Dictionary=area.target_at(area.START+beyond)
	expect(solid and focus.get("kind","")!="story" and area.seen.is_empty(),"隔墙进入范围仍不能阅读室内旧物")
	demo.rider.teleport_pose(area.START+Vector3(-.43,8.4,-85.834),0,-.12)
	var s:=original.duplicate(true)
	s.stage=2
	area.restore(s)
	bot.tap(KEY_E)
	for j in 38:
		var count:=0
		for lamp in area._signal_lamps.get_children():
			if lamp.material_override==null:count+=1
		if lamps.is_empty() or lamps[-1]!=count:lamps.append(count)
		bot.step()
	expect(lamps==[2,4,6,8,10] and area.stage==3 and area.snapshot().meals==1,"十盏家灯从北至南分五次点亮")
	area.restore(original)
	demo.rider.teleport_pose(area.START,0,-.137)

func _touch(id:int,where:Vector2,pressed:bool) -> void:
	var ev:=InputEventScreenTouch.new()
	ev.index=id
	ev.position=demo.get_viewport().get_screen_transform()*where
	ev.pressed=pressed
	bot.send(ev)

func _drag(id:int,where:Vector2,d:Vector2) -> void:
	var ev:=InputEventScreenDrag.new()
	ev.index=id
	ev.position=demo.get_viewport().get_screen_transform()*where
	ev.relative=d
	bot.send(ev)

func _draw_cycle() -> void:
	for j in 3:await process_frame

func _bays() -> void:
	# 从已经整程走过的主路或联络路中点单独验证侧台。此处定位不计入里程。
	demo.hud.touch=false
	var passed:=true
	for bay in area.district.landings:
		var start:=Walk.vec(bay[2])
		var middle:=Walk.vec(bay[3])
		var stop:=Walk.vec(bay[4])
		var direction:=stop-middle
		var desired:="chime" if int(bay[0])==2 else "view"
		var previous:float=demo.rider.travel
		demo.rider.teleport_pose(start+area.START,atan2(-direction.x,-direction.z),-.147)
		area.fabric.flush()
		await physics_frame
		bot.idle(4)
		var crossed:=bot.go(middle) and bot.go(stop)
		var feet:Vector3=bot.where()
		var posture:bool=not area.blocked(demo.rider.position) and feet.distance_to(stop)<.23
		var hit:=bot.do_at(desired)
		var detail:bool=true
		if int(bay[0])==2:
			detail=absf(area._valley_bell.rotation.z)>.003 and area._valley_bell.is_visible_in_tree()
		if int(bay[0]) in [1,3]:detail=demo.air._inside_roof(feet)
		var back:=bot.go(middle,true) and bot.go(start,true)
		var complete:bool=crossed and posture and hit and detail and back and bot.where().distance_to(start)<.22
		passed=passed and complete
		visits.append({"place":bay[1],"test_return_m":demo.rider.travel-previous,"arrived":str(feet),"interaction":desired,"ok":complete})
		print("  支台 ",bay[1]," 接入与逆退 ",complete,"，操作 ",desired)
	demo.rider.teleport_pose(area.START,0,-.137)
	area.fabric.flush()
	expect(passed and visits.size()==5,"三路两岔的五座歇脚台侧入、触发和倒退回路，计程排除这些独立定位")

func _control_cases() -> void:
	var hud=demo.hud
	var chart=hud.atlas
	var pad_hit:=true
	var label_collision:=false
	var detailed:=true
	var zoom_ok:=true
	for px in [Vector2i(1280,800),Vector2i(854,480),Vector2i(720,1280)]:
		root.size=px
		demo._resize_layout()
		await _draw_cycle()
		bot.pad(JOY_BUTTON_START,true)
		bot.pad(JOY_BUTTON_START,false)
		await _draw_cycle()
		var panel_n:int=hud.panels.size()
		var box:=Rect2(Vector2.ZERO,hud.size)
		pad_hit=pad_hit and panel_n==7
		for j in panel_n:
			var rect:Rect2=hud.panels[j]
			pad_hit=pad_hit and box.encloses(rect) and hud.menu_index(rect.get_center())==j
		bot.pad(JOY_BUTTON_DPAD_UP,true)
		bot.pad(JOY_BUTTON_DPAD_UP,false)
		pad_hit=pad_hit and hud.focus==6
		bot.pad(JOY_BUTTON_B,true)
		bot.pad(JOY_BUTTON_B,false)
		bot.tap(KEY_M)
		await _draw_cycle()
		var pivot:=Vector2(355.5,277.25)
		var before:Vector2=(pivot-hud.size*.5)/chart.scale_m+chart.center
		chart.zoom(2.33,pivot)
		var after:Vector2=(pivot-hud.size*.5)/chart.scale_m+chart.center
		zoom_ok=zoom_ok and after.distance_to(before)<.001
		chart.center=Vector2(0,-46.0)
		chart.scale_m=8.82
		var levels:=[]
		for j in 3:
			if j==1:bot.tap(KEY_TAB)
			if j==2:
				bot.pad(JOY_BUTTON_X,true)
				bot.pad(JOY_BUTTON_X,false)
			chart.queue_redraw()
			await _draw_cycle()
			var info:={"floor":chart.floor_index+1,"labels":chart.drawn_labels.duplicate(),"doors":chart.door_arcs,"items":chart.icons}
			levels.append(info)
			detailed=detailed and chart.floor_index==j and chart.icons>0 and not chart.drawn_labels.is_empty()
			if j!=1 and chart.door_arcs<2:detailed=false
			for a in range(2,chart.taken.size()):
				var r:Rect2=chart.taken[a]
				if not chart.clip_area.encloses(r):label_collision=true
				for b in a:
					if r.intersects(chart.taken[b]):label_collision=true
		var button:Vector2=chart.floor_button.get_center()
		_touch(1,button,true)
		_touch(1,button,false)
		detailed=detailed and chart.floor_index==0
		_touch(2,Vector2(444,311),true)
		_touch(3,Vector2(679,311),true)
		var initial_zoom:float=chart.scale_m
		_drag(2,Vector2(393,311),Vector2(-51,0))
		zoom_ok=zoom_ok and chart.scale_m>initial_zoom
		_touch(2,Vector2(393,311),false)
		_touch(3,Vector2(679,311),false)
		_touch(4,Vector2(87,38),true)
		pad_hit=pad_hit and not chart.visible and demo.fingers.is_empty() and demo.axes().is_zero_approx()
		layouts.append({"window_requested":[px.x,px.y],"window_actual":[root.size.x,root.size.y],"ui":[hud.size.x,hud.size.y],
			"menu_buttons":panel_n,"levels":levels})
		print("  屏幕请求 ",px," 实际窗口 ",root.size," 逻辑尺寸 ",hud.size,"，行图三档家具 ",levels[0].items,"/",levels[1].items,"/",levels[2].items)
		hud.touch=false
	expect(pad_hit,"三种窗口尺寸下七项手柄焦点与触摸关闭后清空")
	expect(zoom_ok,"地图指向缩放保留米制位置，多指实际输入放大")
	expect(detailed and not label_collision,"键盘、手柄及触屏切层，实门弧、家具、文字区域互不压字")
	root.size=Vector2i(1280,800)
	await _draw_cycle()
	demo.rider.teleport_pose(area.START+Vector3(0,0,-9.874),0,-.1)
	for id in ["wood","use"]:
		var q:Vector2=hud.touch_point(id)
		_touch(1,q,true)
		_touch(1,q,false)
	expect(area.stage==1 and area.selected==2 and demo.last_result.get("kind")=="wood","触屏按钮选择朱漆榆并取走实木")
	demo._menu("")
	area.restore(original)

func _run() -> void:
	demo=Guest.instantiate()
	demo.testing=true
	demo.journal=Journal.new("edge_"+str(OS.get_process_id())+"_"+str(Time.get_ticks_usec()))
	root.add_child(demo)
	bot.bind(demo)
	area=demo.land
	await physics_frame
	await physics_frame
	original=area.snapshot()
	_data_cases()
	_calibration()
	await _bays()
	await _control_cases()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	var report:={"validation":"无窗口控件位置、输入事件、模块校准及测试槽，不含实际屏幕或人体。",
		"checks":checks,"layouts":layouts,"rejects":rejected,"lamp_sequence":lamps,"grip_offsets":grip_distances,
		"errors":errors,"display":DisplayServer.get_name(),"events":demo.event_count,"landings":visits}
	_write(output+"37_edges.json",JSON.stringify(report,"\t")+"\n")
	print("37 临界检查 ",checks.size()-errors.size(),"/",checks.size(),"，家灯顺序 ",lamps,"，错误 ",errors)
	demo.queue_free()
	await process_frame
	quit(0 if errors.is_empty() else 1)
