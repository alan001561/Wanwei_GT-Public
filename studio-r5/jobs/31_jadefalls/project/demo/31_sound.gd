extends Node
## 距离以脚下和三道瀑布为准。转动镜头不会把人从近水面切换到远水面。
## 所有分路仅属于本次播放，用本地混音增益，不改宿主的 AudioServer 配置。

var zone
var banks: Dictionary={}
var loops: Dictionary={}
var voices: Array[AudioStreamPlayer]=[]
var targets: Array[Vector3]=[]
var gains:={"水声":0.76,"动作":0.83,"锦弦":0.41}
var fall_gain:=0.0
var fade:=1.0
var muted:=false
var paused:=false
var voice_index:=0
var last_sound:=""

func setup(district) -> void:
	zone=district
	for group in gains:
		var n:=Node.new()
		n.name="31_"+group
		banks[group]=n
		add_child(n)
	for source in district.atlas.sources:
		targets.append(district.point(source.foot))
		targets.append(district.point(source.top))
	for key in ["cave_loop","fall_loop","string_loop","winch_loop","glide_loop"]:
		var group:="动作"
		if key in ["fall_loop","cave_loop"]:
			group="水声"
		elif key=="string_loop":
			group="锦弦"
		var player:=AudioStreamPlayer.new()
		player.name="31_"+key
		player.stream=district.Data.clips[key]
		player.volume_db=-80.
		banks[group].add_child(player)
		loops[key]=player
		if group!="动作":
			player.play()
	for i in 6:
		var player:=AudioStreamPlayer.new()
		player.name="31_余响_"+str(i)
		banks["动作"].add_child(player)
		voices.append(player)
	zone.cue.connect(play_cue)

func silence(value: bool) -> void:
	muted=value
	if muted:
		for voice in voices:
			voice.stop()
		for key in loops:
			loops[key].volume_db=-80.

func release_players() -> void:
	# 在树退出前交还混音线程持有的播放实例，循环音和瞬时音都要停。
	paused=true
	for player in loops.values()+voices:
		player.stop()
		player.stream=null

func play_cue(key: String, at: Vector3) -> void:
	if muted or paused or not zone.Data.clips.has(key):
		return
	last_sound=key
	var a:=voices[voice_index]
	voice_index=(voice_index+1)%voices.size()
	a.stop()
	a.stream=zone.Data.clips[key]
	var distance: float=at.distance_to(zone.focus)
	var volume: float=(.246 if key=="step" else .58)*gains["动作"]*clampf(1.-distance/73.,.42,1.)
	a.volume_db=linear_to_db(volume)
	a.pitch_scale=1.+.027*sin(voice_index*1.71) if key=="step" else 1.
	a.play()

func _level(key: String,target: float,dt: float,action:=false) -> void:
	var stream: AudioStreamPlayer=loops[key]
	if muted or paused:
		stream.volume_db=-80.
		return
	if action and target>0 and not stream.playing:
		stream.play()
	var a:=lerpf(db_to_linear(stream.volume_db),target,1.-exp(-dt*(15. if action else 4.)))
	stream.volume_db=linear_to_db(maxf(.0001,a))
	if action and target==0. and a<.001 and stream.playing:
		stream.stop()

func tick(dt: float, p: Vector3, travel) -> void:
	var distance:=INF
	for i in range(0,targets.size(),2):
		var nearest:=Geometry3D.get_closest_point_to_segment(p,targets[i],targets[i+1])
		distance=minf(distance,p.distance_to(nearest))
	var want:=.64/(1.+pow(distance/55.,1.58))
	fall_gain=lerpf(fall_gain,want,1.-exp(-dt*2.37))
	var moving: bool=not travel.pause_on_blur and not travel.frozen and not travel.approaching()
	_level("fall_loop",fall_gain*gains["水声"],dt)
	_level("cave_loop",(.24-.197*fall_gain)*gains["水声"],dt)
	_level("string_loop",.39*gains["锦弦"],dt)
	_level("winch_loop",.441*gains["动作"] if moving and travel.mode in ["lift","call"] else 0.,dt,true)
	_level("glide_loop",.374*gains["动作"] if moving and travel.mode=="zip" else 0.,dt,true)
