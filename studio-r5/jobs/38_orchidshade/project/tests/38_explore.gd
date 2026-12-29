extends SceneTree

## 在正式交互点四周找能站人的位置。寻路只产生摇杆目标，不改玩家坐标或果笺。
const Main=preload("res://demo/38_guest.tscn")
const Controller=preload("38_walk.gd")
const Harvest=preload("res://districts/glass_deep/38_orchidshade/38_harvest.gd")
const Land=preload("res://districts/glass_deep/38_orchidshade/38_land.gd")
const O:=Land.ORIGIN
const NS:=Harvest.NS
const GRID:=.4
var a:=AStarGrid2D.new()
var g
var z
var nav
var failures:=[]
var interactive:=[]
var taps:=0

func _initialize():
	call_deferred("_go")

func cell(p:Vector3) -> Vector2i:
	return Vector2i(roundi(p.x/GRID),roundi(p.z/GRID))

func spot(k:Vector2i) -> Vector3:
	return Vector3(k.x*GRID,0,k.y*GRID)

func _prepare():
	a.region=Rect2i(-98,-99,197,184)
	a.cell_size=Vector2(GRID,GRID)
	a.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	a.default_compute_heuristic=AStarGrid2D.HEURISTIC_OCTILE
	a.default_estimate_heuristic=AStarGrid2D.HEURISTIC_OCTILE
	a.update()
	for j in range(a.region.position.y,a.region.end.y):
		for i in range(a.region.position.x,a.region.end.x):
			var k:=Vector2i(i,j)
			var p:=spot(k)
			var blocked:bool=z.land.solid(p,.522) or z.land.at(p)!=0.
			if p.z< -30 and absf(p.x)>12.:
				blocked=true
			if absf(p.x-Land.RACK.x)<1.38 and absf(p.z-Land.RACK.z)<6.94:
				blocked=true
			if blocked:
				a.set_point_solid(k,true)

func _arc(p:Vector3,q:Vector3) -> bool:
	var n:=ceili(p.distance_to(q)/.102)
	for i in range(1,n+1):
		if a.is_point_solid(cell(p.lerp(q,float(i)/n))):
			return false
	return true

func _find(key:String) -> Array:
	var point:={}
	for item in z.points:
		if item.id==NS+key:
			point=item
			break
	if point.is_empty():
		return []
	var base:=cell(point.position-O)
	var start:=cell(g.foot-O)
	var best:=[]
	var best_score:=INF
	for j in range(-5,6):
		for i in range(-5,6):
			var dest:=base+Vector2i(i,j)
			if a.is_point_solid(dest):
				continue
			var p:=spot(dest)+O
			if z.target(p).get("id","")!=point.id or (p+Vector3.UP*1.21).distance_to(point.position)>point.reach-.097:
				continue
			var path:=a.get_id_path(start,dest)
			if path.is_empty():
				continue
			var score:float=path.size()+p.distance_to(point.position)*2.
			if score<best_score:
				best=path
				best_score=score
	if best.is_empty():
		return []
	var route:=[]
	var j:=0
	while j<best.size()-1:
		var i:=best.size()-1
		while i>j+1 and not _arc(spot(best[j]),spot(best[i])):
			i-=1
		route.append(spot(best[i]))
		j=i
	if route.is_empty():
		route.append(spot(best[-1]))
	return route

func _log(pass_case:bool,name:String,extra:String=""):
	print("通过  " if pass_case else "失败  ",name,"　",extra)
	if not pass_case:
		failures.append(name)

func _touch():
	var rect:Rect2
	for zone in g.hud.hits:
		if zone[1]==KEY_E:
			rect=zone[0]
			break
	if not rect.has_area():
		return false
	var press:=InputEventScreenTouch.new()
	press.index=1
	press.position=rect.get_center()
	press.pressed=true
	root.push_input(press,true)
	press.pressed=false
	root.push_input(press,true)
	taps+=1
	return true

func _go():
	g=Main.instantiate()
	g.test_mode=true
	root.add_child(g)
	z=g.zone
	nav=Controller.new(g,root)
	await physics_frame
	_prepare()
	print("花阴百果园　四铺、尝鲜与十二封手书　",Engine.get_version_info().string)
	var texts:=["note00","note01","persimmon","plum","note10","note05","nectar","citron","note11","feast","garnet","note06","seeds","apricot","note04","tea","calendar","calendar","note03","damson","note02","note07","note09","springwell"]
	for key in texts:
		var path:=_find(key)
		if path.is_empty():
			_log(false,key,"找不到可达站位")
			continue
		if not nav.leg(key,path):
			_log(false,key,nav.fail)
			break
		var before:Dictionary=z.snapshot()
		g.refresh(false)
		var observed:String=g.hand.get("id","")
		g.hud.queue_redraw()
		await process_frame
		await process_frame
		var tapped:bool=false
		if key in ["note01","damson","seeds"]:
			tapped=_touch()
		if not tapped:
			nav.tap(KEY_E)
		nav.wait(.29)
		_log(observed==NS+key and before!=z.snapshot(),key,"%s　%s"%[g.foot-O,"触屏按下" if tapped else "交互键"])
		interactive.append(observed)
	if nav.fail=="":
		var legs:=[Vector3(0,0,-36.38),Vector3(-35.,0,-36.38),Vector3(-37.56,0,-36.38),Vector3(-37.42,0,-32.),Vector3(-12.21,4.65,-32.)]
		var ok:bool=nav.leg("望桥木楔",legs)
		var target:String=g.hand.get("id","")
		nav.tap(KEY_E)
		nav.wait(.27)
		_log(ok and target==NS+"note08","桥面手书",target)
	var data:Dictionary=z.snapshot()
	_log(data.letters.size()==12,"十二处手书","%d / 12"%data.letters.size())
	_log(z.harvest.tried()==6,"六种支线品尝","%d / 6"%z.harvest.tried())
	_log(data.tasted.has(NS+"tea") and data.tasted.has(NS+"nectar") and data.tasted.has(NS+"seeds"),"其余三间铺的实物交互")
	_log(taps==3,"触控命中对应热区","%d / 3"%taps)
	nav.tap(KEY_F5)
	z.harvest=Harvest.new()
	nav.tap(KEY_F9)
	var hidden:=true
	for obj in z.gallery.specimens.values():
		hidden=hidden and not obj.visible
	_log(hidden and data==z.snapshot() and data.phase==0 and data.picked.is_empty(),"无主线门槛，六果和手书独立回读")
	print("巡园实走 %.2f 米，方向轴事件 %d　失败 %d"%[nav.distance,nav.move_events,failures.size()])
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures.is_empty() else 1)
