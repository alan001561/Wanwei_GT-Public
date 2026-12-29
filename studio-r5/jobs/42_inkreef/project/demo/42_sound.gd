extends Node

## 演示层本地混音，各播放器独立增益。不会写宿主的全局 AudioServer。
const Score=preload("res://districts/glass_deep/42_inkreef/42_score.gd")
const L=preload("res://districts/glass_deep/42_inkreef/42_layout.gd")
var library:Dictionary={}
var tracks:Dictionary={}
var gains:={"environment":.92,"action":1.,"music":.62}
var counts:Dictionary={}
var muted:=false
var counter:=0
var stride:=0.
var accumulated:=0.
var step_id:=0
var offline:=false

func _ready() -> void:
	offline=DisplayServer.get_name()=="headless"
	library=Score.new().bank()
	for key in Score.LOOPED:
		_track(key,"music" if key=="ribbon" else "environment")
		_play(key,key,.0)
	for j in 4: _track("cue"+str(j),"action")
	for j in 2: _track("step"+str(j),"action")

func _exit_tree() -> void:
	for t in tracks.values():
		t.player.stop()
		t.player.stream=null
	tracks.clear()

func _track(key:String,group:String) -> void:
	var player:=AudioStreamPlayer.new()
	player.name="42_"+group+"_"+key
	add_child(player)
	tracks[key]={"player":player,"group":group,"target":0.,"now":0.,"gain":0.}
	player.volume_db=-80.

func _apply(t:Dictionary) -> void:
	var vol:float=t.now*gains[t.group]
	t.gain=0. if muted else vol
	t.player.volume_db=-80. if t.gain<.0001 else linear_to_db(t.gain)
	if t.player.playing: t.player.stream_paused=muted or gains[t.group]<=.0

func toggle() -> void:
	muted=not muted
	for track in tracks.values(): _apply(track)

func level(group:String,amount:float) -> void:
	if not gains.has(group) or not is_finite(amount): return
	gains[group]=clampf(amount,0.,1.)
	for track in tracks.values(): _apply(track)

func _play(name42:String,sample:String,vol:float,pitch:=1.) -> void:
	var t:Dictionary=tracks[name42]
	t.now=vol
	t.target=vol
	t.player.stream=library[sample]
	t.player.pitch_scale=pitch
	# 无窗口驱动没有声卡时保留相同片段、时机与增益，由离线核验逐帧读回 PCM。
	if not offline and not muted: t.player.play()
	_apply(t)
	counts[sample]=counts.get(sample,0)+1

func cue(code:String) -> void:
	var tone:="page"
	match code:
		"shell","leaf","cook","chime","served","need": tone=code
		"inlay","share","hang","join": tone="craft"
		"west_view","east_view","look": tone="window"
		"end_D41_42","end_D42_43","end_D37_42": tone="gate"
	counter=(counter+1)%4
	_play("cue"+str(counter),tone,.085 if tone=="page" else .228)

func walk(p:Vector3,distance_m:float,velocity:float,dt:float,district,immersion:float) -> void:
	stride+=distance_m
	var run:=smoothstep(3.67,8.14,velocity)
	if stride>=lerpf(1.36,1.94,run):
		stride=0.
		var pool:=L.immersed_in(p)
		var splash:=pool>=0 and p.y<L.tide(pool,district.seconds)+.09
		step_id=(step_id+1)%7
		_play("step"+str(step_id%2),"wet" if splash else "dry",.108 if splash else .072,.939+.02*step_id)
	accumulated+=dt
	if accumulated<.047: return
	var shore:=1.-smoothstep(4.,67.,maxf(absf(p.x-L.S.x)-36.,absf(p.z-L.S.z+81.)-82.))
	var flow:=L.phase(district.seconds)
	tracks.shore.target=(.052+shore*(.139+.035*flow))*(1.-immersion*.34)
	tracks.kettle.target=.163*(1.-smoothstep(2.,12.,p.distance_to(district.layout.places.cook.position)))
	tracks.rain.target=.129*district.rain*shore
	tracks.ribbon.target=(.121+.044*float(district.served))*(1.-.31*immersion)
	var blend:=1.-exp(-accumulated*3.3)
	for key in Score.LOOPED:
		var t:Dictionary=tracks[key]
		t.now=lerpf(t.now,t.target,blend)
		_apply(t)
	accumulated=0.
