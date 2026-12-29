extends SceneTree

## 只通过 Window 的触摸与拖动事件完成本地旅程。移动、镜头、天气、工序时钟都由试玩场景自己运行。
## 无窗口版只写轨迹与按键证据。排期版另存实际帧缓冲，限总控单独启动。
const Main=preload("res://demo/38_guest.tscn")
const L=preload("res://districts/glass_deep/38_orchidshade/38_land.gd")
const ORIGIN:=L.ORIGIN
const NS:="38_orchidshade/"
var g
var z
var reports:=[]
var actions:=[]
var samples:=[]
var problems:=[]
var positions:={}
var ticks:=0
var event_count:=0
var max_fingers:=0
var distance:=0.
var old:=ORIGIN
var live:=false
var output:=""

func _initialize():
	call_deferred("_run")

func _check(ok:bool,label:String,extra:String="") -> bool:
	print("通过  " if ok else "失败  ",label,"　",extra)
	if not ok:problems.append(label+" "+extra)
	return ok

func _tick(n:int=1):
	for i in n:
		await physics_frame
		ticks+=1
		var delta:float=old.distance_to(g.foot)
		distance+=delta
		if delta>.26:problems.append("位移过大 "+str(delta))
		old=g.foot
		if ticks%12==0:
			samples.append([ticks,g.foot.x,g.foot.y,g.foot.z,g.yaw,g.tilt,z.harvest.data.phase])

func _touch(id:int,p:Vector2,down:bool):
	var event:=InputEventScreenTouch.new()
	event.index=id
	event.pressed=down
	event.position=p
	root.push_input(event,true)
	if down:
		positions[id]=p
	else:
		positions.erase(id)
	max_fingers=maxi(max_fingers,g.fingers.size())
	event_count+=1

func _drag(id:int,p:Vector2):
	var event:=InputEventScreenDrag.new()
	event.index=id
	event.relative=p-positions[id]
	event.position=p
	positions[id]=p
	root.push_input(event,true)
	event_count+=1

func _release(id:int):
	_touch(id,positions[id],false)

func _button(code:int,label:String) -> bool:
	await _tick(3)
	for hit in g.hud.hits:
		if hit[1]!=code:continue
		var box:Rect2=hit[0]
		var p:=box.get_center()
		for other in g.hud.hits:
			if other[1]!=code and other[0].intersects(box):
				return _check(false,label,"热区重叠 "+str(other))
		actions.append({"动作":label,"屏幕":[p.x,p.y],"物理步":ticks,"手边":g.hand.get("id",""),"界面":g.overlay})
		_touch(3,p,true)
		_release(3)
		await _tick(3)
		return true
	return _check(false,label,"缺触控按钮 "+str(code))

func _look(local:Vector3):
	var v:Vector3=ORIGIN+local-g.eye.position
	var yaw:float=atan2(v.x,-v.z)
	var tilt:=clampf(atan2(v.y,Vector2(v.x,v.z).length()),-.93,.89)
	var diff:=Vector2(wrapf(yaw-g.yaw,-PI,PI),g.tilt-tilt)/.0041
	var n:=maxi(1,ceili(diff.length()/133.))
	var origin:Vector2=g.hud.size*Vector2(.708,.425)
	for i in n:
		_touch(2,origin,true)
		_drag(2,origin+diff/n)
		_release(2)
	await _tick(3)

func _snap(label:String):
	var eye:Vector3=g.eye.position
	var record:={"名称":label,"物理步":ticks,"脚位":[g.foot.x,g.foot.y,g.foot.z],"眼位":[eye.x,eye.y,eye.z],
		"离地米":eye.y-g.foot.y,"工序":z.harvest.data.phase,"实物":g.hand.get("id",""),"移动中":g.speed.length()>.1,"快门":false}
	if live:
		await RenderingServer.frame_post_draw
		var img:=root.get_texture().get_image()
		var file:=output+"38_"+label+".png"
		if img==null or img.is_empty() or img.save_png(file)!=OK:
			problems.append(label+" 无法读取或保存帧缓冲")
		else:
			record["文件"]=file.get_file()
			record["摘要"]=FileAccess.get_sha256(file)
			record["快门"]=true
	reports.append(record)

