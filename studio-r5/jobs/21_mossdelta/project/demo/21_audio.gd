extends Node
## 三组独立音量，不新增或修改宿主音频总线。
const ROOT := "res://demo/audio/"
const LOOPS := ["water","falls","stone","song"]
const FX := ["click","plank","sand","lift","splash","drop","steam","chime","ready","meal","echo"]
var sounds := {}
var loops := {}
var actions := []
var cursor := 0
var muted := false
var voices_enabled := true
var volumes := {"环境":.85,"乐音":.33,"动作":.68}

func weak_sources() -> Array:
	var tracker:=[]
	for key in sounds:tracker.append(weakref(sounds[key]))
	return tracker

func release_voices() -> void:
	for player in actions+loops.values():
		if is_instance_valid(player):
			if player.stream_paused:player.stream_paused=false
			player.stop()
			player.stream=null
	loops.clear()
	actions.clear()
	sounds.clear()

func _exit_tree() -> void:
	release_voices()

func _ready() -> void:
	for key in LOOPS+FX:
		var stream:=AudioStreamWAV.new()
		stream.resource_name="21_"+key
		stream.format=AudioStreamWAV.FORMAT_16_BITS
		stream.mix_rate=24000
		stream.stereo=false
		stream.data=FileAccess.get_file_as_bytes(ROOT+"21_"+key+".pcm21")
		assert(not stream.data.is_empty(),"缺声音 "+key)
		if key in LOOPS:
			stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
			stream.loop_begin=0
			stream.loop_end=stream.data.size()/2
			var player:=AudioStreamPlayer.new()
			player.name="21_"+key
			player.stream=stream
			player.volume_db=-68.
			loops[key]=player
			add_child(player)
			if voices_enabled:player.play()
		sounds[key]=stream
	for i in range(6):
		var one:=AudioStreamPlayer.new()
		one.name="21_动作_%d"%i
		actions.append(one)
		add_child(one)

func cue(key:String) -> void:
	if key.is_empty() or not FX.has(key) or muted or not voices_enabled:return
	var player:AudioStreamPlayer=actions[cursor%actions.size()]
	cursor+=1
	player.stream=sounds[key]
	player.volume_db=linear_to_db(volumes["动作"]*(.54 if key in ["plank","sand","splash"] else 1.0))
	player.pitch_scale=1.+.036*sin(cursor*13.82) if key in ["plank","sand","splash"] else 1.
	player.play()

func quiet(on:bool) -> void:
	muted=on
	for loop in loops.values(): loop.stream_paused=muted
	if muted:
		for action in actions: action.stop()

func mix_at(q:Vector3,near_water:float,falls:Array,dt:float) -> void:
	var f:=1000.
	for p in falls:f=minf(f,q.distance_to(p))
	var cave:=smoothstep(114.,164.,maxf(absf(q.x),absf(q.z)))
	var env:float=volumes["环境"]
	var targets:={"water":env*(.12+.68*near_water)*(1.-cave),"falls":env*.85*(1.-smoothstep(7.,162.,f)),
		"stone":env*(.11+.43*cave),"song":volumes["乐音"]*(1.-.32*cave)}
	for key in targets:
		var p:AudioStreamPlayer=loops[key]
		p.volume_db=lerpf(p.volume_db,linear_to_db(maxf(.0001,targets[key])),1.-exp(-dt*3.))
