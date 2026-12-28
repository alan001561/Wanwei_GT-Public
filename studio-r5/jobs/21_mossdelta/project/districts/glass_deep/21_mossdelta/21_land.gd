extends RefCounted
## 岛内原点不作世界偏移。以下河心、间距、地形高度均以渡口脚底为局部原点。

const O := Vector3(-8192,-228,0)
const R := 144
const N := 289
const BOUNDS := Rect2(-10240,-2048,4096,4096)
const GATES := {
	"D21_22": [Vector3(2048,-48,-544),Vector3.RIGHT,"东 · 叠泉道"],
	"D16_21": [Vector3(672,-48,-2048),Vector3.FORWARD,"北 · 石根径"],
	"D21_26": [Vector3(672,-60,2048),Vector3.BACK,"南 · 灯汊栈"]
}
const PROFILE := [Vector2(-6,0),Vector2(-6,7),Vector2(-4,9),Vector2(0,10),Vector2(4,9),Vector2(6,7),Vector2(6,0)]
const ROOM := [
	["steam","荷叶蒸棚", 23,-58,0.72,"卷荷叶，起白汽"],
	["weave","修篾间",-29,-24,0.26,"调紧篾扣，看看笼眼"],
	["tea","小火茶寮",-42,48,0.08,"歇脚，续一盏苔茶"],
	["tide","测水庐",42,64,-0.16,"拨动水尺，查看另一季"],
	["oil","守灯屋",102,-42,0.85,"拨灯芯，等天色转变"],
	["echo","听瀑亭",-100,-70,1.22,"辨听三重落水"]
]
# 末段平接。切线来自两侧相邻采样，边口用给定的自然正轴。
const LINES := {
	"D21_22":[Vector3(144,0,-36),Vector3(180,0,-36),Vector3(254,-3,-58),Vector3(402,-12,-188),Vector3(537,-20,-227),Vector3(678,-19,-175),Vector3(823,-27,-193),Vector3(984,-36,-304),Vector3(1057,-39,-430),Vector3(1180,-40,-523),Vector3(1340,-34,-556),Vector3(1480,-32,-508),Vector3(1620,-37,-426),Vector3(1760,-43,-472),Vector3(1878,-47,-539),Vector3(1968,-48,-544),Vector3(2018,-48,-544),Vector3(2032,-48,-544),Vector3(2048,-48,-544)],
	"D16_21":[Vector3(32,0,-144),Vector3(32,0,-184),Vector3(14,-4,-256),Vector3(-72,-8,-363),Vector3(-84,-14,-510),Vector3(10,-18,-650),Vector3(192,-22,-702),Vector3(309,-28,-801),Vector3(344,-31,-948),Vector3(313,-28,-1120),Vector3(411,-32,-1280),Vector3(570,-36,-1370),Vector3(727,-44,-1486),Vector3(793,-47,-1625),Vector3(748,-44,-1780),Vector3(672,-48,-1920),Vector3(672,-48,-1992),Vector3(672,-48,-2032),Vector3(672,-48,-2048)],
	"D21_26":[Vector3(32,0,144),Vector3(32,0,184),Vector3(63,-3,280),Vector3(168,-10,399),Vector3(223,-15,571),Vector3(156,-20,741),Vector3(161,-18,843),Vector3(268,-27,981),Vector3(441,-36,1090),Vector3(595,-39,1096),Vector3(750,-45,1150),Vector3(813,-51,1283),Vector3(712,-48,1451),Vector3(567,-53,1582),Vector3(556,-59,1700),Vector3(649,-60,1842),Vector3(672,-60,1920),Vector3(672,-60,1992),Vector3(672,-60,2032),Vector3(672,-60,2048)]
}
const BRIDGES := [
	# 支流、跨中 Z、半长、半宽、起拱高
	[1,-78,21,2.35,2.75],[1,38,20,2.1,2.6],[0,-34,19,2.0,2.25],[2,12,21,2.3,2.56]
]
const BIOME := ["浅砾急汊","伞叶背水","砂脊明滩","蓝苔石荫","弯岸芦湾"]
const ROUTE_BIN := 32
var y_grid := PackedFloat32Array()
var roads := {}
var road_bins := {}
var bridges := []
var ledges := []
var huts := []
var wet := false
var gate_open := {}
var blockers := []
var blocker_bins := {}
var landing := {}
var noise := FastNoiseLite.new()

