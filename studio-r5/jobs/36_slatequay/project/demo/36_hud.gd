extends Control

## 随行纸签。地图从同一组街面、门洞和步道取点，避免放大后变成整图贴景。
const PAPER:=Color("f8efda")
const INK:=Color("112f37")
const REED:=Color("24716b")
const SOOT:=Color("34535a")
const SEAL:=Color("9a3522")
const GOLD:=Color("ffc66e")
const BLEACH:=Color("fffaf0")
const WATER:=Color("69998d")
const CHART:=preload("res://demo/36_chart.gd")
var master
var face:=SystemFont.new()
var line:=""
var remaining:=0.
var age:=0.
var timer:=0.
var paper_center:=Vector2.ZERO
var mag:=7.2
var street_data: Array=[]
var marks: Array=[]
var note_index:=-1
var label_positions: Array[Rect2]=[]
var card_rect:=Rect2()
var chart:=CHART.new()
var _box_cache:={}
var _room_points:=[]
var _last_mode:=""
var _measure:=0.0

func install(owner) -> void:
	master=owner
	name="36_埠前纸签"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	face.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","Source Han Sans SC","PingFang SC","WenQuanYi Micro Hei","Arial Unicode MS"])
	face.font_weight=540
	chart.bind(master.area)
	for row in master.area.ground.surfaces:
		var poly:=PackedVector2Array()
		for p in row[2]:
			poly.append(Vector2(p.x,p.z))
		street_data.append([row[0],poly,CHART.bounds(poly)])
	for room in master.area.layout.rooms:
		_room_points.append([room.name,Vector2(room.q[0],room.q[2]),Vector2(room.door[0],room.door[2])])
	marks=[
		["半月埠",Vector2(-6,-26),.5],["听轮石桥",Vector2(80,-24),1.8],["归灯庭",Vector2(0,0),1.13],
		["水轮",Vector2(-18,-49.43),3.1],["听雨廊",Vector2(45,-45),2.11],
		["东侧归程口",Vector2(2038,736),.0],["南侧归程口",Vector2(480,2038),.0],
		["青砖万阶埠",Vector2(20,-11),.0],["垂泉栈道",Vector2(993,1137),.0]]
	for point in master.area.layout.special.landmarks:
		marks.append([point.title,Vector2(point.base[0],point.base[2]),0.0 if point.road.begins_with("fork_") else .235])
	queue_redraw()

func notify(text: String, seconds:=3.26) -> void:
	line=text
	remaining=seconds
	age=0
	queue_redraw()

func _process(delta: float) -> void:
	if not is_instance_valid(master):return
	if remaining>0:
		age+=delta
		remaining=maxf(0,remaining-delta)
	timer+=delta
	_measure+=delta
	if _measure>.042 or _last_mode!=master.mode:
		_measure=0.
		_last_mode=master.mode
		queue_redraw()

func _ink() -> Color:
	return Color.BLACK if master.contrast else INK

func _paper() -> Color:
	return Color("fffdf6") if master.contrast else PAPER

func _teal() -> Color:
	return Color("10473f") if master.contrast else REED

func _rust() -> Color:
	return Color("712516") if master.contrast else SEAL

func _font_size(base: int) -> int:
	var points:=maxi(20,base) if master.compact else base
	return roundi(points*(1.193 if master.contrast else 1.0))

