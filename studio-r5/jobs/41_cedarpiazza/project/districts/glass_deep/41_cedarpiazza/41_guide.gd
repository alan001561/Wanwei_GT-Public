# 屏边提示与分层导览。地图直接绘制运行中的路网、门庭、渠面和当前位置。
extends Control
const Way=preload("41_way.gd")
const Q=preload("41_quarters.gd")
const PARCHMENT:=Color("fff1ce")
const PAPER:=Color("f5e7cb")
const INK:=Color("153d3d")
const JADE:=Color("23605b")
const COPPER:=Color("9b422c")
const GOLD:=Color("ffd488")
const SHADE:=Color("112f32")
const MUTED:=Color("425d55")
const SEA:=Color("548c83")
var host
var font_face: Font
var zoom_step:=0
var hits: Array[Rect2]=[]
var avoid: Array[Rect2]=[]
var arc_box:=Rect2()
var map_box:=Rect2()
var map_scale:=1.0
var map_focus:=Vector2.ZERO
var interact:=Rect2()
var open_book:=Rect2()
var compass:=Rect2()
var tap_minus:=Rect2()
var tap_plus:=Rect2()
var tap_choose:=Rect2()
var tap_end:=Rect2()
var tap_book:=Rect2()
var book_controls:Array[Rect2]=[]
var book_rows:Array[Rect2]=[]
var map_names:=0

func setup(parent) -> void:
	host=parent
	font_face=SystemFont.new()
	font_face.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","PingFang SC","Source Han Sans SC","WenQuanYi Micro Hei"])
	font_face.allow_system_fallback=true
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	queue_redraw()