static func inside(p:Vector3) -> bool:
	return p.is_finite() and p.y >= -680.0 and p.y < -96.0 and BOUNDS.has_point(Vector2(p.x,p.z))

static func address(p:Vector3) -> Vector2i:
	return Vector2i(floori((p.x+16384.0)/256.0), floori((p.z+16384.0)/256.0))

static func axis(i:int,z:float) -> float:
	match i:
		0: return -70.0 + 9.5*sin(0.041*z+1.7)+2.7*cos(0.081*z)
		1: return 3.0 + 8.0*sin((z+24.0)*0.037)+1.8*sin(z*0.082)
		_: return 72.0 + 10.8*sin((z-38.0)*0.035)+2.6*cos(0.092*z)

static func channel(x:float) -> int:
	return 0 if x < -34.0 else (1 if x < 36.0 else 2)

static func lens(x:float,r:float) -> float:
	var f := clampf(1.0-x*x/(r*r),0.0,1.0)
	return f*f

static func basin(i:int,z:float) -> float:
	return lens(z+55.0,18.0) if i == 1 else (lens(z-51.0,20.0) if i == 2 else 0.0)

static func waterline(i:int,z:float,high:bool) -> float:
	# 回水滩以滩地的坡度放大丰枯差，水面始终向南降落。
	return -2.18 + (i-1)*0.48 - z*(0.012+(i-1)*0.002) + (0.39 if high else 0.0)

static func width(i:int,z:float) -> float:
	return 6.5 + 0.75*sin(z*0.094+i*2.2)+0.55*cos(z*0.14)+basin(i,z)*4.4

static func ford(x:float,z:float) -> float:
	# 入口东岸伸出的石根截住细砾，滩顶略向下游斜出。
	if x<4. or x>24. or absf(z)>9.:return 0.
	var across:=smoothstep(4.,7.5,x)*(1.-smoothstep(16.,23.,x))
	var axis_z:=.054*x+.23*sin(x*.54)
	return across*(1.-smoothstep(2.34,6.67,absf(z-axis_z)))

static func environment_kind(i:int,z:float) -> int:
	if i == 1 and absf(z+36.0) < 7.0: return 2
	if basin(i,z) > 0.12: return 1 if i == 1 else 4
	if i == 0: return 3
	return 0 if i == 1 or z < 0 else 4

func initialise() -> void:
	noise.seed = 210317
	noise.frequency = 0.067
	noise.fractal_octaves = 4
	for r in ROOM:
		huts.append({"key":r[0],"title":r[1],"p":Vector3(r[2],r[4],r[3]),"act":r[5]})
	y_grid.resize(N*N)
	for z in range(-R,R+1):
		var xx := PackedFloat32Array([axis(0,z),axis(1,z),axis(2,z)])
		var ww := PackedFloat32Array([width(0,z),width(1,z),width(2,z)])
		for x in range(-R,R+1):
			var i := channel(x)
			y_grid[(z+R)*N+x+R] = _height(x,z,i,xx[i],ww[i])
	for b in BRIDGES:
		var mid := roundf(axis(b[0],b[1]))
		var strip := []
		# 精确对齐两端河岸。桥头两侧两米内压平横坡。
		var xa:float = mid-b[2]
		var xb:float = mid+b[2]
		var ya := grid(xa,b[1])
		var yb := grid(xb,b[1])
		for x in range(int(xa)-3,int(xb)+4):
			for z in range(b[1]-4,b[1]+5):
				var dist := minf(absf(x-xa),absf(x-xb))
				if dist < 3.0:
					var k:int = (z+R)*N+x+R
					y_grid[k] = lerpf(y_grid[k], ya if x<mid else yb, (1.0-smoothstep(0.0,3.0,dist))*(1.0-smoothstep(2.25,4.0,absf(z-b[1]))))
		for j in range(b[2]*2+1):
			var t:float = float(j)/(b[2]*2.0)
			strip.append(Vector3(xa+j,lerpf(ya,yb,t)+b[4]*sin(PI*t),b[1]))
		bridges.append({"strip":strip,"half":b[3],"mid":mid,"z":b[1],"x0":xa,"x1":xb})
	for id in GATES:
		gate_open[id] = false
		_make_road(id)