func _text(x: float,y: float, what: String, base: int=22, color:=INK, max_width: float=-1.0, align:=HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var px:=_font_size(base)
	if max_width>0:
		while px>15 and face.get_string_size(what,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>max_width:
			px-=1
	draw_string(face,Vector2(x,y),what,align,max_width,px,color)

func _paper_box(r: Rect2, fill: Color, radius:=11, edge:=Color.TRANSPARENT, border:=0) -> void:
	var id:=str(fill)+":"+str(edge)+":"+str(radius)+":"+str(border)
	if not _box_cache.has(id):
		var style:=StyleBoxFlat.new()
		style.bg_color=fill
		style.set_corner_radius_all(radius)
		style.border_color=edge
		style.set_border_width_all(border)
		_box_cache[id]=style
	draw_style_box(_box_cache[id],r)

func _zone(key: String,r: Rect2) -> void:
	assert(not master.touchzones.has(key),"重复热区 "+key)
	master.touchzones[key]=r

func _chip(cmd: String,r: Rect2,title: String,hot:=false) -> void:
	_zone(cmd,r)
	var over: bool=r.has_point(master.keys.cursor) and not master.keys.using_pad and not master.keys.using_touch
	var active: bool=hot or over
	var c:=_ink() if not active else BLEACH
	_paper_box(r,_teal() if active else _paper(),9,GOLD if active else Color("d4c3a1"),3 if active else 1)
	_text(r.position.x+5,r.get_center().y+8,title,20,c,r.size.x-10,HORIZONTAL_ALIGNMENT_CENTER)

func _emblem(p: Vector2,r: float,c: Color) -> void:
	# 半月印，石阶与埠水各一笔，全部由本区绘制。
	draw_arc(p,r,PI*.13,PI*.87,36,c,2.3,true)
	for j in range(4):
		var dx:=r*(.244+.173*j)
		var y:=p.y+r*(-.686+.307*j)
		draw_line(Vector2(p.x-dx,y),Vector2(p.x+dx,y),c,2.62,true)
	draw_circle(p+Vector2(r*.7,-.62*r),r*.154,c,true,-1,true)

func heading() -> Vector2:
	# 缓存路线按短间隔更新。忽略上次投影留下的短尾，临近路口收短引导，避免切进门框。
	var q: Vector3=master.avatar.global_position-master.area.BASE
	var line36: PackedVector3Array=master.guide
	if line36.size()<2:return Vector2.ZERO
	var far: Vector3=line36[-1]-q
	far.y=0.
	var chosen:=far
	var first: Vector3=line36[1]-q
	first.y=0.
	if first.length()>2.31:
		chosen=first
	else:
		for i in range(2,line36.size()):
			var d: Vector3=line36[i]-q
			d.y=0.
			if d.length()>1.44:
				chosen=d
				break
	if chosen.length()<.08:return Vector2.ZERO
	var simple:=chosen.rotated(Vector3.UP,-master.yaw)
	return Vector2(simple.x,simple.z).normalized()

func _head() -> void:
	var long_ui: bool=master.hints or master.contrast
	var narrow:=size.x<744.
	var rect:=Rect2(28,27,309 if narrow else (392 if long_ui else 245),97 if master.hints else 60)
	_paper_box(rect,_paper(),16,Color("ddca9b"),1)
	draw_circle(Vector2(65,57),23.2,_rust(),true,-1,true)
	_emblem(Vector2(65,57),17,BLEACH)
	_text(98,66,"青砖万阶埠",24,_ink(),117 if narrow else 175)
	if master.hints:
		_text(43,106,master.area.current_goal(),19,_ink(),282 if narrow else 349)
		if master.guide.size()>1:
			var f:=heading()
			var distance:=0.0
			for j in range(1,master.guide.size()):
				distance+=master.guide[j].distance_to(master.guide[j-1])
			if not f.is_zero_approx():
				var e:=f.orthogonal()
				var c:=Vector2(240 if narrow else 316,57)
				draw_colored_polygon(PackedVector2Array([c+f*15,c-f*10+e*10,c-f*5,c-f*10-e*10]),_rust())
				_text(c.x+22,65,("%.1f里"%(distance/500)) if distance>=999 else ("%d米"%roundi(distance)),17,_rust(),71)
	var x:=size.x
	var map_hint: String="Y  埠图" if master.keys.using_pad else ("埠图" if master.keys.using_touch else "M  埠图")
	_chip("map",Rect2(x-(226 if narrow else 238),27,98 if narrow else 110,58),map_hint)
	_chip("menu",Rect2(x-116,27,86,58),"行囊")
	if master.hints:
		var light: String="昼" if master.area.night<.4 else ("暮" if master.area.night<.8 else "夜")
		var status: String="滴雨" if master.area.rain>.03 else ("湿石" if master.area.wetness>.2 else "晴")
		var status_text:=light+"  ·  "+status
		_paper_box(Rect2(x-169,90,139,37),_paper(),9)
		_text(x-155,116,status_text,17,SOOT,113,HORIZONTAL_ALIGNMENT_CENTER)

func _foot() -> void:
	var touch: bool=master.keys.using_touch or DisplayServer.is_touchscreen_available()
	var pad: bool=master.keys.using_pad
	var center:=size.x*.5
	var y:=size.y
	if not master.info.is_empty():
		var text: String=master.info.label
		var hotkey: String="A" if pad else "E"
		if touch:hotkey="取" if master.info.id=="take" else "触"
		var width:=clampf(face.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,_font_size(23)).x+118,216,520)
		var r:=Rect2(center-width*.5,y-141,width,61)
		if touch:r.position.x=size.x-width-47
		_zone("use",r)
		_paper_box(r,_paper(),18,GOLD,2)
		draw_circle(r.position+Vector2(33,30),20.5,_rust(),true,-1,true)
		_text(r.position.x+15,r.position.y+38,hotkey,20,BLEACH,36,HORIZONTAL_ALIGNMENT_CENTER)
		_text(r.position.x+72,r.position.y+39,text,22,_ink(),width-83)
	if not master.second.is_empty():
		var text: String=("" if touch else ("X  " if pad else "F  "))+"细看 · "+master.second.label
		_chip("look",Rect2(size.x*.5-149,y-72,298,57),text)
	elif master.hints and not touch:
		var hint: String="左摇杆  行走     右摇杆  望向     A  动手     X  细看" if pad else "WASD 行走    拖动转镜    Shift 快步    E 动手    F 细看    Esc 行囊"
		if master.compact and not pad:hint="WASD 行走    拖动转镜    E 动手    F 细看    Esc 行囊"
		_paper_box(Rect2(28,y-56,minf(629,size.x-56),36),_paper(),8)
		_text(42,y-31,hint,16,_ink(),minf(596,size.x-84))
	if touch:
		var here: Vector2=master.keys.stick_center if master.keys.touch_left>=0 else Vector2(153,y-156)
		var radius: float=master.keys.TOUCH_RADIUS
		var fast: bool=master.keys.stick.length()>master.keys.TOUCH_FAST
		draw_circle(here,radius+2.,Color(.97,.946,.8,.16),true,-1,true)
		draw_arc(here,radius,0.,TAU,42,GOLD if fast else BLEACH,4.1 if fast else 2.7,true)
		if fast:
			var aim: float=master.keys.stick.angle()
			draw_arc(here,radius+9.,aim-.46,aim+.46,20,BLEACH,2.7,true)
		draw_circle(here+master.keys.stick*(radius-16.),23,GOLD,true,-1,true)
	if remaining>0 and master.mode=="play":
		_note()

func _note() -> void:
	var a:=minf(1.,age/.236)
	var ease:=1.+2.28*pow(a-1.,3.)+1.28*pow(a-1.,2.)
	var w:=clampf(face.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,_font_size(21)).x+74,325.,size.x*.58)
	var wrap:=_font_size(21)
	var lengths:=face.get_multiline_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,w-58,wrap)
	var r:=Rect2(30,size.y-179.-lengths.y+(1.-ease)*29.,w,lengths.y+32.)
	if master.keys.using_touch or size.x<744.:r.position.y=149
	_paper_box(r,_paper(),11)
	draw_line(r.position+Vector2(13,13),Vector2(r.position.x+13,r.end.y-13),_rust(),3.4,true)
	draw_multiline_string(face,r.position+Vector2(31,14+face.get_ascent(wrap)),line,HORIZONTAL_ALIGNMENT_LEFT,w-58,wrap,-1,_ink())

