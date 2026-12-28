extends Control

const Base := "res://districts/glass_deep/16_cloudwell/"
const Plan = preload(Base+"16_plan.gd")
const Water = preload(Base+"16_water.gd")
const IVORY := Color("fff2ce")
const GREEN := Color("9ddccc")
const GOLD := Color("f3c77a")
const RUST := Color("c06033")
const INK := Color("102a30ea")
const LINE := Color("8dad9d88")
const SOFT := Color("bdcec3")
const GUIDE := ["循水","割谷","添火","送饭","同席"]
var guest
var font16 := SystemFont.new()
var words := ""
var duration := 0.0
var elapsed := 0.0
var refresh := 0.0
var panel := StyleBoxFlat.new()
var strip := StyleBoxFlat.new()
var key_cap := StyleBoxFlat.new()
var draw_calls := 0

func _init() -> void:
	name="16_井台手记"
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	font16.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","PingFang SC","WenQuanYi Micro Hei","sans-serif"])
	style(panel,INK,15,Color("95afa47a"))
	style(strip,Color("0b2026d9"),21,Color("c1ae7766"))
	style(key_cap,Color("325155ed"),7,Color("85bfa770"))

func style(s: StyleBoxFlat, bg: Color, r: int, edge: Color) -> void:
	s.bg_color=bg
	s.set_corner_radius_all(r)
	s.set_border_width_all(1)
	s.border_color=edge
	s.anti_aliasing=true

func say(message: String, seconds := 3.35) -> void:
	words=message
	duration=seconds
	elapsed=0.0
	queue_redraw()

func tick(dt: float) -> void:
	elapsed+=dt
	refresh-=dt
	if refresh<=0:
		queue_redraw()
		refresh=1.0/30.0 if elapsed<.35 or guest.controls.move_finger>=0 else .069