func _height(x:float,z:float,i:int,c:float,w:float) -> float:
	var dx := x-c
	var u := absf(dx)/w
	var s := noise.get_noise_2d(x,z)
	var y := 0.28+0.38*sin(x*0.063+0.3)*cos(z*0.04)-0.006*z+0.23*s
	y += smoothstep(54.0,134.0,absf(x))*(2.3+1.9*sin(z*0.07+x*0.021)+3.2*s)
	var h := waterline(i,z,false)
	var depth := 0.12+0.72*pow(maxf(0.0,1.0-u),1.4)
	depth += (1.86*basin(i,z)+1.18*lens(z+114.0-i*7.0,15.0))*lens(dx+1.15,5.1)
	depth += 0.18*noise.get_noise_2d(3.4*x,3.4*z)
	# 沙脊从河道东斜切出水。西侧仍可涉水而过。
	if i == 1:
		depth = lerpf(depth, -0.24+0.035*absf(dx)+0.15*s,lens(z+36.0-0.17*dx,7.5))
		depth += 0.19*lens(z+22.0,4.0)*lens(dx+3.3,2.2)
		var gravel:=.27+.052*s+.041*sin(.83*x+.39*z)
		depth=lerpf(depth,minf(depth,gravel),ford(x,z))
	var bank_t := smoothstep(0.84,2.04,u)
	if dx > 0.0:
		var beach := basin(i,z)
		bank_t = lerpf(bank_t,0.105*smoothstep(0.76,1.33,u)+0.895*smoothstep(1.29,2.06,u),beach)
	y = lerpf(h-depth,y,bank_t)
	for room in huts:
		var p:Vector3 = room.p
		if absf(x-p.x)>10.0 or absf(z-p.z)>10.0: continue
		var d := maxf(absf(x-p.x),absf(z-p.z))
		y = lerpf(p.y,y,smoothstep(6.0,10.0,d))
	var d0 := Vector2(x,clampf(z,-100.0,0.0)+maxf(0.0,z-8.0)).length()
	y = lerpf(0.0,y,smoothstep(5.0,10.0,d0))
	if absf(x-32.0)<16.0 and absf(z)>125.0:
		y *= maxf(smoothstep(7,16,absf(x-32)),smoothstep(0,19,144-absf(z)))
	if absf(z+36)<16 and x>125:
		y *= maxf(smoothstep(7,16,absf(z+36)),smoothstep(0,19,144-x))
	return y

func gv(x:int,z:int) -> float:
	return y_grid[(z+R)*N+x+R]

func grid(x:float,z:float) -> float:
	if absf(x)>R or absf(z)>R: return -INF
	var xi := mini(floori(x),R-1)
	var zi := mini(floori(z),R-1)
	var k := (zi+R)*N+xi+R
	var a := x-xi
	var b := z-zi
	if a>=b: return y_grid[k]*(1.0-a)+y_grid[k+1]*(a-b)+y_grid[k+N+1]*b
	return y_grid[k]*(1.0-b)+y_grid[k+N]*(b-a)+y_grid[k+N+1]*a

func surface(x:float,z:float) -> float:
	if absf(z)>R or absf(x)>R: return -INF
	var i := channel(x)
	if absf(x-axis(i,z))>width(i,z)*2.1: return -INF
	return waterline(i,z,wet)

func depth_at(x:float,z:float) -> float:
	var s := surface(x,z)
	return maxf(0.0,s-grid(x,z)) if is_finite(s) else 0.0

func deck(b:Dictionary,x:float) -> float:
	var k:int = clampi(floori(x-b.x0),0,b.strip.size()-2)
	return lerpf(b.strip[k].y,b.strip[k+1].y,x-b.x0-k)

func floor_local(p:Vector3) -> float:
	if absf(p.x)>R or absf(p.z)>R: return _road_y(p)
	var y := grid(p.x,p.z)
	for b in bridges:
		if absf(p.z-b.z)<=b.half and p.x>=b.x0 and p.x<=b.x1:
			var top := deck(b,p.x)
			if top>=y and (absf(p.y-top) <= absf(p.y-y) or top-y < 1.98):
				return top
	return y

func on_bridge(p:Vector3) -> bool:
	for b in bridges:
		if absf(p.z-b.z)<=b.half and p.x>=b.x0 and p.x<=b.x1 and absf(deck(b,p.x)-p.y)<0.21:
			return true
	return false

