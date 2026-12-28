extends Node

const DIR := "res://districts/glass_deep/23_hearth/"
const Walk = preload("res://districts/glass_deep/23_hearth/23_walk.gd")
const LOOPS := ["market", "fire", "strings"]
var clips := {}
var ambience := []
var actions := []
var song: AudioStreamPlayer
var next_voice := 0
var enabled := true
var volumes := Vector3(.72, .86, .48)
var gain := Vector2(.91,.19)
var active_here := true
var focused := true
var has_output := false
var strengths := PackedFloat32Array()

func _player(track: String) -> AudioStreamPlayer:
	var a := AudioStreamPlayer.new()
	a.name = "H23_" + track
	a.volume_db = -80
	add_child(a)
	return a

func prepare() -> void:
	has_output = AudioServer.get_driver_name() != "Dummy"
	var score: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR+"23_hearth.score23"))
	var f := FileAccess.open(DIR+"23_hearth.mix23",FileAccess.READ)
	if f == null or f.get_buffer(4).get_string_from_ascii() != "H23A" or f.get_32() != 1:
		push_error("23 声音文件头错误")
		return
	for key in score:
		var v: Dictionary = score[key]
		f.seek(int(v.offset))
		var bytes := f.get_buffer(int(v.size)).decompress(int(v.bytes),FileAccess.COMPRESSION_DEFLATE)
		if bytes.size() != int(v.bytes) or bytes.size() % 2 != 0 or bool(v.loop) != (key in LOOPS):
			push_error("23 声音长度或循环标记有误 " + str(key))
			return
		var clip := AudioStreamWAV.new()
		clip.format = AudioStreamWAV.FORMAT_16_BITS
		clip.mix_rate = int(v.rate)
		clip.stereo = false
		clip.data = bytes
		if v.loop:
			clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
			clip.loop_begin = 0
			clip.loop_end = bytes.size() / 2
		clips[key] = clip
	f.close()
	for k in ["market","fire"]:
		var a := _player(k)
		a.stream = clips[k]
		ambience.append(a)
		if has_output:
			a.play()
	for j in range(5):
		actions.append(_player("cue" + str(j)))
		strengths.append(0.0)
	song = _player("strings")
	song.stream = clips.strings
	if has_output:
		song.play()
	_mix()

func _mix() -> void:
	if not song:
		return
	var gate := 1.0 if enabled and active_here and focused else 0.0
	song.volume_db = linear_to_db(maxf(.00001,.23 * volumes.z * gate))
	song.stream_paused = gate == 0.0 or volumes.z == 0.0
	for i in range(2):
		ambience[i].volume_db = linear_to_db(maxf(.00001,gain[i] * .33 * volumes.x * gate))
		ambience[i].stream_paused = gate == 0.0 or volumes.x == 0.0
	for j in range(actions.size()):
		var a: AudioStreamPlayer = actions[j]
		a.volume_db = linear_to_db(maxf(.00001, strengths[j] * volumes.y * gate))
		if gate == 0.0 or volumes.y == 0.0:
			a.stop()

func set_levels(environment: float, feedback: float, music: float) -> void:
	if not Vector3(environment, feedback, music).is_finite():
		return
	volumes = Vector3(environment,feedback,music).clamp(Vector3.ZERO,Vector3.ONE)
	_mix()

func set_focus_active(value: bool) -> void:
	focused = value
	_mix()

func mute(value: bool) -> void:
	enabled = not value
	_mix()

func listen(p: Vector3) -> void:
	active_here = Walk.within(p)
	if active_here:
		var town := 1.0 - smoothstep(145.0, 240.0, maxf(absf(p.x), absf(p.z)))
		gain.x = .14 + .76 * town * (1.0 - smoothstep(0,13,absf(p.y+228.0)))
		gain.y = .08 + .69 * (1.0 - smoothstep(7,53,p.distance_to(Vector3(-32,-198,-111)))) + .38 * town * (1.0-smoothstep(4,11,absf(p.y+218.0)))
	_mix()

func play(key: String, pitch := 1.0) -> void:
	if not enabled or not active_here or not focused or not clips.has(key) or key in LOOPS or volumes.y <= 0.0 or not is_finite(pitch) or actions.is_empty():
		return
	var a: AudioStreamPlayer = actions[next_voice]
	a.stream = clips[key]
	a.pitch_scale = clampf(pitch,.76,1.35)
	strengths[next_voice] = .105 if key == "step" else .43
	a.volume_db = linear_to_db(volumes.y * strengths[next_voice])
	next_voice = (next_voice + 1) % actions.size()
	if has_output:
		a.play()

func _exit_tree() -> void:
	for a in ambience + actions:
		a.stop()
	if song:
		song.stop()
