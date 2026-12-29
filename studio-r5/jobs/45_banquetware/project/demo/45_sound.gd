extends Node
## 水、风、雨、炭火和器物在内存合成，只在独立演示实例中生效。
## 不创建或修改宿主 AudioServer 总线，不落盘，不加载外部录音。

const RATE := 22050
var actions: Array[AudioStreamPlayer] = []
var room: AudioStreamPlayer
var chime: AudioStreamPlayer
var clips := {}
var muted := false
var playback := false
var played := {}
var lane := 0
var music_time := 5.4
var index := 0
var ambience := {}
var levels := {}
var stride := 0
var phrase := 0
var volume := {"room":1.,"action":1.,"music":1.}
const LANES:=["room","action","music"]
var notes:=0
var waterways:={}
var near_water:=0.
var last_ear:=Vector3.INF
var water_gain:=0.

func index_water(layout:Dictionary):
	for course in layout.waterways:
		for q in course[1]:
			_register_water(Vector3(q[0],q[1],q[2]),.84)
	for q in layout.cascades:
		_register_water(Vector3(q[0],q[1],q[2]),1.25)
	for q in layout.wheels:
		_register_water(Vector3(q[0],q[1],q[2]),1.)

func _register_water(q:Vector3,energy:float):
	var cell:=Vector2i(floori(q.x/72.),floori(q.z/72.))
	for i in range(-1,2):
		for j in range(-1,2):
			var at:=cell+Vector2i(i,j)
			if not waterways.has(at):
				waterways[at]=[]
			waterways[at].append([q,energy])

func level_at(p:Vector3)->float:
	var v:=0.
	var cell:=Vector2i(floori(p.x/72.),floori(p.z/72.))
	for entry in waterways.get(cell,[]):
		v=maxf(v,float(entry[1])*(1.-smoothstep(8.,68.,p.distance_to(entry[0]))))
	return v

func change(i:int,delta:float):
	if i<0 or i>=LANES.size():
		return
	var name0:String=LANES[i]
	volume[name0]=clampf(snappedf(volume[name0]+delta,.1),0.,1.)
	if volume[name0]==0.:
		if i==1:
			for voice in actions:
				voice.stop()
		elif i==2:
			chime.stop()
		else:
			for item in ambience.values():
				item.volume_db=-80.

func _ready():
	playback = AudioServer.get_driver_name() != "Dummy"
	for i in 3:
		var p := AudioStreamPlayer.new()
		p.name = "45_Action" + str(i)
		p.volume_db = -13.5
		add_child(p)
		actions.append(p)
	room = AudioStreamPlayer.new()
	room.name = "45_Water"
	room.volume_db = -23
	add_child(room)
	chime = AudioStreamPlayer.new()
	chime.name = "45_Music"
	chime.volume_db = -23
	add_child(chime)
	for item in [["board",.55,211.],["hearth",.96,387.],["plate",.64,1047.],
				["table",1.23,659.25],["ready",.49,784.],["taste",.39,837.],
				["gate",1.17,246.94],["story",.61,523.25],["choose",.36,987.77],
				["wood",.36,183.],["stone",.35,286.],["wet",.41,397.]]:
		clips[item[0]] = _sound(item[0], item[1], item[2])
	room.stream = _sound("water",2.26,232.)
	ambience.water=room
	for key in ["wind","rain","charcoal"]:
		var layer:=AudioStreamPlayer.new()
		layer.name="45_"+key
		layer.stream=_sound(key,2.91,194.)
		layer.volume_db=-72.
		add_child(layer)
		ambience[key]=layer
	if playback:
		for layer in ambience.values():
			layer.play()

