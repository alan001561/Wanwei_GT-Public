extends Control

const Frame=preload("res://districts/glass_deep/28_oldoven/craft/28_joinery.gd")
const Routes=preload("res://districts/glass_deep/28_oldoven/land/28_routes.gd")
const INK:=Color("201d24")
const PANEL:=Color("211e25e9")
const BLUE:=Color("1f484cee")
const WARM:=Color("f3d7ac")
const IVORY:=Color("fff3d6")
const AMBER:=Color("f6b863")
const JADE:=Color("8ed4c4")
const DULL:=Color("c2b7ab")
const ROSE:=Color("f08c69")
const RED:=Color("a2452c")
var host
var face:=SystemFont.new()
var title_font:=SystemFont.new()
var hits:Dictionary={}
var page_scale:=1.
var canvas:=Vector2(1366,768)
var large_map:=false
var _panels:Dictionary={}

func _ready() -> void:
	face.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","DengXian","Noto Sans CJK SC","Source Han Sans SC","SimHei"])
	title_font.font_names=PackedStringArray(["STZhongsong","SimSun","Noto Serif CJK SC","Microsoft YaHei UI"])
	title_font.font_weight=620
	face.antialiasing=TextServer.FONT_ANTIALIASING_GRAY

func hit(p:Vector2) -> String:
	for k in hits:
		if hits[k].has_point(p/page_scale):return k
	return ""

func resize_page(dimensions:Vector2) -> void:
	page_scale=clampf(minf(dimensions.x/1220.,dimensions.y/700.),.05,1.093)
	canvas=dimensions/page_scale

func _paper(rect:Rect2,color:Color=PANEL,border:=Color("fad68e38"),corner:=11) -> void:
	var key:=[color,border,corner]
	var style:StyleBoxFlat=_panels.get(key)
	if not style:
		style=StyleBoxFlat.new()
		style.bg_color=color
		style.border_color=border
		style.set_border_width_all(1)
		style.set_corner_radius_all(corner)
		style.anti_aliasing=true
		_panels[key]=style
	draw_style_box(style,rect)

func _text(value:String,x:float,y:float,pt:=18,c:=IVORY,align:=HORIZONTAL_ALIGNMENT_LEFT,width:=-1.,header:=false) -> void:
	var font:=title_font if header else face
	draw_string(font,Vector2(x,y),value,align,width,pt,c)

func _center(value:String,p:Vector2,pt:=18,c:=IVORY,header:=false) -> void:
	var f:=title_font if header else face
	var w:=f.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x
	_text(value,p.x-w*.5,p.y,pt,c,HORIZONTAL_ALIGNMENT_LEFT,-1,header)

