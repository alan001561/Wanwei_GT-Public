extends Control

const T=preload("res://districts/glass_deep/39_bronzespring/39_topology.gd")
const K=preload("res://districts/glass_deep/39_bronzespring/39_kitchen.gd")
const Atlas=preload("39_map.gd")
const INK:=Color("112c2e")
const SHADOW:=Color("0e2023")
const PAPER:=Color("fff2d7")
const PALE:=Color("c3e2d4")
const GOLD:=Color("ffca71")
const BRASS:=Color("ac6b34")
const JADE:=Color("74d3ba")
const DARK:=Color("142722")
var host
var face:Font
var title_face:Font
var atlas
var mode:="walk"
var modal_index:=0
var hits:Array=[]
var feedback:=""
var feedback_hold:=0.
var interaction:=""
var last_area:=""
var touch_ui:=false
var pad_ui:=false
var total_time:=.0
var compact:=false
var _hint_popup:=.0
var _hint_name:=""
var _intro:=8.9
var _button_flash:=0.
var _chosen:=""
var _state_seen:=""
var _tip_text:=""
var _guide_hold:=0.
var _show_tutorial:=true

func setup(game) -> void:
	host=game
	face=game.part.library.font(false)
	title_face=game.part.library.font(true)
	atlas=Atlas.new(self)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	focus_mode=Control.FOCUS_ALL
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	touch_ui=DisplayServer.is_touchscreen_available()
	queue_redraw()

func say(text:String,kind:="note") -> void:
	feedback=text
	feedback_hold=6.37 if kind in ["read","serve","bath"] else (4.028 if text.length()>21 else 2.668)
	_button_flash=.274
	queue_redraw()

func update_time(dt:float) -> void:
	total_time+=dt
	feedback_hold=maxf(0.,feedback_hold-dt)
	_hint_popup=maxf(.0,_hint_popup-dt)
	_intro=maxf(.0,_intro-dt)
	_button_flash=maxf(.0,_button_flash-dt)
	if host!=null:
		var next:String=host.part.nearby()
		if next!=interaction:
			interaction=next
			_hint_popup=.311
		var region:="泉宫前庭"
		var p:Vector3=host.walk.position
		var best:=INF
		for key in T.YARDS:
			var delta:float=p.distance_to(T.BASE+T.YARDS[key][0])
			if delta<best and delta<39.:
				region=T.YARDS[key][1]
				best=delta
		if best==INF and p.distance_to(T.BASE)>52.:
			for point in host.part.topology.nearest_points:
				var delta:float=p.distance_squared_to(point[0])
				if delta<best:
					best=delta
					region=point[1]
		if region!=last_area:
			last_area=region
			_hint_name=region
			_guide_hold=2.12
	_guide_hold=maxf(.0,_guide_hold-dt)
	queue_redraw()

func ink(at:Vector2,text:String,sz:int=23,tint:=PAPER,title:=false,outline:=0) -> void:
	var font:Font=title_face if title else face
	if outline>0:draw_string_outline(font,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,outline,SHADOW)
	draw_string(font,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,tint)

func _width(text:String,sz:int,title:=false) -> float:
	var f:Font=title_face if title else face
	return f.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x

func _center(at:Vector2,text:String,sz:int,tint:Color,title:=false,line:=0) -> void:
	ink(at-Vector2(_width(text,sz,title)*.5,0),text,sz,tint,title,line)

func _box(rect:Rect2,tint:Color,corner:=12.,border:=0.,edge:=PAPER) -> void:
	var s:=StyleBoxFlat.new()
	s.bg_color=tint
	s.set_corner_radius_all(roundi(corner))
	if border>.01:
		s.set_border_width_all(roundi(border))
		s.border_color=edge
	s.anti_aliasing=true
	draw_style_box(s,rect)

func _diamond(p:Vector2,r:float,color:Color,filled:bool) -> void:
	var vertices:=PackedVector2Array([p+Vector2.UP*r,p+Vector2.RIGHT*r,p+Vector2.DOWN*r,p+Vector2.LEFT*r,p+Vector2.UP*r])
	if filled:draw_colored_polygon(vertices,color)
	else:draw_polyline(vertices,color,2.,true)

