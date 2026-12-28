extends Node3D

# 三路音量仅控制本实例的播放器。宿主卸载分区时不留下总线、播放器或回调。
const P = preload("19_plan.gd")
const Score = preload("19_score.gd")
const Batch = preload("19_batch.gd")
const ACTION := ["泥","轮","水","炭","盏","汤","添席"]
const GROUPS := ["环境","动作","乐声"]
var gain := [1.0,1.0,1.0]
var muted := false
var asleep := false
var bank: Dictionary
var beds: Array[AudioStreamPlayer] = []
var tone: Array[AudioStreamPlayer3D] = []
var gains: Array[float] = []
var counts: Dictionary = {}
var last_sound := ""
var last := Vector3.INF
var focus := P.O
var sector := -1
var step_phase := 0.0
var syllable := 0
var wheel: AudioStreamPlayer3D
var route_lines: Array = []
var levels := [0.0,0.0,0.0,0.0]
var turns := 0
var road: RefCounted
var stopped := false

func _enter_tree() -> void:
	if stopped:
		stopped = false
		asleep = false
		set_physics_process(true)
		var district := get_parent()
		if district.get("batch")!=null:
			call_deferred("resume_wheel",district.batch)

func build(parent: Node3D, ground: RefCounted) -> void:
	name = "19_窑街声场"
	parent.add_child(self)
	road = ground
	bank = Score.new().library()
	for i in range(3):
		var group := Node3D.new()
		group.name = "19_"+GROUPS[i]
		add_child(group)
		route_lines.append(group)
	for i in range(Score.LOOPS.size()):
		var stream := AudioStreamPlayer.new()
		stream.name = "19_"+Score.LOOPS[i]
		stream.stream = bank[Score.LOOPS[i]]
		stream.volume_db = -80.0
		route_lines[2 if i==3 else 0].add_child(stream)
		beds.append(stream)
	for i in range(6):
		var cue := AudioStreamPlayer3D.new()
		cue.name = "19_"+["轮轴","石步"][i] if i<2 else "19_落响_%d" % (i-1)
		cue.unit_size = 4.8
		cue.max_distance = 24.0 if i!=0 else 18.0
		cue.max_db = -2.0
		cue.attenuation_filter_cutoff_hz = 6400
		cue.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		route_lines[1].add_child(cue)
		tone.append(cue)
		gains.append(-14.0)
	wheel = tone[0]
	wheel.stream = bank["轮"]
	wheel.position = P.site(P.WORK[1])*Vector3(0,0.8,0.14)
	set_ear(P.O)
	# 宿主可能在同一帧装入、恢复再卸载。确认分区至少活过一个物理帧再开循环。
	set_physics_process(true)

func _physics_process(_delta: float) -> void:
	if not is_inside_tree() or stopped or asleep or is_queued_for_deletion() or get_parent().is_queued_for_deletion():
		return
	for stream in beds:
		stream.play()
	_mix()
	set_physics_process(false)

func set_ear(p: Vector3) -> void:
	focus = p
	if last.distance_squared_to(p)<64.0:
		return
	last = p
	var d := INF
	sector = -1
	if p.distance_squared_to(P.O+Vector3(0,-2,-30))<38.0*38.0:
		return
	for record in road.spans:
		var point := Geometry3D.get_closest_point_to_segment(p,record[2],record[3])
		var r := p.distance_squared_to(point)
		if r<d:
			sector = record[0]
			d = r

func level(index: int, amount: float) -> void:
	if index<0 or index>=3 or not is_finite(amount):
		return
	gain[index] = clampf(amount,0.0,1.0)
	_mix()

func quiet(enable: bool) -> void:
	muted = enable
	_mix()

func pause_scene(enable: bool) -> void:
	if asleep==enable:
		return
	asleep = enable
	_mix()

func _mix() -> void:
	for i in range(beds.size()):
		var bus := 2 if i==3 else 0
		var off: bool = muted or asleep or gain[bus]<=0.0
		if beds[i].stream_paused!=off:
			beds[i].stream_paused = off
		beds[i].volume_db = -80.0 if off else linear_to_db(maxf(0.0001,levels[i]*gain[bus]))
	for i in range(tone.size()):
		if muted or asleep or gain[1]<=0.0:
			if tone[i].playing:
				tone[i].stop()
			tone[i].volume_db = -80.0
		else:
			tone[i].volume_db = gains[i]+linear_to_db(gain[1])