func _go(dest:Vector3,caption:String="") -> bool:
	var point:=ORIGIN+dest
	var origin:Vector2=g.hud.size*Vector2(.143,.738)
	var stall:=0
	var max_steps:=int(g.foot.distance_to(point)*33.)+176
	_touch(1,origin,true)
	for i in max_steps:
		var d:Vector3=point-g.foot
		var plane:=Vector2(d.x,d.z)
		if plane.length()<.055:break
		var demand:=plane.normalized().rotated(-g.yaw)*minf(1.,sqrt(26.*plane.length())/3.78)
		_drag(1,origin+demand*79.)
		var from:Vector3=g.foot
		await _tick()
		stall=stall+1 if from.distance_to(g.foot)<.00001 else 0
		if stall>8:break
		if caption!="" and i==25:
			await _snap(caption)
	_release(1)
	await _tick(12)
	if g.foot.distance_to(point)>.21:
		return _check(false,"实走断点","目标 %s，当前 %s"%[dest,g.foot-ORIGIN])
	return true

func _leg(points:Array) -> bool:
	for p in points:
		await _look(p+Vector3.UP*1.16)
		if not await _go(p):return false
	return true

func _use(key:String,phase:int,label:String) -> bool:
	var id:String=g.hand.get("id","")
	if id!=NS+key:return _check(false,label,"实物未命中 "+id)
	await _look(g.hand.position-ORIGIN)
	var projected:Vector2=g.eye.unproject_position(g.hand.position)
	if not _check(not g.eye.is_position_behind(g.hand.position) and projected.distance_to(g.hud.size*.5)<10.,label+" 对准实物",str(projected)):
		return false
	if not await _button(KEY_E,label):return false
	await _tick(12)
	return _check(z.harvest.data.phase==phase,label,"工序 %d，触点 %s"%[z.harvest.data.phase,id])

