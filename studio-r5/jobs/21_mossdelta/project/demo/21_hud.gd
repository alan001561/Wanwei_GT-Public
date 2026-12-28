extends Control
## 把实测地形和当前引路线直接投到简图。无图片依赖，中文字体走本机回退链。
const Land = preload("res://districts/glass_deep/21_mossdelta/21_land.gd")
const Court = preload("res://districts/glass_deep/21_mossdelta/21_court.gd")
const Trip = preload("res://districts/glass_deep/21_mossdelta/21_catch.gd")
const JADE := Color("a5e8cf")
const WAX := Color("ffd589")
const IVORY := Color("fff2cf")
const ASH := Color("cadecd")
const DEEP := Color("0b282ade")
const INK := Color("122e30")
const EDGE := Color("68988296")
var book := SystemFont.new()
var head := SystemFont.new()
var guest
var map_open := false
var help_open := false
var minimal := false
var touch_mode := false
var drag := Vector2.ZERO
var pulse := 0.
var map_zoom := 1.0
var pads:=[]
var elapsed := 0.

func attach(g) -> void:
	guest=g
	book.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","PingFang SC","sans-serif"])
	head.font_names=PackedStringArray(["STZhongsong","Noto Serif CJK SC","Songti SC","SimSun","serif"])
	head.font_weight=650
	touch_mode=DisplayServer.is_touchscreen_available() and DisplayServer.get_name()!="headless"
	pop()

func pop() -> void:
	pulse=.32

func _process(dt:float) -> void:
	elapsed+=dt
	pulse=maxf(0.,pulse-dt)
	if elapsed>1./30.:
		elapsed=0.
		queue_redraw()

func txt(p:Vector2,text:String,px:int,color:Color=IVORY,space:float=-1.,align:int=HORIZONTAL_ALIGNMENT_LEFT,serif:bool=false) -> void:
	var font:Font=head if serif else book
	draw_string_outline(font,p,text,align,space,px,3,Color(0.01,.065,.065,.64))
	draw_string(font,p,text,align,space,px,color)

func capsule(p:Vector2,w:float,h:float,color:Color=DEEP,r:int=12,border:Color=EDGE) -> void:
	var card:=StyleBoxFlat.new()
	card.bg_color=color
	card.set_corner_radius_all(r)
	card.border_color=border
	card.set_border_width_all(1)
	card.anti_aliasing=true
	draw_style_box(card,Rect2(p,Vector2(w,h)))

func petal(center:Vector2,r:float,col:Color) -> void:
	for i in range(5):
		var v:=Vector2.from_angle(PI*.25*i-PI)
		var s:=v.orthogonal()
		var p:=PackedVector2Array([center,center+v*r*.52+s*r*.16,center+v*r,center+v*r*.52-s*r*.16])
		draw_colored_polygon(p,col)
	draw_arc(center+Vector2.UP*r*.11,r*.93,.42,PI-.42,22,col,1.5,true)
	draw_circle(center,r*.14,WAX)

