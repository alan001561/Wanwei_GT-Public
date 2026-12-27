extends Node

const BUS_DB := {"Ambience": -24.0, "Music": -21.0, "SFX": -4.0}
const VOICES := 8
const RATE := 22050

var ambience_player: AudioStreamPlayer
var music_player: AudioStreamPlayer
var cue_player: AudioStreamPlayer
var effects: Array[AudioStreamPlayer] = []
var tones := {}
var next_voice := 0
var audio_enabled := true

func _ready() -> void:
	if DisplayServer.get_name() == "headless" and AudioServer.get_driver_name() == "Dummy":
		audio_enabled = false
		return
	for bus in BUS_DB:
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			var index := AudioServer.bus_count - 1
			AudioServer.set_bus_name(index, bus)
			AudioServer.set_bus_volume_db(index, BUS_DB[bus])
	ambience_player = _voice("Ambience", "Turbine")
	ambience_player.stream = _turbine_loop()
	ambience_player.play()
	music_player = _voice("Music", "Score")
	music_player.stream = preload("res://assets/external/godot_forest_loop.ogg")
	music_player.play()
	cue_player = _voice("Music", "WaveCue")
	for i in range(VOICES):
		effects.append(_voice("SFX", "Effect%d" % i))

func _exit_tree() -> void:
	stop_all()

func stop_all() -> void:
	audio_enabled = false
	for child in get_children():
		if child is AudioStreamPlayer:
			child.stop()
			child.stream = null
	tones.clear()

func _voice(bus: String, label: String) -> AudioStreamPlayer:
	var voice := AudioStreamPlayer.new()
	voice.name = label
	voice.bus = bus
	add_child(voice)
	return voice

# The bus survives a scene reload. Adjust only this layer and keep the mix
# for the next sortie without touching any on-disk player settings.
func cycle_volume(bus: String) -> int:
	var index := AudioServer.get_bus_index(bus)
	if index < 0 or not BUS_DB.has(bus):
		return 0
	var relative: float = AudioServer.get_bus_volume_db(index) - BUS_DB[bus]
	var gain := 1.0
	if not AudioServer.is_bus_mute(index):
		gain = 0.5 if relative > -3.0 else (0.25 if relative > -9.0 else 0.0)
	AudioServer.set_bus_mute(index, gain == 0.0)
	if gain > 0.0:
		AudioServer.set_bus_volume_db(index, BUS_DB[bus] + linear_to_db(gain))
	return roundi(100.0 * gain)

func play_sfx(frequency: float, duration: float, volume: float) -> void:
	if not audio_enabled:
		return
	var player := effects[next_voice]
	next_voice = (next_voice + 1) % VOICES
	player.stream = _tone(frequency, duration, volume)
	player.play()

func play_music_pulse(frequency: float) -> void:
	if not audio_enabled:
		return
	cue_player.stream = _tone(frequency, 0.28, 0.55)
	cue_player.play()

func _turbine_loop() -> AudioStreamWAV:
	# Integer periods across the seam, with a slow compressor beat.
	var samples := RATE * 2
	var pcm := PackedByteArray()
	pcm.resize(samples * 2)
	for i in range(samples):
		var phase := TAU * float(i) / RATE
		var drone := sin(phase * 96.0) * 0.32 + sin(phase * 144.5) * 0.13 + sin(phase * 288.0) * 0.07
		pcm.encode_s16(i * 2, int(drone * (0.8 + 0.2 * sin(phase * 0.5)) * 32767.0))
	var stream := _wav(pcm)
	stream.loop_end = samples
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	return stream

func _tone(frequency: float, duration: float, volume: float) -> AudioStreamWAV:
	var key := Vector3(frequency, duration, volume)
	if tones.has(key):
		return tones[key]
	var samples := int(duration * RATE)
	var pcm := PackedByteArray()
	pcm.resize(samples * 2)
	for i in range(samples):
		var t := float(i) / RATE
		var envelope := minf(1.0, t * 500.0) * (1.0 - float(i) / samples)
		var phase := TAU * frequency * t
		var sample := (sin(phase) + 0.18 * sin(phase * 2.0)) * envelope * volume
		pcm.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 32767.0))
	tones[key] = _wav(pcm)
	return tones[key]

func _wav(pcm: PackedByteArray) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = pcm
	return stream

