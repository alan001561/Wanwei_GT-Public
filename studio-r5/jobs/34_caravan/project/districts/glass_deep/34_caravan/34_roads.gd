extends RefCounted
## 岛内中心线。节点是场所，加载地址不参与选线。
const ORIGIN := Vector3(4096,-228,8192)
const BACK := Vector3(4096,-228,8200)
const SEAMS := {
	"D33_34":[Vector3(2048,-288,8608),Vector3.LEFT,Vector3.BACK],
	"D34_35":[Vector3(6144,-324,8352),Vector3.RIGHT,Vector3.BACK],
	"D29_34":[Vector3(3808,-324,6144),Vector3.FORWARD,Vector3.RIGHT]
}
const ARCH := [Vector2(-6,0),Vector2(-6,7),Vector2(-4,9),Vector2(0,10),Vector2(4,9),Vector2(6,7),Vector2(6,0)]
const CUTS := [-6.0,-3.0,0.0,3.0,6.0]
const SITE := {
	"yard":ORIGIN, "fair":Vector3(4032,-240,7916),
	"amber":Vector3(3712,-256,7792), "reed":Vector3(3504,-248,7440),
	"cloud":Vector3(3896,-214,7280), "whistle":Vector3(4304,-246,7216),
	"home":Vector3(4528,-272,6864), "kiln":Vector3(3280,-276,8320),
	"dyke":Vector3(4896,-278,8176), "salt":Vector3(3792,-296,6512),
	"ford":Vector3(4048,-261,8560),
	"D33_34":Vector3(2048,-288,8608),"D34_35":Vector3(6144,-324,8352),"D29_34":Vector3(3808,-324,6144)
}
const TITLE := {
	"yard":"回灯坪","fair":"临香集","amber":"一驿 · 蜜石馆","reed":"二驿 · 芦雪馆",
	"cloud":"三驿 · 叠云馆","whistle":"四驿 · 风笛馆","home":"晚碗村",
	"kiln":"赭窑口","dyke":"潮线堤","salt":"盐花台","ford":"旧水磨",
	"D33_34":"西口 · 岩茶关","D34_35":"东口 · 青灯关","D29_34":"北口 · 细雪关"
}
const STOPS := ["fair","amber","reed","cloud","whistle","home"]
const HUB_RADIUS := {"yard":44.0,"fair":30.0,"amber":27.0,"reed":29.0,"cloud":27.0,
	"whistle":28.0,"home":35.0,"kiln":19.0,"dyke":20.0,"salt":22.0,"ford":21.0}
const ROUTES := ["飞脊近路","枣林缓坡","溪边旧道","长灯安道"]
const WAY := ["lamp","spur","bent","pass","stair","village"]
var edges := {}
var links := {}
var bins := {}
var plans := []

