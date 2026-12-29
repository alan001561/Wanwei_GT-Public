extends Node3D

## 只使用区内播放器。混音增益、静音、播放位置均随本区节点释放。
## 单声道原声在运行时合成，空间声源由相机或宿主的 AudioListener3D 定位。
const RATE := 16000
const GROUPS := ["环境","动作","音乐"]
const LEVEL := [1.0,0.44,0.0]
const NOTES := [196.0,220.0,246.942,293.665,329.628,392.0,440.0,493.883,587.33,659.255]
# 《一席微雨》两段八拍，前句单音问，后句低音与高音呼应。时值以十六分音符计。
const SCORE := [
	[0,0,1.0],[2,3,.53],[4,4,.88],[7,2,.35],[8,1,.7],[11,4,.46],[12,5,.92],
	[17,7,.52],[19,6,.38],[20,4,.91],[24,0,.65],[25,5,.8],[29,3,.42],
	[32,1,.65],[33,6,.78],[35,7,.44],[36,8,.85],[40,5,.61],[43,4,.38],[44,3,.77],
	[48,2,.65],[50,4,.36],[52,5,.73],[55,3,.42],[56,0,.68],[57,5,.53],[60,0,.48]]
const FX := {
	"take":[586.0,.35,9.0,0.12],"window":[236.0,.46,7.8,0.31],
	"cook":[362.0,.56,11.0,0.38],"place":[834.0,.48,11.2,0.06],
	"return":[196.0,1.58,3.4,0.04],"turn":[328.0,.62,7.8,0.06],
	"note":[526.0,.29,13.1,0.16],"arrange":[415.0,.21,16.0,0.07],
	"step":[134.0,.147,32.2,0.6],"timber":[208.0,.166,22.9,0.36],
	"bell":[1174.66,1.29,4.7,0.02],"wait":[176.0,.17,18.0,0.16],
	"complete":[784.0,1.8,4.3,0.01]}

static var clips:Dictionary={}
var levels:=[0,0,0]
var muted:=false
var mono:=false
var nodes:Dictionary={}
var groups:Dictionary={}
var factors:Dictionary={}
var bases:Dictionary={}
var counts:Dictionary={}
var active:=false
var _clock:=0.0
var _stride:=0.0
var _step:=0
var _next_bell:=2.5
var _voice:=0
var _random:=RandomNumberGenerator.new()

func _ready() -> void:
	_random.seed=440805
	if clips.is_empty():
		for id in FX:clips[id]=_effect(id)
		clips["stream"]=_air(false)
		clips["rain"]=_air(true)
		clips["score"]=_music()
	_track("stream",0,-17)
	_track("rain",0,-21)
	_track("bell",0,-18,true)
	_track("step",1,-21,true)
	for j in 3:_track("hand_"+str(j),1,-10,true)
	_track("score",2,-14)
	for id in ["score","stream","rain"]:
		nodes[id].stream=clips[id]
	_mix()
	# 无设备的无窗口进程照常生成波形和路由。实际播放由真实设备或专门的混音回归开启。
	if AudioServer.get_driver_name()!="Dummy":start_mix()

func start_mix() -> void:
	if active:return
	active=true
	for id in ["score","stream","rain"]:nodes[id].play()
	_mix()

func stop_mix() -> void:
	active=false
	for node in nodes.values():
		if is_instance_valid(node):node.stop()

func _exit_tree() -> void:
	stop_mix()

func _track(id:String,group:int,db:float,spatial:bool=false) -> void:
	var p
	if spatial:
		p=AudioStreamPlayer3D.new()
		p.unit_size=4.8
		p.max_distance=23.0
		p.max_db=0.0
		p.panning_strength=0.61
	else:p=AudioStreamPlayer.new()
	p.name="44_"+GROUPS[group]+"_"+id
	p.volume_db=-100
	nodes[id]=p
	groups[id]=group
	bases[id]=db
	factors[id]=0.0 if id=="rain" else 1.0
	add_child(p)

func _mix() -> void:
	for id in nodes:
		var gain:float=LEVEL[levels[groups[id]]]*factors[id]
		nodes[id].volume_db=-100.0 if muted or gain<.0001 else bases[id]+linear_to_db(gain)
		if nodes[id] is AudioStreamPlayer3D:nodes[id].panning_strength=0.0 if mono else .61
		elif active:nodes[id].stream_paused=muted or levels[groups[id]]==2

func set_muted(enabled:bool) -> void:
	muted=enabled
	_mix()
	if enabled:
		for id in nodes:
			if nodes[id] is AudioStreamPlayer3D:nodes[id].stop()

func toggle_mono() -> void:
	mono=not mono
	_mix()

func adjust(group:int) -> String:
	levels[group]=posmod(int(levels[group])+1,LEVEL.size())
	_mix()
	return GROUPS[group]+" · "+["原声","轻声","静音"][levels[group]]

func cue(id:String,point:Vector3,flavor:int=0) -> void:
	if not clips.has(id) or muted:return
	var channel:="bell" if id=="bell" else ("step" if id in ["step","timber"] else "hand_"+str(_voice))
	if levels[groups[channel]]==2:return
	if channel.begins_with("hand_"):_voice=posmod(_voice+1,3)
	var p:AudioStreamPlayer3D=nodes[channel]
	p.position=point
	p.stream=clips[id]
	p.pitch_scale=1.0
	if channel=="step":p.pitch_scale=.952+float(_step%5)*.022
	if id=="cook":p.pitch_scale=pow(2.0,float(flavor%8)/24.0)
	if id=="bell":p.pitch_scale=.97+.049*sin(point.x*.19+point.z*.73)
	if active:p.play()
	counts[id]=int(counts.get(id,0))+1