func mark_button(rect:Rect2,text:String,action:String,focus:bool,sz:=23) -> void:
	var fg:Color=DARK if focus else PAPER
	_box(rect,GOLD if focus else INK,rect.size.y*.358,2.,PAPER if focus else PALE)
	if focus:_diamond(rect.position+Vector2(17.,rect.size.y*.5),5.2,DARK,true)
	_center(rect.get_center()+Vector2(0,sz*.329),text,sz,fg)
	hits.append([rect,action])

func button_at(p:Vector2) -> String:
	for i in range(hits.size()-1,-1,-1):
		if hits[i][0].has_point(p):return hits[i][1]
	return ""

func items() -> Array:
	match mode:
		"return":return [["继续走走","cancel"],["保存进度","save"],["存档并结束本程","finish"]]
		"finish":return [["从归灯继续","cancel"],["另起一程","fresh_confirm"],["离开独立试玩","leave"]]
		"confirm":return [["保留当前旅程","cancel"],["开新程 · 旧档保留","fresh"]]
		"help":return [["继续漫游","cancel"],["引泉图","map"],["存档","save"],["读档","load"],["切换天色","weather"],["高低档","low"],["声音开关","mute"],["另起一程","fresh_confirm"]]
	return []

func menu(next:String) -> void:
	mode=next
	modal_index=0
	host.walk.reset()
	host.walk.enabled=next=="walk"
	hits.clear()
	if next=="map":atlas.begin(host.walk.position)
	if next!="walk":grab_focus()
	else:release_focus()
	queue_redraw()

func navigate(action:String) -> String:
	if mode=="map":
		match action:
			"cancel","map","help":return "cancel"
			"prev","out":atlas.zoom(-1)
			"next","in":atlas.zoom(1)
			"up":atlas.pan.y-=111./atlas.ratio
			"down":atlas.pan.y+=111./atlas.ratio
			"left":atlas.pan.x-=111./atlas.ratio
			"right":atlas.pan.x+=111./atlas.ratio
			"accept":atlas.pan=Vector2.ZERO
		return ""
	if mode=="walk":return action
	var choices:=items()
	if action in ["left","up","prev","down","right","next"] and not choices.is_empty():
		modal_index=posmod(modal_index+(-1 if action in ["up","left","prev"] else 1),choices.size())
		host.sounds.cue("select")
		return ""
	if action=="accept" and not choices.is_empty():return choices[modal_index][1]
	if action=="help":return "cancel"
	if action=="cancel" or action in ["save","load","weather","low","mute","map","finish","fresh_confirm","fresh"]:return action
	return ""

