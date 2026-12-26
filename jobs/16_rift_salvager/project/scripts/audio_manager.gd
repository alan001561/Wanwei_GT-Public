extends Node

var ambience_player: AudioStreamPlayer
var music_player: AudioStreamPlayer
var sfx_bus_index := -1
var audio_enabled := true

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		audio_enabled = false
		return
	_ensure_bus("Ambience")
	_ensure_bus("Music")
	_ensure_bus("SFX")
	ambience_player = AudioStreamPlayer.new()
	ambience_player.name = "AmbienceLayer"
	ambience_player.stream = load("res://assets/external/godot_forest_loop.ogg")
	ambience_player.volume_db = -30.0
	ambience_player.bus = "Ambience"
	add_child(ambience_player)
	ambience_player.play()
	music_player = AudioStreamPlayer.new()
	music_player.name = "MusicLayer"
	music_player.volume_db = -26.0
	music_player.bus = "Music"
	add_child(music_player)

func _exit_tree() -> void:
	if is_instance_valid(ambience_player):
		ambience_player.stop()
		ambience_player.stream = null
	if is_instance_valid(music_player):
		music_player.stop()
		music_player.stream = null
	for child in get_children():
		if child is AudioStreamPlayer:
			child.stop()
			child.stream = null
			child.queue_free()

func _ensure_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) == -1:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, bus_name)

func play_sfx(frequency: float, duration: float, volume: float) -> void:
	if not audio_enabled:
		return
	var stream := _tone(frequency, duration, volume)
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.bus = "SFX"
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()

func play_music_pulse(frequency: float) -> void:
	if not audio_enabled:
		return
	var stream := _tone(frequency, 0.28, 0.045)
	music_player.stream = stream
	music_player.play()

func _tone(frequency: float, duration: float, volume: float) -> AudioStreamWAV:
	var sample_rate := 22050
	var samples := int(duration * sample_rate)
	var pcm := PackedByteArray()
	pcm.resize(samples * 2)
	for i in range(samples):
		var t := float(i) / sample_rate
		var envelope: float = 1.0 - (float(i) / float(max(1, samples)))
		var sample: float = sin(TAU * frequency * t) * envelope * volume
		var value := int(clamp(sample, -1.0, 1.0) * 32767.0)
		pcm[i * 2] = value & 0xff
		pcm[i * 2 + 1] = (value >> 8) & 0xff
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.data = pcm
	return stream

