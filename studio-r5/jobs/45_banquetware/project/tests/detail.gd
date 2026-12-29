extends SceneTree
## 只用演示层收到的操作验证循灯、菜单、跨页和主动折返。此项一律不参与里程统计。
const Guided=preload("45_guided.gd")
var deadline:=0

func _initialize():
	deadline=Time.get_ticks_msec()+248000
	call_deferred("run")

func _process(_delta:float)->bool:
	if Time.get_ticks_msec()>deadline:
		print("45_DETAIL_FAIL | 超时")
		quit(2)
	return false

func run():
	var script:Script=Guided
	if DisplayServer.get_name()!="headless" or not script.can_instantiate():
		quit(2)
		return
	root.size=Vector2i(1280,720)
	var test=Guided.new(self)
	var ok:bool=await test.prove()
	test.keys_used()
	print("45_DETAIL_OK" if ok else "45_DETAIL_FAIL"," | ",test.checks," 项 | ",test.errors)
	quit(0 if ok else 1)
