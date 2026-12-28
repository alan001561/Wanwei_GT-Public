extends Node
## 只在演示层注册音频路由。宿主可直接订阅模块 activity 而不改变自己的总线。
const AUDIO := "res://districts/glass_deep/26_saltchime/26_music.bin"
const ACTIONS := {"draw":"pour","pour":"pour","reverse":"pour","cut":"wood",
	"rake":"salt","cook":"wood","build":"dish","boil":"pour","lift":"salt","relay":"salt","turn":"wood",
	"pick":"pick","pickle":"dish","serve":"bell","chime":"bell","read":"yes"}
var streams := {}
var channels := []
var sources := []
var dry: AudioStreamPlayer
var hearth: AudioStreamPlayer3D
var river: AudioStreamPlayer
var song: AudioStreamPlayer
var echo: AudioStreamPlayer3D
var under_bell:=false
var fx_index := 0
var muted := false
var mono := false
var step_side := false
var tag := ""
var enabled := false
var cues := {}
var audible := false

func setup() -> bool:
	name = "26_檐铃"
	audible = DisplayServer.get_name()!="headless" or "--audio-probe" in OS.get_cmdline_user_args()
	tag="26_"+str(get_instance_id())+"_"
	var zip := ZIPReader.new()
	if zip.open(AUDIO)!=OK:
		return false
	cues = JSON.parse_string(zip.read_file("26_sound.json").get_string_from_utf8())
	for key in cues:
		var wav := AudioStreamWAV.new()
		wav.mix_rate = int(cues[key].rate)
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.stereo = false
		wav.resource_name = "26_"+key
		wav.data = zip.read_file("26_"+key+".pcm")
		if wav.data.size()!=int(cues[key].samples)*2:
			zip.close()
			return false
		if cues[key].loop:
			wav.loop_mode=AudioStreamWAV.LOOP_FORWARD
			wav.loop_end=int(cues[key].samples)
		streams[key] = wav
	zip.close()
	for bus in ["环境","动作","曲调"]:
		AudioServer.add_bus()
		var idx := AudioServer.bus_count-1
		AudioServer.set_bus_name(idx,tag+bus)
		channels.append(tag+bus)
	river=bed("river",-15.,channels[0])
	song=bed("song",-14.3,channels[2])
	var spring := spatial("spring",Vector3(-8200.46,-226.94,4095.93),-8.2,19.,channels[0])
	spring.unit_size=3.7
	hearth=spatial("heat",Vector3(-8181,-227.54,4080.34),-70.,15.,channels[0])
	hearth.unit_size=4.6
	dry=AudioStreamPlayer.new()
	dry.name="26_脚音"
	dry.bus=channels[1]
	add_child(dry)
	for i in 6:
		var a := AudioStreamPlayer3D.new()
		a.name="26_动作"+str(i)
		a.max_distance=74.
		a.bus=channels[1]
		a.unit_size=6.1
		add_child(a)
		sources.append(a)
	echo=AudioStreamPlayer3D.new()
	echo.name="26_悬钟回音"
	echo.stream=streams.bell
	echo.bus=channels[0]
	echo.position=Vector3(-8212.,-203.,3957.5)
	echo.unit_size=33.
	echo.max_distance=141.
	echo.pitch_scale=.73
	echo.volume_db=-12.
	add_child(echo)
	sources.append(echo)
	enabled=true
	return true

func bed(key: String, level: float, bus: String) -> AudioStreamPlayer:
	var player:=AudioStreamPlayer.new()
	player.name="26_"+key
	player.stream=streams[key]
	player.bus=bus
	player.volume_db=level
	add_child(player)
	if audible: player.play()
	return player

func spatial(key: String,p: Vector3,level: float,cutoff: float,bus: String) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.name="26_"+key
	player.stream=streams[key]
	player.max_distance=cutoff
	player.position=p
	player.bus=bus
	player.volume_db=level
	add_child(player)
	if audible: player.play()
	sources.append(player)
	return player

func mix_audio(dt: float, region: Node, feet: Vector3) -> void:
	if not enabled:
		return
	var air: float = region.night
	var fire: bool = region.art.season.get("steam",false)
	var wet: bool = feet.y < -236. or feet.z < 4042.
	hearth.volume_db = lerpf(hearth.volume_db,(-4. if region.workshop.s.heat else -6.8) if fire else -70.,1.-exp(-dt*4.3))
	river.volume_db = lerpf(river.volume_db,-9.7 if wet else -16.5,1.-exp(-dt*1.7))
	song.volume_db= -15.8+air*1.9
	# 进入悬钟正下方才听见一记低钟。两道距离线防止在边缘走动时连响。
	var distance:=feet.distance_to(echo.position)
	if not under_bell and distance<74.:
		under_bell=true
		if audible: echo.play()
	elif distance>126.:
		under_bell=false

func silence(value: bool) -> void:
	muted=value
	for bus in channels:
		var index:=AudioServer.get_bus_index(bus)
		if index>=0: AudioServer.set_bus_mute(index,value)

func monaural(value: bool) -> void:
	mono=value
	for player in sources:
		player.panning_strength=0. if value else 1.

func hear(action: String, p: Vector3, _msg: String = "") -> void:
	if not enabled: return
	var cue: String = ACTIONS.get(action,action)
	if not streams.has(cue): cue="yes"
	var actor: AudioStreamPlayer3D = sources[2+fx_index%6]
	fx_index+=1
	actor.stop()
	actor.position=p+Vector3.UP*.82
	actor.stream=streams[cue]
	actor.pitch_scale=1. if cue=="bell" else (1.014 if fx_index%2 else .987)
	actor.volume_db=-7.1 if cue in ["bell","dish"] else -8.4
	if audible: actor.play()

func step(running: bool) -> void:
	if not enabled: return
	step_side=not step_side
	dry.stream = streams.step1 if step_side else streams.step2
	dry.volume_db=-15.8 if running else -17.8
	dry.pitch_scale=1.03 if running else .95
	if audible: dry.play()

func stop_streams() -> void:
	audible=false
	for player in get_children():
		if player.has_method("stop"):
			player.stop()
			player.stream=null
			player.bus="Master"

func shutdown() -> void:
	if not enabled: return
	enabled=false
	stop_streams()
	for bus in channels:
		var index := AudioServer.get_bus_index(bus)
		if index>0: AudioServer.remove_bus(index)
	channels.clear()
	sources.clear()
	streams.clear()

func _exit_tree() -> void:
	shutdown()
