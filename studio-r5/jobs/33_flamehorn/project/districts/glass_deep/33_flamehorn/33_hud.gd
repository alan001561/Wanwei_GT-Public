extends Control
## 以手作器物的折角、铜边和瓣纹为母题。居中避让战场，文字取系统可用中文字体。
const Duel:=preload("33_duel.gd")
const Quest:=preload("33_journey.gd")
const GOLD:=Color("#ffd68b")
const TEAL:=Color("#99ead4")
const FIRE:=Color("#ff9561")
const PEARL:=Color("#fff1d6")
const PAPER:=Color("#dfc5a1")
const INK:=Color("#181a2b")
const FADED:=Color("#192134d9")
const RED:=Color("#fb6351")
var guest
var label_font:=SystemFont.new()
var intro:=5.747
var status:=""
var hold:=0.
var lifetime:=0.
var time:=0.
var hurt:=0.
var hit:=0.
var last_key:=""
var glass:=0.
var map_zoom:=1.
var map_pan:=Vector2.ZERO
var history_glow:=0.
var map_lines:={}
var clip_rect:=Rect2()
var places: Array=[]
var view: Vector2
var tight:=false
var scale_mobile:=1.
var dialog:=""
var recent:=""
var recent_time:=0.
var dirty:=true
var note_ink:=GOLD
var compass: Array=[]
var capture_clear:=false
var route_timer:=0.

func connect_guest(g: Node) -> void:
	guest=g;set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	label_font.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","PingFang SC","Source Han Sans SC","SimHei"])
	label_font.font_weight=535;label_font.allow_system_fallback=true
	for key in guest.district.terrain.layout.routes:
		var line:=PackedVector2Array()
		for p in guest.district.terrain.layout.routes[key]:line.append(Vector2(p[0],p[2]-8192.))
		map_lines[key]=line
	places=guest.district.anchors()

func tip(text: String, life:=2.632, tint:=GOLD) -> void:
	status=text;lifetime=life;hold=life;note_ink=tint

func show_events(events: Array) -> void:
	for e in events:
		if e.has("text"):tip(e.text,3.68 if e.id in ["light","right","end"] else 2.477)
		match e.id:
			"hurt":hurt=.33
			"impact","counter","final_impact":hit=.238
			"parry":tip("漂亮的格挡   ·   趁现在反击",1.46,TEAL)
			"evade":tip("闪开了   ·   可反击",1.29,TEAL)
			"guard":tip("挡住了   ·   可反击",1.29,TEAL)
			"molt":tip("热壳松脱   ·   第%d段"%e.stage,1.58)
			"open":tip("最后一片壳已松动，靠近使出终结技",3.)
			"calm":tip("先扶正入口的双耳炉。也可以沿旁路走。")
			"withdraw":tip("留出距离，守炉兽安静了。")
			"retry":tip("重整旗鼓",1.431,TEAL)
			"change":tip(Duel.ARMS[e.arm],1.05)
			"story":history_glow=.44

func tick(dt: float) -> void:
	time+=dt;intro=maxf(0.,intro-dt);hold=maxf(0.,hold-dt);hurt=maxf(0.,hurt-dt);hit=maxf(0.,hit-dt)
	history_glow=maxf(0.,history_glow-dt);route_timer-=dt
	if route_timer<=0. or compass.is_empty():
		compass=guest.district.journey.hint();route_timer=.108
	queue_redraw()

func alpha(c: Color, a: float) -> Color:return Color(c.r,c.g,c.b,c.a*clampf(a,0.,1.))

func line_text(p: Vector2, s: String, px:=21, color:=PEARL,align:=0,outline:=3) -> float:
	var w:=label_font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	if align==1:p.x-=w*.5
	elif align==2:p.x-=w
	if outline>0:draw_string_outline(label_font,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,outline,alpha(INK,.79*color.a))
	draw_string(label_font,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)
	return w

func gem(p: Vector2,r: float,color: Color) -> void:
	var poly:=PackedVector2Array([p+Vector2(0,-r),p+Vector2(r*.683,0),p+Vector2(0,r),p+Vector2(-r*.683,0)])
	draw_colored_polygon(poly,color)

func flower(p: Vector2,r: float,color: Color) -> void:
	for i in 5:
		var u:=Vector2.UP.rotated(i*TAU/5.)
		var v:=u.orthogonal()
		draw_colored_polygon(PackedVector2Array([p+u*r*.218,p+(u*.487+v*.263)*r,p+(u*.831+v*.191)*r,p+u*r,p+(u*.831-v*.191)*r,p+(u*.487-v*.263)*r]),color)
	draw_circle(p,r*.127,color,true,-1,true)

