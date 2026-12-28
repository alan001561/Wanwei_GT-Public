extends Control
## 薄铜边与白瓷色字。不依赖外部图集或操作系统字体文件路径。

const PAPER := Color("f4f2de")
const BRASS := Color("ffcf82")
const MIST := Color("a5cfdb")
const DARK := Color(.021,.065,.108,.86)
const WARM := Color("f2a353")
const ICE := Color("80d4e3")
const EMERALD := Color("76d7bc")
var face := SystemFont.new()
var view
var hint := ""
var hint_time := 0.
var accepted := true
var compact := false
var refreshed := 0.
var show_keys := false
var _plates := {}

func _init() -> void:
	face.font_names = PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","PingFang SC","WenQuanYi Micro Hei"])
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	name = "18_ledger"

func notice(text: String, ok: bool=true) -> void:
	hint = text
	accepted = ok
	hint_time = 3.18
	queue_redraw()

func _process(delta: float) -> void:
	hint_time = maxf(0.,hint_time-delta)
	refreshed += delta
	if refreshed>=.04:
		refreshed = 0.
		queue_redraw()

func _paper(rect: Rect2, fill: Color=DARK, edge: Color=Color(.62,.88,.94,.19)) -> void:
	var key := str(fill)+str(edge)
	if not _plates.has(key):
		var plate := StyleBoxFlat.new()
		plate.bg_color = fill
		plate.set_corner_radius_all(11)
		plate.border_color = edge
		plate.set_border_width_all(1)
		_plates[key] = plate
	draw_style_box(_plates[key],rect)

func _text(p: Vector2, words: String, px: int, color: Color=PAPER, width: float=-1, center: bool=false) -> void:
	var mode := HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT
	draw_string(face,p+Vector2(0,1.25),words,mode,width,px,Color(.01,.035,.06,.58*color.a))
	draw_string(face,p,words,mode,width,px,color)

func _flake(p: Vector2, r: float) -> void:
	for i in 6:
		var dir := Vector2.UP.rotated(i*PI/3.)
		draw_line(p,p+dir*r,ICE,1.65,true)
		for k in [-1,1]:
			draw_line(p+dir*r*.54,p+dir*r*.54+dir.rotated(.78*k)*r*.35,ICE,1.45,true)
	draw_circle(p,3.,BRASS,true,-1.,true)

func _meter(p: Vector2, progress: float, tint: Color, width: float=166.) -> void:
	draw_line(p,p+Vector2(width,0),Color(.58,.78,.85,.25),5.0,true)
	draw_line(p,p+Vector2(width*progress,0),tint,5.,true)
	draw_circle(p+Vector2(width*progress,0),3.54,PAPER,true,-1.,true)

func _guide(p: Vector2, width: float) -> void:
	var place = view.place
	var aim: Vector3 = view.way.turn-place.focus
	var turn: float = atan2(aim.x,-aim.z)+view.yaw
	draw_circle(p,22.,Color(.19,.38,.44,.48))
	draw_arc(p,22.,0.,TAU,44,Color(.98,.87,.62,.54),1.2,true)
	var points := PackedVector2Array()
	for q in [Vector2(0,-15),Vector2(10,10),Vector2(0,5),Vector2(-10,10)]:
		points.append(p+q.rotated(turn))
	draw_colored_polygon(points,BRASS)
	var label: String = {"sled":"推上冰橇","fill":"眠乳冷窖 · 接乳","serve":"问火暖房 · 制酪","return":"归灯 · 保存歇脚"}[place.objective()]
	_text(p+Vector2(35,-3),label,18,PAPER,width-66.)
	_text(p+Vector2(35,19),"%s   ·   %d 米" % [view.way.road,roundi(view.way.distance)],15,MIST,width-66.)

