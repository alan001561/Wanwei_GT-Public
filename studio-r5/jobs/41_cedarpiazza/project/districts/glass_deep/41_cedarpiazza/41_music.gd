extends Node3D
# 演示层的三路混音。所有增益都只设在本场景的播放器上，宿主的总线和设备保持原样。
const Q=preload("41_quarters.gd")
const Geo=preload("41_ground.gd")
const DIRECTORY="res://districts/glass_deep/41_cedarpiazza/sound/41_"
const ROUTES=["环境","动作","乐曲"]
const LOOP=["wind","river","kiln","rain","paddle","theme"]
const TASK=["","coin","grind","oven","lift","bell","place","home"]
const OTHER=["heel","quick","baked","turn"]
var bank:={}
var players:={}
var mix:={}
var bus:={}
var trims:=[4,5,3]
var muted:=false
var hidden:=false
var indoor:=""
var failures:Array[String]=[]
var triggers:={}
var expected:={}
var last_step:=-1
var footsteps:=0
var fade:=0.
var last_action:=""
var room_check:=0.
var guest

func _read(id:String) -> AudioStreamWAV:
	var b:=FileAccess.get_file_as_bytes(DIRECTORY+id+".s41")
	if b.size()<=44 or b.slice(0,4).get_string_from_ascii()!="RIFF" or b.slice(8,16).get_string_from_ascii()!="WAVEfmt " or b.slice(36,40).get_string_from_ascii()!="data":
		return null
	if b.decode_u32(4)!=b.size()-8 or b.decode_u32(16)!=16 or b.decode_u16(20)!=1 or b.decode_u16(22)!=1 or b.decode_u32(24)!=22050 or b.decode_u16(34)!=16 or b.decode_u32(40)!=b.size()-44 or b.size()%2!=0:
		return null
	var wave:=AudioStreamWAV.new()
	wave.resource_name="41_"+id
	wave.format=AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate=b.decode_u32(24)
	wave.stereo=false
	wave.data=b.slice(44)
	if id in LOOP:
		wave.loop_mode=AudioStreamWAV.LOOP_FORWARD
		wave.loop_begin=0
		wave.loop_end=int((b.size()-44)/2.)
	return wave

func setup(demo) -> void:
	guest=demo
	position=guest.city.ORIGIN
	var list:=LOOP+TASK.slice(1)+OTHER
	for item in Q.VISITS.values():
		if item[3] not in list:list.append(item[3])
	for id in list:
		var stream:=_read(id)
		if stream==null:
			failures.append(id)
			push_error("41 音源头部或长度异常 "+id)
			continue
		bank[id]=stream
		var spatial:bool=id in ["paddle","kiln","bell","strings","grind","baked"]
		var voice:Node=AudioStreamPlayer3D.new() if spatial else AudioStreamPlayer.new()
		voice.name="41_"+id
		add_child(voice)
		if spatial:
			var site:String={"paddle":"mill","kiln":"oven","grind":"mill","bell":"side","strings":"trace_music","baked":"oven"}[id]
			voice.position=Geo.vec(guest.city.city.sites[site].p)
			if id=="paddle":voice.position=Geo.vec(guest.city.city.markers.wheel)
			if id=="bell":voice.position=Vector3(-55.141,1.592,-41.968)
			voice.max_distance=52. if id=="paddle" or id=="bell" else 25.
			voice.unit_size=6.2
			voice.max_db=-3.
		voice.stream=stream
		voice.max_polyphony=2 if id in ["heel","quick"] else 1
		players[id]=voice
		bus[id]=2 if id=="theme" else (0 if id in LOOP else 1)
		mix[id]=0. if id in LOOP else (.216 if id in ["heel","quick"] else .54)
		expected[id]=mix[id]
		_apply(id)
		if id in LOOP:voice.play()
	guest.pawn.footstep.connect(_step)
	reconsider()

func _apply(id:String) -> void:
	var volume:float=mix[id]*trims[bus[id]]*.2
	var silent:bool=hidden or muted or trims[bus[id]]==0
	players[id].volume_db=-80. if silent or volume<=.0001 else linear_to_db(volume)
	if id in LOOP:players[id].stream_paused=silent
	elif silent:players[id].stop()