func _demo():
	# 打开触控界面，实际按图标、双指缩放，再松手退出。
	_touch(0,Vector2(130,402),true)
	_release(0)
	if not await _button(KEY_M,"地图"):return
	var before:float=g.map_scale
	_touch(1,Vector2(446,360),true)
	_touch(2,Vector2(651,360),true)
	_drag(2,Vector2(779,360))
	_release(2)
	_release(1)
	if not _check(g.overlay=="map" and g.map_scale>before,"真实双指放大","%.3f → %.3f"%[before,g.map_scale]):return
	if not await _button(KEY_M,"收图"):return
	if not _check(g.fingers.is_empty() and g.overlay=="" and g.touch_walk==Vector2.ZERO,"收图后无残留方向"):return
	await _look(Vector3(1.97,1.42,-8.1))
	if not await _go(Vector3(.34,0,-4.15),"01_谷口行走"):return
	if not await _go(Vector3(1.51,0,-6.93)):return
	await _look(Vector3(1.97,1.59,-8.1))
	await _snap("02_低枝到手前")
	if not await _button(KEY_SHIFT,"近果快跑"):return
	if not _check(g.touch_dash and z.snapshot().picked.is_empty(),"快跑与采摘分开响应"):return
	if not await _button(KEY_SHIFT,"恢复缓行"):return
	if not await _use("peach",0,"低枝采桃"):return
	if not _check(not z.gallery.changes.peach.visible and z.snapshot().picked==[NS+"peach"],"桃果已离枝"):return
	await _snap("03_同位采后")
	if not await _leg([Vector3(.06,0,-5.78),Vector3(-5.98,0,-8.86)]):return
	await _look(Vector3(-5.53,4.016,-16.45))
	if not await _go(Vector3(-6,2.55,-16.49),"04_踏阶上行"):return
	await _look(Vector3(-5.53,4.016,-16.45))
	await _snap("05_架上梨")
	if not await _use("pear",1,"高枝采梨"):return
	if not await _leg([Vector3(-6,0,-8.88),Vector3(-2.56,0,-6.12),Vector3(1.64,0,-6.12),Vector3(1.83,0,-10.61),Vector3(2.52,0,-11.59)]):return
	if not await _use("wash",2,"洗选"):return
	await _snap("06_桶中浮果")
	if not await _go(Vector3(5,0,-11.59)):return
	if not await _use("cut",3,"薄切"):return
	await _snap("07_片刀回落")
	if not await _go(Vector3(7.48,0,-11.59)):return
	if not await _use("sun",4,"铺晒"):return
	await _snap("08_晒屉")
	await _tick(295)
	if not await _use("sun",5,"收脯"):return
	if not _check(z.gallery.changes.shared.visible and z.snapshot().pouch==1,"一碟留客，一包带走"):return
	await _look(Vector3(5,1.06,-12.77))
	await _snap("09_案上折荷包")
	if not await _button(KEY_G,"取出蜜脯包"):return
	if not _check(g.overlay=="pouch" and g.keepsake.item.mesh.resource_name=="38_pouch_0","近看高档蜜脯包"):return
	var facing:float=g.keepsake.angle
	var center:Vector2=g.hud.size*.5
	_touch(2,center,true)
	_drag(2,center+Vector2(87.,-32.))
	_release(2)
	await _tick(6)
	if not _check(absf(g.keepsake.angle-facing)>.74,"拖动翻看花印与提梁"):return
	await _snap("10_随身成品")
	if not await _button(KEY_G,"收好蜜脯"):return
	if not await _leg([Vector3(6.32,0,-6.47),Vector3(4.8,0,-3.48),Vector3.ZERO,Vector3(0,0,7)]):return
	if not await _use("return",5,"返回留档"):return
	if not _check(g.overlay=="finished","触控进入结束页"):return
	await _snap("11_返回果笺")
	if not await _button(KEY_ESCAPE,"回园"):return
	if not await _button(KEY_F1,"手札"):return
	if not await _button(-4,"接续上次"):return
	if not _check(g.overlay=="" and g.message.contains("继续") and z.snapshot().pouch==1 and g.foot.distance_to(ORIGIN+Vector3(0,0,7))<.15,"手札复读完整收成",g.message):return
	if not await _use("return",5,"再次留档"):return
	if not await _button(KEY_E,"结束本程"):return
	_check(g.exit_requested and reports.size()==11 and reports[0]["移动中"] and reports[3]["移动中"],"触控确认退出，记录两处行走中机位")

func _run():
	live=OS.get_cmdline_user_args().has("--scheduled-38")
	if live and (DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="gl_compatibility"):
		printerr("取图仅供总控已排期的 Compatibility 图形会话。")
		quit(2)
		return
	if not live:
		root.size=Vector2i(1280,720)
	g=Main.instantiate()
	g.test_mode=true
	root.add_child(g)
	z=g.zone
	g.set_physics_process(true)
	g.set_process(true)
	z.set_process(true)
	output="res://.38_review/"+Time.get_datetime_string_from_system().replace(":","-")+"_实走/" if live else "res://.38_isolated/"
	if (live and DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(output))) or DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))!=OK:
		printerr("触控证据目录不可用。")
		quit(2)
		return
	await _tick(8)
	await _demo()
	_check(g.exit_requested and problems.is_empty() and max_fingers>=2 and g.fingers.is_empty(),"全触控闭环","实走 %.3f 米，触摸和拖动事件 %d，取图 %s"%[distance,event_count,live])
	var report:={"版本":Engine.get_version_info().string,"驱动":DisplayServer.get_name(),"图形会话取图":live,"逻辑视口":str(g.hud.size),
		"独立实走米不计主路":distance,"物理步":ticks,"触摸与拖动事件数":event_count,"最多同屏手指数":max_fingers,
		"行动":actions,"机位":reports,"结束确认":g.exit_requested,"失败":problems,"轨迹列":"物理步、岛内 X、Y、Z、水平角与俯角弧度、工序，每十二步抽样","抽样":samples}
	var file:=FileAccess.open(output+("38_walk_capture.json" if live else "38_last_touch.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"\t"))
	file.close()
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if problems.is_empty() else 1)
