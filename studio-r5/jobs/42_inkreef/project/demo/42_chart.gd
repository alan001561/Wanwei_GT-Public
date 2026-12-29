extends Control

## 潮图。路线、门洞、桥上桥下及潮池轮廓取自实际岛内布局。缩放基于米。
const L=preload("res://districts/glass_deep/42_inkreef/42_layout.gd")
const INK:=Color("0a2732")
const PAPER:=Color("f9eed0")
const MICA:=Color("f9c278")
const JADE:=Color("216060")
const COLD:=Color("206b82")
const RED:=Color("a8462b")
var guest
var font42:Font
var zoom:=2.6
var center:=Vector2.ZERO
var pick:=""
var pin:=""
var focus_list:=[]
var pointers:Dictionary={}
var moving:=false
var pressed_at:=Vector2.INF
var axes:=Vector2.ZERO
var cards:=[]
var boxes:=[]
var traces:Dictionary={}
var returning:Dictionary={}
var roads_by_block:Dictionary={}
var road_title:=""
var last:=Vector3.INF
var last_gate:=""
var plan:Dictionary={}
var basin_lines:=[]
var itinerary:=PackedVector3Array()
var segments:Dictionary={}
var spacing:=0.

func _ready() -> void:
	visible=false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	focus_mode=Control.FOCUS_ALL
	font42=guest.hud.font42
	var data:L=guest.district.layout
	for k in data.places:
		if data.places[k].kind in ["spawn","return","room","terminal","lookout","harvest","window","story"]: focus_list.append(k)
	for road in data.roads:
		var points:=PackedVector2Array()
		for i in road.pts.size():
			var a:Vector3=road.pts[i]
			points.append(_flat(a))
			var cell:=Vector2i(floori(a.x/48.),floori(a.z/48.))
			if not roads_by_block.has(cell): roads_by_block[cell]=[]
			roads_by_block[cell].append([a,road.name])
		traces[road.id]=points
	for i in 6:
		var line:=PackedVector2Array()
		for j in 101: line.append(_flat(L.point(i,j*TAU/100.)))
		basin_lines.append(line)
	for gate in L.KEYS: _build_back(gate)

func _flat(p:Vector3) -> Vector2:
	return Vector2(p.x-L.S.x,p.z-L.S.z)

func _build_back(gate:String) -> void:
	var line:=PackedVector3Array([guest.district.layout.places["end_"+gate].position])
	for id in L.RETURN_ROADS[gate]:
		if id=="wglass": line.append_array(PackedVector3Array([L.p(0,-200),L.p(-18,-200)]))
		var pts:PackedVector3Array=guest.district.layout.routes[id].pts.duplicate()
		pts.reverse()
		if line[-1].distance_to(pts[0])<.01: pts.remove_at(0)
		line.append_array(pts)
	if gate=="D37_42": line.append_array(PackedVector3Array([L.p(-18,-58.5),L.p(0,-58.5)]))
	else: line.append(L.p(0,2 if gate=="D41_42" else 4))
	line.append(L.S)
	var lengths:=PackedFloat32Array([0.])
	for i in range(1,line.size()): lengths.append(lengths[-1]+line[i].distance_to(line[i-1]))
	returning[gate]=[line,lengths]

