extends SceneTree
## 只检验 PCM、状态分路与 Godot 播放器，不接音频硬件，不声称完成试听。
const Walk=preload("res://demo/24_walk.gd")
const P=Walk.P
const A=Walk.A
const Sound=preload("res://districts/glass_deep/24_fanwood/24_sound.gd")
var game:Walk
var checks:=0
var errors:=0
var started:=0
var buses:=PackedStringArray()
var voices:Dictionary={}

func _initialize() -> void: call_deferred("_exercise")

func _process(_dt:float) -> bool:
	if started and Time.get_ticks_msec()-started>30000:
		printerr("失败  声场回归超时")
		quit(3)
	return false

func _check(ok:bool,label:String) -> bool:
	checks+=1
	if not ok:
		errors+=1
		printerr("失败  ",label)
	return ok

func _routing() -> PackedStringArray:
	var names:=PackedStringArray()
	for i in AudioServer.bus_count:
		names.append("%s/%s/%s"%[AudioServer.get_bus_name(i),AudioServer.get_bus_volume_db(i),AudioServer.is_bus_mute(i)])
	return names

func _inspect(id:String,wav:AudioStreamWAV) -> void:
	var data:=wav.data
	var n:=data.size()/2
	if not _check(not wav.stereo and wav.mix_rate==16000 and wav.format==AudioStreamWAV.FORMAT_16_BITS and n>=3200,id+" 格式"): return
	var hash:=HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(data)
	var sha:=hash.finish().hex_encode()
	_check(not voices.has(sha),id+" 源音重复")
	voices[sha]=id
	var peak:=0.
	var rms:=0.
	var dc:=0.
	var diff:=0.
	var high:=0.
	var upper:=0.
	var lower:=0.
	var before:=0.
	for i in n:
		var v:=data.decode_s16(2*i)/32768.
		peak=maxf(peak,absf(v))
		rms+=v*v
		dc+=v
		# 低成本带通近似，仅作窄频段有能量的数值检查，不能代替手机扬声器。
		upper+=.72*(v-upper)
		lower+=.112*(v-lower)
		high+=(upper-lower)*(upper-lower)
		if i>0: diff+=(v-before)*(v-before)
		before=v
	rms=sqrt(rms/n)
	high=sqrt(high/n)
	diff=sqrt(diff/(n-1))
	var jump:=absf(data.decode_s16(0)/32768.-before)
	var looped:=id in Sound.Instruments.CYCLE
	_check(peak<.86 and rms>.009 and absf(dc/n)<.015 and high>.002,id+" 削波、静音、直流或频带")
	if looped:
		_check(wav.loop_mode==AudioStreamWAV.LOOP_FORWARD and wav.loop_begin==0 and wav.loop_end==n and jump<diff*4.,id+" 循环接点")
	else:
		_check(wav.loop_mode==AudioStreamWAV.LOOP_DISABLED and jump==0. and before==0.,id+" 尾部未归零")
	print("单声道  ",id,"  帧数 ",n,"  循环 ",looped,"  峰 %.5f  均方根 %.5f  带通 %.5f  接点差 %.6f  相邻差均方根 %.6f  "%[peak,rms,high,jump,diff],sha)

func _frames(count:int) -> void:
	for i in count: await physics_frame

func _press(key:Key) -> void:
	for held in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=key
		e.pressed=held
		root.push_input(e,true)
		await physics_frame

func _any(layer:Node) -> bool:
	for p in layer.get_children():
		if p.playing: return true
	return false

