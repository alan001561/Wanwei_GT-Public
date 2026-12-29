extends RefCounted

const T=preload("res://districts/glass_deep/39_bronzespring/39_topology.gd")
var area
var route:Array[Vector3]=[]
var current:=0
var route_label:=""
var goal:=""
var has_target:=false
var target:Vector3=T.BASE
var caption:=""
var distance:=0.
var remaining:=0.
var angle:=.0
var showing:=true
var exploring:=false
var _previous:=""
var _hub_pass:Array[Vector3]=[]
var _hub_index:=0
var _graph:=AStar3D.new()
var _posts:Array[Vector3]=[]
var _shapes:Array=[]
var _from:Vector3
var _was_inside:=false
var _planned:=false
var _last_fix:=Vector3.INF

func _init(part) -> void:
	area=part
	_build_graph()

func reverse_from(id:String) -> void:
	route=area.topology.gate_path(id)
	route.reverse()
	current=0
	route_label="循灯返程"
	showing=true
	exploring=true

func stop() -> void:
	route.clear()
	current=0
	route_label=""
	exploring=false
	_previous=""
	_hub_pass.clear()
	_hub_index=0

func _in_square(point:Vector3) -> bool:
	var d:=point-T.BASE
	return absf(d.x)<25.62 and d.z> -45.62 and d.z<15.62 and absf(d.y)<.075

func _stance(id:String) -> Vector3:
	# 交互中心用于判定声场和手距，指针须落在可站的地面一侧。
	if id.begins_with("cook"):
		var i:=id.trim_prefix("cook").to_int()
		var p:Vector3=T.COOKS[i]
		var side:=signf(p.x)
		if i==0:return T.BASE+p+Vector3(1.52,0,.47)
		if i==8:return T.BASE+p+Vector3(1.36,0,.09)
		if i>=3 and i<=5:return T.BASE+p+Vector3(.0,0,-1.36)
		return T.BASE+p+Vector3(side*1.39,0,.0)
	var target_pos:Vector3=area.palace.options[id].position
	if id in ["mix","flow"]:target_pos.z+=.381
	if id=="shelf":target_pos.z+=.37
	if id=="seat":target_pos.z+=.42
	return target_pos

func _build_graph() -> void:
	# 前庭是单块平坪。从实际圆柱、转角木墙和炉凳复制投影，保留转弯和摇杆停步余量。
	for body in area.topology.obstacles:
		var offset:Vector3=body.at-T.BASE
		if absf(offset.x)>30. or offset.z< -50. or offset.z>20.:continue
		if offset.y>1.77 or offset.y+body.size.y<.055:continue
		var half:Vector2=T.xz(body.size)*.5
		_shapes.append([T.xz(body.at),half,body.turn,body.round])
	var corners:=[Vector2(-5.4,-7.27),Vector2(-8.25,-8.76),Vector2(-14.95,-8.79),Vector2(-15.,-19.),Vector2(-15.,-28.),Vector2(-15.,-36.47),Vector2(-8.,-39.15),Vector2(0,-39.5),Vector2(8.,-39.15),Vector2(15.,-36.47),Vector2(15.,-28.),Vector2(15.,-19.),Vector2(14.2,-8.2),Vector2(8.6,-8.4),Vector2(8.9,-4.),Vector2(4.25,-4.72),Vector2(.0,-4.5),Vector2(-4.12,-4.78),Vector2(-6.63,-1.43),Vector2(-16.1,-4.73),Vector2(-16.1,2.61),Vector2(-6.75,2.54),Vector2(0.,2.32),Vector2(8.15,2.6),Vector2(15.5,.0),Vector2(15.5,-23.),Vector2(-16.12,-23.)]
	for q in corners:
		var p:Vector3=T.BASE+Vector3(q.x,0,q.y)
		if not area.topology.can_step(p,.46):continue
		_graph.add_point(_posts.size(),p)
		for j in _posts.size():
			if p.distance_to(_posts[j])<14. and _path_clear(p,_posts[j]):
				_graph.connect_points(j,_posts.size())
		_posts.append(p)

