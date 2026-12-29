extends RefCounted

const C = preload("32_chart.gd")
# 艇名，长度，最宽，空吃水，载后增量，单航次捆数，顺桨速度，转率。
const TYPES := [
	["燕尾梭",5.8,1.66,.36,.26,2,8.0,1.05],
	["螺腹驳",6.8,2.42,.50,.37,4,6.0,.72],
	["团扇舫",6.25,2.02,.41,.32,3,6.9,.90]
]
const GEAR := [
	["划桨","单叶桐桨","并叶长桨"],["尾舵","短木舵","燕翅铜舵"],
	["风帆","素麻方帆","靛染斜帆"],["船灯","蜜灯","青瓷灯"],
	["舷护","缠棕","绳胎护舷"],["舱架","贴舱架","横担架"]
]
const PATTERNS := ["稻浪","回潮","团焰"]
const PORTS := [C.HOME,C.WHARF]
const LAND := [Vector3(0,0,-16.15), Vector3(0,0,-145.85)]
var kind := 0
var fittings := [0,0,0,0,0,0]
var cargo := 0
var pos := C.HOME
var yaw := 0.0
var speed := 0.0
var turning := 0.0
var fold := 0.0
var manual_fold := false
var roll := 0.0
var last_contact := ""
var scrape_time := 0.0
var moored := 0
var health := 100
var stroke := 0.0
var wake := 0.0
var grounding_count := 0
var steering_moment := 0.0

static func width_factor(t: float, model: int) -> float:
	# t=-1 为尖首，+1 为梢。船形放样和运动使用同一函数。
	var u := absf(t)
	match model:
		0: return .036+.964*pow(maxf(0.,1.-u*u),.77)*(1.+.09*t)
		1: return .15+.85*pow(maxf(0.,1.-pow(u,3.3)),.47)
		_: return .068+.932*pow(maxf(0.,1.-u*u),.57)*(1.-.10*t)

static func outline(t: float,model: int) -> float:
	return float(TYPES[model][2])*.5*width_factor(t,model)

func capacity() -> int:
	return int(TYPES[kind][5])+int(fittings[5])

func load_ratio() -> float:
	return float(cargo)/float(TYPES[kind][5])

func draft() -> float:
	return float(TYPES[kind][3])+load_ratio()*float(TYPES[kind][4])

func mast_height() -> float:
	return .81+3.08*(1.-.61*fold)-float(TYPES[kind][4])*load_ratio()

func up_channel() -> Vector2:
	return Vector2(sin(yaw),-cos(yaw))

func constraint(center: Vector2,heading: float, test_mast := true) -> String:
	var f := Vector2(sin(heading),-cos(heading))
	var right := Vector2(-f.y,f.x)
	var length: float=TYPES[kind][1]
	var bottom := draft()
	if test_mast and absf(center.y-C.BRIDGE)<5.0 and mast_height()>C.SOFFIT-C.WATER-.08:
		return "低梁"
	# 桨收于舷侧，另计铜包头、防撞绳胎和尾舵的最大突出。
	for i in range(-14,15):
		var t := i/14.
		var section := center-f*t*(length*.5)
		var r := outline(t,kind)+.14+.08*int(fittings[4])
		var required := bottom*(1.-.46*pow(absf(t),3.0))+.045
		for side in [-1.,0.,1.]:
			var q: Vector2=section+right*(side*r)
			if absf(q.x)+.11 >= C.half_width(q.y) or q.y<C.NORTH+.13 or q.y>C.SOUTH-.13:
				return "岸壁"
			if C.pillar(q,.17):
				return "桥墩"
			if C.depth(q)<required:
				return "浅滩"
	for z in [-length*.5-.27,length*.5+.58]:
		var tip: Vector2=center-f*z
		if absf(tip.x)+.13>=C.half_width(tip.y) or tip.y<C.NORTH+.13 or tip.y>C.SOUTH-.13:
			return "岸壁"
		if C.pillar(tip,.17):
			return "桥墩"
	return ""

