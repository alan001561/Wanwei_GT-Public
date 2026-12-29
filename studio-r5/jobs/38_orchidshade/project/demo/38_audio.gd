extends Node

const AMBIENT:=&"38_山声"
const WORK:=&"38_手艺"
const MUSIC:=&"38_弦歌"
const KEYS:=["grove","rain","brook","song","pluck","wash","cut","tray","turn","give","bell","save","step","wood","touch"]
var channels:={}
var quiet:=false
var steps:=0
var audible:=DisplayServer.get_name()!="headless"
var last_requested:=""

func _ready():
	for key in KEYS:
		var stream:AudioStreamWAV=load("res://demo/audio/38_"+key+".wav").duplicate()
		var player:=AudioStreamPlayer.new()
		player.name="38_"+key
		if key in ["grove","rain","brook","song"]:
			player.bus=MUSIC if key=="song" else AMBIENT
			stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
			stream.loop_begin=0
			stream.loop_end=roundi(stream.get_length()*stream.mix_rate)
			player.volume_db={"song":-18.,"rain":-65.,"grove":-15.,"brook":-22.}[key]
		else:
			player.bus=WORK
			player.max_polyphony=4
			player.volume_db=-14. if key in ["step","wood"] else -6.
		player.stream=stream
		add_child(player)
		channels[key]=player
		if audible and stream.loop_mode==AudioStreamWAV.LOOP_FORWARD:
			player.play()

func climate(rain:float,p:Vector3,seconds:float):
	channels.rain.volume_db=lerpf(channels.rain.volume_db,-14. if rain>.2 else -65.,minf(1.,seconds*1.8))
	var near:=minf(p.distance_to(Vector3(2.52,0,-12.77)),p.distance_to(Vector3(0,0,-39)))
	var desired:float=-14.-minf(17.,near*.94) if p.length()<55. else -22.
	channels.brook.volume_db=lerpf(channels.brook.volume_db,desired,minf(1.,seconds*3.5))

func play(key:String):
	if channels.has(key) and not quiet:
		last_requested=key
		if key in ["step","wood"]:
			steps+=1
			channels[key].pitch_scale=1.+.067*sin(steps*3.43)
		if audible:
			channels[key].play()

func set_quiet(value:bool):
	quiet=value
	for name in [AMBIENT,WORK,MUSIC]:
		var idx:=AudioServer.get_bus_index(name)
		if idx>=0:
			AudioServer.set_bus_mute(idx,quiet)

func _exit_tree():
	for player in channels.values():
		if is_instance_valid(player):
			player.stop()
	channels.clear()
