extends Node
## 演示层本地分组混音，无共享总线更改。

const ROOT := "res://districts/glass_deep/37_carvedbeam/37_sound/37_"
var streams := {}
var ambient: AudioStreamPlayer
var rain: AudioStreamPlayer
var music: AudioStreamPlayer
var actions: Array[AudioStreamPlayer] = []
var gains := {"env":-18.2,"act":-8.4,"music":-19.2}
var muted := false
var cursor := 0
var wet := false

func _ready() -> void:
	for key in ["spring","rain","song","wood","foot","slate","join","door","dinner","turn","stop",
		"tea","chime","thread","paper","plum","stamp"]:
		var wav:=AudioStreamWAV.new()
		wav.format=AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate=24000
		wav.stereo=false
		wav.data=FileAccess.get_file_as_bytes(ROOT+key+".pcm37")
		if key in ["spring","rain","song"]:
			wav.loop_mode=AudioStreamWAV.LOOP_FORWARD
			wav.loop_end=wav.data.size()>>1
		streams[key]=wav
	ambient=_layer("spring","37_涧水")
	rain=_layer("rain","37_檐雨")
	music=_layer("song","37_一匣一席")
	for i in 5: actions.append(_layer("","37_动作"+str(i)))
	apply()
	if DisplayServer.get_name()!="headless":
		ambient.play()
		music.play()
		rain.play()

func _layer(id: String,title: String) -> AudioStreamPlayer:
	var node:=AudioStreamPlayer.new()
	node.name=title
	if id!="": node.stream=streams[id]
	add_child(node)
	return node

func apply() -> void:
	ambient.volume_db=-80.0 if muted else gains.env
	rain.volume_db=-80.0 if muted or not wet else gains.env+1.0
	music.volume_db=-80.0 if muted else gains.music
	for node in actions: node.volume_db=-80.0 if muted else gains.act

func sound(key: String, step:=false) -> void:
	if muted: return
	if not streams.has(key): key="turn"
	var node:AudioStreamPlayer=actions[cursor%actions.size()]
	cursor+=1
	node.stream=streams[key]
	node.pitch_scale=1.0+.033*sin(cursor*7.651) if step else 1.0
	node.volume_db=gains.act-(9.4 if step else 0.0)
	if DisplayServer.get_name()!="headless": node.play()

func foot(mat: String) -> void:
	sound("foot" if mat in ["wood","timber","step"] else "slate",true)
