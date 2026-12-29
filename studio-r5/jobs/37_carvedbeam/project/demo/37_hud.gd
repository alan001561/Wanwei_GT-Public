extends Control
## 演示专用。将提示贴在画面边缘，正文保留笔画外沿。
const Atlas:=preload("37_atlas.gd")
const IVORY:=Color("fff3d5")
const GOLD:=Color("ffd48a")
const DARK:=Color("211617")
const PAPER:=Color("fae9c6")
const RED:=Color("8f271a")
const GREEN:=Color("194749")
var atlas:=Atlas.new()
var demo
var face:Font
var hint:={}
var headline:=""
var note:=""
var ttl:=0.0
var lift:=0.0
var menu:=""
var focus:=0
var controller:=false
var touch:=false
var pointer:=Vector2.ZERO
var pad:=Vector2.ZERO
var moving:=Vector2.ZERO
var next_label:=""
var next_dist:=0.0
var next_yaw:=0.0
var prev_state:=""
var _t:=0.0
var _refresh_clock:=0.0
var panels: Array[Rect2]=[]
var items: Array=[]

func setup(owner37) -> void:
	demo=owner37
	face=demo.land.fabric.typeface
	name="37_小札"
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(atlas)
	atlas.bind(demo,face)
	resized.connect(queue_redraw)

func tell(title: String,body: String,seconds:=4.0) -> void:
	headline=title
	note=body
	ttl=seconds
	lift=1.0
	queue_redraw()

func options(kind: String) -> void:
	menu=kind
	focus=0
	panels.clear()
	match kind:
		"end": items=["记下行程并结束","继续走走"]
		"rest": items=["接着走","新一程 · 保留原记录到下次保存","关闭独立演示"]
		"pause": items=["回到廊上","查看行图","记录脚下位置","从记录继续","收听 / 静音","操作手册","关闭独立演示"]
		"help":items=["收起手册"]
		_: items=[]
	queue_redraw()

func slide(step: int) -> void:
	if items.is_empty(): return
	focus=posmod(focus+step,items.size())
	queue_redraw()

func menu_index(p: Vector2) -> int:
	for j in panels.size():
		if panels[j].has_point(p):return j
	return -1

func _process(dt: float) -> void:
	if not is_instance_valid(demo): return
	_t+=dt
	_refresh_clock+=dt
	if atlas.visible or menu!="": return
	ttl=maxf(0,ttl-dt)
	lift=maxf(0.0,lift-dt*3.26)
	if _refresh_clock<.049 and lift<=0: return
	_refresh_clock=0.0
	hint=demo.land.target_at(demo.rider.position)
	var target: Dictionary=demo.guidance()
	var diff:Vector3=target.p-(demo.rider.position-demo.land.START)
	next_label=target.label
	next_dist=diff.length()
	next_yaw=atan2(diff.x,-diff.z)+demo.rider.yaw
	queue_redraw()

func _ink(at: Vector2,text: String,sz: int,color: Color,edge:=true) -> void:
	if edge:
		draw_string_outline(face,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,6,DARK)
	draw_string(face,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,color)

func _tag(at: Vector2,key: String,radius:=19.0) -> void:
	var p:=PackedVector2Array()
	for j in 8:
		p.append(at+Vector2.from_angle((.5+j)*TAU/8)*radius)
	draw_colored_polygon(p,PAPER)
	p.append(p[0])
	draw_polyline(p,RED,2.6,true)
	var width:=face.get_string_size(key,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x
	_ink(at+Vector2(-width*.5,7),key,20,RED,false)

func _action_hint() -> void:
	if hint.is_empty():return
	var txt: String=hint.title
	var width:=face.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,26).x
	var p:=Vector2(size.x-width-(169 if touch else 62),size.y*.736)
	_ink(p,txt,26,IVORY)
	_tag(p-Vector2(36,10),"触" if touch else ("A" if controller else "E"),23)
	if hint.kind=="select" and demo.land.stage==0:
		_ink(p+Vector2(-47,34),"点「木」换色" if touch else ("肩键换木" if controller else "Q / R 选择木色"),20,GOLD)

func _compass() -> void:
	var p:=Vector2(size.x-93,89)
	draw_circle(p,44,Color("241d1b9a"),true,-1,true)
	draw_arc(p,44,0,TAU,64,GOLD,1.7,true)
	for j in 12:
		var vec:=Vector2.from_angle(j*TAU/12+demo.rider.yaw-PI*.5)
		draw_line(p+vec*40,p+vec*(33 if j%3==0 else 37),IVORY,1.5,true)
	var arrow:=Vector2.from_angle(next_yaw-PI*.5)
	var t:=arrow.orthogonal()
	draw_colored_polygon(PackedVector2Array([p+arrow*31,p+t*8-arrow*12,p-arrow*6,p-t*8-arrow*12]),GOLD)
	_ink(p+Vector2.from_angle(demo.rider.yaw-PI*.5)*58+Vector2(-9,6),"北",18,IVORY)
	var txt:="%s  %d 米"%[next_label,roundi(next_dist)]
	_ink(p+Vector2(40-face.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x,92),txt,20,IVORY)

