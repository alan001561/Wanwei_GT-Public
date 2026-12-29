extends SceneTree
# 本组原创声源。整数采样点上生成噪声、共鸣和旋律，不调用麦克风或外部采样库。
# 输出为标准单声道 RIFF PCM，扩展名 .s41 用于避免编辑器再次重采样。
const RATE:=22050
const ROOT:="res://districts/glass_deep/41_cedarpiazza/sound/"
const LOOPS:={"wind":4.3,"river":4.8,"kiln":3.4,"rain":4.1,"paddle":3.2,"theme":19.2}
const SHORT:={"heel":.29,"quick":.215,"coin":.73,"grind":1.42,"oven":.78,"lift":.74,
	"bell":2.1,"place":.85,"home":1.67,"baked":1.24,"turn":.92,
	"grain":.59,"pour":1.03,"water":1.14,"cloth":.51,"leaves":.7,"pot":.71,"paper":.63,
	"honey":.75,"knot":.47,"strings":2.86,"lid":.73,"fan":.44,"pair":1.27}
var rng:=RandomNumberGenerator.new()
var track:=PackedFloat32Array()
var max_count:=0
var output:=""
var bytes:=0

func _tone(start:float,length:float,freq:float,weight:float,decay:float,sweep:=0.,attack:=.003,phase:=0.) -> void:
	var index:=roundi(RATE*start)
	var count:=mini(roundi(RATE*length),max_count-index)
	var rate:=1./RATE
	for j in count:
		var t:=j*rate
		var envelope:=minf(1.,t/attack)*exp(-decay*t)*minf(1.,(count-j)*rate/.025)
		track[index+j]+=weight*envelope*sin(phase+TAU*t*(freq+sweep*t*.5))

func _rustle(start:float,length:float,w:float,low:float,high:float,attack:float,decay:float,lfo:=0.) -> void:
	var index:=roundi(RATE*start)
	var count:=mini(roundi(RATE*length),max_count-index)
	var a:=0.
	var b:=0.
	for j in count:
		var x:=rng.randf()*2.-1.
		a+=low*(x-a)
		b+=high*(x-b)
		var t:=float(j)/RATE
		var f:=.77+.13*sin(t*lfo*TAU)+.1*sin(.6+t*lfo*TAU*2.1) if lfo>0 else 1.
		track[index+j]+=w*f*(b-a)*minf(1.,t/attack)*exp(-t*decay)*minf(1.,float(count-j)/(.019*RATE))

func _strike(at:float,hz:float,gain:float,metal:=false) -> void:
	var ratios:=[1.,2.046,2.743,4.12,5.162] if metal else [1.,1.586,2.617,3.932]
	for j in ratios.size():
		var f:float=hz*ratios[j]
		if f<9300.:
			_tone(at,1.94 if metal else .65,f,gain*pow(.57,j),(2.7 if metal else 8.9)+j*3.1)
	_rustle(at,.058,gain*.83,.129,.95,.0012,69.)

func _drop(at:float,hz:float,w:float) -> void:
	_tone(at,.14,hz,w,37.,hz*2.46,.0024)
	_tone(at,.077,hz*1.81,w*.46,65.,hz*3.3)
	_rustle(at,.13,w*.41,.037,.717,.0033,26.4)

func _string(at:float,pitch:int,gain:float,soft:=false) -> void:
	var f:=220.*pow(2.,(pitch-57.)/12.)
	for j in range(1,6):
		var weight:=gain*pow(.52,j-1)*(.85+.15*sin(j*1.61))
		_tone(at,2.28,j*f*(1.+j*j*.000041),weight,2.02+.58*j,.21*j,.024 if soft else .004,.381*j)
		if j<3:_tone(at+.004,2.109,j*f*1.0027,weight*.45,2.22+.416*j,-.35*j,.018)
	_rustle(at,.086,gain*.207,.033,.867,.003,51.)