func text(p: Vector2, s: String, font_size := 18, tint := IVORY, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(font16,p,s,align,width,font_size,tint)

func mid(p: Vector2,s: String,fs:=18,tint:=IVORY,w:=410.0) -> void:
	text(p-Vector2(w*.5,0),s,fs,tint,w,HORIZONTAL_ALIGNMENT_CENTER)

func rice(p: Vector2, s: float, tint: Color) -> void:
	var points:=PackedVector2Array()
	for i in 15:
		var k:=i/14.0
		var q:=p+Vector2(-.29+k*.39+.176*k*k,.56-1.39*k+.33*k*k)*s
		points.push_back(q)
		if i>=4 and i%2==0:
			var v:=Vector2(-.098,-.16)*s
			draw_line(q,q+v,tint,2.7,true)
			draw_line(q+Vector2(0,.065*s),q+Vector2(.166,.057)*s,tint,2.7,true)
	draw_polyline(points,tint,1.6,true)

func _draw() -> void:
	if guest==null or not guest.is_node_ready() or size.x<40:
		return
	draw_calls+=1
	if guest.mode=="play":
		play_hud()
	elif guest.mode=="map":
		draw_map()
	else:
		draw_menu()
	if elapsed<duration and words!="":
		var width:=minf(size.x-76.0,clampf(48.0+words.length()*18.6,255.0,874.0))
		var t:=clampf(elapsed/.27,0,1)-1.0
		var y:=size.y-166+(-t*t*(2.67*t+1.67))*14.0
		if guest.mode in ["pause","end"]:
			y=size.y-63
		draw_style_box(strip,Rect2((size.x-width)*.5,y,width,46))
		mid(Vector2(size.x*.5,y+30),words,18,IVORY,width-22)

func play_hud() -> void:
	var w=guest.district.water
	var area:=Rect2(30,27,278,86)
	draw_style_box(panel,area)
	draw_arc(Vector2(73,70),28,-PI*.86,PI*.94,51,Color("b18856"),1.4,true)
	rice(Vector2(73,70),31,GOLD)
	text(Vector2(117,65),"云井悬田",26)
	text(Vector2(118,91),"千灶地海   ·   "+("夜井" if guest.darkness>.5 else "天光井"),15,GREEN)
	var cx:=size.x*.5
	if not guest.guide.is_empty():
		var info: Dictionary=guest.guide
		var dir: Vector3=(info.p-guest.pivot.position).rotated(Vector3.UP,-guest.yaw)
		var a:=atan2(dir.x,-dir.z)
		var p:=Vector2(cx-112,53)
		var d:=Vector2(sin(a),-cos(a))
		draw_style_box(strip,Rect2(cx-139,28,278,50))
		draw_arc(p,15.2,0,TAU,43,LINE,1.2,true)
		if info.distance<1.84:
			draw_circle(p,4.8,GOLD)
		else:
			var v:=Vector2(-d.y,d.x)
			draw_colored_polygon(PackedVector2Array([p+d*12,p+v*6-d*7,p-d*4,p-v*6-d*7]),GOLD)
		text(Vector2(cx-84,60),info.title,18)
		var length_display := "%.2f 公里"%(info.distance/1000.0) if info.distance>999 else "%d 米"%ceili(info.distance)
		text(Vector2(cx+28,59),length_display,15,GREEN,92,HORIZONTAL_ALIGNMENT_RIGHT)
	var x:=size.x-253
	draw_style_box(panel,Rect2(x,27,223,126))
	var state:=0
	if w.joined: state=1
	if w.grain>0 or w.meal>0: state=2
	if w.meal>=Water.Meal.CARRIED: state=3
	if w.meal==Water.Meal.SHARED: state=4
	text(Vector2(x+20,57),"一饭相聚",18)
	text(Vector2(x+113,56),GUIDE[state],16,GOLD)
	text(Vector2(x+181,56),"☰" if guest.controls.touch_visible else "Esc",15,SOFT)
	for r in 4:
		for j in 3:
			var i:=r*3+j
			var pos:=Vector2(x+21+r*47+j*13,72+(j%2)*2)
			var c:=Color("477c77").lerp(GREEN,w.wet[i]/1000.0) if w.wet[i] else Color("705745")
			if w.crop(i)==Water.Crop.STUBBLE: c=Color("b1733f")
			elif w.crop(i)==Water.Crop.RIPE: c=GOLD
			draw_line(pos+Vector2(0,14),pos+Vector2(3.8,0),c,8,true)
	text(Vector2(x+20,130),"来水 %d / 4"%w.tier(),15,SOFT)
	text(Vector2(x+116,130),"云谷 %d 束"%w.grain,15,GOLD)
	if not guest.nearest.is_empty():
		var action: String=guest.district.title_for(guest.nearest)
		var hint: String="触碰" if guest.controls.touch_visible else ("A" if guest.controls.pad>=0 else "E")
		var span:=maxf(244.0,action.length()*20.7+109.0)
		var left:=cx-span*.5
		draw_style_box(strip,Rect2(left,size.y-105,span,56))
		draw_style_box(key_cap,Rect2(left+14,size.y-94,51,34))
		mid(Vector2(left+39,size.y-71),hint,17,GOLD,49)
		text(Vector2(left+82,size.y-70),action,19,IVORY,span-94)
	if guest.controls.touch_visible:
		var pad: Vector2=guest.controls.start if guest.controls.move_finger>=0 else Vector2(131,size.y-119)
		draw_circle(pad,71,Color("13333563"))
		draw_arc(pad,66,0,TAU,62,LINE,1.5,true)
		draw_circle(pad+guest.controls.touch_motion*48,24,Color("d5e7d993"))
		var use:=size-Vector2(105,112)
		draw_circle(use,58,INK)
		draw_arc(use,53,0,TAU,60,GOLD,1.5,true)
		mid(use+Vector2(0,7),"动手",20,IVORY,100)
	else:
		var keys: String="左摇杆 移动    右摇杆 转镜    Y 路图" if guest.controls.pad>=0 else "WASD 移动    Shift 快行    Tab 路图"
		text(Vector2(36,size.y-27),keys,15,IVORY)
		text(Vector2(size.x-369,size.y-27),"C 对准路标    R 返程    Esc 手记",15,IVORY,333,HORIZONTAL_ALIGNMENT_RIGHT)

func menu_entries() -> Array:
	if guest.mode=="end":
		return [["load","续读旅程","F9"],["use","从井台重新出发","E"]]
	return [["pause","继续行走","Esc"],["map","查看路图","Tab"],["save","保存旅程","F5"],["load","继续上卷","F9"],
		["home","收起返程指引" if guest.guiding else "指引回程","R"],["night","换到白昼" if guest.dark_target>0 else "换到夜间","N"],
		["detail","恢复细观" if guest.district.low else "轻装游览","L"],["mute","恢复声音" if guest.district.sound.muted else "收起声音","M"]]

func menu_rect(i: int) -> Rect2:
	var top: float=size.y*.5+(11 if guest.mode=="end" else -118)
	return Rect2(size.x*.5-209+(i%2)*215,top+floori(i/2.0)*72,203,57)

func menu_at(p: Vector2) -> String:
	var list:=menu_entries()
	for i in list.size():
		if menu_rect(i).has_point(p):
			return list[i][0]
	return ""

func draw_menu() -> void:
	var c:=size*.5
	var done: bool=guest.mode=="end"
	var h:=323 if done else 569
	draw_rect(Rect2(Vector2.ZERO,size),Color("061b207d"))
	draw_style_box(panel,Rect2(c-Vector2(255,h*.5),Vector2(510,h)))
	var title:=c-Vector2(0,h*.5-77)
	rice(title-Vector2(102,8),29,GOLD)
	mid(title,"旅程已保存" if done else "井 台 手 记",30)
	var intro: String="留一碗饭，等下次相聚。" if done and guest.district.water.meal==Water.Meal.SHARED else ("沿原路再见。" if done else "竹槽在东手边，沿井光下到谷田。")
	mid(title+Vector2(0,41),intro,17,GREEN)
	var options:=menu_entries()
	for i in options.size():
		var area:=menu_rect(i)
		draw_style_box(key_cap,area)
		text(area.position+Vector2(14,35),options[i][1],17)
		text(area.position+Vector2(149,35),options[i][2],15,GOLD,39,HORIZONTAL_ALIGNMENT_RIGHT)
	if not done:
		mid(c+Vector2(0,198),"鼠标转镜 · 滚轮调远近 · E 动手 · H 隐藏手记",15,SOFT,460)
		mid(c+Vector2(0,229),"走到出生点南边的返程席，可保存并结束。",15,GREEN,460)
	else:
		mid(c+Vector2(0,118),"本地旅程已结束，可关闭窗口。",16,SOFT)

func map_point(q: Vector3, far_view: bool) -> Vector2:
	var origin:=Vector2(1040,746) if far_view else Vector2(3,-39)
	var zoom: float=minf((size.y-215.0)/(2800 if far_view else 128),(size.x-210.0)/(2400 if far_view else 133))
	return size*.5+(Vector2(q.x,q.z)-origin)*zoom

func needs_far_map(p: Vector3) -> bool:
	# 保留当前位置、朝向、标题和下方操作说明的空间。
	var safe:=Rect2(44,94,size.x-88,size.y-184)
	return p.distance_to(Vector3(0,0,-36))>97 or not safe.has_point(map_point(p,false))

func add_map_point(line: PackedVector2Array, q: Vector3, far_view: bool) -> bool:
	var point:=map_point(q,far_view)
	var area:=Rect2(30,79,size.x-60,size.y-155)
	if area.has_point(point):
		line.append(point)
		return true
	if not line.is_empty():
		var start:=line[-1]
		var delta:=point-start
		var t:=1.0
		for i in 2:
			if delta[i]>.00001:
				t=minf(t,(area.end[i]-start[i])/delta[i])
			elif delta[i]<-.00001:
				t=minf(t,(area.position[i]-start[i])/delta[i])
		line.append(start+delta*t)
	return false

func draw_map() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("0a2229e9"))
	var p: Vector3=guest.pivot.position-Plan.SPAWN
	var far_view:=needs_far_map(p)
	mid(Vector2(size.x*.5,61),"千灶地海 · 远路" if far_view else "云井悬田 · 井台近图",29)
	for name in Plan.ROADS:
		var line:=PackedVector2Array()
		for q in Plan.ROADS[name]:
			if not add_map_point(line,q,far_view):
				break
		if line.size()>=2:
			var ink:=Color("549996") if name=="ford" else (Color("bc9160") if name=="west" else Color("607c75"))
			draw_polyline(line,ink,4.7 if not far_view else 3.4,true)
	if not far_view:
		for f in Plan.FIELDS:
			var a:=map_point(f.center,false)
			var v: float=guest.district.water.wet[f.id]/1000.0
			var ink:=Color("875c39").lerp(Color("9dba6b"),v)
			for s in [-6,0,6]:
				draw_arc(a+Vector2(0,39+s),38,-2.012,-1.13,11,ink,3.7,true)
		for i in Plan.PLACES.size():
			var b:=map_point(Plan.PLACES[i],false)
			draw_circle(b,5.7,GOLD)
			text(b+Vector2(11 if i==5 else -89,6),["歇肩席","验水尺","轮灌坊","晾穗棚","蒸饭灶","留种楼"][i],16)
		for pair in [[Vector3(-25,0,-47),"望井桥 · 下层浅滩",-160],[Vector3(41,-5,-25),"旱埂",17],[Plan.BACK,"归程",15]]:
			text(map_point(pair[0],false)+Vector2(pair[2],4),pair[1],16,GREEN)
	else:
		for id in Plan.GATES:
			var a:=map_point(Plan.GATES[id][0],true)
			draw_circle(a,5,GOLD)
			text(a+Vector2(13,6),"东口" if id=="D16_17" else "南口",17)
		text(map_point(Vector3.ZERO,true)-Vector2(90,5),"云井台",18)
	if not guest.guide.is_empty():
		var path:=PackedVector2Array()
		for q in guest.guide.route:
			if not add_map_point(path,q,far_view):
				break
		if path.size()>=2:
			draw_polyline(path,GOLD,2.55,true)
	var mark:=map_point(p,far_view)
	draw_circle(mark,8,IVORY)
	draw_circle(mark,5.2,RUST)
	draw_line(mark,mark+Vector2(-sin(guest.yaw),-cos(guest.yaw))*19,IVORY,3.1,true)
	mid(Vector2(size.x*.5,size.y-45),"上北下南　·　金线为建议路线　·　Tab 或轻触左上返回",17,SOFT,620)
