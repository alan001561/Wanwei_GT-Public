extends SceneTree
## 加载真实天气模块，复刻宿主切档、换天气和视角变化三处调用顺序。
const SkyScript=preload("res://districts/glass_tide/modules/14_skyline/module.gd")
const Fixed=true
class Host extends Node3D:
	enum {WALK, SAIL, VIEW}
	var mode:=WALK
	var low:=false
	var sky:Node
	const LIGHT:=[0.0,0.4,1.0,0.12,0.22]
	const WEATHER:=["clear_day","sunset","night_sailing","dawn_fog","local_shower"]
	func level(reduced:bool) -> void:
		low=reduced
		sky.set_low_detail(low)
		if Fixed:_sync_view_shadows()
	func place(kind:int) -> void:
		mode=kind
		if Fixed:_sync_view_shadows()
	func apply_sky(index:int) -> void:
		sky.set_preset(WEATHER[index])
		sky.set_night(LIGHT[index])
		_sync_view_shadows()
	func _sync_view_shadows() -> void:
		var limit := 650.0 if mode == VIEW else 185.0
		if is_instance_valid(sky) and sky.has_method("set_view_shadow_limit"):
			sky.call("set_view_shadow_limit", limit)
		else:
			$Sun.directional_shadow_max_distance = 72.0 if low else limit
var failures:=0
var checks:=0
var examples:Array=[]
func _initialize() -> void:call_deferred("test")
func record(measured:float,want:float,label:String) -> void:
	checks+=1
	if absf(measured-want)>.01:
		failures+=1
		if examples.size()<4:examples.append([label,measured,want])
func test() -> void:
	var game:=Host.new()
	root.add_child(game)
	var sun:=DirectionalLight3D.new()
	sun.name="Sun"
	game.add_child(sun)
	var sky:=SkyScript.new()
	game.sky=sky
	var world:=WorldEnvironment.new()
	world.environment=Environment.new()
	world.environment.background_mode=Environment.BG_COLOR
	game.add_child(world)
	sky.bind_environment(world,sun)
	record(sun.directional_shadow_max_distance,188.,"standalone")
	for mode in 3:
		for reduced in [false,true]:
			var limit:=72. if reduced else (650. if mode==2 else 185.)
			for k in 5:
				game.place(mode)
				game.level(not reduced)
				game.level(reduced)
				game.apply_sky(k)
				record(sun.directional_shadow_max_distance,limit,"L-N")
				game.level(not reduced)
				game.apply_sky(k)
				game.level(reduced)
				record(sun.directional_shadow_max_distance,limit,"N-L")
				sky.set_focus(Vector3(-62,2.43,64.82))
				sky.set_focus(Vector3(3000,2.43,700))
				record(sun.directional_shadow_max_distance,limit,"focus")
				game.place((mode+1)%3)
				game.place(mode)
				record(sun.directional_shadow_max_distance,limit,"return")
	if Fixed:
		sky.set_view_shadow_limit(NAN)
		sky.set_view_shadow_limit(-100.)
		record(sun.directional_shadow_max_distance,72.,"invalid")
		sky.bind_environment(null,null)
		game.level(false)
		sky.bind_environment(world,sun)
		record(sun.directional_shadow_max_distance,188.,"rebound")
	print("SHADOW_RESULT ",JSON.stringify({"fixed":Fixed,"checks":checks,"mismatches":failures,"examples":examples}))
	var ok:=failures==0 if Fixed else failures>0
	sky.free()
	game.free()
	print("SHADOW_PASS" if ok else "SHADOW_FAIL")
	quit(0 if ok else 1)
