extends Control

## 独立演示用北向园图。建筑、台地、桥脚、栈路、视点和标名全部来自正在游玩的测绘底本。
const Guide:=preload("44_route.gd")
const INK:=Color("183e40")
const WATER:=Color("316465")
const BANK:=Color("83a699")
const PAPER:=Color("f3e7ca")
const WALK:=Color("d9cca5")
const GOLD:=Color("ffc572")
const RUST:=Color("963e2c")
const LEAF:=Color("b4d2ab")
const SIDE:=304.0
const MARGIN:=34.0
var guide:=Guide.new()
var district
var brush:Font
var center:=Vector2.ZERO
var zoom:=3.33
var marker:=Vector3.ZERO
var heading:=0.0
var labels:Array[Dictionary]=[]
var roads:Dictionary={}
var stops:Array=[]
var rocks:Array=[]
var plots:Array=[]
var shapes:Array=[]
var route:=PackedVector2Array()
var board:=Rect2()
var detail:=false
var _ready_map:=false
var _hint:=""
var focus_id:=-1
var label_omissions:=0
var tiles_shown:=0
var terrain_batches:=0
var drawn:=0
var _style:=StyleBoxFlat.new()
var _back:=StyleBoxFlat.new()

static func ground(v:Vector3) -> Vector2:
	return Vector2(v.x,v.z)

static func project(arr:Array) -> Vector2:
	return Vector2(arr[0],arr[2])

func setup(owner44,font44:Font) -> void:
	district=owner44
	brush=font44
	mouse_filter=MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_style.bg_color=INK
	_style.set_corner_radius_all(5)
	_back.bg_color=PAPER
	_back.set_corner_radius_all(8)
	var land:Dictionary=district.library.terrain
	guide.build(land,district.surface)
	for id in land.paths:
		var line:=PackedVector2Array()
		for p in land.paths[id]:line.append(project(p))
		roads[id]=line
	for g in land.gates.values():stops.append([project(g.turn),g.name])
	var faces:PackedVector3Array=district.surface.faces
	for i in range(0,faces.size(),3):
		var tri:=PackedVector2Array([ground(faces[i]),ground(faces[i+1]),ground(faces[i+2])])
		var rect:=Rect2(tri[0],Vector2.ZERO).expand(tri[1]).expand(tri[2])
		if rect.get_area()<.002:continue
		if absf((tri[1]-tri[0]).cross(tri[2]-tri[0]))<.003:continue
		if rect.get_center().length()<115:plots.append([rect,tri])
	for r in land.props:
		if r.m in ["44_crown","44_crag","44_stone"]:rocks.append([ground(r.v),float(r.a),r.scale.x,r.m])
		if r.m in ["44_roof","44_walk","44_pavilion","44_moon","44_wall","44_gong","44_bowl","44_pier","44_beacon","44_feast","44_willow","44_plum","44_bamboo","44_screen","44_skiff","44_casement","44_prep","44_rail","44_lily","44_oar","44_sill","44_sign"]:
			var bounds:Dictionary=district.library.catalog[r.m].lod[0]
			var box:Vector2=(project(bounds.max)-project(bounds.min))*Vector2(r.scale.x,r.scale.z)
			shapes.append([ground(r.v),float(r.a),box,r.m,r.get("id","")])
	resized.connect(reflow)
	_ready_map=true
	hide()

func present(p:Vector3,yaw:float,kind:String) -> void:
	marker=p
	heading=yaw
	_hint="滚轮 / Q E 缩放   拖动 / 方向键移图    F 换目的地    C 回到此处    R 全图    Tab 收起"
	if kind=="手柄":_hint="X A 缩放    左摇杆移图    Y 换目的地    左肩回到此处    B 收起"
	if kind=="触摸":_hint="拖动移图   ·   轻点下方按钮缩放或选路"
	if p.length()>115:
		zoom=.56
		center=ground(p)
	else:
		zoom=clampf((size.y-166)/188,1.78,6.4)
		center=Vector2(0,-7)
	show()
	guide.trace(marker,true)
	reflow()

