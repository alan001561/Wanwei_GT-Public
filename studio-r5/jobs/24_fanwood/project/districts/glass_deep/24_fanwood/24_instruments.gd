extends RefCounted
## 本区声源母件。单声道十六位；噪声只从本地固定种子产生。没有导入音频或外部采样。
const RATE:=16000
const CYCLE:=["wind","water","stone","steam"]
const SECONDS:={
	"wind":3.6,"water":2.4,"stone":1.26,"steam":1.9,
	"step":.21,"deck":.28,"rise":.74,"land":.41,"plumes":.46,"clay":.62,
	"bamboo":1.43,"rope":.46,"lid":.52,"powder":.68,"pluck":1.9,"cloth":.54
}
var bank:Dictionary={}
var data_bytes:=0
var built_ms:=0

func prepare() -> void:
	if not bank.is_empty(): return
	var began:=Time.get_ticks_msec()
	var seed_index:=0
	for key:String in SECONDS:
		seed_index+=1
		var frames:=roundi(SECONDS[key]*RATE)
		var seam:=roundi(.19*RATE) if key in CYCLE else 0
		var raw:=_draw(key,seed_index,frames,seam)
		var samples:=PackedByteArray()
		samples.resize(frames*2)
		# 原音头延续尾音。前 190 毫秒用余弦将延续段接到新一轮，接缝无零幅停顿。
		for j in frames:
			var out:=float(raw[j])
			if j<seam:
				var f:=.5-.5*cos(PI*j/seam)
				out=lerpf(raw[j+frames],out,f)
			elif seam==0:
				out*=smoothstep(0.,.003*RATE,j)*smoothstep(0.,.053*RATE,frames-1-j)
			samples.encode_s16(j*2,roundi(26750.*out/(1.+absf(out))))
		var voice:=AudioStreamWAV.new()
		voice.resource_name="24_"+key
		voice.mix_rate=RATE
		voice.format=AudioStreamWAV.FORMAT_16_BITS
		voice.stereo=false
		voice.data=samples
		if seam>0:
			voice.loop_begin=0
			voice.loop_end=frames
			voice.loop_mode=AudioStreamWAV.LOOP_FORWARD
		bank[key]=voice
		data_bytes+=samples.size()
	built_ms=Time.get_ticks_msec()-began

func _draw(key:String,index:int,n:int,blend:int) -> PackedFloat32Array:
	var rng:=RandomNumberGenerator.new()
	rng.seed=240578+index*193
	var wave:=PackedFloat32Array()
	wave.resize(n+blend)
	var bass:=0.
	var body:=0.
	var breath:=0.
	var echo:=0.
	var phase:=0.
	for i in wave.size():
		var t:=i/float(RATE)
		var u:=float(i)/n
		var grain:=rng.randf_range(-1.,1.)
		bass+=.028*(grain-bass)
		body+=.17*(grain-body)
		breath+=.62*(grain-breath)
		var dry:=body-bass
		var hiss:=grain-breath
		var value:=0.
		match key:
			"wind":
				var swell:=.7+.23*sin(TAU*u-.44)+.12*cos(TAU*u*3.)
				phase+=TAU*(274.+9.5*sin(TAU*u*2.)+2.7*sin(TAU*u*7.))/RATE
				value=swell*(1.77*bass+.47*dry+.055*hiss+.022*sin(phase)*cos(phase*.503))
			"water":
				# 轮斗转过水槽，水柱间有长短不一的泼溅与木榫声。
				var j:=fposmod(u*6.,1.)
				var drop:=exp(-6.8*j)
				value=.48*dry+.21*breath+.19*hiss
				value+=drop*(.54*dry+.18*sin(53.*j)*exp(-11.*j)+.109*sin(425.*j-57.*j*j))
			"stone":
				var angle:=TAU*u
				var press:=.67-.21*cos(angle)+.11*sin(angle*3.)
				value=press*(1.38*bass+.78*body+.23*hiss)+.079*sin(151.*angle+sin(9.*angle))
			"steam":
				var tap:=fposmod(u*4.,1.)
				value=(.64+.16*cos(2.*TAU*u))*(.72*hiss+.32*dry)
				value+=.12*sin(680.*tap)*exp(-23.*tap)
			"step":
				value=(1.3*dry+.64*sin(TAU*(123.-172.*t)*t))*exp(-36.*t)
				value+=.77*hiss*exp(-47.*absf(t-.074))
			"deck":
				value=.68*sin(TAU*151.*t)*exp(-14.*t)+.45*sin(TAU*287.*t)*exp(-19.*t)
				value+=(1.06*dry+.48*hiss)*exp(-39.*t)
			"rise":
				value=(.46*dry+.36*hiss+.134*sin(TAU*t*(290.+157.*t)))*sin(PI*pow(u,.56))
			"land":
				value=exp(-15.*t)*(1.5*bass+.62*sin(TAU*t*(102.-98.*t)))+.49*hiss*exp(-16.*absf(t-.068))
			"plumes":
				value=(.67*hiss+.83*dry)*(.19+exp(-32.*absf(t-.073))+.63*exp(-25.*absf(t-.216)))*sin(PI*pow(u,.54))
			"clay":
				value=.42*sin(TAU*615.*t)*exp(-8.3*t)+.27*sin(TAU*1383.*t)*exp(-13.*t)
				value+=.28*sin(TAU*t*(1240.-492.*t))*exp(-17.*absf(t-.162))
			"bamboo":
				# 竹筒的气声与孔音同起，末尾只有管壁的弱共鸣。
				var note:=TAU*392.*t+.036*sin(TAU*5.1*t)
				value=(.64*sin(note)+.162*sin(2.*note)+.063*sin(3.013*note)+.13*dry)*smoothstep(0.,.013,t)*exp(-3.43*t)
				value+=.22*hiss*exp(-45.*t)
			"rope":
				phase+=TAU*(147.+40.*sin(13.*t)+135.*t)/RATE
				value=(.41*dry+.1*sin(phase)*sin(phase*2.7))*sin(PI*u)*(.89+.32*cos(t*122.))
			"lid":
				var after:=maxf(0.,t-.068)
				value=(.56*sin(1920.*t)+dry)*exp(-25.*t)+(.39*sin(2548.*after)+.16*sin(4760.*after))*exp(-14.*after)
			"powder":
				value=(.44*hiss+.73*dry)*sin(PI*u)*(.79+.21*cos(36.*t))
				value+=.12*sin(TAU*884.*t)*exp(-13.*absf(t-.421))
			"cloth":
				value=(.36*hiss+.91*body)*(.77+.23*cos(27.*t))*sin(PI*pow(u,.68))
			"pluck":
				var theta:=TAU*293.6648*t
				value=.61*sin(theta+.026*sin(theta*3.))*exp(-2.74*t)
				value+=.24*sin(theta*2.006)*exp(-4.83*t)+.124*sin(theta*3.018)*exp(-7.46*t)+.27*dry*exp(-40.*t)
		# 仅短音加一次极轻的岩室早反射，避免给连续声多加一层混响。
		if blend==0 and i>859: echo=.102*wave[i-859]
		wave[i]=value+echo
	return wave
