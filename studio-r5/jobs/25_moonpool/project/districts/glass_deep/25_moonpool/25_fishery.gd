extends RefCounted

## 一次只推进一个本地委托。只有跨过石沿、网落稳的那一帧能写入成鱼。
const A = preload("25_atlas.gd")
const STEP := 1.0/120.0
const SEAT := Vector3(8184,-236,-38.62)
const RELEASE := Vector3(8211,-236,-32)
const WATER := -237.14
const DEEP := -0.36
const HIGH := 0.40
const WALK := "walk"
const SIT := "sit"
const CAST := "cast"
const WAIT := "wait"
const BITE := "bite"
const REEL := "reel"
const NEAR := "near"
const LIFT := "lift"
const COOK := "cook"
const FREE := "free"
const DUR_LIFT := 1.62
const DUR_COOK := 3.90
const DUR_FREE := 1.52
const SYMBOL := {
	"walk":"行走","sit":"坐钓","cast":"抛线","wait":"候鱼","bite":"咬口",
	"reel":"控线","near":"抄鱼","lift":"起网","cook":"煨羹","free":"放归"
}
const PHRASES := [
	"水下的银光在背风处汇拢。去石座听听水响。",
	"鱼篓有成鱼一尾、幼鱼一尾。到白釉羹舍点火。",
	"羹已分碗。带幼鱼到东边的芦芽渡。",
	"幼鱼回了家。循着灶灯回到高岸，或继续远行。"
]
signal cue(key: String,words: String)
signal committed(step: int)
var phase := WALK
var level := 0
var time := 0.0
var clock := 0.0
var debt := 0.0
var pull := 0.0
var slack := 0.0
var landing := 0.0
var line_length := 8.25
var aim := 0.0
var attempts := 0
var ripple := ""
var ripple_age := 99.0
var ripple_at := Vector3.ZERO
var cut_at := Vector3.ZERO
var paused := false
var water := WATER
var high_tide := false
var switches := {}
var read := {}
var issue := ""
var ding := ""
var current_site := ""
var allow_line := true
var travel := 0.0
var last_band := 0
var discoveries := 0

func in_seat() -> bool:
	return phase in [SIT,CAST,WAIT,BITE,REEL,NEAR,LIFT]

func on_line() -> bool:
	return phase in [CAST,WAIT,BITE,REEL,NEAR]

func tension_zone() -> int:
	if pull<.24: return -1
	if pull>.77: return 1
	return 0

func tide(amount: float) -> void:
	water=WATER+clampf(amount,DEEP,HIGH)
	high_tide=water>WATER+.01

func store() -> Dictionary:
	return {
		"owner":A.OWNER, "schema":5, "course":level, "tide":water-WATER,
		"served":int(level>=2),"released":int(level==3),
		"switches":switches.duplicate(true), "read":read.duplicate(true),
		"casts":attempts, "banked":int(level>=1)
	}

func _error(what: String) -> bool:
	issue="25_moonpool."+what
	return false

static func natural(v: Variant,hi: int) -> bool:
	if not (v is float or v is int): return false
	return is_finite(v) and v>=0 and v<=hi and floorf(v)==v

func load_state(v: Dictionary) -> bool:
	# 先验证副本，再一次性替换；无效档不污染活状态。
	issue=""
	for k in ["owner","schema","course","tide","served","released","switches","read","casts","banked"]:
		if not v.has(k): return _error(k+" 缺字段")
	if v.owner!=A.OWNER: return _error("owner 归属不符")
	if not natural(v.schema,5) or int(v.schema)!=5: return _error("schema 版本不符")
	if not natural(v.course,3): return _error("course 越界")
	if not natural(v.casts,10000000): return _error("casts 越界")
	if not (v.tide is int or v.tide is float) or not is_finite(v.tide) or v.tide<DEEP-.00001 or v.tide>HIGH+.00001:
		return _error("tide 越界")
	for k in ["banked","served","released"]:
		if not natural(v[k],1) or int(v[k])!=int(v.course>={"banked":1,"served":2,"released":3}[k]):
			return _error(k+" 与进度矛盾")
	for field in ["read","switches"]:
		if not v[field] is Dictionary: return _error(field+" 应为字典")
		for k in v[field]:
			if not k is String or not v[field][k] is bool: return _error(field+" 类型不符")
			if field=="switches" and (not k in A.ROOMS or k=="fire"): return _error(field+" 未知房间")
			if field=="read" and (not k.begins_with("trace") or k.length()!=7 or not k.substr(5).is_valid_int() or int(k.substr(5)) not in range(A.TALES.size())):
				return _error(field+" 未知物证")
	level=int(v.course)
	switches=v.switches.duplicate(true)
	read=v.read.duplicate(true)
	attempts=int(v.casts)
	discoveries=read.size()
	tide(v.tide)
	paused=false
	ripple_age=99.0
	ripple=""
	allow_line=true
	debt=0
	current_site=""
	_reset(WALK)
	return true

