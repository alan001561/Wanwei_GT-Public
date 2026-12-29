extends Node

const ROUTES:=["40_bluecloth_水声","40_bluecloth_动作","40_bluecloth_乐音"]
const CUES:=["rain","canal","music","silk","bell","chime","tea","lid","step","wet","board"]
var streams:={}
var channels:={}
var owned:=PackedStringArray()
var silent:=false
var effects:=[]
var action_count:=0
var seq:=0
var device_output:=false

func _ready() -> void:
	device_output=AudioServer.get_driver_name()!="Dummy"
	for tag in ROUTES:
		if AudioServer.get_bus_index(tag)==-1:
			AudioServer.add_bus()
			var which:=AudioServer.bus_count-1
			AudioServer.set_bus_name(which,tag)
			AudioServer.set_bus_send(which,"Master")
			owned.append(tag)
	for k:String in CUES:
		var file:="res://demo/40_audio/40_"+k+".wav"
		var stream:AudioStreamWAV
		if ResourceLoader.exists(file):
			stream=load(file) as AudioStreamWAV
		if stream==null:
			stream=AudioStreamWAV.load_from_file(file)
		stream=stream.duplicate() as AudioStreamWAV
		if k in ["rain","canal","music"]:
			stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
			stream.loop_begin=0
			stream.loop_end=roundi(stream.get_length()*stream.mix_rate)
			var lane:=_player(k,2 if k=="music" else 0)
			lane.stream=stream
			lane.volume_db=-45.
			if device_output:lane.play()
			channels[k]=lane
		streams[k]=stream
	for i in 5:effects.append(_player("近音"+str(i),1))

func _player(label:String,b:int) -> AudioStreamPlayer:
	var voice:=AudioStreamPlayer.new()
	voice.name="40_"+label
	voice.bus=ROUTES[b]
	add_child(voice)
	return voice

func cue(k:String) -> void:
	if not streams.has(k) or silent:return
	var voice:AudioStreamPlayer=effects[seq%effects.size()]
	seq+=1
	voice.stop()
	voice.stream=streams[k]
	var foot:=k in ["step","wet","board"]
	voice.volume_db=-10.4 if foot else -3.6
	voice.pitch_scale=1.+.043*sin(seq*2.319) if foot else 1.
	if device_output:voice.play()
	action_count+=1

func update(district,p:Vector3,dt:float) -> void:
	var s:Dictionary=district.life.state
	var room:bool=district.rainwork.sheltered(p)
	var rain_db:=linear_to_db(maxf(.001,float(s.rain)*(.26 if room else .59)))
	var stream_db:=linear_to_db(maxf(.006,.63/(1.+absf(p.z+25.)*.17+maxf(0.,absf(p.x)-48.)*.12)))
	var music_db:=-15.6 if s.stage<4 else -11.1
	for id:String in channels:
		var target:float=rain_db if id=="rain" else stream_db if id=="canal" else music_db
		var lane:AudioStreamPlayer=channels[id]
		lane.volume_db=lerpf(lane.volume_db,target,1.-exp(-dt*3.7))

func mute(enabled:bool) -> void:
	silent=enabled
	for tag in owned:
		var i:=AudioServer.get_bus_index(tag)
		if i>0:AudioServer.set_bus_mute(i,enabled)

func _exit_tree() -> void:
	for player in get_children():
		if player is AudioStreamPlayer:
			player.stop()
			player.stream=null
	streams.clear()
	channels.clear()
	effects.clear()
	for tag in owned:
		var i:=AudioServer.get_bus_index(tag)
		if i>0:AudioServer.remove_bus(i)
