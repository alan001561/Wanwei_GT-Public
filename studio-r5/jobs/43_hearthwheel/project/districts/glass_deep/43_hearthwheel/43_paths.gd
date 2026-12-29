extends RefCounted

## 同一组带高程三角形服务于场景、物理、寻路图和九接口。坐标均未加宿主偏移。
const ORIGIN := Vector3(0,-228,-8192)
const LIMITS := Rect2(-2048,-10240,4096,4096)
const RISE := 7.36
const PORTS := {
	"D42_43":[Vector3(-2048,-264,-7968), Vector3.LEFT, Vector3.BACK],
	"D43_44":[Vector3(2048,-288,-8800), Vector3.RIGHT, Vector3.BACK],
	"D38_43":[Vector3(736,-276,-10240), Vector3.FORWARD, Vector3.RIGHT]
}
const ARCH := [Vector2(-6,0),Vector2(-6,7),Vector2(-4,9),Vector2(0,10),Vector2(4,9),Vector2(6,7),Vector2(6,0)]
const PROFILE := [-6,-3,0,3,6]
const CATCH := 16.0
const EDGE_ID := "deep_slate_01"
const CLEAR := 0.37
const TAG := "43_hearthwheel/"
# 0..3 为四角，4、5 为首尾共边中点。原有对角线 0—2 不动，四片均由共边中点起算。
const STRIP := [4,2,3,4,0,2,5,0,1,5,2,0]
var patches: Array = []
var grid := {}
var zones := {}
var obstructions: Array = []
var hard_grid := {}
var limits_open := {"D42_43":false,"D43_44":false,"D38_43":false}
var trails := {}
var legs := {}
var shops := {}
var stops := {}
var notes := {}
var line_anchors := []
var profile := {}
var sheltered := []

static func flat(p: Vector3) -> Vector2:
	return Vector2(p.x,p.z)

static func address(p: Vector3) -> Vector2i:
	return Vector2i(floori((p.x+16384.0)/256.0),floori((p.z+16384.0)/256.0))

static func valid(p: Vector3) -> bool:
	return p.is_finite() and p.y >= -680.0 and p.y < -96.0 and LIMITS.has_point(Vector2(p.x,p.z))

static func bucket(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x/16.0),floori(p.z/16.0))

static func _store(g: Dictionary, lo: Vector2i, hi: Vector2i, item: int) -> void:
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			var key := Vector2i(x,z)
			if not g.has(key):
				g[key] = []
			g[key].append(item)

func patch(a: Vector3,b: Vector3,c: Vector3,d: Vector3,kind: String,name: String,slot: int=0) -> void:
	var vertices := PackedVector3Array([a,b,c,d])
	var low := a.min(b).min(c).min(d)
	var high := a.max(b).max(c).max(d)
	_store(grid,bucket(low),bucket(high),patches.size())
	var mid := (a+b+c+d)*0.25
	var tile := Vector2i(floori(mid.x/80.0),floori(mid.z/80.0))
	if not zones.has(tile):
		zones[tile] = []
	zones[tile].append(patches.size())
	var row := {"p":vertices, "kind":kind, "tag":name, "index":slot, "mid":mid, "zone":tile}
	if kind=="ridge":
		row.strip = PackedVector3Array([a,b,c,d,(a+d)*.5,(b+c)*.5])
	patches.append(row)

func rect(x0: float,z0: float,x1: float,z1: float,dy: float,kind: String,name: String) -> void:
	patch(ORIGIN+Vector3(x0,dy,z0),ORIGIN+Vector3(x0,dy,z1),ORIGIN+Vector3(x1,dy,z1),ORIGIN+Vector3(x1,dy,z0),kind,name)

func add_obstacle(center: Vector3,size: Vector3,yaw: float,tag: String,port: String="") -> void:
	var cs := cos(yaw)
	var sn := sin(yaw)
	var ext := Vector3(absf(cs)*size.x+absf(sn)*size.z,0,absf(sn)*size.x+absf(cs)*size.z)*0.5+Vector3.ONE*0.6
	_store(hard_grid,bucket(center-ext),bucket(center+ext),obstructions.size())
	obstructions.append({"c":center,"s":size,"a":yaw,"cs":cs,"sn":sn,"tag":tag,"port":port})