func impact(reason: String) -> void:
	last_contact=reason
	if scrape_time<=0.0 and (absf(speed)>.55 or absf(turning)>.3):
		var penalty := (7 if reason=="浅滩" else 4)-2*int(fittings[4])
		health=maxi(25,health-penalty)
		scrape_time=1.25
		grounding_count+=1
	speed=0.
	turning=0.

func integrate(dt: float, drive: float, helm: float, brake: bool) -> void:
	if moored!=-1:
		return
	var n := maxi(1,ceili(dt*100.))
	var tick := dt/n
	last_contact=""
	for i in n:
		var near := absf(pos.y-C.BRIDGE)<12.8
		var lower := near or manual_fold
		fold=move_toward(fold,1. if lower else 0.,tick*2.25)
		var mass := 1.+.53*load_ratio()
		var lift := 1.0+.06*int(fittings[2])*(1.-fold)
		var top: float=TYPES[kind][6]*lift*(.80+.002*health)/(1.+.28*load_ratio())
		var target := clampf(drive,-1.,1.)*(top if drive>=0. else top*.48)
		var thrust := (3.35+.72*int(fittings[0]))/mass
		if brake or absf(drive)<.035:
			target=0.
			thrust=(6.25 if brake else 1.85)/mass
		speed=move_toward(speed,target,thrust*tick)
		var rudder: float=TYPES[kind][7]*(1.+.17*int(fittings[1]))/mass
		var turn_target := clampf(helm,-1.,1.)*rudder*(.62+.38*minf(absf(speed)/3.,1.))
		turning=move_toward(turning,turn_target,1.9*tick/mass)
		steering_moment=lerpf(steering_moment,helm,tick*4.)
		var angle := wrapf(yaw+turning*tick,-PI,PI)
		var proposal := pos+Vector2(sin(angle),-cos(angle))*speed*tick
		if absf(proposal.y-C.BRIDGE)<6. and mast_height()>C.SOFFIT-C.WATER-.08:
			fold=1.
		var why := constraint(proposal,angle)
		if why=="":
			pos=proposal
			yaw=angle
		else:
			impact(why)
			break
		scrape_time=maxf(0.,scrape_time-tick)
		stroke=fmod(stroke+absf(speed)*tick*1.16,TAU)
		roll=lerpf(roll,clampf(-turning*speed*.014,-.065,.065),tick*4.)
		wake=move_toward(wake,absf(speed)/8.,tick*1.8)

func nearest_port() -> int:
	return 0 if pos.distance_squared_to(C.HOME)<pos.distance_squared_to(C.WHARF) else 1

func can_land() -> bool:
	return moored==-1 and absf(speed)<=.55 and absf(turning)<.24 and pos.distance_to(PORTS[nearest_port()])<3.6

func tie(port: int) -> void:
	moored=port
	pos=PORTS[port]
	yaw=PI if port==1 else 0.
	turning=0.
	speed=0.
	fold=1.
	manual_fold=false
	roll=0.
	wake=0.
	last_contact=""
	steering_moment=0.

func pack() -> Dictionary:
	return {"type":kind,"gear":fittings.duplicate(),"load":cargo,"x":pos.x,"z":pos.y,
		"yaw":yaw,"speed":speed,"turning":turning,"fold":fold,"manual":manual_fold,
		"roll":roll,"port":moored,"health":health,"stroke":stroke,"cooldown":scrape_time}

func unpack(d: Dictionary) -> void:
	kind=int(d.type)
	for i in 6:
		fittings[i]=int(d.gear[i])
	cargo=int(d.load)
	pos=Vector2(d.x,d.z)
	yaw=d.yaw
	speed=d.speed
	turning=d.turning
	fold=d.fold
	manual_fold=d.manual
	roll=d.roll
	moored=int(d.port)
	health=int(d.health)
	stroke=d.stroke
	scrape_time=d.cooldown
	wake=absf(speed)/8.
	last_contact=""
	steering_moment=0.
