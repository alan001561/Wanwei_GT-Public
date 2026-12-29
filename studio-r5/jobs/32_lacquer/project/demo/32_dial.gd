extends Control

# 只绘制信息，不持有玩法状态。留出画面中心的吊舟、榫台和桥洞。
const IVORY:=Color("f7ebcb")
const COPPER:=Color("efbe77")
const JADE:=Color("94dfcd")
const RED:=Color("a43a2a")
const DUSK:=Color(.033,.076,.092,.88)
const TRIM:=Color(.94,.72,.42,.47)
var model: Dictionary={}
var font: Font
var zones: Dictionary={}
var elapsed:=0.
var bounce:=0.
var touch:=false
var stick:=Vector2.ZERO
var stick_origin:=Vector2.ZERO

func setup(face: Font) -> void:
	font=face
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	touch=DisplayServer.is_touchscreen_available()

func button_at(p: Vector2) -> String:
	for id: String in zones:
		if zones[id].has_point(p):
			return id
	return ""

func text(s: String,pt: Vector2,px: int,col: Color=IVORY,width: float=-1.,align:=HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(font,pt+Vector2(1.,1.4),s,align,width,px,Color(.02,.035,.038,.88))
	draw_string(font,pt,s,align,width,px,col)

func plaque(r: Rect2,fill:=DUSK,edge:=TRIM) -> void:
	var a:=r.position
	var b:=r.end
	var d:=minf(9.,r.size.y*.25)
	var pts:=PackedVector2Array([a+Vector2(d,0),Vector2(b.x,a.y),b-Vector2(0,d),b-Vector2(d,0),Vector2(a.x,b.y),a+Vector2(0,d)])
	draw_colored_polygon(pts,fill)
	pts.append(pts[0])
	draw_polyline(pts,edge,1.28,true)

func badge(p: Vector2) -> void:
	# 舟形朱印和水波。
	var diamond:=PackedVector2Array([p+Vector2(0,-20),p+Vector2(20,0),p+Vector2(0,20),p+Vector2(-20,0)])
	draw_colored_polygon(diamond,RED)
	diamond.append(diamond[0])
	draw_polyline(diamond,COPPER,1.25,true)
	draw_polyline(PackedVector2Array([p+Vector2(-11,0),p+Vector2(-6,6),p+Vector2(6,6),p+Vector2(11,0),p+Vector2(-11,0)]),IVORY,1.6,true)
	draw_line(p+Vector2(-1,-10),p+Vector2(-1,0),IVORY,1.65,true)
	draw_line(p+Vector2(1,-8),p+Vector2(6,-3),IVORY,1.65,true)

func button(id: String,title: String,rect: Rect2,bright:=false) -> void:
	var hover:=rect.has_point(get_local_mouse_position()) and not touch
	var c:=Color(.40,.147,.105,.96) if bright else DUSK
	plaque(rect,c.lightened(.1) if hover else c,COPPER if bright or hover else TRIM)
	var px:=19 if rect.size.y>45 else 17
	while font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>rect.size.x-16. and px>13:
		px-=1
	text(title,rect.position+Vector2(5.,rect.size.y*.5+px*.36),px,IVORY,rect.size.x-10.,HORIZONTAL_ALIGNMENT_CENTER)
	zones[id]=rect

func notice(s: String,y: float) -> void:
	if s.is_empty():
		return
	var w:=clampf(font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x+55.,202.,size.x-98.)
	var lines:=PackedStringArray()
	var line:=""
	for ch in s:
		if font.get_string_size(line+ch,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x>w-39.:
			lines.append(line)
			line=""
		line+=ch
	lines.append(line)
	var h:=24.+lines.size()*27.
	var t:=bounce/.23
	var lift:=sin(t*PI)*6.
	var r:=Rect2((size.x-w)*.5,y-h*.5-lift,w,h)
	plaque(r,Color(.052,.105,.119,.92),Color(.58,.83,.76,.57))
	for i in lines.size():
		text(lines[i],Vector2(r.position.x+9.,r.position.y+30.+i*27.),19,IVORY,w-18.,HORIZONTAL_ALIGNMENT_CENTER)

func compass(p: Vector2) -> void:
	draw_arc(p,19.,0.,TAU,42,TRIM,1.51,true)
	var axis:=Vector2.UP.rotated(model.angle)
	var normal:=axis.orthogonal()
	if model.range<2.7:
		draw_arc(p,10.,0.,TAU,28,JADE,2.5,true)
		draw_circle(p,3.2,COPPER)
	else:
		draw_colored_polygon(PackedVector2Array([p+axis*15.5,p-axis*9.+normal*7.3,p-axis*4.,p-axis*9.-normal*7.3]),JADE)

func _draw() -> void:
	zones.clear()
	if model.is_empty() or size.x<100. or size.y<100.:
		return
	var w:=size.x
	var h:=size.y
	var right:=w-26.
	if model.paused or model.ended:
		draw_rect(Rect2(Vector2.ZERO,size),Color(.013,.027,.036,.48))
		var panel:=Rect2((w-556.)*.5,(h-398.)*.5,556.,398.)
		var a:=panel.position
		plaque(panel,Color(.043,.087,.102,.982),COPPER)
		badge(a+Vector2(52.,49.))
		text("归灯留记" if model.ended else "玄漆舟坞",a+Vector2(87.,58.),28)
		text("本次行舟已结束，进度已写入本区第 %d 次留档。"%model.saved if model.ended else "行舟与步行已暂停",a+Vector2(32.,100.),18,JADE)
		text(model.summary,a+Vector2(32.,137.),18,COPPER,490.)
		draw_line(a+Vector2(32.,158.),a+Vector2(522.,158.),TRIM,1.,true)
		if model.ended:
			text("船归坞，灶留温。",a+Vector2(32.,203.),24)
			text("完成 %d 次香木交付，随时可以回到归灯旁。"%model.count,a+Vector2(32.,240.),18)
		else:
			button("save","保存   F5",Rect2(a+Vector2(32.,179.),Vector2(236.,47.)))
			button("load","确认回读   F9" if model.load_again else "读取   F9",Rect2(a+Vector2(286.,179.),Vector2(236.,47.)))
			for j in 3:
				var id: String=["night","detail","mute"][j]
				var value: String=["切回晨光" if model.night else "切到夜色","完整近景" if model.low else "精简近景","恢复声音" if model.silent else "静音"][j]
				button(id,value,Rect2(a+Vector2(32.+j*167.,244.),Vector2(155.,43.)))
		button("resume","继续游览    Esc",Rect2(a+Vector2(32.,315.),Vector2(236.,51.)),true)
		button("quit","离开" if model.ended else "保存并离开",Rect2(a+Vector2(286.,315.),Vector2(236.,51.)))
		if not model.ended:
			notice(model.notice,h-66.)
		return
	plaque(Rect2(24.,23.,252.,58.))
	badge(Vector2(53.,52.))
	text("玄漆舟坞",Vector2(85.,60.),25)
	text("夜" if model.night else "晨",Vector2(237.,58.),18,COPPER)
	button("menu","行记" if touch else ("行记   ☰" if model.pad else "行记   Esc"),Rect2(right-126.,25.,126.,48.))
	if model.guide:
		plaque(Rect2(24.,91.,360.,86.),Color(.033,.076,.09,.785))
		compass(Vector2(58.,134.))
		text(model.lead,Vector2(91.,124.),19,IVORY,283.)
		var metres: String="%.1f 米"%model.range if model.range<40. else "%d 米"%roundi(model.range)
		text("%s    %s"%[model.dest,metres],Vector2(91.,155.),17,JADE,286.)
		zones["face"]=Rect2(24.,91.,360.,86.)
	plaque(Rect2(right-420.,87.,420.,44.),Color(.028,.061,.075,.74))
	text(model.summary,Vector2(right-413.,115.),17,COPPER,401.,HORIZONTAL_ALIGNMENT_RIGHT)
	if model.afloat:
		button("tow","绞索救援" if touch else ("绞索救援  ↓" if model.pad else "绞索救援   R"),Rect2(right-153.,148.,153.,46.))
		if touch:
			button("brake","按住刹停",Rect2(right-164.,h-218.,164.,62.))
	if touch:
		var pivot:=stick_origin if stick_origin!=Vector2.ZERO else Vector2(145.,h-149.)
		draw_circle(pivot,66.,Color(.08,.165,.193,.38))
		draw_arc(pivot,66.,0.,TAU,40,TRIM,2.,true)
		draw_circle(pivot+stick*54.,24.,Color(.93,.77,.51,.63))
	if model.use!="":
		var key: String="" if touch else ("A   " if model.pad else "E   ")
		var alt: String="" if touch else ("X   " if model.pad else "Q   ")
		var x:=right-289.
		text(model.here,Vector2(x,h-192. if model.change!="" else h-128.),20,COPPER,283.,HORIZONTAL_ALIGNMENT_RIGHT)
		button("use",key+model.use,Rect2(x,h-116.,289.,55.),true)
		if model.change!="":
			button("change",alt+model.change,Rect2(x,h-178.,289.,51.))
	if not touch:
		var help: String="左摇杆 移动　右摇杆 视角　A 动手　X 切换　Y 朝向" if model.pad else "WASD 行走　Shift 快走　右键环视　滚轮远近　F 朝向　Tab 指引　F5 保存　F9 读取"
		if model.afloat:
			help="左摇杆 操舟　B 刹停　A 系缆　X 收帆" if model.pad else "W / S 进退　A / D 转向　空格 刹停　E 系缆　Q 收帆　F5 保存"
		text(help,Vector2(28.,h-25.),17,IVORY,w-65.)
	notice(model.notice,h*.31)