func _text(p: Vector2, text: String, px:=22, color:=INK, span:=-1.0, align:=HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(font_face,p,text,align,span,px,color)

func _width(s: String, px: int) -> float:
	return font_face.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x

func _paper(rect: Rect2, color:=PAPER, rounding:=10) -> void:
	var panel:=StyleBoxFlat.new()
	panel.bg_color=color
	panel.set_corner_radius_all(rounding)
	panel.shadow_color=Color(0.057,0.094,0.08,.17)
	panel.shadow_size=6
	panel.shadow_offset=Vector2(1,3)
	draw_style_box(panel,rect)

func _laurel(origin: Vector2, k: float, color: Color) -> void:
	for sign_value in [-1.0,1.0]:
		var points:=PackedVector2Array()
		for j in 12:
			var t:=j/11.0
			points.append(origin+Vector2(sign_value*sin(t*2.7)*11.2,14.2-t*29)*k)
		draw_polyline(points,color,1.4*k,true)
		for i in [2,5,8]:
			var root:=points[i]
			var tip:=root+Vector2(sign_value*6.8,-7.8)*k
			draw_colored_polygon(PackedVector2Array([root,root+Vector2(0,-5)*k,tip,tip+Vector2(-sign_value,5)*k]),color)
	draw_circle(origin,3.45*k,color)

func _arrow(center: Vector2, angle: float, scale_factor: float, ink: Color) -> void:
	var outline:=PackedVector2Array()
	for pt in [Vector2(0,-14),Vector2(10.5,11),Vector2(0,6),Vector2(-10.5,11)]:
		outline.append(center+pt.rotated(angle)*scale_factor)
	draw_colored_polygon(outline,ink)

func _draw() -> void:
	if host==null or not host.booted:return
	if host.menu=="map":_map()
	elif host.menu=="book":_book()
	elif host.menu!="":_menu()
	else:_walk()

func _walk() -> void:
	var nav=host.way
	var task=host.city.journey
	var text: String=task.task() if nav.selection==0 and nav.pinned=="" else nav.place(nav.cue)
	var path_length: float=nav.meters
	var meters: String=("%d 米"%roundi(path_length)) if path_length<1000 else ("%.2f 公里"%(path_length*.001))
	if nav.cue!="free":text+="  ·  "+meters
	var width:=maxf(289.0,_width(text,21)+86)
	open_book=Rect2(32,27,width,84)
	_paper(open_book)
	draw_line(Vector2(89,43),Vector2(89,94),Color("cbb899"),1.5)
	if nav.cue=="free":_laurel(Vector2(60,69),1.14,JADE)
	else:
		draw_arc(Vector2(60,69),19.2,.08,TAU-.08,36,Color("c59b61"),2.1,true)
		_arrow(Vector2(60,69),nav.turn,.978,COPPER)
	_text(Vector2(105,60),"桂柱白石城    /    "+nav.street,19,JADE)
	_text(Vector2(105,92),text,21)
	var bag: String=task.bag()
	var w:=_width(bag,22)+76.0
	compass=Rect2(size.x-32-w,28,w,53)
	_paper(compass,SHADE)
	_laurel(compass.position+Vector2(29,27),.84,GOLD)
	_text(compass.position+Vector2(55,35),bag,22,PARCHMENT)
	var pad: bool=host.input_source=="pad"
	var touch: bool=host.input_source=="touch"
	var navkeys: String="WASD 行走    Shift 快走    E 动手    M 地图    J 手记    F1 操作"
	if pad:navkeys="左杆行走    右杆看景    A 动手    Y 地图    菜单键 歇脚"
	if touch:navkeys="左侧滑动行走    右侧转向    点左上角看地图"
	var hints:=Rect2(32,size.y-64,_width(navkeys,18)+33.0,39)
	_paper(hints,PAPER,6)
	_text(hints.position+Vector2(16,26),navkeys,18)
	interact=Rect2()
	var action: String=host.action_name()
	if action!="":
		var button: String="轻触" if touch else ("A" if pad else "E")
		var text_width:=_width(action,23)
		interact=Rect2(size.x-32-text_width-110,size.y-109,text_width+110,72)
		_paper(interact,SHADE,14)
		var center:=interact.position+Vector2(39,36)
		draw_circle(center,24.0,GOLD)
		_text(center+Vector2(-24,7),button,19,INK,48.0,HORIZONTAL_ALIGNMENT_CENTER)
		_text(interact.position+Vector2(77,44),action,23,PARCHMENT)
	if host.hint!="":
		var s: String=host.hint
		var toast_width:=minf(_width(s,21)+56.0,size.x*.61)
		var h:=45.0 if toast_width>=_width(s,21)+51 else 75.0
		var toast:=Rect2(32.0,size.y-93-h,toast_width,h)
		_paper(toast,SHADE,9)
		draw_line(toast.position+Vector2(10,9),toast.position+Vector2(10,h-9),GOLD,3.3)
		draw_multiline_string(font_face,toast.position+Vector2(24,30),s,HORIZONTAL_ALIGNMENT_LEFT,toast_width-32,21,2,PARCHMENT)
	if host.finger>=0:
		draw_circle(host.thumb,55.0,Color(1,1,1,.21))
		draw_arc(host.thumb,55.0,0,TAU,40,PARCHMENT,2.2,true)
		draw_circle(host.thumb+host.touch_motion*47,20.0,GOLD)

func _menu() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color(.017,.074,.069,.43))
	var help: bool=host.menu=="help"
	var header: String={"pause":"在此停一停","rest":"桂灯下的歇脚处","load":"接上上次的旅程","help":"带一炉饼去赴席","sound":"城里的声音"}[host.menu]
	var dimensions:=Vector2(684 if help else 493,166+54*host.options.size()+(301 if help else 0))
	arc_box=Rect2((size-dimensions)*.5,dimensions)
	_paper(arc_box,PAPER,18)
	var p:=arc_box.position+Vector2(35,51)
	_laurel(p+Vector2(13,-10),1.04,COPPER)
	_text(p+Vector2(49,0),header,29)
	var sub: String=host.SUN[host.weather][0]+"   ·   "+host.way.street+"   ·   "+host.city.journey.bag()
	if host.menu=="load":sub="读档会替换当前进度，回到歇脚处。"
	if host.menu=="sound":sub="左右调节，或轻触一行的左侧与右侧。"
	_text(p+Vector2(0,43),sub,20,MUTED)
	if help:
		for line in [
			"按住 Shift 快走，C 持续前行，方向键或鼠标转向。",
			"左键进入环视，右键释放鼠标，滚轮调节镜头远近。",
			"E 操作，M 打开路线图，Tab 换路标，R 朝向下一道弯。",
			"手柄用双摇杆，A 确认，B 返回，Y 地图，X 朝向路标。",
			"T 换天色，L 换细节，V 调声音，H 隐藏提示。",
			"歇脚处在出生点南侧。按 E 存退，F9 可接续。",
			"J 翻街坊手记，选一处去看看。再选一次回到赴席路线。"]:
			p.y+=39
			_text(p+Vector2(0,59),line,20)
		p.y+=28
	hits.clear()
	for i in host.options.size():
		var r:=Rect2(p+Vector2(0,70+54*i),Vector2(dimensions.x-70,47))
		hits.append(r)
		var focus: bool=i==host.cursor
		if focus:
			_paper(r,JADE,8)
			draw_circle(r.end-Vector2(25,23),5.4,GOLD)
		_text(r.position+Vector2(18,31),host.options[i],22,PARCHMENT if focus else INK)

