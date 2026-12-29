extends "res://tests/36_long.gd"

## 保留初始委托阶段，按实际通行线走七屋、半月扇面、桥上下和两处终点。
## 走路用演示运动体，读物统一走 Input.parse_input_event 的 F 键。
const DEMO:=preload("res://demo/36_guest.tscn")
var demo
var readback:={}
var pressed:=0

func tap(code: Key) -> void:
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=code
		e.physical_keycode=code
		e.pressed=down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		pressed+=1

func examine() -> void:
	var p: Vector3=actor.global_position
	var note: Dictionary=area.prompt(p,true)
	if note.is_empty() or note.id in readback:return
	check(not area.blocked(p),"读物脚下可站 "+note.id)
	var count: int=area.notes.size()
	tap(KEY_F)
	check(note.id in area.notes and area.notes.size()==count+1,"F 细看 "+note.id)
	tap(KEY_F)
	check(area.notes.size()==count+1,"重复阅读 "+note.id)
	check(demo.hud.line==area._stories[note.id].text,"手记内容 "+note.id)
	var expected: Dictionary={"h_account":"beads","h_salt":"pour","h_reed":"bamboo","h_oar":"rowlock"}
	var key: String=note.id.trim_prefix("36_slatequay_")
	if expected.has(key):check(demo.audio.last_tap==expected[key],"手记声音 "+note.id)
	readback[note.id]=[p.x,p.y,p.z]
	print("读到 ",note.id," ",note.label," 岛内 ",p," 距离 %.3f 米"%actor.odometer)

func footfall(_p:Vector3,_side:int,_kind:String,_wet:float,_angle:float) -> void:
	examine()

func detour(points: Array) -> bool:
	for q in points:
		if not steer(q,true):return false
		examine()
	return true

func _run() -> void:
	demo=DEMO.instantiate()
	demo.set_meta("_36_isolated",true)
	root.add_child(demo)
	area=demo.area
	actor=demo.avatar
	await physics_frame
	await physics_frame
	if not demo.test_driver or not demo.files.folder.contains("test36_input_"):
		print("测试槽未隔离")
		quit(1)
		return
	actor.foot.connect(footfall)
	var pier=area._points.quay
	var okay:=walk(["home","oar","home","quay"])
	if okay:
		label="月埠扇面"
		var side:=[Vector3(0,-3.2,-27.65),Vector3(-5.1,-3.2,-27.65),Vector3(-5.1,-3.2,-24.5),Vector3(-10.5,-3.2,-24.5)]
		okay=detour(side)
		side.reverse()
		side.append(pier)
		okay=okay and detour(side)
	if okay:
		okay=walk(["quay","alley","salt","alley","account","alley","split","reed","split","rise","lamp","rise",
			"rainhall","split","rise","landing","steam","landing","share","landing","fork_e","D36_37"])
	if okay:
		label="东口石记"
		okay=detour([Vector3(2026,-72,734.4),area._points.D36_37]) and walk(["D36_37","fork_e","fork_s","D36_41"])
	if okay:
		label="南口石记"
		okay=detour([Vector3(478.4,-60,2026),area._points.D36_41]) and walk(["D36_41","fork_s","pier","under","tow","quay","home","pier","home","back"])
	check(okay,"读物路程走完")
	for row in area.layout.story:
		check(readback.has(row.id),"漏读 "+row.id)
	check(area.stage==0,"游历不强制接取")
	if okay:
		tap(KEY_F5)
		check(demo.files.generation==1,"手记归档")
		var saved: Array=area.notes.duplicate()
		area.notes.clear()
		tap(KEY_F9)
		check(area.notes==saved,"手记重读")
		check(area.stage==0,"重读时仍未接取")
		tap(KEY_E)
		check(demo.mode=="rest" and demo.rest_saved,"无委托也可结束本地旅程")
	print("独立游历 %.3f 米，实读 %d/%d，真实输入事件注入 %d，委托阶段 %d，异常 %d"%[
		actor.odometer,readback.size(),area.layout.story.size(),pressed,area.stage,failures])
	actor.foot.disconnect(footfall)
	await demo.audio.drain()
	demo.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures==0 else 1)
