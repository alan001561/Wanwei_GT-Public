extends SceneTree
const District:=preload("res://districts/glass_deep/33_flamehorn/module.tscn")
const Save:=preload("res://districts/glass_deep/33_flamehorn/33_store.gd")
func _initialize():call_deferred("test")
func test():
	var m=District.instantiate();root.add_child(m)
	var s=Save.new(str(Time.get_ticks_usec())+"-"+str(Time.get_unix_time_from_system()))
	assert(not s.read_into(m))
	print(m.anchors().size()," ",m.snapshot())
	for q in [Vector3(1.02,-228,8184.4),Vector3(0,-230,8154),Vector3(-3.437,-228,8189.61),Vector3(-3.437,-228,8189.61)]:
		q.y=m.terrain.sample(q.x,q.z);m.journey.duel.pos=q
		m.play_step(.0166666667,{"use":true});print(q," ",m.poll())
	assert(m.journey.lit and m.journey.result=="meal")
	assert(s.write(m.snapshot()))
	var broken=m.snapshot();broken.erase("lit")
	assert(s.write(broken));var recovered=s.read_into(m);print(s.report);assert(recovered)
	assert(m.journey.lit and m.journey.reward_count()==1)
	m.free();quit(0)

