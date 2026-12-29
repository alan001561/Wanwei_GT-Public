extends Node

## 三路临时混音总线只存在于独立演示。退出时按名称回收，由宿主选用时无需挂载。
const DIR:="res://districts/glass_deep/36_slatequay/data/"
const CHANNELS:={"air":"36_岸声","touch":"36_动作","tune":"36_短调"}
var channels:={}
var created:=PackedStringArray()
var streams:={}
var route:={}
var ambience:={}
var sources:={"river":[],"fire":[]}
var source_site:={}
var roof:=false
var taps: Array[AudioStreamPlayer]=[]
var turn:=0
var quiet:=false
var closing:=false
var last_tap:=""
var scene
var avatar

func install(district,person) -> void:
	scene=district
	avatar=person
	for item in scene.layout.sources:
		if sources.has(item[0]):sources[item[0]].append(scene.ground.v(item[1]))
	source_site["steam"]=scene.ground.v(scene.layout.special.lid)
	source_site["wheel"]=scene.ground.v(scene.layout.special.wheel)
	source_site["river"]=sources.river[0]
	source_site["fire"]=sources.fire[0]
	for key in CHANNELS:
		var label: String=CHANNELS[key]
		if AudioServer.get_bus_index(label)<0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count-1,label)
			created.append(label)
		channels[key]=label
	var bank:=FileAccess.get_file_as_bytes(DIR+"36_sound.w36")
	var data: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(DIR+"36_sound.json"))
	for key in data:
		var item: Dictionary=data[key]
		var stream:=AudioStreamWAV.new()
		stream.resource_name="36_"+key
		stream.format=AudioStreamWAV.FORMAT_16_BITS
		stream.mix_rate=int(item.rate)
		stream.stereo=false
		stream.data=bank.slice(int(item.offset),int(item.offset)+int(item.bytes))
		stream.loop_end=int(item.bytes)/2
		route[key]=channels[item.route]
		streams[key]=stream
		if item.loop:
			stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
			var player
			if source_site.has(key):
				player=AudioStreamPlayer3D.new()
				# 以现有声压包络管远近，空间节点管方向。给另一侧耳朵保留信号。
				player.attenuation_model=AudioStreamPlayer3D.ATTENUATION_DISABLED
				player.panning_strength=.735 if key in ["wheel","steam"] else .533
				player.position=scene.BASE+source_site[key]
				player.attenuation_filter_cutoff_hz=12500.
			else:player=AudioStreamPlayer.new()
			player.name="36_"+key
			player.bus=route[key]
			player.stream=stream
			player.volume_db=-38
			add_child(player)
			player.play()
			ambience[key]=player
	for i in range(6):
		var tap:=AudioStreamPlayer.new()
		tap.name="36_应声%d"%i
		tap.bus=channels.touch
		tap.max_polyphony=2
		add_child(tap)
		taps.append(tap)
	avatar.foot.connect(on_foot)
	scene.changed.connect(on_scene)

func toggle() -> void:
	quiet=not quiet
	for key in created:
		AudioServer.set_bus_mute(AudioServer.get_bus_index(key),quiet)

func on_scene(kind: String,_line: String) -> void:
	if kind=="meal":
		ping(["creel","creel","lid","dish","home"][scene.stage-1])
	elif kind=="note":
		var cues:={"h_account":"beads","h_salt":"pour","h_oar":"rowlock","h_reed":"bamboo","h_steam":"lid","h_share":"dish","rope":"rowlock","mill":"rowlock","rain":"bamboo","old_toll":"beads"}
		ping(cues.get(scene.last_note.trim_prefix(scene.REGION+"_"),"note"),-9.)
	elif kind=="ready":
		ping("note",-10.)

func on_foot(_p: Vector3,side: int,kind: String,damp: float,_angle: float) -> void:
	var foot: String="wood" if kind in ["木廊","屋内"] else ("wet" if damp>.51 else "slate")
	ping(foot+str(1 if side==1 else 0),-10.1)

func ping(key: String,db:=-6.) -> void:
	if closing:return
	last_tap=key
	var player:=taps[turn%taps.size()]
	turn+=1
	player.stream=streams[key]
	player.volume_db=db
	player.pitch_scale=1.+.023*sin(turn*1.812)
	player.play()

func _nearest(key: String,p: Vector3,reach: float) -> float:
	var last: Vector3=source_site[key]
	var closest:=p.distance_to(last)
	var selected:=last
	for q: Vector3 in sources[key]:
		var distance:=p.distance_to(q)
		if distance+.64<closest:
			closest=distance
			selected=q
	if selected!=last:
		source_site[key]=selected
		ambience[key].position=scene.BASE+selected
	# 相邻河湾在无声处换向，过桥与退入灶间时不让水声突然反跳。
	ambience[key].panning_strength=(.47 if key=="river" else .636)*smoothstep(0.,4.8,reach-closest)
	return 1.-minf(1.,closest/reach)

func _process(delta: float) -> void:
	if not is_instance_valid(avatar):return
	var p: Vector3=avatar.global_position-scene.BASE
	var near_water:=_nearest("river",p,32.)
	var near_kiln:=_nearest("fire",p,26.)
	if scene.view!=null:
		roof=scene.view.effects.current_shelter
	else:roof=avatar.surface in ["木廊","屋内","接应","桥下"]
	var levels:={"river":-25.+near_water*14.8-(3.9 if roof else 0.),"drizzle":-61.+pow(scene.rain,.38)*41.-(6.7 if roof else 0.),
		"fire":-69.+near_kiln*61.,
		"wheel":-11.-minf(54.,p.distance_to(source_site.wheel)*.643)-(4.1 if roof else 0.),
		"steam":-13.-minf(58.,p.distance_to(source_site.steam)*2.95)-(0 if scene.stage==2 else 13),
		"quay":-18.3+1.6*scene.night}
	for key in levels:
		ambience[key].volume_db=lerpf(ambience[key].volume_db,levels[key],1.-exp(-3.14*delta))

func silence() -> void:
	closing=true
	set_process(false)
	for player in ambience.values():
		player.stop()
		player.stream=null
	for player in taps:
		player.stop()
		player.stream=null

func drain() -> void:
	# 一次同步步行可长于整个计时器。先越过积压帧，再让混音线程收到停止并回收过期流。
	silence()
	var tree:=get_tree()
	var start:=Time.get_ticks_usec()
	var n:=0
	while Time.get_ticks_usec()-start<420000 or n<6:
		await tree.process_frame
		n+=1
func _exit_tree() -> void:
	silence()
	for key in created:
		var idx:=AudioServer.get_bus_index(key)
		if idx>0:AudioServer.remove_bus(idx)