func _menu() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color(.032,.073,.083,.366))
	var choices: Array=master.options()
	var split: bool=master.compact and choices.size()>6
	var rows:=ceili(choices.size()*.5) if split else choices.size()
	var h:=minf(68 if master.compact else 52,(size.y-163.)/rows)
	var width:=minf(size.x-44.,798.) if split else 474.
	var height:=h*rows+139
	var origin:=Vector2((size.x-width)*.5 if split else size.x-width-46,(size.y-height)*.5)
	var r:=Rect2(origin,Vector2(width,height))
	_paper_box(r,_paper(),23,GOLD,2)
	_emblem(origin+Vector2(42,42),24,_rust())
	var ending: bool=master.mode=="rest"
	var label: String="埠边歇脚" if ending else "随行行囊"
	_text(origin.x+83,origin.y+52,label,27,_ink(),309)
	_chip("dismiss",Rect2(r.end.x-103,origin.y+13,75,57),"合")
	var col_width: float=(width-68)*.5 if split else width-56.
	for j in range(choices.size()):
		var q:=Rect2(origin+Vector2(28+(col_width+12)*(j/rows),81+(j%rows)*h),Vector2(col_width,h-4))
		var name36: String=choices[j][1]
		var selected: bool=master.menu_index==j
		_chip(choices[j][0],q,("›  " if selected else "")+name36,selected)
	var helper: String="方向键选择    确认 / A    取消 / B" if split else "↑ ↓  选择     确认 / A     取消 / B"
	if master.keys.using_touch:helper="左侧拖动行走，推到外圈快步。右侧拖动转镜。"
	if ending:helper="记得再来吃一碗。" if master.rest_saved else "存档未完成，仍可继续。"
	if remaining>0:helper=line
	_text(origin.x+27,r.end.y-26,helper,17,INK,width-54,HORIZONTAL_ALIGNMENT_CENTER)

