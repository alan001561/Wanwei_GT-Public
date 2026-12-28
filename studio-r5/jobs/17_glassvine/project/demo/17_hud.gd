extends Control

# 水墨色底，金色酒线沿操作时间前进。全局只有演示层接输入。
const INK:=Color("10252ced")
const DIM:=Color("14282dc9")
const MUTE:=Color("b9cbc1")
const IVORY:=Color("fff1d1")
const HONEY:=Color("ffd17b")
const GREEN:=Color("a2e1b8")
const PLUM:=Color("d693b8")
const NOTES:=["采果","压汁","选饮","分杯"]
var title_font:SystemFont
var font17:SystemFont
var state:Dictionary={}
var note:=""
var note_sec:=0.
var note_max:=0.
var touch:=false
var buttons:Dictionary={}
var prompt_box:=Rect2()
var stick_origin:=Vector2.ZERO
var stick_end:=Vector2.ZERO
var stick_busy:=false
var ui_time:=0.
var view_size:=Vector2(1440,810)
var scale17:=1.
var font_ok:=false
var panel_cache:Dictionary={}
var hide_hud:=false
var controller:=false
var first_intro:=9.6

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	font17=SystemFont.new()
	font17.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","Source Han Sans SC","PingFang SC","WenQuanYi Zen Hei"])
	title_font=SystemFont.new()
	title_font.font_names=PackedStringArray(["STZhongsong","SimSun","Noto Serif CJK SC","Songti SC","Microsoft YaHei"])
	font_ok=font17.has_char("琥".unicode_at(0)) and font17.has_char("藤".unicode_at(0))

func notify(text:String,seconds:=3.7) -> void:
	if text.is_empty():return
	note=text
	note_sec=seconds
	note_max=seconds
	queue_redraw()

func refresh(data:Dictionary,dt:float) -> void:
	state=data
	ui_time+=dt
	if note_sec>0:note_sec=maxf(0.,note_sec-dt)
	if not data.paused and first_intro>0:first_intro=maxf(0.,first_intro-dt)
	_layout_controls(size)
	queue_redraw()

func _box(r:Rect2,col:Color,outline:Color=Color.TRANSPARENT,radius:=12) -> void:
	var id:=Vector3i(col.to_rgba32(),outline.to_rgba32(),radius)
	if not panel_cache.has(id):
		var box:=StyleBoxFlat.new()
		box.set_corner_radius_all(radius)
		box.bg_color=col
		box.border_color=outline
		if outline.a>0.:box.set_border_width_all(1)
		box.anti_aliasing=true
		panel_cache[id]=box
	draw_style_box(panel_cache[id],r)

func _text(p:Vector2,t:String,pt:int,col:Color,center:=false,title:=false,width:=-1.) -> void:
	var f:Font=title_font if title else font17
	var w:=f.get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x
	if width>0. and w>width:
		pt=maxi(12,floori(pt*width/w))
		w=f.get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x
	var q:=p-Vector2(.5*w if center else 0.,0)
	draw_string(f,q+Vector2(1,1),t,HORIZONTAL_ALIGNMENT_LEFT,-1,pt,Color(0.,.035,.047,.78))
	draw_string(f,q,t,HORIZONTAL_ALIGNMENT_LEFT,-1,pt,col)

func _crest(p:Vector2,s:float) -> void:
	draw_arc(p,21.*s,PI*.75,PI*2.26,32,HONEY,1.5*s,true)
	draw_polyline(PackedVector2Array([p+Vector2(-11,-8)*s,p+Vector2(1,-10)*s,p+Vector2(8,-19)*s]),GREEN,2.*s,true)
	for j in 3:
		for k in 3-j:
			var q:=p+Vector2((k-1+j*.5)*8.,-4+j*7.4)*s
			draw_circle(q,s*3.31,HONEY if j==2 else PLUM,true,-1,true)
			draw_circle(q+Vector2(-.78,-.96)*s,s*.96,IVORY,true,-1,true)

func _arrow(p:Vector2,angle:float) -> void:
	draw_arc(p,19.,0.,TAU,42,Color("6c9281"),1.4,true)
	var n:=Vector2.UP.rotated(angle)
	var tangent:=n.orthogonal()
	var points:=PackedVector2Array([p+n*14.,p-n*9.+tangent*7.5,p-n*4.,p-n*9.-tangent*7.5])
	draw_colored_polygon(points,HONEY)

