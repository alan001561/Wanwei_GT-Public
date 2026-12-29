extends SceneTree

const Scene=preload("res://demo/28_walk.tscn")
const Journey=preload("28_journey.gd")
const Routes=preload("res://districts/glass_deep/28_oldoven/land/28_routes.gd")
const Frame=preload("res://districts/glass_deep/28_oldoven/craft/28_joinery.gd")
var demo
var zone
var travel:=Journey.new()
var errors:=[]
var checks:=0
var reopens:=0
var serials:=[]
var complete:=false
var largest_error:=0.

func _initialize() -> void:
	_run.call_deferred()

func _new() -> void:
	demo=Scene.instantiate()
	demo.dry_run=true
	root.add_child(demo)
	demo.set_physics_process(false)
	zone=demo.zone
	travel.demo=demo
	travel.module=zone

func ck(ok:bool,label:String) -> bool:
	checks+=1
	if not ok:
		printerr("28 重进异常 · ",label)
		errors.append(label)
	return ok

func _compare(a:Variant,b:Variant,path:String) -> bool:
	if not ck(typeof(a)==typeof(b),path+" 类型"):return false
	if a is Dictionary:
		if not ck(a.size()==b.size() and b.has_all(a.keys()),path+" 键"):return false
		for k in a:
			if not _compare(a[k],b[k],path+"."+k):return false
		return true
	if a is Array:
		if not ck(a.size()==b.size(),path+" 项数"):return false
		for i in a.size():
			if not _compare(a[i],b[i],path+"[%d]"%i):return false
		return true
	if a is float:
		largest_error=maxf(largest_error,absf(a-b))
		return ck(absf(a-b)<.00000000005,path+" 浮点 "+str(a)+" / "+str(b))
	return ck(a==b,path+" 内容")

func reopen(label:String) -> bool:
	var path:String=demo.store.folder
	if not ck(path.begins_with("res://.28_tests/run_"),"非隔离档"):return false
	var old_id:int=zone.get_instance_id()
	var where:Vector3=demo.feet
	var snapshot:Dictionary=zone.snapshot().duplicate(true)
	demo.command("back")
	demo.command("finish")
	if not ck(demo._safe_close,"退出写入 "+demo.notice):return false
	demo.free()
	await process_frame
	_new()
	await physics_frame
	demo.store.folder=path
	if not ck(zone.get_instance_id()!=old_id and zone.recipe.phase==0,"新场景无旧实例"):return false
	if not ck(demo.read_game(),"重进 "+demo.notice+" "+str(demo.store.diagnostics)):return false
	if not ck(demo.feet.distance_to(where)<.001 and not zone.blocked(demo.feet),label+" 落脚位置"):return false
	if not _compare(snapshot,zone.snapshot(),label):return false
	reopens+=1
	print("28 销毁后重建 · ",label," / ",demo.store.last_name," / ",zone.recipe.NAMES[zone.recipe.phase]," / 工件 ",zone.frame.records.size()," / 余料 ",zone.frame.inventory())
	return true

func _build() -> bool:
	if not travel.go(0,-6.14) or not travel.go(1.618,-6.14) or not travel.press("28_oldoven_cart",1):return false
	if not travel.go(-4.46,-9.427) or not travel.go(-4.46,-12.541):return false
	if not ck(not zone.use("28_oldoven_mill",demo.feet).ok and zone.recipe.phase==1,"未搭棚提前磨麦"):return false
	if not travel.go(-4.46,-10.48):return false
	for i in 5:
		var x:float=-10.-4.*i
		if not travel.go(x,-10.48):return false
		var ideal:=Routes.local(x,-14.)
		var pad:=0
		for k in ([0,2,14,18] if i==0 else [0,[0,21,19,20,21][i]]):
			var aim:=ideal+Vector3(-.84,0,-.811) if k in Frame.FIT else ideal
			var proposal:Dictionary=zone.frame.plan(k,aim,0.,true,pad,demo.feet)
			var result:Dictionary=zone.build_plan(proposal,demo.feet)
			if not ck(result.ok,Frame.NAMES[k]+" "+result.message):return false
			if k==0:pad=result.record.uid
			if k in Frame.FIT:serials.append(result.record.uid)
	return true