func _book() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color(.017,.074,.069,.53))
	var start:=(size-Vector2(1032,642))*.5
	arc_box=Rect2(start,Vector2(1032,642))
	_paper(arc_box,PAPER,18)
	_laurel(start+Vector2(51,54),1.32,COPPER)
	_text(start+Vector2(86,64),"街坊手记",32)
	var seen: Array=host.city.journey.seen
	_text(start+Vector2(266,62),"已走访 %d / %d"%[seen.size(),host.options.size()],21,JADE)
	var first:int=host.cursor-host.cursor%8
	var id:String=host.options[host.cursor]
	var note:Dictionary=host.city.city.notes[id]
	var visit:Array=Q.VISITS[id]
	book_rows.clear()
	for j in 8:
		var index:=first+j
		var key:String=host.options[index]
		var r:=Rect2(start+Vector2(36,99+j*55),Vector2(370,50))
		book_rows.append(r)
		var focus:bool=index==host.cursor
		if focus:_paper(r,JADE,7)
		var ink:Color=PARCHMENT if focus else INK
		if key in seen:_laurel(r.position+Vector2(29,25),.85,GOLD if focus else COPPER)
		else:draw_arc(r.position+Vector2(29,25),6,0,TAU,20,ink,1.6,true)
		_text(r.position+Vector2(57,33),"%02d  %s"%[index+1,Q.VISITS[key][0]],22,ink)
		if key==host.way.pinned:_arrow(r.end-Vector2(27,26),.61,.7,GOLD if focus else COPPER)
	draw_line(start+Vector2(441,82),start+Vector2(441,540),Color("cdb993"),2)
	var b:=start+Vector2(478,128)
	_text(b,note.title,32,COPPER)
	_text(b+Vector2(0,47),visit[0]+"    /    "+("已走访" if id in seen else "尚未走访"),21,MUTED)
	_text(b+Vector2(0,116),visit[1],26)
	draw_multiline_string(font_face,b+Vector2(0,169),note.text,HORIZONTAL_ALIGNMENT_LEFT,493,22,3,INK)
	var previous:String=visit[2] if id in seen else "到地头再动手。可以先来这里，席上的事留到稍后也行。"
	draw_multiline_string(font_face,b+Vector2(0,294),previous,HORIZONTAL_ALIGNMENT_LEFT,493,21,3,JADE)
	_text(b+Vector2(0,390),"上下选一处    左右翻页    E 或手柄 A 选路",19,MUTED)
	book_controls.clear()
	var titles:=["上一页","下一页","回到赴席路线" if id==host.way.pinned else "标记去处","合起手记"]
	for i in 4:
		var button:=Rect2(start+Vector2([36,267,477,781][i],557),Vector2([139,139,268,213][i],56))
		book_controls.append(button)
		_paper(button,JADE if i==2 else Color("e5d6b7"),8)
		_text(button.position+Vector2(0,36),titles[i],21,PARCHMENT if i==2 else INK,button.size.x,HORIZONTAL_ALIGNMENT_CENTER)
	_text(start+Vector2(194,593),"%d / 2"%(1+int(first/8.)),21)

func _xy(row) -> Vector2:
	return map_box.get_center()+(Vector2(row[0],row[2])-map_focus)*map_scale

func _ink_segment(a: Vector2, b: Vector2, color: Color, w: float) -> void:
	var area:=map_box.grow(-w)
	if area.has_point(a) and area.has_point(b):
		draw_line(a,b,color,w,true)
		return
	var clip:=Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([a,b]),PackedVector2Array([area.position,Vector2(area.end.x,area.position.y),area.end,Vector2(area.position.x,area.end.y)]))
	for line in clip:
		if line.size()>1:draw_polyline(line,color,w,true)

func _tag(p: Vector2, s: String, color: Color, px:=18) -> void:
	var w:=_width(s,px)
	var rect:=Rect2(p.x-w*.5-7,p.y-px-2,w+14,px+12)
	if not map_box.encloses(rect):return
	for old in avoid:
		if rect.intersects(old):return
	avoid.append(rect)
	map_names+=1
	draw_rect(rect,Color("f5e7cbeb"))
	_text(p-Vector2(w*.5,0),s,px,color)

