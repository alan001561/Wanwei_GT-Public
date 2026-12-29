extends Node3D

# 本地分路。不开自动加载，不修改其他区的总线和设备状态。
const PATH:="res://districts/glass_deep/28_oldoven/sound/"
const LOOPS:=["wind","axle","hearth","lute","flute"]
const ONESHOTS:=["wood","clay","boards","knead","paper","grain","cut","crack","fire","mill","shared","bell","water"]
var streams:Dictionary={}
var layers:Dictionary={"air":.77,"events":.81,"music":.56}
var playing:Dictionary={}
var loudness:Dictionary={}
var shots:Array=[]
var step_voice:AudioStreamPlayer
var muted:=false
var index:=0
var foot:=0
var fade:=0.
var last_event:=""
var music_active:=true
var device_active:=false

func read_clip(key:String) -> AudioStreamWAV:
	if streams.has(key):return streams[key]
	if key not in LOOPS+ONESHOTS:return null
	var f:=FileAccess.open(PATH+"28_"+key+".a28",FileAccess.READ)
	if f==null or f.get_buffer(4).get_string_from_ascii()!="WA28":return null
	var rate:=f.get_32()
	var size:=f.get_32()
	var looped:=f.get_32()
	if rate!=24000 or size<100 or size*2+16!=f.get_length():return null
	var clip:=AudioStreamWAV.new()
	clip.resource_name="28_"+key
	clip.format=AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate=rate
	clip.stereo=false
	clip.data=f.get_buffer(size*2)
	f.close()
	if looped>0:
		clip.loop_mode=AudioStreamWAV.LOOP_FORWARD
		clip.loop_begin=0
		clip.loop_end=size
	streams[key]=clip
	return clip

func _ready() -> void:
	device_active=DisplayServer.get_name()!="headless"
	for key in LOOPS+ONESHOTS:
		if read_clip(key)==null:push_error("28 缺声源 "+key)
	for key in LOOPS:
		var player
		if key in ["axle","hearth"]:
			player=AudioStreamPlayer3D.new()
			player.unit_size=10.
			player.max_distance=76. if key=="axle" else 24.
			player.position=Vector3(8.703,-216,4028.5) if key=="axle" else Vector3(7.156,-227,4078.906)
		else:player=AudioStreamPlayer.new()
		player.name="28_"+key
		player.stream=streams[key]
		player.volume_db=-80.
		add_child(player)
		playing[key]=player
		loudness[key]=0.
		if device_active:player.play()
	for i in 4:
		var voice:=AudioStreamPlayer.new()
		voice.name="28_动作_%d"%i
		add_child(voice)
		shots.append(voice)
	step_voice=AudioStreamPlayer.new()
	step_voice.name="28_脚步"
	add_child(step_voice)

func level(layer:String,gain:float) -> void:
	if not layers.has(layer):return
	layers[layer]=clampf(gain,0.,1.)
	if gain<=0:
		if layer=="events":
			for voice in shots:voice.stop()
			step_voice.stop()
		else:
			for key in (["lute","flute"] if layer=="music" else ["wind","axle","hearth"]):
				playing[key].volume_db=-80.
				loudness[key]=0.

func silence(enabled:bool) -> void:
	muted=enabled
	if enabled:
		for key in playing:
			playing[key].volume_db=-80.
			loudness[key]=0.
		for voice in shots:voice.stop()
		step_voice.stop()

func cue(key:String) -> void:
	if muted or key not in ONESHOTS or layers.events<.001:return
	index=(index+1)%shots.size()
	var channel:AudioStreamPlayer=shots[index]
	channel.stop()
	channel.stream=streams[key]
	channel.volume_db=linear_to_db(layers.events*.594)
	channel.pitch_scale=1.0
	if device_active:channel.play()
	last_event=key

func tread(material:String,running:bool) -> void:
	if muted or layers.events<=.001:return
	foot+=1
	step_voice.stream=streams["boards" if material in ["28_deck","28_stairs","28_sill"] else "clay"]
	step_voice.pitch_scale=(.956 if foot%2 else 1.041)*(1.089 if running else 1.)
	step_voice.volume_db=linear_to_db(layers.events*(.363 if running else .267))
	if device_active:step_voice.play()

func mix_zone(seconds:float,focus:Vector3,served:bool,oven:Vector3,inside:bool) -> void:
	if muted:return
	var action:AudioStreamPlayer3D=playing.hearth
	var in_use:=oven.is_finite()
	if in_use:action.position=oven+Vector3.UP*1.078
	else:action.position=Vector3(7.156,-227,4078.906)
	fade=move_toward(fade,1.,seconds*.71)
	var indoor:=.339 if inside else 1.
	var far:=clampf(focus.distance_to(Vector3(0,-228,4096))/234.,0.,1.)
	var gains:={"wind":.487*indoor*(1.+.462*far)*layers.air,
		"axle":.69*indoor*layers.air,"hearth":.617*layers.air if served or in_use else 0.,
		"lute":.511*layers.music if music_active else 0.,"flute":.319*layers.music if served and music_active else 0.}
	for key in playing:
		loudness[key]=move_toward(loudness[key],gains[key]*fade,seconds*(.143 if key=="flute" else .59))
		playing[key].volume_db=linear_to_db(maxf(.0001,loudness[key]))

func _exit_tree() -> void:
	for voice in playing.values()+shots+[step_voice]:
		if is_instance_valid(voice):
			voice.stop()
			voice.stream=null
	playing.clear()
	shots.clear()
	streams.clear()
