extends Control

const INK := Color("09232edb")
const GOLD := Color("ffce82")
const FOG := Color("e3faf4")
const TEAL := Color("7adacc")
const BRUSH := preload("res://voyage/art/MaShanZheng-Regular.ttf")
const Atlas = preload("res://voyage/atlas.gd")
var atlas
var scene
var toast := ""
var pulse := 0.0
var veil := 0.0
var mist := 0.0
var roster:=false
var selected:=0
var tracked:=-1
var old_level:=0
var leaf:=1.
var turn:Tween
var help := false:
	set(value):
		if not value and roster:
			leave_roster()
		help=value
		if help and not atlas:
			atlas=Atlas.new()
			add_child(atlas)
		if atlas:
			atlas.visible=help and not hidden_hud
var hidden_hud := false
var tween: Tween
var font := ThemeDB.fallback_font

func leave_roster() -> void:
	roster=false
	atlas.level=old_level
	atlas.update_center()

func browse(step:=0) -> void:
	if not roster:
		hidden_hud=false
		help=true
		old_level=atlas.level
		atlas.level=4
		roster=true
		if scene.neighbors.current>=0:
			selected=scene.neighbors.current
		elif tracked>=0:
			selected=tracked
		else:
			for i in scene.neighbors.feet.size():
				if (scene.met & (1<<i))==0:
					selected=i
					break
	selected=posmod(selected+step,scene.neighbors.feet.size())
	atlas.update_center()
	if turn:
		turn.kill()
	leaf=.87
	turn=create_tween()
	turn.tween_property(self,"leaf",1.,.27).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	scene.score.cue()

func book_key(key:int) -> void:
	match key:
		KEY_ESCAPE,KEY_B:
			help=false
			scene.score.cue()
		KEY_TAB:
			leave_roster()
			scene.score.cue()
		KEY_LEFT,KEY_RIGHT,KEY_A,KEY_D:
			browse(1 if selected%2==0 else -1)
		KEY_UP,KEY_W: browse(-2)
		KEY_DOWN,KEY_S: browse(2)
		KEY_E,KEY_ENTER,KEY_KP_ENTER:
			tracked=-1 if tracked==selected else selected
			help=false
			flash("收起访客指引" if tracked<0 else "寻访 · "+str(scene.neighbors.NAMES[tracked]))

func zoom_map(step: int) -> void:
	if atlas:
		var old:int=atlas.level
		atlas.zoom(step)
		if old!=atlas.level:
			scene.score.cue()

func reset_map() -> void:
	if atlas:
		atlas.reset()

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
	if atlas:
		atlas.visible=help and not hidden_hud and veil<.01
	if not hidden_hud and not (scene.nightbook and scene.nightbook.reading()):
		if help:
			draw_map()
		elif not (scene.market and scene.market.in_market()):
			draw_hud()
	if mist>0:
		draw_rect(Rect2(Vector2.ZERO,size),Color(.34,.57,.61,mist))
	if veil>0:
		draw_rect(Rect2(Vector2.ZERO,size),Color(.025,.105,.135,veil))

