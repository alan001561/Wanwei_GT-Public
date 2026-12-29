extends RefCounted

const Timbres := preload("res://districts/glass_deep/43_hearthwheel/43_timbres.gd")
const Road := preload("res://districts/glass_deep/43_hearthwheel/43_paths.gd")
const O := Road.ORIGIN
const BUSES := ["43_岩廊","43_手艺","43_弦曲"]
var bank := {}
var beds := {}
var gains := [1.0,1.0,1.0]
var muted := false
var actions: Array[AudioStreamPlayer3D] = []
var count := {}
var place := {}
var voice := 0
var walked := 0.0
var step_count := 0
var previous := [0.0,0.0,0.0]
var previous_manual := 0.0
var ticked := 0.0
var previous_serial := 0
var last_key := ""
var echo_bell := false
var render_audio := false

func _channel(i: int) -> StringName:
	# 宿主没有安装演示分路时沿用其主声道，禁止就地增删总线。
	return BUSES[i] if AudioServer.get_bus_index(BUSES[i])>=0 else "Master"

func _add(scene: Node3D,key: String,timbre: String,level: float,p:=Vector3.INF,r:=42.0) -> void:
	var node
	if p.is_finite():
		node = AudioStreamPlayer3D.new()
		node.position = p
		node.max_distance = r
		node.unit_size = 4.9
		node.max_db = -5.5
		node.panning_strength = .76
	else:
		node = AudioStreamPlayer.new()
	var group := 2 if timbre=="strings" else 0
	node.name = "43_声_"+key
	node.bus = _channel(group)
	node.stream = bank[timbre]
	node.volume_db = -80.0
	scene.add_child(node)
	beds[key] = [node,level,group]

func build(scene: Node3D,road: Road,music: bool) -> void:
	# 无窗口加速行走不让真实时间混音器排队数千步。独立声测显式打开并等待尾音释放。
	render_audio = DisplayServer.get_name()!="headless" or OS.get_cmdline_user_args().has("--mix43")
	bank = Timbres.get_bank()
	if music:
		_add(scene,"wind","wind",-20.0)
		_add(scene,"rain","rain",-15.7)
	_add(scene,"water","water",-8.4,O+Vector3(-8.91,2.7,-13.98))
	_add(scene,"grist","grist",-13.0,O+Vector3(16.58,.97,-17),16.4)
	for key in ["steam","fire"]:
		_add(scene,key,"fire",-12.9,road.shops[key][0]+Vector3.UP*.65,12.3)
	if music:
		_add(scene,"strings","strings",-15.5)
	for i in 10:
		var player := AudioStreamPlayer3D.new()
		player.name = "43_动作_%02d" % i
		player.bus = _channel(1)
		player.unit_size = 4.0
		player.max_distance = 31
		player.max_db = -3.5
		player.panning_strength = .74
		scene.add_child(player)
		actions.append(player)
	for k in bank:
		count[k] = 0

func set_mix(channel: int,amount: float) -> void:
	if channel<0 or channel>2 or not is_finite(amount):
		return
	gains[channel] = clampf(amount,0,1)
	if gains[channel]<=.0001:
		if channel==1:
			for item in actions:
				item.stop()
		else:
			for row in beds.values():
				if row[2]==channel:
					row[0].stop()

func silence(enabled: bool) -> void:
	muted = enabled
	if muted:
		for row in beds.values():
			row[0].stop()
		for item in actions:
			item.stop()

func _balance(key: String,gain: float,pitch:=1.0) -> void:
	if not beds.has(key):
		return
	var data: Array = beds[key]
	var item = data[0]
	var factor := clampf(gain,0,1)*float(gains[data[2]])
	if muted or factor<.001:
		if item.playing:
			item.stop()
		return
	item.volume_db = float(data[1])+linear_to_db(factor)
	item.pitch_scale = pitch
	if render_audio and not item.playing:
		item.play()

func play(key: String,p: Vector3,db: float,pitch:=1.0) -> void:
	if muted or gains[1]<.001 or not bank.has(key):
		return
	var item := actions[voice]
	voice = (voice+1)%actions.size()
	item.stream = bank[key]
	item.position = p
	item.volume_db = db+linear_to_db(gains[1])
	item.pitch_scale = pitch
	if render_audio:
		item.play()
	count[key] += 1
	place[key] = p
	last_key = key

func event(kitchen,p: Vector3) -> void:
	if kitchen.event_serial==previous_serial:
		return
	previous_serial = kitchen.event_serial
	var key: String = kitchen.last_event
	if not key.is_empty():
		play(key,p+Vector3.UP*.96,-6.8)

func stride(p: Vector3,distance: float,wood: bool) -> void:
	if distance<=0 or distance>.23:
		return
	walked += distance
	var step := .72 if distance<.1 else .97
	if walked<step:
		return
	walked -= step
	step_count += 1
	var strength := minf(1.0,distance*13.0)
	play("deck" if wood else "stone",p+Vector3.UP*.04,-17.9+strength*3.1,1.0+.053*sin(step_count*8.66))

func reset(s: Dictionary) -> void:
	for item in actions:
		item.stop()
	walked = 0
	previous = [s.phase[0],s.phase[1],s.phase[2]]
	previous_manual = s.progress

func sync(s: Dictionary,road: Road,p: Vector3,rain: float,dusk: float,dt: float,force:=false) -> void:
	var close := p.distance_squared_to(O)<175.0*175.0
	var active := not muted and close
	ticked += dt
	if ticked>=.075 or force:
		ticked = 0.0
		var indoors := road.in_roof(p)
		var wet := .28 if indoors else 1.0
		var west := p.x< -72 and p.z>O.z-80
		var high := p.z<O.z-165
		_balance("wind",(.41 if indoors else .88)+dusk*.08,.82 if high else 1.06)
		_balance("rain",rain*wet)
		_balance("water",s.speed[0] if active else 0.0,.78+.22*s.speed[0])
		_balance("grist",s.speed[3] if active else 0.0,.59+.41*s.speed[3])
		_balance("steam",(.78 if s.work=="steam" else .41) if active else 0.0)
		_balance("fire",(.98 if s.work=="fire" else .54) if active else 0.0,.91)
		_balance("strings",(.98 if s.shared>0 else .72) if close else (.38 if west else .26))
		var near := p.distance_to(road.notes.note10[0])<3.47
		if near and not echo_bell:
			play("bowl",road.notes.note10[0]+Vector3.UP*2.62,-13.6,.88)
		echo_bell = near
	if active:
		if float(s.speed[0])>.035 and floori(s.phase[0]*36/TAU)!=floori(previous[0]*36/TAU):
			play("click",O+Vector3(-5,2.95,-11.94),-15.1,.91+.078*cos(s.phase[0]*8))
		if s.speed[1]>.04 and floori(s.phase[1]*3/TAU)!=floori(previous[1]*3/TAU):
			play("strike",O+Vector3(16.58,.45,-5),-9.75)
		if s.work=="foot" and previous_manual<s.progress and floori(previous_manual*4)!=floori(s.progress*4):
			play("strike",O+Vector3(-16.58,.45,-5),-10.2,.86)
		if s.work=="stone" and previous_manual<s.progress and floori(previous_manual*7)!=floori(s.progress*7):
			play("wood",O+Vector3(-16.58,.81,-17),-14.2,.51)
	previous_manual = s.progress
	for i in 3:
		previous[i] = s.phase[i]