func _sound(kind: String, seconds: float, hz: float) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 45011+kind.hash()
	var n := int(seconds*RATE)
	var data := PackedByteArray()
	data.resize(n*2)
	var filter := 0.
	var narrow := 0.
	for j in n:
		var t := float(j)/RATE
		var v := TAU*t*hz
		var noise := rng.randf_range(-1.,1.)
		filter = lerpf(filter, noise, .117)
		narrow = lerpf(narrow, filter, .031)
		var sample := 0.
		match kind:
			"water":
				sample = (filter-narrow)*.96 + .18*narrow
				var phase := fmod(t+.165,.388)
				sample += .035*sin(TAU*phase*(703+phase*1333))*exp(-21*phase)
			"board":
				var phase := fmod(t,.166)
				sample = (.41*sin(phase*TAU*hz)+.17*sin(phase*TAU*hz*2.715)+.32*noise)*exp(-53*phase)
			"stone","wood","wet":
				var phase: float=maxf(0.,t-.097)
				sample=(.31*filter+.079*sin(v)+.037*sin(v*1.611))*exp(-51*t)
				sample+=float(t>.097)*(.26*filter+.075*sin(v*.81))*exp(-37*phase)
				if kind=="wet":
					sample+=.27*(noise-filter)*exp(-19*t)
			"rain":
				var phase:=fmod(t+.005,.161)
				sample=.64*(filter-narrow)+.174*noise+.083*sin(phase*TAU*(1530.-2810.*phase))*exp(-81*phase)
			"wind":
				sample=(narrow*1.49+.011*sin(v*.8))*(.61+.3*sin(t*2.166))
			"charcoal":
				sample=.265*filter+.043*narrow
				if int(t*19.)%7==2:
					sample+=.52*noise*exp(-163.*fmod(t,1./19.))
			"hearth", "taste":
				sample = (filter*1.2 + noise*.075)*sin(PI*t/seconds) * (.66+.26*sin(t*51))
			_:
				sample = .33*sin(v)*exp(-3.7*t) + .16*sin(2.69*v)*exp(-7.11*t)
				sample += .13*sin(v*3.878)*exp(-12.3*t)
				if kind == "table":
					sample += .19*sin(v*1.5)*exp(-2.3*t)
		var blend := minf(minf(1., t*453.), (n-1-j)*139./RATE)
		data.encode_s16(j*2, int(clampf(sample*blend,-.973,.973)*32766))
	var stream := AudioStreamWAV.new()
	stream.mix_rate = RATE
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.stereo = false
	stream.data = data
	if kind in ["water","wind","rain","charcoal"]:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = n
	return stream

func cue(key: String, _message := ""):
	if muted or volume.action<=0. or not clips.has(key):
		return
	played[key] = played.get(key,0)+1
	if not playback:
		return
	var p := actions[lane]
	p.volume_db=(-25. if key in ["stone","wood","wet"] else -13.5)+linear_to_db(maxf(.0001,volume.action))
	p.pitch_scale=.966+.068*(stride%2) if key in ["stone","wood","wet"] else 1.
	p.stream = clips[key]
	p.play()
	lane = (lane+1)%actions.size()

func toggle():
	muted = not muted
	for layer in ambience.values():
		layer.stream_paused=muted
	if muted:
		chime.stop()
		for p in actions:
			p.stop()

func step(wood: bool,wet: bool):
	stride+=1
	cue("wet" if wet else ("wood" if wood else "stone"))

func banquet(count: int):
	phrase=count%3
	music_time=.63

func place(p: Vector3,rain: float,kitchen: int,under_roof:bool,delta:float):
	if last_ear.distance_squared_to(p)>1.:
		near_water=level_at(p)
		last_ear=p
	var w:=1.-exp(-5.*delta)
	water_gain=lerpf(water_gain,near_water,w)
	levels={"water":-39.+21.*water_gain,"wind":-35.+clampf(p.y*.33,-6.,11.)-(7. if under_roof else 0.),
		"rain":-72.+(43. if under_roof else 50.)*rain,"charcoal":-24. if kitchen>=0 else -72.}
	for key in ambience:
		var layer: AudioStreamPlayer=ambience[key]
		layer.volume_db=lerpf(layer.volume_db,levels[key]+linear_to_db(maxf(.0001,volume.room)),w) if volume.room>0. else -80.

func _process(delta: float):
	if muted or volume.music<=0.:
		return
	music_time -= delta
	if music_time > 0:
		return
	var scale: Array = [[.5,.666667,.75,.56123,.5,.75,.666667],[.75,.841,.666667,.5,.56123,.5,.666667],
						[.666667,.5,.749,.841,.999,.841,.75]][phrase]
	chime.pitch_scale = scale[index]
	chime.volume_db=-23.+linear_to_db(maxf(.0001,volume.music))
	if playback:
		chime.stream = clips.table
		chime.play()
	notes+=1
	index = (index+1)%scale.size()
	music_time = 1.56 if index in [1,2,5] else 6.84

func _exit_tree():
	for p in actions + ambience.values() + [chime]:
		if is_instance_valid(p):
			p.stop()
			p.stream = null
