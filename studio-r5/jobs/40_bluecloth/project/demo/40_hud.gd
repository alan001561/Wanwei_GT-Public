extends Control
## 本地演示层独占。地图直接描摹三街、实际支路、入户空间和当前行程。
const Paths=preload("res://districts/glass_deep/40_bluecloth/40_paths.gd")
const Life=preload("res://districts/glass_deep/40_bluecloth/40_life.gd")
const Face=preload("res://districts/glass_deep/40_bluecloth/40_type.gd")
const CREAM:=Color("fff0c8")
const GOLD:=Color("f6c26e")
const JADE:=Color("9ee6da")
const BLUE:=Color("142536")
const SHADOW:=Color("091321")
const PAPER:=Color("ecdfbd")
const INK:=Color("203645")
const SEA:=Color("22585c")
const RED:=Color("993e2b")
var game
var face:Font
var strong:Font
var brush:Font
var toast:=""
var life_time:=0.
var full_contrast:=false
var map_open:=false
var chart_center:=Vector2.ZERO
var ppm:=7.8
var focus_ring:=false
var now:=0.
var active_note:=""
var current_prompt:=""
var redraw_time:=0.
var show_help:=true
var intro:=16.
var layout_width:=1440.
var map_labels: Array[Rect2]=[]
var caption_count:=0
var touch_regions:={}
var menu:PanelContainer
var menu_buttons:Array[Button]=[]
var menu_title:Label
var menu_mode:=""
var tray:VBoxContainer
var button_index:=0
var pad_mode:=false
var last_annotated:=PackedStringArray()

func compact() -> bool:
	return size.x<1240. or size.y<750.

func small_type() -> int:
	return 19 if compact() else 16

func initialize(controller) -> void:
	game=controller
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	face=Face.font(false,false)
	strong=Face.font(false,true)
	brush=Face.font(true,true)
	clip_contents=true
	_build_menu()
	set_process(true)

func _build_menu() -> void:
	menu=PanelContainer.new()
	menu.name="40_行囊"
	menu.custom_minimum_size=Vector2(388,0)
	menu.add_theme_stylebox_override("panel",_style(Color("142636"),Color("947453"),18,22))
	add_child(menu)
	tray=VBoxContainer.new()
	tray.add_theme_constant_override("separation",9)
	menu.add_child(tray)
	menu_title=Label.new()
	menu_title.add_theme_font_override("font",brush)
	menu_title.add_theme_font_size_override("font_size",35)
	menu_title.add_theme_color_override("font_color",CREAM)
	menu_title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	tray.add_child(menu_title)
	menu.hide()

func _style(bg:Color,border:Color,rounding:int,pad:int) -> StyleBoxFlat:
	var style:=StyleBoxFlat.new()
	style.bg_color=bg
	style.border_color=border
	style.set_border_width_all(1)
	style.set_corner_radius_all(rounding)
	style.set_content_margin_all(pad)
	return style

