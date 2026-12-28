extends Node

const DIR:="res://districts/glass_deep/17_glassvine/sound/17_"
const CHANNELS:=["17_环境","17_动作","17_乐曲"]
const SAMPLES:=["river","lantern_song","snip","stone","plank","crank","pour","seal","pat","cloth","pop","taste","shared"]
var streams:Dictionary={}
var loop_wind:AudioStreamPlayer
var music:AudioStreamPlayer
var slots:Array[AudioStreamPlayer]=[]
var cursor:=0
var steps:=0
var muted:=false
var owns:Array=[]
var routes:Dictionary={}
var silent_driver:=false

func _new_player(bus:String,volume:float) -> AudioStreamPlayer:
	var out:=AudioStreamPlayer.new()
	out.name="17_声源_"+str(get_child_count())
	out.bus=bus
	out.volume_db=volume
	add_child(out)
	return out

func _ready() -> void:
	silent_driver=AudioServer.get_driver_name()=="Dummy"
	for title in CHANNELS:
		if AudioServer.get_bus_index(title)<0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count-1,title)
			owns.append(title)
	for key in SAMPLES:
		streams[key]=load(DIR+key+".res")
	loop_wind=_new_player(CHANNELS[0],-20.)
	music=_new_player(CHANNELS[2],-24.)
	for i in 6:slots.append(_new_player(CHANNELS[1],-10.))
	loop_wind.stream=streams.river
	music.stream=streams.lantern_song
	# Dummy 没有可混音的输出。保留音源、路由和命令，不把虚拟静音当成听感测试。
	if not silent_driver:
		loop_wind.play()
		music.play()

func set_muted(flag:bool) -> void:
	muted=flag
	for bus in owns:
		AudioServer.set_bus_mute(AudioServer.get_bus_index(bus),muted)

func play_cue(code:String,gain:float=-10.,pitch:float=1.) -> void:
	var key:String={"drip":"pour","paper":"cloth","rest":"pat","juice":"taste","ready":"shared","step":"stone"}.get(code,code)
	if not streams.has(key) or muted:return
	var player:=slots[cursor]
	player.volume_db=gain
	player.pitch_scale=clampf(pitch,.78,1.23)
	player.stream=streams[key]
	routes[key]=routes.get(key,0)+1
	if not silent_driver:player.play()
	cursor=(cursor+1)%slots.size()

func step(wood:bool,fast:bool) -> void:
	steps+=1
	play_cue("plank" if wood else "stone",-15. if fast else -17.5,1.+.052*sin(steps*2.37))

func travel(delta:float,relative:Vector3) -> void:
	var by_water:=clampf((-relative.y-5.)/8.,0.,1.)*clampf(1.-absf(relative.z+34.)/32.,0.,1.)
	loop_wind.volume_db=lerpf(loop_wind.volume_db,-21.+9.*by_water,1.-exp(-delta*1.9))
	music.volume_db=lerpf(music.volume_db,-24.-3.*by_water,1.-exp(-delta*1.9))

func _exit_tree() -> void:
	for player in get_children():
		if player is AudioStreamPlayer:
			player.stop()
			player.stream=null
	streams.clear()
	for title in owns:
		var bus:=AudioServer.get_bus_index(title)
		if bus>0:AudioServer.remove_bus(bus)