func _enter(next: String) -> void:
	phase=next
	time=0

func _reset(next: String) -> void:
	line_length=8.25
	slack=0
	landing=0
	pull=0
	last_band=0
	travel=0
	_enter(next)

func _say(key: String,line: String) -> void:
	ding=line
	cue.emit(key,line)

func pulse(k: String,at: Vector3) -> void:
	ripple=k
	ripple_age=0
	ripple_at=at
	ripple_at.y=water

func abandon(silent := false) -> void:
	if on_line() or phase==LIFT:
		pulse("empty",lure())
	if phase!=WALK and not silent: _say("fold","已收好用具，随时可以再来。")
	_reset(WALK)
	debt=0
	current_site=""

func lose_focus() -> void:
	paused=true
	debt=0.0

func gain_focus() -> void:
	paused=false
	debt=0.0

func _empty(line: String) -> void:
	pulse("empty",lure())
	_reset(SIT)
	_say("drop",line)

func snap(reason: String) -> void:
	cut_at=lure()
	pulse("break",cut_at)
	_reset(SIT)
	_say("snap",reason)

func use(site: Dictionary) -> void:
	if paused or phase!=WALK: return
	var key: String=site.id
	current_site=key
	if key.begins_with("trace"):
		read[key]=true
		discoveries=read.size()
		_say("chime",site.title+"  ·  "+site.note)
		return
	match key:
		"quay":
			_reset(SIT)
			_say("sit","石座微凉，按下交互把线抛入银光。" if level==0 else "留些静水给幼鱼。坐在这里听听回声吧。")
		"fire":
			if level==1:
				_enter(COOK)
				_say("boil","青葱入盏，盐花最后下。")
			else:
				_say("chime",site.note if level==0 else "羹灵那碗已经见底，碗沿还挂着一瓣葱。")
		"reed":
			if level==2:
				_enter(FREE)
				_say("drop","掬一捧水，松开手。")
			else:
				_say("chime","幼鱼只放归一次。它已和银鳞一起游远。" if level==3 else "叶舟下有一条浅水路，幼鱼能从这里回潭。")
		_:
			if key in A.ROOMS:
				switches[key]=not switches.get(key,false)
				if key=="east": tide(HIGH if switches[key] else DEEP)
				_say("bell" if key=="north" else "chime",site.note if switches[key] else site.title+"已恢复原状。")

func press() -> void:
	if paused: return
	match phase:
		SIT:
			if level>0:
				_say("chime",PHRASES[level])
				return
			attempts=mini(10000000,attempts+1)
			aim=sin(attempts*2.173)*1.25
			line_length=8.25
			_enter(CAST)
			_say("swing","看浮标。单圈是落水，双涟伴着一声脆响才提竿。")
		WAIT:
			_empty("空竿。等两道亮纹挤在一起时再提。")
		BITE:
			_enter(REEL)
			pull=.48
			_say("take","握紧收线，橙色时放松。别让线垂得太久。")
		NEAR:
			if level!=0: return
			_enter(LIFT)
			_say("net","稳住网口，等鱼越过石沿。")

func tick(dt: float,holding: bool) -> void:
	if dt<=0 or not is_finite(dt) or paused: return
	debt+=minf(.5,dt)
	while debt>=STEP-1.0e-9:
		debt-=STEP
		clock+=STEP
		ripple_age+=STEP
		time+=STEP
		_step(holding)

