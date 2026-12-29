extends RefCounted
## 守炉兽和双武器共用的 120 Hz 局部战斗钟。外层世界、存档和输入不被冻结。
const STEP := 1.0/120.0
const HOME := Vector3(0,-230,8150)
const START := Vector3(0,-228,8192)
const RETRY := Vector3(0,-230,8160)
const MOVES := [
	["踏醒石灶",118,20,112,16,"离开内圈，或落足时格挡"],
	["绯角推炭",142,38,116,21,"横向闪出直线"],
	["回尾拨灰",131,24,105,19,"贴近内圈，或退出外环"],
	["飞盏落星",166,26,132,21,"走出脚边的三个落点"],
	["半炉扇风",124,22,109,22,"绕到身后，或闪过扇缘"],
	["三叠温潮",148,91,158,24,"同心波依次向外，贴身最安全"]
]
const ROTATIONS := [[0,1,0,1],[2,3,1,2,0],[4,5,3,1,0,2]]
const ARMS := ["折香刀","穿烟弓"]
# 前摇、有效、收招、可取消起点、可取消终点、基础破壳值、反击破壳值
const WEAPONS := [[18,14,38,31,63,16,64],[37,1,47,43,80,13,52]]
const DODGE_DURATION := 43
const EVADE_FIRST := 6
const EVADE_LAST := 30
const PERFECT_GUARD := 26
const IFRAME_AFTER_HIT := 86
const PULSE_SPACING := 30
const PULSE_TICKS := 14
const PULSE_RADII := [2.6,5.2,8.]
const ATTACK_KEYS := ["dodge","swap","attack","finish","retry"]
var space
var pos:=START
var speed:=Vector3.ZERO
var face:=Vector3.FORWARD
var boss:=HOME
var heading:=Vector3.BACK
var aim:=Vector3.FORWARD
var hp:=100
var shells:=300
var stage:=1
var arm:=0
var active:=false
var ready_to_fight:=false
var resolved:=""
var failed:=false
var mode:="sleep"
var move_id:=-1
var timer:=0
var count:=0
var sequence:=0
var planned:=HOME
var origin:=HOME
var line_length:=0.
var danger_spots: Array[Vector3]=[]
var damaged:=false
var guard_age:=0
var guard:=false
var opening:=0
var blink:=0
var dodge_tick:=-1
var dash_cd:=0
var dash_dir:=Vector3.FORWARD
var attack_tick:=-1
var blade_connected:=false
var swing_dir:=Vector3.FORWARD
var swing_counter:=false
var finishing:=-1
var pause_pose:=0
var hint_lock:=0
var arrows: Array=[]
var events: Array=[]
var trace: Array=[]
var queued:={}
var bank:=0.
var clock:=0
var damage_total:=0
var dodges:=0
var guards:=0
var hits:=0
var nocked:=false
var stride:=0.
var travel:=0.
var instant_bow:=false
var hold_bow:=0

func _init(local_space=null):space=local_space

func note(id: String, data:={}) -> void:
	var e:={"id":id,"tick":clock}
	e.merge(data);events.append(e);trace.append(e)
	if trace.size()>128:trace.pop_front()

static func flat(v: Vector3) -> Vector3:return Vector3(v.x,0,v.z)

func gap() -> float:return flat(boss-pos).length()

func movement(p: Vector3, delta: Vector3) -> Vector3:
	if delta.length_squared()<.00000001:return p
	var q:=p+delta
	if space!=null:
		var y:float=space.floor_height(q)
		if not is_finite(y) or absf(y-p.y)>.235+delta.length()*.695:return p
		q.y=y
		if space.blocked(q):return p
	if absf(q.y-boss.y)<2.1 and flat(q-boss).length_squared()<2.02*2.02 and flat(q-boss).length_squared()<flat(p-boss).length_squared():return p
	return q

func _walk(step: Vector3) -> void:
	var dst:=movement(pos,step)
	if dst==pos and step.x!=0. and step.z!=0.:
		dst=movement(pos,Vector3(step.x,0,0))
		if dst==pos:dst=movement(pos,Vector3(0,0,step.z))
	var delta:=flat(dst-pos).length()
	travel+=delta;stride+=delta*2.571
	pos=dst