func pos(v:Vector2) -> Vector2:
	return board.get_center()+(v-center)*zoom

func inverse(v:Vector2) -> Vector2:
	return center+(v-board.get_center())/zoom

func fit() -> void:
	center=Vector2(0,-735)
	zoom=minf((board.size.x-134)/4096.0,(board.size.y-85)/2660.0)
	reflow()

func scale_around(amount:float,anchor:Vector2=Vector2.INF) -> void:
	if not board.has_point(anchor):anchor=board.get_center()
	var fixed:=inverse(anchor)
	zoom=clampf(zoom*amount,.093,26)
	center+=fixed-inverse(anchor)
	reflow()

func pan(d:Vector2) -> void:
	center=(center+d/zoom).clamp(Vector2(-2048,-2048),Vector2(2048,2048))
	reflow()

func change_stop(direction:int) -> void:
	guide.select(guide.goal+direction)
	guide.trace(marker,true)
	focus_id=guide.goal
	if guide.goal>=10 or marker.length()>170:fit()
	else:
		center=Vector2(0,-7)
		zoom=clampf((size.y-166)/188,1.78,6.4)
		reflow()

func click_at(p:Vector2) -> int:
	if p.y>=size.y-78:
		return [KEY_Q,KEY_E,KEY_F,KEY_C,KEY_R,KEY_ESCAPE][clampi(int(p.x/size.x*6),0,5)]
	if p.x>board.end.x:
		var row:=floori((p.y-132)/36.0)
		if row>=0 and row<guide.stations.size():change_stop(row-guide.goal)
	return 0

func key(k:int) -> void:
	match k:
		KEY_Q,KEY_MINUS:scale_around(1.0/1.69)
		KEY_E,KEY_EQUAL,KEY_ENTER:scale_around(1.69)
		KEY_F:change_stop(1)
		KEY_C:
			center=ground(marker)
			zoom=maxf(zoom,2.8)
			reflow()
		KEY_R:fit()

func _offer(at:Vector2,text:String,accent:bool=false,small:bool=false) -> void:
	var p:=pos(at)
	if not board.has_point(p):return
	var point_size:=17 if small else 20
	var w:=maxf(brush.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,point_size).x,point_size*text.length())+19
	var dim:=Vector2(w,point_size+12)
	for offset in [Vector2(-w*.5,-dim.y-10),Vector2(-w*.5,12),Vector2(14,-dim.y*.5),Vector2(-w-14,-dim.y*.5),Vector2(-w*.5,31),Vector2(-w*.5,-dim.y-29)]:
		var box:=Rect2(p+offset,dim)
		if not board.grow(-4).encloses(box):continue
		if box.grow(15).has_point(pos(ground(marker))):continue
		if box.intersects(Rect2(board.position,Vector2(233,69))) or box.intersects(Rect2(board.end-Vector2(146,55),Vector2(146,55))):continue
		var clear:=true
		for placed in labels:
			if placed.rect.grow(4).intersects(box):
				clear=false
				break
		if not clear:continue
		labels.append({"rect":box,"anchor":p,"text":text,"accent":accent,"size":point_size})
		return
	label_omissions+=1