func move(point:Vector3,distance:float,indoors:bool) -> void:
	_stride+=distance
	if _stride<1.48:return
	_stride=fmod(_stride,1.48)
	_step+=1
	cue("timber" if indoors else "step",point+Vector3.UP*.06)

func ambience(dt:float,point:Vector3,display,indoors:bool) -> void:
	_clock+=dt
	_next_bell-=dt
	if _clock<.116:return
	var f:=1.0-exp(-_clock*3.1)
	_clock=0.0
	var near:=1.0-smoothstep(7,65,Vector2(point.x,point.z+23.1).length())
	factors.stream=lerpf(factors.stream,(.24+.76*near)*(.45 if indoors else 1.0),f)
	factors.rain=lerpf(factors.rain,display.wet*(.34 if indoors else 1.0),f)
	factors.score=lerpf(factors.score,.75+.25*display.night,f)
	_mix()
	if _next_bell<=0:
		var best:=12.5
		var source:=Vector3.ZERO
		for key in display.live:
			if not "bell_" in key:continue
			var at:Vector3=display.live[key].position
			if at.distance_to(point)<best:
				source=at
				best=at.distance_to(point)
		if best<12.5:
			cue("bell",source)
			_next_bell=lerpf(9.6,5.4,display.wet)+1.3*sin(point.x)
		else:_next_bell=1.27

func _wave(s:PackedFloat32Array,loop:bool,peak:float) -> AudioStreamWAV:
	var wav:=AudioStreamWAV.new()
	var pcm:=PackedByteArray()
	pcm.resize(2*s.size())
	var largest:=.000001
	var average:=0.0
	for v in s:average+=v
	average/=s.size()
	for v in s:largest=maxf(largest,absf(v-average))
	for i in s.size():
		var edge:=smoothstep(0,92.0,float(mini(i,s.size()-1-i)))
		pcm.encode_s16(i*2,roundi(peak*32767.0*(s[i]-average)*edge/largest))
	wav.mix_rate=RATE
	wav.format=AudioStreamWAV.FORMAT_16_BITS
	wav.stereo=false
	wav.data=pcm
	if loop:
		wav.loop_mode=AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin=0
		wav.loop_end=s.size()
	return wav

func _strike(s:PackedFloat32Array,offset:float,hz:float,decay:float,gain:float,noise:float,hard:bool) -> void:
	var start:=roundi(RATE*offset)
	var count:=mini(s.size()-start,roundi(RATE*6.7/decay))
	var hiss:=0.0
	var metallic:=2.737 if hard else 2.006
	for j in count:
		var t:=float(j)/RATE
		var a:=t*TAU*hz
		hiss=.62*hiss+.38*_random.randf_range(-1,1)
		var impact:=hiss*noise*3.8*exp(-t*21)
		var tone:=sin(a+.093*sin(a*2.0)*exp(-t*12))+.4*sin(a*metallic)*exp(-t*1.78)+.22*sin(a*3.809)*exp(-t*4.2)
		var envelope:=minf(1,t*(370.0 if hard else 97.0))*exp(-decay*t)
		s[start+j]+=(tone+impact)*gain*envelope

func _effect(id:String) -> AudioStreamWAV:
	var spec:Array=FX[id]
	var s:=PackedFloat32Array()
	s.resize(roundi(spec[1]*RATE))
	_strike(s,0,spec[0],spec[2],1,spec[3],id in ["place","return","bell","window","cook","complete"])
	match id:
		"cook":
			_strike(s,.113,276,15,.86,.29,true)
			_strike(s,.226,548,12,.72,.07,true)
		"window":_strike(s,.327,429,38,.42,.39,true)
		"take":_strike(s,.103,783,19,.56,.13,false)
		"note":_strike(s,.085,658,23,.39,.49,false)
		"return":_strike(s,.046,293,3.05,.68,.0,true)
		"complete":
			for j in 4:_strike(s,.11*j+.12,NOTES[2+j],4.5,.81,.03,true)
	return _wave(s,false,.61)

func _air(rain:bool) -> AudioStreamWAV:
	var s:=PackedFloat32Array()
	s.resize(int(RATE*(4.1 if rain else 5.3)))
	var l:=0.0
	var h:=0.0
	for i in s.size():
		var x:=_random.randf_range(-1.0,1.0)
		h+=.31*(x-h)
		l+=.045*(x-l)
		var t:=i/float(s.size())
		s[i]=(h-l if rain else .21*h+1.45*l)*(.72+.19*sin(TAU*t*3)+.09*sin(TAU*t*7))
	for j in (53 if rain else 24):
		_strike(s,_random.randf_range(.03,s.size()/float(RATE)-.19),_random.randf_range(640,1560) if rain else _random.randf_range(290,678),_random.randf_range(32,75),.26 if rain else .21,.11,false)
	return _wave(s,true,.49)

func _music() -> AudioStreamWAV:
	var s:=PackedFloat32Array()
	s.resize(roundi(64*.267*RATE))
	for note in SCORE:
		var hz:float=NOTES[int(note[1])]
		var start:float=note[0]*.267
		_strike(s,start,hz,3.57,note[2],.032,false)
		_strike(s,start+.136,hz*2,6.3,.117*note[2],.009,false)
		if int(note[0])%8==0:_strike(s,start,hz*.5,2.36,.38,.021,false)
	return _wave(s,true,.57)
