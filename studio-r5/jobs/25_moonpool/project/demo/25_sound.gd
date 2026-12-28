extends Node

## 演示层本地合成。只管本节点下的声部，既不改引擎总线，也不访问声音文件。
const RATE:=16000
const NOTES:={
	"sit":[208.,.151,.31],"chime":[659.26,.37,.23],"bell":[493.88,.58,.32],
	"swing":[392.,.217,.22],"drop":[427.,.206,.24],"bite":[987.77,.35,.34],
	"take":[532.,.165,.26],"strain":[784.,.152,.18],"snap":[240.,.157,.36],
	"net":[295.,.283,.31],"bank":[587.33,.49,.33],"boil":[277.18,.49,.20],
	"bowl":[739.99,.50,.27],"home":[880.,.66,.28],"fold":[329.6,.21,.22],
	"foot":[128.,.112,.22],"turn":[392.,.87,.24]
}
const SCORE:=[1.,1.5,1.125,0.,.75,0.,.5,.75,1.,0.,1.6875,1.5,1.125,0.,0.,0.]
var quiet:=false
var stopped:=false
var players: Array[AudioStreamPlayer]=[]
var library:={}
var water: AudioStreamPlayer
var instrument: AudioStreamPlayer
var step_distance:=0.
var step_number:=0
var melody_time:=.18
var note:=0
var lane:=0
var last_event:=""
var age:=0.
var prepared:=false
var can_play:=false

func _voice(title: String,db: float) -> AudioStreamPlayer:
	var v:=AudioStreamPlayer.new()
	v.name="25_"+title
	v.volume_db=db
	add_child(v)
	return v

func _stream(bytes: PackedByteArray,loop: bool) -> AudioStreamWAV:
	var s:=AudioStreamWAV.new()
	s.format=AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate=RATE
	s.stereo=false
	s.data=bytes
	if loop:
		s.loop_mode=AudioStreamWAV.LOOP_FORWARD
		s.loop_begin=0
		s.loop_end=bytes.size()/2
	return s

func _make_hit(key: String) -> AudioStreamWAV:
	var values: Array=NOTES[key]
	var hz: float=values[0]
	var size25:=int(values[1]*RATE)
	var bytes:=PackedByteArray()
	bytes.resize(size25*2)
	var rnd:=RandomNumberGenerator.new()
	rnd.seed=157+size25
	var noise:=0.
	for i in size25:
		var t:=i/float(RATE)
		var life:=i/float(size25-1)
		var phase:=TAU*hz*t
		var envelope:=smoothstep(0.,.008,t)*exp(-life*4.)*smoothstep(0.,.12,1.-life)
		noise=lerpf(noise,rnd.randf_range(-1.,1.),.43)
		var v:=.72*sin(phase)+.21*sin(2.015*phase)+.07*sin(3.017*phase)
		match key:
			"bite","bank","bowl","home","bell":
				var dt:=maxf(0.,t-.11)
				v=.74*v+.51*sin(TAU*hz*1.5*dt)*smoothstep(0.,.012,dt)
			"drop","net","boil":
				v=.73*sin(phase*(1.+.82*life))+.54*noise
			"foot","sit":
				v=.41*sin(phase*(1.-.29*life))+.79*noise
			"strain","snap","swing":
				v=.72*sin(phase*(1.43-.63*life))+.68*noise
			"turn":
				v=.68*sin(phase)+.19*sin(2.*phase+.35*sin(t*24.))+.11*sin(3.*phase)
		var pcm:=roundi(v*envelope*values[2]*32767.)
		bytes.encode_s16(i*2,clampi(pcm,-32767,32767))
	return _stream(bytes,false)

func _make_water() -> AudioStreamWAV:
	# 周期化的两层低通噪声，末端与头部交叠。波头、波尾都回到零。
	var n:=RATE*3
	var raw:=PackedFloat32Array()
	var rnd:=RandomNumberGenerator.new()
	rnd.seed=250025
	var slow:=0.
	var fast:=0.
	for i in n+RATE:
		var u:=rnd.randf_range(-1.,1.)
		slow=lerpf(slow,u,.024)
		fast=lerpf(fast,u,.093)
		raw.append((slow*.7+fast*.37)*(.56+.17*cos(TAU*i/n)+.13*sin(6.*PI*i/n)))
	var bytes:=PackedByteArray()
	bytes.resize(n*2)
	for i in n:
		var sound:=raw[i+RATE]
		if i>=n-RATE:
			sound=lerpf(sound,raw[i+RATE-n],smoothstep(n-RATE,n,i))
		sound*=smoothstep(0.,48.,mini(i,n-1-i))
		bytes.encode_s16(2*i,clampi(roundi(sound*21845.),-32767,32767))
	return _stream(bytes,true)

func _ready() -> void:
	# 无窗口的 Dummy 声卡不消费音频。仍生成并检查波形，不创建无人回收的播放实例。
	can_play=DisplayServer.get_name()!="headless" and AudioServer.get_driver_name()!="Dummy"
	for key in NOTES: library[key]=_make_hit(key)
	for i in 4: players.append(_voice("近响"+str(i),-4.2))
	instrument=_voice("疏弦",-12.)
	instrument.stream=library.turn
	water=_voice("涌泉",-13.)
	water.stream=_make_water()
	if can_play: water.play()
	prepared=true

func shutdown() -> void:
	if not prepared: return
	prepared=false
	for v in get_children():
		if v is AudioStreamPlayer:
			v.stop()
			v.stream=null
	library.clear()

func _exit_tree() -> void:
	shutdown()

func silence(b: bool) -> void:
	quiet=b
	_apply()

func freeze(b: bool) -> void:
	stopped=b
	_apply()

func _apply() -> void:
	for p in get_children():
		if p is AudioStreamPlayer:
			p.stream_paused=quiet or stopped

func cue(key: String) -> void:
	if not prepared or not library.has(key) or stopped or quiet: return
	last_event=key
	if not can_play: return
	var voice:=players[lane]
	lane=(lane+1)%players.size()
	voice.stream=library[key]
	voice.pitch_scale=(.90 if step_number%2==0 else 1.11) if key=="foot" else 1.
	voice.play()

func tick(dt: float,moved: float,near_water: float) -> void:
	if not prepared or quiet or stopped: return
	age+=dt
	water.volume_db=lerpf(-25.,-12.,near_water)
	step_distance+=moved
	if step_distance>.985:
		step_distance=fmod(step_distance,.985)
		step_number+=1
		cue("foot")
	melody_time-=dt
	if melody_time<=0.:
		melody_time+=1.72 if note%4!=3 else 3.44
		var multiplier: float=SCORE[note]
		note=(note+1)%SCORE.size()
		if can_play and multiplier>0.:
			instrument.pitch_scale=multiplier
			instrument.play()