func _path_clear(a:Vector3,b:Vector3,margin:=.49) -> bool:
	var from:=T.xz(a)
	var end:=T.xz(b)
	if not _in_square(a) or not _in_square(b):return false
	for body in _shapes:
		var origin:Vector2=body[0]
		var extent:Vector2=body[1]+Vector2.ONE*margin
		var u:Vector2=(from-origin).rotated(body[2])
		var v:Vector2=(end-origin).rotated(body[2])
		if minf(u.x,v.x)>extent.x or maxf(u.x,v.x)< -extent.x or minf(u.y,v.y)>extent.y or maxf(u.y,v.y)< -extent.y:continue
		if body[3]:
			var near:=Geometry2D.get_closest_point_to_segment(Vector2.ZERO,u/extent,v/extent)
			if near.length_squared()<1.:return false
		else:
			var box:=AABB(Vector3(-extent.x,-1.,-extent.y),Vector3(2.*extent.x,2.,2.*extent.y))
			if box.intersects_segment(Vector3(u.x,0,u.y),Vector3(v.x,0,v.y))!=null:return false
	return true

func _route_around_pool(p:Vector3,to:Vector3) -> void:
	_hub_pass.clear()
	_hub_index=0
	_from=p
	_last_fix=p
	_planned=false
	if not _in_square(p):return
	if _path_clear(p,to):
		_planned=true
		return
	var first:=_posts.size()
	var last:=first+1
	_graph.add_point(first,p)
	_graph.add_point(last,to)
	for j in _posts.size():
		if _path_clear(_posts[j],to):_graph.connect_points(last,j)
	# 贴近摆件起步时，以实际行走半径再尝试一次脱离。
	for margin in [.49,.345]:
		for j in _posts.size():
			if _path_clear(p,_posts[j],margin):_graph.connect_points(first,j)
		if _graph.get_point_connections(first).size()>0:break
	var way:=_graph.get_point_path(first,last)
	for j in range(1,way.size()-1):_hub_pass.append(way[j])
	_planned=way.size()>=2
	_graph.remove_point(last)
	_graph.remove_point(first)

func _next_turn(p:Vector3,finish:Vector3) -> void:
	var inside:=_in_square(p)
	var redirect:=goal!=_previous or inside!=_was_inside
	if not redirect and inside and _last_fix.distance_to(p)>.72:
		var end:Vector3=_hub_pass[_hub_index] if _hub_index<_hub_pass.size() else finish
		var closest:=Geometry3D.get_closest_point_to_segment(p,_from,end)
		redirect=not _planned or p.distance_to(closest)>.64
	if redirect:
		_route_around_pool(p,finish)
		_previous=goal
		_was_inside=inside
	while _hub_index<_hub_pass.size() and _hub_pass[_hub_index].distance_to(p)<.481:
		var next:Vector3=finish if _hub_index+1>=_hub_pass.size() else _hub_pass[_hub_index+1]
		if not _path_clear(p,next,.387) and p.distance_to(_hub_pass[_hub_index])>.09:break
		_from=p
		_hub_index+=1
	target=finish
	remaining=p.distance_to(finish)
	if _hub_index<_hub_pass.size():
		target=_hub_pass[_hub_index]
		caption="绕池 · "+caption
		remaining=p.distance_to(target)+_hub_pass.back().distance_to(finish)
		for j in range(_hub_index+1,_hub_pass.size()):remaining+=_hub_pass[j-1].distance_to(_hub_pass[j])

func refresh(p:Vector3,yaw:float) -> void:
	if route.size()>0:
		while current<route.size() and route[current].distance_to(p)<3.1:current+=1
		if current>=route.size():stop()
	if route.size()>0:
		target=route[current]
		caption=route_label
		goal="return"
		remaining=p.distance_to(target)
		for j in range(current+1,route.size()):remaining+=route[j-1].distance_to(route[j])
	else:
		goal=area.kitchen.wanted()
		var spot:Dictionary=area.palace.options[goal]
		caption=spot.name
		_next_turn(p,_stance(goal))
	var v:Vector3=(target-p).rotated(Vector3.UP,-yaw)
	distance=v.length()
	angle=atan2(v.x,-v.z)
	var reached:=false
	if route.is_empty():
		var spot:Dictionary=area.palace.options[goal]
		reached=area.palace.nearest(p)==goal and p.distance_to(spot.position)<spot.radius-.137
	has_target=showing and not reached

func zoom_to_route() -> Array[Vector3]:
	var result:Array[Vector3]=[]
	if route.is_empty():
		if showing and has_target and _planned:
			for j in range(_hub_index,_hub_pass.size()):result.append(_hub_pass[j])
			result.append(_stance(goal))
		return result
	for k in range(current,route.size()):result.append(route[k])
	return result