func _draw() -> void:
	if host==null or not is_instance_valid(host):return
	hits.clear()
	compact=size.x<1200. or size.y<704.
	if mode=="map":
		atlas.draw(host.part,host.walk,host.guide,size)
		return
	if mode!="walk":
		_modal()
		return
	var k=host.part.kitchen
	var g=host.guide
	var anchor:=Vector2(34.,44.)
	var cuisine:bool=k.state.vessel>=0
	if g.showing:
		var text:String=k.invitation() if g.route.is_empty() else g.route_label+" · 还需 %.0f 米"%g.remaining
		var margin:float=clampf(_width(text,22)+108.,356.,586.)
		_box(Rect2(anchor+Vector2(-11,-24),Vector2(margin,77)),Color("112c2eef"),18.)
		var p:=anchor+Vector2(23.,14.)
		draw_arc(p,22.,0.,TAU,36,BRASS,2.3,true)
		for i in 9:
			var q:=p+Vector2.UP.rotated(i*TAU/9.)*21.
			_diamond(q,4.14,GOLD if int(k.state.flavors)&(1<<i) else PALE,bool(int(k.state.flavors)&(1<<i)))
		_center(p+Vector2(.0,6.),str(k.taste_count()),18,PAPER)
		ink(anchor+Vector2(64.,6.),last_area+"   ·   九鼎热泉宫",20,JADE,true)
		ink(anchor+Vector2(64.,37.),text,22,PAPER)
		if g.has_target:
			var needle:=Vector2(size.x*.5,57.)
			var a:=float(g.angle)
			var goal_line:String=g.caption+"  %.0f 米"%g.remaining
			var w:=_width(goal_line,20)
			_box(Rect2(needle+Vector2(-w*.5-40.,-23.),Vector2(w+73,47)),Color("112c2eea"),23.)
			var arr:=PackedVector2Array()
			for q in [Vector2(0,-13.),Vector2(8.,10.),Vector2(0,6.),Vector2(-8.,10.)]:
				arr.append(needle+Vector2(-w*.5-17.,0)+q.rotated(a))
			draw_colored_polygon(arr,GOLD)
			ink(needle+Vector2(-w*.5+4.,7.),goal_line,20,PAPER)
	if _intro>0. and not cuisine and not touch_ui:
		var note:="WASD 行走   右键拖视角   Shift 跑步" if not pad_ui else "左摇杆行走   右摇杆环顾   右肩跑步"
		ink(Vector2(36.,size.y-38.),note,21,PAPER,false,6)
	elif cuisine:
		# 单行本地状态，文字及形状均能辨识。
		var selected:String=K.VESSELS[int(k.state.vessel)]
		var state_line:=selected+"  ·  "+("已入席" if k.state.delivered else "%d 毫升  %d ℃"%[roundi(k.state.water_ml),roundi(k.state.water_c)])
		var bottom:=Vector2(32.,size.y-48.)
		_box(Rect2(bottom+Vector2(-7.,-28.),Vector2(_width(state_line,21)+76.,52.)),Color("102628ed"),18.)
		var top:=bottom+Vector2(21.,-4.)
		draw_arc(top,14.,.1,PI-.1,28,PALE,2.2,true)
		draw_line(top+Vector2(-16,-2),top+Vector2(16,-2),PALE,2.,true)
		draw_line(top+Vector2(-7.,13),top+Vector2(7.,13),PALE,2.,true)
		if k.amount()>.0:draw_line(top+Vector2(-10,4),top+Vector2(lerpf(-10.,10.,k.amount()),4),GOLD,4.,true)
		ink(bottom+Vector2(48.,5.),state_line,21,PAPER)
	mark_button(Rect2(size.x-248,27,117,52),"地图" if touch_ui else ("返回 · 图" if pad_ui else "M  地图"),"map",false,20)
	mark_button(Rect2(size.x-124,27,99,52),"菜单" if touch_ui else ("菜单" if pad_ui else "H  帮助"),"help",false,20)
	if touch_ui:
		var mid:Vector2=host.walk.finger_origin if host.walk.left_touch>=0 else Vector2(168.,size.y-192.)
		draw_arc(mid,68.,0.,TAU,40,Color("fff3d8bf"),2.1,true)
		draw_circle(mid+host.walk.finger_move*65.,24.,Color("fff3d89b"),true,-1.,true)
		if interaction=="":mark_button(Rect2(size.x-149.,size.y-152.,112.,79.),"引路","guide",false)
	_prompt(k)
	_feedback()

func _feedback() -> void:
	if feedback_hold<=0.:return
	var width:float=minf(794.,size.x*.63)
	var lines:=PackedStringArray()
	var sentence:=""
	for symbol in feedback:
		if _width(sentence+symbol,23)>width:
			lines.append(sentence)
			sentence=""
		sentence+=symbol
	lines.append(sentence)
	var pos:=Vector2(size.x*.5,size.y-179.-(lines.size()-1)*32.)
	if mode!="walk":pos.y=size.y-59.-(lines.size()-1)*32.
	for j in lines.size():
		_center(pos+Vector2(0.,j*32.),lines[j],23,PAPER,false,7)