func _theme() -> void:
	# 《水轮等一席》，四句各八拍，空拍留给炉响和街声。每句第六拍有弱起回声。
	var melody:=[69,-1,72,76,-1,74,72,69,67,-1,64,67,69,72,-1,71,
		69,72,76,-1,79,76,74,-1,72,71,67,64,67,69,-1,-1]
	var bass:=[45,48,43,40,45,41,43,45]
	for i in melody.size():
		var start:=i*.6+.026
		if i%4==0:_string(start,bass[int(i/4.)],.41,true)
		if i%4==2:_string(start+.018,bass[int(i/4.)]+7,.214,true)
		if melody[i]>=0:
			_string(start+.035,melody[i],.319 if i%4 else .405)
			if i%8==5:
				_string(start+.33,melody[i]-12,.141,true)
			if i%8 in [1,4,5]:
				_tone(start+.071,1.27,440*pow(2.,(melody[i]-69.)/12.),.099,2.07,.54,.113)
	# 尾音折回第一拍，接点保留自然衰减。
	var end:=roundi(LOOPS.theme*RATE)
	for i in max_count-end:track[i]+=track[end+i]

func _sound(id:String) -> void:
	var length:=float(max_count)/RATE
	match id:
		"theme":_theme()
		"wind":
			_rustle(0,length,.714,.007,.07,.023,0.,.29)
			_rustle(0,length,.187,.036,.471,.011,0.,.77)
			for i in 8:_rustle(rng.randf()*length,.271,.17,.181,.846,.109,2.78)
		"river","rain":
			var rain:=id=="rain"
			_rustle(0,length,.71,.038 if rain else .012,.63 if rain else .208,.023,0.,.47)
			_rustle(0,length,.23,.072,.862,.022,0.,1.43)
			for i in (145 if rain else 48):
				_drop(rng.randf()*length,rng.randf_range(1200,4330) if rain else rng.randf_range(334,1659),rng.randf_range(.029,.161))
		"kiln":
			_rustle(0,length,.845,.003,.16,.037,0.,1.56)
			for i in 38:
				var s:=rng.randf()*length
				_rustle(s,.046,rng.randf_range(.15,.63),.17,.887,.001,114.)
				_tone(s,.036,rng.randf_range(651,2311),.087,89.,-8400.)
		"paddle":
			for j in 6:
				var t:=.07+j*.8
				_tone(t,.342,97.,.34,14.,-49.)
				_tone(t+.13,.282,163.,.153,19.,62.)
				_rustle(t+.047,.533,.48,.034,.59,.054,5.)
				for k in 5:_drop(t+.068+.046*k,rng.randf_range(478,934),.067)
		"heel","quick":
			_tone(.001,.17,134 if id=="heel" else 159,.72,32.,-294.)
			_tone(.034,.16,243,.26,27.,-279.)
			_rustle(0,.113,.823,.06,.723,.003,33.)
			_rustle(.073 if id=="heel" else .05,.176,.286,.172,.87,.017,19.)
		"coin":_strike(.014,1832,.46,true);_strike(.12,1433,.239,true)
		"grind":
			for i in 3:
				_rustle(i*.415,.544,.75,.023,.462,.137,2.73)
				_tone(i*.415,.57,86,.27,3.17,44.,.102)
				_tone(i*.415+.164,.32,467,.039,7.2,-224.,.09)
		"oven","lift":
			_rustle(0,.61,.786,.034,.578,.097,3.2)
			_tone(.107,.39,115.,.22,9.,-49.)
			if id=="oven":_strike(.383,277,.31)
			else:_string(.191,76,.283)
		"bell":_strike(.015,489,.67,true);_strike(.367,732,.253,true)
		"place","pair":
			_strike(.031,957,.32)
			_strike(.315,1276,.234)
			if id=="pair":
				for i in 13:_drop(.318+i*.044,818+i*52,.11)
			else:_rustle(.129,.637,.31,.024,.538,.026,4.)
		"baked","turn","home","strings":
			var pitches:Array={"baked":[72,76,79],"home":[64,69,72,76],"turn":[67,64,60],"strings":[57,64,69,72,76,79,81]}[id]
			for j in pitches.size():_string(.009+j*(.193 if id=="strings" else .152),pitches[j],.5)
		"grain":
			for j in 34:_strike(rng.randf_range(0,.41),rng.randf_range(1753,3185),rng.randf_range(.022,.143))
			_rustle(.069,.374,.29,.241,.993,.115,3.)
		"pour","water","honey":
			var num:int={"pour":19,"water":12,"honey":3}[id]
			for j in num:_drop(.034+.61*j/num,rng.randf_range(387,918)+j*22,.33)
			_rustle(.013,.739,.262,.04,.782,.085,3.)
			if id=="water":_strike(.33,867,.094)
		"cloth","leaves","paper","fan","knot":
			var pulses:int={"cloth":2,"leaves":6,"paper":3,"fan":8,"knot":4}[id]
			for j in pulses:
				_rustle(.01+length*.73*j/pulses,length*.53,.47,.04+.023*j,.786,.008+float(j%3)*.014,7.+pulses)
			if id=="fan" or id=="knot":_strike(length*.631,587. if id=="fan" else 181.,.183)
		"pot","lid":
			_strike(.013,622 if id=="pot" else 512,.53)
			_strike(.079 if id=="lid" else .172,919,.244)

