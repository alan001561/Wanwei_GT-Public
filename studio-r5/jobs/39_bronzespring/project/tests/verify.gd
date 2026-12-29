extends SceneTree

const Play=preload("res://tests/39_guest.gd")
const Contract=preload("res://tests/39_contract.gd")
const Traverse=preload("res://tests/39_traverse.gd")
const Controls=preload("res://tests/39_inputs.gd")
const Follow=preload("res://tests/39_follow.gd")
const T=preload("res://districts/glass_deep/39_bronzespring/39_topology.gd")

var times:Dictionary={}
var _start:=0
var _before:=0
var _mem_start:=0

func _initialize() -> void:
	_start=Time.get_ticks_usec()
	_before=_start
	_mem_start=OS.get_static_memory_usage()
	test.call_deferred()

func mark(task:String) -> void:
	var now:=Time.get_ticks_usec()
	times[task]=(now-_before)*.001
	_before=now
	print("段落 · ",task,"  %.2f 毫秒，Godot 静态分配 %.2f MiB"%[times[task],OS.get_static_memory_usage()/1048576.])

func test() -> void:
	var version:=Engine.get_version_info()
	print("39_bronzespring  GT-D1.1-N  独立复验")
	print("引擎 ",version.string,"，渲染约定 ",ProjectSettings.get_setting("rendering/renderer/rendering_method"),"，显示后端 ",DisplayServer.get_name(),"，音频 ",AudioServer.get_driver_name())
	var user:=Play.new(self)
	await user.start()
	mark("首场装配")
	var c:=Contract.new(user)
	await c.execute()
	mark("接口与异常注入")
	user.expect(user.story_walk(),"主流程从真实输入到存退")
	if user.app.hud.mode=="finish":
		await user.reentry()
		user.bad_save()
	else:
		user.expect(false,"中断于送汤前，跳过依赖成品的读档")
	mark("核心输入、归灯与重载")
	var ui:=Controls.new(user)
	await ui.run()
	mark("焦点、光照、触控和地图")
	await user.close()
	user.channel="guide"+str(Time.get_ticks_usec())+"_"+str(randi())
	await user.start()
	var guided:=Follow.new(user)
	user.expect(guided.run(),"只按界面指针和动作提示可完成主程")
	await user.close()
	mark("前庭引路与灶边重读")
	# 长路使用独立的全新档。测试驱动仅给左摇杆和按键，不向行走控制器写位置。
	user.channel="walk"+str(Time.get_ticks_usec())+"_"+str(randi())
	await user.start()
	var roads:=Traverse.new(user)
	roads.prepare()
	var all_gates:=roads.gates()
	user.expect(all_gates,"三处接缝往返")
	mark("三口往返")
	if all_gates:
		user.expect(roads.courts(),"六院与十二手札")
	roads.save_trace()
	mark("环路与轨迹文件")
	user.expect(roads.error_lines==0,"全轨迹地面与碰撞一致")
	user.expect(user.app.part.nearby()=="" or user.app.walk.position.distance_to(T.BASE)<.286,"回程入口")
	await user.close()
	var end_mem:=OS.get_static_memory_usage()
	var msec:float=(Time.get_ticks_usec()-_start)*.001
	var success:bool=user.errors.is_empty() and all_gates and user.checks>1300 and roads.unique_m>=6000.
	print("统计 · 断言 %d，失败 %d，输入事件 %d，路程采样 %d，保守去重 %.2f 米，测试用时 %.2f 毫秒"%[user.checks,user.errors.size(),user.events,roads.probes,roads.unique_m,msec])
	print("静态分配 · 起 %.2f MiB，峰 %.2f MiB，卸载后 %.2f MiB；仅为无窗口进程统计，不含显存。"%[_mem_start/1048576.,OS.get_static_memory_peak_usage()/1048576.,end_mem/1048576.])
	print("待主控 · Compatibility 真实画面与 GPU 帧时间、角色与手掌接触、移动真机、外放及正式集成。")
	print("39_VERIFY_PASS" if success else "39_VERIFY_FAIL")
	quit(0 if success else 1)