func reflow() -> void:
	if not _ready_map or not visible:return
	board=Rect2(MARGIN,MARGIN,size.x-SIDE-MARGIN*2,size.y-146)
	detail=zoom>=1.28
	labels.clear()
	label_omissions=0
	route.clear()
	for q in guide.path:route.append(pos(ground(q)))
	var station:Dictionary=guide.stations[guide.goal]
	var target:=ground(guide.points[station.id])
	_offer(target,station.name,true)
	for gate in stops:
		if gate[1]!=station.name:_offer(gate[0],gate[1],false)
	if zoom<1.28:
		if guide.goal>=10:_offer(Vector2.ZERO,"镜花八庭")
		_offer(Vector2(19,-108),"悬玉轮",false,true)
	else:
		for c in district.library.terrain.courts:
			if c.name!=station.name:_offer(project(c.p),c.name)
		if guide.goal!=0:_offer(Vector2(0,8),"归程钟")
		if guide.goal!=1:_offer(Vector2(7.916,4.354),"水榭")
		_offer(Vector2(19,-108),"悬玉轮")
		_offer(Vector2(1.3,-23.1),"桥下听水" if marker.y< -1.0 else "九曲桥",false,true)
		if zoom>=5:
			if not district._harvested:_offer(Vector2(-3.328,-4.218),"莲房",true,true)
			for i in district.library.terrain.stories.size():
				if not district._notes[i]:_offer(project(district.library.terrain.stories[i][0]),"食笺" if i>=5 else "旧物",false,true)
			for c in district.library.terrain.courts:_offer(project(c.cook),str(c.flavor)+"粉案",false,true)
	queue_redraw()

func _text(p:Vector2,text:String,ink:Color,pt:int=19,width:float=-1) -> void:
	draw_string(brush,p,text,HORIZONTAL_ALIGNMENT_LEFT,width,pt,ink)

func _segment(a:Vector2,b:Vector2,col:Color,stroke:float) -> void:
	if a.distance_squared_to(b)<.02:return
	if Rect2(a,Vector2.ZERO).expand(b).grow(stroke).intersects(board):draw_line(a,b,col,stroke,true)

func _path(q:PackedVector2Array,ink:Color,width:float) -> void:
	for i in range(1,q.size()):_segment(pos(q[i-1]),pos(q[i]),ink,width)

func _lotus(center44:Vector2,r:float,ink:Color) -> void:
	for j in 6:
		var axis:=Vector2.RIGHT.rotated(j*TAU/6)
		draw_arc(center44+axis*r*.39,r*.42,0,TAU,16,ink,1.21,true)
	draw_circle(center44,r*.2,ink)

func _outline(point:Vector2,a:float,x:float,z:float) -> PackedVector2Array:
	var data:=PackedVector2Array()
	for d in [Vector2(-x,-z),Vector2(x,-z),Vector2(x,z),Vector2(-x,z),Vector2(-x,-z)]:data.append(point+d.rotated(-a))
	return data

func _draw_shape(row:Array) -> void:
	var p:=pos(row[0])
	var a:float=row[1]
	var d:Vector2=row[2]*zoom*.5
	var id:String=row[3]
	if not board.grow(d.length()).has_point(p):return
	var x:=Vector2.RIGHT.rotated(-a)
	var z:=Vector2.DOWN.rotated(-a)
	if id in ["44_roof","44_walk","44_pavilion"]:
		var rim:=_outline(p,a,d.x,d.y)
		if zoom<7 or id!="44_roof":
			draw_colored_polygon(rim.slice(0,4),Color("407571") if id!="44_walk" else Color("668e7d"))
		draw_polyline(rim,INK,1.64,true)
		var ridge:=p+x*d.x*.63
		var far:=p-x*d.x*.63
		for line in [[far,ridge],[far,rim[0]],[far,rim[3]],[ridge,rim[1]],[ridge,rim[2]]]:
			_segment(line[0],line[1],PAPER if zoom<7 else INK,1.02)
		if id=="44_roof":_segment(p+z*d.y-x*1.7*zoom,p+z*d.y+x*1.7*zoom,GOLD,2.7)
	elif id in ["44_willow","44_plum","44_bamboo","44_lily"]:
		var radius:=maxf(1.4,d.x*.62)
		if id=="44_lily" and zoom<4:return
		draw_circle(p,radius,Color("759453") if id!="44_plum" else Color("ad6555"))
		draw_arc(p,radius*.72,0,5.51,15,LEAF,1,true)
	elif id in ["44_wall","44_moon","44_screen","44_rail","44_sill"]:
		_segment(p-x*d.x,p+x*d.x,INK,clampf(d.y,1.23,6))
		if id=="44_moon":draw_arc(p,maxf(3,1.69*zoom),0,TAU,22,GOLD,2,true)
	elif id=="44_feast":
		draw_colored_polygon(_outline(p,a,d.x,d.y).slice(0,4),RUST)
		if zoom>=5:_lotus(p,4,PAPER)
	elif id=="44_beacon":
		if zoom>=3.2:draw_circle(p,2,RUST)
	elif id=="44_casement":
		if zoom<6:return
		var key44:String=row[4]
		_segment(p,p+x.rotated(-float(district.display.rotations.get(key44,0.0)))*2.6*zoom,RUST,2.6)
	elif zoom>5:
		draw_polyline(_outline(p,a,maxf(d.x,1.3),maxf(d.y,1.3)),INK,1.43,true)

