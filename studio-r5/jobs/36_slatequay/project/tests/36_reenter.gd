extends SceneTree

## 与 36_input_test 在不同引擎进程执行。同一轮仅从测试槽自动恢复。
const GUEST:=preload("res://demo/36_guest.tscn")
var failed:=0

func _initialize() -> void:
	call_deferred("_run")

func check(ok:bool,what:String) -> void:
	if not ok:
		failed+=1
		print("重启失配 ",what)

func _run() -> void:
	var cycle:=""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cycle36="):cycle=a.substr(10)
	if not cycle.is_valid_int() or cycle.length()>22:
		print("需要同一轮的测试档编号")
		quit(1)
		return
	var demo:=GUEST.instantiate()
	demo.set_meta("_36_isolated",true)
	demo.set_meta("_36_cycle",cycle)
	root.add_child(demo)
	await physics_frame
	await physics_frame
	var area=demo.area
	var pos:Vector3=demo.avatar.global_position
	var view=area.view
	check(demo.files.folder.ends_with("/test36_input_cold_"+cycle+"/"),"测试槽")
	check(demo.files.generation==4 and demo.files.last_issue.is_empty(),"双槽自动读入")
	check(pos.distance_to(area.get_node("Return").position)<.12 and not area.blocked(pos),"落脚")
	check(area.stage==5 and area.steam_left==0. and area.rain==0. and absf(area.night-.57)<.001,"阶段与天气")
	check("36_slatequay_h_share" in area.notes,"饭堂手记")
	check(view!=null and view.moving["留饭灯"].visible and view.moving["带回"].visible and not view._shelf.visible,"饭与归灯")
	check(view!=null and view.moving["上菜3"].visible and view.moving["收桨1"].visible,"分食与收桨")
	check(not area.ground.opening.D36_37 and not area.ground.opening.D36_41,"没有继承边口开放权")
	check(demo.mode=="play" and demo.info.action=="meal","返回点可继续走")
	print("冷启动自动恢复序号 ",demo.files.generation,"，岛内位置 ",pos,"，阶段 ",area.stage,"，记录 ",area.notes,"，异常 ",failed)
	await demo.audio.drain()
	demo.queue_free()
	await process_frame
	await process_frame
	quit(0 if failed==0 else 1)