func inside_obstacle(p: Vector3, radius:=CLEAR, height:=1.78) -> String:
	for i in hard_grid.get(bucket(p),[]):
		var o: Dictionary = obstructions[i]
		if o.port != "" and limits_open[o.port]:
			continue
		var h: Vector3 = o.s*0.5
		var v: Vector3 = p-o.c
		if v.y >= h.y-0.02 or v.y+height <= -h.y:
			continue
		var dx := maxf(absf(o.cs*v.x-o.sn*v.z)-h.x,0.0)
		var dz := maxf(absf(o.sn*v.x+o.cs*v.z)-h.z,0.0)
		if dx*dx+dz*dz <= radius*radius:
			return o.tag
	return ""

static func _surface(p: Vector2, a: Vector3,b: Vector3,c: Vector3) -> float:
	var u := flat(b-a)
	var v := flat(c-a)
	var k := u.cross(v)
	if absf(k)<0.000001:
		return -INF
	var dp := p-flat(a)
	var s := dp.cross(v)/k
	var t := u.cross(dp)/k
	if minf(s,t) < -0.00002 or s+t>1.00002:
		return -INF
	return a.y+s*(b.y-a.y)+t*(c.y-a.y)

func floor_at(p: Vector3) -> float:
	if not valid(p):
		return -INF
	var best := -INF
	for i in grid.get(bucket(p),[]):
		var row: Dictionary = patches[i]
		var y := -INF
		if row.has("strip"):
			var v: PackedVector3Array = row.strip
			for k in range(0,12,3):
				y = _surface(flat(p),v[STRIP[k]],v[STRIP[k+1]],v[STRIP[k+2]])
				if y != -INF:
					break
		else:
			var q: PackedVector3Array = row.p
			y = _surface(flat(p),q[0],q[1],q[2])
			if y == -INF:
				y = _surface(flat(p),q[0],q[2],q[3])
		if y > best and y <= p.y+0.69 and p.y-y < 3.15:
			best = y
	return best

func solid(p: Vector3) -> bool:
	if floor_at(p) == -INF or not inside_obstacle(p).is_empty():
		return true
	for id in PORTS:
		if limits_open[id]:
			continue
		var port: Array = PORTS[id]
		var from_end: Vector3 = p-port[0]
		if from_end.dot(port[1]) >= -10.44 and absf(from_end.dot(port[2])) <= 6.0:
			return true
	return false

func _band(name: String, points: PackedVector3Array, width: float, kind: String) -> void:
	legs[name] = points
	var offsets := PackedVector3Array()
	for i in points.size():
		var a := points[i]-points[maxi(i-1,0)]
		var b := points[mini(i+1,points.size()-1)]-points[i]
		a.y = 0
		b.y = 0
		if i == 0:
			a = b
		if i == points.size()-1:
			b = a
		var r := a.normalized().cross(Vector3.UP)
		var m := (r+b.normalized().cross(Vector3.UP)).normalized()
		offsets.append(m*(width*0.5/maxf(m.dot(r),0.8)))
	for i in points.size()-1:
		patch(points[i]-offsets[i],points[i+1]-offsets[i+1],points[i+1]+offsets[i+1],points[i]+offsets[i],kind,name,i)

func _ramp(name: String,a: Vector3,b: Vector3,width: float,kind: String) -> void:
	var path := PackedVector3Array()
	var count := ceili(a.distance_to(b)/8.0)
	for i in count+1:
		path.append(ORIGIN+a.lerp(b,float(i)/count))
	_band(name,path,width,kind)

