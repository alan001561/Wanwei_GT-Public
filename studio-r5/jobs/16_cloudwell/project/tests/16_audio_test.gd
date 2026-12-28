extends SceneTree

const Sound = preload("res://districts/glass_deep/16_cloudwell/16_sound.gd")
const Plan = preload("res://districts/glass_deep/16_cloudwell/16_plan.gd")
var fails := 0
func require(ok: bool, text: String) -> void:
	if not ok:
		fails+=1
		printerr("音频异常 · ",text)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var sound := Sound.new()
	root.add_child(sound)
	sound.construct()
	for id in sound.bank:
		var clip: AudioStreamWAV = sound.bank[id]
		var bytes := clip.data
		var samples := PackedInt32Array()
		samples.resize(bytes.size()/2)
		for i in samples.size():
			samples[i] = bytes.decode_s16(2*i)
		var peak := 0
		var rms := 0.0
		var variation := 0.0
		for i in samples.size():
			peak=maxi(peak,absi(samples[i]))
			rms+=float(samples[i])*samples[i]
			if i>0:
				var dx: float = samples[i]-samples[i-1]
				variation+=dx*dx
		var seam := absf(samples[0]-samples[-1])/sqrt(variation/samples.size())
		require(not clip.stereo and clip.mix_rate==24000 and peak<31000 and peak>3800,id)
		if clip.loop_mode!=AudioStreamWAV.LOOP_DISABLED:
			require(clip.loop_end==samples.size() and seam<3.2,id+" 循环接点")
		print(id," · %d 样本，峰值 %.3f，均方根 %.4f，接缝/典型差 %.3f"%[samples.size(),peak/32768.0,sqrt(rms/samples.size())/32768.0,seam])
	sound.mixing=true
	sound.update_flow(0)
	await create_timer(.13).timeout
	require(sound.loopers.leak.playing and not sound.loopers.mill.playing,"断槽声")
	sound.update_flow(2)
	sound.event("harvest",Plan.SPAWN)
	await create_timer(.08).timeout
	require(not sound.loopers.leak.playing and sound.loopers.mill.playing and sound.loopers.fall_1.playing and not sound.loopers.fall_2.playing,"二级")
	require(sound.actors[0].playing,"割谷声音")
	sound.muted=true
	sound.apply_mix()
	for list in sound.tracks.values():
		for pair in list:
			require(pair[0].volume_db<=-79.9,"静音")
	sound.halt()
	await create_timer(.19).timeout
	sound.queue_free()
	await create_timer(.14).timeout
	print("无窗口虚拟音频驱动 · 循环、动作、静音与释放，失败 ",fails,"。未验扬声器听感。")
	quit(0 if fails==0 else 1)
