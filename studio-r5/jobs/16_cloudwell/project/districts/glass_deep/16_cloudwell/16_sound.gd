extends Node3D

const Root := "res://districts/glass_deep/16_cloudwell/audio/16_"
const Plan = preload("16_plan.gd")
const CLIPS := ["hollow","brook","drip","wheel","air_song","step","splash","join","harvest","cook","take","read","share"]
const EVENT := {"share":"share","join":"join","cook":"cook","take":"take","read":"read","home":"read",
	"spill":"splash","ready":"take","harvest":"harvest","finish":"read"}
var bank := {}
var tracks := {"environment":[], "action":[], "music":[]}
var levels := {"environment":.78,"action":.9,"music":.39}
var muted := false
var outside := false
var actors := []
var loopers := {}
var cursor := 0
var pace := 0
var last_tier := -1
var requested_loops := {}
var mixing := DisplayServer.get_name() != "headless"
var last_action := ""

func construct() -> void:
	name = "16_井音"
	position = Plan.SPAWN
	for id in CLIPS:
		bank[id] = load(Root+id+".res")
	loop_at("hollow","hollow",Vector3.ZERO,-9,"environment",false)
	loop_at("song","air_song",Vector3.ZERO,-13,"music",false)
	loop_at("leak","drip",Vector3(2.27,.56,-10.52),-2)
	loop_at("canal","brook",Vector3(2.17,.13,-12),-7)
	loop_at("mill","wheel",Plan.PLACES[2]+Vector3(0,1.3,-2.1),-3)
	loop_at("ford","brook",Vector3(-25,-8.86,-47),-5)
	for i in 4:
		loop_at("fall_%d"%i,"brook",Plan.FIELDS[i*3].interaction-Vector3(6.16,0,0),-9)
	for i in 6:
		var player := AudioStreamPlayer3D.new()
		player.name = "16_动作_%d"%i
		player.unit_size = 4.5
		player.max_distance = 26
		player.attenuation_filter_cutoff_hz = 9200
		add_child(player)
		tracks.action.append([player,-2])
		actors.append(player)
	apply_mix()

func loop_at(id: String, sample: String, p: Vector3, gain: float, group: String="environment", spatial:=true) -> void:
	var a
	if spatial:
		a = AudioStreamPlayer3D.new()
		a.position = p
		a.unit_size = 3.7
		a.max_distance = 20 if id!="ford" else 32
		a.attenuation_filter_cutoff_hz = 8300.0
	else:
		a = AudioStreamPlayer.new()
	a.name = "16_"+id
	a.stream = bank[sample]
	add_child(a)
	tracks[group].append([a,gain])
	loopers[id]=a

func apply_mix() -> void:
	for group in levels:
		var volume := clampf(levels[group],0.0,1.0)
		for pair in tracks[group]:
			var gain: float = pair[1]
			pair[0].volume_db = -80.0 if muted or outside or volume<=0.0001 else linear_to_db(volume)+gain

func update_flow(tier: int) -> void:
	if tier==last_tier:
		return
	last_tier=tier
	for id in loopers:
		var on: bool = id in ["hollow","song","ford"]
		match id:
			"leak": on=tier==0
			"canal": on=tier>0
			"mill": on=tier>=2
		if id.begins_with("fall_"):
			on=tier>int(id.get_slice("_",1))
		requested_loops[id]=on
		if not mixing:
			continue
		var a=loopers[id]
		if on and not a.playing:
			a.play(fmod(float(loopers.keys().find(id))*.823,a.stream.get_length()))
		elif not on and a.playing:
			a.stop()

func event(id: String, p: Vector3) -> void:
	if EVENT.has(id):
		action(EVENT[id],p,1.0)

func action(sample: String, p: Vector3, speed: float) -> void:
	if muted or outside:
		return
	last_action = sample
	if not mixing:
		return
	var a: AudioStreamPlayer3D = actors[cursor]
	cursor=(cursor+1)%actors.size()
	a.stop()
	a.position=p-Plan.SPAWN
	a.stream=bank[sample]
	a.pitch_scale=speed
	a.play()

func footstep(p: Vector3) -> void:
	var q:=p-Plan.SPAWN
	var in_stream:=q.x < -3 and q.x > -47 and q.y < -5.6 and q.z < -30
	pace=(pace+1)%6
	action("splash" if in_stream else "step",p,[.99,1.07,.93,1.04,.97,1.094][pace])

func focus(p: Vector3) -> void:
	var q:=p-Plan.SPAWN
	var out:=not Plan.inside(p)
	if outside!=out:
		outside=out
		apply_mix()
	loopers.song.stream_paused = q.length()>205.0

func halt() -> void:
	for group in tracks.values():
		for pair in group:
			if is_instance_valid(pair[0]):
				pair[0].stop()

func _exit_tree() -> void:
	halt()
