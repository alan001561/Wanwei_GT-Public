extends SceneTree

## 不启用实体声卡。波形、播放器、静音与恢复分开验证，实听由总控安排。
const Entry:=preload("res://demo/44_guest.tscn")
const Music:=preload("res://districts/glass_deep/44_mirrorcourt/44_sound.gd")
var errors:=0
var checks:=0
var duration:=0.0
var clip_hashes:Dictionary={}

func _initialize() -> void:
	call_deferred("_run")

func verify(flag:bool,reason:String) -> void:
	checks+=1
	if flag:return
	errors+=1
	printerr("44 声音失败 ",reason)

func key(k:int) -> void:
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=k as Key
		e.pressed=down
		Input.parse_input_event(e)
		Input.flush_buffered_events()

func pcm(id:String,wav:AudioStreamWAV) -> void:
	var data:=wav.data
	var hash44:=HashingContext.new()
	hash44.start(HashingContext.HASH_SHA256)
	hash44.update(data)
	var digest:=hash44.finish().hex_encode()
	verify(not clip_hashes.has(digest),"重复的音频缓冲 "+id)
	clip_hashes[digest]=id
	var samples:=data.size()>>1
	var peak:=0.0
	var power:=0.0
	var bias:=0.0
	var diff:=0.0
	var prev:=0.0
	for i in samples:
		var y:=data.decode_s16(i*2)/32768.0
		peak=maxf(peak,absf(y))
		bias+=y
		power+=y*y
		diff=maxf(diff,absf(y-prev))
		prev=y
	var rms:=sqrt(power/samples)
	verify(not wav.stereo and wav.mix_rate==Music.RATE and wav.format==AudioStreamWAV.FORMAT_16_BITS,id+" PCM 声道或位深")
	verify(peak>.37 and peak<.65 and rms>.009 and rms<.31,id+" 峰值或均方根")
	verify(absf(bias/samples)<.0032,id+" 直流")
	verify(data.decode_s16(0)==0 and data.decode_s16(data.size()-2)==0,id+" 首尾接点")
	if id in ["rain","score","stream"]:
		verify(wav.loop_mode==AudioStreamWAV.LOOP_FORWARD and wav.loop_begin==0 and wav.loop_end==samples,id+" 缺循环点")
		verify(abs(data.decode_s16(2)-data.decode_s16(data.size()-4))<10,id+" 循环斜率")
	else:verify(wav.loop_mode==AudioStreamWAV.LOOP_DISABLED,id+" 短音循环")
	duration+=wav.get_length()
	print("原声 ",id,"  秒 %.3f 峰值 %.4f RMS %.4f 直流 %.6f 邻差最大 %.4f"%[wav.get_length(),peak,rms,bias/samples,diff])

func _run() -> void:
	var demo=Entry.instantiate()
	root.add_child(demo)
	var sound:Music=demo.court.sound
	await physics_frame
	verify(Music.clips.size()==16,"短音与循环数量")
	for id in Music.clips:pcm(id,Music.clips[id])
	print("音频驱动 ",AudioServer.get_driver_name(),"  路由 ",sound.groups,"  合成总秒 %.2f"%duration,"  PCM 摘要去重 ",clip_hashes.size())
	verify(AudioServer.get_driver_name()=="Dummy","无窗口测试需隔离音频")
	sound.start_mix()
	await create_timer(.145).timeout
	for id in ["stream","score","rain"]:
		verify(sound.nodes[id].playing and sound.nodes[id].get_playback_position()>0.0,"未推进 "+id)
	for j in 3:
		key(KEY_1+j)
		verify(sound.levels[j]==1,"轻声 "+str(j))
		key(KEY_1+j)
		verify(sound.levels[j]==2,"分路静音 "+str(j))
		for id in sound.groups:
			if sound.groups[id]==j:verify(sound.nodes[id].volume_db<=-99,"分路静音残留 "+id)
		key(KEY_1+j)
		verify(sound.levels[j]==0,"分路重开 "+str(j))
	key(KEY_4)
	for id in sound.nodes:
		if sound.nodes[id] is AudioStreamPlayer3D:verify(sound.nodes[id].panning_strength==0,"居中 "+id)
	key(KEY_4)
	key(KEY_R)
	await create_timer(.25).timeout
	verify(sound.factors.rain>.2 and sound.nodes.rain.volume_db> -48,"雨落无声")
	sound.cue("return",Vector3(-2.52,1.3,8.1))
	await create_timer(.082).timeout
	verify(sound.nodes.hand_0.playing and sound.nodes.hand_0.stream==Music.clips["return"],"归程钟未播放")
	key(KEY_M)
	verify(sound.muted and sound.nodes.score.stream_paused and not sound.nodes.hand_0.playing,"全区静音未生效")
	sound.cue("place",Vector3.ZERO)
	verify(not sound.counts.has("place"),"静音泄漏")
	key(KEY_M)
	verify(not sound.muted and not sound.nodes.score.stream_paused,"全区静音未恢复")
	sound.stop_mix()
	await create_timer(.18).timeout
	for node in sound.nodes.values():verify(not node.playing,"退出未停")
	demo.queue_free()
	await create_timer(.15).timeout
	print("三路本地音频  检查 ",checks,"  失败 ",errors,"  无实体外放")
	if errors==0:print("44_SOUND_PASS")
	quit(0 if errors==0 else 1)