func _draw() -> void:
	if not view or not view.place.floor_valid:
		return
	var place = view.place
	compact = size.x<1110.
	var margin := 19. if compact else 32.
	var w := size.x
	var h := size.y
	if place.ended:
		draw_rect(Rect2(Vector2.ZERO,size),Color(.018,.058,.093,.55))
		var panel := Rect2((size-Vector2(554,298))*.5,Vector2(554,298))
		_paper(panel)
		_flake(panel.position+Vector2(277,48),24.)
		_text(panel.position+Vector2(0,106),"两碗雪酪，等一人来" if place.stage==2 else "归灯已系，暖房还在",30,PAPER,554.,true)
		_text(panel.position+Vector2(0,153),"这一程已写入本地隔离档",18,BRASS,554.,true)
		_text(panel.position+Vector2(0,189),"再入坊时，木桌与保冷箱都留在原处。",17,MIST,554.,true)
		_text(panel.position+Vector2(0,254),"回车  继续走走      F9  读档      Esc  离开",17,PAPER,554.,true)
		return
	_paper(Rect2(margin,margin,266,104))
	_flake(Vector2(margin+33,margin+34),17.)
	_text(Vector2(margin+60,margin+39),"白绒冰坊",24)
	_text(Vector2(margin+186,margin+37),"千灶地海",14,BRASS)
	_text(Vector2(margin+19,margin+82),"暖意",16,MIST)
	_meter(Vector2(margin+72,margin+76),place.warmth,ICE.lerp(WARM,place.warmth))
	_paper(Rect2(w-margin-294,margin,294,78))
	_guide(Vector2(w-margin-254,margin+37),267.)
	var carried: String = ["空箱  ·  尚未接乳","冰乳  ·  棉绳已系","雪酪  ·  已留两碗"][place.stage]
	_paper(Rect2(w-margin-294,margin+86,294,53))
	_text(Vector2(w-margin-278,margin+119),carried,16,EMERALD if place.stage==2 else PAPER)
	_text(Vector2(w-margin-108,margin+119),"推行中" if place.pushing else "已停橇",16,BRASS)
	if place.tea>0.:
		_text(Vector2(margin+10,margin+134),"姜汤余温   %d 秒" % ceili(place.tea),17,BRASS)
	elif place.warmth<.29:
		_text(Vector2(margin+10,margin+134),"风很冷，可走梁下的背风道",17,PAPER)
	var action: String = place.nearby()
	if not action.is_empty():
		var caption: String = "E    "+place.prompt_for(action)
		var width := face.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x+60.
		_paper(Rect2((w-width)/2.,h-146,width,54),Color(.059,.108,.136,.94),Color(.97,.77,.43,.8))
		_text(Vector2((w-width)/2.,h-111),caption,20,BRASS,width,true)
	if hint_time>0.:
		var fade := clampf(hint_time*3.,0.,1.)
		var ty := h-190 if not action.is_empty() else h-115
		var tone := PAPER if accepted else BRASS
		var width := minf(w-24.,face.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x+44.)
		_paper(Rect2((w-width)/2.,ty-31,width,45),Color(.016,.046,.08,.8*fade),Color(.1,.4,.54,.13*fade))
		_text(Vector2((w-width)/2.,ty),hint,19,Color(tone,fade),width,true)
	_paper(Rect2(margin,h-67,w-2*margin,45),Color(.024,.056,.086,.79))
	var keys := "WASD 行走      右键环视      E 动手      Q 停橇 / 推橇      Shift 快走      F5 保存      F9 读档      H 帮助"
	if compact:
		keys = "WASD 行走   ·   E 动手   ·   Q 推停   ·   右键环视   ·   H 帮助"
	_text(Vector2(margin,h-38),keys,16,MIST,w-2*margin,true)
	if show_keys:
		var at := Vector2(margin,margin+155)
		_paper(Rect2(at,Vector2(382,224)))
		for i in 6:
			var lines := ["冰梁双灯引往冷窖，单灯通背风路。","方向键或按住鼠标右键转动视角。",
				"接乳前握住推杆，制酪时靠近木桶。","N  昼夜    L  低档    M  静音    G  归灯",
				"F5  存档    F9  读档    Esc  退出访客版","H  收起帮助"]
			_text(at+Vector2(20,34+i*32),lines[i],16,BRASS if i==0 else PAPER)
