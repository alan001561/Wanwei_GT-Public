extends SceneTree

const Score=preload("res://districts/glass_deep/42_inkreef/42_score.gd")
const Sound=preload("res://demo/42_sound.gd")
var issues:=[]

func _initialize() -> void:
	call_deferred("test_sound")

func check(valid:bool,key:String,condition:String) -> void:
	if not valid: issues.append([key,condition])

func test_sound() -> void:
	var mixer:=Sound.new()
	root.add_child(mixer)
	var digests:={}
	var n_bytes:=0
	for code in Score.NAMES:
		var wav:AudioStreamWAV=mixer.library[code]
		var data:=wav.data
		var n:=data.size()/2
		n_bytes+=data.size()
		var context:=HashingContext.new()
		context.start(HashingContext.HASH_SHA256)
		context.update(data)
		var digest:=context.finish().hex_encode()
		check(not digests.has(digest),code,"样本重复")
		digests[digest]=code
		var maximum:=0
		var dc:=0.
		var sum:=0.
		for i in n:
			var value:=data.decode_s16(i*2)
			maximum=maxi(maximum,absi(value))
			dc+=value
			sum+=float(value)*value
		dc/=32768.*n
		var rms:=sqrt(sum/n)/32768.
		var looped:bool=code in Score.LOOPED
		check(wav.mix_rate==Score.RATE and not wav.stereo and wav.format==AudioStreamWAV.FORMAT_16_BITS,code,"编码或单声道")
		check(absf(dc)<.002 and maximum<24500 and rms>.007,code,"直流、峰值或能量")
		check(data.decode_s16(0)==0 and data.decode_s16(data.size()-2)==0,code,"首尾过零")
		check(wav.loop_mode==(AudioStreamWAV.LOOP_FORWARD if looped else AudioStreamWAV.LOOP_DISABLED),code,"循环模式")
		if looped:
			check(wav.loop_begin==0 and wav.loop_end==n,code,"循环边界")
			check(absi(data.decode_s16(2)-data.decode_s16(data.size()-4))<2,code,"首尾斜率")
		var playback:=wav.instantiate_playback()
		playback.start()
		check(playback.is_playing(),code,"未启动")
		var decoded:=0
		var moved:=false
		var same:=true
		var goal:=n+(8192 if looped else 0)
		while decoded<goal:
			var mix:=playback.mix_audio(1.,mini(4096,goal-decoded))
			if mix.is_empty(): break
			decoded+=mix.size()
			for pair:Vector2 in mix:
				if absf(pair.x)>.0002: moved=true
				if absf(pair.x-pair.y)>.00001: same=false
		check(moved and same,code,"未收到可用双声道同相信号")
		if looped: check(playback.is_playing() and decoded>=goal,code,"回绕播放")
		playback.stop()
		print("42 采样　",JSON.stringify({"id":code,"title":Score.NAMES[code],"sha256":digest,"rate":wav.mix_rate,"samples":n,"peak":maximum,"rms":snappedf(rms,.00001),"bias":snappedf(dc,.000001),"loop":looped,"mixed_frames":decoded}))
	var groups:={}
	for t in mixer.tracks.values(): groups[t.group]=true
	check(groups.size()==3 and mixer.tracks.size()==10,"混音","分路")
	for track in mixer.tracks.values(): track.now=.12
	mixer.cue("served")
	mixer.toggle()
	mixer.cue("shell")
	for t in mixer.tracks.values(): check(t.player.volume_db< -79.9 and t.gain==0.,"混音","静音")
	mixer.toggle()
	mixer.level("environment",0.)
	for t in mixer.tracks.values():
		check((t.gain==0.)==(t.group=="environment"),"混音","分路增益隔离")
	check(mixer.counts.has("served") and mixer.counts.has("shell"),"混音","动作调度")
	print("42 音频汇总　",JSON.stringify({"clips":digests.size(),"groups":groups.keys(),"bytes":n_bytes,"issues":issues,"driver":"无窗口，离线 PCM 和 Godot 播放器解码"}))
	mixer.queue_free()
	await process_frame
	await process_frame
	quit(0 if issues.is_empty() else 1)
