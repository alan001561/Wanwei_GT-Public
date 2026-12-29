extends RefCounted

const T=preload("res://districts/glass_deep/39_bronzespring/39_topology.gd")
const K=preload("res://districts/glass_deep/39_bronzespring/39_kitchen.gd")
const JADE:=Color("5ea997")
const INK:=Color("102a2e")
const GOLD:=Color("f3b95e")
const PAPER:=Color("f9ebcc")
const SOFT:=Color("b0cfc1")
var ui
var level:=2
var pan:=Vector2.ZERO
var focus:=Vector2.ZERO
var area:Rect2
var ratio:=1.
var offsets:Array[Rect2]=[]
var labels:=0
var pins:=0
var touch:Dictionary={}
var drag:=false
var _last_pinch:=0.
var _angle:=.0
var rects:Array[Rect2]=[]
var trails:Dictionary={}
var _last_name:=""

func _init(host) -> void:
	ui=host

func begin(p:Vector3) -> void:
	focus=T.xz(p)
	pan=Vector2.ZERO
	touch.clear()
	drag=false
	_last_pinch=0.
	level=3 if p.distance_to(T.BASE)<62. else 1

func zoom(direction:int) -> void:
	level=clampi(level+direction,0,4)

func _at(p:Vector3) -> Vector2:
	return area.get_center()+(T.xz(p)-focus-pan)*ratio

func _fit_label(p:Vector2,caption:String,colour:Color,sz:int,priority:=false) -> void:
	var width:float=ui.face.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x
	for offset in [Vector2(12,7),Vector2(12,-23),Vector2(-width-12,9),Vector2(-width*.5,sz+14),Vector2(-width-12,-22)]:
		var pos:Vector2=p+offset
		var region:=Rect2(pos+Vector2(-4,-sz-2),Vector2(width+9,sz+9))
		if not area.encloses(region):continue
		var collides:=false
		for taken in offsets:
			if region.intersects(taken):collides=true
		if not collides or (priority and offset==Vector2(12,7)):
			offsets.append(region)
			ui.ink(pos,caption,sz,colour,false,3)
			labels+=1
			return