func draw_map() -> void:
	var s=scene
	var p:=(size-Vector2(1016,592))*.5
	draw_rect(Rect2(Vector2.ZERO,size),Color("031b2499"))
	draw_rect(Rect2(p,Vector2(1016,592)),Color("082733f7"))
	draw_line(p+Vector2(22,16),p+Vector2(994,16),Color(GOLD,.42),1.4,true)
	atlas.position=p+Vector2(32,34)
	p.x+=590
	if roster:
		draw_roster(p)
		return
	text(p+Vector2(0,73),"琉璃潮洲",38,FOG,true)
	text(p+Vector2(226,67),"归灯宴   第 %d 席"%(s.meals+1),17,GOLD)
	text(p+Vector2(0,115),"金线  ·  %s      G 切换航线"%s.trips[s.course_id].name,18,GOLD)
	for i in s.trips.size():
		var a:=p+Vector2(14+(i%2)*190,151+floori(i/2.0)*29)
		badge(a-Vector2(8,6),5,s.logbook&(1<<i)!=0)
		text(a+Vector2(8,0),s.trips[i].stamp+"   "+s.trips[i].name,15,FOG if s.course_id==i else TEAL)
	draw_line(p+Vector2(0,290),p+Vector2(385,290),Color(TEAL,.35),1.2,true)
	text(p+Vector2(0,325),"五景留印",26,GOLD,true)
	text(p+Vector2(152,321),"J 下一景   Shift + J 上一景",16,TEAL)
	for i in 5:
		var a:=p+Vector2(7+(i%3)*131,353+floori(i/3.0)*28)
		badge(a-Vector2(1,6),5,s.imprints&(1<<i)!=0)
		text(a+Vector2(13,0),s.island.FETE_NAMES[i],16)
	text(p+Vector2(0,409),"留火渡    X 读船票 / 交谈     M 寻味笺",16,GOLD)
	text(p+Vector2(0,435),"1–9 观景     E 落地 / 留印     F 接驳 / 回船",17)
	text(p+Vector2(0,464),"N 天气    L 画质    H 藏界面    R 回港",17)
	text(p+Vector2(0,497),"F6 保存    F9 续航    B 来客簿  %d/14    V 换装"%s.neighbors.count_met(),17)
	text(p+Vector2(0,544),"滚轮或 + / − 缩放    %d / 5      Tab 收起"%(atlas.level+1),17,GOLD)

func draw_roster(p:Vector2) -> void:
	var people=scene.neighbors
	var known:bool=scene.met&(1<<selected)!=0
	text(p+Vector2(0,72),"归灯来客簿",36,FOG,true)
	text(p+Vector2(243,67),"相识  %d / 14"%people.count_met(),18,GOLD)
	for i in people.feet.size():
		var met:bool=scene.met&(1<<i)!=0
		var at:=p+Vector2((i%2)*192,116+39*floori(i/2.))
		if i==selected:
			draw_rect(Rect2(at-Vector2(0,25),Vector2(183,34)),Color("256064"))
			draw_line(at-Vector2(0,25),at+Vector2(0,9),GOLD,2,true)
		badge(at+Vector2(16,-6),5,met)
		text(at+Vector2(32,0),people.NAMES[i],17,GOLD if i==selected else (FOG if met else TEAL))
		if tracked==i:
			text(at+Vector2(132,0),"寻访",14,GOLD)
	draw_line(p+Vector2(0,378),p+Vector2(378,378),Color(TEAL,.42),1.2,true)
	draw_set_transform(p+Vector2(0,410),0,Vector2.ONE*leaf)
	text(Vector2.ZERO,people.PLACES[selected],23,GOLD,true)
	var away:float=scene.pos.distance_to(people.feet[selected])
	var distance:="直距  %d 米"%ceili(away) if away<1000 else "距此  %.1f 公里"%(away/1000.)
	text(Vector2(227,-1),distance,16,TEAL)
	var quote:String=people.SAY[selected] if known else "还没相识。走到跟前，面朝来客按 Q 问候。"
	for i in ceili(quote.length()/21.):
		text(Vector2(0,33+i*25),quote.substr(i*21,21),17)
	draw_set_transform(Vector2.ZERO)
	text(p+Vector2(0,510),"方向键  选人       E  "+("取消指引" if tracked==selected else "寻访此人"),17,GOLD)
	text(p+Vector2(0,546),"Tab  舆图        B  收起       Q  当面问候",16,TEAL)

