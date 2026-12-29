extends RefCounted

## 墨潮珊庭原声。音程、拨弦泛音、陶器与潮声均由本组计算。单声道，无采样库。
const RATE:=22050
const LOOPED:=["shore","kettle","rain","ribbon"]
const NAMES:={"shore":"洞口两次返潮","kettle":"灶上米沸","rain":"细雨过瓦","ribbon":"半盏月 · 拨弦",
	"dry":"板岩步","wet":"浅汀步","shell":"双壳相扣","leaf":"提起湿藻","chime":"报汐铃",
	"cook":"揭釜","served":"双碗相邀","craft":"铜扣锁合","page":"翻看旧物","window":"沉窗回音","gate":"界索轻震","need":"空勺"}
static var library:Dictionary={}
var samples:=PackedFloat32Array()
var seed42:=RandomNumberGenerator.new()

func bank() -> Dictionary:
	if not library.is_empty(): return library
	for key in NAMES:
		seed42.seed=42950+NAMES.keys().find(key)*1591
		_compose(key)
		library[key]=_pcm(key)
	samples.clear()
	return library

func _begin(seconds:float) -> void:
	samples.resize(roundi(seconds*RATE))
	samples.fill(0.)

func _tone(start:float,hz:float,duration:float,gain:float,drop:=4.5,glide:=0.,rise:=.004) -> void:
	var offset:=roundi(start*RATE)
	var n:=mini(roundi(duration*RATE),samples.size()-offset)
	var a:=TAU*hz/RATE
	var b:=TAU*glide/RATE/maxi(1,n)
	var attack:=1./maxf(1.,rise*RATE)
	for j in n:
		var t:=float(j)/n
		var envelope:=minf(1.,j*attack)*exp(-drop*t)*minf((1.-t)*24.,1.)
		samples[offset+j]+=sin((a+b*j*.5)*j)*envelope*gain

func _wash(start:float,duration:float,gain:float,slow:float,fast:float,curve:float) -> void:
	# 两种时间常数相减，既去直流又保留不同材料的沙响。
	var offset:=roundi(start*RATE)
	var n:=roundi(duration*RATE)
	var bottom:=0.
	var top:=0.
	for j in n:
		var w:=seed42.randf_range(-1.,1.)
		bottom+=slow*(w-bottom)
		top+=fast*(w-top)
		var t:=float(j)/n
		var envelope:=sin(PI*pow(t,curve))
		samples[(offset+j)%samples.size()]+=(top-bottom)*envelope*gain

func _pluck(start:float,hz:float,strength:float) -> void:
	_tone(start,hz,2.86,strength,5.1,-1.1,.008)
	_tone(start+.003,hz*2.003,1.5,strength*.31,5.8,1.)
	_tone(start+.011,hz*3.016,.77,strength*.163)
	_tone(start+.146,hz*.998,1.8,strength*.17,3.9,0.,.031)
	_wash(start,.039,strength*.218,.17,.72,.47)

func _bell(hz:float,t:float,power:float,life:float) -> void:
	for mode in [[1.,.87,1.],[1.476,.59,.71],[2.031,.46,.83],[2.738,.24,.39],[4.194,.073,.26]]:
		_tone(t,hz*mode[0],life*mode[2],power*mode[1],4.8,1.24,.0019)
	_tone(t+.127,hz*.997,life*.89,power*.22,4.28,0.,.026)

