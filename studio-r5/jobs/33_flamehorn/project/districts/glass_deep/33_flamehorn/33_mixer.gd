extends Node
## 本区演示混音。无网络、不更改系统音量、不改宿主音频布局。
const BANK:="res://districts/glass_deep/33_flamehorn/33_sound.bin"
const CHANNELS:=[&"33_风泉",&"33_动作",&"33_乐"]
var clips:={}
var voices:=[]
var beds:={}
var muted:=false
var serial:=0
var last_stride:=0
var totals:={}
var silence:=false
var duck:=0.
var bed_level:={"water":-51.,"cavern":-16.,"fire":-58.,"music":-21.}

func _ready():
	var f:=FileAccess.open(BANK,FileAccess.READ)
	if not f or f.get_buffer(4).get_string_from_ascii()!="F33S":
		push_error("33_声音库缺失或格式不符")
		return
	var rate:=f.get_32();var count:=f.get_32()
	for i in count:
		var key:=f.get_buffer(f.get_32()).get_string_from_ascii()
		var frames:=f.get_32();var loop:=f.get_32()
		var wave:=AudioStreamWAV.new();wave.mix_rate=rate;wave.stereo=false;wave.format=AudioStreamWAV.FORMAT_16_BITS
		wave.data=f.get_buffer(frames*2)
		if loop:
			wave.loop_mode=AudioStreamWAV.LOOP_FORWARD;wave.loop_begin=0;wave.loop_end=frames
		wave.resource_name="33_"+key;clips[key]=wave
	assert(f.get_position()==f.get_length());f.close()
	for key in bed_level:
		var p:=AudioStreamPlayer.new();p.name="33_"+key;p.stream=clips[key];p.volume_db=bed_level[key]
		p.bus=CHANNELS[2] if key=="music" else CHANNELS[0];add_child(p);p.play();beds[key]=p
	for i in 14:
		var voice:=AudioStreamPlayer.new();voice.name="33_动作_%d"%i;voice.bus=CHANNELS[1];add_child(voice);voices.append(voice)

func set_silent(on: bool) -> void:
	muted=on
	for p in voices:
		if on:p.stop()
	for p in beds.values():p.stream_paused=on or silence

func suspended(on: bool) -> void:
	silence=on
	for p in beds.values():p.stream_paused=on or muted
	for p in voices:
		if on:p.stop()

func release_audio() -> void:
	# 销毁关卡或正常退出之前，让混音线程先取走所有停止事件。
	silence=true
	for p in beds.values()+voices:
		p.stop()
		p.stream=null

func sound(key: String,gain:=-5.5,pitch:=1.) -> void:
	if muted or silence or not clips.has(key):return
	var voice: AudioStreamPlayer=voices[serial%voices.size()]
	serial+=1;voice.stream=clips[key];voice.volume_db=gain;voice.pitch_scale=pitch;voice.play()
	totals[key]=totals.get(key,0)+1

func update(delta: float,quest,events: Array) -> void:
	var d=quest.duel
	for e in events:
		var id:String=e.id
		if id=="warn":
			duck=1.23;sound("warn%d"%e.move,-1.75)
		elif id=="danger":sound("danger",-4.9,.886+.031*e.move)
		elif id=="finisher":sound("string_prep",-6.1,.779)
		elif id=="withdraw":sound("guide",-7.)
		elif id in ["counter","parry","impact","hurt","guard"]:sound(id,-3.7,1.003+.032*sin(serial*1.57))
		elif not id in ["tip","start","calm"]:sound(id)
	var stride:=floori(d.travel/1.648)
	if stride!=last_stride:
		last_stride=stride
		if d.dodge_tick<0 and not d.failed:
			var wood:bool=absf(d.pos.x)<3.402 and absf(d.pos.z-8076.)<28. and d.pos.y> -231.
			sound("step",-17.86 if d.active else -14.31,(1.31 if wood else .841)+.049*cos(stride*4.41))
	duck=maxf(0.,duck-delta)
	var water:float=clampf(1.-Vector2(d.pos.x*.18,d.pos.z-8076.).length()/42.,0.,1.)
	var fire:float=clampf(1.-d.pos.distance_to(Vector3(-5,-228,8189))/13.28,0.,1.) if quest.lit else 0.
	var target:={"water":lerpf(-55.,-11.9,water),"fire":lerpf(-61.,-10.,fire),"cavern":-17.3,"music":-25. if d.active else (-13.2 if quest.lit else -18.3)}
	for key in beds:
		bed_level[key]=lerpf(bed_level[key],float(target[key])-(3.8 if duck>.0 else 0.),1.-exp(-delta*4.6))
		beds[key].volume_db=bed_level[key]

