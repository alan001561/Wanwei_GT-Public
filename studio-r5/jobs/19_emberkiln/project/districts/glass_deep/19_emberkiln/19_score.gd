extends RefCounted

# 从空白单声道缓存合成。所有频率、包络、节奏和噪声种子都在这里，没有外部录音。
const RATE := 22050
const TWO_PI := TAU
const LOOPS := ["岩息","溪涧","炉底","八盏调"]
const CUES := ["石步","泥","轮","水","炭","盏","汤","添席","锔","木","钟","铃","退火"]
const PITCH := [196.0,220.0,246.94165,293.66477,329.62755,392.0,440.0,493.88330,587.32954,659.25511]
# 以半拍为单位，第一句一问，第二句下行。最后一音后留出听火与水的空白。
const MELODY := [
	[0,0,1.72,0.29],[1,3,0.81,0.40],[3,4,0.62,0.24],[4,6,1.03,0.35],
	[7,5,0.65,0.23],[9,3,1.18,0.27],[12,1,1.44,0.22],[18,5,1.0,0.32],
	[19,7,0.91,0.29],[22,8,1.34,0.30],[24,4,1.65,0.23],[27,3,0.61,0.32],
	[29,1,0.65,0.24],[31,0,2.12,0.29],[45,2,1.35,0.21],[48,5,0.72,0.23],
	[49,6,1.15,0.24],[52,4,0.61,0.20],[54,3,1.20,0.24],[56,0,2.26,0.25],
]
static var shared: Dictionary = {}
var dice := RandomNumberGenerator.new()

func library() -> Dictionary:
	if not shared.is_empty():
		return shared
	dice.seed = 19193017
	for title in LOOPS+CUES:
		var pcm := _compose(title)
		shared[title] = _encode(title,pcm,title in LOOPS)
	return shared

static func _blank(seconds: float) -> PackedFloat32Array:
	var notes := PackedFloat32Array()
	notes.resize(roundi(RATE*seconds))
	return notes