func _draw() -> void:
	if not is_instance_valid(guest) or not guest.is_node_ready():return
	if minimal and not map_open and not help_open:return
	var w:=size.x
	var h:=size.y
	var a=guest.zone
	var pos:Vector3=guest.feet.position
	var local:=pos-Land.O
	var info:Dictionary=a.foot_info(pos)
	var context:Dictionary=a.context(pos)
	var stage:int=a.catch.stage
	var night:String="灯夜" if guest.day_amt>.5 else "微明"
	var season:String="丰水" if a.catch.wet else "枯水"
	if map_open:
		_map(pos)
		return
	if help_open:
		_help()
		return
	var narrow:=w<1010.0
	var margin:=19. if narrow else 31.
	capsule(Vector2(margin,24),264,79,DEEP,14)
	petal(Vector2(margin+37,70),22.,JADE)
	txt(Vector2(margin+74,59),"碧苔洄泽",26,IVORY,-1.,HORIZONTAL_ALIGNMENT_LEFT,true)
	txt(Vector2(margin+74,85),"千灶地海   ·   "+season+"   "+night,14,JADE)
	capsule(Vector2(w-margin-262.,24),262,79,DEEP,14)
	txt(Vector2(w-margin-241.,54),a.catch.item_text(),18,IVORY)
	var feet:String=info.kind
	if info.wet:feet+="   %.2f 米"%info.depth
	elif info.bridge:feet+="   高路"
	txt(Vector2(w-margin-241.,83),feet,15,JADE)
	var d:=guest.marker as Vector3
	var diff:Vector3=d-pos
	var azimuth:=wrapf(atan2(diff.x,-diff.z)+guest.yaw,-PI,PI)
	var middle:=Vector2(w*.5,46.)
	var span:=minf(144.,w*.104)
	if w>775.:
		draw_line(middle-Vector2.RIGHT*span,middle+Vector2.RIGHT*span,Color("add8be88"),1.5)
		for i in range(4):
			var theta:=wrapf(i*PI*.5+guest.yaw,-PI,PI)
			if absf(theta)<1.65:
				txt(middle+Vector2(theta/1.65*span-14,-7),["北","东","南","西"][i],13,ASH,28,HORIZONTAL_ALIGNMENT_CENTER)
		var pointer:=middle+Vector2.RIGHT*clampf(azimuth/1.65,-1.,1.)*span
		draw_colored_polygon(PackedVector2Array([pointer+Vector2(-6,-1),pointer+Vector2(0,-8),pointer+Vector2(6,-1),pointer+Vector2(0,6)]),WAX)
		var label:String=guest.hint+"  ·  %d 米"%roundi(Vector2(diff.x,diff.z).length())
		txt(middle+Vector2(-178,27),label,15,WAX,356,HORIZONTAL_ALIGNMENT_CENTER)
	var target:Vector3=guest.marker
	if not guest.view.is_position_behind(target) and diff.length()>4. and diff.length()<62.:
		var px:Vector2=guest.view.unproject_position(target)
		if Rect2(45,120,w-90,h-245).has_point(px):
			var bob:=Vector2.UP*(sin(a.seconds*2.1)*2.8)
			var heart:=px+bob
			draw_arc(heart,8.,.29,TAU-.29,22,Color("a7864faa"),3.6,true)
			draw_arc(heart,8.,.29,TAU-.29,22,WAX,1.8,true)
			draw_circle(heart,2.5,IVORY)
			draw_line(heart+Vector2.DOWN*11.,heart+Vector2.DOWN*19.,WAX,1.3,true)
	if guest.story_time>0.:
		var text:String=guest.headline
		var width:=minf(w-56.,maxf(310.,book.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+54.))
		var plate:=Vector2((w-width)*.5,h-202.-sin(pulse*PI/.32)*5.)
		capsule(plate,width,46.,Color("0c2427e6"),23)
		txt(plate+Vector2(12,30),text,17,IVORY,width-24.,HORIZONTAL_ALIGNMENT_CENTER)
	if not context.is_empty():
		var act:String=context.action
		if context.key=="return" and guest.end_window>0.:act="再次确认 · 存档结束"
		if context.key=="steam" and stage==4:act="白汽升起   %.1f 秒"%(Trip.STEAM_SECONDS-a.catch.elapsed)
		var label:String="E   "+context.title+"   ·   "+act
		var width:=minf(w-36.,maxf(278.,book.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+54.))
		capsule(Vector2((w-width)/2.,h-142.),width,52.,Color("113434f0"),13,WAX)
		txt(Vector2((w-width)/2.,h-109.),label,18,WAX,width,HORIZONTAL_ALIGNMENT_CENTER)
	var note_index:int=a.nearby_note(pos)
	if note_index>=0:txt(Vector2(margin,h-103.),"F   "+Court.TRACES[note_index][0],17,IVORY)
	capsule(Vector2(margin,h-78.),232,50,DEEP,12)
	txt(Vector2(margin+16,h-46.),"一席归舟",17,JADE)
	for j in range(6):
		var c:=Vector2(margin+110.+18.*j,h-52.)
		if stage>j: draw_circle(c,4.9,WAX)
		else:draw_arc(c,4.4,0,TAU,14,WAX if j==stage else EDGE,1.4,true)
	if not touch_mode and not narrow:
		txt(Vector2(w-662.-margin,h-43.),"WASD 走动    拖动 环视    R 看向灯火    G 换路    M 泽图    H 帮助",15,IVORY,662,HORIZONTAL_ALIGNMENT_RIGHT)
	if local.length_squared()<.7 and guest.load_prompt:txt(Vector2(margin,138.),"F9  继续本地旅程",17,WAX)
	if touch_mode:_touch_buttons(false)