func _draw_blocks() -> void:
	var city: Dictionary=host.city.city
	for record in city.blocks:
		var p:=_xy(record.pos)
		var half:=Vector2(record.dims[0],record.dims[2])*.5*map_scale
		var rect:=Rect2(p-half,half*2)
		if not rect.intersects(map_box):continue
		if record.mesh=="theater":
			for j in 6:
				var rad: float=(9.3+1.618*j)*map_scale
				for i in 24:
					_ink_segment(p+Vector2.from_angle(PI+PI*i/24)*rad,p+Vector2.from_angle(PI+PI*(i+1)/24)*rad,COPPER,1.8)
			continue
		var area:=rect.intersection(map_box)
		draw_rect(area,Color("d7bd99") if record.indoors else Color("e2d0ad"))
		draw_rect(area,Color("927555"),false,1.25)
		var ridge:=Vector2(0,half.y*.77)
		if record.mesh=="hall" and map_box.encloses(rect):
			draw_arc(p,half.x*.86,0,TAU,31,COPPER,2,true)
			draw_circle(p,half.x*.18,COPPER)
		else:
			_ink_segment(p-ridge,p+ridge,Color("a88660"),1.5)
			for sign_y in [-1,1]:
				for sign_x in [-1,1]:_ink_segment(p+ridge*sign_y,p+half*Vector2(sign_x,sign_y),Color("a88660"),1.2)
		if record.indoors:
			var edge:=Vector2(0,half.y).rotated(-record.angle)
			_ink_segment(p+edge-Vector2(1.95,0)*map_scale,p+edge+Vector2(1.95,0)*map_scale,JADE,4)
	_ink_segment(_xy([13,0,-112]),_xy([13,0,34]),SEA,3.6*map_scale)
	for z in [-79,-24,4,27]:
		_ink_segment(_xy([10,0,z]),_xy([16,0,z]),Color("9f744e"),2.41*map_scale)
	for key in city.markers:
		if not key.begins_with("basin"):continue
		var p:=_xy(city.markers[key])
		# 直接按本地水池的外缘画石岸，避免在细图上把池沿误认作捷径。
		var radius:float=city.catalog[key].bounds[1][0]*map_scale
		if map_box.grow(-radius-1.).has_point(p):
			draw_circle(p,radius,Color("a98962"))
			draw_circle(p,radius-.815*map_scale,SEA)
			draw_arc(p,radius*.51,0,TAU,24,PARCHMENT,1.45,true)
			draw_circle(p,.49*map_scale,INK)

