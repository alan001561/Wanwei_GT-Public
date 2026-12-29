extends SceneTree
## Distinguish CPU time spent changing focus from delayed draw work. This diagnostic
## is not used for benchmark numbers or acceptance. Run on an imported copy.
var main

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	main=load("res://voyage/harbor.tscn").instantiate()
	main.save_path="user://journey_test_sample.cfg"
	root.add_child(main)
	for i in 70:
		await RenderingServer.frame_post_draw
	for turn in 2:
		for code in [1,2,3,4,5,6,7,8,0]:
			var p:Vector3=main.VIEWS[code]
			var world=main.island
			var costs:={}
			var start:=Time.get_ticks_usec()
			var before:=start
			main.pos=p
			main.mode=main.VIEW
			main.neighbors.refresh()
			costs.guests=Time.get_ticks_usec()-before
			before=Time.get_ticks_usec()
			world.get_node("StreamLoader").set_focus(p)
			costs.streaming=Time.get_ticks_usec()-before
			before=Time.get_ticks_usec()
			world.coast.set_focus(p)
			costs.shore=Time.get_ticks_usec()-before
			before=Time.get_ticks_usec()
			world._stream_festivals(p)
			costs.fair=Time.get_ticks_usec()-before
			for key in world.MODULE_IDS:
				before=Time.get_ticks_usec()
				world.get_module_by_id(key).set_focus(p)
				var dt:=Time.get_ticks_usec()-before
				if dt>180:
					costs[key]=dt
			before=Time.get_ticks_usec()
			main._update_depth()
			costs.depth=Time.get_ticks_usec()-before
			before=Time.get_ticks_usec()
			main.view(code)
			main._update_camera(1.)
			costs.rest=Time.get_ticks_usec()-before
			var elapsed:=Time.get_ticks_usec()-start
			var worst:=0
			var draw:=0
			for k in 42:
				before=Time.get_ticks_usec()
				await RenderingServer.frame_post_draw
				var duration:=Time.get_ticks_usec()-before
				if duration>worst:
					worst=duration
					draw=k
			print("FOCUS round=",turn," site=",code," cpu_us=",elapsed," worst=",worst," draw=",draw," ",costs)
	main.queue_free()
	await create_timer(.35).timeout
	print("REVIEW PASS focus")
	quit()