func _step(holding: bool) -> void:
	if not allow_line and (on_line() or phase==LIFT):
		snap("线碰到岩沿，已经收回。换个角度重抛。")
		return
	match phase:
		CAST:
			if time>=.64:
				_enter(WAIT)
				pulse("empty",lure())
				cue.emit("drop","")
		WAIT:
			if time>=1.22+.22*(attempts%4):
				_enter(BITE)
				pulse("bite",lure())
				_say("bite","双涟，提竿！")
		BITE:
			if time>=1.78: _empty("晚了一步，水面又平了。")
		REEL:
			var struggle:=.155*sin(time*3.75)+.09*sin(time*7.22+aim)
			pull=clampf(pull+STEP*((.51 if holding else -.48)+struggle),0,1)
			if pull>=.975:
				snap("绷得太紧，线断了。下次亮橙就松手。")
				return
			if pull<.112:
				slack+=STEP
				if slack>1.25:
					_empty("松线太久，鱼游回去了。")
					return
			else:
				slack=0
			var band:=tension_zone()
			if band!=last_band:
				last_band=band
				if band==1: cue.emit("strain","")
			if holding and band==0:
				travel+=STEP*(2.22-.25*struggle)
			elif not holding:
				travel=maxf(0.0,travel-STEP*(.16 if band==0 else .53))
			line_length=8.25-travel
			if line_length<2.08:
				line_length=2.08
				_enter(NEAR)
				pulse("bite",lure())
				_say("chime","鱼已靠岸，按交互抄起。")
		NEAR:
			pull=lerpf(pull,.42,.08)
			if time>5.0:
				_empty("网没有接住它。歇一歇再试。")
		LIFT:
			pull=lerpf(pull,0,.028)
			landing=clampf(time/DUR_LIFT,0,1)
			if time>=DUR_LIFT and level==0:
				level=1
				_reset(WALK)
				_say("bank","成鱼入篓，幼鱼留在水盏里。带它们到西边的羹舍。")
				committed.emit(level)
		COOK:
			if time>=DUR_COOK and level==1:
				level=2
				_reset(WALK)
				_say("bowl","“给我也留一点葱。”羹灵把碗推近了些。到芦芽渡送幼鱼回家。")
				committed.emit(level)
		FREE:
			if time>=DUR_FREE and level==2:
				level=3
				_reset(WALK)
				pulse("home",RELEASE+Vector3(0,0,-9))
				_say("home","银鳞游回月下，沿岸的灯一盏盏亮起。")
				committed.emit(level)

func lure() -> Vector3:
	var side:=aim*line_length/8.25
	if phase in [REEL,BITE,NEAR]:
		side+=.56*sin(time*4.03)*(.55+pull)
	var at:=Vector3(SEAT.x+side,water+.033,SEAT.z-1.46-line_length)
	if phase==CAST:
		var s:=clampf(time/.64,0,1)
		at=(SEAT+Vector3(.45,1.54,-2.03)).lerp(at,s)+Vector3.UP*2.08*sin(PI*s)
	if phase==BITE:
		at.y+=.095*sin(time*16)-.03
	if phase==LIFT:
		var t:=smoothstep(.1,1.,landing)
		at=at.lerp(SEAT+Vector3(1.1,.38,-.31),t)+Vector3.UP*sin(t*PI)*1.55
	return at

func bend_points() -> PackedVector3Array:
	var p:=PackedVector3Array()
	var grip:=SEAT+Vector3(.34,.95,-.36)
	var arc:=pull
	var pitch:=.27+.026*sin(clock*2.4)
	if phase==CAST:
		pitch+=1.32*sin(PI*clampf(time/.52,0,1))
	if phase==LIFT: pitch+=.61*landing
	if phase==BITE: arc=.24+.14*sin(time*15)
	for j in 19:
		var t:=float(j)/18
		var y:=2.72*sin(pitch)*t-1.44*arc*t*t*t+.25*arc*t
		p.append(grip+Vector3(t*t*aim*.16,y,-cos(pitch)*2.72*t))
	return p

func line_points() -> PackedVector3Array:
	var points:=PackedVector3Array()
	if not on_line() and phase!=LIFT: return points
	var tip:=bend_points()[-1]
	var hook:=lure()
	for j in 10:
		var u:=float(j)/9.0
		var p:=tip.lerp(hook,u)
		p.y-=.19*(1.-pull)*sin(u*PI)
		points.append(p)
	return points