func _map() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("123c3de6"))
	map_box=Rect2(50,94,size.x-100,size.y-218)
	_paper(map_box,PAPER,12)
	var nav=host.way
	var city: Dictionary=host.city.city
	var pos: Vector3=host.pawn.position-host.city.ORIGIN
	var title:=["北庭全境","邻近道路","市街与门庭","街角细部"]
	map_scale=minf(map_box.size.x/2630.0,map_box.size.y/3060.0)*[1.0,4.2,14.4,30.4][zoom_step]
	map_focus=Vector2(801,-651) if zoom_step==0 else Vector2(pos.x,pos.z)
	avoid.clear()
	map_names=0
	_laurel(Vector2(67,51),1.18,GOLD)
	_text(Vector2(102,60),"桂柱白石城    /    "+title[zoom_step],27,PARCHMENT)
	_text(Vector2(50,60),"上层水道用陶红    谷底石路用青绿    北在上方",20,PARCHMENT,size.x-100,HORIZONTAL_ALIGNMENT_RIGHT)
	if zoom_step>=2:_draw_blocks()
	for lane in ["spring","orchard","valley","north","east"]:
		var points: Array=city.paths[lane]
		var top: bool=lane in ["north","east"]
		for j in range(1,points.size()):
			var a:=_xy(points[j-1])
			var b:=_xy(points[j])
			if top and j==4:_ink_segment(a,b,PAPER,12)
			_ink_segment(a,b,COPPER if top else JADE,4 if top else 3.4)
			if j==4 and top:_ink_segment(a,b,GOLD,1.2)
	if zoom_step>=1:
		for link in nav.links:
			var a:=_xy(nav.graph.get_point_position(link[0]))
			var b:=_xy(nav.graph.get_point_position(link[1]))
			if link[2] in ["桂柱街","归席道","剧场廊","水磨巷","桂叶晾廊","蓄水庭院","北门","东门","西门","南门"] or (zoom_step>=2 and link[2] not in ["北水道","东水道","谷底石路","泉脉小径","桂园支路"]):
				_ink_segment(a,b,Color("b19b75"),1.8)
	for i in range(1,nav.route.size()):
		var a:=_xy(nav.route[i-1])
		var b:=_xy(nav.route[i])
		_ink_segment(a,b,Color("fff9d9"),6.5)
		_ink_segment(a,b,Color("a66a17"),2.2)
	var loc:=_xy(pos)
	draw_circle(loc,14.0,INK)
	_arrow(loc,-host.pawn.yaw,.8,GOLD)
	avoid.append(Rect2(loc-Vector2.ONE*15,Vector2.ONE*30))
	if nav.cue!="free" and not nav.route.is_empty():
		var spot:=_xy(nav.route[-1])
		if map_box.grow(-12).has_point(spot):
			draw_arc(spot,9.4,0,TAU,28,COPPER,3.1,true)
			_tag(spot+Vector2(0,-16),nav.place(nav.cue),COPPER,21)
	for key in ["D36_41","D41_42","under_north","under_east","return","mill","buy","oven","side","table"]:
		if zoom_step<2 and key in ["mill","buy","oven","side","table"]:continue
		var p:=_xy(nav.graph.get_point_position(nav.stops[key]))
		if not map_box.grow(-7).has_point(p):continue
		if p.distance_to(loc)>15:draw_circle(p,4.1,COPPER if key.begins_with("D") else JADE)
		_tag(p+Vector2(0,31),"桂柱城" if key=="return" and zoom_step<2 else Way.PLACE[key],INK,19)
	if zoom_step>=2:
		_tag(_xy(city.markers.basin0)+Vector2(0,6),"蓄水庭院",INK,17)
		for b in city.blocks:_tag(_xy(b.pos)+Vector2(0,6),b.name,INK,16)
	if zoom_step>=3:
		for key in city.notes:
			var note: Dictionary=city.notes[key]
			var spot:=_xy(note.pos)
			if map_box.grow(-11).has_point(spot) and spot.distance_to(loc)>19:
				if key in host.city.journey.seen:_laurel(spot,.58,COPPER)
				else:draw_arc(spot,5.4,0,TAU,18,JADE,2.4,true)
			_tag(_xy(note.pos)+Vector2(0,27),note.title,MUTED,17)
	var y:=map_box.end.y+19
	tap_minus=Rect2(50,y,75,55)
	tap_plus=Rect2(136,y,75,55)
	tap_choose=Rect2(229,y,452,55)
	tap_end=Rect2(size.x-263,y,213,55)
	tap_book=Rect2(703,y,248,55)
	for b in [tap_minus,tap_plus,tap_choose,tap_book,tap_end]:_paper(b,PAPER,8)
	_text(Vector2(78,y+38),"−",27)
	_text(Vector2(164,y+38),"+",27)
	_text(Vector2(250,y+36),"切换路标    /    "+nav.place(nav.cue)+"  ·  %d 米"%roundi(nav.meters),21)
	_text(tap_book.position+Vector2(24,36),"街坊手记    %d / 16    J"%host.city.journey.seen.size(),21)
	_text(tap_end.position+Vector2(31,36),"收起路线图   M",21)
	_text(Vector2(50,size.y-17),"滚轮或上下键缩放    ·    左右键或 Tab 选路    ·    沿双线行走    ·    当前位置海拔 %.1f 米"%host.pawn.position.y,18,PARCHMENT)

func tap_action(p: Vector2) -> bool:
	return interact.has_point(p)

func hit_panel(p: Vector2) -> void:
	if host.menu=="map":
		if tap_minus.has_point(p):magnify(-1)
		if tap_plus.has_point(p):magnify(1)
		if tap_choose.has_point(p):host._key(KEY_TAB,true);host._key(KEY_TAB,false)
		if tap_end.has_point(p):host._show("")
		if tap_book.has_point(p):host._show("book")
	elif host.menu=="book":
		for i in book_rows.size():
			if book_rows[i].has_point(p):
				host.cursor=host.cursor-host.cursor%8+i
				queue_redraw()
				return
		for i in book_controls.size():
			if not book_controls[i].has_point(p):continue
			if i<2:host.cursor=posmod(host.cursor+(8 if i==1 else -8),host.options.size())
			elif i==2:host._choose(host.cursor)
			else:host._show("")
			queue_redraw()
			return
	else:
		for i in hits.size():
			if hits[i].has_point(p):
				if host.menu=="sound" and i<3:host._adjust(i,-1 if p.x<hits[i].get_center().x else 1)
				else:host._choose(i)
				return

func magnify(direction: int) -> void:
	zoom_step=clampi(zoom_step+direction,0,3)
	queue_redraw()
