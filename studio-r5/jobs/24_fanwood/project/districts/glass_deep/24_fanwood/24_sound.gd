extends Node3D
## 三组音量仅作用于本区子节点，不建立或改动宿主 AudioServer 的总线。
const Instruments=preload("24_instruments.gd")
const A=preload("24_atlas.gd")
const P=preload("24_places.gd")
const TEMPO:=.326
const LEAVE:=[[0,0],[1,7],[2,9],[4,4],[5,2],[7,0],[9,-5]]
const SHARE:=[[0,0],[0,-12],[1,4],[2,7],[3,9],[5,7],[6,4],[8,2],[9,4],[11,0],[11,-5]]
const PIPES:=[[0,7],[1,4],[2,2],[3,0],[5,-5]]
var instruments:=Instruments.new()
var mix:={"environment":1.,"action":1.,"music":.74}
var layers:Dictionary={}
var beds:Dictionary={}
var carriers:Dictionary={}
var volume:Dictionary={}
var triggered:Dictionary={}
var playback:=false
var starts:=0
var pending:Array=[]
var muted:=false
var reduced:=false
var frozen:=false
var local:=true
var heel:=0
var time:=0.
var focus:=A.START
var power:=0.
var _song:=0
var _hands:=0
var _last_step:=-1.
var _age:=0.

func prepare() -> void:
	# 离屏物理测仍计算声源、音量和事件，但不让无设备驱动积压播放对象。
	# 声音专项显式启用真实播放器，退出前另给混音线程留出释放时间。
	playback=DisplayServer.get_name()!="headless" or OS.get_cmdline_user_args().has("--24-audio-probe")
	instruments.prepare()
	for category:String in mix:
		var shelf:=Node3D.new()
		shelf.name="24_"+category
		layers[category]=shelf
		add_child(shelf)
	_bed("wind",Vector3.ZERO,0.)
	_bed("water",A.at("mill")+P.WHEEL,83.)
	_bed("stone",P.point("mill")+Vector3.UP,24.)
	_bed("steam",P.point("steam")+Vector3.UP*1.56,18.)
	for i in 7: _channel("hand"+str(i),"action",30.)
	for i in 4: _channel("song"+str(i),"music",0.)

func _channel(key:String,category:String,reach:float) -> Node:
	var player
	if reach>0.:
		player=AudioStreamPlayer3D.new()
		player.unit_size=6.8 if category=="action" else 12.
		player.max_distance=reach
		player.max_db=0.
	else:
		player=AudioStreamPlayer.new()
	player.name="24_"+key
	layers[category].add_child(player)
	carriers[key]=player
	volume[key]=0.
	return player

func _bed(id:String,p:Vector3,reach:float) -> void:
	var player=_channel(id,"environment",reach)
	if player is Node3D: player.position=p
	player.stream=instruments.bank[id]
	beds[id]=player

func _gain(category:String) -> float:
	return 0. if muted or frozen or not local else float(mix[category])

func set_gain(category:String,linear:float) -> void:
	if not mix.has(category) or not is_finite(linear): return
	mix[category]=clampf(linear,0.,1.)
	for p in layers[category].get_children():
		var amount:=_gain(category)*float(volume[p.name.trim_prefix("24_")])
		if amount<=.0001: p.stop()
		else: p.volume_db=linear_to_db(amount)

func quiet(value:bool) -> void:
	muted=value
	if value: cut()

func cut() -> void:
	pending.clear()
	for p in carriers.values():
		p.stop()

func pause_audio(status:bool) -> void:
	frozen=status
	if frozen: cut()

func at(p:Vector3) -> void:
	focus=p
	var inside:=A.owns(p)
	if local and not inside: cut()
	local=inside

func _layer(key:String,level:float,speed:float,dt:float) -> void:
	var p=beds[key]
	var previous:float=volume[key]
	var scale:=1.-exp(-dt*(4.2 if level>previous else 9.6))
	var amount:=lerpf(previous,level,scale)
	volume[key]=amount
	var output:=amount*_gain("environment")
	if output<.0008:
		if p.playing: p.stop()
		return
	p.volume_db=linear_to_db(output)
	p.pitch_scale=clampf(speed,.63,1.39)
	if playback and not p.playing:
		p.play()
		starts+=1