func _use(i:int,phase:int) -> bool:
	var id:="28_oldoven_frame_"+str(serials[i])
	var p:Vector3=zone.sites[id].position
	if not travel.go(demo.feet.x,-10.48) or not travel.go(p.x,-10.48) or not travel.go(p.x,-13.206):return false
	return travel.press(id,phase)

func _sequence() -> void:
	if not _build() or not _use(1,2):return
	zone.advance(.763)
	if not ck(not zone.salvage(serials[1],demo.feet).ok,"带动拆磨"):return
	if not await reopen("磨到半途"):return
	ck(absf(zone.recipe.grinding-1.687)<.0001 and zone.village.dust.emitting,"石磨剩余时间")
	var at:Vector3=zone.frame.by_id(serials[1]).at
	ck(zone.village.current_origin.distance_to(at)<.001 and zone.village.dust.position.distance_to(at)<1.23,"粉尘还在自己的磨盘")
	var first=zone.construct.mills[serials[1]]
	var spare=zone.construct.mills[serials[4]]
	var angle:float=first.rotation.y
	var still:float=spare.rotation.y
	zone.advance(.427)
	ck(absf(first.rotation.y-angle)>.02 and is_equal_approx(spare.rotation.y,still),"只动一盘")
	zone.advance(1.63)
	ck(not zone.village.dust.emitting and zone.construct.stations[serials[1]][0].visible,"停磨落粉")
	if not _use(2,3):return
	ck(zone.construct.stations[serials[2]][0].visible and not zone.village.kneaded.visible,"自建揉面案")
	zone.advance(.42)
	if not _use(3,4):return
	zone.advance(7.32)
	var rack=zone.construct.stations[serials[3]][0]
	var s:Vector3=rack.scale
	ck(rack.visible and s.y>1.2 and s.y<1.58,"面团长大")
	ck(not zone.salvage(serials[3],demo.feet).ok,"醒面架不能拆")
	if not await reopen("自家醒面架"):return
	ck(zone.construct.stations[serials[3]][0].scale.distance_to(s)<.0001,"醒发体积重现")
	zone.advance(7.0)
	if not _use(2,6):return
	ck(zone.construct.stations[serials[2]][1].visible,"自建案刀痕")
	zone.advance(.43)
	if not _use(0,7):return
	zone.advance(8.83)
	if not await reopen("自家炉火"):return
	ck(zone.construct.stage_ovens[serials[0]][0].visible and absf(zone.recipe.time_left-9.17)<.001,"火床与余时")
	zone.advance(9.36)
	demo._update_targets()
	if not travel.press("28_oldoven_frame_"+str(serials[0]),9):return
	if not await reopen("出炉两份"):return
	ck(demo.carrier.visible and demo.carrier.get_child(2).visible,"两份携行")
	if not travel.go(demo.feet.x,-10.48) or not travel.go(-5.875,-8.946) or not travel.go(9.,-8.946) or not travel.go(9.,-13.683):return
	if not travel.press("28_oldoven_room_0",10):return
	if not travel.go(9.,-8.946) or not travel.go(0.,-8.946) or not travel.go(0.,8.):return
	if not travel.press("28_oldoven_return",11):return
	demo.command("continue")
	if not await reopen("归门后重游"):return
	ck(zone.recipe.served==1 and zone.village.served.visible and zone.village.returned.visible and zone.village.heat.visible,"环境改变持久化")
	complete=true

func _run() -> void:
	_new()
	await physics_frame
	await _sequence()
	ck(reopens==5 and complete,"全工序中途重进")
	errors.append_array(travel.errors)
	print("28 同类型逐字段复核，浮点最大绝对差×10^15 为 ",largest_error*1e15)
	print("28 自建全工序 · 重建 ",reopens," 次，步行 ",snappedf(travel.length,.001)," 米，断言 ",checks+travel.checks,"，失败 ",errors.size())
	if is_instance_valid(demo):demo.free()
	quit(0 if errors.is_empty() else 1)