func _draw() -> void:
	if not is_instance_valid(master) or size.x<60:return
	master.touchzones={}
	label_positions.clear()
	card_rect=Rect2()
	if master.mode=="play":
		_head()
		_foot()
	elif master.mode=="map":_map()
	else:_menu()

func open_map() -> void:
	var p: Vector3=master.avatar.global_position-master.area.BASE
	mag=6.86 if Vector2(p.x-50,p.z).length()<125. else .54
	center_map()

func center_map() -> void:
	note_index=-1
	var p: Vector3=master.avatar.global_position-master.area.BASE
	paper_center=Vector2(p.x,p.z)
	if paper_center.length()<130 and mag<9 and mag>4:
		paper_center=Vector2(43,-18)
	queue_redraw()

func frame_trail() -> void:
	note_index=-1
	var rect:=Rect2()
	for i in range(master.guide.size()):
		var q: Vector3=master.guide[i]
		var p:=Vector2(q.x,q.z)
		rect=Rect2(p,Vector2.ZERO) if i==0 else rect.expand(p)
	var narrow:=size.x<744.
	var drawable:=size-Vector2(120,368 if narrow else 298)
	mag=clampf(minf(drawable.x/maxf(rect.size.x,1.),drawable.y/maxf(rect.size.y,1.)),.109,8.7)
	paper_center=rect.get_center()-Vector2(0.,47./mag)
	queue_redraw()

func browse_note(direction:=1) -> void:
	var count: int=master.area.notes.size()
	if count==0:return
	note_index=posmod(note_index+direction,count) if note_index>=0 else (count-1 if direction<0 else 0)
	var row: Dictionary=master.area._stories[master.area.notes[note_index]]
	paper_center=Vector2(row.q[0],row.q[2])
	mag=8.45 if paper_center.length()<170. else 1.25
	queue_redraw()

func drag_map(pixels: Vector2) -> void:
	if pixels.is_zero_approx():return
	paper_center=(paper_center-pixels/mag).clamp(Vector2(-2048,-2048),Vector2(2048,2048))
	queue_redraw()

func zoom_map(factor: float) -> void:
	mag=clampf(mag*factor,.117,26.)
	if mag<.266 and factor<1.:
		paper_center=Vector2(950,946)
	queue_redraw()

func _xy(p: Vector2) -> Vector2:
	return (p-paper_center)*mag+size*.5

func _path(points: Array, color: Color, width: float) -> void:
	var pts:=PackedVector2Array()
	for p in points:
		pts.append(_xy(p))
	if pts.size()>=2:draw_polyline(pts,color,width,true)