func _init() -> void:
	for key in SITE:
		links[key]=[]
	# 枣灯主桥跨过旧盐路。主跨不设河心路基。
	_trace("lamp","yard","fair",[
		[4096,-228,8136],[4096,-228,8108],[4096,-228,8056],[4096,-228,8032],
		[4072,-233,7978],[4048,-240,7940]],5.6,0)
	_trace("spur","fair","amber",[[4000,-240,7918],[3938,-245,7912],[3888,-247,7874],
		[3828,-250,7830],[3754,-256,7820]],4.8,2)
	_trace("orchard","fair","amber",[[4016,-240,7880],[3988,-243,7804],[3948,-245,7738],
		[3884,-247,7696],[3808,-250,7708],[3752,-255,7756]],6.1,1)
	_trace("bent","amber","reed",[[3676,-256,7780],[3618,-259,7720],[3594,-260,7652],
		[3536,-256,7572],[3508,-248,7480]],5.4,1)
	_trace("pass","reed","cloud",[[3544,-248,7443],[3640,-242,7424],[3690,-237,7380],
		[3784,-226,7350],[3860,-214,7304]],4.8,2)
	_trace("creek","reed","cloud",[[3500,-248,7400],[3518,-247,7296],[3584,-243,7208],
		[3704,-233,7164],[3808,-225,7200],[3860,-214,7252]],6.0,1)
	_trace("stair","cloud","whistle",[[3936,-214,7278],[4016,-215,7288],[4116,-229,7270],
		[4192,-237,7226],[4268,-246,7216]],5.6,0)
	_trace("village","whistle","home",[[4330,-246,7182],[4390,-250,7144],[4420,-255,7064],
		[4470,-265,6990],[4506,-272,6903]],5.6,1)
	# 复接支脊。窑、堤均有去往回灯坪和下桥廊两种走法。
	_trace("kiln_run","yard","kiln",[[4060,-228,8224],[3976,-236,8288],[3884,-242,8378],
		[3756,-251,8410],[3656,-261,8364],[3536,-270,8306],[3388,-274,8306],[3314,-276,8320]],5.8,1)
	_trace("east_run","yard","dyke",[[4134,-228,8222],[4256,-236,8320],[4362,-242,8370],
		[4488,-248,8388],[4610,-260,8346],[4796,-274,8216],[4868,-278,8186]],5.7,0)
	_trace("under","kiln","dyke",[[3290,-276,8282],[3398,-272,8176],[3570,-267,8112],
		[3736,-260,8066],[3868,-256,8078],[3988,-256,8088],[4056,-256,8088],
		[4136,-256,8088],[4204,-256,8088],[4320,-261,8060],[4472,-266,8036],
		[4584,-270,8084],[4746,-273,8098],[4870,-278,8156]],5.9,1)
	_trace("cut","kiln","amber",[[3256,-276,8290],[3214,-274,8186],[3236,-269,8098],
		[3352,-265,8014],[3488,-262,7948],[3642,-256,7842]],5.2,2)
	_trace("falls","whistle","dyke",[[4340,-246,7230],[4536,-250,7294],[4636,-261,7392],
		[4684,-268,7568],[4796,-272,7688],[4900,-276,7830],[4936,-278,8000],[4906,-278,8136]],5.8,1)
	_trace("tarn","cloud","salt",[[3906,-214,7242],[3912,-223,7140],[3860,-238,7036],
		[3802,-252,6938],[3780,-273,6800],[3804,-289,6630],[3792,-296,6544]],5.2,2)
	_trace("moor","home","salt",[[4496,-272,6840],[4400,-276,6800],[4310,-281,6706],
		[4154,-284,6610],[3992,-289,6572],[3880,-293,6524],[3824,-296,6516]],5.8,1)
	_trace("mill","yard","ford",[[4096,-228,8240],[4108,-234,8326],[4096,-243,8408],[4056,-261,8534]],5.3,1)
	_trace("meander","ford","dyke",[[4084,-261,8572],[4218,-264,8630],[4394,-266,8638],
		[4618,-272,8590],[4778,-276,8492],[4880,-278,8344],[4898,-278,8208]],5.8,1)
	_trace("west","kiln","D33_34",[[3240,-276,8324],[3112,-277,8368],[2940,-281,8472],
		[2800,-286,8582],[2656,-292,8634],[2496,-296,8650],[2358,-292,8612],[2210,-289,8604],
		[2128,-288,8608],[2080,-288,8608],[2064,-288,8608]],6,0)
	_trace("east","dyke","D34_35",[[4930,-278,8170],[5092,-282,8112],[5216,-287,8134],
		[5360,-296,8224],[5508,-303,8312],[5624,-310,8376],[5834,-317,8390],[5980,-322,8358],
		[6064,-324,8352],[6112,-324,8352],[6128,-324,8352]],6,0)
	_trace("north","salt","D29_34",[[3782,-296,6480],[3760,-298,6422],[3772,-307,6346],
		[3800,-319,6268],[3808,-324,6224],[3808,-324,6176],[3808,-324,6160]],6,0)
	for i in 4:
		var sections := WAY.duplicate()
		if i&1: sections[1]="orchard"
		if i&2: sections[3]="creek"
		plans.append(combine(sections,"yard"))

static func xz(p: Vector3) -> Vector2:
	return Vector2(p.x,p.z)