func can_cancel() -> bool:
	if attack_tick<0:return true
	return attack_tick>=WEAPONS[arm][3] and attack_tick<=WEAPONS[arm][4]

func invulnerable() -> bool:
	return blink>0 or (dodge_tick>=EVADE_FIRST and dodge_tick<=EVADE_LAST) or finishing>=0

func warning() -> float:
	if move_id<0 or mode!="wind":return 0.
	return clampf(float(timer)/float(MOVES[move_id][1]),0.,1.)

func wave_index() -> int:
	return floori(float(timer)/PULSE_SPACING)

func wave_active(index: int) -> bool:
	return index>=0 and index<PULSE_RADII.size() and wave_index()==index and timer%PULSE_SPACING<PULSE_TICKS

func charge_front() -> float:
	if mode!="hit" or move_id!=1:return 0.
	return minf(line_length,line_length*float(timer+4)/float(MOVES[1][2])+1.)

# 区域种类、原点、内外半径、角半宽、冲程与脉冲序号由预警和命中共同读取。
func zones() -> Array:
	match move_id:
		0:return [[0,origin,0.,4.83,PI,0.,0]]
		1:return [[1,origin,0.,1.63,PI,line_length,0]]
		2:return [[0,origin,2.86,6.85,PI,0.,0]]
		3:
			var group:=[]
			for point in danger_spots:group.append([0,point,0.,1.89,PI,0.,0])
			return group
		4:return [[2,origin,0.,8.72,1.1,0.,0]]
		5:
			var group:=[]
			for r in PULSE_RADII:group.append([0,origin,float(r)-.964,float(r)+.964,PI,0.,group.size()])
			return group
	return []

func threatens(p: Vector3) -> bool:
	# 起手转入危险态的当拍已经检查一次。收招首拍不再命中。
	if mode!="hit" or move_id<0 or timer<0 or timer>=int(MOVES[move_id][2]):return false
	for area in zones():
		if move_id==5 and not wave_active(area[6]):continue
		var off:=flat(p-area[1])
		if area[0]==1:
			var along:=clampf(off.dot(heading),0.,area[5])
			if along>charge_front():continue
			off-=heading*along
		var d:=off.length()
		if d<area[2] or d>area[3]:continue
		if area[0]==2 and d>.0001 and off.dot(heading)/d<cos(area[4]):continue
		return true
	return false

func attack(cmd: Dictionary) -> void:
	if failed or finishing>=0 or dodge_tick>=0 or guard or attack_tick>=0:return
	var toward:=flat(boss-pos).normalized()
	var dir:=aim
	var close:=gap()<=5.23 if arm==0 else gap()<=25.5
	if close and dir.dot(toward)>(.03 if arm==0 else .865):dir=toward
	swing_dir=dir;face=dir
	attack_tick=0;blade_connected=false;swing_counter=opening>0
	note("cut_prep" if arm==0 else "string_prep")
	if not ready_to_fight and resolved.is_empty() and gap()<24. and hint_lock==0:
		note("calm");hint_lock=300
	if ready_to_fight and not active and resolved.is_empty() and close and toward.dot(dir)>.6:
		active=true;stage=1;sequence=0;mode="track";timer=0;move_id=-1;note("start")
	if cmd.get("quick",false) and arm==1:instant_bow=true

func _begin_move() -> void:
	var pattern: Array=ROTATIONS[stage-1]
	move_id=pattern[sequence%pattern.size()];sequence+=1
	if gap()>10.3 and move_id not in [1,3]:move_id=3 if stage>=2 else 1
	mode="wind";timer=0;damaged=false
	origin=boss;planned=pos
	heading=flat(pos-origin).normalized()
	if heading.length_squared()<.8:heading=Vector3.BACK
	line_length=clampf(gap()+2.,4.,12.5)
	while line_length>2. and flat(origin+heading*line_length-HOME).length()>13.8:line_length-=.5
	danger_spots.clear()
	for side in [-1.,0.,1.]:danger_spots.append(planned+heading.cross(Vector3.UP)*float(side)*3.39)
	note("warn",{"move":move_id,"stage":stage,"ticks":MOVES[move_id][1]})