func _exercise() -> void:
	started=Time.get_ticks_msec()
	if DisplayServer.get_name()!="headless":
		quit(2)
		return
	buses=_routing()
	game=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(game)
	await _frames(4)
	game.set_physics_process(false)
	var zone:=game.zone
	var sound:=zone.sound
	sound.playback=true
	await _frames(6)
	print("本地音频驱动 ",AudioServer.get_driver_name(),"  无实机试听  合成耗时毫秒 ",sound.instruments.built_ms,"  运行时 PCM 字节 ",sound.instruments.data_bytes)
	for key:String in sound.instruments.bank:
		_inspect(key,sound.instruments.bank[key])
	_check(voices.size()==16 and sound.carriers.size()==15,"音源、声道总数")
	_check(sound.beds.wind.playing and not sound.beds.stone.playing and not sound.beds.steam.playing,"初始环境层")
	game.motor.footfall.emit(A.START)
	await _frames(8)
	game.motor.footfall.emit(Vector3(4076,-218.61,-126))
	# 桥面距离入口过远，不可忽略空间范围。
	_check(sound.triggered.get("step")==1 and not sound.triggered.has("deck"),"远距屏蔽")
	zone.set_focus(Vector3(4076,-218.61,-126))
	await _frames(8)
	game.motor.footfall.emit(zone.focus_point)
	game.motor.takeoff.emit(zone.focus_point)
	game.motor.touchdown.emit(zone.focus_point)
	await _frames(4)
	_check(_any(sound.layers.action) and sound.triggered.has("deck") and sound.triggered.has("rise") and sound.triggered.has("land"),"踏板、借风、落地实播放器")
	zone.set_focus(A.START)
	zone.interact(A.START+Vector3.FORWARD*10.)
	await _frames(4)
	_check(_any(sound.layers.music) and sound.triggered.has("pluck") and sound.triggered.has("plumes"),"首次采穗和主题")
	sound.set_gain("music",0.)
	_check(not _any(sound.layers.music) and sound.beds.wind.playing,"独立音乐组静音")
	sound.set_gain("music",.74)
	zone.set_focus(A.at("mill"))
	var at_mill:=P.point("mill")+P.room_basis("mill")*Vector3(1.52,0,1.46)
	zone.interact(at_mill)
	await _frames(10)
	_check(zone.bag.grinding and sound.beds.stone.playing and sound.beds.water.playing,"投穗后磨声和水声")
	var ratio:=sound.beds.water.pitch_scale as float
	zone.set_physics_process(false)
	for i in 16: zone.advance_mill(.1,0.)
	await _frames(3)
	_check(not sound.beds.water.playing and not sound.beds.stone.playing and sound.beds.wind.playing,"停轮渐静")
	for i in 72: zone.advance_mill(.1,1.)
	await _frames(4)
	_check(zone.bag.flour==1 and sound.triggered.get("powder")==1 and sound.beds.water.playing and absf(sound.beds.water.pitch_scale-ratio)>.001,"磨完出粉和变速")
	zone.set_focus(A.at("steam"))
	zone.interact(A.at("steam")+P.room_basis("steam")*Vector3.LEFT*.74)
	for i in 9: zone.advance_mill(.1)
	await _frames(4)
	_check(zone.bag.steaming and sound.beds.steam.playing and sound.triggered.get("lid")==1,"笼盖落下和蒸汽声")
	for i in 48: zone.advance_mill(.1)
	await _frames(3)
	_check(zone.bag.buns==2 and sound.triggered.get("lid")==2 and not sound.beds.steam.playing,"揭笼后蒸汽声淡出")
	for id:String in ["chime","shard","char","wax"]:
		var here:=P.point(id)+P.point(id).direction_to(A.at(P.STOPS[id][0]))*2.02
		zone.set_focus(here)
		zone.interact(here)
		for t in 20: zone.advance_mill(.1)
		await _frames(3)
	_check(sound.triggered.get("bamboo")==5 and sound.triggered.has("clay") and sound.triggered.has("cloth") and sound.triggered.has("rope"),"五音、瓮、布与绳")
	zone.set_focus(A.START)
	zone.interact(P.point("bench")+Vector3.RIGHT*2.63)
	for i in 41: zone.advance_mill(.1)
	await _frames(3)
	_check(zone.bag.served and sound.triggered.get("pluck")==18 and sound.triggered.size()==12,"两首短句事件及全部动作源")
	await _press(KEY_M)
	var record:=sound.triggered.duplicate()
	game.motor.footfall.emit(A.START)
	zone.advance_mill(.2)
	await _frames(4)
	_check(sound.muted and record==sound.triggered and not _any(sound.layers.action) and not _any(sound.layers.music) and not _any(sound.layers.environment),"按键静音和静音期间不积压")
	await _press(KEY_M)
	zone.set_low_detail(true)
	zone.advance_mill(.2)
	await _frames(3)
	_check(not sound.muted and sound.reduced and sound.beds.wind.playing and not _any(sound.layers.music),"低配恢复无残音")
	print("真实播放器启动 ",sound.starts,"  环境循环 ",sound.beds.size(),"  动作与音乐事件 ",sound.triggered)
	sound.pause_audio(true)
	_check(sound.starts>20 and sound.pending.is_empty(),"暂停清队列")
	# Dummy 混音线程按真实时间释放对象，等待停止生效后再销毁场景。
	await _frames(18)
	game.queue_free()
	await _frames(12)
	_check(_routing()==buses,"没有改宿主总线")
	print("声场汇总  断言 ",checks,"  失败 ",errors,"  互异基础音色 ",voices.size(),"  实机外放与听感待验")
	if errors==0: print("24_fanwood 声场通过")
	quit(0 if errors==0 else 1)