func _quadrant(id: String, controls: Array) -> void:
	var p := PackedVector3Array()
	for j in controls.size()-1:
		# 不等距端点使用有界 Hermite 切线，最后接直段。
		var a: Vector3 = controls[j]
		var b: Vector3 = controls[j+1]
		var m0 := (b-controls[maxi(j-1,0)] as Vector3).normalized()
		var m1 := (controls[mini(j+2,controls.size()-1)]-a as Vector3).normalized()
		if j==controls.size()-2:
			m1 = PORTS[id][1]
		var d := a.distance_to(b)
		var n := ceili(d/12.0)
		for i in n:
			var t := float(i)/n
			var center := a.bezier_interpolate(a+m0*d/3.0,b-m1*d/3.0,b,t)
			p.append(ORIGIN+center)
	p.append(ORIGIN+controls.back())
	var port: Array = PORTS[id]
	var end: Vector3 = port[0]
	var outward: Vector3 = port[1]
	var across: Vector3 = port[2]
	var first := end-outward*CATCH
	p.append(first)
	_band(id,p,12.0,"ridge")
	var floor_row := PackedVector3Array()
	var arch_row := PackedVector3Array()
	for v in PROFILE:
		floor_row.append(end+across*v)
	for k in PROFILE.size()-1:
		var x := floor_row[k]
		var y := floor_row[k+1]
		patch(x-outward*CATCH,x,y,y-outward*CATCH,EDGE_ID,id,k)
	for v in ARCH:
		arch_row.append(end+across*v.x+Vector3.UP*v.y)
	profile[id] = {"floor":floor_row, "arch":arch_row, "normal":Vector3.UP, "material":EDGE_ID}
	add_obstacle(end-outward*10.0+Vector3.UP*1.5,Vector3(12,3,.15),atan2(-outward.x,-outward.z),"解缆 "+id,id)
	stops[id] = [end-outward*11.35,"旅途终点 · 循灯回栈",2.15]
	var route: PackedVector3Array = trails[id]
	for v in p:
		if route.is_empty() or not route[-1].is_equal_approx(v):
			route.append(v)
	route.append(end-outward*11.35)
	trails[id] = route

func _room(key: String,label: String,x: float,z: float) -> void:
	var s := signf(x)
	var c := ORIGIN+Vector3(x,0,z)
	var a := -s*PI/2.0
	shops[key] = [c,a,label]
	rect(minf(x-4,x+4),z-5,x+4,z+5,0,"shop",key)
	stops[key] = [c+Vector3(s*0.02,0,0),label,2.0]
	sheltered.append(Rect2(c.x-4.0,c.z-5.0,8.0,10.0))

func in_roof(p: Vector3) -> bool:
	for box in sheltered:
		if box.has_point(flat(p)):
			return true
	return false

func _station_plan() -> void:
	_room("catch","接米碓房",15,-5)
	_room("grind","水磨粉坊",15,-17)
	_room("steam","窑火蒸铺",15,-29)
	_room("send0","东台挂篮",15,-41)
	_room("foot","脚碓米房",-15,-5)
	_room("stone","手推磨坊",-15,-17)
	_room("fire","柴灶糕房",-15,-29)
	_room("send1","西廊回索",-15,-41)
	shops.inn = [ORIGIN+Vector3(0,RISE,-120),0.0,"灯下饭铺"]
	sheltered.append(Rect2(-5,ORIGIN.z-124,10.0,8.0))
	stops.inn = [ORIGIN+Vector3(0,RISE,-119.9),"饭铺分糕",2.25]
	stops.send2 = [ORIGIN+Vector3(6.3,0,-45.2),"水亭挂篮",1.9]
	stops.sluice = [ORIGIN+Vector3(-3.1,0,-6.75),"上游提闸",2.28]
	stops["return"] = [ORIGIN+Vector3(0,0,7),"栈口存退",2.1]
	# 避开东西挂篮间的门轴和北口上行线。挑梁立柱、绳轮、牵索与吊篮共用此处挂点。
	line_anchors = [
		[Vector3(8.1,0,-37.14),Vector3(6.52,RISE,-111.7)],
		[Vector3(-8,0,-37.14),Vector3(-7.5,RISE,-110.8)],
		[Vector3(5.15,0,-47.63),Vector3(4.5,RISE,-101.0)]
	]
	for pair in line_anchors:
		for i in 2:
			pair[i] += ORIGIN
	var locations := [
		[16.4,0,-19.78,"磨眼旁的凿痕"],[-16.3,0,-7.86,"低一掌的木踏杆"],
		[-16.3,0,-19.75,"湿瓮口"],[-16.3,0,-43.77,"染灰的缆绳"],
		[16.15,0,-7.87,"补过底的谷筐"],[16.15,0,-31.83,"试粉双碗"],
		[-16.34,0,-31.83,"留给冷灶的柴"],[16.35,0,-43.81,"绯扣封篮"],
		[-7.48,0,9.1,"凳下的谷糠"],[9.08,RISE,-102.74,"缆痕"],[2.4,0,-85.4,"桥下铜响"],
		[3.18,RISE,-118.16,"窗边留座"]
	]
	for i in locations.size():
		var v: Array = locations[i]
		var key := "note%d" % i
		notes[key] = [ORIGIN+Vector3(v[0],v[1],v[2]),v[3],1.53]
		stops[key] = notes[key]