func _defend() -> void:
	if damaged or not threatens(pos):return
	damaged=true
	if invulnerable():
		if dodge_tick>=EVADE_FIRST and dodge_tick<=EVADE_LAST:
			opening=292;dodges+=1;note("evade")
		return
	var hurt:int=MOVES[move_id][4]
	if guard:
		guards+=1;opening=276;pause_pose=5
		if guard_age<=PERFECT_GUARD:
			note("parry");return
		hurt=3;note("guard")
	hp=maxi(0,hp-hurt);damage_total+=hurt;blink=IFRAME_AFTER_HIT
	pause_pose=6;note("hurt",{"hp":hp,"damage":hurt})
	if hp==0:
		failed=true;active=false;mode="failed";attack_tick=-1;finishing=-1;dodge_tick=-1
		guard=false;arrows.clear();speed=Vector3.ZERO;note("failed")

func _strike(bonus: bool, weapon: int) -> void:
	if not active or mode=="open" or failed:return
	var power:int=WEAPONS[weapon][6 if bonus else 5]
	if mode=="recover" and not bonus:power+=6
	if bonus:opening=0
	var limit:=300-100*stage
	shells=maxi(limit,shells-power);hits+=1;pause_pose=8 if bonus else 5
	note("counter" if bonus else "impact",{"shell":shells,"arm":weapon})
	if shells==limit:
		if shells==0:
			mode="open";timer=0;move_id=-1;note("open");return
		stage+=1;sequence=0;mode="molt";timer=0;move_id=-1;note("molt",{"stage":stage})

func _weapon() -> void:
	if attack_tick>=0:
		var spec: Array=WEAPONS[arm]
		var t:=attack_tick-int(spec[0])
		if t==0:note("cut" if arm==0 else "loose")
		if arm==0 and t>=0 and t<int(spec[1]) and not blade_connected:
			var theta:=lerpf(-.919,.919,float(t)/13.)
			var toward:=flat(boss-pos)
			if toward.length()<=4.29 and toward.normalized().dot(swing_dir.rotated(Vector3.UP,theta))>=.79:
				blade_connected=true;_strike(swing_counter,0)
		elif arm==1 and t==0:
			arrows.append({"p":pos+Vector3.UP*1.261+swing_dir*.586,"v":swing_dir*34.,"age":0,"counter":swing_counter})
		attack_tick+=1
		if attack_tick>=int(spec[0])+int(spec[1])+int(spec[2]):attack_tick=-1
	for i in range(arrows.size()-1,-1,-1):
		var a: Dictionary=arrows[i]
		var before: Vector3=a.p;var next: Vector3=before+a.v*STEP
		a.age+=1;a.p=next;a.v.y-=1.85*STEP
		if a.age>105 or (space!=null and space.projectile_blocked(next)):
			arrows.remove_at(i);continue
		var intercept:=Geometry3D.get_closest_point_to_segment(boss+Vector3.UP*1.26,before,next)
		if intercept.distance_squared_to(boss+Vector3.UP*1.26)<=1.44*1.44:
			_strike(a.counter,1);arrows.remove_at(i)
func _opponent() -> void:
	if not active or failed:return
	if flat(pos-HOME).length()>28.:
		reset_round(false);note("withdraw");return
	if mode=="open":return
	timer+=1
	match mode:
		"track":
			heading=flat(pos-boss).normalized()
			if gap()>3.46:
				var dst:=boss+heading*(2.7+stage*.421)*STEP
				if flat(dst-HOME).length()<12.:boss=dst
			if timer>=48 or (timer>=21 and gap()<4.17):_begin_move()
		"wind":
			if timer>=int(MOVES[move_id][1]):
				mode="hit";timer=0;note("danger",{"move":move_id});_defend()
		"hit":
			if move_id==1:
				var ratio:=clampf(float(timer)/float(MOVES[move_id][2]),0.,1.)
				var next:=origin+heading*line_length*ratio
				if gap()>2.15 and flat(next-pos).length()>2.02:boss=next
			if timer>=int(MOVES[move_id][2]):
				mode="recover";timer=0
			else:
				_defend()
		"recover":
			if timer>=int(MOVES[move_id][3]):mode="track";timer=0
		"molt":
			if timer>=81:mode="track";timer=0