func _make_road(id:String) -> void:
	var knots:Array = LINES[id]
	var pts := PackedVector3Array()
	for j in range(knots.size()-1):
		var a:Vector3 = knots[j]
		var b:Vector3 = knots[j+1]
		var m:int = ceili(a.distance_to(b)/5.0)
		for k in range(m):
			var t := float(k)/m
			if j==0 or j>=knots.size()-4:
				pts.append(a.lerp(b,t))
			else:
				pts.append(a.cubic_interpolate(b,knots[j-1],knots[j+2],t))
	pts.append(knots.back())
	var rings := []
	var distance := 0.0
	var sign_x := -1.0 if id=="D21_26" else 1.0
	for j in range(pts.size()):
		var p := pts[j]
		if j>0: distance += p.distance_to(pts[j-1])
		var remaining := p.distance_to(pts[-1])
		var tangent := (pts[mini(j+1,pts.size()-1)]-pts[maxi(j-1,0)])
		var side := Vector3(-tangent.z,0,tangent.x).normalized()*sign_x
		var t := minf(smoothstep(22.0,74.0,remaining),smoothstep(0.0,50.0,distance))
		var swell := 0.5+0.5*sin(distance*0.021+float(id.hash()%13))
		var half := 6.0+t*(1.65+6.8*swell+1.1*sin(0.045*distance))
		var tall := 10.0+t*(5.7+7.0*swell+3.4*sin(0.034*distance))
		var ring := {"p":p,"s":side,"w":half,"h":tall,"d":distance,"t":t,"q":swell}
		rings.append(ring)
		if j==0: continue
		var last:Dictionary = rings[j-1]
		var a:Vector3 = last.p-last.s*last.w
		var b:Vector3 = last.p+last.s*last.w
		var c := p+side*half
		var d := p-side*half
		_bin_triangle(a,b,c)
		_bin_triangle(a,c,d)
	roads[id] = rings
	landing[id] = GATES[id][0]-GATES[id][1]*10.0

static func _bin(x:float,z:float) -> Vector2i:
	return Vector2i(floori(x/ROUTE_BIN),floori(z/ROUTE_BIN))

func _bin_triangle(a:Vector3,b:Vector3,c:Vector3) -> void:
	var lo := _bin(minf(a.x,minf(b.x,c.x))-0.003,minf(a.z,minf(b.z,c.z))-0.003)
	var hi := _bin(maxf(a.x,maxf(b.x,c.x))+0.003,maxf(a.z,maxf(b.z,c.z))+0.003)
	var tri := [a,b,c]
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			var k := Vector2i(x,z)
			if not road_bins.has(k): road_bins[k]=[]
			road_bins[k].append(tri)

func _road_y(p:Vector3) -> float:
	var bucket:Variant = road_bins.get(_bin(p.x,p.z))
	if bucket==null: return -INF
	for tri in bucket:
		var a:Vector3 = tri[0]
		var b:Vector3 = tri[1]-a
		var c:Vector3 = tri[2]-a
		var det := b.x*c.z-b.z*c.x
		if absf(det)<0.00001: continue
		var px := p.x-a.x
		var pz := p.z-a.z
		var u := (px*c.z-pz*c.x)/det
		var v := (pz*b.x-px*b.z)/det
		if u>=-0.00012 and v>=-0.00012 and u+v<=1.00012:
			return a.y+u*b.y+v*c.y
	return -INF

func obstacle(p:Vector3,half:Vector3,yaw:float=0.0) -> void:
	var box := [p,half,yaw]
	blockers.append(box)
	var r := half.length()+0.5
	var lo := _bin(p.x-r,p.z-r)
	var hi := _bin(p.x+r,p.z+r)
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			var k := Vector2i(x,z)
			if not blocker_bins.has(k): blocker_bins[k]=[]
			blocker_bins[k].append(box)

func obstructed(p:Vector3,rad:float=0.31) -> bool:
	if not p.is_finite(): return true
	var y := floor_local(p)
	if not is_finite(y): return true
	for id in GATES:
		var delta:Vector3 = p-landing[id]
		if not gate_open[id] and delta.length_squared()<300.0 and delta.dot(GATES[id][1])> -rad and absf(delta.y)<8.0:
			return true
	var bucket:Variant = blocker_bins.get(_bin(p.x,p.z))
	if bucket==null: return false
	for ob in bucket:
		var half:Vector3 = ob[1]
		var v:Vector3 = (p-ob[0]).rotated(Vector3.UP,-ob[2])
		if v.y>half.y-0.02 or v.y+1.72 < -half.y: continue
		var a := maxf(absf(v.x)-half.x,0.0)
		var b := maxf(absf(v.z)-half.z,0.0)
		if a*a+b*b<rad*rad: return true
	return false
