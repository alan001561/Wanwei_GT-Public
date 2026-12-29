extends RefCounted
## 接续上一段的实际落脚点。全程没有 stand、传送、直接改 position 或直接账本结算。

const DT:=1./60.
const PREFIX:="31_jadefalls/"
var app
var zone
var actor
var trip
var info:={"ok":false,"walking_m":0.,"operations":[],"steps":0,"recoveries":0}
var start_steps:=0
var start_recoveries:=0
var leg:=""

func run(scene) -> Dictionary:
	app=scene
	zone=app.district
	actor=app.walker
	trip=actor.travel
	start_steps=actor.steps
	start_recoveries=actor.recoveries
	var path:=["路/担露旧桥","做/lift/0","地/瀑脚","路/滴青石堤",
		"系/climb/0","做/climb/0","地/苔肩","路/洄水长堰",
		"系/climb/1","做/climb/1","地/白沫","路/风鸣渠桥",
		"系/climb/2","做/climb/2","地/天井","路/濯手廊","做/hut/curd",
		"返/濯手廊","路/天蚕架","做/zip","地/梭尾","路/归渡","做/lift/1",
		"地/桥尾","返/担露旧桥","地/庐前","做/hut/share","地/庐后","做/return"]
	for action in path:
		leg=action
		var kind: String=action.get_slice("/",0)
		var key: String=action.substr(2)
		var ok:=false
		match kind:
			"路","返":
				ok=_road(key,kind=="返")
			"地":
				if key=="庐前" or key=="庐后":
					ok=_house(key=="庐后")
				else:
					ok=_go(zone.place(key))
			"系","做":
				ok=_use(key,kind=="系")
		if not ok:
			break
	info.steps=actor.steps-start_steps
	info.recoveries=actor.recoveries-start_recoveries
	info.walking_m=snappedf(info.walking_m,.001)
	info.state=zone.snapshot()
	info.inventory=zone.book.inventory()
	info.ok=not info.has("error") and app.ended and info.recoveries==0 and info.state.ropes==7 and info.state.water and info.state.curd and info.state.served and info.inventory[PREFIX+"留碗"]==1 and info.inventory[PREFIX+"豆花"]==1 and zone.parts.shared.visible
	if not info.ok and not info.has("error"):
		info.error="终点未保存，或账本与环境不符"
	return info

func _fail(message: String) -> bool:
	info.error=leg+" | "+message
	info.at=str(actor.position)
	info.body_contacts=[]
	info.nearby=zone.surface.obstacle(actor.position,.42)
	info.closest_prompt=zone.nearest(actor.position).get("id","")
	for i in actor.get_slide_collision_count():
		var hit=actor.get_slide_collision(i)
		info.body_contacts.append([str(hit.get_collider().name),str(hit.get_position()),str(hit.get_normal())])
	return false

func _go(goal: Vector3) -> bool:
	var best:=INF
	var stalls:=0
	for i in 1700:
		var p: Vector3=actor.position
		var delta:=goal-p
		var n:=Vector2(delta.x,delta.z).length()
		if n<.171 and absf(delta.y)<.28:
			return true
		if n<best-.023:
			best=n
			stalls=0
		else:
			stalls+=1
		if stalls>62:
			return _fail("无法向 "+str(goal)+" 继续移动")
		var direction:=Vector3(delta.x,0.,delta.z).normalized()*minf(1.,sqrt(32.*n)/6.25)
		actor.step(DT,direction,true,false)
		var distance:=p.distance_to(actor.position)
		if actor.recoveries!=start_recoveries or distance>.23:
			return _fail("发生恢复或跳位 "+str(distance))
		info.walking_m+=distance
		if i%16==0:
			zone.set_focus(actor.position)
	return _fail("单段用时超限")

func _road(key: String,backward: bool) -> bool:
	for road in zone.atlas.routes:
		if road.name!=key:
			continue
		var points: Array=road.points.duplicate()
		if backward:
			points.reverse()
		for q in points:
			if not _go(zone.point(q)):
				return false
		return true
	return _fail("找不到制图中心线")

func _house(back: bool) -> bool:
	var pts: Array=zone.atlas.huts[0].path.duplicate()
	if back:
		pts.reverse()
	for q in pts:
		if not _go(zone.point(q)):
			return false
	return true

func _use(key: String,tying: bool) -> bool:
	var dest: Dictionary={}
	for row in zone.actions:
		if row.id==PREFIX+key:
			dest=row
			break
	if dest.is_empty():
		return _fail("缺少交互点")
	if not _go(dest.position):
		return false
	for i in 12:
		app.simulate(DT)
	var actual: String=zone.nearest(actor.position).get("id","")
	if actual!=PREFIX+key:
		return _fail("就近交互落到 "+actual)
	for pressed in [true,false]:
		var ev:=InputEventKey.new()
		ev.keycode=KEY_E
		ev.physical_keycode=KEY_E
		ev.pressed=pressed
		app.get_viewport().push_input(ev,true)
	var mode: String=trip.mode
	for i in 1500:
		if not trip.busy():
			break
		# 动作完全交给运行脚本。观察频率独立于物理步长。
		actor.step(DT,Vector3.ZERO,false,false)
		if i%16==0:
			zone.set_focus(actor.position)
	if trip.busy():
		return _fail("动作未结束")
	for i in 9:
		app.simulate(DT)
	info.operations.append({"key":key,"mode":mode,"at":str(actor.position),"step":actor.steps-start_steps})
	if actor.recoveries!=start_recoveries:
		return _fail("动作结束后意外恢复")
	if tying and not zone.book.marked("ropes",dest.index):
		return _fail("挂索没有落地")
	if key!="return" and not tying and mode=="walk":
		return _fail("没有进入对应动作")
	return true
