extends RefCounted

## 两座回潮埠。以下均为第二气台水平局部坐标；外缘避开回流槽和潮尺。
const L := preload("reef_layout.gd")
const Builder := preload("reef_mesh.gd")
const ORIGIN := Vector3(L.AIR2.x, 0.0, L.AIR2.z)
const UP := Vector3.UP
const R := L.R
const F := L.F
const BANK := -4.70
const TOE := 7.5
const CREST := 20.0
const TURN := 21.5
const LAMP_T := TURN + 0.94
const END := 23.0
const BED := -1.86
const SHALE := Color("214963")
const JADE := Color("387f87")
const BRINE := Color("88b9af")
const PEARL := Color("ffe4aa")
const HONEY := Color("f8a344")
const PATINA := Color("397975")
var g: Builder

func _init(builder: Builder) -> void:
	g = builder


static func deck(side: int, t: float) -> float:
	# 接口依附既有干路的两段直线，不取代地表函数。
	var dry: Vector3 = L.DRY[6] if side > 0 else L.DRY[4]
	var span := (dry - L.AIR2).dot(F) * side
	return lerpf(L.AIR2.y, dry.y, t / span)


static func height(side: int, t: float) -> float:
	if t >= CREST:
		return deck(side,t) + 0.012
	return lerpf(BED,deck(side,CREST) + 0.012,clampf((t - TOE)/(CREST - TOE),0.0,1.0))


static func at(side: int, t: float, r: float) -> Vector3:
	return ORIGIN + F * (side * t) + R * r + UP * height(side,t)


func build() -> void:
	for side in [-1, 1]:
		_slip(side)
		for t in [11.1,16.4,21.5]:
			_corbel(side,t)
		_lamp(side)


func _cap(ring: Array, normal: Vector3) -> void:
	var center: Vector3 = (ring[0] + ring[1]) * 0.5 - UP * 0.21
	for i in ring.size():
		g.tri(center,ring[i],ring[(i+1)%ring.size()],SHALE,normal)


func _slip(side: int) -> void:
	g.begin_solid()
	var last := []
	var sections := [TOE,7.84,8.8,9.95,11.1,12.25,13.45,14.7,16.0,17.2,18.4,19.3,CREST,20.7,TURN,22.6,END]
	for i in sections.size():
		var t: float = sections[i]
		var lip := 1.12 + 0.06 * sin(t * 1.65 + side)
		var flare := smoothstep(19.3,21.0,t)
		var left := at(side,t,BANK - lip - 0.20 * flare)
		var right := at(side,t,lerpf(BANK + lip,-1.84,flare))
		var depth := 0.55 + 0.12 * sin(0.74 * t) + 0.34 * flare
		var ring := [left,right,right + R*0.09 - UP*0.11,right - R*0.04 - UP*(depth - 0.13),
			right - R*0.22 - UP*depth,left + R*0.21 - UP*depth,
			left + R*0.05 - UP*(depth - 0.12),left - R*0.09 - UP*0.11]
		if i == 0:
			_cap(ring,-F * side)
		else:
			var top := Color("507e87").lerp(Color("789d97"),0.35 + 0.27 * sin(t * 1.46))
			var tones := [top,BRINE,JADE,SHALE,SHALE,SHALE,JADE,BRINE]
			var normals := [UP,R+UP,R,R-UP,-UP,-R-UP,-R,UP-R]
			for j in ring.size():
				var k := (j + 1) % ring.size()
				g.quad(last[j],last[k],ring[k],ring[j],tones[j],normals[j])
		last = ring
	_cap(last,F * side)


# 肋石从原礁廊侧壁向水中探出，顶缘咬进坡底。内端在旧路下，外端止于坡内。
func _corbel(side: int, t: float) -> void:
	g.begin_solid()
	var last := []
	var axis := F*side
	var normals := [UP,axis+UP,axis,-UP,-axis,UP-axis]
	var tones := [JADE,BRINE,SHALE,Color("183652"),SHALE,BRINE]
	for k in 5:
		var u := k/4.0
		var reach := lerpf(-5.26,-1.74,u)
		var width := 0.42 + 0.39*u*u + 0.07*sin(t + u*PI)
		var fall := 0.54 + 0.86*u*u*u + 0.058*(t-11.1)
		var a := at(side,t-width,reach) - UP*0.32
		var b := at(side,t+width,reach) - UP*0.32
		var ring := [a,b,b+axis*0.11-UP*0.11,b-axis*0.12-UP*fall,
			a+axis*0.12-UP*fall,a-axis*0.11-UP*0.11]
		if k == 0:
			_cap(ring,-R)
		else:
			for j in ring.size():
				var n := (j+1)%ring.size()
				g.quad(last[j],last[n],ring[n],ring[j],tones[j],normals[j])
		last = ring
	_cap(last,R)


