extends Node

# 独立试玩的单声道短声与两条首尾连续的底声，全部由本文件合成。
# 三路相互独立，不改动项目或宿主音频总线。
const RATE:=16000
const CUES:={
	"wood":[.30,213.,.63,.18],"joint":[.405,329.,.78,.22],
	"rope":[.415,167.,.15,.56],"brush":[.45,433.,.05,.67],
	"meal":[.90,659.25,.61,.018],"confirm":[.35,587.33,.41,.018],
	"soft":[.24,439.,.24,.02],"impact":[.465,102.,.69,.53],
	"launch":[.872,134.,.19,.69],"step":[.141,123.,.37,.53],
	"board":[.157,188.,.57,.26]
}
var muted:=false
var ambient: AudioStreamPlayer
var movement: AudioStreamPlayer
var music: AudioStreamPlayer
var effects: Array=[]
var cache: Dictionary={}
var idx:=0
var drift:=0.
var volume:=[-24.,-14.,-25.]
var output_enabled:=false

func channel(tag: String,level: float) -> AudioStreamPlayer:
	var player:=AudioStreamPlayer.new()
	player.name="32_"+tag
	player.volume_db=level
	add_child(player)
	return player

func prepare() -> void:
	output_enabled=AudioServer.get_driver_name()!="Dummy"
	ambient=channel("石渠滴水",volume[0])
	movement=channel("舷浪",-66.)
	music=channel("铜音余韵",volume[2])
	for i in 3:
		effects.append(channel("动作_%d"%i,volume[1]))
	for p: Array in [[ambient,"drop"],[movement,"rill"],[music,"overtone"]]:
		p[0].stream=loop_wave(p[1])
		if output_enabled:
			p[0].play()

func wav(bytes: PackedByteArray,count: int,looping: bool) -> AudioStreamWAV:
	var stream:=AudioStreamWAV.new()
	stream.format=AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate=RATE
	stream.stereo=false
	stream.data=bytes
	if looping:
		stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin=0
		stream.loop_end=count
	return stream

func loop_wave(key: String) -> AudioStreamWAV:
	var count:=RATE*4 if key=="overtone" else RATE*2
	var bytes:=PackedByteArray()
	bytes.resize(count*2)
	var rng:=RandomNumberGenerator.new()
	rng.seed=321907
	var low:=0.
	var previous:=0.
	for i in count:
		var t:=float(i)/RATE
		var n:=rng.randf_range(-1.,1.)
		low=lerpf(low,n,.11)
		var sample:=0.
		match key:
			"overtone":
				var pulse:=.5-.5*cos(TAU*t/4.)
				sample=(.19*sin(TAU*220.*t)+.091*sin(TAU*330.*t)+.067*sin(TAU*494.*t))*pulse
			"drop":
				var v:=fposmod(t-.318,2.)
				var echo:=fposmod(t-1.36,2.)
				sample=low*.24+.066*sin(TAU*103.*t)+.04*sin(TAU*149.*t)
				sample+=sin(TAU*(548.+204.*v)*v)*exp(-v*17.)*.18
				sample+=sin(TAU*847.*echo)*exp(-echo*14.)*.096
			"rill":
				sample=(low*.78+.22*(n-previous))*(.48+.19*sin(TAU*1.5*t)+.2*sin(TAU*2.5*t))
		previous=n
		var fade:=minf(1.,minf(i,count-1-i)/241.)
		bytes.encode_s16(i*2,roundi(31000.*sample*fade))
	return wav(bytes,count,true)

func short_wave(key: String) -> AudioStreamWAV:
	if cache.has(key):
		return cache[key]
	var shape: Array=CUES.get(key,CUES.soft)
	var count:=roundi(shape[0]*RATE)
	var bytes:=PackedByteArray()
	bytes.resize(count*2)
	var rng:=RandomNumberGenerator.new()
	rng.seed=31991+count
	var band:=0.
	var f: float=shape[1]
	for i in count:
		var t:=float(i)/RATE
		var u:=float(i)/count
		var h:=rng.randf_range(-1.,1.)
		band=lerpf(band,h,.24)
		var tone:=sin(TAU*f*t)+.31*sin(TAU*f*2.283*t)+.14*sin(TAU*f*3.717*t)
		var envelope:=minf(1.,t/.006)*exp(-6.5*u)
		if key=="joint" and t>.151:
			envelope+=minf(1.,(t-.151)/.006)*exp(-24.*(t-.151))*.69
		if key in ["rope","brush","launch"]:
			envelope=sin(PI*u)*(.69+.21*sin(TAU*7.8*t))
		if key=="meal" and t>.175:
			tone+=.65*sin(TAU*987.77*(t-.175))
			envelope+=minf(1.,(t-.175)/.016)*exp(-5.5*(t-.175))*.46
		var sample: float=(shape[2]*tone+shape[3]*(.56*h+band))*envelope
		sample*=minf(1.,(count-1-i)/118.)
		bytes.encode_s16(2*i,roundi(30800.*tanh(sample)))
	cache[key]=wav(bytes,count,false)
	return cache[key]

func flow(value: float) -> void:
	drift=clampf(value,0.,1.)
	movement.volume_db=-80. if muted else lerpf(-64.,-17.,sqrt(drift))

func silence(enabled: bool) -> void:
	muted=enabled
	ambient.volume_db=-80. if muted else volume[0]
	music.volume_db=-80. if muted else volume[2]
	flow(drift)
	for e in effects:
		e.volume_db=-80. if muted else volume[1]

func cue(key: String) -> void:
	if muted or key.is_empty():
		return
	var ch: AudioStreamPlayer=effects[idx%effects.size()]
	idx+=1
	ch.stream=short_wave(key)
	ch.pitch_scale=1.
	ch.volume_db=volume[1]
	if output_enabled:
		ch.play()

func step(board: bool) -> void:
	if muted:
		return
	cue("board" if board else "step")
	var ch: AudioStreamPlayer=effects[(idx-1)%effects.size()]
	ch.pitch_scale=.966 if idx%2 else 1.036
	ch.volume_db=volume[1]-7.

func _exit_tree() -> void:
	for player in [ambient,movement,music]+effects:
		if is_instance_valid(player):
			player.stop()
			player.stream=null
	cache.clear()