func draw_hud() -> void:
	var s = scene
	var cx := size.x*.5
	var title: String = s.PORTS[s.site] if s.mode!=s.SAIL else ("沿灯返港" if s.inbound else s.trips[s.course_id].name)
	var hint:String=s.TASKS[s.phase]
	if s.festival:
		title=s.island.FETE_NAMES[s.festival-1]
		hint="循灯回渡口" if s.fair_return else ("落地后循灯留印" if s.mode==s.VIEW else "寻访景中印记")
	elif s.mode==s.SAIL:
		hint="沿港湾出航" if s.course.is_empty() else "%s  ·  船速 %.1f 米/秒"%[s.trips[s.course_id].stamp,absf(s.cruise)]
	elif s.site!=0:
		hint="自由探访  ·  R 回灯穗港"
	# 渐隐墨痕让出画面中部，不使用三层同宽的暗色框。
	var wash:=Color("03161dcc")
	var clear:=Color(wash,0)
	draw_polygon(PackedVector2Array([Vector2.ZERO,Vector2(247,0),Vector2(410,0),Vector2(340,120),Vector2(0,160)]),
		PackedColorArray([wash,wash,clear,clear,clear]))
	draw_line(Vector2(35,34),Vector2(35,89),GOLD,2,true)
	text(Vector2(49,60),title,34,FOG,true)
	text(Vector2(236,54),s.SKY_CN[s.weather],16,GOLD)
	text(Vector2(50,88),hint,17)
	if not s.festival and s.site==0 and s.mode==s.WALK:
		for i in range(3):
			badge(Vector2(213+18*i,81),4,s.phase>i)
	var ctr := Vector2(size.x-76,79)
	draw_circle(ctr,42,INK,true,-1,true)
	draw_arc(ctr,38,0,TAU,80,Color(TEAL,.55),1.3,true)
	for i in range(16):
		var axis := Vector2.UP.rotated(s.yaw+i*TAU/16)
		draw_line(ctr+axis*33,ctr+axis*(25 if i%4==0 else 30),GOLD if i%4==0 else TEAL,1.2,true)
	text(ctr-Vector2(16,-6),"北",18,GOLD,true,32)
	badge(ctr+Vector2.UP.rotated(s.yaw)*37,5,true)
	var caption := "WASD 行走    左键转头    Shift 疾行    J 五景    Tab 舆图    B 来客簿"
	var action := ""
	if s.mode==s.VIEW:
		caption="WASD 巡游    空格 / Ctrl 升降    E 落地    J 下一景    R 回港    Tab 舆图"
		if s.festival:
			action="E    落地探访      Shift + J    上一景"
	elif s.mode==s.SAIL:
		caption="W/S 进退   A/D 掌舵   Shift 满帆   G 择线   T 领航/接舵   K 航时   R 回港"
		if s.pos.distance_to(s.MOORING)<34:
			action="F    系船上岸      T    领航至"+s.trips[s.course_id].name
		elif s.guided:
			action="%s · %d 米     ×%d"%["返港" if s.inbound else s.trips[s.course_id].name,roundi(s.pos.distance_to(s.course[s.course_index])),s.passage_speed]
		elif s.course.size()>1 and s.course_index>=s.course.size() and not s.inbound and s.pos.distance_to(s.course[-1])<24:
			action="E    记录航印      T    沿灯返港"
			if s.course_id in range(1,9):
				action=("M    拆家书" if s.logbook&(1<<s.course_id) else "E    拓印收信")+"      T    沿灯返港"
			if s.can_visit():
				action+="      F    渡船上岸"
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
		var mark:int=s.nearby_imprint()
		var guide:bool=s.site==0 and dist>4.2
		if s.festival and not s.fair_path.is_empty():
			var lead:Vector4=s.trail_guide()
			dist=lead.w
			point=Vector3(lead.x,lead.y,lead.z)
			guide=dist>1.1
			if s.by_ferry():
				action="F    回到停泊的船"
			elif s.fair_return and s.pos.distance_to(s.fair_path[-1])<3.6:
				action="J    下一景      R    回灯穗港"
				guide=false
			if s.shore_party:
				caption="WASD 行走    Shift 疾行    F 渡口回船    Tab 舆图    R 回港"
		if mark>=0 and not s.fair_return:
			action="E    "+s.island.FETE_NAMES[mark]+" · 留印"
			guide=false
		if guide:
			var p: Vector2 = s.eye.unproject_position(point)
			if s.eye.is_position_behind(point):
				p=Vector2(44 if s.eye.to_local(point).x<0 else size.x-44,size.y*.48)
			p=p.clamp(Vector2(53,138),size-Vector2(53,168))
			badge(p,9+1.3*sin(s.running_time*3),false)
			var label:="%d 米"%ceili(dist)
			if s.festival:
				label=("返渡" if s.fair_return else "留印")+"  "+label
				draw_line(p+Vector2(-6,14),p+Vector2(0,18),GOLD,2,true)
				draw_line(p+Vector2(0,18),p+Vector2(6,14),GOLD,2,true)
				strip(p+Vector2(-51,23),Vector2(106,26))
			text(p+Vector2(-50,42 if s.festival else 30),label,16,GOLD,false,100)
	if s.mode==s.WALK and s.neighbors:
		var group=s.neighbors
		if tracked>=0 and not s.festival and not s.traveling:
			var delta:Vector3=group.feet[tracked]-s.pos
			var arrow:=Vector2(delta.x,delta.z).rotated(s.yaw).normalized()
			var pin:=Vector2(size.x-77,153)
			draw_circle(pin,18,INK,true,-1,true)
			draw_polyline(PackedVector2Array([pin-arrow.rotated(.72)*10,pin+arrow*9,pin-arrow.rotated(-.72)*10]),TEAL,2.5,true)
			strip(Vector2(size.x-212,178),Vector2(190,35))
			var near:="  %d 米"%ceili(delta.length()) if s.site==0 else "  R 回港"
			text(Vector2(size.x-212,201),group.NAMES[tracked]+near,16,TEAL,false,184)
		if group.current>=0 and not s.traveling:
			var chat:="Q    问候"+str(group.NAMES[group.current])
			if group.current==13 and (s.met & (1<<13))!=0:
				chat+="      V    换装"
			action+=("      " if action else "")+chat
		if group.talking>=0 and s.running_time<group.until:
			var t:float=group.until-s.running_time
			var mix_in:=smoothstep(0.,.21,4.3-t)*smoothstep(0.,.34,t)
			draw_set_transform(Vector2(cx,size.y-202+18.*(1.-mix_in)),0,Vector2.ONE*(.95+.05*mix_in))
			strip(Vector2(-287,-34),Vector2(574,82))
			text(Vector2(-262,-5),group.NAMES[group.talking],23,GOLD,true)
			text(Vector2(140,-6),"相识   %d / 14"%group.count_met(),16,TEAL)
			text(Vector2(-262,26),group.spoken,18)
			draw_set_transform(Vector2.ZERO)
	if not action.is_empty():
		var w := font.get_string_size(action,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x+56
		strip(Vector2(cx-w/2,size.y-124),Vector2(w,43))
		text(Vector2(0,size.y-95),action,19,GOLD,false,size.x)
	text(Vector2(38,size.y-34),caption,16)
	if not toast.is_empty() and pulse>0:
		var post:bool=scene.messenger!=null and scene.messenger.visible and scene.mode==scene.SAIL
		draw_set_transform(Vector2(cx,size.y-166 if post else 110),0,Vector2.ONE*(.82+.18*pulse))
		if post:
			var strip_width:=clampf(BRUSH.get_string_size(toast,HORIZONTAL_ALIGNMENT_LEFT,-1,26).x+56.,245.,713.)
			draw_rect(Rect2(-strip_width*.5,-31.,strip_width,44.),Color(.024,.134,.174,.84*minf(1,pulse)))
		text(Vector2(-350,0),toast,26 if post else 32,Color(GOLD,minf(1,pulse)),true,700)
		draw_set_transform(Vector2.ZERO)