func plaque(rect: Rect2,fill:=FADED,edge:=GOLD,r:=15.) -> void:
	var x:=rect.position.x;var y:=rect.position.y;var w:=rect.size.x;var h:=rect.size.y
	var a:=PackedVector2Array([Vector2(x+r,y),Vector2(x+w-r,y),Vector2(x+w,y+r),Vector2(x+w,y+h-r),Vector2(x+w-r,y+h),Vector2(x+r,y+h),Vector2(x,y+h-r),Vector2(x,y+r),Vector2(x+r,y)])
	draw_colored_polygon(a,fill)
	draw_polyline(a,alpha(edge,.54),1.15,true)
	draw_line(Vector2(x+r,y+4),Vector2(x+.29*w,y+4),alpha(edge,.323),1.23,true)
	draw_line(Vector2(x+w-r,y+h-4),Vector2(x+.679*w,y+h-4),alpha(edge,.323),1.23,true)

func bar(p: Vector2,w: float,h: float,ratio: float,color: Color) -> void:
	draw_line(p,p+Vector2(w,0),alpha(INK,.92),h+4.,true)
	draw_line(p,p+Vector2(w,0),alpha(PAPER,.172),h,true)
	if ratio>.001:draw_line(p,p+Vector2(w*ratio,0),color,h,true)
	gem(p,h*.716,color);gem(p+Vector2(w,0),h*.718,alpha(PAPER,.69))