func update_route(p:Vector3) -> void:
	var gate:String=guest.home_gate
	if gate==last_gate and p.distance_squared_to(last)<2.25: return
	last=p
	last_gate=gate
	plan={}
	road_title=""
	var cell:=Vector2i(floori(p.x/48.),floori(p.z/48.))
	var d:=42.*42.
	for x in range(-1,2):
		for z in range(-1,2):
			for entry in roads_by_block.get(cell+Vector2i(x,z),[]):
				var near:=p.distance_squared_to(entry[0])
				if near<d:
					d=near
					road_title=entry[1]
	if not returning.has(gate):
		if not pin.is_empty():
			var target:Dictionary=guest.district.layout.places[pin]
			plan={"at":target.position,"left":p.distance_to(target.position),"name":target.name+" · 直距","mode":"pin"}
			if plan.left<2.35:
				pin=""
				plan={}
		return
	var line:PackedVector3Array=returning[gate][0]
	var arc:PackedFloat32Array=returning[gate][1]
	var best:=INF
	var wanted:=0.
	var heading:=0
	for i in range(1,line.size()):
		var base:=line[i-1]
		var dest:=line[i]
		var closest:=Geometry3D.get_closest_point_to_segment(p,base,dest)
		var t:=p.distance_to(closest)
		if t<best:
			best=t
			wanted=arc[i-1]+base.distance_to(closest)
			heading=i
	var future:=minf(arc[-1],wanted+clampf(5.-best*.07,1.,5.))
	while heading<arc.size()-1 and arc[heading]<future: heading+=1
	var q:=line[heading-1].lerp(line[heading],clampf((future-arc[heading-1])/maxf(.001,arc[heading]-arc[heading-1]),0.,1.))
	plan={"at":q,"left":arc[-1]-wanted+best,"name":"归庭" if best<14. else "回到归庭路","mode":"home"}

func clear_motion() -> void:
	pointers.clear()
	moving=false
	pressed_at=Vector2.INF
	axes=Vector2.ZERO

func toggle() -> void:
	clear_motion()
	guest.clear_controls()
	guest.hud.help=false
	visible=not visible
	if visible:
		grab_focus()
		center=_flat(guest.body.position)
		if zoom<.5: zoom=2.6
		pick=pin if not pin.is_empty() else "spawn"
		queue_redraw()
	else:
		release_focus()
		last=Vector3.INF

func _xy(v:Vector2) -> Vector2:
	return (v-center)*zoom+size*.5

func _world(p:Vector3) -> Vector2:
	return _xy(_flat(p))

func _limit() -> void:
	center=center.clamp(Vector2(-2100,-2100),Vector2(2100,816))
	queue_redraw()

func _zoom(ratio:float,around:Vector2) -> void:
	var before:=center+(around-size*.5)/zoom
	zoom=clampf(zoom*ratio,.11,59.)
	center=before-(around-size*.5)/zoom
	_limit()

func _overview() -> void:
	zoom=minf((size.x-186.)/4096.,(size.y-202.)/2784.)
	center=Vector2(0,-656)
	pick=""
	_limit()

func _next(dir:int) -> void:
	var index:=focus_list.find(pick)
	pick=focus_list[posmod(index+dir,focus_list.size())]
	var spot:Dictionary=guest.district.layout.places[pick]
	center=_flat(spot.position)
	zoom=clampf(zoom,1.5 if spot.kind=="terminal" else (18. if spot.kind=="story" else 6.),42.)
	_limit()

func _select() -> void:
	if pick.is_empty(): return
	pin="" if pin==pick else pick
	guest.home_gate=""
	last=Vector3.INF
	queue_redraw()

func _click(at:Vector2) -> void:
	if at.y<94. and at.x>size.x-136.: toggle(); return
	if at.y>size.y-92.:
		if at.x<150.: _overview()
		elif at.x<288.: center=_flat(guest.body.position); zoom=6.4; _limit()
		elif at.x>size.x-125.: _zoom(1.61,size*.5)
		elif at.x>size.x-239.: _zoom(.621,size*.5)
		elif at.x>size.x-363.: _select()
		return
	for card in cards:
		if card.box.grow(5.).has_point(at) or at.distance_to(card.p)<16.:
			pick=card.key
			_select()
			return