func _draw() -> void:
	if not _ready_map or not visible:return
	drawn+=1
	draw_rect(Rect2(Vector2.ZERO,size),WATER)
	# 岩岸等形线来自实际景石的落点及尺寸，没有拿寻址格当地图。
	for stone in rocks:
		var p:=pos(stone[0])
		var radius:float=(4.0 if stone[3]=="44_crag" else 1.02)*stone[2]*zoom
		if not board.grow(radius*2).has_point(p):continue
		if stone[3]=="44_crown":
			draw_arc(p,clampf(18*zoom,7,52),0,TAU,56,GOLD,2.25,true)
			_lotus(p,clampf(14*zoom,6,38),GOLD)
			continue
		for j in 3:
			var border:=PackedVector2Array()
			for k in 23:
				var a:=k*TAU/22
				var r:=maxf(1.0,radius*(1.76-.36*j)*(.91+.13*sin(5*a+stone[1])+.08*cos(3*a)))
				border.append(p+Vector2(r*cos(a),r*.72*sin(a)).rotated(-stone[1]))
			draw_polyline(border,Color("709885") if j==0 else Color("82a58f"),.95,true)
	tiles_shown=0
	terrain_batches=0
	if detail:
		var view:=Rect2(inverse(board.position),board.size/zoom)
		# 实测台地已经是三角形。合并提交可见部分，保留细长岸线，避免平移后重复三角剖分的精度损失。
		var vertices:=PackedVector2Array()
		var indices:=PackedInt32Array()
		for tile in plots:
			if not view.intersects(tile[0],true):continue
			var tri:PackedVector2Array=tile[1]
			for v in tri:
				indices.append(vertices.size())
				vertices.append(pos(v))
			tiles_shown+=1
		if tiles_shown>0:
			RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),indices,vertices,PackedColorArray([WALK]))
			terrain_batches=1
	for id in roads:
		if id=="upper" or id=="under":continue
		var main:bool=id.begins_with("D") or id.begins_with("link")
		if not main and not detail:continue
		var w:=maxf(2.35,zoom*(6.41 if main else 3.84))
		if main:
			_path(roads[id],BANK,w+maxf(5.0,zoom*4.1))
			_path(roads[id],INK,w+2.0)
		_path(roads[id],WALK,w)
	if detail:
		_path(roads.under,INK,maxf(3.2,zoom*3.68))
		_path(roads.under,BANK,maxf(1.1,zoom*2.86))
		_path(roads.upper,INK,maxf(4.7,zoom*4.1))
		_path(roads.upper,PAPER,maxf(2.4,zoom*3.16))
		for row in shapes:_draw_shape(row)
		for note in district.library.terrain.stories:
			var p:=pos(project(note[0]))
			if board.has_point(p) and zoom>5:draw_circle(p,3.7,RUST)
	if route.size()>1:
		draw_polyline(route,Color("602f2c"),5.8,true)
		draw_polyline(route,GOLD,3.1,true)
	for gate in stops:
		var p:=pos(gate[0])
		if board.has_point(p):_lotus(p,12,GOLD)
	for note in labels:
		var box:Rect2=note.rect
		draw_line(note.anchor,box.get_center(),PAPER,1.6,true)
		draw_style_box(_back if note.accent else _style,box)
		_text(box.position+Vector2(9,note.size+2),note.text,RUST if note.accent else PAPER,note.size)
	var here:=pos(ground(marker))
	if board.has_point(here):
		var heading44:=Vector2.UP.rotated(-heading)
		draw_circle(here,11,PAPER)
		draw_colored_polygon(PackedVector2Array([here+heading44*17,here+heading44.rotated(2.32)*10,here+heading44.rotated(-2.32)*10]),RUST)
	# 帧边先遮裁地图，再绘制操作栏，保证标记与正文不会串入。
	draw_rect(Rect2(0,0,size.x,MARGIN),INK)
	draw_rect(Rect2(0,MARGIN,MARGIN,board.size.y),INK)
	draw_rect(Rect2(board.end.x,MARGIN,SIDE+MARGIN,board.size.y),INK)
	draw_rect(Rect2(0,board.end.y,size.x,size.y-board.end.y),INK)
	draw_rect(board,Color("afc0a1"),false,1.48,true)
	var north:=board.position+Vector2(31,36)
	draw_style_box(_style,Rect2(north+Vector2(18,-18),Vector2(168,36)))
	draw_circle(north,23,INK)
	draw_arc(north,23,0,TAU,32,GOLD,1.17,true)
	draw_colored_polygon(PackedVector2Array([north+Vector2(0,-17),north+Vector2(-8,12),north,north+Vector2(8,12)]),GOLD)
	_text(north+Vector2(32,7),"北   ·   镜花食府",PAPER,21)
	var scale_m:=1.0
	for v in [1,2,5,10,20,50,100,200,500,1000]:
		if v*zoom<104:scale_m=v
	var at:=board.end-Vector2(23,16)
	draw_rect(Rect2(at-Vector2(120,36),Vector2(129,45)),INK)
	_segment(at,at-Vector2(scale_m*zoom,0),GOLD,2.37)
	_text(at-Vector2(107,9),str(int(scale_m))+" 米",PAPER,17)
	var left:=board.end.x+23
	_text(Vector2(left,72),"循水归席",GOLD,28)
	_text(Vector2(left,111),guide.bearing(marker),PAPER,19)
	var done:Dictionary=district.flavors()
	for i in guide.stations.size():
		var item:Dictionary=guide.stations[i]
		var y:=132+36*i
		if guide.goal==i:draw_style_box(_back,Rect2(left-7,y,267,33))
		var color:=RUST if guide.goal==i else PAPER
		_text(Vector2(left,y+24),("◆  " if guide.goal==i else "     ")+str(item.name),color,19)
		if i>=2 and i<10:
			if done.has(i-2):_lotus(Vector2(left+230,y+17),10,RUST if guide.goal==i else GOLD)
			else:_text(Vector2(left+207,y+24),district.library.terrain.courts[i-2].flavor,color,17)
	_text(Vector2(left,626),"糕点  %d / 8     旧物  %d / 13"%[done.size(),district._notes.count(true)],LEAF,18)
	_text(Vector2(MARGIN,board.end.y+29),_hint,PAPER,18)
	var controls:=["缩小","放大","换目的地","我的位置","全图","收起"]
	for i in 6:
		var x:=size.x*(i+.5)/6.0
		var w:=brush.get_string_size(controls[i],HORIZONTAL_ALIGNMENT_LEFT,-1,20).x
		_text(Vector2(x-w*.5,size.y-34),controls[i],GOLD,20)
		if i>0:draw_line(Vector2(i*size.x/6,size.y-57),Vector2(i*size.x/6,size.y-25),BANK,1)
