extends Control
## 演示专用的路书、盐账和指引。只绘制界面，山川、水面、近物都由三维场景生成。
const Salt = preload("res://districts/glass_deep/26_saltchime/26_salt.gd")
const Guide = preload("26_guide.gd")
const Paper := Color("f7ebd1")
const Gold := Color("f4c578")
const Jade := Color("94decc")
const Muted := Color("bdd3d6")
const Ink := Color("102537")
const Sea := Color("172e40ee")
const Glass := Color("102337dc")
const Edge := Color("8fc6c34d")
const Hot := Color("d26938")
const BASE := Vector2(1440.,810.)
const SEAL := Color("b94d32")
var game: Node
var font: Font
var click_targets := []
var ratio := 1.
var inset := Vector2.ZERO
var last_hint := ""
var hint_t := 0.
var confirm := true
var loc := Vector2.ZERO
var tick := 0.
var style_cache := {}
var compact := false
var top_y:=0.
var bottom_y:=0.

func setup(owner_node: Node) -> void:
	game=owner_node
	font=game.region.art.font
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	name="26_潮笺"
	queue_redraw()

func say(text: String, ok: bool = true) -> void:
	last_hint=text
	confirm=ok
	hint_t=3.52
	queue_redraw()

func _process(delta: float) -> void:
	hint_t=maxf(0.,hint_t-delta)
	tick+=delta
	if tick>1./30.:
		tick=0.
		queue_redraw()

func logical(p: Vector2) -> Vector2:
	return (p-inset)/maxf(.01,ratio)

func button_at(p: Vector2) -> String:
	var q:=logical(p)
	for area in click_targets:
		if area[0].has_point(q):
			return area[1]
	if compact:
		var closest:=INF
		var picked:=""
		for area in click_targets:
			var box: Rect2=area[0]
			if not box.grow(8.).has_point(q): continue
			var d:=q.distance_squared_to(box.get_center())
			if d<closest:
				picked=area[1]
				closest=d
		return picked
	return ""

func panel(rect: Rect2, color: Color = Glass, radius: int = 14, stroke: Color = Edge) -> void:
	var token := color.to_html()+str(radius)+stroke.to_html()
	if not style_cache.has(token):
		var style := StyleBoxFlat.new()
		style.bg_color=color
		style.set_corner_radius_all(radius)
		style.border_color=stroke
		style.set_border_width_all(1)
		style.anti_aliasing=true
		style_cache[token]=style
	draw_style_box(style_cache[token],rect)