func dialog(mode:String) -> void:
	menu_mode=mode
	for b:Button in menu_buttons:
		tray.remove_child(b)
		b.queue_free()
	menu_buttons.clear()
	if mode=="":
		menu.hide()
		queue_redraw()
		return
	var labels:=[]
	var preferences:=[["高对比提示　"+("开" if full_contrast else "关"),"contrast"],["减弱镜头起伏　"+("开" if game.walker.reduced_motion else "关"),"steady"],["声音　"+("关" if game.mixer.silent else "开"),"mute"],["细节　"+("轻量" if game.district.low_detail else "完整"),"detail"]]
	var small:bool=compact() or game.touch_enabled
	tray.add_theme_constant_override("separation",6 if small else 9)
	if mode=="end":
		menu_title.text="在避雨坪歇下"
		labels=[["保存并结束本地旅程","finish"],["继续漫步","close"]]
	elif mode=="fresh":
		menu_title.text="另起一程"
		labels=[["保留旧档并从坪边出发","fresh"],["回到当前旅程","close"]]
	elif mode=="settings":
		menu_title.text="行街偏好"
		labels=[["回到行囊","back"]]+preferences+[[("让雨歇下" if game.district.life.state.raining else "再来一场细雨"),"rain"],["切换天光与暮夜","night"]]
	else:
		menu_title.text="靛雨灯街"
		labels=[["继续漫步","close"],["写一份归程记录","save"],["读回最近的完整记录","load"],["另起一程","new"]]
		labels.append_array([["行街偏好与天气","settings"]] if small else preferences)
		labels.append(["行走与交互说明","help"])
	button_index=0
	for row in labels:
		var b:=Button.new()
		b.text=row[0]
		b.custom_minimum_size=Vector2(0.,63. if small else 45.)
		b.focus_mode=Control.FOCUS_ALL
		b.add_theme_font_override("font",strong)
		b.add_theme_font_size_override("font_size",21)
		b.add_theme_color_override("font_color",Color("f7ecd3"))
		b.add_theme_color_override("font_focus_color",SHADOW)
		b.add_theme_color_override("font_hover_color",SHADOW)
		b.add_theme_color_override("font_pressed_color",SHADOW)
		b.add_theme_stylebox_override("normal",_style(Color("233b48"),Color("3d5760"),8,7))
		b.add_theme_stylebox_override("hover",_style(JADE,CREAM,8,7))
		b.add_theme_stylebox_override("focus",_style(GOLD,CREAM,8,7))
		b.add_theme_stylebox_override("pressed",_style(CREAM,GOLD,8,7))
		b.pressed.connect(game.menu_action.bind(row[1]))
		tray.add_child(b)
		menu_buttons.append(b)
	for i in menu_buttons.size():
		var b:=menu_buttons[i]
		b.focus_neighbor_top=menu_buttons[posmod(i-1,menu_buttons.size())].get_path()
		b.focus_neighbor_bottom=menu_buttons[(i+1)%menu_buttons.size()].get_path()
	menu.show()
	menu.reset_size()
	menu.position=(size-menu.get_combined_minimum_size())*.5
	menu_buttons[0].grab_focus()
	queue_redraw()

func message(text:String,secs:=3.65) -> void:
	toast=text
	life_time=secs
	queue_redraw()

func set_map(enabled:bool) -> void:
	map_open=enabled
	if enabled:
		var pos:Vector3=game.walker.position
		if absf(pos.x)<69. and pos.z> -67. and pos.z<14.:
			chart_center=Vector2(0.,-26.5)
			ppm=clampf(minf((size.x-230.)/132.,(size.y-251.)/77.),4.2,8.3)
		else:
			chart_center=Vector2(pos.x,pos.z)
			ppm=.61
		show_help=false
	else:show_help=true
	queue_redraw()

func zoom(by:float,around:=Vector2(-1,-1)) -> void:
	if around.x<0.:around=size*.5
	var old:=ppm
	ppm=clampf(ppm*by,.085,29.)
	chart_center+=(around-size*.5)*(1./old-1./ppm)
	queue_redraw()

func overview() -> void:
	# 只按行程与实景占用计算，不用整个加载边界代替内容。上下留题栏，右侧避开触控。
	var extent:=Rect2(Vector2(-66.,-128.),Vector2(132.,140.))
	for route:Dictionary in game.district.floor_data.trails:
		for p:Vector3 in route.p:extent=extent.expand(Vector2(p.x,p.z))
	for gate in Paths.GATES.values():
		var pos:Vector3=gate[0]
		extent=extent.expand(Vector2(pos.x,pos.z))
	var margin:=112. if game.touch_enabled else 0.
	ppm=minf((size.x-258.-margin)/extent.size.x,(size.y-300.)/extent.size.y)
	chart_center=extent.get_center()+Vector2(margin*.5/ppm,0.)
	queue_redraw()

func pan(delta:Vector2) -> void:
	chart_center-=delta/ppm
	chart_center.x=clampf(chart_center.x,-2073.,454.)
	chart_center.y=clampf(chart_center.y,-732.,2085.)
	queue_redraw()

