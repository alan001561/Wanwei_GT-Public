extends SceneTree
const Traverse=preload("45_traverse.gd")
var end_time:=0

func _initialize():
	end_time=Time.get_ticks_msec()+304000
	call_deferred("run")

func _process(_delta:float)->bool:
	if Time.get_ticks_msec()>end_time:
		print("45_WALK_FAIL | 超时")
		quit(2)
	return false

func run():
	var script: Script=Traverse
	if DisplayServer.get_name()!="headless" or not script.can_instantiate():
		quit(2)
		return
	root.size=Vector2i(1280,720)
	var test=Traverse.new(self)
	var ok:bool=await test.prove(true)
	test.keys_used()
	print("45_WALK_OK" if ok else "45_WALK_FAIL"," | ",test.checks," 项 | ",test.errors)
	quit(0 if ok else 1)
