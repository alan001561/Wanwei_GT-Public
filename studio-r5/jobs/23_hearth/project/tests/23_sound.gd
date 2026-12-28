extends SceneTree

## 声库解码、循环边界、事件与增益回归。Dummy 驱动不作听感或延时结论。
const Region = preload("res://districts/glass_deep/23_hearth/module.tscn")
const Walk = preload("res://districts/glass_deep/23_hearth/23_walk.gd")
const ROOT := "res://districts/glass_deep/23_hearth/"
const LOOPS := {"market": 12, "fire": 8, "strings": 24}
const CUES := ["pick", "plate", "sizzle", "feast", "move", "pack", "step", "bowl"]
var r
var mix
var checks := 0
var bad := 0
var unique := {}

func _initialize() -> void:
	if DisplayServer.get_name() != "headless" or "--test-isolation" not in OS.get_cmdline_user_args():
		quit(2)
		return
	call_deferred("_run")

func _check(ok: bool, detail: String) -> bool:
	checks += 1
	if not ok:
		bad += 1
		print("23 音频异常　", detail)
	return ok

func _pcm() -> void:
	var score: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ROOT+"23_hearth.score23"))
	var f := FileAccess.open(ROOT+"23_hearth.mix23", FileAccess.READ)
	var end := 8
	_check(f.get_buffer(4).get_string_from_ascii() == "H23A" and f.get_32() == 1, "文件头")
	for name in score:
		var s: Dictionary = score[name]
		_check(s.offset == end and s.size > 0 and s.bytes > 0, name + " 声库偏移")
		end += int(s.size)
		if not _check(mix.clips.has(name) and (LOOPS.has(name) or name in CUES), name + " 引擎实例"):
			continue
		var clip: AudioStreamWAV = mix.clips[name]
		var data := clip.data
		var n := data.size() / 2
		var hash := HashingContext.new()
		hash.start(HashingContext.HASH_SHA256)
		hash.update(data)
		var fingerprint := hash.finish().hex_encode()
		_check(data.size() == s.bytes and fingerprint == s.sha256 and not unique.has(fingerprint), name + " 原始采样摘要或长度")
		unique[fingerprint] = name
		_check(clip.format == AudioStreamWAV.FORMAT_16_BITS and clip.mix_rate == 22050 and not clip.stereo and absf(clip.get_length() - n/22050.0) < .0001, name + " 不是预期单声道")
		if name in LOOPS:
			_check(s.loop and clip.loop_mode == AudioStreamWAV.LOOP_FORWARD and clip.loop_begin == 0 and clip.loop_end == n and n == int(LOOPS[name])*22050, name + " 循环端点")
		else:
			_check(not s.loop and clip.loop_mode == AudioStreamWAV.LOOP_DISABLED, name + " 动作误循环")
		var peak := 0
		var squares := 0.0
		var bias := 0.0
		for i in range(n):
			var amp := data.decode_s16(i * 2)
			peak = maxi(peak, absi(amp))
			squares += amp * amp
			bias += amp
		var rms := sqrt(squares/n)
		var seam := absi(data.decode_s16(0) - data.decode_s16((n-1)*2))
		_check(peak > 300 and peak < 31000 and rms > 50 and absf(bias / n) < 150 and seam <= 64, name + " 峰值、直流偏移或接缝")
		if name in CUES:
			_check(data.decode_s16(0) == 0 and data.decode_s16((n-1)*2) == 0, name + " 短音头尾未归零")
		print("23 采样　%-8s %.4f 秒　峰值 %d　均方根 %.1f　首尾差 %d　均值 %.2f" % [name, n/22050.0, peak, rms, seam, bias/n])
	_check(end == f.get_length() and unique.size() == 11 and score.size() == 11 and mix.clips.size() == 11, "声库尾或去重数")
	f.close()

func _muted() -> bool:
	for track in mix.ambience + mix.actions + [mix.song]:
		if track.volume_db > -95.0:
			return false
	return true

