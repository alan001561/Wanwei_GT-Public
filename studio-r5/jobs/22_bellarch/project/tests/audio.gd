extends SceneTree
const Stage = preload("res://districts/glass_deep/22_bellarch/module.tscn")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var world = Stage.instantiate()
	root.add_child(world)
	world.manual_step = true
	var sound = world.audio
	var ok: bool = sound.sounds.size()==10
	print("22_声样引擎读取 ",Engine.get_version_info().string," 总线 ",AudioServer.bus_count)
	for key in sound.sounds:
		var s: AudioStreamWAV = sound.sounds[key]
		var buf := s.data
		var channels := 2 if s.stereo else 1
		var nt := buf.size()/2/channels
		ok = ok and s.mix_rate==24000 and nt>1024
		if s.loop_mode!=AudioStreamWAV.LOOP_DISABLED:
			ok = ok and s.loop_begin==0 and s.loop_end==nt
		var peak := 0
		var mono_energy := 0.0
		var energy := 0.0
		for j in nt:
			var idx := j*2*channels
			var a := buf.decode_s16(idx)
			var b := buf.decode_s16(idx+2) if channels==2 else a
			energy += .5*(a*a+b*b)
			mono_energy += (a+b)*(a+b)*.25
			peak = maxi(peak,maxi(absi(a),absi(b)))
		print("22_音 ",key," 帧 ",nt," 单声能量比 ",snappedf(mono_energy/energy,.001)," 峰 ",peak," 循环终点 ",s.loop_end)
		ok = ok and energy>0 and mono_energy/energy>.42 and peak<32000
	world.lift.request(2)
	for i in 510:
		await physics_frame
		world.advance(1.0/60)
	var cues: Array = sound.cues
	sound.mute(true)
	ok = ok and cues.has("启程") and cues.has("到站") and sound.muted and sound.beds.size()==3
	print("22_动作顺序 ",cues," 逻辑静音 ",sound.muted," 真听未验")
	sound.mute(false)
	world.free()
	print("22_RESULT ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)