static func address(p: Vector3) -> Vector2i:
	return Vector2i(floori((p.x+16384.0)/256.0),floori((p.z+16384.0)/256.0))

static func in_region(p: Vector3) -> bool:
	return p.x>=2048 and p.x<6144 and p.z>=6144 and p.z<10240 and p.y>=-680 and p.y< -96

static func bin_at(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x/32.0),floori(p.z/32.0))

static func radial(p: Vector3,k: String) -> float:
	return xz(p).distance_to(xz(SITE[k]))

func _trace(id: String, a: String, b: String, row: Array, width: float, stone: int) -> void:
	var ctrl: Array[Vector3] = [SITE[a]]
	for v in row:
		ctrl.append(Vector3(v[0],v[1],v[2]))
	ctrl.append(SITE[b])
	var path := PackedVector3Array()
	var arc := PackedFloat64Array()
	var tangents := PackedVector3Array()
	var length := 0.0
	var gate := SEAMS.has(b)
	for i in range(ctrl.size()-1):
		var u := ctrl[i]
		var v := ctrl[i+1]
		var d := u.distance_to(v)
		var h1 := u+(v-ctrl[maxi(0,i-1)]).normalized()*d/3.0
		var h2 := v-(ctrl[mini(ctrl.size()-1,i+2)]-u).normalized()*d/3.0
		var steps := ceili(d/4.0)
		for j in steps:
			var t := float(j)/steps
			var p := u.bezier_interpolate(h1,h2,v,t)
			var ra: float = HUB_RADIUS[a]
			var rb: float = HUB_RADIUS.get(b,16.0)
			# 驿坪出坡只调高度，平面顺坡相切。
			p.y = lerpf(SITE[a].y,p.y,smoothstep(ra+1.0,ra+21.0,radial(p,a)))
			p.y = lerpf(SITE[b].y,p.y,smoothstep(rb+1.0,rb+21.0,radial(p,b)))
			if gate and radial(p,b)<=32.0:
				p=SITE[b]-SEAMS[b][1]*radial(p,b)
			if path.size()>0:
				length+=path[-1].distance_to(p)
			path.append(p)
			arc.append(length)
	length+=path[-1].distance_to(SITE[b])
	path.append(SITE[b])
	arc.append(length)
	if id!="under":
		# 纵断面用两段抛物线接直坡。岩径起伏大，安道延长展线。
		var left := 150.0 if id=="lamp" else float(HUB_RADIUS[a])+5.0
		var right := 32.0 if gate else float(HUB_RADIUS[b])+5.0
		var run := length-left-right
		var transition := minf(run*.16,38.0)
		for i in path.size():
			var x := clampf(arc[i]-left,0,run)
			var rise := x-transition*.5
			if x<transition: rise=x*x/(2.0*transition)
			elif x>run-transition: rise=run-transition-(run-x)*(run-x)/(2.0*transition)
			var f := rise/(run-transition)
			var y := lerpf(SITE[a].y,SITE[b].y,f)
			var warp := sin(f*PI)*sin(f*PI)*sin(f*TAU)
			if stone==2:
				y+=warp*minf(4.0,run*.010)
			elif run>650.0:
				y+=warp*minf(11.0,run*.009)
			path[i].y=y
		length=0.0
		for i in range(1,path.size()):
			length+=path[i].distance_to(path[i-1])
			arc[i]=length
	for i in path.size():
		var f := path[mini(i+1,path.size()-1)]-path[maxi(0,i-1)]
		f.y=0
		tangents.append(f.normalized())
		if i==0: continue
		var bucket := bin_at(path[i].lerp(path[i-1],.5))
		if not bins.has(bucket): bins[bucket]=[]
		bins[bucket].append([id,i-1])
	edges[id]={"id":id,"a":a,"b":b,"path":path,"arc":arc,"dir":tangents,"length":length,
		"w":width,"kind":stone,"gate":gate}
	links[a].append([b,id,length])
	links[b].append([a,id,length])