func _landscape(part) -> void:
	# 由实际路边和地块轮廓投影。不同层级另绘水池、脚印和可达门槛。
	for line in part.topology.links:
		var path:=PackedVector2Array()
		var a:=PackedVector2Array()
		var b:=PackedVector2Array()
		var rock:=PackedVector2Array()
		for sc in line.sections:
			path.append(_at(sc.p))
			a.append(_at(sc.a))
			b.append(_at(sc.b))
			rock.append(_at(sc.a-sc.r*2.788))
		var wide:=maxf(1.9,ratio*11.6)
		if path.size()>=2:
			ui.draw_polyline(path,Color("294847"),wide+maxf(6.,ratio*7.),true)
			ui.draw_polyline(path,Color("6a7362") if line.style!="bridge" else Color("958661"),wide,true)
			ui.draw_polyline(path,Color("e2c38a") if line.style!="under" else JADE,maxf(1.85,ratio*.335),true)
			if level>=2:
				ui.draw_polyline(a,Color("a0a18a"),1.27,true)
				ui.draw_polyline(b,Color("749289"),1.44,true)
				ui.draw_polyline(rock,Color("305353"),1.48,true)
				if line.style in ["stream","rock","court"]:ui.draw_polyline(b,Color("56b1b3"),maxf(1.88,ratio*.45),true)
	for id in part.topology.pads:
		var deck:Dictionary=part.topology.pads[id]
		var at:=_at(deck.p)
		var half:Vector2=deck.half*ratio
		var border:=PackedVector2Array()
		for j in 33:
			var a:=TAU*j/32.
			var t:=Vector2(cos(a),sin(a))
			var r:=Vector2(signf(t.x)*pow(absf(t.x),.42),signf(t.y)*pow(absf(t.y),.42))
			border.append(at+r*half)
		ui.draw_colored_polygon(border,Color("385657"))
		ui.draw_polyline(border,Color("648378"),1.65,true)
		if level>=2:
			for j in 3:
				var offset:float=j*5.682
				var start:=at+Vector2(-half.x+offset,-half.y+offset)
				var end:=at+Vector2(half.x-offset,half.y-offset)
				ui.draw_dashed_line(Vector2(at.x,start.y),Vector2(at.x,end.y),Color("718674"),1.,7.)
				ui.draw_dashed_line(Vector2(start.x,at.y),Vector2(end.x,at.y),Color("718674"),1.,7.)
	if level>=2:
		for ding in part.palace.dings:
			var center:=_at(ding.p)
			var radius:float=ding.radius*ratio
			ui.draw_circle(center,radius,Color("437e7a"),true,-1.,true)
			ui.draw_arc(center,radius,0.,TAU,44,Color("b6985f"),1.83,true)
			ui.draw_arc(center,radius*.67,0.,TAU,36,Color("e2b568"),2.54,true)
			for j in 3:
				ui.draw_circle(center+Vector2.UP.rotated(j*TAU/3.)*radius*.497,maxf(1.14,radius*.091),Color("daab68"))
		for hall in part.palace.halls:
			var center:=_at(hall.p)
			var vertices:=PackedVector2Array()
			for off in [Vector2(-2.21,4.2),Vector2(-6.2,4.2),Vector2(-6.2,-4.2),Vector2(6.2,-4.2),Vector2(6.2,4.2),Vector2(2.21,4.2)]:
				vertices.append(center+off*ratio)
			ui.draw_polyline(vertices,PAPER,maxf(1.774,ratio*.346),true)
			ui.draw_circle(_at(hall.bath),maxf(1.,ratio*1.78),JADE)
			ui.draw_line(_at(hall.door)+Vector2(-1.7,0)*ratio,_at(hall.door)+Vector2(1.7,0)*ratio,GOLD,2.,true)
	if level>=3:
		for solid in part.topology.obstacles:
			var p:=_at(solid.at)
			if not area.has_point(p):continue
			if solid.size.x>3.46:continue
			var rr:float=solid.size.x*ratio*.5
			ui.draw_arc(p,maxf(rr,1.6),0.,TAU,14,Color("97b3a0"),1.23,true)

