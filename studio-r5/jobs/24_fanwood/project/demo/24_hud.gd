extends Control
## 只显示随身物和手边动作，中央给岩缝、幡尾与穗留出视线。
const Controls=preload("24_controls.gd")
var controls:Controls
const IVORY:=Color("#fff3d4")
const LIGHT:=Color("#d4e7d3")
const GOLD:=Color("#ffcc80")
const TINT:=Color("#8fd1ab")
const INK:=Color("#102a2ce8")
const SHADE:=Color("#0a1c22b8")
const RED:=Color("#e97c4c")
var face:SystemFont
var hint:=""
var pocket:=""
var prompt:=""
var message:=""
var remaining:=0.
var pop:=0.
var stage:=""
var fraction:=-1.
var finished:=false
var show_keys:=true
var story:=""
var direction:=""

func caption(text:String,way:String) -> void:
	if story==text and direction==way: return
	story=text
	direction=way
	queue_redraw()

func _ready() -> void:
	face=SystemFont.new()
	face.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","PingFang SC","Source Han Sans SC"])
	face.allow_system_fallback=true
	resized.connect(queue_redraw)

func sync(next_hint:String,inventory:String,action:String,task:String,progress:float,done:bool) -> void:
	if next_hint==hint and pocket==inventory and prompt==action and stage==task and is_equal_approx(fraction,progress) and finished==done:
		return
	hint=next_hint
	pocket=inventory
	prompt=action
	stage=task
	fraction=progress
	finished=done
	queue_redraw()

func notify(line:String) -> void:
	message=line
	remaining=4.0
	pop=0.0
	queue_redraw()

func _process(dt:float) -> void:
	if remaining<=0: return
	remaining=maxf(0,remaining-dt)
	pop=minf(1.0,pop+dt*4.2)
	if remaining==0: message=""
	queue_redraw()

func _plate(p:Vector2,w:float,h:float,color:Color) -> void:
	# 短切角与扇骨相接，取消全屏遮罩。
	var v:=PackedVector2Array([p+Vector2(8,0),p+Vector2(w,0),p+Vector2(w,h-8),p+Vector2(w-8,h),p+Vector2(0,h),p+Vector2(0,8)])
	draw_colored_polygon(v,color)

func _words(text:String,p:Vector2,px:int,color:Color) -> void:
	draw_string(face,p+Vector2(0,1.4),text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,SHADE)
	draw_string(face,p,text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func _width(text:String,px:int) -> float:
	return face.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x

func _fan(o:Vector2,r:float) -> void:
	for i in 7:
		var a:=lerpf(-2.69,-.45,float(i)/6.0)
		draw_line(o,o+Vector2.from_angle(a)*r,GOLD if i%3==0 else TINT,1.6,true)
	draw_arc(o,r,-2.69,-.45,28,TINT,2.3,true)
	draw_circle(o,3,RED,true,-1,true)

func _draw() -> void:
	if face==null or size.x<1.0: return
	var short:=size.x<900
	var touch:=controls!=null and controls.touch_display
	var pad:=controls!=null and controls.device>=0 and not touch
	var margin:=18.0 if short else 30.0
	var width:=size.x
	var height:=size.y
	var title:="青扇风林"
	var cap:=maxf(249.,_width(hint,16)+37.)
	_plate(Vector2(margin,margin),cap,83.,INK)
	_fan(Vector2(margin+32,margin+42),21.)
	_words(title,Vector2(margin+65,margin+37),23,IVORY)
	_words("千灶地海",Vector2(margin+170,margin+37),14,TINT)
	_words(hint,Vector2(margin+17,margin+68),16,LIGHT)
	if not direction.is_empty() and not finished:
		var route:=Vector2(margin,margin+89.)
		_plate(route,_width(direction,16)+35.,37.,INK)
		_words(direction,route+Vector2(17,25),16,GOLD)
	var mwidth:=_width(pocket,17)+36
	var right:=Vector2(width-margin-mwidth,margin)
	if right.x<cap+margin*2: right=Vector2(margin,margin+(89 if direction.is_empty() else 131))
	_plate(right,mwidth,44,INK)
	_words(pocket,right+Vector2(18,29),17,GOLD)
	if fraction>=0.0:
		_plate(right+Vector2(0,49),mwidth,42,INK)
		_words(stage,right+Vector2(17,73),15,LIGHT)
		draw_line(right+Vector2(14,83),right+Vector2(mwidth-14,83),Color("#41605b"),3)
		draw_line(right+Vector2(14,83),right+Vector2(14+(mwidth-28)*clampf(fraction,0,1),83),GOLD,3)
	if not prompt.is_empty() and not finished:
		var label:=prompt.replace("E    ","") if touch else (prompt.replace("E    ","A    ") if pad else prompt)
		var pw:=_width(label,19)+46
		var at:=Vector2((width-pw)*.5,height-128)
		_plate(at,pw,46,INK)
		draw_line(at+Vector2(5,9),at+Vector2(5,38),RED,3,true)
		_words(label,at+Vector2(23,30),19,IVORY)
	var detail:=message if not message.is_empty() else story
	if not detail.is_empty() and not finished:
		var px:=17
		if _width(detail,px)>width-margin*2-44:
			px=maxi(12,floori(px*(width-margin*2-44)/_width(detail,px)))
		var mw:=minf(width-margin*2,_width(detail,px)+44)
		var dy:=0. if message.is_empty() else 11.*pow(1.-pop,2)*cos(pop*4.9)
		var point:=Vector2((width-mw)*.5,height-191+dy)
		_plate(point,mw,44,INK)
		_words(detail,point+Vector2(22,29),px,LIGHT if message.is_empty() else GOLD)
	if touch and not finished:
		var pad_center:=controls.origin if controls.holding("pad") else Vector2(121.,height-119.)
		draw_circle(pad_center,73.,SHADE)
		draw_arc(pad_center,67.,0.,TAU,48,TINT,1.4,true)
		draw_circle(pad_center+controls.pad*53.,18.,GOLD)
		var keys:=Controls.icons(size)
		for k:String in keys:
			var name_:String={"use":"互动","wind":"借风","guide":"路签","run":"快跑"}[k]
			draw_circle(keys[k],42.,INK)
			draw_arc(keys[k],38.,0.,TAU,48,GOLD if controls.holding(k) else TINT,2.2,true)
			_words(name_,keys[k]+Vector2(-17.,6.),17,IVORY)
	elif show_keys and not finished:
		var help:="WASD 行走    Shift 快跑    空格 借风    E 互动    右键转向    G 路签    F5 存档    N 日夜    L 画质    M 静音    H 收起"
		if short: help="WASD 行走    E 互动    空格 借风    右键转向    G 路签"
		if pad: help="左杆行走    右杆转向    A 互动    LB 快跑    RB 借风    X 路签    Y 存档"
		var w:=_width(help,15)+31
		var at:=Vector2((width-w)*.5,height-51)
		_plate(at,w,32,SHADE)
		_words(help,at+Vector2(15,22),15,LIGHT)
	if finished:
		var at:=size*.5-Vector2(185,74)
		_plate(at,370,148,INK)
		_fan(at+Vector2(54,60),29)
		_words("已保存这趟归程",at+Vector2(103,61),24,IVORY)
		var tip:="轻触屏幕继续探索" if touch else ("按 A 或开始键继续" if pad else "回车继续探索     Esc 退出本地试玩")
		_words(tip,at+Vector2(185.-_width(tip,17)*.5,111),17,GOLD)