func _wrap(value:String,area:Rect2,pt:=18,c:=WARM,spacing:=10.) -> float:
	var line:=""
	var y:=area.position.y
	for ch in value:
		if ch=="\n" or face.get_string_size(line+ch,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x>area.size.x:
			_text(line,area.position.x,y,pt,c)
			y+=pt+spacing
			line=""
		if ch!="\n":line+=ch
	if line!="":_text(line,area.position.x,y,pt,c)
	return y

func _button(action:String,label:String,r:Rect2,mode:=0) -> void:
	var bg:=Color("423642f2")
	if mode==1:bg=BLUE
	elif mode==2:bg=RED
	elif mode==3:bg=Color("59432be8")
	_paper(r,bg,Color("f9e0a859"),int(minf(12.,r.size.y*.3)))
	_center(label,r.get_center()+Vector2(0,6),17 if label.length()>3 else 19)
	hits[action]=r

func _wheat(p:Vector2,scale_by:float,col:Color) -> void:
	var d:=Vector2(.232,-.973)*scale_by
	var v:=Vector2(.973,.232)*scale_by
	draw_line(p-d*15.,p+d*18.,col,1.8*scale_by,true)
	for i in 4:
		for side in [-1,1]:
			var root:Vector2=p+d*(i*6-11)
			var tip:Vector2=root+d*9.+v*side*9.
			draw_colored_polygon(PackedVector2Array([root,root+v*side*6.+d*1.6,tip,root+v*side*2.+d*7.]),col)
			draw_line(tip,tip+d*4.72,col,maxf(.83,scale_by*.85),true)
	draw_colored_polygon(PackedVector2Array([p+13*d,p+18*d+v*2.54,p+25*d,p+18*d-v*2.54]),col)

func _header() -> void:
	var z=host.zone
	_paper(Rect2(28,24,302,83),PANEL)
	draw_circle(Vector2(69,65),26.,RED)
	draw_arc(Vector2(69,65),22.5,0.,TAU,40,WARM,1.,true)
	_wheat(Vector2(68,67),.827,IVORY)
	_text("麦轮窑乡",109,62,27,IVORY,HORIZONTAL_ALIGNMENT_LEFT,-1,true)
	var region:="晒麦坪"
	if host.feet.distance_to(Routes.START)>94.:
		var dx:float=host.feet.x
		var dz:float=host.feet.z-4096.
		region=("旧陶道" if dx>0. else "盐岩道") if absf(dx)>absf(dz) else ("风槽道" if dz>0. else "麦芒隘")
	for pair in z.village.interiors:
		if pair.position.distance_to(host.feet)<3.653:region=pair.title
	_text("千灶地海   ·   "+region+"   "+("夜" if z.darkness>.514 else "昼"),109,88,15,DULL)
	_text("廿八",273,61,17,AMBER)
	var center:=Vector2(canvas.x*.5,48)
	var size0:=206.
	var base:=Rect2(center-Vector2(size0*.5,20),Vector2(size0,40))
	_paper(base,Color("1a2025bb"),Color("f6c67225"),19)
	var offset:float=-host.yaw/PI*2.
	for i in range(-4,5):
		var delta:=wrapf(i-offset,-2.,2.)
		if absf(delta)>.864 or i<0 or i>=4:continue
		_center(["北","东","南","西"][i],center+Vector2(delta*101.,6),16,AMBER if i==0 else IVORY)
	_center("▴",center+Vector2(0,26),17,AMBER)
	if not host.goal.is_empty():
		var d:Vector3=host.goal.position-host.feet
		var rel:float=wrapf(atan2(d.x,-d.z)+host.yaw,-PI,PI)
		var pos:=center+Vector2(clampf(rel*67.,-91.,91.),-12.)
		draw_colored_polygon(PackedVector2Array([pos+Vector2(-5,-6),pos+Vector2(5,-6),pos+Vector2(0,3)]),JADE)
	if not host.builder.active:
		var x:=canvas.x-401.
		var recipe=z.recipe
		_paper(Rect2(x,24,373,120),Color("1d2028eb"))
		draw_line(Vector2(x+19,65),Vector2(x+353,65),Color("d2ac6d6b"),1.1,true)
		_text("头炉相赠" if not recipe.homecoming else "灶边有余香",x+21,53,20,AMBER,HORIZONTAL_ALIGNMENT_LEFT,-1,true)
		_text(recipe.NAMES[recipe.phase],x+175,52,16,IVORY,HORIZONTAL_ALIGNMENT_RIGHT,176.)
		_wrap(recipe.hint(z.frame),Rect2(x+20,92,331,47),17,IVORY,6.)
		if recipe.time_left>0.:
			var span:float=recipe.PROOF_SECONDS if recipe.phase==4 else recipe.HEAT_SECONDS
			draw_rect(Rect2(x+19,130,332,3),Color("504351"))
			draw_rect(Rect2(x+19,130,332.*(1.-recipe.time_left/span),3),AMBER)
		elif not host.goal.is_empty():
			var dist:float=host.goal.position.distance_to(host.feet)
			_text("%s  ·  %.0f 米"%[host.goal.title,dist],x+19,132,15,JADE)
		if not host.use_touch:_text("M  路线    H  操作    N  昼夜    L  细节    K  声音",x+3,169,15,IVORY)

func _objective() -> void:
	if host.goal.is_empty() or host.builder.active or host.survey:return
	var p:Vector3=host.goal.position+Vector3.UP*1.992
	if host.cam.is_position_behind(p) or p.distance_to(host.feet)>54.:return
	var screen:Vector2=host.cam.unproject_position(p)/page_scale
	if screen.x<65 or screen.x>canvas.x-85 or screen.y<169 or screen.y>canvas.y-173:return
	var d:float=host.goal.position.distance_to(host.feet)
	if d<2.56:return
	screen.y+=sin(host._time*2.61)*2.4
	draw_circle(screen,15.3,BLUE)
	draw_arc(screen,15.4,0.,TAU,36,JADE,1.51,true)
	_wheat(screen+Vector2(0,1.5),.494,IVORY)
	draw_line(screen+Vector2.DOWN*17.,screen+Vector2.DOWN*32.,JADE,1.39,true)

func _bottom() -> void:
	var x:=canvas.x*.5
	if not host.builder.active and not host.survey:
		if not host.target.is_empty():
			var who=host.target
			var verb:String=host.zone.recipe.action_name(who.action)
			if who.action=="door" and host.zone.frame.by_id(who.serial).open:verb="合上木门"
			var prefix:="轻触" if host.use_touch else ("A" if host.use_pad else "F")
			_paper(Rect2(x-198,canvas.y-115,396,64),Color("25212bec"),Color("f1c38889"),15)
			if host.use_touch:_center("可动手",Vector2(x-153,canvas.y-78),15,JADE)
			else:_button("interact",prefix,Rect2(x-186,canvas.y-105,58,44),1)
			_text(who.title,x-113,canvas.y-89,14,AMBER)
			_text(verb,x-113,canvas.y-65,19)
		elif not host.use_touch:
			var title:="左杆 行走    右杆 环视    A 互动    X 搭建" if host.use_pad else "WASD 行走    Shift 跑    F 动手    B 搭建    V 近看"
			_paper(Rect2(x-239,canvas.y-76,478,43),Color("211d25cf"),Color("ffdb9a29"),20)
			_center(title,Vector2(x,canvas.y-49),16,WARM)
		if not host.use_touch:
			_paper(Rect2(28,canvas.y-84,204,51))
			_text("旧物  %02d / 12"%host.zone.recipe.seen.size(),46,canvas.y-52,16,WARM)
			_text("分食 %d"%host.zone.recipe.served,151,canvas.y-52,15,JADE)
	if host.survey:
		draw_arc(canvas*.5,4.,0.,TAU,14,IVORY,1.1,true)
		_center("再点近看返回" if host.use_touch else "V  退出近看",Vector2(x,canvas.y-53),16,IVORY)
	if host.notice_time>0. and host.menu=="":
		var alpha:=clampf(host.notice_time*3.6,0.,1.)
		var elapsed:float=host.notice_length-host.notice_time
		var bounce:=sin(minf(elapsed,.372)*17.)*7.*exp(-elapsed*6.5)
		var w:=minf(canvas.x-88.,face.get_string_size(host.notice,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+56.)
		var y:=canvas.y-(153. if not host.builder.active else 82.)+bounce
		if host.builder.active:x=canvas.x*.624
		x=clampf(x,w*.5+14.,canvas.x-w*.5-14.)
		_paper(Rect2(x-w*.5,y-27.,w,42),Color(.092,.089,.108,alpha*.93),Color(.846,.68,.45,alpha*.4),20)
		_center(host.notice,Vector2(x,y),17,Color(1.,.924,.78,alpha))

func _building() -> void:
	var b=host.builder
	var z=host.zone
	var idx:int=b.index
	var panel:=Rect2(28,122,348,380 if host.use_touch else 462)
	_paper(panel)
	_text("木石工簿",48,161,23,IVORY,HORIZONTAL_ALIGNMENT_LEFT,-1,true)
	_text("四步安灶" if b.guided else ("吸附" if b.snapped else "自由"),227,159,17,JADE,HORIZONTAL_ALIGNMENT_RIGHT,124.)
	var stock:Vector3i=z.frame.inventory()
	_text("木 %d      石 %d      陶 %d"%[stock.x,stock.y,stock.z],49,193,17,WARM)
	draw_line(Vector2(49,209),Vector2(354,209),Color("c7a36a77"),1.13,true)
	for i in range(-2,3):
		var index:int=posmod(idx+i,28)
		var y:=294.+32.*i
		if i==0:_paper(Rect2(42,y-22,319,31),BLUE,Color("a0e5c565"),5)
		_text("%02d"%(index+1),53,y,15,AMBER if i==0 else DULL)
		_text(Frame.NAMES[index],94,y,18,IVORY if i==0 else DULL)
		var cost:Vector3i=Frame.COST[index]
		_text("%d / %d / %d"%[cost.x,cost.y,cost.z],251,y,15,WARM,HORIZONTAL_ALIGNMENT_RIGHT,93.)
	_text(Frame.EXPLAIN[idx],49,397,17,WARM)
	_wrap(b.plan.get("message","请选择位置"),Rect2(49,426,301,54),16,JADE if b.plan.get("ok",false) else ROSE,4.)
	var part:Dictionary=z.frame.by_id(b.current_target)
	var detail:String="无" if part.is_empty() else Frame.NAMES[part.kind]+"  ·  "+str(part.uid)
	_text("回收目标    "+detail,49,482,16,ROSE if b.armed>0 else DULL)
	var level:="二层" if b.upper else "底层"
	if host.use_touch:
		_text(level+" · %.1f 米"%b.reach,canvas.x-391.,128,20,WARM)
	else:
		_text("对齐  "+level+"     前伸 %.1f 米"%b.reach,49,511,16,WARM)
		_text("消耗按木 / 石 / 陶排序",49,550,15,DULL)
	if not host.use_touch:
		var right:=canvas.x-368.
		_paper(Rect2(right,24,339,214))
		_text("F  落件       B  收起       G  四步",right+18,61,17)
		_text("滚轮 / Q T  选件        R  转向",right+18,93,17)
		_text("Tab  自由与吸附     Z  楼层",right+18,124,17)
		_text("[  ]  调前伸        C  换回收目标",right+18,156,17)
		_text("X  按两次回收     H  操作详解",right+18,188,17)
		_text("青绿可落件，朱红请挪位",right+18,218,15,JADE)

func touch_entries() -> Array:
	var h:=canvas.y
	var w:=canvas.x
	var b=host.builder
	var result:=[
		["interact","落件" if b.active else "动手",Rect2(w-157,h-131,128,108),1],
		["build","收起" if b.active else "搭屋",Rect2(w-293,h-109,117,85),3],
		["sprint","慢行" if host.running else "奔跑",Rect2(w-151,h-219,121,78),0],
		["back","返回" if b.active or host.survey else "行簿",Rect2(w-125,158,99,77),0],
		["map","地图",Rect2(w-234,158,99,77),0],
		["help","手册",Rect2(w-343,158,99,77),0],
		["night","昼夜",Rect2(w-452,158,99,77),0]
	]
	if b.active:
		var commands:=["prev","next","rotate","snap","guide","layer","cycle","salvage","near","far"]
		var captions:=["上件","下件","转向","自由" if b.snapped else "吸附","四步","楼层","换件","回收","拉近","推远"]
		for i in commands.size():
			result.append([commands[i],captions[i],Rect2(w-452+(i%4)*109,245+int(i/4)*79,99,76),2 if i==7 else 0])
	else:result.append(["survey","还原" if host.survey else "近看",Rect2(w-293,h-197,117,78),0])
	return result

func touch_layout() -> void:
	if host.menu!="" or not host.fullscreen_hud:return
	hits.clear()
	for item in touch_entries():hits[item[0]]=item[2]

func _touch() -> void:
	var h:=canvas.y
	var left:Vector2=Vector2(132,h-131) if host.stick==Vector2.ZERO else host.stick_origin/page_scale
	draw_circle(left,68.,Color("211d249f"))
	draw_arc(left,68.,0.,TAU,48,Color("ffe2b743"),1.6,true)
	draw_circle(left+host.stick*53.,22.,Color("eee0bdc8"))
	for item in touch_entries():_button(item[0],item[1],item[2],item[3])

func _draw() -> void:
	if not host:return
	if size.x<32. or size.y<32.:return
	resize_page(size)
	draw_set_transform(Vector2.ZERO,0.,Vector2.ONE*page_scale)
	hits.clear()
	if host.menu!="":
		_dialog()
		return
	if not host.fullscreen_hud:return
	if not host.survey:_header()
	if host.builder.active:_building()
	else:_objective()
	_bottom()
	if host.use_touch:_touch()

func _dialog() -> void:
	draw_rect(Rect2(Vector2.ZERO,canvas),Color("100f17c7"))
	var mid:=canvas*.5
	if host.menu=="map":
		_map()
		return
	var help:bool=host.menu=="help"
	var sz:=Vector2(892,578) if help else Vector2(624,412)
	var origin:=mid-sz*.5
	var x:=origin.x
	var y:=origin.y
	_paper(Rect2(origin,sz),PANEL,Color("d9ba8099"),19)
	draw_circle(origin+Vector2(58,56),24.,RED)
	_wheat(origin+Vector2(58,58),.818,IVORY)
	var title:String={"pause":"窑乡行旅簿","help":"来搭一间烤房","rest":host.selected_story.get("title","风歇片刻"),"end":"归窑门","story":host.selected_story.get("title","麦田旧物")}.get(host.menu,"麦轮窑乡")
	_text(title,x+99,y+65,29,IVORY,HORIZONTAL_ALIGNMENT_LEFT,-1,true)
	draw_line(origin+Vector2(35,98),origin+Vector2(sz.x-35,98),Color("ebc69b73"),1.13,true)
	if help:
		var lines:=[
			"走动　WASD 或方向键，Shift 跑，鼠标环视。滚轮调距离，V 近看，F 或左键动手。",
			"开炉　谷车借料，走到西边的青色木牌。按 F 选址，再按四次 F 逐件搭好。",
			"面香　磨麦、揉面、入架醒发。回案割包，靠近自建炉灶入炉，烤好再取出。",
			"相聚　邻灶门朝南开，桌上分食，带余饼回归窑门。M 看远近路线，N 切昼夜。",
			"木工　B 开合，滚轮或 Q T 选件，R 转向。Tab 换吸附和自由，[ ] 调整前伸。",
			"两层　先摆并排两座台。第一座对面两墙或两道柱梁托楼板，第二座留梯井。",
			"上楼　让直梯向楼板上升，Z 切换楼层。门扇向外开。C 选择回收件，X 连按两次。",
			"手柄　左杆移步，右杆环视。A 互动，X 搭屋，Y 旋转，肩键选件，方向键切换。",
			"行簿　F5 保存，F9 读档，K 静音，L 简化，F2 藏界面。Esc 休息并可保存退出。"
		]
		for i in lines.size():_text(lines[i],x+36,y+136+41*i,17,IVORY if i%2==0 else WARM)
		_button("continue","继续行走",Rect2(x+sz.x-182,y+sz.y-79,148,51),1)
	elif host.menu=="story" or host.menu=="rest":
		var body:String=host.selected_story.get("body","风从峡底穿过去，麦芒把话带进窑乡。沿路歇脚，不妨回头看看大轮。")
		_wrap(body,Rect2(x+42,y+154,sz.x-84,142),22,WARM,15.)
		_text("已访旧物  %d / 12"%host.zone.recipe.seen.size(),x+44,y+356,16,DULL)
		_button("continue","起身继续",Rect2(x+sz.x-191,y+316,151,59),1)
	else:
		_wrap(host.zone.recipe.hint(host.zone.frame),Rect2(x+42,y+145,sz.x-84,72),19,WARM,8.)
		_text(host.notice if host.notice_time>0. else "足迹和行囊保存在本区的独立记录中",x+41,y+213,16,JADE,HORIZONTAL_ALIGNMENT_LEFT,sz.x-80.)
		_button("continue","继续走  F",Rect2(x+41,y+244,167,52),1)
		_button("save","保存  F5",Rect2(x+226,y+244,167,52))
		_button("load","重读  F9",Rect2(x+410,y+244,167,52))
		_button("mute","开启声音" if host.sound.muted else "静音",Rect2(x+41,y+313,124,52))
		_button("detail","细景" if host.zone.low_detail else "轻量",Rect2(x+182,y+313,124,52))
		_button("finish","保存并结束本程  Y",Rect2(x+325,y+313,252,52),2)

func _map() -> void:
	var x:=canvas.x*.5-541.
	var y:=canvas.y*.5-333.
	_paper(Rect2(x,y,1082,666),PANEL,Color("eecf9088"),19)
	var area:=Rect2(x+31,y+32,606,602)
	_paper(area,Color("353034"),Color("d5c7903b"),11)
	var ctr:=area.get_center()
	var far:bool=large_map
	var ratio:=.133 if far else 2.88
	if far:
		for r in host.zone.map.routes.values():
			var path:=PackedVector2Array()
			if r.from in ["N","E","S","W"]:path.append(ctr)
			for p in r.pts:path.append(ctr+Vector2(p.x,p.z-4096.)*ratio)
			draw_polyline(path,Color("9c7655"),6.,true)
			draw_polyline(path,Color("f3ce96"),2.,true)
		for id in Routes.IDS:
			var p:Vector3=Routes.PORTS[id][0]
			var q:=ctr+Vector2(p.x,p.z-4096.)*ratio
			draw_circle(q,5.,JADE)
			_center(id,q+Vector2(0,19),13,WARM)
		_center("麦轮窑乡",ctr+Vector2(0,-21),17,AMBER)
	else:
		for plot in Routes.PLOTS:
			_paper(Rect2(ctr+plot.position*ratio,plot.size*ratio),Color("4c5a42"),Color("e9d3977b"),3)
		for path in [Vector2(1,0),Vector2(0,1)]:
			draw_line(ctr-276*path,ctr+276*path,Color("9c7655"),12.,true)
		draw_line(ctr+Vector2(62.,-56)*ratio,ctr+Vector2(62.,56.)*ratio,Color("b48c6f"),7.,true)
		for entry in host.zone.village.interiors:
			var p:Vector3=entry.position
			var q:=ctr+Vector2(p.x,p.z-4096.)*ratio
			draw_circle(q,5.484,AMBER)
			_center(entry.title,q-Vector2(0,11),15,WARM)
		for note in host.zone.village.notes:
			var p:Vector3=note.position
			draw_circle(ctr+Vector2(p.x,p.z-4096.)*ratio,3.347,DULL if host.zone.recipe.seen.has(note.id) else JADE)
		for item in host.zone.frame.records:
			if item.kind in Frame.BASE:draw_circle(ctr+Vector2(item.at.x,item.at.z-4096.)*ratio,5.43,IVORY)
	var u:Vector3=host.feet
	var player:=ctr+Vector2(u.x,u.z-4096.)*ratio
	if area.has_point(player):
		var arrow:=PackedVector2Array()
		for v in [Vector2(0,-12),Vector2(8,9),Vector2(0,5),Vector2(-8,9)]:
			arrow.append(player+v.rotated(-host.yaw))
		draw_colored_polygon(arrow,JADE)
	if not host.goal.is_empty():
		var p:Vector3=host.goal.position
		draw_arc(ctr+Vector2(p.x,p.z-4096.)*ratio,13.,0.,TAU,32,AMBER,1.5,true)
	_text("峡谷驮麦道" if far else "八灶街巷",x+681,y+89,32,IVORY,HORIZONTAL_ALIGNMENT_LEFT,-1,true)
	_text("麦轮窑乡    ·    千灶地海",x+681,y+129,18,AMBER)
	_wrap(host.zone.recipe.hint(host.zone.frame),Rect2(x+681,y+196,342,85),21,IVORY,9.)
	_text("青箭  所在与朝向      金环  邀请",x+681,y+299,17,JADE)
	_text("青点  未访旧物         绿地  可建",x+681,y+335,17,WARM)
	_text("朝北为上    ·    标记可实走往返",x+681,y+372,17,DULL)
	_text("X %.1f     Y %.1f     Z %.1f"%[u.x,u.y,u.z],x+681,y+424,17,DULL)
	_button("map_level","看街巷  Z" if far else "看峡谷  Z",Rect2(x+677,y+527,162,58),3)
	_button("continue","继续走  M",Rect2(x+855,y+527,166,58),1)
