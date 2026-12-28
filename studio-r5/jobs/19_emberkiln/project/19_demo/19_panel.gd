extends Control

# 屏幕上的釉色盘、石道指向和火候均从当前旅程读数。交互热区与绘制共用矩形。
const P = preload("res://districts/glass_deep/19_emberkiln/19_plan.gd")
const Batch = preload("res://districts/glass_deep/19_emberkiln/19_batch.gd")
const Stories = preload("res://districts/glass_deep/19_emberkiln/19_memories.gd")
const Atlas = preload("19_atlas.gd")
const INK := Color("14212aed")
const WASH := Color("14212ad7")
const IVORY := Color("fff1d0")
const DULL := Color("d8d2bd")
const GOLD := Color("f6bb6a")
const JADE := Color("88dfd4")
const RED := Color("f08d66")
const EDGE := Color("ebc78a54")
const INSET := Color("111c25b8")
var journey: Node3D
var help_open := false
var map_open := false
var touch_mode := false
var regions: Dictionary = {}
var font := SystemFont.new()
var font_title := SystemFont.new()
var scale_ui := 1.0
var viewport_size := Vector2.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font.font_names = PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","PingFang SC","Noto Sans CJK SC"])
	font_title.font_names = PackedStringArray(["STZhongsong","SimSun","Songti SC","Noto Serif CJK SC","Microsoft YaHei UI"])
	font_title.font_weight = 600

func hit_at(pos: Vector2) -> String:
	for key in regions:
		if regions[key].has_point(pos/scale_ui):
			return key
	return ""

func _text(value: String, x: float, y: float, px: int, color: Color, limit := -1.0, centered := false, heading := false) -> void:
	var f := font_title if heading else font
	var align := HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	if limit>0.0 and f.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>limit:
		while px>11 and f.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>limit:
			px -= 1
	draw_string(f,Vector2(x,y),value,align,limit,px,color)

func _plaque(rect: Rect2, tint: Color, rim := EDGE, cut := 9.0) -> void:
	var p := rect.position
	var q := rect.end
	var points := PackedVector2Array([p+Vector2(cut,0),Vector2(q.x-cut,p.y),Vector2(q.x,p.y+cut),
		q-Vector2(0,cut),q-Vector2(cut,0),Vector2(p.x+cut,q.y),Vector2(p.x,q.y-cut),p+Vector2(0,cut)])
	draw_colored_polygon(points,tint)
	points.append(points[0])
	draw_polyline(points,rim,1.05,true)

func _mark(center: Vector2, s: float, color: Color, progress := 1.0) -> void:
	# 瓮印，外圈随转轮与火候推进。
	draw_arc(center,s,-PI*0.5,PI*1.5,54,Color(color,0.31),1.3,true)
	draw_arc(center,s,-PI*0.5,-PI*0.5+TAU*maxf(progress,0.008),60,color,2.2,true)
	for side in [-1,1]:
		var p := PackedVector2Array()
		for a in [Vector2(0,-0.44),Vector2(0.34,-0.44),Vector2(0.24,-0.31),Vector2(0.46,-0.05),
				Vector2(0.48,0.14),Vector2(0.35,0.42),Vector2(0.27,0.48),Vector2(0.27,0.59),Vector2(0,0.59)]:
			p.append(center+Vector2(a.x*side,a.y)*s)
		draw_polyline(p,color,1.7,true)
	draw_arc(center-Vector2(0,0.11*s),s*0.339,0.23*PI,0.77*PI,22,color,1.2,true)

func _chip(tag: String, title: String, x: float, y: float, width: float, active := false) -> void:
	var rect := Rect2(x,y,width,39)
	_plaque(rect,Color("235454ed") if active else WASH,JADE if active else EDGE,6)
	regions[tag] = rect
	_text(title,x+4,y+25,15,IVORY if not active else JADE,width-8,true)

func _compass(w: float) -> void:
	var center := Vector2(w*0.5,47)
	var theta: float = journey.goal_azimuth
	var width := 314.0
	_plaque(Rect2(center.x-width/2,19,width,60),WASH,EDGE,12)
	var h := Vector2(sin(theta),-cos(theta))
	var left := Vector2(h.y,-h.x)
	var c := center+Vector2(-120,1)
	draw_arc(c,18.4,0,TAU,54,Color(JADE,0.54),1.4,true)
	draw_colored_polygon(PackedVector2Array([c+13*h,c-h*8+left*7,c-h*4,c-h*8-left*7]),JADE)
	_text(journey.goal_text,center.x-89,46,19,IVORY,159,false,true)
	_text("%d 米" % ceili(journey.goal_m),center.x+75,49,17,JADE,72,true)
	var next := "前方" if absf(theta)<0.38 else ("转身" if absf(theta)>2.66 else ("右侧" if theta>0 else "左侧"))
	if journey.goal_m<1.75:
		next = "已到"
	_text(("循路中" if journey.walking_guide else "引路")+"   ·   "+next,center.x-89,67,13,DULL,205)