func _map(pos:Vector3) -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("081f23ed"))
	var wide:bool=maxf(absf(pos.x-Land.O.x),absf(pos.z))>149. or guest.guide>0
	var ratio:=minf((size.x-120.)/(2550. if wide else 326.),(size.y-140.)/(4280. if wide else 303.))
	var center:=Vector2(size.x*.5,size.y*.5+6.)
	if wide:center.x-=ratio*810.
	txt(Vector2(37,48),"碧苔洄泽   /   "+("三道" if wide else "渡口"),26,IVORY,-1.,HORIZONTAL_ALIGNMENT_LEFT,true)
	txt(Vector2(39,80),"水路向南    ·    上北下南",16,JADE)
	for i in range(3):
		var pts:=PackedVector2Array()
		for z in range(-144,145,2):pts.append(center+Vector2(Land.axis(i,z),z)*ratio)
		draw_polyline(pts,Color("276769"),maxf(1.,ratio*12.8),true)
		draw_polyline(pts,Color("4b9c95"),maxf(1.,ratio*5.7),true)
	for id in Land.GATES:
		var path:=PackedVector2Array()
		for q in guest.zone.APPROACH[id]:path.append(center+q*ratio)
		if wide:
			for r in guest.zone.land.roads[id]:path.append(center+Vector2(r.p.x,r.p.z)*ratio)
		draw_polyline(path,Color("739077"),2.,true)
		var p:=path[-1]
		draw_circle(p,4.,WAX)
		txt(p+Vector2(10,4),Land.GATES[id][2],15,WAX)
	if not wide:
		for b in guest.zone.land.bridges:
			draw_line(center+Vector2(b.x0,b.z)*ratio,center+Vector2(b.x1,b.z)*ratio,Color("ce935c"),5.,true)
		for room in guest.zone.land.huts:
			var p:=center+Vector2(room.p.x,room.p.z)*ratio
			draw_circle(p,5.5,IVORY)
			txt(p+Vector2(9,-6),room.title,15,IVORY)
		for key in ["trap","shoal","table"]:
			var pt:Vector3=guest.zone.sites[key].point
			var p:=center+Vector2(pt.x,pt.z)*ratio
			draw_circle(p,4.,JADE)
			txt(p+Vector2(-127,5),guest.zone.sites[key].title,15,JADE,117,HORIZONTAL_ALIGNMENT_RIGHT)
	var track:=PackedVector2Array()
	for q in guest.trail:track.append(center+q*ratio)
	if track.size()>1:draw_polyline(track,WAX,2.35,true)
	var feet:=center+Vector2(pos.x-Land.O.x,pos.z)*ratio
	var ahead:=Vector2.UP.rotated(-guest.yaw)
	draw_colored_polygon(PackedVector2Array([feet+ahead*12.,feet-ahead*7.+ahead.orthogonal()*7.,feet-ahead*4.,feet-ahead*7.-ahead.orthogonal()*7.]),IVORY)
	txt(Vector2(39,size.y-38.),"G  切换引路      M  收图      "+guest.hint,17,WAX)
	txt(Vector2(size.x-236.,45.),"沿岸手记   %d / 12"%guest.zone.catch.notes.size(),17,JADE)
	if touch_mode:_touch_buttons(true)

func _help() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("071c21d9"))
	var width:=minf(736.,size.x-46.)
	var p:=Vector2((size.x-width)/2.,(size.y-506.)/2.)
	capsule(p,width,506.,Color("102e2ff9"),22)
	petal(p+Vector2(48,61),22.,JADE)
	txt(p+Vector2(85,61),"在泽里走一走",27,IVORY,-1.,0,true)
	var rows:=[
		["WASD / 方向键","行走。按住 Shift 加快，在深潭边自动停步。"],
		["拖动 / 滚轮","环视、拉近。R 朝引路点看。"],
		["E / F","动手、读手记。在渡口连续确认两次可存退。"],
		["M / G","看图、改走东道、北径、南栈或回到短线。"],
		["F5 / F9 / Home","存档、续行、按两次另起旅程。"],
		["N / L / B / V","昼夜、精简、静音、隐藏界面。到测水庐换季。"],
		["手柄","双摇杆移动环视，A 动手，X 手记，Y 换路。"],
		["触摸","左划走动，右划环视。点右侧圆钮动手。"]
	]
	for j in range(rows.size()):
		var y:=108.+43.*j
		txt(p+Vector2(34,y),rows[j][0],16,JADE)
		txt(p+Vector2(216,y),rows[j][1],16,IVORY,width-229.)
	txt(p+Vector2(34.,476.),"H / Esc　返回泽边",17,WAX)
	if touch_mode:_touch_buttons(true)

func _touch_buttons(panel:bool) -> void:
	pads.clear()
	var list:=[[KEY_M,"图"],[KEY_E,"动手"],[KEY_F,"手记"],[KEY_R,"转身"],[KEY_G,"换路"],[KEY_F5,"存"],[KEY_F9,"续"]]
	if panel:list=[[KEY_ESCAPE,"收起"],[KEY_G,"换路"]]
	for j in range(list.size()):
		var p:=Vector2(size.x-61.-int(j/4)*85.,size.y-113.-float(j%4)*82.)
		pads.append([p,list[j][0]])
		draw_circle(p,34.,DEEP)
		draw_arc(p,34.,0.,TAU,32,WAX,1.4,true)
		txt(p+Vector2(-34,6),list[j][1],16,IVORY,68,HORIZONTAL_ALIGNMENT_CENTER)
	if not panel:
		var p:=Vector2(124.,size.y-179.)
		draw_circle(p,65.,Color("12333388"))
		draw_circle(p+drag*48.,21.,Color("bdeddcaa"))

func touch_key(p:Vector2) -> int:
	for pad in pads:
		if pad[0].distance_to(p)<39.:return pad[1]
	return 0