func _compose(key:String) -> void:
	match key:
		"shore":
			_begin(7.83)
			for j in 5:
				_wash(j*1.566,3.59,.69,.021,.113,.77)
				_wash(j*1.566+.38,2.13,.152,.112,.44,.49)
			for j in 12:
				var t:=seed42.randf_range(.13,7.32)
				_tone(t,seed42.randf_range(660.,930.),.159,.049,6.42,616.)
				_tone(t+.191,522.,.29,.017)
		"kettle":
			_begin(2.83)
			for i in 4: _wash(i*.705,1.79,.19,.037,.37,.86)
			for j in 72:
				var t:=seed42.randf_range(.05,2.69)
				_tone(t,seed42.randf_range(236.,731.),.102,.103,5.2,1362.)
		"rain":
			_begin(3.51)
			for i in 3: _wash(i*1.17,2.43,.22,.095,.64,.92)
			for j in 49:
				var t:=seed42.randf_range(.01,3.42)
				_wash(t,.048,.24,.085,.8,.27)
				_tone(t,1036.+seed42.randf_range(-356.,840.),.074,.071,5.9,-61.)
		"ribbon":
			_begin(18.)
			# 半盏月。四个呼吸段之间让潮声回答，结尾留一拍空白。
			for note in [[.13,196.,.49],[.42,392.,.78],[1.47,440.,.51],[1.94,587.33,.61],
				[3.02,659.25,.73],[3.87,587.33,.43],[4.51,293.66,.37],[5.21,493.88,.57],
				[6.14,392.,.54],[7.95,220.,.47],[8.07,440.,.57],[9.26,493.88,.54],
				[9.82,659.25,.73],[10.26,783.99,.39],[11.17,587.33,.62],[12.42,246.94,.33],
				[12.71,493.88,.39],[13.64,440.,.53],[14.21,392.,.77],[14.25,196.,.36]]:
				_pluck(note[0],note[1],note[2])
		"dry","wet":
			_begin(.247 if key=="dry" else .31)
			_tone(.006,173.,.164,.41,5.4,-72.)
			_wash(0.,.119,.55,.036,.312,.37)
			if key=="dry":
				_wash(.048,.16,.317,.129,.627,.32)
				_tone(.021,482.,.11,.116,4.9,-64.)
			else:
				_wash(.037,.239,.68,.113,.78,.43)
				for i in 4: _tone(.036+.032*i,395.+114*i,.104,.109,5.,791.)
		"shell":
			_begin(.65)
			_bell(971.,.016,.5,.34)
			_bell(1454.,.089,.39,.49)
		"leaf":
			_begin(.58)
			_wash(0.,.346,.65,.025,.414,.77)
			_tone(.117,527.,.32,.149,4.,443.)
			_tone(.237,798.,.239,.104,5.,684.)
		"chime":
			_begin(4.67)
			_bell(293.66,.018,1.,4.14)
			_bell(293.66,.51,.27,2.97)
			_bell(440.,1.11,.13,2.55)
		"cook":
			_begin(1.49)
			_wash(.02,.99,.65,.043,.427,.65)
			_bell(468.,.067,.34,.64)
			_pluck(.32,587.33,.34)
		"served":
			_begin(2.59)
			_bell(783.99,0.,.43,.63)
			_bell(989.,.19,.34,.49)
			_pluck(.25,392.,.49)
			_pluck(.46,587.33,.36)
			_pluck(.84,659.25,.36)
			_pluck(1.02,783.99,.28)
		"craft":
			_begin(.62)
			_wash(.02,.117,.52,.08,.59,.39)
			_bell(695.,.081,.36,.44)
		"page":
			_begin(.395)
			_wash(.017,.186,.24,.08,.42,.49)
			_tone(.06,658.,.273,.09,4.1,2.,.014)
		"window":
			_begin(1.84)
			_wash(.07,1.63,.32,.013,.127,1.11)
			_tone(.11,329.63,1.35,.147,2.6,3.,.24)
			_tone(.36,493.88,1.41,.091,2.8,-3.,.31)
		"gate":
			_begin(1.12)
			_wash(.0,.46,.38,.01,.149,.46)
			_pluck(.127,196.,.35)
		"need":
			_begin(.39)
			_tone(0.,274.,.19,.54,5.1,-153.)
			_tone(.103,198.,.22,.36,4.6,-46.)

func _pcm(key:String) -> AudioStreamWAV:
	var n:=samples.size()
	# 端部对称过零，移除直流，再按独立峰值预留混音余量。
	var bias:=0.
	for value in samples: bias+=value
	bias/=n
	var peak:=.00001
	var tail:=.028*RATE if key in LOOPED else .003*RATE
	for i in n:
		var fade:=smoothstep(0.,tail,minf(i,n-1-i))
		samples[i]=(samples[i]-bias)*fade
		peak=maxf(peak,absf(samples[i]))
	var data:=PackedByteArray()
	data.resize(n*2)
	for i in n: data.encode_s16(2*i,roundi(samples[i]*22300./peak))
	var wav:=AudioStreamWAV.new()
	wav.resource_name="42_"+NAMES[key]
	wav.format=AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate=RATE
	wav.stereo=false
	wav.data=data
	if key in LOOPED:
		wav.loop_begin=0
		wav.loop_end=n
		wav.loop_mode=AudioStreamWAV.LOOP_FORWARD
	return wav