func _cartography() -> void:
	chart.water(self)
	# 走远时仍可辨别河道和山脊，不把整片地址框当成已修道路。
	for link in master.area.layout.links:
		var pts:=[]
		for point in link[4]:pts.append(Vector2(point[0],point[2]))
		if link[3]=="岩街" and mag<5.:
			for j in range(1,pts.size()):
				var off: Vector2=(pts[j]-pts[j-1]).normalized().orthogonal()
				if j%4==0 and _xy(pts[j]).distance_to(size*.5)<size.x*.65:
					draw_line(_xy(pts[j])-off*9*mag,_xy(pts[j])-off*(16+cos(j)*3)*mag,Color("9d987f"),1.36,true)
		_path(pts,SOOT,maxf(4.,5.38*mag))
		_path(pts,BLEACH,maxf(2.,4.51*mag))
	if mag>.671:
		for mode in [0,1]:
			for ground in street_data:
				if (ground[0]=="桥上")!=(mode==1):continue
				if not chart.extent.intersects(ground[2],true):continue
				var pts:=PackedVector2Array()
				for u in ground[1]:pts.append(_xy(u))
				var tint: Color={"桥下":WATER,"石阶":Color("b2b8a9"),"木廊":Color("d4a36d"),"扇埠":Color("97ac9c"),"桥上":Color("ebbc82")}.get(ground[0],BLEACH)
				if Geometry2D.triangulate_polygon(pts).size()>0:
					draw_colored_polygon(pts,tint)
				if mag>3.0 and ground[0] in ["石阶","扇埠","桥上","木廊"]:
					draw_line(pts[0],pts[1],SOOT,1.,true)
					if ground[0]=="扇埠":draw_line(pts[1],pts[2],SOOT,.87,true)
	chart.foreground(self)
	if mag>.25:
		for stop in master.area.layout.special.landmarks:
			var town:=_xy(Vector2(stop.base[0],stop.base[2]))
			var rim:=clampf(2.68*mag,4.6,13.)
			draw_circle(town,rim+1,BLEACH,true,-1,true)
			_emblem(town,rim,_rust())
	if mag>6.:
		for one in master.area.layout.story:
			var c:=_xy(Vector2(one.q[0],one.q[2]))
			draw_circle(c,4.33,SOOT,true,-1,true)
			if one.id in master.area.notes:draw_circle(c,2.86,GOLD,true,-1,true)

