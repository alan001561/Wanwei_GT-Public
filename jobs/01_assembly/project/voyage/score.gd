extends Node

const LAYERS := [&"Ambience", &"Music", &"SFX"]
const TAP := preload("res://voyage/sound/bell_tap.wav")
const PAIR := preload("res://voyage/sound/bell_pair.wav")
const STEP_GAIN := {"wood": -13.0, "hard": -12.0, "water": -10.5}
# 顺序与航程的步行、驾船、观景及五种天气一致。
enum {WALK, SAIL, VIEW}
const TIDE_DB := [-12.0, -10.5, -18.0]
const MUSIC_DB := [-14.0, -15.0, -11.5]
const SKY_SURF := [0.0, -1.5, -4.0, -3.0, -2.0]
const SKY_MUSIC := [0.0, 1.0, 1.5, -1.5, -2.0]
const PHONE_EQ := {
	&"Ambience": [-12.0, -7.0, 0.0, 2.5, 1.0, -2.0],
	&"Music": [-10.0, -4.0, 0.0, -1.0, -1.5, -2.0],
	&"SFX": [-10.0, -5.0, 0.0, 1.5, 1.0, -2.0],
}

var voices: Array[AudioStreamPlayer] = []
var clips := {}
var index := 0
var side := 0
var _host
var _follow := true
var _mode := WALK
var _speed := 0.0
var _sky := 0
var _shelter := 0.0
var _eq := {}
var _tide: AudioStreamPlayer
var _rain: AudioStreamPlayer
var _wake: AudioStreamPlayer
var _music: AudioStreamPlayer
var _bell: AudioStreamPlayer
var _cue_wait := 0.0
var _duck_time := 0.0
var _duck_db := 0.0
var _step_wait := 0.0

func _ready() -> void:
	for channel in LAYERS:
		if AudioServer.get_bus_index(channel) == -1:
			AudioServer.add_bus()
			var slot := AudioServer.bus_count - 1
			AudioServer.set_bus_name(slot, channel)
			AudioServer.set_bus_send(slot, &"Master")
	var parent := get_parent()
	if "mode" in parent and "cruise" in parent and "weather" in parent:
		_host = parent
	for kind in STEP_GAIN:
		clips[kind] = [
			load("res://voyage/sound/default_%s_footstep.1.ogg" % kind),
			load("res://voyage/sound/default_%s_footstep.2.ogg" % kind)]
	for i in 6:
		voices.append(_player(&"SFX"))
	_bell = _player(&"SFX")
	_tide = _loop(&"Ambience", preload("res://voyage/sound/tide.wav"), TIDE_DB[WALK])
	_rain = _loop(&"Ambience", preload("res://voyage/sound/deck_rain.wav"), -80.0)
	_wake = _loop(&"SFX", preload("res://voyage/sound/bow_wake.wav"), -80.0)
	_music = _loop(&"Music", preload("res://voyage/sound/return.wav"), MUSIC_DB[WALK])
	set_phone_mix(OS.has_feature("mobile"))


func _player(bus: StringName) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	add_child(player)
	player.bus = bus
	return player


func _loop(bus: StringName, track: AudioStreamWAV, level: float) -> AudioStreamPlayer:
	var player := _player(bus)
	var loop := track.duplicate() as AudioStreamWAV
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_end = roundi(loop.get_length() * loop.mix_rate)
	player.stream = loop
	player.volume_db = level
	player.play()
	return player


## 用户推子只作用于总线。航速、天气与提示避让只作用于播放器。
func set_layer_gain_db(layer: StringName, db: float) -> bool:
	var slot := AudioServer.get_bus_index(layer)
	if layer not in LAYERS or slot < 0 or not is_finite(db):
		return false
	AudioServer.set_bus_volume_db(slot, clampf(db, -60.0, 0.0))
	return true


func set_layer_muted(layer: StringName, muted: bool) -> bool:
	var slot := AudioServer.get_bus_index(layer)
	if layer not in LAYERS or slot < 0:
		return false
	AudioServer.set_bus_mute(slot, muted)
	if muted and layer == &"SFX":
		_duck_time = 0.0
	return true


func set_phone_mix(enabled: bool) -> void:
	for layer in LAYERS:
		var slot := AudioServer.get_bus_index(layer)
		if slot < 0 or _eq.has(layer) == enabled:
			continue
		if enabled:
			var effect := AudioEffectEQ6.new()
			for band in effect.get_band_count():
				effect.set_band_gain_db(band, PHONE_EQ[layer][band])
			AudioServer.add_bus_effect(slot, effect, 0)
			_eq[layer] = effect
		else:
			for i in AudioServer.get_bus_effect_count(slot):
				if AudioServer.get_bus_effect(slot, i) == _eq[layer]:
					AudioServer.remove_bus_effect(slot, i)
					break
			_eq.erase(layer)