func _process(dt:float) -> void:
	if game==null or not is_instance_valid(game.walker):return
	now+=dt
	life_time=maxf(0.,life_time-dt)
	intro=maxf(0.,intro-dt)
	redraw_time-=dt
	if menu.visible:
		menu.position=(size-menu.size)*.5
	if redraw_time<=0.:
		redraw_time=.057 if not map_open else .113
		queue_redraw()

func _text(p:Vector2,s:String,px:int,color:Color,kind:Font=null,shadow:=true,align:=0) -> void:
	if kind==null:kind=face
	var where:=p
	var w:=kind.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	if align==1:where.x-=w*.5
	elif align==2:where.x-=w
	where=where.round()
	if shadow:draw_string_outline(kind,where,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,6 if full_contrast else 4,SHADOW)
	draw_string(kind,where,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func _plate(rect:Rect2,bg:Color,border:Color,rad:=9) -> void:
	draw_style_box(_style(bg,border,rad,0),rect)

func _mark(p:Vector2,r:float,color:Color,filled:=true) -> void:
	var corners:=PackedVector2Array([p+Vector2.UP*r,p+Vector2.RIGHT*r*.77,p+Vector2.DOWN*r,p+Vector2.LEFT*r*.77,p+Vector2.UP*r])
	if filled:draw_colored_polygon(corners,color)
	else:draw_polyline(corners,color,2.2,true)

func _flower(p:Vector2,r:float,c:Color) -> void:
	for j in 6:
		var u:=Vector2.UP.rotated(j*TAU/6.)
		var v:=u.orthogonal()
		draw_polyline(PackedVector2Array([p+u*r*.22,p+u*r*.61+v*r*.237,p+u*r,p+u*r*.61-v*r*.237,p+u*r*.22]),c,1.64,true)
	draw_circle(p,r*.113,c)

func _draw() -> void:
	if game==null or game.district==null or game.walker==null:return
	layout_width=size.x
	touch_regions.clear()
	if game.no_interface:return
	if map_open:
		_chart()
		return
	if menu.visible:
		draw_rect(Rect2(Vector2.ZERO,size),Color(0.022,0.05,0.092,.44))
		return
	if not show_help:
		_manual()
		return
	var s:Dictionary=game.district.life.state
	var player:Vector3=game.walker.position
	var head:String=game.heading_text()
	var left:=Vector2(41.,46.)
	if full_contrast:_plate(Rect2(17,12,432,125),SHADOW,GOLD)
	_flower(left,17.5,GOLD)
	_text(left+Vector2(31.,9.),head,31,CREAM,brush)
	var weather:="细雨" if s.rain>.4 else "雨歇" if s.damp>.15 else "晴明"
	var hour:="天光" if s.night<.33 else "薄暮" if s.night<.61 else "灯夜"
	_text(left+Vector2(-10.,49.),"北庭  ·  "+weather+"     "+hour+"    "+str(s.notes.count(true))+" / 12 旧事",19,JADE,strong)
	if game.guide.target!=4:_bearing(player)
	if game.guide.target==0 and s.stage==4:
		var fill:=float(s.dry)
		draw_line(Vector2(33,135),Vector2(244,135),SHADOW,9.)
		draw_line(Vector2(33,135),Vector2(33+211*fill,135),JADE,5.)
		var dry:="晾伞  %d%%"%floori(fill*100.)
		if s.raining:dry="雨未停 · 先让雨歇下"
		_text(Vector2(33,122),dry,18,CREAM,strong)
	var bottom:=size.y-49.
	var prompt:String=game.current_prompt()
	current_prompt=prompt
	if not prompt.is_empty():
		var key:="A" if pad_mode else "E"
		if game.touch_enabled:key="触"
		var length:=strong.get_string_size(prompt,HORIZONTAL_ALIGNMENT_LEFT,-1,23).x+91.
		var rect:=Rect2(Vector2(size.x*.5-length*.5,bottom-79),Vector2(length,55.))
		_plate(rect,Color("16283cf2"),GOLD,25)
		var c:=rect.position+Vector2(34.,27.5)
		draw_circle(c,17.3,GOLD)
		_text(c+Vector2(0.,7.4),key,20,SHADOW,strong,false,1)
		_text(rect.position+Vector2(63.,35.),prompt,23,CREAM,strong,false)
		touch_regions["use"]=rect.grow(12.)
	if life_time>0.:
		var pop:=1.-pow(1.-clampf((3.65-life_time)*5.,0.,1.),3.)
		var h:=bottom-123.-pop*8.
		var font_size:=22 if toast.length()<38 else 19
		var available:=size.x-(630. if game.touch_enabled else 80.)
		var caption:=PackedStringArray()
		var words:=""
		for ch in toast:
			if not words.is_empty() and face.get_string_size(words+ch,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>available:
				caption.append(words)
				words=""
			words+=ch
		caption.append(words)
		for i in caption.size():
			var at:=h-30.*(caption.size()-1-i)
			var caption_w:=face.get_string_size(caption[i],HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
			if full_contrast:_plate(Rect2((size.x-caption_w)*.5-11.,at-24.,caption_w+22.,30.),SHADOW,SHADOW,6)
			_text(Vector2(size.x*.5,at),caption[i],font_size,CREAM,face,true,1)
	if game.touch_enabled:
		_touch()
	else:
		var tip:="左摇杆 行走    右摇杆 环顾    A 互动    Y 街图    ≡ 行囊" if pad_mode else "WASD 行走    拖动 环顾    E 互动    Q 切换    U 伞    M 街图    Esc 行囊"
		if intro<=0. and not pad_mode:tip="M 街图     G 寻路     H 操作"
		if full_contrast:_plate(Rect2(21,bottom-29,780 if intro>0. else 394,45),SHADOW,Color("435e65"))
		_text(Vector2(33.,bottom),tip,18,CREAM,strong)
	if s.stage in [2,3,5]:
		var object:="撑伞" if s.cloth[1] else "收伞"
		if s.stage==3:object+="    热食在手"
		if s.stage==5:object+="    桂花回礼"
		_text(Vector2(size.x-35.,bottom-(202. if game.touch_enabled else 12.)),object,20,GOLD,strong,true,2)

func _bearing(p:Vector3) -> void:
	var route=game.guide
	if route.route.is_empty():
		_text(Vector2(size.x-36.,54.),route.title,23,CREAM,strong,true,2)
		_text(Vector2(size.x-36.,84.),"走回巷心，续接引路",18,GOLD,face,true,2)
		return
	var angle:float=atan2(route.aim.x-p.x,-(route.aim.z-p.z))+game.walker.yaw
	var c:=Vector2(size.x-66.,63.)
	var d:=Vector2.UP.rotated(angle)
	draw_circle(c,30.,Color("102433ea"))
	draw_arc(c,31.,0.,TAU,48,GOLD,1.6,true)
	for j in 4:
		var v:=Vector2.UP.rotated(j*PI*.5)
		draw_line(c+v*23.,c+v*27.,CREAM,1.8,true)
	draw_colored_polygon(PackedVector2Array([c+d*21.,c-d*10.+d.orthogonal()*10.,c-d*4.,c-d*10.-d.orthogonal()*10.]),GOLD)
	var dist:float=route.remaining
	var text_dist:="%.1f 公里"%(dist/1000.) if dist>1000. else "%d 米"%ceili(dist)
	var top_right:=c-Vector2(48.,4.)
	if full_contrast:_plate(Rect2(top_right-Vector2(366.,33.),Vector2(375.,78.)),SHADOW,GOLD)
	_text(top_right,route.title,23,CREAM,strong,true,2)
	_text(top_right+Vector2(0,29),text_dist+"   ·   "+("肩后" if game.walker.user_view else "近看"),18,GOLD,face,true,2)

func _manual() -> void:
	var pos:=size*.5-Vector2(342.,285.)
	_plate(Rect2(pos,Vector2(684.,570.)),BLUE,GOLD,20)
	_text(pos+Vector2(40.,61.),"行街小笺",36,GOLD,brush,false)
	var rows:=[
		["移动与走快","WASD 或左摇杆，Shift 或左杆按下"],
		["环顾与视角","鼠标拖动或右摇杆，C 切换肩后远近"],
		["近处互动","E 或 A，Q 或 X 切换附近实物"],
		["伞与天气","U 或 B 开合，T 晴雨，N 暮夜"],
		["街图","M 或 Y，滚轮缩放，F 归中，Tab 全图"],
		["引路","G 或右肩键，邀约、两口、返程、漫游"],
		["归程","F5 另存，F9 读取，在避雨坪可存退"],
		["舒适设置","Esc 行囊，L 细节，V 对比，B 静音"],
		["触屏","左半屏走，右半屏看，点按下方操作"],
		["回到街上","H、Esc 或手柄 B，触摸点任意处"]]
	for i in rows.size():
		var y:=114.+i*47.
		_text(pos+Vector2(42.,y),rows[i][0],20,JADE,strong,false)
		_text(pos+Vector2(202.,y),rows[i][1],20,CREAM,face,false)

func _touch() -> void:
	var p:Vector2=game.touch_origin if game.walk_finger>=0 else Vector2(134.,size.y-126.)
	draw_circle(p,68.,Color("1425366f"))
	draw_arc(p,67.,0.,TAU,48,JADE,2.,true)
	draw_circle(p+game.touch_axis*48.,23.,Color("f7dda9dd"))
	var actions:=[["chart","图"],["guide","路"],["fold","伞"],["pick","换"],["menu","选"],["camera","镜"]]
	for i in actions.size():
		var at:=Vector2(size.x-74.-(i%3)*91.,size.y-93.-floori(i/3.)*88.)
		draw_circle(at,35.,Color("142536d6"))
		draw_arc(at,34.,.0,TAU,32,GOLD,1.9,true)
		_text(at+Vector2(0,9),actions[i][1],24,CREAM,strong,false,1)
		touch_regions[actions[i][0]]=Rect2(at-Vector2.ONE*39,Vector2.ONE*78)

func _project(p:Vector3) -> Vector2:
	return size*.5+(Vector2(p.x,p.z)-chart_center)*ppm

func _chart_path(path:PackedVector3Array,color:Color,w:float) -> void:
	if path.size()<2:return
	var pts:=PackedVector2Array()
	for p in path:pts.append(_project(p))
	draw_polyline(pts,color,w,true)

func _map_tag(pos:Vector2,txt:String,tone:Color,px:=18,shift:=true) -> void:
	if not Rect2(30,108,size.x-60,size.y-215).has_point(pos):return
	var w:=strong.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var shape:=Vector2(w+14.,px+12.)
	var offsets:=[Vector2(0,-22),Vector2(0,28),Vector2(w*.5+28.,0.),Vector2(-w*.5-28.,.0),Vector2(0,-41),Vector2(0,42)]
	for dv:Vector2 in offsets if shift else [Vector2.ZERO]:
		var box:=Rect2(pos+dv-shape*.5,shape)
		if box.position.x<16. or box.end.x>size.x-16. or box.position.y<91. or box.end.y>size.y-91.:continue
		if game.touch_enabled and box.intersects(Rect2(size.x-101.,88.,82.,476.)):continue
		if box.intersects(Rect2(_project(game.walker.position)-Vector2.ONE*17.,Vector2.ONE*34.)):continue
		var overlap:=false
		for taken:Rect2 in map_labels:
			if box.intersects(taken.grow(4.)):
				overlap=true
				break
		if overlap:continue
		map_labels.append(box)
		var where:=pos+dv+Vector2(-w*.5,px*.35)
		draw_string_outline(strong,where,txt,HORIZONTAL_ALIGNMENT_LEFT,-1,px,6,PAPER)
		_text(where,txt,px,tone,strong,false)
		last_annotated.append(txt)
		caption_count+=1
		break

func _map_street(x:float,z:float,w:float,d:float) -> void:
	var rect:=Rect2(_project(Vector3(x,0,z)),Vector2(w,d)*ppm)
	draw_rect(rect,Color("fbefcf"))
	if ppm>3.7:draw_rect(rect,Color("ad936776"),false,1.1)

func _mill() -> void:
	var center:=_project(Vector3(0.,-3.81,-100.))
	if not Rect2(Vector2.ZERO,size).grow(48.*ppm+17.).has_point(center):return
	if ppm>1.4:
		var pool:=PackedVector2Array()
		for i in 23:
			var a:=TAU*i/23.
			pool.append(center+Vector2(37.57*cos(a),27.28*sin(a))*ppm)
		draw_colored_polygon(pool,Color("a4bfaf"))
		pool.append(pool[0])
		draw_polyline(pool,Color("457472"),1.55,true)
		var s:=_project(Vector3(-17.97,44.86,-101.65))
		draw_line(s-Vector2.RIGHT*57.*ppm,s,INK,5.2*ppm,true)
		draw_line(s-Vector2.RIGHT*57.*ppm,s,Color("7ca8a0"),3.9*ppm,true)
		for j in 3:
			draw_arc(s,(3.+3.2*j)*ppm,-.47,.68,15,SEA,1.4,true)
	var hub:=_project(game.district.basin.WHEEL)
	var r:=clampf(ppm*7.4,8.,39.)
	draw_circle(hub,r+2.6,PAPER)
	for k in 12:
		var arm:=Vector2.from_angle(TAU*k/12.)
		draw_line(hub+arm*(r*.19),hub+arm*(r*.974),RED,maxf(1.2,r*.052),true)
		draw_line(hub+arm*r,hub+arm*r*1.135,INK,maxf(1.3,r*.076),true)
	draw_arc(hub,r*.93,0.,TAU,36,INK,maxf(1.65,r*.14),true)
	draw_circle(hub,r*.224,RED)
	draw_circle(hub,r*.082,PAPER)
	_map_tag(hub-Vector2.UP*r,"天轮引瀑",SEA,18)

func _chart() -> void:
	map_labels.clear()
	caption_count=0
	last_annotated.clear()
	draw_rect(Rect2(Vector2.ZERO,size),PAPER)
	var p:Vector3=game.walker.position
	var zone=game.district
	var edge_w:=clampf(ppm*.48,1.,4.)
	var atlas:=Rect2(0.,0.,size.x,size.y)
	# 山腹纸纹沿道路的实际外缘描，密线表示石壁，不伪作测量等高线。
	for route:Dictionary in zone.floor_data.trails:
		var path:PackedVector3Array=route.p
		if not atlas.grow(145.).has_point(_project(path[0])) and ppm>8. and (chart_center-Vector2(path[0].x,path[0].z)).length()>3000.:continue
		var trail_width:=maxf(3.2,route.width*ppm)
		_chart_path(path,Color("7f806863"),trail_width+edge_w*4.)
		_chart_path(path,Color("685843"),trail_width+edge_w)
		_chart_path(path,Color("fff4d6"),trail_width)
		if ppm>.33:
			for side in ["left","right"]:
				var bank:PackedVector3Array=route[side]
				for j in range(1,path.size()-1):
					var where:=_project(bank[j])
					if not atlas.grow(20.).has_point(where):continue
					var away:=(_project(bank[j])-_project(path[j])).normalized()
					var lean:=away.orthogonal()
					var size_m:=clampf(ppm*(4.+2.*sin(float(j)*1.352)),2.,18.)
					draw_line(where+away*2.,where+away*size_m+lean*3.,Color("796f5555"),1.6,true)
					if j%3==0:draw_line(where+lean*3.,where+away*(size_m+4.)+lean*5.,Color("796f5561"),1.1,true)
	if ppm<1.6:_map_tag(_project(Vector3.ZERO),"靛雨灯街",INK,25)
	_mill()
	if ppm>.52:
		for lane in Paths.LANES:_map_street(lane[0],-65.,lane[1]-lane[0],77.)
		for span in Paths.CROSS:_map_street(-34.,span[0],68.,span[1]-span[0])
		for quay:Rect2 in Paths.quays():
			_map_street(quay.position.x,quay.position.y,quay.size.x,quay.size.y)
		_map_street(-21.,-53.,42.,9.)
		_map_street(-66.,-19.,132.,8.)
		_map_street(-66.,-22.,7.,3.)
		_map_street(59.,-22.,7.,3.)
		_chart_path(PackedVector3Array([Vector3(-66.,0,-27.25),Vector3(66.,0,-27.25)]),Color("4f8c93"),maxf(1.85,1.48*ppm))
		_chart_path(PackedVector3Array([Vector3(-66.,0,-24.24),Vector3(66.,0,-24.24)]),Color("afab93"),maxf(2.,4.48*ppm))
		if ppm>3.:
			for side:float in [-1.,1.]:
				for j in 4:
					var q:=_project(Vector3(side*(42.+j*4.2),0.,-24.27))
					draw_polyline(PackedVector2Array([q+Vector2(side,-1.)*ppm,q+Vector2.LEFT*side*ppm*.6,q+Vector2(side,1.)*ppm]),INK,1.46,true)
			_map_tag(_project(Vector3(48.5,0.,-26.)), "青石暗沟", SEA,18)
		for lane in Paths.LANES:
			var x:float=lane[0]
			var ends:float=lane[1]
			var rect:=Rect2(_project(Vector3(x,0,-28.)),Vector2(ends-x,6.)*ppm)
			draw_rect(rect,Color("c69663"))
			if ppm>2.7:
				for j in 8:
					var a:=Vector2(rect.position.x,rect.position.y+rect.size.y*(j+.5)/8.)
					draw_line(a,a+Vector2.RIGHT*rect.size.x,Color("7a6449"),1.,true)
			draw_rect(rect,INK,false,1.)
		for house:Dictionary in zone.town.bodies.values():
			var c:=_project(house.center)
			var dim:=Vector2(house.depth,house.width)*ppm
			var rect:=Rect2(c-dim*.5,dim)
			draw_rect(rect,Color("bf9370"))
			draw_rect(rect,INK,false,1.5)
			if ppm>4.:
				draw_line(c+Vector2.UP*dim.y*.46,c+Vector2.DOWN*dim.y*.46,Color("75533e"),1.91)
				for i in 5:
					var a:=rect.position+Vector2(0.,(i+.5)*dim.y/5)
					draw_line(a,a+Vector2.RIGHT*dim.x,Color("77503886"),1.,true)
				var door:=_project(house.door)
				draw_line(door-Vector2.DOWN*1.52*ppm,door+Vector2.DOWN*1.52*ppm,CREAM,maxf(2.,ppm*.63),true)
				draw_circle(door,3.8,SEA)
		if ppm>5.:
			for i in Life.STOPS.size():
				var loc:Array=Life.STOPS[i]
				var q:=_project(Vector3(loc[0],0.,loc[1]))
				draw_circle(q,6.,INK)
				draw_circle(q,4.,GOLD if zone.life.state.lamps[i] else PAPER)
				if not zone.life.state.lamps[i]:draw_line(q-Vector2.ONE*3.,q+Vector2.ONE*3.,INK,1.2)
			for i in Life.TALES.size():
				var loc:Array=Life.TALES[i]
				var q:=_project(Vector3(loc[0],0.,loc[1]))
				_mark(q,5.87,RED,not zone.life.state.notes[i])
	if game.guide.target!=4:
		_chart_path(game.guide.route,PAPER,7.)
		_chart_path(game.guide.route,RED,3.47)
		_mark(_project(game.guide.point),12.,RED)
		_map_tag(_project(game.guide.point),game.guide.title,RED,19)
	for id:String in Paths.GATES:
		var g:Array=Paths.GATES[id]
		var a:=_project(g[0])
		_mark(a,9.,INK,false)
		_map_tag(a,g[3],INK,22)
	var q0:=_project(Vector3(0,0,7))
	draw_circle(q0,6.64,SEA)
	_map_tag(q0,"避雨坪",SEA,18)
	if ppm<1.6:
		for route:Dictionary in zone.floor_data.trails:
			var label:String={"w0":"石苔埠","w1":"雾蚀崖","w2":"缠溪栈","s0":"雨梁峪","s1":"篷渡长阶","aqueduct":"引水旧渠","gallery":"听水上廊"}[route.id]
			_map_tag(_project(route.p[route.p.size()/2]),label,SEA,18)
	else:
		for r in Paths.ROOMS:
			_map_tag(_project(zone.town.bodies[r[5]].center),r[4],INK,18)
		for j in 3:
			_map_tag(_project(Vector3((j-1)*27.5,0,-59)),Paths.STREETS[j],SEA,21,false)
		if ppm>9.:
			for i in Life.TALES.size():
				var loc:Array=Life.TALES[i]
				_map_tag(_project(Vector3(loc[0],0.,loc[1])),loc[2],RED,small_type())
			for i in Life.STOPS.size():
				var loc:Array=Life.STOPS[i]
				_map_tag(_project(Vector3(loc[0],0.,loc[1])),zone.life.lamp_names[i],INK,small_type())
	var here:=_project(p)
	var facing:=Vector2.UP.rotated(-game.walker.yaw)
	draw_circle(here,13.,CREAM)
	draw_colored_polygon(PackedVector2Array([here+facing*21.,here-facing*12.+facing.orthogonal()*11.,here-facing*6.,here-facing*12.-facing.orthogonal()*11.]),SEA)
	draw_rect(Rect2(0,0,size.x,87.),Color("faf0d7"))
	draw_line(Vector2(28,85.),Vector2(size.x-28,85.),Color("907b51"),1.9)
	_flower(Vector2(50.,44.),20.,RED)
	_text(Vector2(83.,56.),"北庭 · 靛雨灯街",32,INK,brush,false)
	var layer:="下穿" if p.y< -1. and absf(p.x)<65. and p.z> -28. and p.z< -22. else "行路"
	_text(Vector2(size.x*.5,54.),"北 ↑       岛内高程 %d 米      %s"%[roundi(p.y+Paths.ORIGIN.y),layer],20,SEA,strong,false,1)
	var keys:="右侧收图与换路" if game.touch_enabled else "Y  收图    ·    X  换引路" if pad_mode else "M  收图    ·    G  换引路"
	_text(Vector2(size.x-34.,54.),keys,20,INK,strong,false,2)
	draw_rect(Rect2(0,size.y-86.,size.x,86.),Color("faf0d7"))
	_text(Vector2(36.,size.y-49.),"引路  "+game.guide.title,21,RED,strong,false)
	var method:="拖动阅图   ± 缩放   位 归中   全 总图" if game.touch_enabled else "左杆阅图   肩键缩放   A 归中   Back 总图" if pad_mode else "拖动阅图   滚轮或 ± 缩放   F 归中   Tab 总图"
	_text(Vector2(36.,size.y-19.),method+"    菱形旧事    圆点灯位",18,INK,face,false)
	var meters:=10. if ppm>6. else 50. if ppm>1.4 else 100. if ppm>.71 else 250. if ppm>.2 else 500.
	var a:=Vector2(size.x-56.-ppm*meters,size.y-31.)
	draw_line(a,a+Vector2.RIGHT*ppm*meters,INK,3.)
	for i in [0,1]:
		var t:Vector2=a+Vector2.RIGHT*float(i)*ppm*meters
		draw_line(t-Vector2.UP*4.,t+Vector2.UP*9.,INK,2.)
	_text(a+Vector2(0,-18),"%d 米"%int(meters),18,INK,strong,false)
	if game.touch_enabled:
		for i in 6:
			var btn:=Vector2(size.x-60.,124.+i*minf(80.,(size.y-248.)/5.))
			draw_circle(btn,29.,INK)
			_text(btn+Vector2(0,8),["＋","－","位","全","路","收"][i],22,PAPER,strong,false,1)
			touch_regions[["plus","minus","center","overview","guide","chart"][i]]=Rect2(btn-Vector2.ONE*35.,Vector2.ONE*70.)
