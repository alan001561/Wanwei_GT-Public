extends Node
## 模块内部的环境、动作、音乐三路。只控制自己的播放器，不占宿主的总线布局。
const BASE := "res://districts/glass_deep/20_saffron/"
var tracks := {}
const BEDS := ["market","water","wind","salt"]
# 四条环境轨共分一份响度。即使同时响起三件动作、脚步与配乐，按母带峰值上界仍留余量。
var mix := {"环境":.41,"动作":.263,"音乐":.22}
var channels := {}
var muted := false
var live := false
var weight := Vector4(1,0,0,0)
var destination := Vector4(1,0,0,0)
var origin := Vector3.ZERO
var last := Vector3.INF
var zones := {}
var bed := "market"
var last_voice := 0
var error := ""

func _ready() -> void:
	var index = JSON.parse_string(FileAccess.get_file_as_string(BASE+"20_saffron_sound.json"))
	var f = preload("20_stream.gd").new()
	if not f.open("sound"):
		error = f.error
		return
	for id in index:
		var meta: Dictionary = index[id]
		var wav := AudioStreamWAV.new()
		wav.resource_name = "20_saffron_"+id
		wav.mix_rate = int(meta.hz)
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.stereo = false
		wav.data = f.bytes(int(meta.offset),int(meta.size))
		if wav.data.size()!=int(meta.size):
			error = "20_saffron 声轨超出分卷 "+id
			return
		if meta.loop:
			wav.loop_begin = 0
			wav.loop_end = int(meta.size)/2
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		tracks[id] = wav
	live = DisplayServer.get_name()!="headless"
	for key in BEDS+["song","voice0","voice1","voice2","foot"]:
		var p := AudioStreamPlayer.new()
		p.name = "20_saffron_"+key
		channels[key] = p
		add_child(p)
		if key in BEDS or key=="song":
			p.stream = tracks[key]
	_refresh()
	if live:
		for key in BEDS+["song"]:
			channels[key].play()

func setup(index: Dictionary,zero: Vector3) -> void:
	origin = zero
	# 只索引附近的采样点。风口、盐脉与染泉在同一标高也有不同的声场。
	for lane in index.routes.values():
		for q in lane.points:
			var pos := Vector3(q[0],q[1],q[2])
			var tile := Vector2i(floori(pos.x/48),floori(pos.z/48))
			if not zones.has(tile):
				zones[tile] = []
			zones[tile].append([pos,[2,1,3][int(lane.theme)]])

func _zone(local: Vector3) -> int:
	if absf(local.x)<=78 and local.z<=68 and local.z>=-90:
		return 1 if local.y< -4.6 else 0
	var tile := Vector2i(floori(local.x/48),floori(local.z/48))
	var nearest := INF
	var result := 0
	for x in range(-1,2):
		for z in range(-1,2):
			for item in zones.get(tile+Vector2i(x,z),[]):
				var d := local.distance_squared_to(item[0])
				if d<nearest:
					nearest = d
					result = item[1]
	return result

func _refresh() -> void:
	for key in channels:
		var g: float = mix["动作"]
		var plane := BEDS.find(key)
		if plane>=0:
			g = mix["环境"]*weight[plane]
		elif key=="song":
			g = mix["音乐"]*.8
		elif key=="foot":
			g *= .234
		channels[key].volume_db = -100.0 if muted or g<.0001 else linear_to_db(g)

func blend(pos: Vector3,delta: float) -> void:
	if pos.distance_squared_to(last)>4:
		last = pos
		var current := _zone(pos-origin)
		bed = BEDS[current]
		destination = Vector4.ZERO
		destination[current] = 1.0
	if weight!=destination:
		weight = weight.lerp(destination,1.0-exp(-3.5*delta))
		if weight.distance_squared_to(destination)<.000001:
			weight = destination
		_refresh()

func set_mute(flag: bool) -> void:
	muted = flag
	if live:
		for key in channels:
			if key in BEDS or key=="song":
				channels[key].stream_paused = muted
			elif muted:
				channels[key].stop()
	_refresh()

func cue(id: String) -> void:
	if not tracks.has(id) or muted:
		return
	var key := "foot" if id=="foot" else "voice"+str(last_voice%3)
	if key!="foot":
		last_voice += 1
	var p: AudioStreamPlayer = channels[key]
	p.stream = tracks[id]
	if live:
		p.play()
