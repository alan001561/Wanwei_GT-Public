extends Node
## 仅在演示层混合。以短的衰减泛音、铜铃与木橇摩擦合成现场声音，未附带外部录音。

const RATE := 22050
var action := AudioStreamPlayer.new()
var room := AudioStreamPlayer.new()
var tune := AudioStreamPlayer.new()
var clips := {}
var muted := false
var step := 0.
var playback := false
var last_cue := ""
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.seed = 181027
	for channel in [action,room,tune]:
		add_child(channel)
	action.name = "18_器物"
	room.name = "18_炉风"
	tune.name = "18_归铃"
	action.max_polyphony = 4
	clips["sled"] = _tone([211.,436.,691.],.29,7.,.085)
	clips["fill"] = _tone([586.,880.,1176.],.63,4.2,.034)
	clips["soup"] = _tone([397.,586.,890.],.43,4.5,.063)
	clips["park"] = _tone([137.,278.],.23,9.,.18)
	clips["step"] = _tone([111.,171.],.135,14.,.18)
	clips["reject"] = _tone([178.,232.],.20,9.,.025)
	clips["return"] = _tone([440.,660.,880.,1320.],1.05,2.4,.0)
	clips["serve"] = _tone([523.25,659.25,783.99,1046.5],1.42,2.8,.009)
	room.stream = _draft()
	room.volume_db = -25.
	# 无窗口 Dummy 驱动只检查实际生成的 PCM，不留下没有音频线程消费的循环。
	playback = DisplayServer.get_name()!="headless"
	if playback:
		room.play()

func _exit_tree() -> void:
	for channel in [action,room,tune]:
		channel.stop()
		channel.stream = null
	clips.clear()

func _pcm(samples: PackedByteArray, repeat: bool=false) -> AudioStreamWAV:
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.stereo = false
	wave.mix_rate = RATE
	wave.data = samples
	if repeat:
		wave.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wave.loop_end = samples.size()/2
	return wave

func _tone(freqs: Array, duration: float, damping: float, noise: float) -> AudioStreamWAV:
	var n := int(RATE*duration)
	var bytes := PackedByteArray()
	bytes.resize(n*2)
	for i in n:
		var t := float(i)/RATE
		var s := 0.
		for j in freqs.size():
			var dt := t-j*duration*.096
			if dt>0.:
				s += .36*sin(TAU*freqs[j]*dt)*exp(-damping*dt)*minf(1.,dt*180.)/(j+1.)
		s += _rng.randf_range(-noise,noise)*exp(-damping*1.25*t)
		s *= minf(1.,t*250.)*minf(1.,(duration-t)*55.)
		bytes.encode_s16(2*i,roundi(clampf(s,-.99,.99)*32767.))
	return _pcm(bytes)

func _draft() -> AudioStreamWAV:
	var bytes := PackedByteArray()
	var n := RATE*3
	bytes.resize(n*2)
	var air := 0.
	for i in n:
		var t := float(i)/n
		air = lerpf(air,_rng.randf_range(-1.,1.),.058)
		var voice := (air*.68+.034*sin(257.*TAU*t))*(.60+.22*sin(TAU*t)+.13*cos(3.*TAU*t))
		bytes.encode_s16(2*i,roundi(voice*32767.*minf(1.,minf(t,1.-t)*55.)))
	return _pcm(bytes,true)

func cue(key: String, ok: bool) -> void:
	if muted:
		return
	var sound: String = key if ok else "reject"
	last_cue = sound
	if not playback:
		return
	var voice := tune if sound in ["serve","return"] else action
	voice.stream = clips.get(sound,clips["sled"])
	voice.volume_db = -15. if sound=="step" else -8.
	voice.play()

func moved(d: float, warmth: float) -> void:
	room.volume_db = -80. if muted else lerpf(-20.,-30.,warmth)
	step += d
	if step>.94:
		step = fmod(step,.94)
		if not action.playing:
			cue("step",true)

func mute() -> void:
	muted = not muted
	if muted:
		action.stop()
		tune.stop()
	room.volume_db = -80. if muted else -24.
