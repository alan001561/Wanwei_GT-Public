extends Control
## 透明画布只负责绘制。按键、手柄及各触点的归属由独立演示层保存。

const INK:=Color("102a31ed")
const DEEP:=Color("102a31fa")
const CREAM:=Color("fff0c7")
const GOLD:=Color("f8c574")
const JADE:=Color("8be6ca")
const FAINT:=Color("bad4ca")
const PAPER:=Color("e0ecd9")
var font:=SystemFont.new()
var title_font:=SystemFont.new()
var plates:={}
var model:={}
var hit_regions:={}
var note:=""
var timer:=0.
var lifetime:=0.
var clock:=0.
var touch_origin:=Vector2.ZERO
var touch_stick:=Vector2.ZERO
var touched:=false
var touch_mode:=false
var selected:=0
var buttons:=[]
var pad:=false

func _ready() -> void:
	font.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","PingFang SC","SimHei","sans-serif"])
	title_font.font_names=PackedStringArray(["STZhongsong","Microsoft YaHei UI","Source Han Serif SC","Noto Serif CJK SC","SimSun","serif"])
	title_font.font_weight=650
	touch_mode=DisplayServer.is_touchscreen_available()
	mouse_filter=Control.MOUSE_FILTER_IGNORE

func notify(text: String, duration: float=3.55) -> void:
	note=text
	timer=duration
	lifetime=duration
	queue_redraw()

func _process(dt: float) -> void:
	clock=fmod(clock+dt,600.)
	timer=maxf(0.,timer-dt)
	queue_redraw()

func _card(rect: Rect2, shade: Color=INK, line: Color=Color("b9905555"), radius: int=16) -> void:
	var id:=shade.to_html()+line.to_html()+str(radius)
	if not plates.has(id):
		var style:=StyleBoxFlat.new()
		style.bg_color=shade
		style.border_color=line
		style.set_border_width_all(1)
		style.set_corner_radius_all(radius)
		style.shadow_color=Color("061d242e")
		style.shadow_size=5
		style.shadow_offset=Vector2(0,3)
		plates[id]=style
	draw_style_box(plates[id],rect)

func _text(t: String, p: Vector2, px: int=21, c: Color=CREAM, width: float=-1., align: HorizontalAlignment=HORIZONTAL_ALIGNMENT_LEFT, serif:=false) -> void:
	var f:Font=title_font if serif else font
	draw_string(f,p,t,align,width,px,c)

func _middle(t: String, p: Vector2, w: float, px: int=20, c: Color=CREAM) -> void:
	_text(t,p-Vector2(w/2,0),px,c,w,HORIZONTAL_ALIGNMENT_CENTER)

func _seal(at: Vector2, r: float, tone: Color) -> void:
	for j in 6:
		var a:=j*TAU/6.
		var pts:=PackedVector2Array()
		for k in 18:
			var angle:=k*TAU/18.
			var v:=Vector2((.567+.408*cos(angle))*r,sin(angle)*(.175+.048*cos(angle))*r)
			pts.append(at+v.rotated(a))
		draw_colored_polygon(pts,Color(tone,.72 if j%2==0 else .98))
	draw_circle(at,.165*r,DEEP)
	draw_circle(at,.112*r,CREAM)

func _action(key: String, label: String, rect: Rect2, lit:=false) -> void:
	hit_regions[key]=rect
	_card(rect,Color("d6aa65") if lit else Color("193840ee"),GOLD if lit else Color("aacab666"),11)
	_middle(label,rect.get_center()+Vector2(0,7),rect.size.x-7,20,DEEP if lit else CREAM)

func hit(at: Vector2) -> String:
	for key in hit_regions:
		if hit_regions[key].has_point(at): return key
	return ""

func _view_map(rect: Rect2) -> void:
	_card(rect,Color("0c252d"),Color("365756"),12)
	var center:=rect.get_center()+Vector2(0,11)
	var scale_factor:=minf((rect.size.x-54.)/4260.,(rect.size.y-68.)/4260.)
	for list in model.paths:
		var strip:=PackedVector2Array()
		for p in list:
			strip.append(center+p*scale_factor)
		if strip.size()>1:
			draw_polyline(strip,Color("977247"),5.,true)
			draw_polyline(strip,Color("ffcf86"),1.9,true)
	for pin in model.ports:
		var at:Vector2=center+pin[0]*scale_factor
		draw_circle(at,5,JADE)
		_middle(pin[1],at+Vector2(0,-10.),148,15,JADE)
	_seal(center,11,GOLD)
	var here:Vector2=center+model.pos*scale_factor
	draw_circle(here,7.,DEEP)
	draw_circle(here,4.5,CREAM)
	draw_line(here,here+model.look*15.,CREAM,2.3,true)
	_text("北",rect.position+Vector2(18,29),17,FAINT)
	_text("白点为脚下　花印为共食桌",rect.position+Vector2(18,rect.size.y-14),15,FAINT)