func _draw() -> void:
	if guest==null or capture_clear:return
	view=size
	var w:=view.x;var h:=view.y
	var mid:=Vector2(w*.5,h*.5);var base:=w*.5
	var q=guest.district.journey;var d=q.duel
	tight=guest.control.touch
	if guest.overlay=="map":_map(q);return
	if guest.overlay in ["help","ended"]:_paper(q);return
	if hurt>0.:
		for j in 8:draw_rect(Rect2(Vector2.ZERO,view).grow(-j*5.),alpha(RED,hurt*(.416-j*.045)),false,5.)
	if intro>0. and not d.active:
		var a:=clampf(minf(5.747-intro,intro)*1.433,0.,1.)
		line_text(Vector2(base,h*.207),"绯 角 石 庭",42,alpha(PEARL,a),1,6)
		var high:=Vector2(base,h*.207+32.)
		line_text(high,"千灶地海   ·   留一炷香，等一席人",18,alpha(GOLD,a),1)
		for s in [-1.,1.]:
			var arm:=Vector2(float(s),0)
			draw_line(high+arm*168,high+arm*234,alpha(GOLD,a*.621),1.52,true)
			gem(high+arm*241.,5.1,alpha(GOLD,a))
	var point:=Vector2(51,56)
	flower(point,23.,FIRE if q.lit else GOLD)
	line_text(point+Vector2(38,1),"绯角石庭",26,PEARL)
	line_text(point+Vector2(165,2),"夜炉" if guest.district.dusk>.5 else "昼炉",17,TEAL)
	bar(point+Vector2(37,22),182.,6.7,d.hp/100.,TEAL if d.hp>=36 else FIRE)
	line_text(point+Vector2(233,28),str(d.hp),17,TEAL)
	var goods:="米团  %d     香炭  %d     拾记  %d / 12"%[q.meals,1 if q.has_coal() else 0,q.seen.size()]
	line_text(Vector2(42,116),goods,18,PEARL)
	if not d.active:
		if not q.lit:line_text(Vector2(42,149),["顺蹄印找双耳炉","分食或切磋，亦可绕行","带香炭回营"][2 if q.has_coal() else (1 if q.upright else 0)],18,GOLD)
		else:line_text(Vector2(42,149),"合席灶已暖   ·   随处走走",18,TEAL)
	if d.active:_fight(d,base,h)
	else:_pointer(d,base,h)
	if not tight:
		var subtitle:="轻装" if guest.district.low_detail else "细景"
		if guest.mixer.muted: subtitle+="   ·   静音"
		line_text(Vector2(w-43,52),"M  石庭图    H  操作    "+subtitle,17,PAPER,2)
		line_text(Vector2(w-43,81),"Tab  换路标    G  朝路标转身",16,PEARL,2)
		line_text(Vector2(43,h-66),Duel.ARMS[d.arm]+"    Q  换器",21,GOLD)
		var short33:="左键  出招    右键  格挡    空格  闪步    Shift  跑"
		if guest.control.controller:short33="X  出招   LB  格挡   B  闪步   A  互动   Y  分食"
		line_text(Vector2(43,h-32),short33,17,PEARL)
		if guest.district.journey.guide!="free":line_text(Vector2(w-40,h-38),Quest.GUIDE_TEXT[Quest.GUIDES.find(q.guide)],19,TEAL,2)
	else:_touch()
	if not d.failed:
		var action: String=q.prompt()
		if not action.is_empty():
			if tight:action=action.replace("E   ","取  ").replace("F   ","食  ").replace("左键", "击").replace("R   ","终  ")
			if guest.control.controller:action=action.replace("E   ","A  ").replace("F   ","Y  ").replace("左键", "X").replace("R   ","↑  ")
			var y:=h-(136. if not tight else 89.)
			var width:=label_font.get_string_size(action,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x+74.
			plaque(Rect2(base-width*.5,y-34,width,53),Color("#161a2ce6"),TEAL,11.)
			line_text(Vector2(base,y+1),action,21,PEARL,1)
	if hold>0. and not d.failed:
		var fade:=clampf(hold*2.74,0.,1.)
		var dt:=lifetime-hold
		var rebound:=cos(dt*19.)*exp(-dt*9.6)*13.
		var y:=h-(204. if not tight else 153.)+rebound
		var width:=line_text(Vector2(base,y),status,21,alpha(note_ink,fade),1,6)
		gem(Vector2(base-width*.5-19,y-7),5.,alpha(note_ink,fade))
	if q.timer>0. and not d.active and not d.failed:
		var y:=h*.565;var a:=clampf(q.timer*2.11,0.,1.)
		plaque(Rect2(base-401,y-53,802,108),alpha(FADED,a),alpha(GOLD,a))
		line_text(Vector2(base,y-12),q.story_title,22,alpha(GOLD,a),1)
		line_text(Vector2(base,y+26),q.story_line,18,alpha(PEARL,a),1)
	if d.arm==1 or d.active:
		for i in 4:
			var v:=Vector2.UP.rotated(PI*.5*i+PI*.25)
			draw_line(mid+v*6.,mid+v*(12.+hit*22.),GOLD if hit>0. else PEARL,2.2,true)
		draw_circle(mid,1.35,PEARL,true,-1,true)
	if d.failed:
		plaque(Rect2(base-297,h*.5-78,594,158),Color("#131828f4"),GOLD)
		line_text(mid+Vector2(0,-18),"坐一会儿，炉火还在",29,GOLD,1)
		line_text(mid+Vector2(0,34),"终  立即再试     取  回到营地" if tight else "R   立即再试       E   退回营地",21,PEARL,1)
func _fight(d,base: float,h: float) -> void:
	line_text(Vector2(base,49),"绯角守炉兽     ·     "+["未醒","试温","翻炉","退火"][d.stage],22,GOLD,1)
	for i in 3:bar(Vector2(base-189.+i*128,67),121.,7.,clampf((d.shells-100.*i)/100.,0.,1.),FIRE)
	if d.mode in ["wind","hit"]:
		var move: Array=Duel.MOVES[d.move_id]
		var gauge:float=d.warning() if d.mode=="wind" else 1.
		line_text(Vector2(base,104),move[0]+"     "+move[4],19,GOLD if d.mode=="wind" else RED,1,5)
		bar(Vector2(base-141,118),282,4.3,gauge,RED if gauge>.73 else GOLD)
	elif d.mode=="open":line_text(Vector2(base,108),"破壳   ·   靠近使出落花卸壳",20,TEAL,1)
	if d.opening>0:
		var y:=h*.694
		bar(Vector2(base-62,y),124,3,d.opening/292.,TEAL)
		line_text(Vector2(base,y-13),"反击",18,TEAL,1)
	if d.guard:draw_arc(Vector2(base,h*.5),24.,0.,TAU,32,TEAL if d.guard_age<=Duel.PERFECT_GUARD else PEARL,2.1,true)
	if d.dash_cd>0:draw_arc(Vector2(base,h*.5),29.,-PI*.5,-PI*.5+TAU*(1.-d.dash_cd/76.),32,FIRE,2.,true)

func _pointer(d,base: float,h: float) -> void:
	if compass.size()!=2:return
	var goal:Vector3=compass[0]
	var to: Vector3=goal-d.pos
	var z:=to.rotated(Vector3.UP,-guest.camera33.yaw)
	var dir:=Vector2(z.x,z.z).normalized()
	var p:=Vector2(base,49)
	draw_circle(p,24.,FADED,true,-1,true);draw_arc(p,24.,.07,TAU-.07,45,GOLD,1.45,true)
	if to.length()>1.4:
		var side:=dir.orthogonal()*7.
		draw_colored_polygon(PackedVector2Array([p+dir*17.,p-dir*10.+side,p-dir*5.,p-dir*10.-side]),TEAL)
	else:flower(p,14.,TEAL)
	var meter:=" %d 米"%roundi(to.length()) if guest.district.journey.guide=="free" else ""
	line_text(p+Vector2(0,50),compass[1]+meter,18,PEARL,1)

func _touch() -> void:
	var ctrl=guest.control
	var p:Vector2=ctrl.base if ctrl.walk_id>=0 else Vector2(174,view.y-141)
	draw_circle(p,92.,alpha(INK,.392),true,-1,true);draw_arc(p,92.,0.,TAU,54,PAPER,1.51,true)
	draw_circle(p+ctrl.stick*67.,28.,alpha(PAPER,.67),true,-1,true)
	var spots:Dictionary=ctrl.centers(view)
	for key in spots:
		var hot:bool=ctrl.held.has(key)
		var r:float=ctrl.radius(key)
		draw_circle(spots[key],r,alpha(INK,.854 if hot else .521),true,-1,true)
		draw_arc(spots[key],r,0.,TAU,42,TEAL if hot else GOLD,2.2 if hot else 1.13,true)
		line_text(spots[key]+Vector2(0,8),ctrl.BUTTONS[key],23,TEAL if hot else PEARL,1)

func _paper(q) -> void:
	var done:bool=guest.overlay=="ended"
	var base:=view*.5
	draw_rect(Rect2(Vector2.ZERO,view),alpha(INK,.627))
	var box:=Vector2(771.,364.) if done else Vector2(884.,610.)
	plaque(Rect2(base-box*.5,box),Color("#162233f8"),GOLD,31.)
	var top:=base.y-box.y*.5
	flower(Vector2(base.x,top+47.),20.,FIRE)
	if done:
		line_text(Vector2(base.x,top+106),"炉火还在，席位也留着。" if q.lit else "这一程，就走到这里。",30,GOLD,1)
		line_text(Vector2(base.x,top+160),"石庭拾记    %d / 12      ·      食兽相识    %d / 3"%[q.seen.size(),q.fed.size()],21,PEARL,1)
		line_text(Vector2(base.x,top+205),"已保存本区旅程",19,TEAL,1)
		line_text(Vector2(base.x,top+295),"轻触返回" if tight else "Enter  再坐一会儿           X  离开独立试玩",20,PAPER,1)
	else:
		line_text(Vector2(base.x,top+103),"绯角石庭   ·   旅人手札",28,GOLD,1)
		var rows:=[
			["走动与环顾","W A S D 走   ·   Shift 跑   ·   鼠标环顾与滚轮远近"],
			["收炉和返营","E 互动，扶正香炉、复燃或在入口席垫存档收席"],
			["分食与绕行","F 分米团安抚。东西小路能绕开石角兽。"],
			["切磋","左键或 J 出招   ·   右键或 K 格挡   ·   空格闪步"],
			["卸壳","Q 换器。看亮纹反击，破壳后靠近按 R 终结或重试。"],
			["认路","M 看图，滚轮放大，拖动平移   ·   Tab 换路   ·   G 转向"],
			["明暗与声音","N 昼夜   ·   L 轻装   ·   B 静音   ·   F5 存档   ·   F9 读档"],
			["手柄","双摇杆   ·   A 互动   ·   X 出招   ·   Y 安抚   ·   B 闪步"],
			["肩键与触控","LB 挡   ·   RB 换   ·   ↑ 终结   ·   触屏左移右看，多指可用"]]
		for i in rows.size():
			var p:=Vector2(base.x-393,top+159.+i*43.12)
			line_text(p,rows[i][0],19,TEAL);line_text(p+Vector2(153,0),rows[i][1],18,PEARL)
		line_text(Vector2(base.x,top+565),"点按回到石庭" if tight else "H 或 Esc    回到石庭           X    存档后离开",19,GOLD,1)

func map_change(zoom: float,pan: Vector2) -> void:
	var old:=map_zoom
	map_zoom=clampf(map_zoom*pow(1.243,zoom),1.,54.)
	map_pan=map_pan*(map_zoom/old)+pan
	var limit:float=minf(size.x,size.y-176.)*.5*map_zoom
	map_pan=map_pan.clamp(Vector2.ONE*-limit,Vector2.ONE*limit)
	dirty=true

func toggle_map() -> void:
	map_zoom=1.;map_pan=Vector2.ZERO;dirty=true

func _map(q) -> void:
	var w:=view.x;var h:=view.y
	var base:=Vector2(w*.5,h*.5+9.)
	var side:=minf(h-154.,w-402.)
	var z:=side*map_zoom/4096.
	var center:=base+map_pan
	draw_rect(Rect2(Vector2.ZERO,view),Color("#111d2afa"))
	var extent:=side*map_zoom*.5
	var region:=Rect2(center-Vector2.ONE*extent,Vector2.ONE*extent*2.)
	draw_rect(region,Color("#27323e"));draw_rect(region,alpha(GOLD,.46),false,1.2,true)
	for j in range(-3,4):
		var u:=j*extent*.25
		draw_line(center+Vector2(u,-extent),center+Vector2(u,extent),alpha(PAPER,.07),1.,true)
		draw_line(center+Vector2(-extent,u),center+Vector2(extent,u),alpha(PAPER,.07),1.,true)
	for route in map_lines:
		var route_line: PackedVector2Array=map_lines[route]
		var points:=PackedVector2Array()
		for pt in route_line:points.append(center+pt*z)
		var highlight:bool=q.guide==route or (q.guide=="home" and q.home_route==route)
		var tint:=PAPER if route in ["west","east","north"] else Color("#958888")
		draw_polyline(points,alpha(INK,.75),7.3 if highlight else 4.86,true)
		draw_polyline(points,TEAL if highlight else tint,3.93 if highlight else 1.714,true)
	var occupied:=[]
	var pt_player:=center+Vector2(q.duel.pos.x,q.duel.pos.z-8192.)*z
	for kind in ["gate","landmark","spawn","rest","room","bridge","underpass","memory","hearth"]:
		if kind in ["rest"] and map_zoom<1.54:continue
		if kind in ["room","memory","hearth","bridge","underpass"] and map_zoom<4.:continue
		for item in places:
			if item.kind!=kind:continue
			var p:=center+Vector2(item.position.x,item.position.z-8192.)*z
			if p.x<62 or p.x>w-96 or p.y<84 or p.y>h-97:continue
			var title:String=item.get("title","入口")
			if kind=="gate":title=guest.district.place.GATE_NAMES[item.id]
			var color:=TEAL if kind in ["gate","rest"] else GOLD
			if item.get("index",-1) in q.seen:color=Color("#91b0aa")
			if kind=="landmark":flower(p,11.8,FIRE)
			else:gem(p,7.7,color)
			var length2:=label_font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
			for off in [Vector2(14,-19),Vector2(-length2-15,-19),Vector2(8,10),Vector2(-length2*.5,-42)]:
				var box:=Rect2(p+Vector2(off),Vector2(length2+5,24))
				var skip:=false
				for used in occupied:
					if used.intersects(box):skip=true;break
				if not skip:
					line_text(box.position+Vector2(1,18),title,16,color);occupied.append(box);break
	var dir:=Vector2.UP.rotated(-guest.camera33.yaw)
	draw_circle(pt_player,12.,INK,true,-1,true)
	draw_colored_polygon(PackedVector2Array([pt_player+dir*14.,pt_player-dir*7.+dir.orthogonal()*7.,pt_player-dir*4.,pt_player-dir*7.-dir.orthogonal()*7.]),PEARL)
	draw_rect(Rect2(0,0,w,76),INK);draw_rect(Rect2(0,h-76,w,76),INK)
	flower(Vector2(56,39),18,FIRE)
	line_text(Vector2(92,47),"千灶地海   ·   绯角石庭",24,PEARL)
	line_text(Vector2(w*.5,47),"北   ↑",20,GOLD,1)
	line_text(Vector2(w-48,47),"图   收起      路   换路" if tight else "M   收起        Tab   换路标",18,TEAL,2)
	var lenmark:=1000 if map_zoom<2.1 else (200 if map_zoom<8. else (50 if map_zoom<32. else 10))
	bar(Vector2(42,h-42),lenmark*z,2.,1.,GOLD)
	line_text(Vector2(54+lenmark*z,h-36),"%d 米"%lenmark,17,GOLD)
	line_text(Vector2(.5*w,h-35),Quest.GUIDE_TEXT[Quest.GUIDES.find(q.guide)],21,TEAL,1)
	line_text(Vector2(w-48,h-37),"拾记 %d / 12    ·    歇脚 %d / 12"%[q.seen.size(),q.stops.size()],18,PEARL,2)