func draw(part,walk,guide,size:Vector2) -> void:
	area=Rect2(Vector2(54,101),size-Vector2(108,189))
	offsets.clear()
	labels=0
	pins=0
	if level==0:
		focus=T.xz(T.BASE)+Vector2(0,648)
	elif level==1:focus=T.xz(T.BASE)
	else:focus=T.xz(walk.position)
	ratio=minf(area.size.x/[4592.,1406.,451.,96.,45.][level],area.size.y/[3159.,1200.,359.,75.,38.][level])
	ui.draw_rect(Rect2(Vector2.ZERO,size),INK)
	for j in range(7):
		var points:=PackedVector2Array()
		for i in 91:
			var a:=TAU*i/90.
			points.append(area.get_center()+Vector2(cos(a),sin(a))*Vector2(171+j*103,92+j*72)*(1.+.12*sin(a*4.76+j*.192)))
		ui.draw_polyline(points,Color("204044"),1.25,true)
	_landscape(part)
	var waypoints:Array[Vector3]=guide.zoom_to_route()
	if not waypoints.is_empty():
		var route:=PackedVector2Array([_at(walk.position)])
		for p in waypoints:route.append(_at(p))
		if route.size()>1:ui.draw_polyline(route,Color("f6ae54"),3.88,true)
	var here:=_at(walk.position)
	var active:String=part.kitchen.wanted()
	offsets.append(Rect2(here-Vector2(21,19),Vector2(42,38)))
	for round_idx in 3:
		for pin in part.topology.map_pins:
			var priority:bool=pin.id==active
			var objective:bool=pin.kind in ["gate","hall","view","return"]
			if round_idx!=(0 if priority else (1 if objective else 2)):continue
			if level==0 and not (pin.kind in ["gate","return"]):continue
			if level==1 and not objective and not priority:continue
			if level==2 and pin.kind=="story":continue
			if level<3 and pin.id.begins_with("cook") and not priority:continue
			var p:=_at(pin.p)
			if not area.has_point(p):continue
			var tint:=GOLD if priority else (SOFT if pin.kind=="story" else PAPER)
			var radius:=6.9 if priority else 4.71
			if pin.kind in ["bath","hall","view","gate"]:
				var pts:=PackedVector2Array()
				for q in 4:pts.append(p+Vector2.UP.rotated(q*PI*.5)*(radius+2.338))
				ui.draw_colored_polygon(pts,tint)
			else:
				ui.draw_circle(p,radius,tint,true,-1.,true)
			if priority:ui.draw_arc(p,radius+4.1,0.,TAU,28,tint,1.93,true)
			if pin.id.begins_with("cook") and int(part.kitchen.state.flavors)&(1<<int(pin.id.trim_prefix("cook"))):ui.draw_circle(p,2.837,INK)
			pins+=1
			_fit_label(p,pin.name,tint,22 if priority else (20 if objective else 18),priority)
	var arrow:=PackedVector2Array()
	for q in [Vector2(0,-17),Vector2(10,11),Vector2(0,6),Vector2(-10,11)]:
		arrow.append(here+q.rotated(-walk.yaw))
	ui.draw_circle(here,19.,INK,true,-1.,true)
	ui.draw_colored_polygon(arrow,Color("85ead0"))
	# 指北、比例尺与缩放档位固定在地图边角，不覆盖主视线。
	ui.draw_rect(Rect2(0,0,size.x,89),INK)
	ui.draw_rect(Rect2(0,size.y-82,size.x,82),INK)
	ui.ink(Vector2(52,57),"北庭 · 引泉图",35,PAPER,true)
	ui.ink(Vector2(321,55),["三路全览","九鼎分布","院落与街巷","门槛与灶台","席边细看"][level],21,SOFT)
	ui.ink(Vector2(size.x-438.,54),"滚轮缩放  ·  拖动平移",20,SOFT)
	ui.ink(Vector2(size.x-123.,56),"关闭",23,PAPER)
	var coords:=Vector2(size.x-118.,169.)
	ui.draw_line(coords+Vector2(0,24),coords+Vector2(0,-17),GOLD,2.2,true)
	ui.draw_colored_polygon(PackedVector2Array([coords+Vector2(0,-21),coords+Vector2(-6,-6),coords+Vector2(6,-6)]),GOLD)
	ui.ink(coords+Vector2(-10,-30),"北",21,PAPER)
	var measure:float=[500.,100.,50.,10.,5.][level]
	var lower:=Vector2(54.,size.y-43.)
	ui.draw_line(lower,lower+Vector2(measure*ratio,0),PAPER,2.)
	for x in [0.,measure*ratio]:ui.draw_line(lower+Vector2(x,-6.),lower+Vector2(x,6.),PAPER,2.)
	ui.ink(lower+Vector2(measure*ratio+13.,6.),"%d 米"%int(measure),19,PAPER)
	ui.ink(Vector2(size.x*.39,size.y-37.),"◆  汤院与路口     ●  灶与物件     ▲  你的位置",19,SOFT)
	for i in 2:
		ui.mark_button(Rect2(size.x-166+i*65,size.y-73,54,52),"−" if i==0 else "＋","out" if i==0 else "in",false)
	ui.hits.append([Rect2(size.x-153,12,128,64),"cancel"])

func drag_event(event:InputEvent) -> bool:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		drag=event.pressed and area.has_point(event.position)
		return drag
	if event is InputEventMouseMotion and drag:
		pan-=event.relative/ratio
		return true
	if event is InputEventScreenTouch:
		if not event.pressed:touch.erase(event.index)
		elif area.has_point(event.position):touch[event.index]=event.position
		_last_pinch=0.
		return touch.has(event.index)
	if event is InputEventScreenDrag and touch.has(event.index):
		touch[event.index]=event.position
		if touch.size()==1:pan-=event.relative/ratio
		elif touch.size()==2:
			var a:Array=touch.values()
			var d:float=a[0].distance_to(a[1])
			if _last_pinch<=0.:_last_pinch=d
			if absf(d-_last_pinch)>73.:
				zoom(1 if d>_last_pinch else -1)
				_last_pinch=d
		return true
	return false
