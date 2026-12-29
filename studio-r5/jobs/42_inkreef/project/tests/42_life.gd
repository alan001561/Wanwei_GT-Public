extends "42_traverse.gd"

## 与长路使用同一个真实输入器。每间房在转回屋身局部坐标后记录进、用、出。
var rooms:Dictionary={}
var stories:Dictionary={}
var water:Dictionary={}
var events:=[]
var ledger_seen:=[]
var flashes:=[]
var ringing:=false

func _step() -> void:
	await super._step()
	var motion=actor.district.motion
	if motion.age>=motion.LIFE and motion.sparks.visible: _err("动作余粒超期")
	if motion.struck>.12 and motion.struck<.29 and not ringing:
		var bell:MeshInstance3D=actor.district.decor.bell
		if is_instance_valid(bell) and bell.visible:
			var transform:=bell.transform
			ringing=not transform.basis.is_equal_approx(Basis.IDENTITY) and (transform*motion.bell_hook).distance_to(motion.bell_basis*motion.bell_hook)<.01
	for room in actor.district.layout.spaces:
		var p:Vector3=(actor.body.position-room.position).rotated(Vector3.UP,-room.yaw)
		var record:Dictionary=rooms[room.key]
		if absf(p.x)<2.79 and absf(p.z)<2.25 and absf(p.y)<.22:
			if not record.has("inside"): record.inside=num_ticks
		if (absf(p.x)>3.76 or absf(p.z)>3.54) and record.has("used") and not record.has("outside"):
			record.outside=num_ticks

func _visit(key:String,result:="") -> void:
	if not failures.is_empty(): return
	var fx=actor.district.motion
	var previous:int=fx.flash_count
	await _press(key,result)
	if not failures.is_empty(): return
	var info:Dictionary=actor.district.layout.places[key]
	var foot:=actor.body.position
	if actor.last_event in ["shell","leaf","cook","served","inlay","hang","share","join","chime"]:
		if not fx.sparks.visible or fx.flash_count!=previous+1: _err("未触发短反馈 "+key)
		flashes.append(actor.last_event)
	var room_key:=str(L.FUNCTIONS.find_key(key)) if L.FUNCTIONS.values().has(key) else ""
	if not room_key.is_empty():
		var room:Dictionary=actor.district.layout.places[room_key]
		var p:Vector3=(foot-room.position).rotated(Vector3.UP,-room.yaw)
		if absf(p.x)>2.79 or absf(p.z)>2.25 or not rooms[room_key].has("inside"): _err(room_key+" 操作未进入屋檐内")
		if result!="need" and not rooms[room_key].has("used"): rooms[room_key].used=num_ticks
	if info.kind=="story":
		if actor.hud.notice!=info.text or stories.values().has(info.text): _err(key+" 未触发独立文本")
		stories[key]=info.text
	if info.kind in ["story","window","bell","lookout","craft"] and not actor.district.visits.has(key): _err("未记下 "+key)
	if info.kind in ["craft","bell"]:
		if not actor.district.building.guide[key].visible: _err("没有环境变化 "+key)
	if info.kind=="craft":
		var times:int=actor.district.visits.size()
		await _press(key)
		if actor.district.visits.size()!=times or actor.hud.notice==info.text or fx.flash_count!=previous+1: _err("重复结算 "+key)
	events.append([num_ticks,key,actor.last_event,roundi((foot.x-L.S.x)*100.),roundi((foot.z-L.S.z)*100.),roundi((foot.y-L.S.y)*100.)])
	print("庭访　",info.name,"　",actor.last_event,"　",foot-L.S,"　",actor.hud.notice)

func _tide() -> void:
	if not failures.is_empty(): return
	# 只用受验的存档接口设定潮时，不更改脚下位置。持续推至浅滩极限，越过高潮再退回。
	var state:=actor.district.snapshot()
	state.seconds=L.TIDE_SECONDS*.25-4.9
	actor.district.restore(state)
	var begin:=L.tide(0,actor.district.seconds)
	var top:=begin
	var dry_origin:=actor.body.position
	await _path([L.p(0,-8.4),L.p(-2.58,-8.4)])
	await _visit("shell")
	_axis(Vector2.LEFT)
	var minimum:=INF
	for i in 280:
		if not failures.is_empty(): return
		await _step()
		minimum=minf(minimum,actor.body.position.y)
		top=maxf(top,L.tide(0,actor.district.seconds))
	await _stop()
	var turn:=actor.body.position
	var end:=L.tide(0,actor.district.seconds)
	await _go(L.p(0,-8.4))
	await _go(dry_origin)
	water={"start":begin,"peak":top,"out":end,"lowest_floor":minimum,"turn":str(turn),"escaped":actor.body.position.distance_to(dry_origin)<.31}
	print("涨潮回撤　",JSON.stringify(water))
	if not water.escaped or top<=begin or end>=top or minimum>=top or L.deep(turn): _err("未在最高水位前后完成浅汀回撤")

