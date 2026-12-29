extends SceneTree

## 两个独立进程。前一个走完全程后投递开始键，交由试玩层的存退逻辑结束。
## 后一个先确认空场景，再投递 Y 回档。只允许本次调用者新建的数字测试后缀。
const Demo=preload("res://demo/42_guest.tscn")
const Journey=preload("42_life.gd")
const L=preload("res://districts/glass_deep/42_inkreef/42_layout.gd")
var guest
var checks:=[]

func _initialize() -> void:
	call_deferred("run")

func _press(button:int) -> void:
	for pressed in [true,false]:
		var event:=InputEventJoypadButton.new()
		event.button_index=button
		event.pressed=pressed
		root.push_input(event,true)
		await physics_frame

func _test(ok:bool,txt:String) -> void:
	if not ok: checks.append(txt)
	print("通过　" if ok else "失败　",txt)

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2 or args[0] not in ["leave42","resume42"] or not args[1].is_valid_int() or args[1].length()<12:
		printerr("需要本次调用专用的数字后缀")
		quit(1)
		return
	guest=Demo.instantiate()
	guest.storage.test_mode=true
	guest.storage.suffix=args[1]
	root.add_child(guest)
	current_scene=guest
	for j in 8: await physics_frame
	var d=guest.district
	var slot=guest.storage
	_test(not d.served and d.visits.is_empty() and guest.body.position.distance_to(L.S)<.04,"本进程从入口空行囊开始")
	if args[0]=="leave42":
		_test(not slot.has_slot(),"独立后缀未被占用")
		if not checks.is_empty(): quit(1); return
		await _press(JOY_BUTTON_START)
		_test(not guest.ending and not slot.has_slot(),"远离共食案时开始键不误存退")
		var journey:=Journey.new(self,guest)
		var report:=await journey.execute()
		_test(report.errors.is_empty() and report.stories.size()==12 and report.models_seen.size()==35,"在存退进程实际走访全庭和接触区域内所有原件种类")
		if not checks.is_empty(): quit(1); return
		for button in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_DPAD_RIGHT]:
			await _press(button)
		_test(d.rain==1. and d.dark==1. and d.lite and guest.sound.muted,"雨暮、精简和静音均由手柄触发")
		_test(d.served and guest.body.position.distance_to(L.R)<.15,"共食案前已上桌")
		if not checks.is_empty(): quit(1); return
		var event:=InputEventJoypadButton.new()
		event.button_index=JOY_BUTTON_START
		event.pressed=true
		root.push_input(event,true)
		var saved:Dictionary=slot._valid(d,0)
		if not guest.ending or saved.is_empty():
			printerr("失败　开始键没有完成存退")
			quit(1)
			return
		print("42 离庭存退　",JSON.stringify({"ending":guest.ending,"state":saved.district,"view":saved.view,"xyz":str(saved.position),"fired":guest.sound.counts}))
		# 此处不调用 quit。若试玩层没有发出退出请求，外层看门狗判为失败。
		for j in 6: await process_frame
		printerr("失败　存退后未退出")
		quit(1)
		return
	var old:Dictionary=slot._valid(d,0)
	if old.is_empty() or old.seq!=1 or not old.has("view"):
		printerr("失败　首代离庭记录未找到")
		quit(1)
		return
	await _press(JOY_BUTTON_Y)
	var result:Dictionary=d.snapshot()
	var clock_error:=absf(result.seconds-old.district.seconds)
	# JSON 将整型版本号读成浮点型。先核数值，钟差另验，其余字段原样逐个比较。
	_test(result.size()==old.district.size() and result.version==old.district.version,"跨进程版本与字段个数一致")
	for key in ["owner","shell","leaf","cooked","served","visits"]:
		_test(result[key]==old.district[key],"逐字段一致 "+key)
	_test(result.visits.size()==20 and d.taken_shell and d.taken_leaf and d.cooked and d.served,"跨进程恢复采集、鲜粥和二十项足迹")
	_test(guest.body.position.distance_to(L.R)<.15 and clock_error<.15,"共食案位置与潮时一致")
	var max_tide_gap:=0.
	for i in 6: max_tide_gap=maxf(max_tide_gap,absf(L.tide(i,d.seconds)-L.tide(i,old.district.seconds)))
	_test(max_tide_gap<.0012,"六池水位随正常物理帧推进，误差小于 1.2 毫米")
	_test(d.rain==1. and d.dark==1. and d.lite and guest.sound.muted,"雨暮、精简和静音重进一致")
	for key in ["inlay","chime","hang","share","join","return"]:
		_test(d.building.guide[key].visible,key+" 环境实物恢复")
	_test(not d.decor.switches.shell and not d.decor.switches.leaf and d.decor.switches.served,"原采集处没有再生，共食案保留碗")
	await _press(JOY_BUTTON_A)
	_test(guest.last_event=="return" and d.served,"回档后重复交互不再发粥")
	if checks.is_empty() and slot.test_mode and slot.suffix==args[1]:
		_test(DirAccess.remove_absolute(ProjectSettings.globalize_path(slot._path(0)))==OK and not slot.has_slot(),"回收本轮单个测试档")
	print("42 重进汇总　",JSON.stringify({"errors":checks,"clock_gap":clock_error,"max_tide_gap":max_tide_gap,"ending":guest.ending,"visits":result.visits,"view":old.view}))
	guest.queue_free()
	await process_frame
	quit(0 if checks.is_empty() else 1)
