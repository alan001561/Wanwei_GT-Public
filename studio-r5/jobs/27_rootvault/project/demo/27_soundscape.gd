extends Node
## 音频只在独立试玩层挂载。三个局部总线各自有静音及音量。
const DIR := "res://districts/glass_deep/27_rootvault/art/27_snd_"
const BUS := [&"27_水声",&"27_动作",&"27_陶盏"]
const CLIPS := ["loop_rill","loop_cup","leaf","soil","water","step","paper","wood","tea","harvest","chime","fail","share","plant"]
var sounds := {}
var players := []
var muted := false
var cursor := 0
var step_number := 0
var closing := false
var tails: Array[WeakRef] = []
var mix_wait_ms := 0

func _ready() -> void:
	for key in CLIPS:sounds[key]=load(DIR+key+".res")
	for j in 9:
		var player:=AudioStreamPlayer.new()
		player.name="27_"+str(j)
		player.bus=BUS[0 if j==0 else 2 if j==1 else 1]
		add_child(player)
		players.append(player)
		if j<2:
			player.stream=sounds[CLIPS[j]]
			player.volume_db=-15 if j==0 else -11
			player.play()

func silence(enabled: bool) -> void:
	muted=enabled
	for bus in BUS:
		var i:=AudioServer.get_bus_index(bus)
		if i>=0:AudioServer.set_bus_mute(i,enabled)

func move(local: Vector3) -> void:
	if closing:return
	players[0].volume_db=lerpf(-17.,-9.5,smoothstep(8.,53.,local.length()))
	players[1].volume_db=-11. if local.length()<60. else -16.

func play(key: String,level: float=-5.) -> void:
	if muted or closing:return
	var clip: String={"lift":"soil","drawer":"wood","divide":"leaf","shade":"paper"}.get(key,key)
	if not sounds.has(clip):return
	var player: AudioStreamPlayer=players[2+cursor]
	cursor=(cursor+1)%7
	player.stream=sounds[clip]
	player.pitch_scale=1.+.042*sin(float(cursor)*2.394)
	player.volume_db=level
	player.play()

func step(along_wood: bool) -> void:
	step_number+=1
	play("wood" if along_wood else "step",-19.+.62*cos(step_number*4.77))

func close() -> void:
	if closing:return
	closing=true
	for player in players:
		if is_instance_valid(player):
			if player.has_stream_playback():
				tails.append(weakref(player.get_stream_playback()))
			player.stop()
			player.stream=null
	players.clear()
	sounds.clear()

func mixing_count() -> int:
	var left:=0
	for tail in tails:
		if tail.get_ref()!=null:left+=1
	return left

func drain() -> bool:
	# stop() 向混音线程提交请求。场景切换前用弱引用等到混音端放下最后一份播放实例。
	var start:=Time.get_ticks_msec()
	close()
	while mixing_count()>0 and Time.get_ticks_msec()-start<2000:
		await get_tree().process_frame
	mix_wait_ms=Time.get_ticks_msec()-start
	if mixing_count()>0:
		push_error("27 关闭声场时仍有 %d 个混音实例"%mixing_count())
		return false
	tails.clear()
	return true

func _exit_tree() -> void:
	close()