func _work(w: float, h: float) -> void:
	var b = journey.district.batch
	var phase: int = b.phase
	var color := JADE if b.glaze==0 else RED
	var bottom := h-21
	var box := Rect2(21,bottom-111,343,111)
	_plaque(box,INK)
	var center := box.position+Vector2(44,48)
	_mark(center,26,color,b.progress() if journey.wait_time>0 else 1.0)
	_text(P.FORMS[b.form][0],box.position.x+84,box.position.y+34,23,IVORY,113,false,true)
	_text(P.FIRES[b.glaze],box.position.x+194,box.position.y+33,15,color,132)
	var status := Batch.WORDS[phase] as String
	if phase==Batch.Phase.EMPTY and b.served>0:
		status = "已添 %d 席   ·   可再做一只" % b.served
	_text(status,box.position.x+84,box.position.y+63,17,DULL,239)
	var next: int = Batch.NEXT[phase]
	for j in range(7):
		var pos := box.position+Vector2(23+43.5*j,88)
		var lit := j<=next
		var col := (GOLD if j==next else color) if lit else Color("516068")
		if j<6:
			draw_line(pos,pos+Vector2(43.5,0),col if j<next else Color("526168"),1.6,true)
		draw_circle(pos,4.35 if j==next else 2.8,col)
		if j==next:
			draw_arc(pos,7.5,0,TAU,24,Color(col,0.79),1.0,true)
	_text("%d" % b.issued,box.end.x-42,box.end.y-18,13,DULL,32,true)
	var station: int = journey.nearby
	if station in [0,1] and phase<=Batch.Phase.CLAY:
		_chip("form","换器形" if touch_mode else "Q  换器形",21,bottom-160,128)
	if station in [0,1,2] and phase<=Batch.Phase.SHAPED:
		_chip("glaze","换窑气" if touch_mode else "G  换窑气",159 if station<2 and phase<=Batch.Phase.CLAY else 21,bottom-160,128)
	var rect := Rect2(w-251,bottom-78,230,78)
	var action: bool = journey.accepting or station>=0 or journey.on_return or journey.gate_id!=""
	_plaque(rect,Color("183b3eec") if journey.accepting else INK,JADE if journey.accepting else EDGE)
	regions["action" if action else "walk"] = rect
	var badge := rect.position+Vector2(36,39)
	draw_circle(badge,21,Color(JADE if journey.accepting else GOLD,0.12))
	draw_arc(badge,21,0,TAU,48,JADE if journey.accepting else GOLD,1.5,true)
	_text(("动" if action else "行") if touch_mode else ("E" if action else "空格"),badge.x-20,badge.y+6,17,IVORY,40,true)
	var local_name := "随行"
	if station>=0:
		local_name = P.WORK[station][1]
	elif journey.on_return:
		local_name = "归灯"
	elif journey.gate_id!="":
		local_name = "此路暂止"
	elif journey.can_read_story():
		local_name = Stories.title(journey.story_near)
	_text(local_name,badge.x+33,badge.y-5,14,DULL,151)
	_text(journey.prompt,badge.x+33,badge.y+21,20,JADE if journey.accepting else IVORY,153)
	if not touch_mode:
		_text("WASD 走   ·   拖动转镜   ·   Shift 跑   ·   H 帮助",w*0.5-203,h-31,14,IVORY,406,true)

func _instruction(w: float, h: float) -> void:
	var rect := Rect2((w-574)*0.5,(h-393)*0.5,574,393)
	_plaque(rect,Color("12202afa"),GOLD,13)
	var p := rect.position
	_text("窑 背 行 笺",p.x,p.y+47,27,IVORY,574,true,true)
	_text("循着石道去做一只自己的汤盅，或先去山涧走走。",p.x,p.y+80,16,JADE,574,true)
	var controls := [
		["W A S D  /  Shift","行走、跑步。拖动转镜，滚轮调整距离"],
		["空格  /  F","循路或停步、朝向下一处路标"],
		["E  /  Q  /  G","动手、换器形、换窑气。转轮前选形，浸釉前选色"],
		["C  /  N  /  L","近看、明暗、细饰。V 静音，F6 至 F8 调环境、动作、乐声"],
		["Tab  /  R  /  F5","换路、归灯引路、手动保存。M 看图，空手读故事"],
		["手柄","A 动手，X 换形，Y 换釉，B 返程。方向键上下调光与细饰"],
		["触屏","左侧拖行，右侧转镜。点选行笺和右下操作"],
	]
	for i in range(controls.size()):
		var y := p.y+120+i*31
		_text(controls[i][0],p.x+26,y,16,GOLD,154)
		_text(controls[i][1],p.x+185,y,15,IVORY,364)
	_chip("help","收起行笺",p.x+214,p.y+332,146,true)