func _draw_menu() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("15121999"))
	var w:=628.0 if menu!="help" else 789.0
	var h:=188+items.size()*58.0 if menu!="help" else 594.0
	var c:=size*.5
	var tl:=c-Vector2(w,h)*.5
	draw_rect(Rect2(tl,Vector2(w,h)),PAPER)
	draw_rect(Rect2(tl+Vector2.ONE*11,Vector2(w-22,h-22)),Color("986642"),false,1.6)
	var title: String={"pause":"歇   脚","end":"归 程 石","rest":"灯 火 已 留","help":"行 走 手 册"}[menu]
	_ink(tl+Vector2(46,63),title,31,RED,false)
	if menu=="help":
		var lines:=["W A S D / 左摇杆　行走　　Shift / 左扳机　快行",
			"鼠标 / 右摇杆　转镜　　E / A　交互或开门",
			"Q、R / 肩键　在前坊换木　　M / Y　行图",
			"T / 方向键上　时辰与檐雨　　L / 方向键下　简化",
			"F5 记录　F9 读取　N 静音　H 隐藏小札　Esc 暂停",
			"行图滚轮缩放、拖动平移。空格切换远近，Tab / X 换层。",
			"触屏左侧拖动行走，右侧拖动转镜，双指缩放行图。",
			"邀约可搁置。归程石在入口以南七步半。"]
		for j in lines.size(): _ink(tl+Vector2(47,116+42*j),lines[j],22,DARK,false)
	else:
		var info: String=demo.land.LABELS[demo.land.stage]
		if menu=="rest": info="已记录    ·    读过旧物 %d / 12"%demo.land.seen.size()
		_ink(tl+Vector2(47,104),info,22,GREEN,false)
	panels.clear()
	for j in items.size():
		var item:=Rect2(tl+Vector2(43,h-58*(items.size()-j)-46),Vector2(w-86,49))
		panels.append(item)
		if j==focus:
			draw_rect(item,GREEN)
			_ink(item.position+Vector2(14,32),"◆",20,GOLD,false)
		_ink(item.position+Vector2(48,33),items[j],23,IVORY if focus==j else DARK,false)
	_ink(tl+Vector2(44,h-20),"方向选择    ·    确认  A / Enter    ·    返回  B / Esc",17,INK_COLOR,false)

const INK_COLOR:=Color("4c311e")

func touch_point(id: String) -> Vector2:
	match id:
		"use": return Vector2(size.x-89,size.y-144)
		"map": return Vector2(size.x-89,size.y-275)
		"menu":return Vector2(56,size.y-61)
		"wood":return Vector2(size.x-211,size.y-98)
		_:return Vector2(177,size.y-167)

func _draw() -> void:
	if not is_instance_valid(demo) or atlas.visible:return
	if menu!="":
		_draw_menu()
		return
	if demo.hide_hud: return
	_ink(Vector2(55,64),"百榫悬廊",32,IVORY)
	_ink(Vector2(207,61),"北庭   /   "+demo.air.TIMES[demo.air.mood],19,GOLD)
	draw_line(Vector2(57,81),Vector2(283,81),GOLD,1.47)
	_ink(Vector2(55,117),demo.land.LABELS[demo.land.stage],24,IVORY)
	for j in range(5):
		var c:=Vector2(63+24*j,144)
		draw_circle(c,5,DARK)
		draw_arc(c,4,0,TAU,20,GOLD,1.7,true)
		if j<=demo.land.stage: draw_circle(c,3.1,GOLD)
	_ink(Vector2(203,151),"留物  %02d / 12    六坊  %d / 6"%[demo.land.seen.size(),demo.land.crafts.worked.size()],18,IVORY)
	_compass()
	_action_hint()
	if ttl>0:
		var y:=size.y-(289 if touch else 156)+19*lift*lift-4*sin(lift*PI)
		_ink(Vector2(57,y),headline,26,GOLD)
		if note!="":
			var max_width:=size.x-(396 if touch else 312)
			var line:=""
			var baseline:=y+38
			for ch in note:
				if face.get_string_size(line+ch,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x>max_width:
					_ink(Vector2(57,baseline),line,22,IVORY)
					line=""
					baseline+=30
				line+=ch
			_ink(Vector2(57,baseline),line,22,IVORY)
	if not touch:
		var row:="左摇杆 行走     A 交互     Y 行图     开始 歇脚" if controller else "WASD 行走     E 交互     M 行图     T 时辰     Esc 歇脚"
		_ink(Vector2(54,size.y-42),row,19,IVORY)
	else:
		var base:=pad if pad!=Vector2.ZERO else touch_point("stick")
		draw_circle(base,68,Color("21171964"))
		draw_arc(base,68,0,TAU,40,IVORY,2.7)
		draw_circle(base+moving*41,22,IVORY)
		for id in ["use","map","menu","wood"]:
			if id=="wood" and (hint.get("kind")!="select" or demo.land.stage!=0): continue
			var use_label:String={"door":"门","story":"阅","table":"席","workshop":"作","fit":"合","return":"归",
				"view":"望","terminus":"返","select":"取"}.get(hint.get("kind",""),"问")
			_tag(touch_point(id),{"use":use_label,"map":"图","menu":"歇","wood":"木"}[id],44)