func _routing() -> void:
	var bus_count := AudioServer.bus_count
	_check(mix.song.stream == mix.clips.strings and mix.ambience[0].stream == mix.clips.market and mix.ambience[1].stream == mix.clips.fire, "分路绑定")
	r.set_focus(Vector3(-32,-228,116))
	var market: Vector2 = mix.gain
	r.set_focus(Vector3(-32,-218,32))
	var alley: Vector2 = mix.gain
	r.set_focus(Vector3(-32,-198,-108))
	var stove: Vector2 = mix.gain
	r.set_focus(Vector3(-500,-228,0))
	var trail: Vector2 = mix.gain
	_check(market.x > alley.x and alley.y > market.y and stove.y > alley.y and trail.x < market.x and trail.y < alley.y, "声场层次")
	print("23 水市与炉火增益　水市 ", market, "　火巷 ", alley, "　灶前 ", stove, "　山道 ", trail)
	for key in CUES:
		var n: int = mix.next_voice
		mix.play(key, 1.6)
		var track: AudioStreamPlayer = mix.actions[n]
		_check(mix.next_voice == (n+1)%5 and track.stream == mix.clips[key] and absf(track.pitch_scale - 1.35) < .0001 and track.volume_db > -30, "短音轮转 " + key)
	var old: int = mix.next_voice
	mix.play("strings")
	mix.play("unknown")
	mix.play("step", NAN)
	_check(mix.next_voice == old, "非法声音占用了短音通道")
	var original: Vector3 = mix.volumes
	var song_db: float = mix.song.volume_db
	var market_db: float = mix.ambience[0].volume_db
	var cue_db: float = mix.actions[0].volume_db
	mix.set_levels(original.x, original.y/2, original.z)
	_check(is_equal_approx(mix.song.volume_db, song_db) and is_equal_approx(mix.ambience[0].volume_db, market_db) and absf(mix.actions[0].volume_db - cue_db + 6.0206) < .01, "动作减半串到环境或音乐")
	mix.set_levels(0, 1, 0)
	_check(mix.ambience[0].volume_db < -95 and mix.song.volume_db < -95 and mix.actions[0].volume_db > -30, "静音环境和音乐")
	mix.set_levels(1, 0, 1)
	mix.play("step")
	_check(mix.next_voice == old and mix.actions[0].volume_db < -95 and mix.song.volume_db > -30 and mix.ambience[0].volume_db > -40, "静音动作")
	mix.set_levels(original.x, original.y, original.z)
	mix.mute(true)
	mix.play("step")
	_check(_muted() and mix.next_voice == old, "静音后仍有声部")
	mix.set_focus_active(false)
	mix.mute(false)
	_check(_muted(), "失焦期间恢复声音")
	mix.set_focus_active(true)
	_check(not _muted() and is_equal_approx(mix.song.volume_db, song_db), "复焦后混音丢失")
	for p in [Vector3(2048,-228,0), Vector3(0,-96,0), Vector3(0,-228,2048)]:
		r.set_focus(p)
		_check(_muted(), "越过右开边界仍发声")
	r.set_focus(Vector3(-2048,-312,672))
	_check(mix.active_here and not _muted(), "西侧左闭边界被误静音")
	r.set_focus(Vector3(-32,-228,116))
	var pick := Walk.vec(r.by_id["23_hearth_crop_0"].position)
	r.interact(pick)
	_check(mix.actions[old].stream == mix.clips.pick and mix.next_voice == (old+1)%5, "真实取物事件与短音脱节")
	r.interact(pick)
	_check(mix.next_voice == (old+1)%5, "重复领取仍播放成功音")
	_check(bus_count == AudioServer.bus_count, "修改了共享混音总线")

func _run() -> void:
	var buses := AudioServer.bus_count
	r = Region.instantiate()
	r.low = true
	root.add_child(r)
	mix = r.audio
	if _check(r.initialized and mix.actions.size() == 5 and mix.ambience.size() == 2 and mix.song != null, "初始化"):
		_pcm()
		_routing()
	r.queue_free()
	await process_frame
	_check(AudioServer.bus_count == buses, "实例卸载后改变了共享总线")
	print("23 声音结果　唯一原声 %d　检查 %d　异常 %d　驱动 %s　未作设备听测" % [unique.size(), checks, bad, AudioServer.get_driver_name()])
	quit(0 if bad == 0 and unique.size() == 11 else 1)