# 覆釉碗沿向来路微翘。灯脚、束腰、托碗同体，底脚嵌进平台六厘米。
func _lamp(side: int) -> void:
	g.begin_solid()
	var foot := at(side,LAMP_T,-5.69)
	var profile := [Vector2(0.224,-0.06),Vector2(0.217,0.13),Vector2(0.148,0.23),
		Vector2(0.10,0.31),Vector2(0.084,1.0),Vector2(0.148,1.04),Vector2(0.143,1.12),
		Vector2(0.27,1.18),Vector2(0.39,1.34),Vector2(0.405,1.39),Vector2(0.354,1.41)]
	# 仅在岩石批次用顶点第四通道区别铜箍、釉面和底座，不引入透明表面。
	var copper := Color(HONEY,0.25)
	var glaze := Color(PATINA,0.64)
	var colors := [SHALE,JADE,BRINE,glaze,copper,SHALE,Color(JADE,0.64),glaze,Color(PEARL,0.64),copper]
	var last := []
	for j in profile.size():
		var ring := []
		for i in 12:
			var a := i * TAU/12.0
			var arm := R * cos(a) + F * sin(a)
			var rim := 0.06 * cos(2.0*a) if j >= 8 else 0.0
			ring.append(foot + arm * profile[j].x + UP * (profile[j].y + rim))
		for i in 12:
			var k := (i+1)%12
			if j > 0:
				var outward: Vector3 = (ring[i]-foot) * Vector3(1,0,1)
				g.quad(last[i],last[k],ring[k],ring[i],colors[j-1],outward)
			if j == 0 or j == profile.size()-1:
				g.tri(foot + UP * profile[j].y,ring[i],ring[k],SHALE if j == 0 else copper,-UP if j == 0 else UP)
		last = ring


func guides() -> void:
	for side in [-1,1]:
		g.begin_solid(false)
		var bowl := at(side,LAMP_T,-5.69) + UP * 1.39
		# 两道内收的米粒状灯芯，归港端多一层小焰。截面是椭圆而非平面贴片。
		for i in (3 if side < 0 else 2):
			var lean := (i - 1) * 0.14 if side < 0 else (i - 0.5) * 0.19
			var root := bowl + R*lean - UP*0.04
			var h := 0.62 - absf(lean) * 1.38
			var prev := []
			for k in 5:
				var t := k/4.0
				var center := root + UP * (h*t) + R * (0.09 * sin(t*TAU) + lean*t) - F * (0.17*t*t)
				var radius := 0.015 + 0.12 * sin(PI * pow(t,0.69))
				var ring := []
				for j in 7:
					var a := j * TAU/7
					ring.append(center + (R*cos(a) + F*sin(a)*1.22) * radius)
				for j in 7:
					var n := (j+1)%7
					if k:
						g.quad(prev[j],prev[n],ring[n],ring[j],HONEY.lerp(PEARL,t),ring[j]-center)
					if k == 4:
						g.tri(center,ring[j],ring[n],PEARL,UP)
				prev = ring
		_inlay(side)
	# 两条侧道由洞内指向渔舍和潮口，与干道朝港的鱼首同向。
	_return_fish(L.EXIT_A)
	_return_fish(L.EXIT_B)


func _return_fish(path: Array) -> void:
	for i in range(path.size()-1):
		var a: Vector3 = path[i]
		var b: Vector3 = path[i+1]
		var nose := (b - a).normalized()
		var fin := UP.cross(nose).normalized()
		var count := maxi(1,ceili(a.distance_to(b)/27.0))
		for j in count:
			var distance := lerpf(5.4,a.distance_to(b)-5.4,float(j)/count)
			var center := a + nose * distance + fin * 1.35 + UP * 0.02
			var tip := center + nose*0.67
			var tail := center - nose*0.32
			for hand in [-1,1]:
				var shoulder: Vector3 = center + fin * hand * 0.185
				g.tri(tip,shoulder,center,PEARL,UP)
				g.tri(tail,shoulder,center,HONEY,UP)
				g.tri(tail,tail - nose*0.20,tail - nose*0.38 + fin*hand*0.21,HONEY,UP)


func _inlay(side: int) -> void:
	# 贝母短脊与潮面相交处发亮；两条鱼骨的尖端始终朝可步行方向。
	for k in 12:
		var t := 8.4 + k * 0.97
		for edge in [-1,1]:
			var r: float = BANK + edge * 0.91
			var shift := UP * 0.014
			g.quad(at(side,t-0.22,r) + shift,at(side,t+0.08,r+0.055) + shift,
				at(side,t+0.31,r) + shift,at(side,t+0.08,r-0.055) + shift,
				Color(0.37,0.79,0.74,0.35),UP)
	for t in [11.1,16.2,19.1]:
		for edge in [-1,1]:
			var d: float = edge * 0.41
			var offset := UP * 0.016
			g.quad(at(side,t+0.32,BANK)+offset,at(side,t-0.17,BANK+d)+offset,
				at(side,t-0.26,BANK+0.82*d)+offset,at(side,t+0.12,BANK)+offset,
				Color(0.89,0.58,0.21,0.65),UP)
