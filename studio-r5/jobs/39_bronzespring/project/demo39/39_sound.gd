extends Node

const ROOT:="res://districts/glass_deep/39_bronzespring/art/39_"
const TRACKS:=["泉境","行止","弦声"]
const EFFECTS:=["turn","select","lift","note","deny","read","pour","simmer","fire","bath","serve","step","splash"]
var waves:Dictionary={}
var created:Array[String]=[]
var muted:=false
var spring:AudioStreamPlayer
var cascade:AudioStreamPlayer
var music:AudioStreamPlayer
var fx:Array[AudioStreamPlayer]=[]
var index:=0
var calls:Dictionary={}
var _released:=false
var _playing:Array[WeakRef]=[]

func _load_wave(key:String) -> AudioStreamWAV:
	var file:=FileAccess.open(ROOT+key+".39snd",FileAccess.READ)
	var tag:=file.get_buffer(4).get_string_from_ascii()
	var rate:=file.get_32()
	var samples:=file.get_32()
	var repeating:=file.get_32()
	var bytes:=file.get_buffer(file.get_length()-16).decompress(samples*2,FileAccess.COMPRESSION_DEFLATE)
	file.close()
	assert(tag=="S39A" and samples*2==bytes.size())
	var audio:=AudioStreamWAV.new()
	audio.resource_name="39_"+key
	audio.mix_rate=rate
	audio.stereo=false
	audio.format=AudioStreamWAV.FORMAT_16_BITS
	audio.data=bytes
	if repeating:
		audio.loop_mode=AudioStreamWAV.LOOP_FORWARD
		audio.loop_begin=0
		audio.loop_end=samples
	waves[key]=audio
	return audio

func _player(bus:int,clip:String,db:float) -> AudioStreamPlayer:
	var p:=AudioStreamPlayer.new()
	p.name="39_"+TRACKS[bus]+"_"+str(get_child_count())
	add_child(p)
	p.bus=created[bus]
	p.volume_db=db
	if not clip.is_empty():
		p.stream=_load_wave(clip)
		p.play()
		_remember(p)
	return p

func _remember(p:AudioStreamPlayer) -> void:
	if not p.has_stream_playback():return
	if _playing.size()>35:_playing=_playing.filter(func(w):return w.get_ref()!=null)
	_playing.append(weakref(p.get_stream_playback()))

func _ready() -> void:
	for title in TRACKS:
		var bus:String="39_bronzespring_"+title+"_"+str(get_instance_id())
		var slot:=AudioServer.bus_count
		AudioServer.add_bus(slot)
		AudioServer.set_bus_name(slot,bus)
		AudioServer.set_bus_send(slot,"Master")
		created.append(bus)
	spring=_player(0,"spring",-23.)
	cascade=_player(0,"cascade",-55.)
	music=_player(2,"string",-22.)
	for k in EFFECTS:_load_wave(k)
	for j in 6:fx.append(_player(1,"",-9.))

func set_muted(on:bool) -> void:
	muted=on
	for name39 in created:
		var idx:=AudioServer.get_bus_index(name39)
		if idx>0:AudioServer.set_bus_mute(idx,on)

func at_spout(d:float,rate:float,in_rain:bool,dt:float) -> void:
	var approach:=clampf(1.-d/25.,.0,1.)
	var near_db:float= -57. if rate<=0. else lerpf(-39.,-17.,approach)+rate/106.
	var env_db:= -21.+approach*4.7+(2. if in_rain else 0.)
	spring.volume_db=move_toward(spring.volume_db,env_db,dt*33.)
	cascade.volume_db=move_toward(cascade.volume_db,near_db,dt*66.)

func cue(key:String) -> void:
	if not waves.has(key) or fx.is_empty():return
	var p:=fx[index]
	p.stream=waves[key]
	var foot:=key in ["step","splash"]
	p.volume_db= -18. if foot else (-8. if key=="serve" else -10.)
	p.pitch_scale=1.+.049*sin(index*2.759) if foot else 1.
	p.play()
	_remember(p)
	calls[key]=calls.get(key,0)+1
	index=(index+1)%fx.size()

func stop_all() -> Array[WeakRef]:
	var playback:Array[WeakRef]=[]
	for player in get_children():
		if player is AudioStreamPlayer:
			if player.has_stream_playback():
				playback.append(weakref(player.get_stream_playback()))
			player.stop()
			player.stream=null
	return playback

func shutdown() -> bool:
	if _released:return true
	var pending:=stop_all()
	pending.append_array(_playing)
	var then:=Time.get_ticks_msec()
	# 音频线程使用真实时钟。长帧后累计的场景时间不能代替混音器已处理停止命令。
	while Time.get_ticks_msec()-then<1100:
		await get_tree().process_frame
		var lively:=false
		for ref in pending:
			if ref.get_ref()!=null:
				lively=true
				break
		if not lively and Time.get_ticks_msec()-then>=120:
			_released=true
			_playing.clear()
			return true
	return false

func _exit_tree() -> void:
	stop_all()
	# 命令行强制限帧退出会跳过关窗信号，树正在析构时不能再等 process_frame。
	if not _released:
		var until:=Time.get_ticks_msec()+145
		while Time.get_ticks_msec()<until and _playing.any(func(w):return w.get_ref()!=null):
			OS.delay_msec(4)
	for title in created:
		var idx:=AudioServer.get_bus_index(title)
		if idx>0:AudioServer.remove_bus(idx)
	created.clear()
