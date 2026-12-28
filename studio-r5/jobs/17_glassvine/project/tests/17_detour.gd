extends "res://tests/17_wayfinder_test.gd"

# 从两岸主动离开直桥，分别在上下坡途中接回指引。途中不挪角色挂点。
func _outbound() -> bool:
	if not go(-1.21,-12.,"西架"):return false
	if not use("vine_01","fruit"):return false
	if not go(0.,-4.27,"返回南台地"):return false
	if not go(-38.,.2,"西坡入口"):return false
	if not go(-38.,-38.,"下到西坡中段"):return false
	mark("离桥采果后从水巷去压坊")
	if not follow("press",4700):return false
	require17(game.current.index==0,"西架经过东坡仍到琥日压坊")
	if not use("press_0","pressing"):return false
	step(171)
	return use("press_0","fresh")

func _inbound() -> bool:
	if not go(-18.,-69.1,"出南门"):return false
	if not go(38.,-65.4,"东坡入口"):return false
	if not go(38.,-29.2,"带着鲜饮走到东坡中段"):return false
	mark("带回鲜饮，从水巷找长案")
	if not follow("serve",4550):return false
	if not use("feast","serving"):return false
	step(95)
	if not follow("return",560):return false
	if not use("return","empty"):return false
	return require17(game.ended and game.district.brew.s.cups==[8],"上下坡后分杯存退")

func _run() -> void:
	base_buses=AudioServer.bus_count
	slot="17_route_check_detour_"+str(OS.get_process_id())+"_"+str(Time.get_ticks_usec())
	if not await boot():
		quit(1)
		return
	var ok:=_outbound()
	if ok:ok=_inbound()
	require17(ok,"绕行水巷闭环")
	await _unmount()
	out={"mode":"headless","assertions":checks,"failures":failures,"events":all_events,"ticks":ticks,
		"walk_m":distance,"peak_floor_error_m":peak_floor_error,"hints":history,"nodes":milestones}
	var file:=FileAccess.open("res://isolated_17/17_detour.json",FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(out,"\t",true,true)+"\n")
		file.close()
	else:require17(false,"写水巷绕行报告")
	print("水巷择路 %.3f 米　断言 %s　失败 %s"%[distance,checks,failures.size()])
	if failures.is_empty():print("17_DETOUR_OK")
	quit(0 if failures.is_empty() else 1)
