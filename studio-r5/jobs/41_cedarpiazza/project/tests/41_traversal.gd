extends RefCounted
const R = preload("41_routes.gd")
const Geo = preload("res://districts/glass_deep/41_cedarpiazza/41_ground.gd")
var game
var scene
var player
var driver
var links:={}
var walked:={}
var directions:={}
var samples:=0
var checks:=0
var travel:=0.0
var unique_m:=0.0
var intersections:=[]
var legs:=[]
var trace:=PackedStringArray(["区段,岛内X,岛内Y,岛内Z,本段累计米,向下物理射线Y"])
var faults: Array[String]=[]
var start:=Vector3.ZERO
var start_odo:=0.0
var _path:=""
var _first:=0.0
var closed_loops:=0
var starts_at_spawn:=false

static func _edge(a: Vector2, b: Vector2) -> String:
	var u:=Vector2i(roundi(a.x*1000),roundi(a.y*1000))
	var v:=Vector2i(roundi(b.x*1000),roundi(b.y*1000))
	return "%s∣%s"%[u,v] if u<v else "%s∣%s"%[v,u]

func attach(entry, input) -> void:
	game=entry
	scene=game.city
	player=game.pawn
	driver=input
	for lane in scene.city.paths:
		var xy:=R.path(scene.city.paths[lane])
		for i in range(1,xy.size()):
			links[_edge(xy[i-1],xy[i])]=lane

func check(value: bool, label: String) -> bool:
	checks+=1
	if not value:
		faults.append(label)
		if faults.size()<=10:print("【行走失败】",label)
	return value

func _sample() -> bool:
	var p: Vector3=player.position
	var q: Vector3=p-scene.ORIGIN
	scene.set_focus(p)
	var ray:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.59,p+Vector3.DOWN*.47,1,[player.get_rid()])
	ray.hit_back_faces=true
	var hit: Dictionary=player.get_world_3d().direct_space_state.intersect_ray(ray)
	samples+=1
	var h: float=hit.position.y if not hit.is_empty() else -INF
	var ok:=check(not scene.blocked(p) and absf(scene.floor_height(p)-p.y)<.004 and absf(h-p.y)<.014,
		"%s 采样 %s 实体地面与落脚不吻合，射线 %.4f"%[_path,q,h])
	trace.append("%s,%.4f,%.4f,%.4f,%.4f,%.4f"%[_path,p.x,p.y,p.z,player.step_total-_first,h])
	for key in scene.city.layers:
		var layers: Array=scene.city.layers[key]
		var up:=Geo.vec(layers[0])
		if Vector2(q.x-up.x,q.z-up.z).length()>.01:continue
		var expected:="谷底石路" if absf(q.y-up.y)>4 else ("北水道" if key=="north" else "东水道")
		game.way.last=Vector3.INF
		game.way.locate(q,player.yaw,scene.journey.target())
		check(game.way.street==expected,"桥上桥下导航误选 "+expected)
		intersections.append([_path,expected,snappedf(p.y,.001),snappedf(h,.001)])
	return ok

func _move(q: Vector2) -> bool:
	var dest: Vector3=scene.ORIGIN+Vector3(q.x,0,q.y)
	var base: Vector3=player.position
	var distance:=Vector2(dest.x-base.x,dest.z-base.z).length()
	var pieces:=maxi(1,ceili(distance/15.0))
	for i in range(1,pieces+1):
		var shift: Vector3=base.lerp(dest,float(i)/pieces)-player.position
		shift.y=0
		if shift.length_squared()>.0000001 and not player.step_by(shift,false):
			return check(false,"%s 受阻，岛内 %s，向 %s，%s"%[_path,player.position,q,player.stop_reason])
		if not _sample():return false
	return true

func _leg(label: String, points: Array) -> bool:
	_path=label
	_first=player.step_total
	var begin: Vector3=player.position
	var track:=R.path(points)
	if not check(Vector2(begin.x-scene.ORIGIN.x,begin.z-scene.ORIGIN.z).distance_to(track.front())<.085,label+" 区段起点不连续"):return false
	for j in range(1,track.size()):
		var a: Vector2=track[j-1]
		var b: Vector2=track[j]
		if a==b:continue
		var ident:=_edge(a,b)
		var prev: float=player.step_total
		# 北桥和东桥中跨强制采样，与谷底过桥点同一 XZ。
		for key in scene.city.layers:
			var layer:=Geo.vec(scene.city.layers[key][0])
			var mid:=Vector2(layer.x,layer.z)
			if mid==a or mid==b:continue
			if Geometry2D.get_closest_point_to_segment(mid,a,b).distance_to(mid)<.001:
				if not _move(mid):return false
		if not _move(b):return false
		var measured: float=player.step_total-prev
		if links.has(ident):
			# 只收已完整走过的原路网边。反向与重复经过同一边取较短实测值，市区引道另记。
			if not walked.has(ident):walked[ident]=measured
			else:walked[ident]=minf(measured,walked[ident])
			directions[ident]=int(directions.get(ident,0)) | (1 if a<b else 2)
	var q: Vector3=player.position
	var length: float=player.step_total-_first
	var end_error:=Vector2(q.x-scene.ORIGIN.x,q.z-scene.ORIGIN.z).distance_to(track.back())
	if not check(end_error<.004,label+" 末点偏差"):return false
	legs.append({"name":label,"meters":snappedf(length,.001),"origin":[begin.x,begin.y,begin.z],"end":[q.x,q.y,q.z],"end_error":end_error})
	travel+=length
	print(label,"   实走 %.2f 米，落点 "%length,q)
	return true