func _write(id:String,seconds:float,loop:bool) -> bool:
	var n:=roundi(seconds*RATE)
	var crossfade:=roundi(RATE*.327) if loop else 0
	max_count=n+(RATE*2 if id=="theme" else crossfade)
	track.resize(max_count)
	track.fill(0)
	rng.seed=41063+id.hash()
	_sound(id)
	if loop and id!="theme":
		for i in crossfade:
			var w:=.5-.5*cos(PI*i/crossfade)
			track[i]=w*track[i]+(1.-w)*track[n+i]
	var peak:=0.
	var dc:=0.
	for i in n:dc+=track[i]
	dc/=n
	for i in n:
		track[i]-=dc
		if not loop:track[i]*=minf(1.,minf(i/43.,(n-1-i)/829.))
		peak=maxf(peak,absf(track[i]))
	if peak<.01:return false
	var pcm:=PackedByteArray()
	pcm.resize(n*2)
	var scale:=float(14500 if loop else 19800)/peak
	for i in n:pcm.encode_s16(i*2,roundi(track[i]*scale))
	var path:=output.path_join("41_"+id+".s41")
	if FileAccess.file_exists(path):return false
	var out:=FileAccess.open(path,FileAccess.WRITE)
	if out==null:return false
	out.store_buffer("RIFF".to_ascii_buffer())
	out.store_32(pcm.size()+36)
	out.store_buffer("WAVEfmt ".to_ascii_buffer())
	out.store_32(16)
	out.store_16(1)
	out.store_16(1)
	out.store_32(RATE)
	out.store_32(2*RATE)
	out.store_16(2)
	out.store_16(16)
	out.store_buffer("data".to_ascii_buffer())
	out.store_32(pcm.size())
	out.store_buffer(pcm)
	out.close()
	bytes+=44+pcm.size()
	print("41 录入 ",id,"  采样 ",n,"  循环 ",loop,"  波形字节 ",pcm.size())
	return FileAccess.get_file_as_bytes(path).size()==44+pcm.size()

func _initialize() -> void:
	if DisplayServer.get_name()!="headless" or not FileAccess.file_exists(ROOT.trim_suffix("/").get_base_dir()+"/41_city.json"):
		print("需在本组工程下无窗口执行")
		quit(2)
		return
	var job:=ProjectSettings.globalize_path("res://").trim_suffix("/").get_base_dir()
	output=job.path_join("scratch/41_sound_"+str(Time.get_unix_time_from_system()).replace(".","_"))
	if "--first41" in OS.get_cmdline_user_args() and job.get_file()=="41_cedarpiazza":output=ProjectSettings.globalize_path(ROOT)
	if DirAccess.make_dir_recursive_absolute(output)!=OK:
		quit(3)
		return
	for id in LOOPS.keys()+SHORT.keys():
		if not _write(id,LOOPS.get(id,SHORT.get(id,0.)),id in LOOPS):
			print("声源为空、重名或无法写入，停止于 ",id)
			quit(4)
			return
	print("41_SCORE_OK  循环 ",LOOPS.size(),"  单次 ",SHORT.size(),"  总字节 ",bytes)
	quit(0)