static func sample(e: Dictionary, s: float, offset:=0.0) -> Vector3:
	s=clampf(s,0,e.length)
	var a: PackedFloat64Array=e.arc
	var i := clampi(a.bsearch(s),1,a.size()-1)
	var t := (s-a[i-1])/(a[i]-a[i-1])
	var p: Vector3 = e.path[i-1].lerp(e.path[i],t)
	if offset!=0:
		var dir: Vector3 = e.dir[i-1].lerp(e.dir[i],t)
		p+=dir.cross(Vector3.UP).normalized()*offset
	return p

func nearest(p: Vector3,allowed:=[]) -> Dictionary:
	var base := bin_at(p)
	var best := {"distance":INF}
	for x in range(base.x-1,base.x+2):
		for y in range(base.y-1,base.y+2):
			for entry in bins.get(Vector2i(x,y),[]):
				if not allowed.is_empty() and entry[0] not in allowed: continue
				var e: Dictionary=edges[entry[0]]
				var i: int=entry[1]
				var a: Vector3=e.path[i]
				var ab: Vector3=e.path[i+1]-a
				var t := clampf((p-a).dot(ab)/ab.length_squared(),0,1)
				var q := a+t*ab
				var d := q.distance_to(p)
				if d<best.distance:
					best={"edge":e.id,"distance":d,"point":q,"s":lerpf(e.arc[i],e.arc[i+1],t)}
	return best

func combine(names: Array,first: String) -> Dictionary:
	var starts := [0.0]
	var nodes := [first]
	var reverse := []
	var total:=0.0
	for key in names:
		var e: Dictionary=edges[key]
		var rev: bool=nodes[-1]==e.b
		assert(nodes[-1]==e.a or rev)
		reverse.append(rev)
		nodes.append(e.a if rev else e.b)
		total+=e.length
		starts.append(total)
	return {"names":names,"nodes":nodes,"rev":reverse,"at":starts,"length":total}

func along(plan: Dictionary, s: float, offset:=0.0) -> Vector3:
	if plan.names.is_empty(): return SITE[plan.nodes[0]]
	s=clampf(s,0,plan.length)
	var i := clampi(plan.at.bsearch(s)-1,0,plan.names.size()-1)
	var e: Dictionary=edges[plan.names[i]]
	var t: float=s-plan.at[i]
	return sample(e,e.length-t if plan.rev[i] else t,-offset if plan.rev[i] else offset)

func shortest(start: String,end: String) -> Dictionary:
	var live := {start:0.0}
	var tips := {start:[]}
	var seen := {}
	while not live.is_empty():
		var node: String=live.keys()[0]
		for k in live:
			if live[k]<live[node]: node=k
		if node==end: return combine(tips[node],start)
		var d: float=live[node]
		live.erase(node)
		seen[node]=true
		for l in links[node]:
			if seen.has(l[0]): continue
			if d+l[2]<live.get(l[0],INF):
				live[l[0]]=d+l[2]
				tips[l[0]]=tips[node]+[l[1]]
	return {}

func guide(p: Vector3,end: String) -> Dictionary:
	# 从路中间可以往任意一端回接，避免强制先走完原路线。
	var near := nearest(p)
	if not near.has("edge"): return {}
	var e: Dictionary=edges[near.edge]
	var left := shortest(e.a,end)
	var right := shortest(e.b,end)
	var go_left: bool=near.s+left.length<e.length-near.s+right.length
	var path := left if go_left else right
	var names: Array=path.names.duplicate()
	names.push_front(e.id)
	var result := combine(names,e.b if go_left else e.a)
	result["s"]=e.length-near.s if go_left else near.s
	return result

func seam(id: String) -> Dictionary:
	var q: Array=SEAMS[id]
	var floor_row := []
	var outline := []
	for i in CUTS:
		floor_row.append(q[0]+q[2]*i)
	for h in ARCH:
		outline.append(q[0]+q[2]*h.x+Vector3.UP*h.y)
	return {"id":id,"position":q[0],"out":q[1],"material":"deep_slate_01","normal":Vector3.UP,
		"floor":floor_row,"arch":outline,"stop":q[0]-q[1]*10.0}