func _prompt(k) -> void:
	if interaction=="":return
	var label:String=k.describe(interaction)
	var hint:String="轻触 " if touch_ui else ("A  " if pad_ui else "E  ")
	var pos:=Vector2(size.x*.5,size.y-98.)
	var anim:=clampf(_button_flash/.274,.0,1.)
	pos.y-=sin(anim*PI)*6.
	var width:=maxf(246.,_width(hint+label,24)+58.)
	var rect:=Rect2(pos.x-width*.5,pos.y-33.,width,65.)
	mark_button(rect,hint+label,"accept",true,24)
	if interaction in ["mix","flow","shelf"]:
		mark_button(Rect2(rect.position.x-72.,rect.position.y,62.,65.),"‹" if touch_ui else ("X" if pad_ui else "Q"),"prev",false,24)
		mark_button(Rect2(rect.end.x+10.,rect.position.y,62.,65.),"›" if touch_ui else ("Y" if pad_ui else "R"),"next",false,24)
		if interaction=="shelf" and not touch_ui:_center(pos+Vector2(0.,62.),"左右换盏 · 确认捧持",19,PAPER,false,6)
	if interaction in ["mix","flow","pour"]:
		_center(pos+Vector2(0.,-49.),"泉温 %d ℃   ·   %d 毫升 / 秒"%[int(k.temp()),int(k.rate())],21,PALE,false,6)
	if k.active!="":
		var progress:float=k.amount() if k.active=="fill" else clampf(k.active_time/1.42,0.,1.)
		draw_line(rect.position+Vector2(18.,59.),rect.position+Vector2(18.+progress*(width-36.),59.),BRASS,4.1,true)

func _modal() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("061c20ae"))
	var choices:=items()
	var wide:=mode=="help"
	var w:=minf(size.x-74.,1031. if wide else 612.)
	var h:=minf(size.y-82.,663. if wide else 467.)
	var rect:=Rect2((size-Vector2(w,h))*.5,Vector2(w,h))
	_box(rect,Color("f2e8cb"),21.,3.,GOLD)
	var origin:=rect.position+Vector2(47.,69.)
	var headline:String={"return":"归灯处","help":"行旅手记","finish":"这一程，汤还暖着","confirm":"从头走一程"}[mode]
	ink(origin,headline,39,DARK,true)
	draw_line(origin+Vector2(0,21),origin+Vector2(w-94,21),BRASS,1.8,true)
	var index:=0
	if wide:
		var rows:Array=[
			["走动与环顾","WASD 或双摇杆 · 右键拖动视角"],
			["快走","Shift 或右肩 · 左指推远"],
			["调泉与借盏","Q / R 或 X / Y 换档 · E 或 A 确认"],
			["引泉图","M 或返回键 · 滚轮缩放 · 方向键平移"],
			["引路","V 或左肩开关 · 封口可循灯返回"],
			["天色与细节","T 换天色 · L 切高低档 · N 静音"],
			["记下脚步","F5 保存 · F9 重读 · 归灯处可结束"],
			["今日","%s   %s   %s"%[host.sky.SKY[host.sky.mode],"简化" if host.part.simple else "精细","无声" if host.sounds.muted else "有声"]]]
		var step:float=(h-149.)/8
		for pair in rows:
			var pt:=origin+Vector2(0.,68.+index*step)
			ink(pt,pair[0],21,Color("69432b"),true)
			ink(pt+Vector2(151.,0.),pair[1],19,INK)
			index+=1
	else:
		var sub:String={"return":"归灯常亮。存档后可从此处继续行走。","confirm":"新的旅程另存一代，已经保存的记录会留下。","finish":"九味已入席，旧路与风灯仍在。" if host.part.kitchen.state.delivered else "已为你保留下次回来的位置。"}[mode]
		ink(origin+Vector2(0.,69.),sub,21,DARK)
	for i in choices.size():
		var bh:=51. if wide else 58.
		var y:float=origin.y+36.+i*(h-149.)/8 if wide else origin.y+116.+i*76.
		var box:=Rect2(rect.end.x-259. if wide else rect.position.x+61.,y,208. if wide else w-122.,bh)
		mark_button(box,choices[i][0],choices[i][1],i==modal_index,22)
	_feedback()