func _menu() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("051419ac"))
	var w:=minf(1152.,size.x-42.)
	var h:=minf(756.,size.y-40.)
	var r:=Rect2((size-Vector2(w,h))*.5,Vector2(w,h))
	var p:=r.position
	_card(r,DEEP,Color("bd9159cc"),23)
	_seal(p+Vector2(53,53),23,GOLD)
	_text("花礁行记",p+Vector2(93,65),35,CREAM,-1,HORIZONTAL_ALIGNMENT_LEFT,true)
	_text("千灶地海   /   三十",p+Vector2(284,63),18,JADE)
	_text("花期与访花已暂停",p+Vector2(w-233,60),18,FAINT)
	draw_line(p+Vector2(32,91),p+Vector2(w-32,91),Color("bcaa7066"),1.)
	var left_width:=minf(465.,w*.465)
	var top:=p+Vector2(36,112)
	_view_map(Rect2(top,Vector2(left_width,h-266.)))
	_text("沿金线往回走，三处边口均可折返。",p+Vector2(36,h-117.),18,CREAM,left_width)
	_text("岩桥与低路上下相叠，保留独立高度。",p+Vector2(36,h-86.),17,FAINT,left_width)
	_text("回到共食桌可保存并结束旅程。",p+Vector2(36,h-55.),17,JADE,left_width)
	var x:=p.x+left_width+69.
	var available:=w-left_width-107.
	var y:=p.y+135.
	var lines:Array=(
		["左杆行走　右杆转身　扳机疾行","A 动手　X 换花　Y 提放巢箱　B 分巢","十字键调整行记　菜单键继续"] if pad else
		["WASD 行走　Shift 疾行　拖动转身　滚轮远近","E 动手　Q 换花　R 提放巢箱　F 分巢","F5 留档　F9 读档　Tab 收起引路　Esc 继续"]
	)
	for line in lines:
		_text(line,Vector2(x,y),18,PAPER,available)
		y+=32.
	_text("每箱留足四份，蜡盖变成乳金色再收。",Vector2(x,y+11.),19,GOLD,available)
	_text("缺花时换一种种子，再到花畦补种。",Vector2(x,y+43.),18,FAINT,available)
	y+=74.
	var slot:=minf(61.,(p.y+h-66.-y)/5.)
	for i in buttons.size():
		var box:=Rect2(x+(i%2)*(available+12.)*.5,y+floori(i/2.)*slot,(available-12.)*.5,slot-8.)
		_action(buttons[i][0],buttons[i][1],box,selected==i)
	var line:String=model.menu_note
	if timer>0: line=note
	_text(line,Vector2(x,p.y+h-38),17,JADE,available)

func _draw() -> void:
	hit_regions.clear()
	if model.is_empty(): return
	if model.menu:
		_menu()
		return
	var middle:=size.x*.5
	var edge:=32.
	_card(Rect2(edge,26,358,85))
	_seal(Vector2(edge+43.,68),25.,GOLD)
	_text("蜜蜡花礁",Vector2(edge+83,65),30,CREAM,-1,HORIZONTAL_ALIGNMENT_LEFT,true)
	_text(model.season,Vector2(edge+260,63),20,JADE)
	_text(model.bag,Vector2(edge+84,94),18,FAINT,268.)
	_action("menu","行记",Rect2(size.x-136,32,105,54))
	if model.track:
		var w:=minf(509.,size.x-535.)
		_card(Rect2(middle-w*.5,32,w,55),Color("102a31e0"),Color("52757366"),25)
		var a:float=model.bearing
		var c:=Vector2(middle-w*.5+33,59)
		var pts:=PackedVector2Array()
		for point in [Vector2(0,-13),Vector2(8,9),Vector2(0,5),Vector2(-8,9)]:
			pts.append(c+point.rotated(a))
		draw_colored_polygon(pts,JADE)
		_text(model.hint,Vector2(c.x+26,67),20,CREAM,w-73.)
		if model.marker!=Vector2.INF:
			var xy:Vector2=model.marker
			if Rect2(24,124,size.x-48,size.y-339).has_point(xy):
				xy.y+=sin(clock*2.9)*3.
				draw_arc(xy,15,0,TAU,32,Color("112628a3"),5.,true)
				draw_arc(xy,15,0,TAU,32,Color("ffe595ae"),1.4,true)
				_seal(xy,11.,GOLD)
	if model.carry!="":
		_card(Rect2(edge,121,406,53),Color("154f4ae8"),JADE,12)
		_text(model.carry,Vector2(edge+20,155),19,CREAM,369.)
	var bottom:=size.y-38.
	if model.prompt!="":
		var w:=minf(745.,size.x-450.)
		_card(Rect2(middle-w*.5,bottom-137.,w,94),DEEP,Color("d0a765b1"),16)
		_middle(model.prompt,Vector2(middle,bottom-100.),w-26,23,GOLD)
		_middle(model.detail,Vector2(middle,bottom-66.),w-26,18,PAPER)
	if timer>0 and note!="":
		var age:=lifetime-timer
		var bounce:=exp(-age*11.)*cos(age*20.)*13.
		var w:=minf(size.x-84.,clampf(font.get_string_size(note,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x+74.,264.,1050.))
		var y:=bottom-206.+bounce
		_card(Rect2(middle-w*.5,y,w,52),Color("1b423ef2"),Color("a8d8bd9f"),25)
		_middle(note,Vector2(middle,y+34.),w-30.,20,CREAM)
	if touch_mode:
		var origin:=touch_origin if touched else Vector2(146,size.y-142)
		draw_circle(origin,79,Color("112c3590"))
		draw_arc(origin,79.,0,TAU,42,FAINT,1.5,true)
		draw_circle(origin+touch_stick*58.,26.,Color("ffebafb0"))
		for i in 4:
			var x:=size.x-238.+(i%2)*104.
			_action(["use","choose","move","split"][i],["动手","换花","提放","分巢"][i],Rect2(x,size.y-167.+floori(i/2.)*70.,95.,61.),i==0)
	else:
		var keys:="左杆行走    右杆转向    A 动手    X 换花    Y 提放    B 分巢    菜单键 行记" if pad else "WASD 行走    拖动转向    E 动手    Q 换花    R 提放    F 分巢    Esc 行记"
		_card(Rect2(middle-396,bottom-25,792,41),Color("102a31c5"),Color("00000000"),16)
		_middle(keys,Vector2(middle,bottom+3.),775.,17,CREAM)