func _turnaround(id: String) -> void:
	var gate: Dictionary=scene.city.gates[id]
	var n:=Geo.vec(gate.normal)
	var p: Vector3=player.position
	check(scene.nearest(p)==id and p.distance_to(Geo.vec(gate.stop)+scene.ORIGIN)<.005,"未走到旅途终点 "+id)
	check(not scene.blocked(p) and scene.blocked(p+n*.233),"不能在界内 10 米折返 "+id)
	var line:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*1.6,p+Vector3.UP*1.6+n*3.0,1,[player.get_rid()])
	var hit: Dictionary=player.get_world_3d().direct_space_state.intersect_ray(line)
	check(not hit.is_empty() and hit.collider.name=="41_"+id,"未打到终点实体 "+id)
	driver.press(KEY_E)
	check(scene.journey.visited.has(id) and game.way.cue=="return" and player.position==p and scene.journey.last_event=="back","终点未由输入触发或发生传送 "+id)
	check(game.music.last_action=="turn","终点折返提示没有发声 "+id)
	var way: Vector3=game.way.next-(p-scene.ORIGIN)
	check(way.dot(n)<-1.0 and Vector3.FORWARD.rotated(Vector3.UP,player.yaw).dot(n)<-.998,id+" 终点朝向未转回")
	driver.press(KEY_E)
	check(scene.journey.visited.count(id)==1,"重复记录外口 "+id)

func _loop() -> bool:
	var ok:=check(player.position.distance_to(start)<.004,_path+" 未回到出生点")
	if ok:closed_loops+=1
	return ok

func run() -> bool:
	start=scene.get_node("Spawn").position
	start_odo=player.step_total
	starts_at_spawn=player.position.distance_to(start)<.004
	if not check(starts_at_spawn,"五线未从独立开场开始"):return false
	var paths: Dictionary=scene.city.paths
	var north: Array=R.NORTH+paths.north
	var east: Array=R.EAST+paths.east
	var bottom: Array=R.WEST+paths.valley+R.SOUTH
	var garden: Array=R.NORTH+paths.north.slice(0,10)+paths.orchard+paths.spring.slice(2)+R.rev(paths.east.slice(0,8))+R.rev(R.EAST)
	var spring: Array=R.WEST+paths.valley.slice(0,8)+paths.spring.slice(0,3)+R.rev(paths.orchard)+R.rev(paths.north.slice(0,10))+R.rev(R.NORTH)
	for pair in [["北水道",north,"D36_41"],["东水道",east,"D41_42"]]:
		if not _leg(pair[0]+"去程",pair[1]):return false
		_turnaround(pair[2])
		if not _leg(pair[0]+"回程",R.rev(pair[1])) or not _loop():return false
	if not _leg("谷底由西向南",bottom) or not _loop():return false
	driver.press(KEY_L)
	if not _leg("谷底由南向西",R.rev(bottom)) or not _loop():return false
	if not _leg("桂园接东峡",garden) or not _loop():return false
	driver.press(KEY_L)
	if not _leg("东峡逆行桂园",R.rev(garden)) or not _loop():return false
	if not _leg("泉脉接北涧",spring) or not _loop():return false
	if not _leg("北涧逆行泉脉",R.rev(spring)) or not _loop():return false
	var per_lane:={}
	for id in walked:
		var branch: String=links[id]
		per_lane[branch]=per_lane.get(branch,0.0)+walked[id]
		unique_m+=walked[id]
	for key in per_lane:per_lane[key]=snappedf(per_lane[key],.001)
	print("按无向边去重  ",per_lane)
	print("长线  累计 %.3f 米，去重 %.3f 米，走过 %d/%d 边，连续归位 %d 次，采样 %d 处"%[travel,unique_m,walked.size(),links.size(),closed_loops,samples])
	print("桥上桥下实测  ",intersections)
	print("逐边正逆向均到达 ",directions.values().count(3),"/",links.size())
	check(walked.size()==links.size() and directions.values().count(3)==links.size() and unique_m>=6000 and closed_loops==8,"缺失双向线路或去重里程不足")
	check(intersections.size()>=8 and intersections.any(func(row):return row[2]==-229.0) and intersections.any(func(row):return row[2]==-229.5) and intersections.any(func(row):return row[2]==-259.0) and intersections.any(func(row):return row[2]==-261.0),"上下层未全部实走")
	check(absf(player.step_total-start_odo-travel)<.01,"区段之间发生了未计入的移动")
	check(scene.journey.step==0,"无主线通行被改写")
	return faults.is_empty()