func _map() -> void:
	var narrow:=size.x<744.
	draw_rect(Rect2(Vector2.ZERO,size),Color("e5ddc1"))
	for i in range(22):
		var pts:=PackedVector2Array()
		for j in range(32):
			var t:=float(j)/31
			pts.append(Vector2(size.x*t,i*45.-54.+21.*sin(t*8.+i*.37)+5.*sin(t*24.+i*.19)))
		draw_polyline(pts,Color("d6ceb0"),.86,true)
	_cartography()
	var route:=[]
	for v in master.guide:
		route.append(Vector2(v.x,v.z))
	_path(route,_rust(),3.22)
	var goal: Vector3=master.area.goal_position()-master.area.BASE
	var target:=_xy(Vector2(goal.x,goal.z))
	draw_circle(target,11.12,BLEACH,true,-1,true)
	draw_circle(target,7.4,_rust(),true,-1,true)
	var actual: Vector3=master.avatar.global_position-master.area.BASE
	var p:=_xy(Vector2(actual.x,actual.z))
	var d:=Vector2(-sin(master.yaw),-cos(master.yaw))
	var s:=d.orthogonal()
	draw_circle(p,15.,BLEACH,true,-1,true)
	draw_colored_polygon(PackedVector2Array([p+d*19,p-d*9+s*10,p-d*4,p-d*9-s*10]),INK)
	var have_notes: bool=not master.area.notes.is_empty()
	var show_note: bool=note_index>=0 and note_index<master.area.notes.size()
	var blocked:=[Rect2(20,20,215 if narrow else 421,107),Rect2(size.x-339,20,325,134),Rect2(p-Vector2.ONE*22,Vector2.ONE*44),
		Rect2(target-Vector2.ONE*16,Vector2.ONE*32)]
	var entry36: Dictionary={}
	if have_notes and not show_note:blocked.append(Rect2(25,119,292,70))
	if show_note:
		entry36=master.area._stories[master.area.notes[note_index]]
		var font_px:=_font_size(20)
		var body_height:=face.get_multiline_string_size(entry36.text,HORIZONTAL_ALIGNMENT_LEFT,351,font_px).y
		card_rect=Rect2(26,130,398,body_height+155.)
		blocked.append(card_rect.grow(5))
		var marker:=_xy(Vector2(entry36.q[0],entry36.q[2]))
		draw_arc(marker,19,0.,TAU,41,_rust(),2.83,true)
		blocked.append(Rect2(marker-Vector2.ONE*23,Vector2.ONE*46))
	var names:=marks.duplicate()
	if mag>=4:
		for entry in _room_points:names.append([entry[0],entry[1],4.])
	for row in names:
		if mag<row[2] or (row[0]=="青砖万阶埠" and mag>1.05):continue
		var anchor:=_xy(row[1])
		var width:=_font_size(17)*String(row[0]).length()+24
		for offset in [Vector2(-width*.5,11),Vector2(-width*.5,-46),Vector2(17.,-18.)]:
			var r:=Rect2(anchor+offset,Vector2(width,35))
			if not Rect2(15,16,size.x-30,size.y-120).encloses(r):continue
			var ok:=true
			for avoid in blocked:
				if r.grow(4).intersects(avoid):ok=false
			if not ok:continue
			draw_line(anchor,r.get_center(),SOOT,1.13,true)
			_paper_box(r,_paper(),5)
			_text(r.position.x+7,r.position.y+24,row[0],17,_ink(),width-14,HORIZONTAL_ALIGNMENT_CENTER)
			blocked.append(r)
			label_positions.append(r)
			break
	_paper_box(Rect2(26,26,203 if narrow else 398,92),_paper(),13)
	if not narrow:_emblem(Vector2(65,68),23,_rust())
	_text(40 if narrow else 101,66,"青砖万阶埠   北 ↑",25,INK,176 if narrow else 308)
	_text(40 if narrow else 101,97,"街巷手记  %d / %d"%[master.area.notes.size(),master.area.layout.story.size()],18,SOOT,176 if narrow else 308)
	if show_note:
		_paper_box(card_rect,_paper(),13,GOLD,2)
		_text(46,card_rect.position.y+42,entry36.title,22,_rust(),244)
		_text(300,card_rect.position.y+42,"%d / %d"%[note_index+1,master.area.notes.size()],18,_ink(),99,HORIZONTAL_ALIGNMENT_RIGHT)
		var px:=_font_size(20)
		draw_multiline_string(face,Vector2(49,card_rect.position.y+63+face.get_ascent(px)),entry36.text,HORIZONTAL_ALIGNMENT_LEFT,351,px,-1,_ink())
		_chip("previous",Rect2(46,card_rect.end.y-70,112,56),"上页")
		_chip("look",Rect2(168,card_rect.end.y-70,112,56),"下页")
		_chip("close_note",Rect2(290,card_rect.end.y-70,112,56),"合上")
	elif have_notes:
		_chip("look",Rect2(26,130,252,56),"X  翻看街巷手记" if master.keys.using_pad else ("翻看街巷手记" if master.keys.using_touch else "F  翻看街巷手记"))
	_chip("in",Rect2(size.x-328,28,61,58),"＋")
	_chip("out",Rect2(size.x-254,28,61,58),"－")
	_chip("center",Rect2(size.x-179,28,69,58),"寻我")
	_chip("map",Rect2(size.x-97,28,69,58),"合图")
	var title: String="择路  ·  "+master.area.trail_title()
	if master.keys.using_pad:title="十字键 ↑  "+title
	elif not master.keys.using_touch:title="N  "+title
	_chip("trail",Rect2(size.x-286,size.y-84,258,58),title)
	var footer:=minf(584.,size.x-339.)
	var guide: String="朱线指路 · 茶色为屋" if narrow else "拖动移图   ·   滚轮或肩键缩放   ·   朱线指路，茶色为屋"
	if master.keys.using_touch:guide="拖动移图 · 朱线指路" if narrow else "拖动移图   ·   ＋ 和 － 缩放   ·   朱线指路，茶色为屋"
	if mag>=12.:guide="门口留白 · 圆灶长案" if narrow else "门口留白可进屋   ·   圆灶、长案与街边实物随放大显现"
	_paper_box(Rect2(27,size.y-78,footer,46),_paper(),8)
	_text(41,size.y-47,guide,18,SOOT,footer-28)
	var units:=5. if mag>13. else (10. if mag>4 else (30. if mag>1.33 else (100. if mag>.5 else 250.)))
	var width_m:=units*mag
	var a:=Vector2(size.x-width_m-43,115)
	_paper_box(Rect2(a.x-111,95,width_m+126,39),_paper(),7)
	draw_polyline(PackedVector2Array([a+Vector2.UP*6,a,a+Vector2(width_m,0),a+Vector2(width_m,-6)]),INK,2.36,true)
	_text(a.x-101,a.y+8,"%d 米"%int(units),17,_ink(),88,HORIZONTAL_ALIGNMENT_RIGHT)