func text(p: Vector2, words: String, px: int = 20, color: Color = Paper, width: float = -1., align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(font,p,words,align,width,px,color)

func mid(x: float, y: float, span: float, words: String, px: int = 20, color: Color = Paper) -> void:
	text(Vector2(x-span*.5,y),words,px,color,span,HORIZONTAL_ALIGNMENT_CENTER)

func gem(p: Vector2, radius: float, tone: Color) -> void:
	var poly:=PackedVector2Array([p+Vector2.UP*radius,p+Vector2.RIGHT*radius*.72,p+Vector2.DOWN*radius,p+Vector2.LEFT*radius*.72])
	draw_colored_polygon(poly,tone)
	draw_line(poly[0],poly[2],Color("fff5cc99"),1.4,true)
	draw_line(poly[1],poly[3],Color("fdedbc70"),1.,true)

func chip(rect: Rect2, words: String, action: String, active: bool = false, px: int = 19) -> void:
	var hover := rect.has_point(logical(get_local_mouse_position()))
	if game.page_focus()==action:
		panel(rect.grow(4.),Gold,14,Paper)
		hover=true
	panel(rect,Hot if active else (Color("2e5c63") if hover else Color("1d3b4c")),11,Gold if active or hover else Edge)
	mid(rect.get_center().x,rect.get_center().y+px*.35,rect.size.x-7.,words,px,Color.WHITE if active else Paper)
	click_targets.append([rect,action])

func _draw() -> void:
	if not is_instance_valid(game) or not is_instance_valid(font) or not game.installed:
		return
	ratio=minf(size.x/BASE.x,size.y/BASE.y)
	if ratio<=0.: return
	inset=(size-ratio*BASE)*.5
	top_y=-inset.y/ratio
	bottom_y=-top_y
	draw_set_transform(inset,0.,Vector2.ONE*ratio)
	click_targets.clear()
	compact=game.touch_mode or get_window().size.x<1024
	if game.overlay=="result":
		result()
		return
	if game.overlay!="":
		panel(Rect2(-inset/ratio,size/ratio),Color("071627ab"),0,Color.TRANSPARENT)
		match game.overlay:
			"map": map_page()
			"book": book()
			"help": controls()
			"story": story()
			"confirm","new": leave_dialog()
	else:
		header()
		guide()
		interaction()
		if game.touch_mode:
			touch_pad()
		elif not compact:
			control_line()
	if hint_t>0. and not game.overlay in ["story","confirm","new"]:
		toast()

func header() -> void:
	var s: Dictionary = game.region.workshop.s
	panel(Rect2(28,26+top_y,300,86))
	panel(Rect2(39,36+top_y,57,66),SEAL,11,Color("ffbd6fa8"))
	mid(67,63+top_y,54,"雪",21)
	mid(67,91+top_y,54,"盐",21)
	text(Vector2(110,62+top_y),"雪盐曲廊",26)
	text(Vector2(111,92+top_y),"千灶地海   ·   "+("夜潮" if game.region.night>.5 else "潮明")+("   ·   轻" if game.region.low else ""),17,Jade)
	var bucket := "空桶" if s.pail<0 else "卤水 %d 盏"%Salt.water(s.pail)
	panel(Rect2(28,121+top_y,300,45),Glass,12)
	text(Vector2(45,151+top_y),bucket,18,Muted)
	text(Vector2(172,151+top_y),"盐仓  %d / %d"%[Salt.inventory(s),Salt.BINS],18,Gold)
	if game.region.workshop.s.raw or Salt.total(s.salt) or Salt.total(s.fruit) or Salt.total(s.food):
		panel(Rect2(28,175+top_y,300,73),Glass,12)
		text(Vector2(45,203+top_y),"原晶 %d    大粒 %d    细雪 %d"%[s.raw,s.salt[0],s.salt[1]],17,Paper)
		text(Vector2(45,232+top_y),"霜瓜 %d    青梅 %d    成品 %d"%[s.fruit[0],s.fruit[1],Salt.total(s.food)],17,Jade)
	var items := [["盐路图","map"],["手札","book"],["操作","help"]]
	for i in items.size():
		chip(Rect2(1102+i*104,29+top_y,98,53),items[i][0],items[i][1],false,20)

func guide() -> void:
	var dest: Dictionary = game.arrow
	if dest.is_empty():
		chip(Rect2(638,29+top_y,164,49),"自由行  ·  引路","goal")
		return
	var q: Vector3 = dest.target-game.player.feet()
	var facing := Vector2(-sin(game.yaw),-cos(game.yaw))
	var theta := facing.angle_to(Vector2(q.x,q.z))
	var x:=720.
	panel(Rect2(x-216,27+top_y,432,72),Glass,26)
	var c:=Vector2(x-174,63+top_y)
	draw_arc(c,22,0,TAU,42,Color("9fc6c684"),1.8,true)
	var tri:=PackedVector2Array()
	for v in [Vector2(0,-17),Vector2(11,12),Vector2(0,7),Vector2(-11,12)]:
		tri.append(c+v.rotated(theta))
	draw_colored_polygon(tri,Gold)
	text(Vector2(x-135,58+top_y),dest.name,20,Paper,244.)
	var d: float = dest.length
	text(Vector2(x-135,84+top_y),dest.road+"  ·  点按切换",15,Muted,265.)
	text(Vector2(x+74,70+top_y),("%.2f 千米"%(d/1000.)) if d>1000 else ("%d 米"%ceili(d)),19,Gold,121,HORIZONTAL_ALIGNMENT_RIGHT)
	click_targets.append([Rect2(x-216,27+top_y,432,72),"goal"])
	# 工位的近景标记只在投影位于画面中部时出现。
	if not game.camera.is_position_behind(dest.target) and d<93. and d>3.06:
		var screen:=logical(game.camera.unproject_position(dest.target+Vector3.UP*1.94))
		if Rect2(87,145,1266,404).has_point(screen):
			gem(screen+Vector2(0,sin(Time.get_ticks_msec()*.0035)*2.7),10.7,Gold)

func interaction() -> void:
	if game.options.is_empty():
		return
	var option: Array = game.options[game.option]
	var more: bool = game.options.size()>1
	var height:=147. if game.work_line!="" else 120.
	var y:=724.-height+bottom_y
	var title: String=game.near.name
	if more:
		title+="    "+str(game.option+1)+" / "+str(game.options.size())
	panel(Rect2(470,y,500,height),Glass,19,Color("b9ccb18c"))
	mid(720,y+34,440,title,22,Gold)
	if game.work_line!="":
		mid(720,y+63,474,game.work_line,18,Muted)
	var a: String = "点按" if game.touch_mode else ("A" if game.pad_mode else "E")
	chip(Rect2(550,654+bottom_y,340,55),a+"    "+option[0],"use",true,20)
	if more:
		chip(Rect2(483,654+bottom_y,56,55),"‹" if game.touch_mode else ("LB" if game.pad_mode else "Q"),"prev")
		chip(Rect2(901,654+bottom_y,56,55),"›" if game.touch_mode else ("RB" if game.pad_mode else "R"),"next")

func control_line() -> void:
	var row: String="W A S D  移动      Shift  快跑      右键拖动  环视      E  动手      Q / R  换选项      G  引路      F5  记下"
	if game.pad_mode:
		row="左摇杆  移动      右摇杆  环视      A  动手      LB / RB  换选项      Y  地图      B  返回"
	panel(Rect2(261,751+bottom_y,918,41),Glass,18)
	mid(720,778+bottom_y,894,row,17,Muted)

func touch_pad() -> void:
	var p: Vector2 = logical(game.stick_start) if game.stick_id>=0 else Vector2(172,647+bottom_y)
	draw_circle(p,92,Color("17344795"))
	draw_arc(p,91,0,TAU,52,Color("f4d8a59c"),3.,true)
	draw_circle(p+game.stick*59.,35.,Color("d9e6d7b0"))
	chip(Rect2(1243,637+bottom_y,145,82),"快行" if not game.quick else "慢行","sprint",game.quick,24)
	chip(Rect2(1243,535+bottom_y,145,82),"换引路","goal",false,23)

func toast() -> void:
	var t:=clampf((3.52-hint_t)/.34,0,1.)
	var up:=1.+2.55*(t-1.)**3+1.55*(t-1.)**2
	var y:=508. + (1.-up)*24.
	var w:=clampf(font.get_string_size(last_hint,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x+72.,210.,913.)
	panel(Rect2(720.-w*.5,y,w,54),Sea,25,Jade if confirm else Gold)
	mid(720,y+35.,w-25,last_hint,20,Jade if confirm else Gold)

func page(title: String, subtitle: String) -> void:
	panel(Rect2(124,53,1192,704),Sea,24,Color("9ebcb383"))
	text(Vector2(173,116),title,32,Paper)
	text(Vector2(171,151),subtitle,18,Jade)
	if game.cursor_visible:
		text(Vector2(831,115),"十字键选择  ·  A 确认" if game.pad_mode else "方向键选择  ·  E 确认",18,Gold,298,HORIZONTAL_ALIGNMENT_RIGHT)
	chip(Rect2(1159,85,115,53),"返回","back")
	draw_line(Vector2(168,175),Vector2(1272,175),Edge,1.5,true)

func map_pos(p: Vector3) -> Vector2:
	var zoomed: bool = game.local_map
	var scale_m:=4.17 if zoomed else .117
	var origin:=Vector2(539,463) if zoomed else Vector2(424,451)
	return origin+Vector2(p.x,p.z)*scale_m

func map_page() -> void:
	page("盐路图","上北下南   ·   "+("盐渡近图，点一下切到远路" if game.local_map else "河道迂回，路口相接。选择方向后跟随罗盘。"))
	var area:=Rect2(166,195,748,530)
	panel(area,Color("0e2838"),18)
	var q: Vector3 = game.player.feet()-game.region.HOME
	chip(Rect2(936,194,333,49),"看全区" if game.local_map else "回到盐渡近图","zoom",true,20)
	for i in Guide.DEST.size():
		chip(Rect2(936,257+i*62,333,52),Guide.DEST[i],"goal"+str(i),i==game.choice)
	text(Vector2(946,667),"金色菱形是你所在的位置",17,Muted)
	text(Vector2(946,697),"肩键缩放  ·  B 合起地图" if game.pad_mode else "G 换方向    ·    M 合起地图",17,Jade)
	if game.local_map:
		var a:=map_pos(Vector3(-60,0,-56))
		var b:=map_pos(Vector3(58,0,46))
		panel(Rect2(a,b-a),Color("264452"),35,Color("558886"))
		for route in game.guide.routes:
			if route.a!="hub": continue
			var street:=PackedVector2Array()
			for node in route.line: street.append(map_pos(node))
			draw_polyline(street,Color("739297"),3.2,true)
		for pool in game.region.layout.pools:
			var outline := PackedVector2Array()
			for v in pool.edge:
				outline.append(map_pos(Vector3(pool.p[0]+v[0],0,pool.p[2]+v[1])))
			var pond: Dictionary=game.region.workshop.s.ponds[int(pool.i)]
			var tone:=Color("739598") if not pond.cut else Color("b5c4bb")
			if pond.load: tone=Color("4699ab") if pond.age<Salt.END else Paper
			draw_colored_polygon(outline,tone)
			outline.append(outline[0])
			draw_polyline(outline,Color("aed5d0"),1.7,true)
			if pond.load and pond.age==Salt.END:
				gem(map_pos(Vector3(pool.p[0],0,pool.p[2])),8.,Hot)
		mid(444,258,193,"九方晒池",18,Paper)
		text(Vector2(188,627),"朱砂标出可收的盐花",16,Gold)
		for site in game.region.layout.sites:
			var kind: String=site.kind
			if kind in ["story","pool"]: continue
			var p := map_pos(Vector3(site.p[0],0,site.p[2]))
			draw_circle(p,5.3,Jade)
			var label: String={"draw":"滴雪泉","stove":"煎","pick":"菜","pickle":"瓮","chime":"问钟楼","rest":"茶寮","serve":"摆摊","map":"簿房"}.get(kind,kind)
			var dx: float = -39. if kind in ["draw","serve"] else 0.
			mid(p.x+dx,p.y+22,98,label,17,Paper)
		var home:=map_pos(Vector3(0,0,7.5))
		gem(home,7,Hot)
		text(home+Vector2(9,6),"归程",16,Gold)
		text(Vector2(216,460),"下纤道",17,Muted)
		text(Vector2(804,430),"去海眼",17,Muted)
		text(Vector2(537,225),"上高桥",17,Muted)
		text(Vector2(448,226),"悬钟盐拱",16,Gold)
		text(Vector2(528,693),"去暖灶",17,Muted)
	else:
		for route in game.guide.routes:
			var path:=PackedVector2Array()
			for v in route.line:
				path.append(map_pos(v))
			draw_polyline(path,Color("3a6776"),10.,true)
			draw_polyline(path,Color("a9d5ca"),2.54,true)
		for gate in game.region.layout.gates:
			var a:=map_pos(Vector3(gate.p[0],0,gate.p[2]))
			gem(a,8,Gold)
			text(a+Vector2(18,8),gate.name,19,Paper)
		text(map_pos(Vector3.ZERO)+Vector2(-95,9),"盐渡",22,Jade)
		text(map_pos(Vector3(-20.,0.,-138.5))+Vector2(-112,-11),"悬钟盐拱",18,Gold)
		text(map_pos(Vector3(943,0,-701)),"覆雪横梁",17,Muted)
		text(map_pos(Vector3(877,0,517)),"落梅汊河",17,Muted)
	# 近图展开渡口细目，远图只留远路上的旧事，避开盐渡重叠标记。
	for i in game.region.layout.stories.size():
		if (game.local_map and i>=6) or (not game.local_map and i<8): continue
		var entry: Dictionary=game.region.layout.stories[i]
		var point:=map_pos(Vector3(entry.p[0],0,entry.p[2]))
		var seen: bool=bool(int(game.region.workshop.s.seen)&(1<<i))
		draw_circle(point,5.8,Ink)
		draw_arc(point,4.6,0.,TAU,16,Jade if seen else Gold,1.7,true)
		if seen: draw_circle(point,2.3,Jade)
	text(Vector2(198,717),"空环是尚未拾起的旧事，桥上的双结和桥下的小船留给你沿路找。",16,Muted)
	var player_pos:=map_pos(q)
	if area.grow(-8).has_point(player_pos):
		draw_circle(player_pos,13.,Ink)
		gem(player_pos,11.9,Gold)
	else:
		mid(535,674,418,"你在远路上，切到全区查看",16,Gold)
	mid(205,237,54,"北",17,Gold)
	draw_line(Vector2(205,244),Vector2(205,274),Gold,1.5)
	gem(Vector2(205,250),7.,Gold)
	click_targets.append([area,"zoom"])

func book() -> void:
	var s: Dictionary = game.region.workshop.s
	page("盐路手札","盐厂不催客，照自己的步调来。点亮旧事后可在这里重读。")
	text(Vector2(174,221),"一席四味",23,Gold)
	for i in 4:
		var k:=floori(i/2.)
		var yy:=239+i*72
		panel(Rect2(171,yy,500,61),Glass,11)
		gem(Vector2(196,yy+31),10.,Gold if s.sold[i] else Muted)
		text(Vector2(216,yy+28),Salt.FOODS[i],20,Paper)
		text(Vector2(216,yy+50),Salt.SALT[k]+"盐  ·  "+Salt.FRUIT[i%2],15,Jade)
		text(Vector2(444,yy+38),"随身 %d    已摆 %d"%[s.food[i],s.sold[i]],18,Muted)
	text(Vector2(174,578),"盐从何来",22,Gold)
	text(Vector2(174,616),"接卤 %d 桶      水汽 %d 盏      盐 %d 撮"%[s.draws,s.vapour,3*s.draws],18,Paper)
	text(Vector2(174,658),"接卤  ›  开池倒卤  ›  收晒晶  ›  煎台调火",18,Jade)
	text(Vector2(174,693),"也可直接煎卤。文火留大粒，旺火成细雪。",17,Muted)
	text(Vector2(722,221),"桥头与河岸的旧事",23,Gold)
	for i in 12:
		var seen: bool = (int(s.seen)&(1<<i))!=0
		var rect:=Rect2(722+(i%2)*274,240+floori(i/2.)*73,263,61)
		if seen:
			chip(rect,game.region.layout.stories[i].title,"story"+str(i))
		else:
			panel(rect,Glass,11)
			mid(rect.get_center().x,rect.get_center().y+6.,245,"未拾  ·  %02d"%(i+1),18,Muted)

func story() -> void:
	var entry: Dictionary=game.region.layout.stories[game.story_id]
	panel(Rect2(306,254,828,305),Sea,21,Gold)
	gem(Vector2(356,310),14.,Gold)
	text(Vector2(386,321),entry.title,30,Paper)
	draw_multiline_string(font,Vector2(351,386),entry.text,HORIZONTAL_ALIGNMENT_LEFT,730.,23,4,Muted,TextServer.BREAK_MANDATORY|TextServer.BREAK_GRAPHEME_BOUND)
	chip(Rect2(889,479,194,54),"收好这段旧事","back",true)

func controls() -> void:
	page("行旅须知","出门即可自由行走。归程石在入口南面七米半，沿暖灯回到路口即可。")
	var lines: Array=[
		["行走与环视","W A S D 或左摇杆移动，右键拖动、方向键或右摇杆转头。"],
		["快步与镜头","按住 Shift 或手柄左扳机快走，滚轮调整远近。"],
		["工位","E 或手柄 A 动手，Q / R 或左右肩键选择，Esc 或 B 返回。"],
		["路书","M 展开地图，G 换引路，B 翻手札，H 打开本页。"],
		["灯光与声音","N 昼夜，L 精简装饰，V 静音，J 切换单声道。"],
		["存退","F5 存，F9 继续上回。回归程石可保存结束，档只落在本区。"],
		["触屏","左侧拖动行走，右侧拖动转向，点亮起的工位按钮动手。"]]
	for i in lines.size():
		var y:=225+50*i
		text(Vector2(183,y),lines[i][0],20,Gold)
		text(Vector2(371,y),lines[i][1],19,Paper)
	var toggles: Array=[["天明" if game.region.night>.5 else "入夜","night"],["还原细节" if game.region.low else "精简装饰","detail"],["开声" if game.score.muted else "静音","mute"],["单声道" if not game.score.mono else "空间声","mono"],["记下","save"],["读档","load"],["另开新旅","new"]]
	for i in toggles.size():
		chip(Rect2(179+i*156,595,141,57),toggles[i][0],toggles[i][1])
	text(Vector2(181,705),"方向键或手柄十字键选中上方按钮，E 或 A 确认。门口的封缆是本地旅程的终点。",19,Jade)

func leave_dialog() -> void:
	var fresh: bool = game.overlay=="new"
	panel(Rect2(388,273,664,258),Sea,17,Gold)
	mid(720,340,632,"另开一段旅程" if fresh else "在盐渡歇下吗？",29)
	mid(720,397,634,"将使用新档位，旧档仍保存在本组。" if fresh else "记下工序与脚步，下次可从这里继续。",19,Muted)
	chip(Rect2(442,439,257,59),"继续逛逛   Esc","back")
	chip(Rect2(733,439,257,59),"从头走   E" if fresh else "记下并歇脚   E","use",true)

func result() -> void:
	draw_rect(Rect2(-inset/ratio,size/ratio),Color("102638e1"))
	var s: Dictionary=game.region.workshop.s
	gem(Vector2(720,219),27.,Gold)
	mid(720,307,800,"潮退了，盐花还在",40,Paper)
	mid(720,373,800,"已在归程石存下这段旅程",22,Jade)
	mid(720,428,800,"接卤 %d 桶      ·      蒸发 %d 盏水      ·      共摆出 %d 份菜"%[s.draws,s.vapour,Salt.total(s.sold)],21,Paper)
	chip(Rect2(447,499,258,66),"再走走  ·  Esc","back")
	chip(Rect2(734,499,258,66),"结束旅程  ·  E","quit",true)
