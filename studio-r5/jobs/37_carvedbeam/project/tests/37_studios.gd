extends RefCounted
## 不推主线，从出生点徒步访问六间屋子。每次按键后查真实活动件姿态。
const Walk:=preload("res://districts/glass_deep/37_carvedbeam/37_walk.gd")
const Journal:=preload("res://demo/37_journal.gd")
var bot
var area
var guest
var seen:=[]
var message:=""
var report:={}

func fail(note:String) -> bool:
	message=note+" "+str(bot.where())
	report.error=message
	print("✘ ",message)
	return false

func visit(k:String,from_street:Array) -> bool:
	var no:=-1
	var loc:=Vector3.ZERO
	for record in area.district.workshops:
		if record[0]==k:
			no=int(record[1])
			loc=Walk.vec(record[2])
	if no<0:return fail("工台编号缺失 "+k)
	var h:Array=area.district.houses[no]
	var front:=Vector3(h[1],0,h[2]+h[4]*.5)
	var out:=front+Vector3.BACK*1.978
	var enter:=front+Vector3.FORWARD*2.474
	var side:=Vector3(loc.x,0,enter.z)
	if not bot.chain(from_street) or not bot.go(out):return fail("未到街边 "+h[0])
	if not bot.do_at("door") or not bot.go(enter):return fail("进门中断 "+h[0])
	if side.distance_to(enter)>.31 and not bot.go(side):return fail("转身受阻 "+k)
	if not bot.go(loc+Vector3.BACK*1.726):return fail("台架前受阻 "+k)
	bot.aim(0,-.224)
	var id: String=area.crafts.PREFIX+k
	var box:Dictionary=area.crafts.pieces[id]
	var action:MeshInstance3D=box.hand
	var out_item:MeshInstance3D=box.result
	var before:=action.transform
	var step_start:int=bot.ticks
	bot.tap(KEY_E)
	if guest.last_result.get("kind","")!=k:
		return fail(k+" 未命中实物 "+str(guest.last_result))
	bot.tap(KEY_E)
	if guest.last_result.get("kind","")!="wait":return fail(k+" 未拦截动作中重复输入")
	var moved:=false
	var water:=false
	for j in range(182):
		bot.step(j%7==0)
		if action.transform!=before:moved=true
		if k=="tea" and box.stream.visible:
			var pour_head:Vector3=box.stream.transform*Vector3.UP
			var tip:Vector3=action.transform*Vector3(-.497,.398,0)
			if pour_head.distance_to(tip)>.0002 or absf(box.stream.position.x+.565)>.121:
				return fail("水线没有接入壶口与茶盏")
			water=true
		if not area.crafts.active.has(id):break
	if not moved or not out_item.is_visible_in_tree() or area.crafts.active.has(id) or (k=="tea" and not water):
		return fail("缺少台架动作或终态 "+k)
	if area.crafts.worked.size()!=seen.size()+1 or area.stage!=0:return fail("台架状态与主线不独立 "+k)
	seen.append({"space":h[0],"action":k,"frames":bot.ticks-step_start,"visible":out_item.is_visible_in_tree(),"spout":water})
	print("  ",h[0]," · ",guest.land.crafts.LABELS[k]," 物理步 ",bot.ticks-step_start,"，独立进度 ",area.stage)
	if not bot.go(side,true):return fail("退回门内受阻 "+k)
	if side.distance_to(enter)>.31 and not bot.go(enter,true):return false
	if not bot.go(out,true) or not bot.do_at("door"):return fail("倒行离开失败 "+k)
	return true

func run(replay) -> bool:
	bot=replay
	guest=bot.guest
	area=bot.land
	var backup=guest.journal
	guest.journal=Journal.new("studios_"+str(OS.get_process_id())+"_"+str(Time.get_ticks_usec()))
	area.restore(guest.empty)
	guest.rider.teleport_pose(area.START,0,-.137)
	var start:float=guest.rider.travel
	report={"visits":seen,"error":"","start":"Spawn","story_before":area.stage}
	if not visit("tea",[[10.4,0,-1.41]]):return false
	if not visit("paper",[[18.42,0,-2.33],[18.42,0,-17.19],[22,0,-17.19]]):return false
	if not visit("chime",[[22,0,-17.623],[11.711,0,-17.623],[11.711,0,-37.215],[23,0,-37.215]]):return false
	if not visit("plum",[[23,0,-37.39],[-21,0,-37.39]]):return false
	if not visit("thread",[[-21,0,-37.314],[-11.513,0,-37.314],[-11.513,0,-17.113],[-21,0,-17.113]]):return false
	if not visit("stamp",[[-21,0,-17.356],[-19.476,0,-17.356],[-19.476,0,-1.553],[0,0,-1.553],[0,0,15.944],[18,0,15.944]]):return false
	if not bot.chain([[18,0,16.282],[0,0,16.282],[0,0,0]],true):return fail("六坊回程失败")
	report.continuous_metres=guest.rider.travel-start
	if bot.where().length()>.26:return fail("未回到出生点")
	area.set_low_detail(true)
	area.set_low_detail(false)
	area.restore(guest.empty)
	if guest.journal.serial!=1 or not guest.journal.resume(area,guest.rider):return fail("家书印记没有写入独立槽")
	if area.crafts.worked.size()!=6 or area.stage!=0:return fail("读档丢失工坊状态")
	for rig in area.crafts.pieces.values():
		if not rig.result.is_visible_in_tree():return fail("读档丢失实物 "+rig.key)
	var saved:Dictionary=area.snapshot()
	var bad:=saved.duplicate(true)
	bad.works.append(bad.works[0])
	if area.restore(bad) or area.snapshot()!=saved:return fail("重复工台编号未检出")
	report.returned=true
	report.stamp_serial=guest.journal.serial
	report.restored=area.crafts.worked.duplicate()
	report.story_after=area.stage
	guest.journal=backup
	area.restore(guest.empty)
	guest.rider.teleport_pose(area.START,0,-.137)
	return true
