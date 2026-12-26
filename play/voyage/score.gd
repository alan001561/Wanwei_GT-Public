extends Node

var voices: Array[AudioStreamPlayer] = []
var clips := {}
var index := 0
var side := 0

func _ready() -> void:
	for channel in ["Ambience","Music","SFX"]:
		if AudioServer.get_bus_index(channel)==-1:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count-1,channel)
	for kind in ["wood","hard","water"]:
		clips[kind]=[
			load("res://voyage/sound/default_%s_footstep.1.ogg"%kind),
			load("res://voyage/sound/default_%s_footstep.2.ogg"%kind)]
	for i in range(6):
		var voice := AudioStreamPlayer.new()
		voice.bus = "SFX"
		add_child(voice)
		voices.append(voice)
	if DisplayServer.get_name()!="headless":
		_loop("Ambience",preload("res://voyage/sound/tide.wav"),-12)
		_loop("Music",preload("res://voyage/sound/return.wav"),-14)

func _loop(bus: String, track: AudioStreamWAV, level: float) -> void:
	var player := AudioStreamPlayer.new()
	add_child(player)
	player.bus = bus
	track.loop_mode = AudioStreamWAV.LOOP_FORWARD
	track.loop_end = roundi(track.get_length()*track.mix_rate)
	player.stream = track
	player.volume_db = level
	player.play()

func _play(sound: AudioStream, level: float, pitch: float) -> void:
	if DisplayServer.get_name()=="headless":
		return
	var voice := voices[index]
	index = (index+1)%voices.size()
	voice.stream=sound
	voice.volume_db=level
	voice.pitch_scale=pitch
	voice.play()

func cue(strong := false) -> void:
	_play(preload("res://voyage/sound/chime.wav"),-10 if strong else -19,1.0 if strong else 1.25)

func foot(kind: String) -> void:
	side=1-side
	_play(clips[kind][side],-13,randf_range(.93,1.06))