static func _encode(title: String, pcm: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var result := AudioStreamWAV.new()
	result.resource_name = "19_"+title
	result.format = AudioStreamWAV.FORMAT_16_BITS
	result.stereo = false
	result.mix_rate = RATE
	if loop:
		# 床声将尾音与首音等功率交叠 160 毫秒，接合处移到连续噪声内部。
		if title!="八盏调":
			var window := roundi(RATE*0.16)
			var size := pcm.size()-window
			for j in range(window):
				var theta := 0.5*PI*smoothstep(0.0,window-1.0,float(j))
				pcm[j] = cos(theta)*pcm[j+size]+sin(theta)*pcm[j]
			pcm.resize(size)
			var midpoint := 0.5*(pcm[0]+pcm[size-1])
			for j in range(11):
				var weight := smoothstep(0.0,10.0,float(j))
				pcm[j] = lerpf(midpoint,pcm[j],weight)
				pcm[size-1-j] = lerpf(midpoint,pcm[size-1-j],weight)
		result.loop_mode = AudioStreamWAV.LOOP_FORWARD
		result.loop_begin = 0
		result.loop_end = pcm.size()
	var data := PackedByteArray()
	data.resize(pcm.size()*2)
	var maximum := 0.001
	# 短窗参与求均值。先减普通均值再淡入会把石步头几毫秒的偏置留在成品里。
	var taper := 0.022 if loop else 0.004
	var n := 0 if loop and title!="八盏调" else maxi(2,roundi(taper*RATE))
	var mean := 0.0
	for v in pcm:
		mean += v
	var weight_sum := float(pcm.size())
	for i in range(n):
		var lost := 1.0-smoothstep(0.0,float(n),float(i))
		mean -= lost*(pcm[i]+pcm[pcm.size()-i-1])
		weight_sum -= 2.0*lost
	mean /= weight_sum
	for sample in pcm:
		maximum = maxf(maximum,absf(sample-mean))
	var norm := (18100.0 if loop else 22400.0)/maximum
	for i in range(pcm.size()):
		var weight := 1.0 if n==0 else smoothstep(0.0,float(n),float(mini(i,pcm.size()-i-1)))
		data.encode_s16(i*2,roundi((pcm[i]-mean)*weight*norm))
	result.data = data
	return result

static func _tone(buf: PackedFloat32Array, start: float, duration: float, hz: float, gain: float, loss := 5.4, attack := 0.002, sweep := 0.0) -> void:
	var begin := roundi(start*RATE)
	var n := mini(buf.size()-begin,roundi(duration*RATE))
	var w := TWO_PI*hz/RATE
	var chirp := sweep*TWO_PI/(2.0*RATE*RATE)
	var fade := exp(-loss/(RATE*duration))
	var scale := maxi(1,roundi(attack*RATE))
	for j in range(n):
		var env := minf(1.0,float(j)/scale)*minf(1.0,float(n-j-1)/150)
		buf[begin+j] += gain*env*sin(w*j+chirp*j*j)
		gain *= fade

func _grain(buf: PackedFloat32Array, start: float, duration: float, gain: float, smooth: float, loss: float, waves := 0.0) -> void:
	var offset := roundi(start*RATE)
	var n := mini(buf.size()-offset,roundi(duration*RATE))
	var fade := exp(-loss/(RATE*duration))
	var fast := 0.0
	var slow := 0.0
	for j in range(n):
		fast = lerpf(fast,dice.randf_range(-1.0,1.0),smooth)
		slow += (fast-slow)*smooth*0.19
		var level := 0.74+0.18*cos(j*TAU/RATE*waves)+0.08*cos(j*TAU/RATE*waves*2.43)
		buf[offset+j] += gain*level*(fast-slow)*minf(1.0,float(mini(j,n-1-j))/56.0)
		gain *= fade

static func _chime(buf: PackedFloat32Array, at: float, duration: float, pitch: float, strength: float, brass: bool) -> void:
	var modes := [1.0,1.496,2.018,3.168,4.070] if brass else [1.0,1.041,2.644,3.942,5.271]
	for j in range(modes.size()):
		_tone(buf,at,duration,pitch*modes[j],strength/(1.0+j*1.45),5.0+j*1.64)

func _compose(title: String) -> PackedFloat32Array:
	var out: PackedFloat32Array
	match title:
		"岩息":
			out = _blank(5.6)
			_grain(out,0,5.6,0.53,0.063,0.0,0.42)
			for j in range(5):
				_tone(out,0.01+j*0.78,2.43,97.0+j*3.3,0.037,2.9,0.48,-2.8)
		"溪涧":
			out = _blank(4.9)
			_grain(out,0,4.9,0.33,0.39,0.0,0.37)
			_grain(out,0,4.9,0.61,0.084,0.0,0.83)
			for j in range(77):
				_tone(out,dice.randf_range(0.02,4.77),0.049,dice.randf_range(325,1560),dice.randf_range(0.032,0.097),4.8,0.003,4200)
		"炉底":
			out = _blank(4.3)
			_grain(out,0,4.3,1.0,0.036,0.0,0.58)
			_grain(out,0,4.3,0.11,0.44,0.0,1.64)
			for j in range(22):
				var when := dice.randf_range(0.024,4.24)
				_grain(out,when,dice.randf_range(0.018,0.072),dice.randf_range(0.23,0.57),0.73,4.7)
				_tone(out,when,0.063,dice.randf_range(140.0,345),0.052,5.1,0.001,-790)
		"八盏调":
			out = _blank(31.68)
			for note in MELODY:
				var at: float = 0.38+note[0]*0.438
				var f: float = PITCH[note[1]]
				var amp: float = note[3]
				var length: float = note[2]
				_tone(out,at,length,f,amp,4.25,0.013,0.79)
				_tone(out,at,length,f*2.008,amp*0.34,5.9,0.005)
				_tone(out,at,length,f*3.025,amp*0.13,9.4,0.005)
				_tone(out,at+0.189,length,f*0.998,amp*0.17,3.1,0.047)
				_grain(out,at,0.067,0.061,0.56,5.1)
		"石步":
			out = _blank(0.212)
			_grain(out,0,0.076,0.44,0.46,4.8)
			_grain(out,0.051,0.154,0.31,0.186,4.85)
			_tone(out,0,0.132,157,0.56,5.1,0.006,-544)
		"泥":
			out = _blank(0.334)
			_grain(out,0,0.24,0.86,0.12,3.8)
			_tone(out,0.025,0.16,286,0.42,4.2,0.008,-1163)
			_tone(out,0.117,0.13,187,0.24,5.3,0.008,1178)
		"轮":
			out = _blank(2.35)
			_grain(out,0.023,2.25,0.24,0.13,0.2,2.44)
			# 采用手轮的同一条加减速曲线。每一转过接榫处发一次木响。
			var rev := 0
			for k in range(1,151):
				var t := k/150.0
				var now := floori(4*(t-sin(TAU*t)/TAU)+0.54)
				if rev!=now:
					_tone(out,t*2.35,0.149,193.0+13*now,0.216)
					_grain(out,t*2.35,0.18,0.38,0.45,3.8)
					rev = now
			for j in range(out.size()):
				var u := float(j)/out.size()
				var speed := 0.5-0.5*cos(TAU*u)
				out[j] += speed*0.048*sin(TAU*(63*u+63*(u-sin(TAU*u)/TAU)))
		"水","汤":
			out = _blank(0.79)
			var broth := title=="汤"
			_grain(out,0.032,0.603,0.53,0.18 if broth else 0.33,1.29,3.35)
			for j in range(15):
				_tone(out,0.041+j*0.038,0.124,268.0+22*j if broth else 484.0+29*j,0.14,4.0,0.004,1780)
			if broth:
				_chime(out,0.52,0.25,649.0,0.16,false)
		"炭","退火":
			out = _blank(0.97)
			_grain(out,0,0.93,0.86,0.076 if title=="炭" else 0.51,3.1,2.8)
			if title=="炭":
				_tone(out,0.02,0.78,118,0.11,4.2,0.023,-53)
				for j in range(8):
					_grain(out,0.01+j*0.059,0.071,0.74,0.56,5.0)
			else:
				_chime(out,0.152,0.73,760.0,0.214,false)
		"盏","锔","木":
			out = _blank(0.67)
			if title=="盏":
				_chime(out,0,0.64,862,0.54,false)
			elif title=="木":
				_tone(out,0,0.28,232,0.56)
				_tone(out,0.16,0.37,192,0.51)
				_grain(out,0,0.37,0.48,0.28,4.2)
			else:
				for j in range(3):
					_chime(out,j*0.177,0.293,1446.0-74*j,0.46,true)
					_grain(out,j*0.177,0.035,0.39,0.73,5.2)
		"添席","钟","铃":
			out = _blank(2.35)
			if title=="钟":
				_chime(out,0,2.25,246.942,0.4,true)
			elif title=="铃":
				_chime(out,0,1.76,661.0,0.6,false)
				_chime(out,0.458,1.59,667.0,0.235,false)
				_chime(out,0.924,1.39,659.0,0.076,false)
			else:
				_chime(out,0,0.86,392.0,0.44,false)
				_chime(out,0.22,0.94,493.883,0.37,false)
				_chime(out,0.57,1.68,587.33,0.32,false)
	return out
