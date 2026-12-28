extends RefCounted

const BANK := "res://districts/glass_deep/22_bellarch/22_sounds.b22"
var sounds: Dictionary = {}
var beds: Dictionary = {}
var actors: Array[AudioStreamPlayer3D] = []
var head := 0
var muted := false
var room: Node3D
var cues: Array[String] = []
var cue_at := {}

func _init(parent: Node3D) -> void:
	var data := FileAccess.open(BANK,FileAccess.READ)
	if data==null or data.get_buffer(4).get_string_from_ascii()!="BA22":
		push_error("22_缺少本组声样")
		return
	var hz := data.get_32()
	var count := data.get_32()
	for i in count:
		var n := data.get_32()
		var title := data.get_buffer(n).get_string_from_utf8()
		var channels := data.get_32()
		var loops := data.get_32()
		var frames := data.get_32()
		var stream := AudioStreamWAV.new()
		stream.resource_name = "22_"+title
		stream.format = AudioStreamWAV.FORMAT_16_BITS
		stream.stereo = channels==2
		stream.mix_rate = hz
		stream.data = data.get_buffer(2*channels*frames)
		if loops:
			stream.loop_begin = 0
			stream.loop_end = frames
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		sounds[title] = stream
	data.close()
	room = Node3D.new()
	room.name = "22_石室回音"
	parent.add_child(room)
	for i in 6:
		var player := AudioStreamPlayer3D.new()
		player.name = "22_敲击"+str(i)
		player.bus = _route("22_机括")
		player.unit_size = 5.8
		player.max_distance = 75
		player.max_db = 1.25
		player.attenuation_filter_cutoff_hz = 6400
		room.add_child(player)
		actors.append(player)
	for item in [["湿岩","22_地河",-8.0],["汛尾小调","22_小调",-12.0],["曳索","22_机括",-80.0]]:
		var music := AudioStreamPlayer.new()
		music.name = "22_"+item[0]
		music.stream = sounds[item[0]]
		music.bus = _route(item[1])
		music.volume_db = item[2]
		room.add_child(music)
		beds[item[0]] = music

func _route(route: StringName) -> StringName:
	return route if AudioServer.get_bus_index(route)>=0 else &"Master"

func mute(no_sound: bool) -> void:
	muted = no_sound
	for player in actors:
		if muted:
			player.stop()
	for bed in beds.values():
		bed.stream_paused = muted

func cue(key: String, pos: Vector3, volume := 0.0) -> void:
	if not sounds.has(key):
		return
	cue_at[key] = pos
	cues.push_back(key)
	if cues.size()>32:
		cues.pop_front()
	if muted or DisplayServer.get_name()=="headless":
		return
	var voice := actors[head]
	head = (head+1)%actors.size()
	voice.stop()
	voice.position = pos
	voice.stream = sounds[key]
	voice.volume_db = volume
	voice.pitch_scale = randf_range(.947,1.05) if key=="落脚" else 1.0
	voice.play()

func move(local: Vector3, pulley: Vector3, speed: float, night: float, feast: bool) -> void:
	if muted or DisplayServer.get_name()=="headless":
		return
	for bed in beds.values():
		if not bed.playing:
			bed.play()
	var distance := local.distance_to(pulley)
	beds["曳索"].volume_db = linear_to_db(maxf(.0001,minf(1.0,absf(speed)/3.0)*(1.0-smoothstep(6,43,distance))))
	beds["曳索"].pitch_scale = .78+absf(speed)*.106
	beds["湿岩"].volume_db = -7.0-5.4*smoothstep(43,180,local.length())+night*1.6
	beds["汛尾小调"].volume_db = (-8.0 if feast else -13.0)-11*smoothstep(88,290,local.length())