func _button(p:Vector2,radius:float,text:String,bright:=false) -> void:
	var c:=HONEY if bright else MUTE
	draw_circle(p,radius,DIM,true,-1,true)
	draw_arc(p,radius-1.,0.,TAU,48,c,1.8,true)
	_text(p+Vector2(0,6),text,21 if bright else 17,c,true)

func _layout_controls(canvas:Vector2) -> void:
	# 绘制和点击使用同一套坐标。首个触点进来时渲染器可能还没画出按键。
	if canvas.x<=0. or canvas.y<=0.:canvas=get_viewport_rect().size
	scale17=clampf(minf(canvas.x/1220.,canvas.y/712.),.35,1.17)
	view_size=canvas/scale17
	buttons.clear()
	prompt_box=Rect2()
	if state.is_empty() or (hide_hud and not state.paused):return
	var w:=view_size.x
	var h:=view_size.y
	var x:=w*.5
	var y:=h*.5
	if state.paused:
		if not touch:return
		var spacing:=minf((w-54.)/5.5,102.)
		for i in 5:
			buttons[["night","detail","mute","save","load"][i]]=[Vector2(x+(i-2)*spacing,y+50.),34.,["昼夜","细节","静音","存档","读档"][i],false]
		buttons["resume"]=[Vector2(x-73.,y+158.),44.,"继续",true]
		buttons["exit"]=[Vector2(x+73.,y+158.),44.,"存退",false]
		return
	if not state.action.is_empty():
		var bw:=minf(w*.56,124.+font17.get_string_size(state.action,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x)
		if touch:bw=minf(bw,maxf(170.,w-536.))
		prompt_box=Rect2(x-bw*.5,h-129.,bw,61.)
	if not touch:return
	var guide_y:=139. if w<970. else 23.
	buttons["use"]=[Vector2(w-99.,h-116.),53.,"动手",true]
	buttons["season"]=[Vector2(w-214.,h-82.),36.,"调味",false]
	buttons["route"]=[Vector2(w-179.,h-192.),36.,"路引",false]
	buttons["face"]=[Vector2(w-78.,h-233.),35.,"朝向",false]
	buttons["pause"]=[Vector2(w-56.,minf(guide_y+144.,h-318.)),30.,"歇",false]
	buttons["run"]=[Vector2(94.,h-253.),34.,"快步",false]

func _paint_buttons() -> void:
	for b in buttons.values():_button(b[0],b[1],b[2],b[3])

func pick_button(pos:Vector2) -> String:
	_layout_controls(size)
	var q:=pos/scale17
	if touch and prompt_box.has_point(q):return "use"
	for key in buttons:
		var b:Array=buttons[key]
		if q.distance_to(b[0])<=b[1]+4.:return key
	return ""

func _draw() -> void:
	if state.is_empty():return
	_layout_controls(size)
	if hide_hud and not state.paused:return
	draw_set_transform(Vector2.ZERO,0.,Vector2.ONE*scale17)
	var w:=view_size.x
	var h:=view_size.y
	var x:=w*.5
	var narrow:=w<970.
	if state.paused:
		_modal(x,h*.5)
		return
	var panel_width:=minf(370.,w-52.)
	_box(Rect2(25,23,panel_width,106),INK,Color("537268"))
	_crest(Vector2(61,57),1.)
	_text(Vector2(97,65),state.room,27,IVORY,false,true,panel_width-86.)
	_text(Vector2(49,105),state.inventory,18,HONEY,false,false,panel_width-139.)
	_text(Vector2(panel_width-52.,105),state.spice,18,GREEN,true)
	var progress:float=state.progress
	if progress>0.:
		draw_line(Vector2(37,121),Vector2(37+(panel_width-24.)*progress,121),HONEY,2.8,true)
	var guide_y:=139. if narrow else 23.
	var guide_x:=25. if narrow else w-407.
	var guide_width:=minf(382.,w-50.)
	_box(Rect2(guide_x,guide_y,guide_width,90),DIM,Color("537268"))
	_arrow(Vector2(guide_x+37.,guide_y+44.),state.angle)
	_text(Vector2(guide_x+72.,guide_y+36.),state.goal,21,IVORY,false,false,guide_width-169.)
	_text(Vector2(guide_x+guide_width-56.,guide_y+36.),state.distance,17,HONEY,true)
	_text(Vector2(guide_x+72.,guide_y+66.),state.hint,16,MUTE,false,false,guide_width-83.)
	if not narrow and w>1200.:
		_box(Rect2(x-156.,29,312,45),DIM,Color("506c65"),22)
		for i in 4:
			var px:=x-112.+i*75.
			var active:bool=state.stage==i
			if i>0:draw_line(Vector2(px-49,51),Vector2(px-27,51),Color("6c9281"),1.3,true)
			_text(Vector2(px,58),NOTES[i],18 if active else 16,HONEY if active else MUTE,true)
	if note_sec>0.:
		var phase:=clampf((note_max-note_sec)/.26,0.,1.)
		var delta:float=17.*pow(1.-phase,2.)*cos(phase*5.)
		var nw:=minf(796.,w*.78 if not touch else maxf(254.,w-475.))
		var yy:=h-213.+delta
		_box(Rect2(x-nw*.5,yy,nw,51.),INK,Color("77594c"))
		_text(Vector2(x,yy+33.),note,20,IVORY,true,false,nw-40.)
	elif first_intro>0. and not narrow and state.action=="" and state.new:
		_text(Vector2(x,h-151.),"先过一段藤桥，剪一串带着果粉的霞转。",22,IVORY,true,true,w*.6)
	var action:String=state.action
	if not action.is_empty():
		var key:="轻触" if touch else ("A" if controller else "E")
		_box(prompt_box,INK,Color("dab66d"),30)
		_text(Vector2(x,h-90.),key+"　"+action,22,HONEY,true,false,prompt_box.size.x-30.)
	if touch:
		var origin:=stick_origin/scale17 if stick_busy else Vector2(124.,h-121.)
		draw_circle(origin,69.,Color("1d373a8e"),true,-1,true)
		draw_arc(origin,69.,0.,TAU,52,MUTE,1.6,true)
		draw_circle(origin+(stick_end/scale17-origin).limit_length(56.) if stick_busy else origin,24.,Color("f1ce90b9"),true,-1,true)
		_paint_buttons()
	else:
		var keys:="左摇杆  行走　右摇杆  环顾　A  动手　X  调味　Y  路引　菜单  歇脚" if controller else "WASD  行走　拖动  环顾　Shift  快步　E  动手　Q  调味　Tab  路引　F5  保存　Esc  歇脚"
		_box(Rect2(x-minf(476.,w*.47),h-51.,minf(952.,w*.94),36.),DIM,Color.TRANSPARENT,18)
		_text(Vector2(x,h-27.),keys,16,MUTE,true,false,w*.91)

func _modal(x:float,y:float) -> void:
	draw_rect(Rect2(Vector2.ZERO,view_size),Color("091923b4"))
	var w:=minf(708.,view_size.x-54.)
	_box(Rect2(x-w*.5,y-237.,w,474.),INK,Color("a08359"),25)
	_crest(Vector2(x,y-179.),1.25)
	_text(Vector2(x,y-105.),"归途有灯" if state.ended else "桥头歇一歇",34,IVORY,true,true)
	_text(Vector2(x,y-60.),state.status,18,GREEN,true,false,w-42.)
	_text(Vector2(x,y-11.),"长案已分 %d 杯　·　拾到 %d 则旧事"%[state.served,state.stories],20,HONEY,true)
	if touch:
		_paint_buttons()
	elif controller:
		_text(Vector2(x,y+43.),"Y  昼夜　X  细节　方向左  静音",18,MUTE,true,false,w-52.)
		_text(Vector2(x,y+86.),"返回键  保存　方向上  读档",17,MUTE,true,false,w-52.)
		_text(Vector2(x,y+137.),"A / B  继续走　　右肩键  保存并离开",21,HONEY,true,false,w-44.)
		_text(Vector2(x,y+185.),"行走时按右肩键朝向路引，左肩键快步。",16,MUTE,true,false,w-38.)
	else:
		_text(Vector2(x,y+43.),"N  昼夜　L  细节　M  静音　H  显隐路引",18,MUTE,true,false,w-52.)
		_text(Vector2(x,y+86.),"滚轮  远近　R  朝向路引　F5  保存　F9  读档",17,MUTE,true,false,w-52.)
		_text(Vector2(x,y+137.),"Esc  继续走　　Enter  保存并离开",21,HONEY,true,false,w-44.)
		_text(Vector2(x,y+185.),"已在归途石存好，可继续本地旅程。" if state.ended else "歇脚时窖温和藤桥暂停，离开不会催熟。",16,MUTE,true,false,w-38.)
