extends RefCounted
## 路线只给转向目标。任何路程结算都必须另取物理步的实际落脚。
const A=preload("res://districts/glass_deep/24_fanwood/24_atlas.gd")
const Geo=preload("res://districts/glass_deep/24_fanwood/24_strata.gd")
const Meter=preload("24_route_meter.gd")
const SPAWN:=Vector3(4096,-228,0)
const CROSS:=Vector3(4076,-228,-126)
const GATES:={
	"D23_24":[Vector3(2048,-264,416),Vector3.LEFT],
	"D24_25":[Vector3(6144,-300,160),Vector3.RIGHT],
	"D19_24":[Vector3(3808,-300,-2048),Vector3.FORWARD],
	"D24_29":[Vector3(3808,-312,2048),Vector3.BACK]
}
const PATHS:={
	"D23_24":["home","dew","lip","lift","lee","mill","w1","w2","w3","D23_24"],
	"D24_25":["home","dew","lip","e1","e2","e3","D24_25"],
	"D19_24":["home","fork","low","under","n1","n2","n3","D19_24"],
	"D24_29":["home","s1","s2","s3","D24_29"]
}

static func points(land:Geo,road:Dictionary) -> PackedVector3Array:
	var pts:=land.polyline(road.a,road.b,true)
	if GATES.has(road.b):
		var last:=pts.find(A.end_of_trip(road.b))
		if last<1: return PackedVector3Array()
		pts.resize(last+1)
	return pts

static func usable(road:Dictionary) -> float:
	return road.length-(10.0 if GATES.has(road.b) else 0.0)

static func check_geometry(land:Geo) -> bool:
	if A.START!=SPAWN or land.trouble.size()!=0 or A.GATES.size()!=4: return false
	var used:Dictionary={}
	var unique:=0.
	var joined:=0.
	for g:String in PATHS:
		if not A.GATES.has(g) or A.at(g)!=GATES[g][0] or A.GATES[g][1]!=GATES[g][1]: return false
		var path:Array=PATHS[g]
		if path.front()!="home" or path.back()!=g: return false
		var expected:=SPAWN
		var length:=0.
		var bed:=0.
		for i in path.size()-1:
			var a:String=path[i]
			var b:String=path[i+1]
			var id:=land.link_id(a,b)
			if id<0 or id!=land.link_id(b,a): return false
			var road:Dictionary=land.roads[id]
			var pts:=points(land,road)
			if pts.size()<2: return false
			if a!=road.a: pts.reverse()
			if pts[0]!=expected: return false
			for j in pts.size():
				if not A.owns(pts[j]) or absf(land.height(pts[j])-pts[j].y)>.002: return false
				if j>0: length+=pts[j].distance_to(pts[j-1])
			expected=pts[-1]
			bed+=usable(road)
			if not used.has(id):
				used[id]=true
				unique+=usable(road)
		if expected!=GATES[g][0]-GATES[g][1]*10.: return false
		joined+=bed
		print("几何路径  ",g,"  "," → ".join(path),"  本侧止步 ",expected,
			"  单向含平台 %.3f 米  单向路床 %.3f 米"%[length,bed])
	var levels:=land.levels(CROSS)
	if levels.size()!=2 or levels[1]-levels[0]<10.: return false
	print("几何分层  XZ (4076,-126)  下 %.6f  上 %.6f  层差 %.6f 米"%[levels[0],levels[1],levels[1]-levels[0]])
	print("几何汇总  全网 %d 段 %.3f 米  选路 %d 段  共用扣除 %.3f 米  四口末段扣除 40 米  选路唯一可走路床上限 %.3f 米"%
		[land.roads.size(),land.total,used.size(),joined-unique,unique])
	return used.size()==24 and unique>=6000. and joined>unique

static func check_meter() -> bool:
	# 仅合成计数器反例，与试玩实例和实测账本隔离。
	var test:=Meter.new()
	for pass_id in 3:
		test.begin(7,0,Vector3.ZERO,Vector3.RIGHT*3.,pass_id!=1,4.,2.25)
		for j in 24:
			var x:=j*.125 if pass_id!=1 else 3.-j*.125
			test.step(Vector3.RIGHT*x,Vector3.RIGHT*(x+(.125 if pass_id!=1 else -.125)))
		test.close()
	if test.tally().get(7)!=Vector4i(4,4,4,4) or test.raw_cells!=12: return false
	for offset in [Vector3.UP*14.,Vector3.BACK*4.,Vector3.UP*.2]:
		test.begin(8,0,Vector3.ZERO,Vector3.RIGHT, true,4.,1.)
		for j in 8: test.step(offset+Vector3.RIGHT*j*.125,offset+Vector3.RIGHT*(j+1)*.125)
		test.close()
	test.begin(9,0,Vector3.ZERO,Vector3.RIGHT,true,4.,1.)
	test.step(Vector3.ZERO,Vector3.RIGHT*.125)
	test.step(Vector3.RIGHT*.375,Vector3.RIGHT*.5)
	test.step(Vector3.RIGHT*.5,Vector3.RIGHT)
	test.close()
	if test.cells.size()!=4 or test.tally().size()!=1: return false
	print("计数器反例  合成三次各 2.25 米，正逆重复并集 2 米  末段截断、跨层、离路、断步和跳点均未多计  不入实走账")
	return true
