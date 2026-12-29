extends "res://tests/43_walk.gd"

## 一次连续输入完成八间作坊、十二处旧物、断水慢索、两个分层回路与结算复读。
const Store := preload("res://demo43/43_store.gd")
const RISE := Road.RISE
var rooms := {}
var tales := {}

func visit(k: String,valid:=true) -> void:
	if bad:
		return
	if not want(guest.last_stop==k,"期望工位 "+k+" 实际 "+guest.last_stop):
		return
	var before := guest.mill.snapshot()
	button(JOY_BUTTON_A,true)
	button(JOY_BUTTON_A,true)
	button(JOY_BUTTON_A,false)
	var result := guest.last_result
	want(result.get("ok",false)==valid and result.get("key","")==k,k+" 返回 "+str(result))
	want(guest.mill.kitchen.state.request==before.request+1,k+" 按住不重复提交")
	want(guest.mill.kitchen.mass(guest.mill.kitchen.state)==16,k+" 进度守恒")
	if k.begins_with("note"):
		var index := int(k.trim_prefix("note"))
		want(guest.mill.works.marks[index].visible and index in guest.mill.snapshot().stories,k+" 朱线未系")
		var eye: Vector3 = guest.mill.works.marks[index].position
		want(eye.distance_to(foot)<3.6,k+" 旧物不在眼前")
		tales[k] = true
	print("43 亲历  ",k,"  ",foot.snapped(Vector3.ONE*.01),"  ",result.text)

func lane(x: float,z: float,h:=0.0) -> void:
	await walk(O+Vector3(x,h,z))

func _atelier(id: String,n: int,craft:=false) -> void:
	if bad:
		return
	var c: Vector3 = guest.mill.road.shops[id][0]-O
	var s := signf(c.x)
	await lane(0,c.z)
	await lane(14.12*s,c.z)
	if bad:
		return
	want(guest.mill.road.in_roof(foot) and guest.last_stop==id,id+" 进门")
	rooms[id] = true
	if craft or id=="catch":
		visit(id,craft)
		if id=="catch":
			want(guest.mill.kitchen.state.reserve==8 and guest.mill.kitchen.state.work=="","停水误投应原样退料")
		if craft:
			await settle(45)
			var sw := guest.mill.snapshot()
			tap(KEY_F5)
			await settle(15)
			tap(KEY_F9)
			var loaded := guest.mill.snapshot()
			want(sw.work==id and loaded.work==id and absf(sw.progress-loaded.progress)<.00001,id+" 读回在制")
			await settle(270)
			want(guest.mill.kitchen.state.hand==guest.mill.kitchen.PROCESS[id][1],id+" 手作完成")
	# 门内先沿过道走到旧物一侧，避免穿越案板和机架。
	await lane(14.26*s,c.z-1.705)
	await lane(15.49*s,c.z-1.705)
	if id in ["grind","stone"]:
		await lane(16.08*s,c.z-1.71)
	else:
		await lane(15.62*s,c.z-2.055)
	visit("note"+str(n))
	if id=="catch" and not bad:
		visit("note"+str(n))
		want(guest.mill.snapshot().stories.size()==1,"重看谷筐不增计数")
	await lane(15.49*s,c.z-1.705)
	await lane(14.26*s,c.z-1.705)
	await lane(14.26*s,c.z)
	await lane(0,c.z)
	if not bad:
		want(not guest.mill.road.in_roof(foot),id+" 跨回门外")

func _transit() -> void:
	await lane(0,-45.2)
	await lane(6.29,-45.2)
	visit("send2")
	if bad:
		return
	await settle(121)
	var mark := guest.mill.works.suspended[2][3] as Node3D
	var place := mark.position
	var s := guest.mill.snapshot()
	tap(KEY_F5)
	await settle(65)
	want(mark.position.distance_to(place)>.8,"出发后真实绳篮前行")
	tap(KEY_F9)
	want(mark.position.distance_to(place)<.002 and absf(guest.mill.snapshot().travel-s.travel)<.000001,"中途存读必须恢复实篮")
	print("43 水亭缓索  恢复 %.4f  篾篮底 " % s.travel,mark.position)
	await lane(0,-45.2)
	await lane(0,-96.64,RISE)
	await lane(0,-104.61,RISE)
	await lane(9.07,-104.61,RISE)
	await lane(9.07,-102.74,RISE)
	visit("note9")
	await lane(9.07,-104.61,RISE)
	await lane(0,-104.61,RISE)
	await lane(0,-119.84,RISE)
	if not bad and guest.mill.snapshot().travel<1:
		visit("inn",false)
		await settle(520)
	if bad:
		return
	visit("inn")
	want(guest.mill.works.shared.visible and guest.mill.snapshot().rewind[2]==1.0,"开笼后空篮启动")
	want(not guest.mill.works.guest_lamp.visible and not guest.mill.works.guest_lantern.visible,"尚未带回，栈口灯未点亮")
	var from := mark.position
	await settle(4)
	want(guest.mill.works.shared.scale.y<.95,"雪团分食回弹")
	await settle(24)
	want(mark.position.y<from.y and not guest.mill.works.suspended[2][4].visible,"空篮可见向下，糕点留在桌边")
	tap(KEY_F5)
	var mid := guest.mill.snapshot()
	await settle(22)
	tap(KEY_F9)
	want(absf(guest.mill.snapshot().rewind[2]-mid.rewind[2])<.00001,"空篮读回")
	await lane(3.18,-119.84,RISE)
	await lane(3.18,-118.16,RISE)
	visit("note11")
	await lane(3.18,-119.84,RISE)
	await lane(0,-119.84,RISE)
	await lane(0,-97,RISE)
	await lane(0,6.86)
	visit("return")
	if bad:
		return
	want(guest.finished and guest.mill.works.returned.visible,"一席两份，回到栈口存退")
	want(guest.mill.works.guest_lamp.visible and guest.mill.works.guest_lantern.visible and guest.mill.works.guest_lamp.light_energy>1,"回栈灯点亮")
	want(guest.mill.snapshot().rewind[2]==0 and guest.mill.snapshot().speed==[0.0,0.0,0.0,0.0],"回索静止，无水传动未起动")
	tap(KEY_ENTER)
	want(not guest.finished,"继续旅程")

