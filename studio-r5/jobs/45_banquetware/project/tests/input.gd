extends SceneTree
const Courses=preload("45_courses_test.gd")
var end_time:=0

func _initialize():
	end_time=Time.get_ticks_msec()+214000
	call_deferred("run")

func _process(_delta:float)->bool:
	if Time.get_ticks_msec()>end_time:
		print("45_INPUT_FAIL | 超时")
		quit(2)
	return false

func run():
	var script: Script=Courses
	if DisplayServer.get_name()!="headless" or not script.can_instantiate():
		quit(2)
		return
	root.size=Vector2i(1280,720)
	var test=Courses.new(self)
	var ok:bool=await test.prove()
	test.keys_used()
	print("45_INPUT_OK" if ok else "45_INPUT_FAIL"," | ",test.checks," 项 | ",test.errors)
	quit(0 if ok else 1)
