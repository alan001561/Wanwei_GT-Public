extends "verify.gd"

const Score = preload("res://districts/glass_deep/19_emberkiln/19_score.gd")
const Story = preload("res://districts/glass_deep/19_emberkiln/19_memories.gd")
var bus_layout: Array = []
var before_turn: Dictionary = {}
var shape: AABB
var angle := 0.0
var registry: Dictionary = {}

func _layout() -> Array:
	var names := []
	for i in range(AudioServer.bus_count):
		names.append([AudioServer.get_bus_name(i),AudioServer.get_bus_volume_db(i),AudioServer.is_bus_mute(i)])
	return names

func _pcm(audio: Node3D) -> void:
	var bytes := 0
	var delta_max := 0
	for title in Score.LOOPS+Score.CUES:
		var clip: AudioStreamWAV = audio.bank[title]
		var raw := clip.data
		var context := HashingContext.new()
		context.start(HashingContext.HASH_SHA256)
		context.update(raw)
		var sha := context.finish().hex_encode()
		expect(not registry.has(sha),"原件独立 "+title)
		registry[sha] = title
		expect(clip.mix_rate==22050 and not clip.stereo and clip.format==AudioStreamWAV.FORMAT_16_BITS,"单声道 16 位 "+title)
		var frames := raw.size()>>1
		var loop: bool = title in Score.LOOPS
		if loop:
			expect(clip.loop_mode==AudioStreamWAV.LOOP_FORWARD and clip.loop_begin==0 and clip.loop_end==frames,"循环点 "+title)
		else:
			expect(clip.loop_mode==AudioStreamWAV.LOOP_DISABLED,"一次性 "+title)
		var jump := absi(raw.decode_s16(raw.size()-2)-raw.decode_s16(0))
		delta_max = maxi(delta_max,jump)
		expect(jump<=1,"无接缝突跳 "+title)
		var peak := 0
		var power := 0.0
		var bias := 0.0
		var pass_power := 0.0
		var bottom := 0.0
		var top := 0.0
		var attack := -1
		for j in range(frames):
			var v := raw.decode_s16(j*2)
			if attack<0 and absi(v)>220:
				attack = j
			peak = maxi(peak,absi(v))
			power += float(v)*v
			bias += v
			# 仅模拟窄带单声道。两级一阶低通相减，观察 300 至 4300 Hz 邻域能量。
			bottom += 0.08194*(v-bottom)
			top += 0.7063*(v-top)
			pass_power += (top-bottom)*(top-bottom)
		var narrow := sqrt(pass_power/frames)/32768.0
		var rms := sqrt(power/frames)/32768.0
		expect(peak>=7200 and peak<27100 and rms>0.008 and absf(bias/frames)<30.0,"有声、无削峰、直流余量 "+title)
		expect(narrow>0.002,"窄带仍有能量 "+title)
		if not loop:
			expect(attack>=0 and float(attack)/22050<0.082,"操作起音 "+title)
		print("PCM %s | %d 帧 | 峰 %d | 均方根 %.5f | 窄带 %.5f | 直流 %.3f | 首尾差 %d | 起音 %.2f ms | %s" %
			[title,frames,peak,rms,narrow,bias/frames,jump,attack/22.05,sha])
		bytes += raw.size()
	print("内存合成 · ",registry.size()," 段，",bytes," 字节，最大首尾量化差 ",delta_max,"，单声道窄带为计算模拟")

func _mixing() -> bool:
	var z = guest.district
	var a = z.sound
	expect(_layout()==bus_layout and a.route_lines.size()==3,"三组节点，宿主总线不变")
	expect(a.beds.size()==4 and a.tone.size()==6,"四床声、独立轮轴与脚步、四路落响")
	for loop in a.beds:
		expect(loop.playing and not loop.stream_paused and loop.volume_db<=-13,"循环实际启动 "+loop.name)
	for i in range(3):
		var code := [KEY_F6,KEY_F7,KEY_F8][i] as Key
		tap(code)
		expect(is_equal_approx(a.gain[i],0.45),"单路半音量 "+str(i))
		tap(code)
		expect(a.gain[i]==0,"单路关 "+str(i))
		for n in range(4):
			expect(a.beds[n].stream_paused==(i==(2 if n==3 else 0)),"分路互不干扰 "+str([i,n]))
		if i==1:
			expect(not a.emit_cue("泥",P.O),"静音拒触发")
		tap(code)
		expect(a.gain[i]==1.0,"单路开 "+str(i))
	tap(KEY_V)
	for loop in a.beds:
		expect(loop.stream_paused and loop.volume_db<=-79.0,"全静音 "+loop.name)
	var prev: Dictionary = a.counts.duplicate()
	expect(not a.emit_cue("铃",P.O) and a.counts==prev,"静音不挂等待重播")
	pad(JOY_BUTTON_RIGHT_STICK)
	expect(not a.muted and a.counts==prev,"手柄还音不补播")
	guest.notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT)
	expect(a.asleep and a.beds[0].stream_paused,"失焦静音")
	guest.notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_IN)
	expect(not a.asleep and not a.beds[0].stream_paused,"回焦还音")
	z.set_focus(Story.stop(3))
	z.advance_local(3.0)
	var water: float = a.levels[1]
	z.set_focus(Story.stop(4))
	z.advance_local(3.0)
	expect(water>a.levels[1]+0.05 and a.levels[2]>0.04,"涧水和火床随地点交替")
	print("分路 · 西涧水声 %.4f → 东脊 %.4f，东脊火床 %.4f，宿主总线数 " % [water,a.levels[1],a.levels[2]],bus_layout.size())
	z.set_focus(P.O)
	return issues.is_empty()