func _loops() -> void:
	if bad:
		return
	var p := metres
	await lane(-7.47,7)
	await lane(-7.47,9.09)
	visit("note8")
	await lane(-7.47,7)
	await lane(-62,7)
	await lane(-62,-35)
	# 临界误入西廊，再折向低层。不借传送或存读改变位置。
	await lane(-75,-35)
	await lane(-62,-35)
	await lane(-62,-86)
	await lane(0,-86)
	want(absf(foot.y-O.y)<.03,"桥下过道")
	await lane(2.38,-85.43)
	visit("note10")
	await lane(2.38,-86)
	await lane(62,-86)
	await lane(62,7)
	await lane(0,7)
	if bad:
		return
	print("43 短回路  西岔掉头、穿桥下、东边返回  %.3f 米" % (metres-p))
	p = metres
	await lane(62,7)
	await lane(62,-105)
	await lane(13,-105,RISE)
	await lane(0,-105,RISE)
	# 打断上层回路进入北廊，掉头重上栈台。
	await lane(11.61,-105,RISE)
	await lane(11.61,-111,RISE)
	await lane(13.5,-116,RISE)
	await lane(13.5,-138,RISE)
	await lane(13.5,-116,RISE)
	await lane(11.61,-111,RISE)
	await lane(11.61,-105,RISE)
	await lane(0,-105,RISE)
	await lane(-13,-105,RISE)
	await lane(-62,-105)
	await lane(-62,7)
	await lane(0,7)
	if bad:
		return
	print("43 长回路  东坡上台、北廊掉头、西坡下行  %.3f 米" % (metres-p))
	visit("return")
	var saved := guest.mill.snapshot()
	want(saved.stories.size()==12 and rooms.size()==8 and saved.shared==1 and saved.taken==1 and saved.reserve==7,"全区记录与重复结算")
	var folder := guest.store.folder
	guest.queue_free()
	await process_frame
	await process_frame
	if not await boot():
		return
	guest.store = Store.new(true)
	guest.store.folder = folder
	guest.allow_save = true
	tap(KEY_F9)
	await physics_frame
	await physics_frame
	var restored := guest.mill.snapshot()
	want(restored.stories==saved.stories and restored.taken==1 and restored.shared==1 and restored.hand=="","重开后席面与旧物")
	want(guest.mill.works.guest_lamp.visible and guest.mill.works.guest_lantern.visible and guest.mill.works.shared.scale.is_equal_approx(Vector3.ONE),"重开后保留栈灯，不重演回弹")
	for i in 12:
		want(guest.mill.works.marks[i].visible,"重开后实物谷结 "+str(i))
	want(guest.mill.nearby(guest.walker.position)=="return","重入栈口")
	print("43 实景重开  旧物 ",restored.stories,"  隔离双槽代次 ",guest.store.sequence)

func _run() -> void:
	if not await boot():
		quit(1)
		return
	guest.allow_save = true
	guest.store = Store.new(true)
	await _atelier("catch",4)
	await _atelier("foot",1,true)
	await _atelier("grind",0)
	await _atelier("stone",2,true)
	await _atelier("steam",5)
	await _atelier("fire",6,true)
	await _atelier("send0",7)
	await _atelier("send1",3)
	if not bad:
		await _transit()
	if not bad:
		await _loops()
	report()
	print("43 环行结束  作坊 ",rooms.size(),"  旧物 ",tales.size(),"  断言 ",checks,"  失败 ",bad)
	guest.queue_free()
	await process_frame
	quit(1 if bad else 0)
