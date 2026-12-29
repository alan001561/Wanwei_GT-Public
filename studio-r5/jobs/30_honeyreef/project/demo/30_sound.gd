extends Node

const FILE:="res://districts/glass_deep/30_honeyreef/art/30_tones"
const BUS:=["30_溪洞","30_动作","30_弦歌"]
var added:PackedStringArray=[]
var clips:={}
var loops:={}
var voices:Array[AudioStreamPlayer]=[]
var silent:=false
var cursor:=0
var ear:=Vector3.ZERO
var pitch_idx:=0
var audio_output:=false

func _ready() -> void:
	# 无窗口的 Dummy 后端不消费混音线程的摘除队列。仍解析声音、挂路由并可核对样本。
	audio_output=DisplayServer.get_name()!="headless"
	var f:=FileAccess.open(FILE+".h30",FileAccess.READ)
	if f==null or f.get_buffer(6).get_string_from_ascii()!="SONG30":
		push_error("30_声音包缺失或损坏")
		return
	var meta:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(FILE+".json"))
	for key in meta:
		var part:Array=meta[key]
		var sample:=AudioStreamWAV.new()
		sample.resource_name="30_"+key
		sample.format=AudioStreamWAV.FORMAT_16_BITS
		sample.mix_rate=int(part[2])
		sample.stereo=false
		f.seek(int(part[0]))
		sample.data=f.get_buffer(int(part[1])*2)
		if part[3]:
			sample.loop_mode=AudioStreamWAV.LOOP_FORWARD
			sample.loop_begin=0
			sample.loop_end=int(part[1])
		clips[key]=sample
	f.close()
	for id in BUS:
		if AudioServer.get_bus_index(id)<0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count-1,id)
			added.append(id)
	for row in [["cave",0,-18.],["song",2,-17.],["swarm",0,-44.]]:
		var player:=_player(row[0],row[1])
		player.stream=clips[row[0]]
		player.volume_db=row[2]
		if audio_output: player.play()
		loops[row[0]]=player
	for i in 6: voices.append(_player("应声%d"%i,1))

func _player(id: String, lane: int) -> AudioStreamPlayer:
	var out:=AudioStreamPlayer.new()
	out.bus=BUS[lane]
	out.name="30_"+id
	add_child(out)
	return out

func listen(pos: Vector3, nearest_hive: float) -> void:
	ear=pos
	if loops.has("swarm"): loops.swarm.volume_db=lerpf(-29.,-72.,smoothstep(1.5,13.,nearest_hive))

func hit(event: String, origin: Vector3=Vector3.ZERO) -> void:
	if silent or voices.is_empty(): return
	var distance:=0. if origin==Vector3.ZERO else ear.distance_to(origin)
	if distance>19.: return
	var voice:=voices[cursor]
	cursor=(cursor+1)%voices.size()
	voice.stop()
	voice.stream=clips.get(event,clips.tap)
	var level:float={"step":-18.,"wood":-18.,"return":-22.,"soft":-18.,"seal":-12.,"share":-8.}.get(event,-11.)
	voice.volume_db=level-clampf(distance-.7,0.,19.)*1.41
	voice.pitch_scale=1.
	if event in ["step","wood"]:
		voice.pitch_scale=[.97,1.021,.95,1.043][pitch_idx]
		pitch_idx=(pitch_idx+1)%4
	if audio_output: voice.play()

func mute(enabled: bool) -> void:
	silent=enabled
	for player in loops.values(): player.stream_paused=enabled
	if enabled:
		for player in voices: player.stop()

func _exit_tree() -> void:
	for player in loops.values():
		player.stop()
		player.stream=null
	for player in voices:
		player.stop()
		player.stream=null
	voices.clear()
	loops.clear()
	clips.clear()
	for id in added:
		var index:=AudioServer.get_bus_index(id)
		if index>0: AudioServer.remove_bus(index)
	added.clear()