func _end(w: float, h: float) -> void:
	draw_rect(Rect2(0,0,w,h),Color("0d152697"))
	var p := Vector2((w-528)*0.5,(h-316)*0.5)
	_plaque(Rect2(p,Vector2(528,316)),INK,GOLD,16)
	_mark(p+Vector2(264,57),27,GOLD)
	var b = journey.district.batch
	_text("灯 留 一 盏" if b.served>0 else "窑 背 归 途",p.x,p.y+128,30,IVORY,528,true,true)
	if b.served>0:
		var lamp = journey.district.home_lamp
		var line := "小满席把%s倒扣，给你做了只铃。" % lamp.title if b.seen & (1<<lamp.MEMORY) else "小满席捎来一件回礼。下次到灯下，记得近看。"
		_text(line,p.x+14,p.y+153,15,GOLD,500,true)
	_text("领回 %d 件   ·   共饮 %d 席   ·   路上记忆 %d / 12" % [b.issued,b.served,Stories.total(b.seen)],p.x,p.y+182,18,JADE,528,true)
	_text("临时试玩，未写入旅档" if journey.transient_run or journey.damaged else "已保存炉记。下次仍从窑背出发。",p.x,p.y+211,16,DULL,528,true)
	_chip("resume","继续游览  E",p.x+68,p.y+237,183)
	_chip("leave","离开火庭  Esc",p.x+277,p.y+237,183,true)

func _draw() -> void:
	if not is_instance_valid(journey) or not journey.running or size.x<1:
		return
	scale_ui = clampf(minf(size.x/1120.0,size.y/652.0),0.32,1.28)
	viewport_size = size/scale_ui
	var w := viewport_size.x
	var h := viewport_size.y
	draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE*scale_ui)
	regions.clear()
	if journey.completed:
		_end(w,h)
		return
	if map_open:
		Atlas.paint(self,journey,w,h)
		return
	var top := Rect2(21,20,241,64)
	_plaque(top,INK)
	_mark(Vector2(54,52),20,GOLD)
	_text("赤 瓮 火 庭",86,50,23,IVORY,156,false,true)
	_text("千灶地海   ·   "+("夜火" if journey.dark else "岩光")+("   ·   轻装" if journey.district.low else ""),86,72,13,DULL,164)
	_compass(w)
	_chip("map",("行路图" if touch_mode else "M  行路图")+"  %d/12" % Stories.total(journey.district.batch.seen),21,94,158,journey.story_goal>=0)
	_chip("quiet","开声" if journey.district.sound.muted else "静音",188,94,74,journey.district.sound.muted)
	_chip("route",("换路" if touch_mode else "Tab")+"  "+journey.WAYNAMES[journey.destination],w-314,21,124)
	_chip("home","归灯" if touch_mode else "R  归灯",w-181,21,91,journey.destination==1)
	_chip("help","笺" if touch_mode else "H",w-80,21,58,help_open)
	var look := "收镜" if journey.close_view else ("看碗铃" if journey.can_see_bell() else ("看旧事" if journey.can_read_story() else "近看"))
	_chip("look",look if touch_mode else "C  "+look,w-124,72,102,journey.close_view)
	if touch_mode:
		_chip("night","换岩光" if journey.dark else "换夜火",21,142,116,journey.dark)
		_chip("detail","展细饰" if journey.district.low else "收细饰",146,142,116,journey.district.low)
		_chip("save","保存",w-234,72,102)
		# 当右下也显示循路时，两个位置都要能独立点按。
		_chip("walk_top","停步" if journey.walking_guide else "循路",w-124,121,102,journey.walking_guide)
		if journey.finger_left>=0:
			var pos: Vector2 = journey.stick_origin/scale_ui
			draw_circle(pos,55,INSET)
			draw_arc(pos,55,0,TAU,48,JADE,1.25,true)
			draw_circle(pos+journey.touch_vector*42,16,JADE)
	_work(w,h)
	if journey.story_view>=0 and journey.close_view and journey.can_read_story():
		var row: Array = Stories.ROWS[journey.story_view]
		var base := h-193.0
		_plaque(Rect2(w*0.5-307,base-30,614,70),INK,GOLD)
		_text(row[5],w*0.5-296,base-4,17,IVORY,592,true)
		_text(row[6] if journey.transient_run or journey.saved_revision==journey.district.batch.revision else journey.note,w*0.5-281,base+23,16,JADE,562,true)
	elif journey.note_left>0.0:
		var age: float = journey.note_duration-journey.note_left
		var offset := 11.0*exp(-13.5*maxf(age,0))*cos(age*16.5)
		var base := h-161+offset
		var len_px := clampf(font.get_string_size(journey.note,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+53,224,512)
		_plaque(Rect2((w-len_px)/2.0,base-29,len_px,43),INK,EDGE)
		_text(journey.note,(w-len_px)/2.0+12,base,17,IVORY,len_px-24,true)
	if help_open:
		regions.clear()
		_instruction(w,h)