func settle(how: String) -> void:
	if not resolved.is_empty() or failed:return
	resolved=how;active=false;ready_to_fight=false;mode="rest";timer=0;move_id=-1
	finishing=-1;attack_tick=-1;guard=false;opening=0;arrows.clear();pause_pose=0
	boss=HOME;heading=Vector3.BACK;note("settled",{"how":how})

func reset_round(reposition: bool) -> void:
	hp=100;shells=300;stage=1;boss=HOME;heading=Vector3.BACK
	mode="sleep" if resolved.is_empty() else "rest";timer=0;sequence=0;move_id=-1
	failed=false;active=false;speed=Vector3.ZERO;arrows.clear()
	dodge_tick=-1;attack_tick=-1;finishing=-1;dash_cd=0;opening=0;guard_age=0;guard=false;pause_pose=0;blink=0
	if reposition:pos=RETRY;face=Vector3.FORWARD;note("retry")

func step(cmd: Dictionary, taps: Dictionary) -> void:
	clock+=1
	if failed:
		if taps.has("retry"):reset_round(true)
		return
	for_timer()
	var walk: Vector3=flat(cmd.get("walk",Vector3.ZERO)).limit_length(1.)
	aim=flat(cmd.get("aim",face)).normalized()
	if aim.length_squared()<.2:aim=face
	if finishing>=0:
		finishing+=1;speed=Vector3.ZERO
		if finishing==35:pause_pose=10;note("final_impact")
		if finishing>=72:settle("skill")
		return
	if taps.has("finish") and mode=="open" and gap()<=4.91:
		finishing=0;face=flat(boss-pos).normalized();dodge_tick=-1;attack_tick=-1;note("finisher");return
	if taps.has("dodge") and dash_cd==0 and dodge_tick<0 and can_cancel():
		dash_dir=walk.normalized() if walk.length()>.12 else -aim
		dodge_tick=0;dash_cd=76;attack_tick=-1;guard=false;note("dash")
	if taps.has("swap") and can_cancel() and dodge_tick<0:
		arm=1-arm;attack_tick=-1;note("change",{"arm":arm})
	guard=bool(cmd.get("guard",false)) and dodge_tick<0 and attack_tick<0
	guard_age=guard_age+1 if guard else 0
	if taps.has("attack"):attack(cmd)
	if dodge_tick>=0:
		var t:=dodge_tick/float(DODGE_DURATION)
		speed=dash_dir*(4.92+11.28*sin(PI*t));face=aim
	else:
		var rate:=9.76 if cmd.get("run",false) else 5.938
		if guard:rate=3.157
		if attack_tick>=0:rate=2.346 if arm==0 else 1.836
		speed=speed.move_toward(walk*rate,(46.8 if walk.length_squared()>.001 else 63.4)*STEP)
		if guard or active or cmd.get("aiming",false):face=aim
		elif walk.length_squared()>.1 and attack_tick<0:face=walk.normalized()
	_walk(speed*STEP)
	_weapon();_opponent()
	if dodge_tick>=0:
		dodge_tick+=1
		if dodge_tick>=DODGE_DURATION:dodge_tick=-1;speed*=.18

func for_timer() -> void:
	if opening>0:opening-=1
	if pause_pose>0:pause_pose-=1
	if blink>0:blink-=1
	if dash_cd>0:dash_cd-=1
	if hint_lock>0:hint_lock-=1

func advance(dt: float, cmd: Dictionary) -> void:
	for key in ATTACK_KEYS:
		if cmd.get(key,false):queued[key]=true
	bank+=minf(dt,.25)
	while bank+1e-9>=STEP:
		bank-=STEP
		step(cmd,queued)
		queued.clear()

func clear_inputs() -> void:
	queued.clear();guard_age=0;guard=false;speed=Vector3.ZERO;bank=0.