func update(delta: float, hearth: RefCounted, darkness: float, forced := false) -> void:
	if asleep:
		return
	var water := 1.0-smoothstep(4.0,44.0,focus.distance_to(P.O+Vector3(17,-3,-23)))
	var fire := 1.0-smoothstep(3.0,62.0,focus.distance_to(P.site(P.WORK[3]).origin))
	if sector in [1,3,5,8]:
		water = maxf(water,0.72 if sector!=3 else 0.56)
	if sector in [2,7]:
		fire = maxf(fire,0.42)
	var target := [0.116+0.033*darkness,0.128*water,0.181*fire*(0.62+0.68*hearth.intensity()),
		(0.062+0.015*darkness)*(0.71 if hearth.phase in [Batch.Phase.TURN,Batch.Phase.GLOW] else 1.0)]
	var t := 1.0 if forced else 1.0-exp(-delta*3.5)
	for i in range(4):
		levels[i] = lerpf(levels[i],target[i],t)
	_mix()

func stop_all() -> void:
	if stopped:
		return
	stopped = true
	asleep = true
	set_physics_process(false)
	for voice in beds:
		voice.stream_paused = false
		voice.stop()
	for voice in tone:
		voice.stop()

func _exit_tree() -> void:
	stop_all()

func emit_cue(title: String, at: Vector3, pitch := 1.0, db := -12.5, offset := 0.0) -> bool:
	if muted or asleep or gain[1]<=0 or not title in Score.CUES or not at.is_finite() or not is_finite(pitch):
		return false
	var which := 0 if title=="轮" else (1 if title=="石步" else 2+syllable%4)
	if which>=2:
		syllable += 1
	var shot := tone[which]
	shot.position = at
	shot.stream = bank[title]
	shot.pitch_scale = clampf(pitch,0.55,1.6)
	gains[which] = db
	shot.volume_db = db+linear_to_db(gain[1])
	shot.play(offset)
	last_sound = title
	counts[title] = int(counts.get(title,0))+1
	return true

func act(which: int, order: RefCounted) -> void:
	var pitch := 1.0
	if which in [4,6]:
		pitch = clampf(sqrt(0.087/(float(P.FORMS[order.form][1])*0.001)),0.79,1.32)
	emit_cue(ACTION[which],P.site(P.WORK[which])*Vector3(0,0.946,0.25),pitch,-10.8)

func advance_phase(order: RefCounted) -> void:
	if order.phase==Batch.Phase.SHAPED:
		wheel.stop()
	elif order.phase==Batch.Phase.REST:
		emit_cue("退火",P.site(P.WORK[4])*Vector3(0,0.89,0))
	elif order.phase==Batch.Phase.READY:
		emit_cue("盏",P.site(P.WORK[4])*Vector3(0,0.89,0),1.18,-16.0)

func stride(meters: float) -> void:
	if meters<=0.0 or not is_finite(meters):
		return
	step_phase += minf(meters,1.0)
	var gap := 0.764 if meters<0.103 else 1.109
	if step_phase>=gap:
		step_phase = fmod(step_phase,gap)
		turns += 1
		var pitch := (0.915 if turns%2 else 1.03)+0.024*cos(turns*4.12)
		emit_cue("石步",focus+Vector3.UP*0.11,pitch,-21.5)

func resume_wheel(order: RefCounted) -> void:
	if order.phase!=Batch.Phase.TURN or muted or asleep or gain[1]<=0 or wheel.playing:
		return
	wheel.stream = bank["轮"]
	wheel.pitch_scale = 1.0
	gains[0] = -10.8
	wheel.volume_db = gains[0]+linear_to_db(gain[1])
	wheel.play(order.elapsed*0.001)

func restore(order: RefCounted, darkness: float) -> void:
	for voice in tone:
		voice.stop()
	step_phase = 0.0
	last_sound = ""
	update(0.0,order,darkness,true)
	# 已经敲过的音不重播。仍在拉坯时只接回剩余的轮轴声。
	resume_wheel(order)
