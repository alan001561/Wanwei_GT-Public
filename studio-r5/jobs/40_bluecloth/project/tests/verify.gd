extends SceneTree
## 每套直接实例化本工程的运行脚本。无外部进程，无邻区或编辑器依赖。
const PACKS:=[
	["器物","res://tests/40_assets_suite.gd"],
	["契约","res://tests/40_contract_suite.gd"],
	["晴雨","res://tests/40_weather_suite.gd"],
	["导览","res://tests/40_guide_suite.gd"],
	["街坊","res://tests/40_street_suite.gd"],
	["实走","res://tests/40_walk_suite.gd"],
	["输入","res://tests/40_input_suite.gd"]
]
var failures:=PackedStringArray()

class EngineIssues extends Logger:
	# 某个子函数因脚本错误中断时，上层 GDScript 仍有可能返回 true。
	# 在引擎回调里留记号，避免把中断的分项判成通过。回调可能来自工作线程。
	var lock:=Mutex.new()
	var seen:=PackedStringArray()
	func _log_error(_function:String,file:String,line:int,code:String,rationale:String,
			_editor_notify:bool,error_type:int,_script_backtraces:Array[ScriptBacktrace]) -> void:
		var text:=rationale if not rationale.is_empty() else code
		lock.lock()
		if seen.size()<20:seen.append("%s:%d [%d] %s"%[file.get_file(),line,error_type,text])
		lock.unlock()
	func notes() -> PackedStringArray:
		lock.lock()
		var copy:=seen.duplicate()
		lock.unlock()
		return copy

var monitor:=EngineIssues.new()

func _initialize() -> void:
	OS.add_logger(monitor)
	call_deferred("_verify")

func _verify() -> void:
	var started:=Time.get_ticks_msec()
	print("40_bluecloth · GT-D1.1-N　引擎 ",Engine.get_version_info().string," 显示 ",DisplayServer.get_name()," 音频 ",AudioServer.get_driver_name()," 配置 ",ProjectSettings.get_setting("rendering/renderer/rendering_method"))
	var only:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only40="):only=arg.trim_prefix("--only40=")
	var completed:=0
	for row in PACKS:
		var tag:String=row[0]
		if not only.is_empty() and tag!=only:continue
		var path:String=row[1]
		var now:=Time.get_ticks_msec()
		var program:=load(path) as Script
		if program==null or not program.can_instantiate() or not monitor.notes().is_empty():
			failures.append(tag+" 脚本无法加载")
			break
		var suite=program.new()
		var ok=await suite.run(self)
		suite=null
		await process_frame
		var clean:=monitor.notes().is_empty()
		var accepted:bool=ok is bool and ok and clean
		if not accepted:failures.append(tag+" 有失败项")
		else:completed+=1
		var used:=OS.get_static_memory_usage()
		print("40 分项 ",tag," ",("通过" if accepted else "未通过")," 耗时 ",Time.get_ticks_msec()-now," ms，结束时引擎静态内存 ",used," 字节")
		if not clean:break
	OS.remove_logger(monitor)
	failures.append_array(monitor.notes())
	if completed==0:failures.append("无成功分项")
	print("40 合计 ",Time.get_ticks_msec()-started," ms，引擎静态内存峰值 ",OS.get_static_memory_peak_usage()," 字节。无窗口耗时不代表实绘帧率。")
	print("40 验收缺陷 ",failures)
	if failures.is_empty():print("40_BLUECLOTH_VERIFY_OK" if completed==PACKS.size() else "40_BLUECLOTH_PART_OK "+only)
	quit(0 if failures.is_empty() else 1)
