extends Node3D
const BASE := "res://districts/glass_deep/29_silkstream/audio/29_"
const TRACKS := ["rill","shuttle_song","step","wood","wheel","hang","thread","paper","fiber","kettle"]
const BUSES := [&"29_泉境",&"29_动作",&"29_丝弦"]
var tones := {}
var sources := []
var fx := []
var part := [true,true,true]
var unit := 0
var steps := 0
var creek: AudioStreamPlayer3D
var song: AudioStreamPlayer
var paddle: AudioStreamPlayer3D
var beat := -1
var output := false
var previous_mask := {}

func _ready() -> void:
	# 无音频设备仍读取全部声源、建立音轨和计数，但不向虚拟驱动送入循环播放。
	output=AudioServer.get_driver_name()!="Dummy"
	for bus in BUSES:
		var index:=AudioServer.get_bus_index(bus)
		if index>=0:
			previous_mask[bus]=AudioServer.is_bus_mute(index)
	for key in TRACKS:
		var bytes := FileAccess.get_file_as_bytes(BASE+key+".pcm")
		if bytes.is_empty():
			push_error("缺声源 "+key)
			continue
		var tone := AudioStreamWAV.new()
		tone.resource_name="29_"+key
		tone.data = bytes
		tone.format = AudioStreamWAV.FORMAT_16_BITS
		tone.mix_rate = 24000
		tone.stereo = false
		if key in ["rill","shuttle_song"]:
			tone.loop_mode=AudioStreamWAV.LOOP_FORWARD
			tone.loop_begin=0
			tone.loop_end=bytes.size()>>1
		tones[key]=tone
	creek = _positional("rill",Vector3(4087,-228,4079),-9.5,79)
	if output:
		creek.play()
	paddle = _positional("wheel",Vector3(4088,-227,4080.4),-12.7,42)
	song = AudioStreamPlayer.new()
	song.name = "29_三梭一歇"
	song.bus=BUSES[2]
	song.volume_db = -14.3
	song.stream=tones.shuttle_song
	add_child(song)
	if output:
		song.play()
	for i in 5:
		var player := AudioStreamPlayer.new()
		player.name="29_动作_%d"%i
		player.bus=BUSES[1]
		add_child(player)
		fx.append(player)
	set_mix(part)

func _positional(key: String,p: Vector3,gain: float,reach: float) -> AudioStreamPlayer3D:
	var node := AudioStreamPlayer3D.new()
	node.name="29_"+key
	node.stream=tones[key]
	node.unit_size=7.9
	node.max_distance=reach
	node.volume_db=gain
	node.max_db=gain+1
	node.position=p
	node.bus=BUSES[0]
	add_child(node)
	sources.append(node)
	return node

func set_mix(mask: Array) -> void:
	part=mask.duplicate()
	for i in 3:
		var index:=AudioServer.get_bus_index(BUSES[i])
		if index>=0:
			AudioServer.set_bus_mute(index,not part[i])

func cue(key: String) -> void:
	if key not in tones or not part[1]:
		return
	var player: AudioStreamPlayer=fx[unit]
	player.stop()
	player.stream=tones[key]
	player.pitch_scale=1.0
	if key=="step":
		steps+=1
		player.volume_db=-15.2
		player.pitch_scale=0.935+0.102*(steps%2)
	else:
		player.volume_db=-8.3 if key!="paper" else -16.0
	if output:
		player.play()
	unit=(unit+1)%fx.size()

func listen(angle: float,p: Vector3) -> void:
	var count:=floori(angle*24.0/TAU)
	if beat!=count and p.distance_to(paddle.position)<42 and part[0]:
		paddle.pitch_scale=.93+0.056*sin(count*1.384)
		if output:
			paddle.play()
	beat=count

func stop_all() -> void:
	output=false
	for player in sources+fx+[song]:
		if is_instance_valid(player):
			player.stop()

func _exit_tree() -> void:
	stop_all()
	for bus in previous_mask:
		var index:=AudioServer.get_bus_index(bus)
		if index>=0:
			AudioServer.set_bus_mute(index,previous_mask[bus])