func _cut() -> bool:
	var z = guest.district
	if not work(0,1) or not go(1):
		return false
	expect(z.sound.counts.get("石步",0)>2 and z.sound.counts.get("泥")==1,"真实实走触发石步与取泥")
	tap(KEY_E)
	tap(KEY_E)
	z.advance_local(1.137)
	tap(KEY_F5)
	before_turn = z.snapshot()
	angle = z.rooms.wheel.rotation.y
	shape = z.workpiece.mesh.get_aabb()
	print("轮轴切出 · ",before_turn.elapsed," ms，角度 ",angle,"，坯体 ",shape)
	return expect(z.sound.counts.get("轮")==1 and before_turn.elapsed==1137,"轮轴仅触发一次")

func _listen() -> bool:
	var z = guest.district
	var a = z.sound
	if not expect(z.snapshot()==before_turn and shape==z.workpiece.mesh.get_aabb() and is_equal_approx(angle,z.rooms.wheel.rotation.y),"手轮角和在制坯身恢复"):
		return false
	# 无窗口播放器位置只用于验证接续请求。听感和设备延迟不能由此推断。
	var pos: float = a.wheel.get_playback_position()
	print("轮轴复入 · 进度 ",z.batch.elapsed," ms，播放头 %.3f s，初始计数 " % pos,a.counts)
	expect(a.wheel.playing and a.counts.is_empty() and pos>=1.10 and pos<2.35,"轮轴接回剩余时长，无动作重发")
	z.advance_local(1.213)
	expect(z.batch.phase==Batch.Phase.SHAPED and not a.wheel.playing,"拉坯完成停声")
	for index in [2,3,4,5,6]:
		if not go(index):
			return false
		var name: String = a.ACTION[index]
		var count: int = a.counts.get(name,0)
		tap(KEY_E)
		tap(KEY_E)
		expect(a.counts.get(name)==count+1,"动作起音一次 "+name)
		if index==3:
			z.advance_local(9.55)
			expect(a.counts.get("退火")==1,"退火声")
			z.advance_local(4.8)
		else:
			z.advance_local(0.74)
	if not go(7):
		return false
	for j in range(5):
		tap(KEY_C)
		tap(KEY_C)
	expect(a.counts.get("铃")==1,"回礼铃只响一次")
	var mark: Dictionary = a.counts.duplicate()
	var state: Dictionary = z.snapshot()
	z.restore(state)
	expect(a.counts==mark and a.last_sound=="" and not z.inspect_home(),"还原后无补响")
	for i in range(11):
		var name: String = Story.ROWS[i][7]
		z.set_focus(Story.stop(i))
		var n: int = a.counts.get(name,0)
		expect(z.inspect_site(i) and not z.inspect_site(i) and a.counts.get(name)==n+1,"沿途提示音 "+name)
	z.set_focus(P.HOME)
	expect(z.snapshot().seen==4095 and z.batch.issued==1,"十二记忆不另发物")
	print("复入后回放请求 ",a.counts)
	tap(KEY_E)
	expect(a.asleep and a.beds[3].stream_paused,"归灯暂停")
	tap(KEY_E)
	expect(not a.asleep and not a.beds[3].stream_paused,"继续行走还音")
	z.set_process(false)
	return issues.is_empty()

func _run() -> void:
	if DisplayServer.get_name()!="headless":
		quit(2)
		return
	bus_layout = _layout()
	scene = load(DemoPath)
	key = str(Time.get_unix_time_from_system()*1000.0 as int)+str(OS.get_process_id()%10000)
	var passed: bool = await boot()
	if passed:
		_pcm(guest.district.sound)
		passed = _mixing() and _cut()
	await close_guest()
	if passed:
		passed = await boot() and _listen()
		await close_guest()
	expect(_layout()==bus_layout,"卸载后宿主音频布局不变")
	print("声音回归 · 核验 ",checks," 项 · 失败 ",issues.size()," · ",issues)
	if passed and issues.is_empty() and registry.size()==17:
		print("19_AUDIO_OK")
		quit(0)
	else:
		quit(1)