func _south() -> void:
	stage="空手进粥铺，尝试未备足食材的锅"
	await _path([L.p(0,-2.82),L.p(11.42,-2.82)])
	await _visit("cook","need")
	if actor.district.cooked: _err("空手烹煮")
	await _path([L.p(11.42,-1.39),L.p(14.89,-1.39),L.p(14.89,-3.01)])
	await _visit("brine")
	await _path([L.p(14.89,1.28),L.p(0,1.28),L.S])
	stage="涨潮时接近可采岸，最高水位下转身"
	await _tide()
	await _path([L.p(0,-19.32),L.p(3.04,-19.32)])
	await _visit("leaf")
	await _path([L.p(0,-19.32),L.S])
	stage="西岸拣贝所与磨工的风孔"
	await _path([L.p(-32.,0),L.p(-32.,-7.52)])
	await _visit("inlay")
	await _go(L.p(-32.,-8.93))
	await _visit("mend")
	await _path([L.p(-32.,-7.52),L.p(-33.16,-7.48)])
	await _visit("ring")
	await _path([L.p(-32.,-7.52),L.p(-32.,-3.29),L.p(-44.,-3.29),L.p(-44.,-27.),L.p(-42.43,-27.)])
	await _visit("hole")
	stage="听汐亭、沉铃和旧岸"
	await _path([L.p(-43,-23.1),L.p(-14,-23.1),L.p(-14.,-28.73)])
	await _visit("chime")
	await _go(L.p(-15.37,-27.86))
	await _visit("bell_rust")
	await _path([L.p(-14,-23.1),L.p(-44,-23.1),L.p(-44,-56.)])
	await _visit("oar")
	await _path([L.p(-44,-58.5),L.p(-18,-58.5),L.p(-18,-61)])

func _north_visit() -> void:
	stage="卧月沉窗和西北候潮所"
	await _path([L.p(-18,-95,-9),L.p(-18,-118,-9.12)])
	await _visit("west_view")
	await _go(L.p(-18.42,-139,-9.12))
	await _visit("chip")
	await _path([L.p(-18,-151,-9.12),L.p(-18,-193),L.p(-18,-199),L.p(-29,-199),L.p(-29.15,-204.61)])
	await _visit("share")
	await _go(L.p(-29.,-206.26))
	await _visit("sleeper")
	stage="补瓷间与织蓝沉窗"
	await _path([L.p(-29.,-199),L.p(26.7,-199),L.p(26.7,-203.72)])
	await _visit("join")
	await _go(L.p(27.95,-203.73))
	await _visit("porcelain")
	await _path([L.p(26.7,-202.72),L.p(26.7,-199),L.p(18,-199),L.p(18,-193),L.p(18,-134,-9.12)])
	await _visit("east_view")
	await _go(L.p(18.32,-109,-9.12))
	await _visit("light")
	await _path([L.p(18,-61),L.p(18,-58.5),L.p(43,-58.5),L.p(43,-61)])
	stage="桥上回望衔珠大拱"
	await _travel("eshelf")
	await _go(L.p(0,-126,.83))
	await _visit("look")
	await _go(L.p(53,-126))
	await _travel("eshelf",true)
	await _go(L.p(44,-58.5))

func _home() -> void:
	stage="盐痕与晾藻"
	await _path([L.p(44.,-32.),L.p(41.77,-32.)])
	await _visit("salt")
	await _path([L.p(44,-32.),L.p(44.,-7.61),L.p(32.,-7.61),L.p(32.03,-12.46)])
	await _visit("hang")
	await _go(L.p(32.07,-13.37))
	await _visit("leaf_rack")
	stage="带回热粥"
	await _path([L.p(32.,1.),L.p(13.,1.),L.p(13.,-1.62)])
	await _visit("cook")
	if not actor.district.cooked or actor.district.served: _err("未能携带成品")
	await _path([L.p(13.,1.),L.p(0.,1.),L.R])
	await _visit("return","served")
	await _visit("return")
	if not actor.district.served: _err("未能上桌")

func execute() -> Dictionary:
	for room in actor.district.layout.spaces:
		rooms[room.key]={"name":room.name,"action":room.use}
	_joy(JOY_BUTTON_LEFT_SHOULDER,true)
	await _south()
	if failures.is_empty(): await _north_visit()
	if failures.is_empty(): await _home()
	_axis(Vector2.ZERO)
	_joy(JOY_BUTTON_LEFT_SHOULDER,false)
	if failures.is_empty():
		for key in rooms:
			var r:Dictionary=rooms[key]
			if not r.has("used") or not r.has("outside") or r.inside>r.used or r.used>r.outside: _err("未进用出 "+key)
		if rooms.size()!=6 or stories.size()!=12: _err("场所或叙事数不足")
		if actor.district.visits.size()!=20: _err("足迹条目数异常")
		if not actor.district.motion.dishes.visible or flashes.size()!=9: _err("动作反馈未恢复")
		if not ringing: _err("铜铃未绕挂点摆动")
		for key in ["shell","leaf","dry","wet","cook","served","chime","craft","page","window","need"]:
			if not actor.sound.counts.has(key): _err("缺少声响 "+key)
	ledger_seen=actor.district.decor.seen.keys()
	ledger_seen.sort()
	var result:={"steps":num_ticks,"actual_m":snappedf(walked,.001),"errors":failures,"spaces":rooms,"stories":stories.keys(),
		"rise":water,"events_relative_xzy_cm":events,"visited":actor.district.visits,"models_seen":ledger_seen,
		"cues":actor.sound.counts,"bursts":flashes,"bell_pivot":ringing,
		"max_floor_delta_m":maximum_error,"max_step_m":maximum_step,"air_ticks":longest_air,"emergency_resets":actor.recoveries-origin_recoveries}
	print("42 庭访汇总　",JSON.stringify(result))
	return result