func _init() -> void:
	rect(-11,-50,11,12,0,"court","court")
	rect(-13,-116,13,-96,RISE,"court","terrace")
	rect(-5,-124,5,-116,RISE,"shop","inn")
	_ramp("bridge",Vector3(0,0,-50),Vector3(0,RISE,-96),7.2,"bridge")
	_ramp("under",Vector3(-58,0,-86),Vector3(58,0,-86),7.0,"under")
	for side in [-1,1]:
		var code := "w" if side==-1 else "e"
		rect(side*62-4,-109,side*62+4,11,0,"lane",code+"lane")
		_ramp(code+"stair",Vector3(13*side,RISE,-105),Vector3(58*side,0,-105),7.4,"deck")
		_ramp(code+"home",Vector3(11*side,0,7),Vector3(58*side,0,7),8.0,"lane")
	_station_plan()
	trails["D42_43"] = PackedVector3Array([ORIGIN,ORIGIN+Vector3(0,0,7),ORIGIN+Vector3(-62,0,7),ORIGIN+Vector3(-62,0,-35)])
	trails["D43_44"] = PackedVector3Array([ORIGIN,ORIGIN+Vector3(0,0,7),ORIGIN+Vector3(62,0,7),ORIGIN+Vector3(62,0,-35)])
	trails["D38_43"] = PackedVector3Array([ORIGIN,ORIGIN+Vector3(0,0,-50),ORIGIN+Vector3(0,RISE,-96),
		ORIGIN+Vector3(11.61,RISE,-99),ORIGIN+Vector3(11.61,RISE,-111)])
	_quadrant("D42_43",[
		Vector3(-66,0,-35),Vector3(-114,0,-35),Vector3(-221,-5,-14),Vector3(-382,-11,51),
		Vector3(-584,-8,70),Vector3(-744,-15,171),Vector3(-871,-21,202),Vector3(-1104,-17,168),
		Vector3(-1294,-22,257),Vector3(-1491,-33,371),Vector3(-1664,-41,346),
		Vector3(-1849,-32,255),Vector3(-1948,-36,224),Vector3(-2014,-36,224)])
	_quadrant("D43_44",[
		Vector3(66,0,-35),Vector3(125,0,-35),Vector3(249,-8,-103),Vector3(379,-4,-135),
		Vector3(521,-12,-167),Vector3(724,-22,-324),Vector3(867,-25,-381),Vector3(991,-21,-365),
		Vector3(1143,-28,-409),Vector3(1276,-36,-483),Vector3(1460,-47,-672),
		Vector3(1622,-43,-718),Vector3(1781,-54,-664),Vector3(1913,-60,-608),Vector3(2014,-60,-608)])
	_quadrant("D38_43",[
		Vector3(13.5,RISE,-116),Vector3(13.5,RISE,-171),Vector3(86,1,-319),Vector3(142,-8,-496),
		Vector3(121,-5,-629),Vector3(188,-13,-801),Vector3(287,-18,-891),Vector3(368,-13,-1058),
		Vector3(436,-20,-1328),Vector3(577,-31,-1486),Vector3(749,-38,-1631),
		Vector3(797,-37,-1787),Vector3(736,-48,-1938),Vector3(736,-48,-2014)])
	# 岩廊从饭铺东檐外起，西缘距屋脊端留 1.49 米。转入处与下坡护栏错开。
	rect(13,-116,19.5,-109,RISE,"court","lip")
