extends RefCounted
# 能走过碰撞面未必能看通。对每座桥上路全跨和下路交叉前后各 24 米做双向验线。
const Views=preload("41_views.gd")
const LANES=[-3.,-1.5,0.,1.5,3.]
const LEVELS=[.2,1.5,2.8]
var front:=Views.new()
var records:=[]
var rays:=0
var plants:=0
var bank_joint:=[]

func _joint(city) -> void:
	# 从两片实际渲染网格分别采集接界点，不复用装配脚本中的剖面常量。
	var sides:=[]
	for group in city.view.batches:
		if group.asset not in ["road_valley11","road_valley12"] or group.node==null:continue
		var vertices: PackedVector3Array=group.node.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var edge: Array[Vector3]=[]
		for v in vertices:
			var p: Vector3=group.node.transform*v
			if absf(p.z-45.)>.001 or p.x>341.801 or (p.x>341.799 and p.y> -33.04):continue
			if not p in edge:edge.append(p)
		edge.sort()
		sides.append(edge)
	front.check(sides.size()==2 and sides[0].size()==9 and sides[1].size()==9,"东桥谷壁缺失岩层端点")
	if sides.size()!=2 or sides[0].size()!=9 or sides[1].size()!=9:return
	for i in 9:
		var p: Vector3=sides[0][i]
		var diff:=p.distance_to(sides[1][i])
		front.check(diff<.0002 and p.y< -10.0 and p.is_finite(),"东桥谷壁接面错位 "+str(i))
		bank_joint.append([Views.xyz(p),diff])
	print("东桥下两片岩壁  对接点与误差米 ",bank_joint)

func _line(city, nearby: Array, name: String, a: Vector3, b: Vector3, side: float, h: float) -> void:
	var intersections:=front.hits_between(city,a,b,nearby)
	var errors:=[]
	for hit in intersections:
		# 北水道湿桂故事点的叶尖落在脚边。保留命中记录，不把它当作穿出路面的石材。
		var point: Vector3=Vector3(hit.local[0],hit.local[1],hit.local[2])
		if hit.mesh.trim_suffix("_lo")=="bush" and h<=.2 and absf(side)==3. and point.distance_to(Vector3(-41,-.8,-316))<.8:
			plants+=1
		else:errors.append(hit)
	rays+=1
	front.check(errors.is_empty(),"%s 横移 %.1f 米，高 %.1f 米，%s 到 %s 有遮挡 %s"%[name,side,h,a,b,str(errors)])
	records.append([name,side,h,Views.xyz(a-city.ORIGIN),Views.xyz(b-city.ORIGIN),intersections])

func _section(city, key: String, upper: bool, low: bool) -> void:
	var center: Vector3=city.ORIGIN+city.Geo.vec(city.city.layers[key][0 if upper else 1])
	var along:=Vector3.RIGHT if (key=="east")==upper else Vector3.FORWARD
	var across:=Vector3.BACK if along==Vector3.RIGHT else Vector3.RIGHT
	var reach:=((93. if key=="east" else 83.) if upper else 24.)
	var label: String=("低档" if low else "近景")+("·东桥" if key=="east" else "·北桥")+("上" if upper else "下")
	city.set_focus(center)
	var nearby:=front.sight._visible_near(city,center,reach+6.)
	front.check(not nearby.is_empty() and nearby.any(func(row):return row[0].trim_suffix("_lo")=="waterway_"+key),label+" 水道未载入")
	var samples:=rays
	var leaves:=plants
	for side in LANES:
		var lane: Vector3=center+across*side
		# 谷底两侧坡向不同，线段在交点分段，沿脚下实际坡度走。
		var steps: Array=[-reach,reach] if upper else [-reach,0.,reach]
		var feet: Array[Vector3]=[]
		for d in steps:
			var foot: Vector3=lane+along*d
			foot.y=city.floor_height(foot+Vector3.UP*.28)
			front.check(foot.is_finite() and not city.blocked(foot),label+" 视线起止点无法落脚 "+str(foot))
			if not foot.is_finite():return
			feet.append(foot)
		for i in range(1,feet.size()):
			for h in LEVELS:
				var a: Vector3=feet[i-1]+Vector3.UP*h
				var b: Vector3=feet[i]+Vector3.UP*h
				_line(city,nearby,label,a,b,side,h)
				_line(city,nearby,label,b,a,side,h)
	print(label,"  双向视线 ",rays-samples,"  路肩叶尖 ",plants-leaves)
	front.sight.tables.clear()

func survey(game) -> void:
	var city=game.city
	var previous: bool=city.low_detail
	for low in [false,true]:
		city.set_low_detail(low)
		for key in ["north","east"]:
			_section(city,key,true,low)
			_section(city,key,false,low)
		if not low:_joint(city)
	city.set_low_detail(previous)
	city.set_focus(game.pawn.position)
	front.check(rays==360 and front.sight.issues.is_empty(),"桥上桥下双向净空采样不全")
	print("通行带视线 ",rays,"  脚边桂叶 ",plants,"  异常 ",front.issues.size())