func handle(event:InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key:int=event.physical_keycode if event.physical_keycode else event.keycode
		match key:
			KEY_TAB,KEY_ESCAPE: toggle()
			KEY_MINUS,KEY_KP_SUBTRACT: _zoom(.66,size*.5)
			KEY_EQUAL,KEY_PLUS,KEY_KP_ADD: _zoom(1.52,size*.5)
			KEY_HOME,KEY_0: _overview()
			KEY_W,KEY_UP: center.y-=56./zoom; _limit()
			KEY_A,KEY_LEFT: center.x-=56./zoom; _limit()
			KEY_S,KEY_DOWN: center.y+=56./zoom; _limit()
			KEY_D,KEY_RIGHT: center.x+=56./zoom; _limit()
			KEY_Q: _next(-1)
			KEY_E: _next(1)
			KEY_ENTER,KEY_SPACE: _select()
	elif event is InputEventMouseButton:
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			_zoom(1.32 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1./1.32,event.position)
		elif event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
			moving=event.pressed
			if moving: pressed_at=event.position
			elif event.position.distance_to(pressed_at)<9.: _click(event.position)
	elif event is InputEventMouseMotion and moving:
		center-=event.relative/zoom
		_limit()
	elif event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_B,JOY_BUTTON_RIGHT_SHOULDER: toggle()
			JOY_BUTTON_X: center=_flat(guest.body.position); zoom=6.4; _limit()
			JOY_BUTTON_Y: _overview()
			JOY_BUTTON_DPAD_UP: _zoom(1.54,size*.5)
			JOY_BUTTON_DPAD_DOWN: _zoom(1./1.54,size*.5)
			JOY_BUTTON_DPAD_LEFT: _next(-1)
			JOY_BUTTON_DPAD_RIGHT: _next(1)
			JOY_BUTTON_A: _select()
	elif event is InputEventJoypadMotion:
		if event.axis==JOY_AXIS_LEFT_X: axes.x=event.axis_value
		if event.axis==JOY_AXIS_LEFT_Y: axes.y=event.axis_value
	elif event is InputEventScreenTouch:
		if event.pressed:
			pointers[event.index]=event.position
			pressed_at=event.position if pointers.size()==1 else Vector2.INF
		elif pointers.has(event.index):
			if not event.canceled and event.position.distance_to(pressed_at)<12.: _click(event.position)
			pointers.erase(event.index)
	elif event is InputEventScreenDrag and pointers.has(event.index):
		if pointers.size()==1:
			center-=event.relative/zoom
			_limit()
		elif pointers.size()==2:
			var other:int=pointers.keys()[0] if pointers.keys()[1]==event.index else pointers.keys()[1]
			var pivot:Vector2=pointers[other]
			var old:=pivot.distance_to(pointers[event.index])
			if old>10.: _zoom(clampf(pivot.distance_to(event.position)/old,.5,2.),(event.position+pivot)*.5)
		pointers[event.index]=event.position

func _process(delta:float) -> void:
	if visible and axes.length()>.22:
		center+=axes.limit_length(1.)*delta*480./zoom
		_limit()

func _poly(line:PackedVector2Array,color:Color,width:float) -> void:
	if line.size()>1: draw_polyline(line,color,width,true)

func _label(pos:Vector2,text:String,pt:int,tint:Color) -> void:
	draw_string_outline(font42,pos,text,HORIZONTAL_ALIGNMENT_LEFT,-1,pt,4,PAPER)
	draw_string(font42,pos,text,HORIZONTAL_ALIGNMENT_LEFT,-1,pt,tint)

func _roads() -> void:
	var visible_area:=Rect2(Vector2.ZERO,size).grow(28.)
	for road in guest.district.layout.roads:
		var pts:PackedVector2Array=traces[road.id]
		var on_screen:=PackedVector2Array()
		var extent:=clampf(zoom*float(road.width[0])*2.,3.,420.)
		var cave:bool=road.kind=="cavern"
		var drawn:=false
		var walls:=[PackedVector2Array(),PackedVector2Array()]
		for i in pts.size():
			var a:=_xy(pts[i])
			on_screen.append(a)
			if visible_area.grow(zoom*30.).has_point(a): drawn=true
			if zoom>.83:
				var tangent:Vector3=road.tangents[i]
				var n:=Vector2(-tangent.z,tangent.x)
				var r:float=road.width[i]*zoom
				walls[0].append(a+n*r)
				walls[1].append(a-n*r)
				if cave and i%2==0 and visible_area.grow(140.).has_point(a):
					var end:=a+n*(r+4.*zoom)
					var v:=n.orthogonal()
					for j in range(3):
						var b:=end+v*j*3.6
						draw_line(b,b+n*(6.+2.*j)+v*3.,Color("938465"),1.4,true)
		if not drawn: continue
		var route_color:=JADE if road.kind=="glass" else (RED if road.kind=="bridge" else INK)
		if zoom>.83:
			for wall in walls: _poly(wall,route_color,.95 if zoom<2. else 1.6)
		else: _poly(on_screen,route_color,extent+2.)
		if zoom<=.83: _poly(on_screen,Color("c9b584"),extent)
		if zoom>.83 or road.kind=="glass":
			for i in range(1,on_screen.size()):
				if visible_area.grow(zoom*40.).has_point(on_screen[i-1]) or visible_area.grow(zoom*40.).has_point(on_screen[i]):
					draw_dashed_line(on_screen[i-1],on_screen[i],route_color,1.65,6.,true,true)
	if returning.has(guest.home_gate):
		var back:=PackedVector2Array()
		for p in returning[guest.home_gate][0]: back.append(_world(p))
		_poly(back,Color("a2371f"),4.)

func _estuaries() -> void:
	if zoom<.67: return
	for i in 6:
		var a:=_world(L.center(i))
		if not Rect2(Vector2.ZERO,size).grow(43.*zoom).has_point(a): continue
		var shore:=PackedVector2Array()
		for point in basin_lines[i]: shore.append(_xy(point))
		var wash:=Color("84bbb0") if i<4 else Color("70a4af")
		draw_colored_polygon(shore.slice(0,100),wash)
		for r:float in [.38,.58,.78,1.]:
			var bath:=PackedVector2Array()
			for p:Vector2 in shore: bath.append(a.lerp(p,r))
			_poly(bath,COLD if r>.95 else Color("518987"),2. if r>.95 else 1.1)
		for j in range(1,98,5):
			var v:Vector2=shore[j]
			draw_line(v,a.lerp(v,.93 if j%2==1 else .956),JADE,1.2,true)
		if zoom>6.:
			var level:float=L.tide(i,guest.district.seconds)-L.S.y
			_label(a+Vector2(-23.,31.),"%.2f m"%level,16,COLD)
	for space in guest.district.layout.spaces:
		var a:=_world(space.position)
		if not Rect2(Vector2.ZERO,size).grow(zoom*6.).has_point(a): continue
		var line:=PackedVector2Array()
		for p:Vector2 in [Vector2(-1.,2.38),Vector2(-3.13,2.38),Vector2(-3.13,-2.38),Vector2(3.13,-2.38),Vector2(3.13,2.38),Vector2(1.,2.38)]:
			var b:=a+p.rotated(-space.yaw)*zoom
			line.append(b)
			draw_circle(b,clampf(.35*zoom,1.7,5.1),RED)
		_poly(line,INK,1.9)

func _priority(item:Dictionary) -> int:
	if item.key==pick or item.key==pin: return 0
	match item.kind:
		"terminal","spawn","lookout": return 1
		"room","return","window": return 2 if zoom>1.72 else 99
		"pool","harvest": return 3 if zoom>3.8 else 99
		"stove","craft","bell": return 4 if zoom>12. else 99
		"story": return 5 if zoom>9. else 99
	return 99

func arrange() -> void:
	cards=[]
	boxes=[Rect2(_world(guest.body.position)-Vector2.ONE*20.,Vector2.ONE*40.)]
	var field:=Rect2(22.,103.,size.x-44.,size.y-214.)
	for rank in range(6):
		for item in guest.district.layout.places.values():
			if _priority(item)!=rank: continue
			var point:=_world(item.position)
			if not field.has_point(point): continue
			var pt:=24 if rank==0 else (21 if rank<=2 else 18)
			var label:String=item.name
			var span:=font42.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,pt)+Vector2(10.,7.)
			for dir:Vector2 in [Vector2(1,-1),Vector2(-1,-1),Vector2(1,1),Vector2(-1,1),Vector2(2,-2),Vector2(-2,2),Vector2(2,2),Vector2(-2,-2)]:
				var a:=point+dir*(32. if dir.length()>1.5 else 14.)
				if dir.x<0.: a.x-=span.x
				if dir.y<0.: a.y-=span.y
				var box:=Rect2(a,span)
				if not field.encloses(box): continue
				var free:=true
				for other in boxes:
					if other.grow(3.).intersects(box):
						free=false
						break
				if not free: continue
				boxes.append(box)
				cards.append({"key":item.key,"rank":rank,"box":box,"p":point,"pt":pt,"title":label,"visited":guest.district.visits.has(item.key)})
				break