func refresh() -> void:
	for id in players:_apply(id)

func adjust(track:int,delta:int) -> void:
	if track<0 or track>2:return
	trims[track]=posmod(trims[track]+delta,6)
	refresh()

func silence(value:bool) -> void:
	muted=value
	refresh()

func focus_lost(value:bool) -> void:
	hidden=value
	refresh()

func reconsider() -> void:
	if guest==null or players.size()!=bank.size() or not failures.is_empty():return
	var pos:Vector3=guest.pawn.position-guest.city.ORIGIN
	indoor=""
	for id in guest.city.journey.rooms:
		if Q.protected_space(guest.city.journey.rooms[id],pos):
			indoor=id
			break
	var roof:bool=indoor!="" or guest.shower.shelter(pos)!=""
	var rain:bool=guest.SUN[guest.weather][0]=="细雨"
	var channel:=Vector3(13,0,clampf(pos.z,-112,34)).distance_to(pos)
	var north:=Vector3(-38,-1,clampf(pos.z,-422,-254)).distance_to(pos)
	var east:=Vector3(clampf(pos.x,252,440),-1.5,45).distance_to(pos)
	var creek:=minf(channel,minf(north,east))
	for id in guest.city.city.markers:
		if id.begins_with("basin"):creek=minf(creek,Geo.vec(guest.city.city.markers[id]).distance_to(pos))
	var proximity:=1.-smoothstep(2.,21.,creek)
	if indoor=="trace_bath":proximity=.94
	if guest.city.view.crafts.enabled.trace_rim and channel<4.5:proximity+=.28
	expected.wind=.055 if roof else (.176 if guest.weather==3 else .143)
	expected.theme=(.062 if fade>0. else .215)*(.63 if indoor=="trace_music" else 1.)
	expected.rain=(.079 if roof else .292) if rain else 0.
	expected.river=proximity*(.16 if roof and indoor!="trace_bath" else .349)
	expected.kiln=.53 if guest.city.journey.step==3 else .256
	expected.paddle=.54 if indoor=="mill" else .368
	if pos.y<-23 and north>21 and east>21:
		expected.wind*=.71
		expected.theme*=.79
	room_check=.117

func _process(delta:float) -> void:
	if hidden or not failures.is_empty():return
	room_check-=delta
	fade=maxf(0.,fade-delta)
	if room_check<=0.:reconsider()
	for id in LOOP:
		mix[id]=lerpf(mix[id],expected[id],1.-exp(-5.3*delta))
		_apply(id)

func play_cue(id:String,pitch:=1.) -> void:
	if id in LOOP or not players.has(id) or muted or hidden or trims[1]==0:return
	var voice=players[id]
	voice.pitch_scale=pitch
	voice.play()
	triggers[id]=triggers.get(id,0)+1
	last_action=id
	if id in ["strings","bell","home","baked","turn"]:
		fade=bank[id].get_length()+.26
		reconsider()

func _step(fast:bool) -> void:
	footsteps+=1
	# 在单帧跑许多物理子步时合并同一瞬间的脚步，避免慢帧补步形成爆音。
	var now:=Engine.get_process_frames()
	if last_step==now:return
	last_step=now
	play_cue("quick" if fast else "heel",.956+.023*posmod(footsteps*7,5))

func react(event:String,id:String,step:int) -> void:
	match event:
		"step":play_cue(TASK[step])
		"back":play_cue("turn")
		"story":play_cue(Q.VISITS[id][3])
		"recall":
			if id=="trace_music":play_cue("strings")
	reconsider()

func reset_after_load() -> void:
	for id in players:
		if id not in LOOP:players[id].stop()
	fade=0.
	last_action=""
	reconsider()
	for id in LOOP:mix[id]=expected[id]
	refresh()

func shutdown() -> void:
	hidden=true
	set_process(false)
	for voice in players.values():
		voice.stop()
		voice.stream=null
	players.clear()
	bank.clear()

func _exit_tree() -> void:
	shutdown()
