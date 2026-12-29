extends RefCounted

## 43 组原创声源。所有声音从本文件的音高、拍位、阻尼和有界噪声生成。
## 只在内存中共享只读 PCM。音量、进度和播放节点都属于当前场景。
const RATE := 22050
const LOOPS := ["wind","water","rain","fire","grist","strings"]
const HIT := {
	# 时长、主共振、第二泛音比、衰减、噪声量、下滑量
	"wood":[.32,233.0,2.32,15.0,.14,.032],
	"stone":[.31,173.0,3.89,19.0,.56,.053],
	"deck":[.29,126.0,2.76,14.3,.29,.018],
	"strike":[.53,103.0,2.75,8.4,.123,.067],
	"click":[.181,368.0,1.83,24.8,.21,.013],
	"gate":[.88,197.0,4.37,6.1,.155,.19],
	"bell":[1.37,987.767,2.026,3.62,.016,.0012],
	"bowl":[.69,698.456,2.48,7.8,.034,.0014],
	"note":[.54,659.255,1.502,7.91,.042,.0023],
	"steam":[1.14,1142.0,1.085,2.09,1.0,0.0],
	"done":[.79,783.991,1.335,6.61,.03,.002],
	"share":[1.46,523.251,1.498,4.78,.021,.002],
	"home":[1.87,391.995,1.501,2.95,.021,.002]
}
static var library := {}

static func _pcm(waveform: PackedFloat32Array,key: String,cycle: bool,amplitude: float) -> AudioStreamWAV:
	var peak := .0001
	var total := 0.0
	for value in waveform:
		peak = maxf(peak,absf(value))
		total += value
	var mean := total/waveform.size()
	var bytes := PackedByteArray()
	bytes.resize(2*waveform.size())
	for i in waveform.size():
		var v := (waveform[i]-mean)/peak*amplitude
		if not cycle:
			v *= minf(1.0,minf(i/32.0,(waveform.size()-i-1)/256.0))
		bytes.encode_s16(2*i,clampi(roundi(v*32767),-32767,32767))
	var wav := AudioStreamWAV.new()
	wav.resource_name = "43_"+key
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = bytes
	if cycle:
		wav.loop_begin = 0
		wav.loop_end = waveform.size()
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	return wav

static func _strike(key: String) -> AudioStreamWAV:
	var spec: Array = HIT[key]
	var f := float(spec[1])
	var rng := RandomNumberGenerator.new()
	rng.seed = 4371+hash(key)
	var out := PackedFloat32Array()
	out.resize(roundi(spec[0]*RATE))
	var flow := 0.0
	for i in out.size():
		var t := float(i)/RATE
		var hiss := rng.randf_range(-1,1)
		flow = lerpf(flow,hiss,.41)
		var phase: float = TAU*f*(t+spec[5]*(1.0-exp(-17*t))*.063)
		var noise := hiss-flow
		if key=="steam":
			var shape := (1.0-exp(-t*7.4))*exp(-t*3.19)
			out[i] = shape*(flow+.54*noise)*(.84+.17*cos(31*t)+.09*sin(47*t))
			continue
		var body := sin(phase)+.44*sin(phase*spec[2])*exp(-3.15*t)+.14*sin(phase*3.09)*exp(-14*t)
		body += spec[4]*noise*exp(-18*t)
		out[i] = body*(1.0-exp(-t*576))*exp(-t*spec[3])
		if key in ["share","home","done","gate"] and t>.127:
			var h := t-.127
			var ratio := 1.333 if key=="home" else (1.202 if key=="share" else .749)
			out[i] += .56*sin(TAU*f*ratio*h)*(1.0-exp(-h*167))*exp(-h*spec[3])
	return _pcm(out,key,false,.66)

static func _bed(key: String) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 430023+hash(key)
	var frames := 44100 if key=="grist" else 66150
	var cross := 2940
	var bed := PackedFloat32Array()
	bed.resize(frames+cross)
	var deep := 0.0
	var mid := 0.0
	var edge := 0.0
	var spark := 0.0
	for i in bed.size():
		var n := rng.randf_range(-1,1)
		deep = lerpf(deep,n,.015)
		mid = lerpf(mid,n,.085)
		edge = lerpf(edge,n,.53)
		spark *= .982
		if rng.randf()<(.014 if key=="rain" else .00074):
			spark = rng.randf_range(.3,1.0)
		var t := float(i)/RATE
		match key:
			"wind":
				bed[i] = (deep+.13*(mid-deep))*(.78+.157*sin(t*4.08))+.009*sin(TAU*t*146.8+sin(t*2.08))
			"water":
				bed[i] = (.81*mid+.25*(edge-deep))*(.84+.16*sin(t*14.902))+.091*spark*sin(t*4295.0)
			"rain":
				bed[i] = (n-mid)*.125+mid*.41+spark*.28*(edge-mid)
			"fire":
				bed[i] = deep*.59+spark*edge*.431+mid*.173
			"grist":
				bed[i] = (.56*mid+.54*deep+.046*sin(TAU*t*89.5))*(.85+.15*cos(TAU*t*4.5))
	for i in cross:
		var u := float(i)/cross
		bed[i] = lerpf(bed[frames+i],bed[i],smoothstep(0.0,1.0,u))
	bed.resize(frames)
	# 接缝只软化六个样点，降雨和流水的底噪不会整段抽吸。
	for i in 6:
		bed[i] = lerpf(bed[-1],bed[i],float(i)/6.0)
	return _pcm(bed,key,true,.56)

static func _pluck(out: PackedFloat32Array,at: float,note: int,level: float,duration: float) -> void:
	var hz := 440.0*pow(2.0,(note-69.0)/12.0)
	var index := roundi(at*RATE)
	for i in roundi(duration*RATE):
		var t := float(i)/RATE
		var p := TAU*hz*t+.071*sin(24.0*t)
		var tone := sin(p)+.31*sin(2.003*p)*exp(-2.13*t)+.164*sin(3.012*p)*exp(-4.6*t)
		var e := exp(-t*3.2/duration)*(1.0-exp(-t*133.0))*minf(1.0,(duration-t)/.15)
		out[(index+i)%out.size()] += level*e*tone

static func _score() -> AudioStreamWAV:
	# 《客留一盏》四句，六拍留白。低弦在下一小节之前先出声，末句泛音衔回首拍。
	var tune := PackedFloat32Array()
	tune.resize(24*RATE)
	var phrases := [
		[62,69,71,0,69,66,64,62,0,0,0,0],
		[64,66,69,0,74,71,69,0,64,0,0,0],
		[69,71,74,76,0,74,71,0,69,66,0,0],
		[64,0,69,66,64,0,62,0,57,0,0,0]
	]
	for row in 4:
		var at := row*6.0
		_pluck(tune,at+.012,[38,40,43,38][row],.47,4.8)
		_pluck(tune,at+2.989,[45,47,50,45][row],.36,3.81)
		for j in phrases[row].size():
			var midi := int(phrases[row][j])
			if midi>0:
				var moment: float = at+.5*j+(.037 if j%2 else 0.0)
				_pluck(tune,moment,midi,.47 if j%3==0 else .32,1.87 if j>5 else 1.42)
				_pluck(tune,moment+.187,midi+12,.051,1.1)
	return _pcm(tune,"strings",true,.61)

static func get_bank() -> Dictionary:
	if library.is_empty():
		for sound in LOOPS:
			library[sound] = _score() if sound=="strings" else _bed(sound)
		for sound in HIT:
			library[sound] = _strike(sound)
	return library
