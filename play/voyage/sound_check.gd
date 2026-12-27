extends SceneTree
## --headless --max-fps 120 --script res://voyage/sound_check.gd [-- 新录音目录]
## 用真实混音帧计时。录音为立体声 IEEE float WAV，保留超出满幅的原始峰值。

const Score := preload("res://voyage/score.gd")
const LAYERS := [&"Ambience", &"Music", &"SFX"]
var score := Score.new()
var taps := {}
var output := ""
var rate := 0
var failures := 0
var highest := 0.0


func _initialize() -> void:
	run.call_deferred()


func expect(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func write_wav(label: String, samples: PackedVector2Array) -> void:
	var file := FileAccess.open(output.path_join(label + ".wav"), FileAccess.WRITE)
	if not file:
		expect(false, "Cannot write " + label)
		return
	var data := samples.to_byte_array()
	file.store_buffer("RIFF".to_ascii_buffer())
	file.store_32(36 + data.size())
	file.store_buffer("WAVEfmt ".to_ascii_buffer())
	file.store_32(16)
	file.store_16(3)
	file.store_16(2)
	file.store_32(rate)
	file.store_32(rate * 8)
	file.store_16(8)
	file.store_16(32)
	file.store_buffer("data".to_ascii_buffer())
	file.store_32(data.size())
	expect(file.store_buffer(data), "Incomplete WAV " + label)
	file.close()


func capture(label: String, seconds: float, action := Callable()) -> Dictionary:
	# 同一个混音块的四路必须一起清空。锁外逐路清空会偶尔差一个 512 帧块。
	AudioServer.lock()
	for tap in taps.values():
		tap.clear_buffer()
	AudioServer.unlock()
	if action.is_valid():
		action.call()
	var count := roundi(seconds * rate)
	var deadline := Time.get_ticks_msec() + 5000 + roundi(seconds * 1000)
	while taps[&"Master"].get_frames_available() < count:
		if Time.get_ticks_msec() >= deadline:
			expect(false, "Mixer timeout " + label)
			quit(1)
			return {}
		await process_frame
	var audio := {}
	var levels := {}
	var expected := PackedVector2Array()
	expected.resize(count)
	for layer in taps:
		var tap: AudioEffectCapture = taps[layer]
		var frames := tap.get_buffer(count)
		expect(frames.size() == count and tap.get_discarded_frames() == 0, "Lost frames " + layer)
		audio[layer] = frames
		var peak := 0.0
		var power := 0.0
		for pair in frames:
			peak = maxf(peak, maxf(absf(pair.x), absf(pair.y)))
			power += pair.length_squared()
		levels[layer] = snappedf(linear_to_db(maxf(.0000001, sqrt(power / (count * 2)))), .01)
		expect(is_finite(power), "Non-finite audio " + label)
		if layer == &"Master":
			highest = maxf(highest, peak)
			expect(peak < .9, "Mix too hot " + label)
		else:
			var slot := AudioServer.get_bus_index(layer)
			if not AudioServer.is_bus_mute(slot):
				var gain := db_to_linear(AudioServer.get_bus_volume_db(slot))
				for i in frames.size():
					expected[i] += frames[i] * gain
		if output:
			write_wav(label + "-" + layer, frames)
	var residual := 0.0
	for i in audio.Master.size():
		residual = maxf(residual, expected[i].distance_to(audio.Master[i]))
	expect(residual < .00001, "Misaligned or leaking audio " + label + " residual=" + str(residual))
	print("AUDIO ", label, " rms_dbfs=", levels)
	return audio


func power_of(frames: PackedVector2Array) -> float:
	var energy := 0.0
	for pair in frames:
		energy += pair.length_squared()
	return energy / maxf(1, frames.size() * 2)


func check_faders() -> void:
	expect(not score.set_layer_gain_db(&"Master", -8.0), "Master must stay untouched")
	expect(not score.set_layer_gain_db(&"Music", NAN), "Invalid gain")
	expect(not score.set_layer_muted(&"missing", true), "Unknown bus")
	score.set_context(1, 24.0, 4)
	await create_timer(.75).timeout
	for i in LAYERS.size():
		var name: StringName = LAYERS[i]
		var gain := -6.0 - i * 3.0
		for layer in LAYERS:
			expect(score.set_layer_muted(layer, layer != name), "Mute " + layer)
		expect(score.set_layer_gain_db(name, gain), "Gain " + name)
		await create_timer(.25).timeout
		var audio := await capture("solo_" + name, .5)
		var input := power_of(audio[name])
		var master := power_of(audio[&"Master"])
		expect(input > 1e-7 and master > 1e-9, "Silent layer " + name)
		var measured := linear_to_db(sqrt(master / maxf(input, 1e-12)))
		print("GAIN ", name, " target=", gain, " measured=", measured)
		expect(absf(measured - gain) < .1, "Unexpected gain " + name)
		score.set_layer_gain_db(name, 0.0)
	for layer in LAYERS:
		score.set_layer_muted(layer, true)
	await create_timer(.25).timeout
	var muted := await capture("mute", .32)
	expect(power_of(muted[&"Master"]) < 1e-12, "Bleed when muted")
	for layer in LAYERS:
		score.set_layer_muted(layer, false)


func scene_mix(label: String, mode: int, speed: float, weather: int, shelter := 0.0) -> Dictionary:
	expect(score.set_context(mode, speed, weather, shelter), "Context " + label)
	await create_timer(1.15).timeout
	# 风浪会自行起伏。对照时从相同的乐句与潮汐相位开始。
	for player in score.get_children():
		if player.stream is AudioStreamWAV and player.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD:
			player.play(0.0)
	await create_timer(.24).timeout
	return await capture(label, .96)


func check_contexts() -> void:
	expect(not score.set_context(12, 1.0, 0) and not score.set_context(1, NAN, 4), "Invalid mode or speed")
	expect(not score.set_context(0, 0.0, 5), "Invalid sky")
	var walk := await scene_mix("walk", 0, 0.0, 0)
	var inn := await scene_mix("inn", 0, 0.0, 0, 1.0)
	var view := await scene_mix("view", 2, 30.0, 0)
	expect(power_of(inn.Ambience) < .4 * power_of(walk.Ambience), "Shelter attenuation")
	expect(power_of(view.Music) > power_of(walk.Music), "View music")
	expect(power_of(view.SFX) < 1e-9, "No wake in view")
	var still := await scene_mix("moored", 1, 0.0, 0)
	var slow := await scene_mix("slow", 1, 5.0, 0)
	var fast := await scene_mix("fast", 1, 30.0, 0)
	var reverse := await scene_mix("reverse", 1, -30.0, 0)
	expect(power_of(still.SFX) < 1e-9, "No stationary wake")
	expect(power_of(slow.SFX) > 1e-6 and power_of(fast.SFX) > 5 * power_of(slow.SFX), "Speed response")
	expect(power_of(reverse.SFX) > .5 * power_of(fast.SFX), "Reverse wake")
	await scene_mix("sunset", 0, 0.0, 1)
	var night := await scene_mix("night", 0, 0.0, 2)
	await scene_mix("fog", 0, 0.0, 3)
	var rain := await scene_mix("rain", 0, 0.0, 4)
	expect(power_of(night.Ambience) < .8 * power_of(walk.Ambience), "Quieter night")
	expect(power_of(rain.Ambience) > power_of(night.Ambience), "Rain feedback")


func check_chime(label: String, strong: bool) -> float:
	var take := await capture(label, .65, score.cue.bind(strong))
	var first: int = take.SFX.size()
	var last := 0
	for i in take.SFX.size():
		if absf(take.SFX[i].x) > .001:
			first = mini(first, i)
			last = i
	var length := (last - first + 1) * 1000.0 / rate
	print("CUE ", label, " audible_ms=", length)
	expect(length > (180 if strong else 55) and length < (315 if strong else 130), "Cue length " + label)
	return power_of(take.SFX)


func repeated_input() -> void:
	for i in 24:
		score.foot("water")
		score.cue(true)
		score.cue()


func new_phrase(with_cue: bool) -> void:
	for player in score.get_children():
		if player.bus == &"Music":
			player.play(0.0)
	if with_cue:
		score.cue(true)


func check_ducking() -> void:
	score.set_layer_muted(&"SFX", true)
	var silent := await capture("muted_cue", 1.0, new_phrase.bind(true))
	expect(power_of(silent.SFX) < 1e-9, "Muted cue still plays")
	score.set_layer_muted(&"SFX", false)
	var strong := await capture("duck", 1.0, new_phrase.bind(true))
	var start := roundi(rate * .11)
	var end := roundi(rate * .24)
	var a := power_of(silent.Music.slice(start, end))
	var b := power_of(strong.Music.slice(start, end))
	print("DUCK measured_db=", linear_to_db(sqrt(b / maxf(a, 1e-12))))
	expect(a > 1e-6 and b < a * .8, "No music duck")
	expect(power_of(strong.Music.slice(roundi(.8 * rate))) > 1e-6, "Music did not resume")


func check_actions() -> void:
	await scene_mix("clear_again", 0, 0.0, 0)
	await check_chime("tap", false)
	var normal := await check_chime("pair", true)
	score.set_phone_mix(true)
	score.set_phone_mix(true)
	var mobile := await check_chime("phone_pair", true)
	expect(mobile > normal * 1.2 and mobile < normal * 3.0, "Phone EQ missing or stacked")
	score.set_phone_mix(false)
	await check_ducking()
	for phone in [false, true]:
		score.set_phone_mix(phone)
		for kind in ["wood", "hard", "water"]:
			for variant in ["", "_alt"]:
				var label: String = ("phone_" if phone else "") + kind + variant
				var take := await capture(label, .85, score.foot.bind(kind))
				expect(power_of(take.SFX) > 1e-7, "Missing " + label)
				if kind == "water":
					expect(power_of(take.SFX.slice(0, roundi(.24 * rate))) > 1e-5, "Late splash")
					expect(power_of(take.SFX.slice(roundi(.65 * rate))) < 1e-9, "Splash tail")
		await scene_mix("phone" if phone else "desktop", 1, 30.0, 4)
		var before := score.index
		await capture("phone_burst" if phone else "burst", 1.7, repeated_input)
		expect(score.index == (before + 1) % score.voices.size(), "Step burst limit")
		if not phone:
			await scene_mix("reset_walk", 0, 0.0, 0)


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		output = args[0]
		if not output.is_absolute_path() or DirAccess.dir_exists_absolute(output) or \
				DirAccess.make_dir_recursive_absolute(output) != OK:
			printerr("Use a new absolute output directory")
			quit(1)
			return
	rate = roundi(AudioServer.get_mix_rate())
	print("SOUND driver=", AudioServer.get_driver_name(), " rate=", rate)
	root.add_child(score)
	score.set_phone_mix(false)
	for layer in [&"Master", &"Ambience", &"Music", &"SFX"]:
		var slot := AudioServer.get_bus_index(layer)
		if slot < 0:
			printerr("Missing bus ", layer)
			quit(1)
			return
		if slot != 0:
			expect(AudioServer.get_bus_send(slot) == &"Master", "Incorrect send " + layer)
		var tap := AudioEffectCapture.new()
		tap.buffer_length = 6.0
		AudioServer.add_bus_effect(slot, tap)
		taps[layer] = tap
	await check_faders()
	await check_contexts()
	await check_actions()
	score.queue_free()
	await create_timer(.18).timeout
	for layer in taps:
		var slot := AudioServer.get_bus_index(layer)
		for i in AudioServer.get_bus_effect_count(slot):
			if AudioServer.get_bus_effect(slot, i) == taps[layer]:
				AudioServer.remove_bus_effect(slot, i)
				break
		expect(AudioServer.get_bus_effect_count(slot) == 0, "Leaked effect " + layer)
	taps.clear()
	await create_timer(.12).timeout
	print("SOUND ", "PASS" if failures == 0 else "FAIL", " failures=", failures, " peak=", highest)
	quit(0 if failures == 0 else 1)
