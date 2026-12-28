extends Control

const INK := Color("09232edb")
const GOLD := Color("ffce82")
const FOG := Color("e3faf4")
const TEAL := Color("7adacc")
const BRUSH := preload("res://voyage/art/MaShanZheng-Regular.ttf")
var scene
var toast := ""
var pulse := 0.0
var veil := 0.0
var mist := 0.0
var help := false
var hidden_hud := false
var tween: Tween
var font := ThemeDB.fallback_font

func flash(text: String, strong := false) -> void:
	if tween:
		tween.kill()
	if scene:
		scene.score.cue(strong)
	toast = text
	pulse = 0
	tween = create_tween()
	tween.tween_property(self,"pulse",1.0,.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(1.4)
	tween.tween_property(self,"pulse",0.0,.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)

func text(p: Vector2, label: String, pixels := 17, color := FOG, brush := false, width := -1.0) -> void:
	var typeface: Font = BRUSH if brush else font
	var align := HORIZONTAL_ALIGNMENT_CENTER if width>0 else HORIZONTAL_ALIGNMENT_LEFT
	draw_string_outline(typeface,p,label,align,width,pixels,3,Color(.01,.09,.12,.58*color.a))
	draw_string(typeface,p,label,align,width,pixels,color)

func badge(p: Vector2, radius: float, filled: bool) -> void:
	var diamond := PackedVector2Array([p+Vector2.UP*radius,p+Vector2.RIGHT*radius,p+Vector2.DOWN*radius,p+Vector2.LEFT*radius,p+Vector2.UP*radius])
	draw_colored_polygon(diamond,GOLD if filled else INK)
	draw_polyline(diamond,GOLD,1.4,true)
	if radius>10:
		draw_circle(p,radius*.41,INK if filled else GOLD,true,-1,true)

func strip(p: Vector2, bounds: Vector2) -> void:
	var corner := p + bounds
	draw_colored_polygon(PackedVector2Array([p,p+Vector2(bounds.x,0),corner-Vector2(10,0),corner-Vector2(bounds.x,0)]),INK)
	draw_line(p,p+Vector2(0,bounds.y),GOLD,2,true)

func _draw() -> void:
	if not scene:
		return
	if not hidden_hud:
		draw_hud()
	if mist>0:
		draw_rect(Rect2(Vector2.ZERO,size),Color(.34,.57,.61,mist))
	if veil>0:
		draw_rect(Rect2(Vector2.ZERO,size),Color(.025,.105,.135,veil))

func draw_hud() -> void:
	var s = scene
	var cx := size.x*.5
	var title: String = s.PORTS[s.site] if s.mode!=s.SAIL else "归航道"
	strip(Vector2(32,29),Vector2(288,100))
	text(Vector2(51,68),title,34,FOG,true)
	text(Vector2(210,61),"琉璃潮洲",16,TEAL)
	text(Vector2(51,90),"归灯宴",16,GOLD)
	for i in range(3):
		badge(Vector2(135+18*i,84),5,s.phase>i)
	text(Vector2(51,117),s.TASKS[s.phase],17)
	text(Vector2(218,88),s.SKY_CN[s.weather],15,GOLD)
	var ctr := Vector2(size.x-76,79)
	draw_circle(ctr,42,INK,true,-1,true)
	draw_arc(ctr,38,0,TAU,80,Color(TEAL,.55),1.3,true)
	for i in range(16):
		var axis := Vector2.UP.rotated(s.yaw+i*TAU/16)
		draw_line(ctr+axis*33,ctr+axis*(25 if i%4==0 else 30),GOLD if i%4==0 else TEAL,1.2,true)
	text(ctr-Vector2(16,-6),"北",18,GOLD,true,32)
	badge(ctr+Vector2.UP.rotated(s.yaw)*37,5,true)
	var caption := "WASD 行走    鼠标左键锁定视角    Shift 疾行    Tab 舆图"
	var action := ""
	if s.mode==s.VIEW:
		caption="WASD 巡游    空格 / Ctrl 升降    E 落地    R 回港    Tab 舆图"
	elif s.mode==s.SAIL:
		caption="W/S 进退   A/D 掌舵   Shift 满帆   G 择线   T 领航/接舵   K 航时   R 回港"
		if s.pos.distance_to(s.MOORING)<34:
			action="F    系船上岸      T    领航至"+s.trips[s.course_id].name
		elif s.guided:
			action="%s · %d 米     ×%d"%["返港" if s.inbound else s.trips[s.course_id].name,roundi(s.pos.distance_to(s.course[s.course_index])),s.passage_speed]
		elif s.course.size()>1 and s.course_index>=s.course.size() and not s.inbound:
			action="E    记录航印      T    沿灯返港"
		else:
			action="离岸  %d 米"%roundi(s.pos.distance_to(s.MOORING))
	else:
		var point: Vector3 = s.goal()+Vector3.UP*2.45
		var dist: float = s.pos.distance_to(s.goal())
		if dist<4.2:
			action=["E    接过海鲜","E    递上食材","E    点亮归灯","E    再开一席"][s.phase]
		if s.pos.distance_to(s.DOCK)<9:
			action += "     F    登船"
		elif action=="" and s.site==0 and s.rooms and not s.rooms.nearest_door(s.pos).is_empty():
			action="E    开关门扇"
		if dist>4.2:
			var p: Vector2 = s.eye.unproject_position(point)
			if s.eye.is_position_behind(point):
				p=Vector2(44 if s.eye.to_local(point).x<0 else size.x-44,size.y*.48)
			p=p.clamp(Vector2(44,157),size-Vector2(44,120))
			badge(p,12+1.3*sin(s.running_time*3),false)
			text(p+Vector2(-50,34),"%d 米"%int(dist),16,GOLD,false,100)
	if not action.is_empty():
		var w := font.get_string_size(action,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x+56
		strip(Vector2(cx-w/2,size.y-124),Vector2(w,43))
		text(Vector2(0,size.y-95),action,19,GOLD,false,size.x)
	strip(Vector2(32,size.y-64),Vector2(font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+46,36))
	text(Vector2(48,size.y-40),caption,15)
	if help:
		var p := Vector2(cx-311,size.y/2-172)
		strip(p,Vector2(622,344))
		text(p+Vector2(34,52),"琉璃潮洲  ·  舆图",33,GOLD,true)
		for i in range(9):
			var at := p + Vector2(45+i%3*182,102+floorf(i/3.0)*45)
			badge(at-Vector2(13,6),5,s.seen&(1<<i)!=0)
			text(at,"%s   %s"%[i+1,s.PORTS[i]],19)
		text(p+Vector2(31,238),"数字键 1 至 9 观景    方向键转头    N 天气    L 画质",17,TEAL)
		text(p+Vector2(31,272),"F6 记航    F9 续航    H 藏界面    R 回港    Esc 松开鼠标",17)
		text(p+Vector2(31,315),"已开席 %d 次      ·      Tab 收起"%s.meals,17,GOLD)
	if not toast.is_empty() and pulse>0:
		draw_set_transform(Vector2(cx,110),0,Vector2.ONE*(.82+.18*pulse))
		text(Vector2(-350,0),toast,32,Color(GOLD,minf(1,pulse)),true,700)
		draw_set_transform(Vector2.ZERO)
