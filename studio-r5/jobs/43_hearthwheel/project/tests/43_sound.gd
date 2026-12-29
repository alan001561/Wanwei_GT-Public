extends "res://tests/43_walk.gd"

const Timbres := preload("res://districts/glass_deep/43_hearthwheel/43_timbres.gd")
var captures := []

func _waveforms() -> void:
	var bank: Dictionary = guest.mill.sound.bank
	want(bank.size()==19,"六个循环及十三组短音")
	var seen := {}
	for key in bank:
		var wav: AudioStreamWAV = bank[key]
		var data: PackedByteArray = wav.data
		var stamp := HashingContext.new()
		stamp.start(HashingContext.HASH_SHA256)
		stamp.update(data)
		var fingerprint := stamp.finish().hex_encode()
		want(not seen.has(fingerprint),key+" 波形重复")
		seen[fingerprint] = true
		var peak := 0
		var energy := 0.0
		var average := 0.0
		var n := data.size()>>1
		for i in n:
			var sample := data.decode_s16(i*2)
			peak = maxi(peak,absi(sample))
			energy += float(sample)*sample
			average += sample
		var rms := sqrt(energy/n)/32768.0
		var join := absi(data.decode_s16(0)-data.decode_s16(data.size()-2))
		want(wav.mix_rate==22050 and not wav.stereo and wav.format==AudioStreamWAV.FORMAT_16_BITS,key+" 单声道")
		want(peak<30000 and rms>.008 and absf(average/n)<60.0,key+" 动态范围、直流")
		if key in Timbres.LOOPS:
			want(wav.loop_mode==AudioStreamWAV.LOOP_FORWARD and wav.loop_begin==0 and wav.loop_end==n and join<200,key+" 回环")
		else:
			want(wav.loop_mode==AudioStreamWAV.LOOP_DISABLED and join==0,key+" 瞬态尾部")
		print("43 声源  %s  样点 %d  峰值 %d  均方根 %.5f  首尾差 %d  波形 %s" % [key,n,peak,rms,join,fingerprint.left(12)])

func _install() -> void:
	for group in guest.mill.sound.BUSES:
		var index := AudioServer.get_bus_index(group)
		if not want(index>0,"独立演示总线 "+group):
			return
		var tapper := AudioEffectCapture.new()
		tapper.buffer_length = .72
		AudioServer.add_bus_effect(index,tapper)
		captures.append([index,tapper])

func _levels(stage: String,audible: Array) -> void:
	for row in captures:
		row[1].clear_buffer()
	await create_timer(.27).timeout
	for i in captures.size():
		var tapper: AudioEffectCapture = captures[i][1]
		var values := tapper.get_buffer(tapper.get_frames_available())
		var peak := 0.0
		var mono := 0.0
		var energy := 0.0
		for pair in values:
			peak = maxf(peak,maxf(absf(pair.x),absf(pair.y)))
			mono += pow((pair.x+pair.y)*.5,2)
			energy += pair.length_squared()*.5
		var ratio := sqrt(mono/maxf(energy,.00000001))
		want(values.size()>1000 and peak<1.0,"总线回读或削波 "+stage+str(i))
		if audible[i]:
			want(peak>.0001 and ratio>.55,stage+" 没有波形或单声道抵消 "+str(i))
		else:
			want(peak<.0001,stage+" 有残音 "+str(i))
		print("43 混音  %s  %s  帧 %d  峰值 %.6f  合单保留 %.4f" % [stage,guest.mill.sound.BUSES[i],values.size(),peak,ratio])

func _run() -> void:
	if not await boot():
		quit(1)
		return
	var field := guest.mill.sound
	if not field.render_audio:
		printerr("声测须追加 -- --mix43")
		quit(1)
		return
	_waveforms()
	_install()
	if not bad:
		print("43 声测  无窗口总线回读  混音采样率 ",AudioServer.get_mix_rate())
		await walk(O+Vector3(-3.1,0,-6.75))
		tap(KEY_E)
		want(field.count.gate==1 and field.count.stone>2 and guest.mill.snapshot().sluice,"抬闸、石面脚步")
		await _levels("抬闸",[true,true,true])
		var opening := Time.get_ticks_msec()
		while field.count.strike<1 and Time.get_ticks_msec()-opening<5100:
			await physics_frame
		print("43 首击  自首次混音采样后 ",Time.get_ticks_msec()-opening," 毫秒  水声 ",field.beds.water[0].playing,"  杵 ",field.count.strike,"  齿 ",field.count.click)
		want(field.beds.water[0].playing and field.count.strike>0 and field.count.click>0,"水流、舂击与轮齿")
		field.set_mix(2,0.0)
		field.play("bell",foot+Vector3.UP,-7.0)
		# 播放器有短淡出和混音块尾音，先排空已提交的样点，再取静音窗口。
		await create_timer(.18).timeout
		await _levels("关乐",[true,true,false])
		field.set_mix(2,1.0)
		tap(KEY_V)
		await create_timer(.16).timeout
		var saved := field.count.duplicate()
		field.play("note",foot,-7.0)
		want(field.muted and saved==field.count,"静音不触发动作声音")
		await _levels("静音",[false,false,false])
		tap(KEY_V)
		tap(KEY_E)
		want(not field.muted and field.count.gate==2,"开声并关闸")
		guest.mill.kitchen.tick(1.97)
		await create_timer(.16).timeout
		want(not field.beds.water[0].playing and field.beds.grist[0].playing,"停闸后磨声滞后")
		guest.mill.kitchen.tick(24)
		await create_timer(.17).timeout
		want(not field.beds.grist[0].playing,"水磨声完全停止")
		var stopped := field.count.duplicate()
		await create_timer(.19).timeout
		want(field.count.click==stopped.click and field.count.strike==stopped.strike,"停转后不再击响")
		for key in ["note","steam","wood","done","share","bowl","deck","home"]:
			field.play(key,foot,-13.0)
			want(field.last_key==key and field.place[key]==foot,"原位发声 "+key)
	field.silence(true)
	await create_timer(.19).timeout
	for row in captures:
		AudioServer.remove_bus_effect(row[0],AudioServer.get_bus_effect_count(row[0])-1)
	captures.clear()
	guest.queue_free()
	await create_timer(.19).timeout
	print("43 声测完成  断言 ",checks,"  失败 ",bad,"  仅无窗口信号与本地混音，外放未测")
	quit(1 if bad else 0)