func _legend() -> void:
	var h:=size.y
	var w:=size.x
	_label(Vector2(42,62),"墨潮珊庭   ·   潮图",32,INK)
	_label(Vector2(w-113.,61.),"收起",23,RED)
	var bearing:=Vector2(w-77.,153.)
	draw_arc(bearing,26.,0.,TAU,52,INK,1.5,true)
	draw_colored_polygon(PackedVector2Array([bearing+Vector2(0,-36),bearing+Vector2(-9,13),bearing,bearing+Vector2(9,13)]),RED)
	_label(bearing+Vector2(-10.,-46.),"北",19,INK)
	var attrs:="方向键或拖动移图　滚轮缩放　Q / E 换点　回车标记"
	if w>1040.: _label(Vector2(399,60),attrs,19,JADE)
	draw_line(Vector2(36.,h-89.),Vector2(w-36.,h-89.),Color("998b6a"),1.5)
	_label(Vector2(46,h-37.),"全庭",23,INK)
	_label(Vector2(166,h-37.),"归位",23,INK)
	_label(Vector2(w-336.,h-37.),"标记",23,RED)
	_label(Vector2(w-213.,h-37.),"缩小",23,INK)
	_label(Vector2(w-100.,h-37.),"放大",23,INK)
	var step:=1.
	for length:float in [1.,2.,5.,10.,20.,50.,100.,200.,500.,1000.]:
		if length*zoom<=144.: step=length
	var start:=Vector2(w*.5-step*zoom*.5,h-35.)
	var end:=start+Vector2(step*zoom,0.)
	draw_line(start,end,INK,2.4)
	for i in 5:
		var x:=start.lerp(end,i*.25)
		draw_line(x,x+Vector2.UP*(9 if i%2==0 else 5),INK,2.)
	_label(start+Vector2(0.,-17.),"%d 米"%int(step),17,INK)
	if not pick.is_empty():
		var p:Dictionary=guest.district.layout.places[pick]
		_label(Vector2(45.,104.),("◆ " if pin==pick else "◇ ")+p.name+"　%.0f 米"%guest.body.position.distance_to(p.position),21,RED)