func _exit_tree() -> void:
	set_phone_mix(false)


## 自定义场景可接管混音。速度单位为米/秒，倒船按绝对值处理。
func set_context(mode: int, speed_mps: float, weather: int, shelter := 0.0) -> bool:
	if mode < WALK or mode > VIEW or weather < 0 or weather >= SKY_SURF.size():
		return false
	if not is_finite(speed_mps) or not is_finite(shelter):
		return false
	_follow = false
	_update_context(mode, speed_mps, weather, shelter)
	return true


func follow_voyage() -> void:
	_follow = true


func _update_context(mode: int, speed_mps: float, weather: int, shelter: float) -> void:
	_mode = mode
	_speed = clampf(absf(speed_mps) / 30.0, 0.0, 1.0) if mode == SAIL else 0.0
	_sky = weather
	_shelter = clampf(shelter, 0.0, 1.0)


func _fade(player: AudioStreamPlayer, target: float, weight: float) -> void:
	var gain := lerpf(player.volume_linear, target, weight)
	player.volume_linear = target if absf(gain - target) < .00005 else gain


func _process(dt: float) -> void:
	if _follow and _host != null:
		var shelter := 0.0
		if _host.mode == WALK and "INN" in _host and "pos" in _host:
			shelter = 1.0 - smoothstep(2.0, 10.0, _host.pos.distance_to(_host.INN))
		_update_context(_host.mode, _host.cruise, _host.weather, shelter)
	_step_wait = maxf(_step_wait - dt, 0.0)
	_cue_wait = maxf(_cue_wait - dt, 0.0)
	_duck_time = maxf(_duck_time - dt, 0.0)
	var swell := 1.0 - exp(-dt * 5.0)
	var tide_db: float = TIDE_DB[_mode] + SKY_SURF[_sky] - 8.0 * _shelter
	_fade(_tide, db_to_linear(tide_db), swell)
	_fade(_rain, db_to_linear(-15.5 - 12.0 * _shelter) if _sky == 4 else 0.0, swell)
	_fade(_wake, db_to_linear(-12.5) * pow(_speed, .78), 1.0 - exp(-dt * 8.0))
	_wake.pitch_scale = lerpf(_wake.pitch_scale, .78 + .48 * _speed, swell)
	var music_db: float = MUSIC_DB[_mode] + SKY_MUSIC[_sky] + _shelter
	var ducking := _duck_time > 0.0
	_fade(_music, db_to_linear(music_db - (_duck_db if ducking else 0.0)),
		1.0 - exp(-dt * (62.0 if ducking else 5.0)))


func _play(sound: AudioStream, level: float, pitch: float, splash := false) -> void:
	var voice := voices[index]
	index = (index + 1) % voices.size()
	voice.stream = sound
	voice.pitch_scale = pitch
	if not splash:
		voice.volume_db = level
		voice.play()
		return
	# 原水花两版的主浪都在约 0.4 秒后。避开安静的前段，防止多次触发堆积两秒长尾。
	voice.volume_linear = 0.0
	voice.play(.38)
	var envelope := create_tween().set_trans(Tween.TRANS_SINE)
	envelope.tween_property(voice, "volume_linear", db_to_linear(level), .018)
	envelope.tween_interval(.14)
	envelope.tween_property(voice, "volume_linear", 0.0, .28)
	envelope.tween_callback(voice.stop)


func cue(strong := false) -> void:
	var slot := AudioServer.get_bus_index(&"SFX")
	if slot < 0 or AudioServer.is_bus_mute(slot):
		return
	if _cue_wait > 0.0 and (not strong or _bell.stream == PAIR):
		return
	_bell.stream = PAIR if strong else TAP
	_bell.volume_db = -9.0 if strong else -14.0
	_bell.play()
	_cue_wait = .30 if strong else .12
	_duck_db = (6.0 if strong else 3.0) * db_to_linear(minf(0.0, AudioServer.get_bus_volume_db(slot)))
	_duck_time = .26 if strong else .10


func foot(kind: String) -> void:
	if not clips.has(kind) or _step_wait > 0.0:
		return
	side = 1 - side
	_step_wait = .27 if kind == "water" else .085
	var pitch := (.96 if side else 1.04) + (.09 * _speed if kind == "water" else 0.0)
	_play(clips[kind][side], STEP_GAIN[kind], pitch, kind == "water")