func advance(bag,dt:float,drive:float) -> void:
	if dt<=0 or not is_finite(dt) or not is_finite(drive) or frozen or not local: return
	time+=dt
	_age+=dt
	if _age>=.043:
		var gust:float=bag.wind()
		power=maxf(0.,drive)*(.27+.43*gust)
		var near_mill:=focus.distance_squared_to(A.at("mill"))<98.*98.
		var stove:=focus.distance_squared_to(P.point("steam"))<30.*30.
		_layer("wind",.14+.112*gust,.76+.31*gust,_age)
		_layer("water",.338 if near_mill and power>0 else 0.,power/.58,_age)
		_layer("stone",.296 if near_mill and bag.grinding and power>0 else 0.,power/.59,_age)
		_layer("steam",.205 if stove and bag.steaming else 0.,.83+.31*bag.heat/bag.BOIL,_age)
		_age=0.
	while not pending.is_empty() and pending[0][0]<=time:
		var event:Array=pending.pop_front()
		_strike(event[1],event[2],event[3],event[4])

func _strike(sample:String,position_:Vector3,strength:float,tune:=1.) -> void:
	var song:=sample=="pluck"
	var gain:=_gain("music" if song else "action")
	if gain<=0. or (not song and focus.distance_squared_to(position_)>36.*36.): return
	var key:="song"+str(_song) if song else "hand"+str(_hands)
	if song: _song=(_song+1)%4
	else: _hands=(_hands+1)%(4 if reduced else 7)
	var p=carriers[key]
	p.stop()
	p.stream=instruments.bank[sample]
	volume[key]=strength
	p.volume_db=linear_to_db(strength*gain)
	p.pitch_scale=tune
	if not song: p.position=position_
	if playback:
		p.play()
		starts+=1
	triggered[sample]=int(triggered.get(sample,0))+1

func _phrase(notes:Array,sample:String,p:Vector3) -> void:
	if muted or frozen or not local: return
	for entry:Array in notes:
		var start:float=time+entry[0]*TEMPO
		var strength:=.236 if sample=="pluck" else .379
		if entry[1]<0: strength*=.74
		pending.append([start,sample,p,strength,pow(2.,entry[1]/12.)])
	pending.sort_custom(func(a,b):return a[0]<b[0])

func step(p:Vector3) -> void:
	if time-_last_step<.095: return
	_last_step=time
	heel+=1
	var deck:=absf(p.z+126.)<=4.1 and p.x>=4053.2 and p.x<=4100.8 and p.y> -222.
	_strike("deck" if deck else "step",p,.245,.96+.081*(heel%2)+.024*sin(heel*1.57))

func rise(p:Vector3) -> void:
	_strike("rise",p+Vector3.UP,.421)

func land(p:Vector3) -> void:
	_last_step=time
	_strike("land",p,.386)

func feedback(key:String,_line:String,p:Vector3) -> void:
	var at_hand:=p+Vector3.UP*.86
	match key:
		"harvest":
			_strike("plumes",at_hand,.61)
			if p.distance_to(P.point("grain"))<.08: _phrase(LEAVE,"pluck",p)
		"mill": _strike("rope",at_hand,.67,.82)
		"powder": _strike("powder",at_hand,.69)
		"steam": _strike("lid",at_hand,.448,.82)
		"cooked": _strike("lid",at_hand,.46,1.19)
		"bench":
			_strike("clay",at_hand,.416,.894)
			_phrase(SHARE,"pluck",p)
		"memory":
			for id:String in P.STOPS:
				if P.kind(id)!="memory" or P.point(id).distance_to(p)>.01: continue
				match str(P.STOPS[id][2]):
					"chimes": _phrase(PIPES if id=="chime" else [[0,0],[2,7],[4,12]],"bamboo",at_hand)
					"spool": _strike("rope",at_hand,.77)
					"pot": _strike("clay",at_hand,.42,.88 if id=="dam" else 1.07)
					"beacon": _strike("bamboo",at_hand,.282,1.92)
					_: _strike("cloth",at_hand,.46)
				break