func _draw() -> void:
	if guest==null or not visible: return
	draw_rect(Rect2(Vector2.ZERO,size),PAPER)
	for i in 42:
		var ripple:=PackedVector2Array()
		for j in 44:
			var x:=j*size.x/43.
			ripple.append(Vector2(x,(i+.77)*size.y/42.+1.2*sin(x*.033+i*.772)+1.4*sin(i*.321+x*.011)))
		_poly(ripple,Color(.4,.34,.21,.064),1.)
	_estuaries()
	_roads()
	arrange()
	for card in cards:
		var point:Vector2=card.p
		var box:Rect2=card.box
		var hit:=point.clamp(box.position,box.end)
		var tint:=RED if card.rank==0 else (JADE if card.visited else INK)
		draw_line(point,hit,tint,1.2,true)
		draw_circle(point,6.4,PAPER)
		draw_arc(point,5.5,0.,TAU,24,tint,2.,true)
		if card.visited or card.key==pin: draw_circle(point,3.,tint)
		_label(box.position+Vector2(5.,card.pt+3.),card.title,card.pt,tint)
		if card.key==pick: draw_line(box.position+Vector2(0,box.size.y),box.end,RED,2.5)
	var player:=_world(guest.body.position)
	var mark:=PackedVector2Array()
	for v:Vector2 in [Vector2(0,-16),Vector2(-10,10),Vector2(0,6),Vector2(10,10)]:
		mark.append(player+v.rotated(-guest.yaw))
	draw_circle(player,19.,PAPER)
	draw_colored_polygon(mark,RED)
	_legend()
