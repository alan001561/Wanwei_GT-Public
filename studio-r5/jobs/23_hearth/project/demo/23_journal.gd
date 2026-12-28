extends Control

const Workshop = preload("res://districts/glass_deep/23_hearth/23_workshop.gd")

## 演示绘制。路线图从实际可行走中心线投影，不引用任何其他区地图。
const PAPER := Color("ffefcd")
const HONEY := Color("ffcb75")
const TEA := Color("81d8c5")
const SEAL := Color("bb4b39")
const DIM := Color("a5b5b8")
const DEEP := Color("0c1924ec")
const SH := Color("04121ce6")
var host
var font: Font
var hits := {}
var skin := {}
var visible_tags := []

func _ready() -> void:
	var selected := SystemFont.new()
	selected.font_names = PackedStringArray(["Microsoft YaHei UI","PingFang SC","Noto Sans CJK SC","WenQuanYi Micro Hei"])
	font = selected
	resized.connect(queue_redraw)

func _plate(b: Rect2, col := DEEP, border := Color("ad905365"), rounded := 9) -> void:
	var k := str(col)+str(border)+str(rounded)
	if not skin.has(k):
		var s := StyleBoxFlat.new()
		s.bg_color = col
		s.border_color = border
		s.set_border_width_all(1)
		s.set_corner_radius_all(rounded)
		s.corner_detail = 5
		skin[k] = s
	draw_style_box(skin[k],b)

func _line(p: Vector2, text: String, h := 19, col := PAPER, width := -1.0, centered := false) -> void:
	var align := HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	draw_string_outline(font,p,text,align,width,h,4,SH)
	draw_string(font,p,text,align,width,h,col)

func _gem(p: Vector2, r: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p+Vector2(0,-r),p+Vector2(r*.75,0),p+Vector2(0,r),p+Vector2(-r*.75,0)]),color)

func _button(b: Rect2, text: String, id: String, hot := false) -> void:
	_plate(b,SEAL if hot else Color("112834e8"),HONEY if hot else Color("81d8c565"),8)
	_line(b.position+Vector2(0,b.size.y*.5+7),text,19,PAPER,b.size.x,true)
	hits[id] = b

func hit(p: Vector2) -> String:
	for k in hits:
		if hits[k].has_point(p):
			return k
	return ""

func _draw() -> void:
	hits.clear()
	if host == null or not host.region.initialized:
		return
	if host.overlay == "map":
		_map()
	elif host.overlay == "help":
		_guide()
	elif host.overlay == "finished":
		_finish()
	else:
		_explore()

func _explore() -> void:
	var mid := size.x*.5
	var s: Dictionary = host.region.table.ledger
	var small := size.x < 1120
	var intro: float = smoothstep(0,1,host.title_timer)
	var h := 73 if small else 85
	_plate(Rect2(24,23,268,h),Color("0d1a25ca"),Color("ab8e5766"))
	draw_line(Vector2(45,39),Vector2(45,23+h-17),HONEY,1.0,true)
	_gem(Vector2(45,23+h*.5),7,HONEY)
	_line(Vector2(64,49),"千 灶 地 海　 /　 廿 三",15,HONEY)
	_line(Vector2(64,83 if not small else 79),host.district(),24,PAPER,219)
	if intro>.03 and size.x>1070:
		_line(Vector2(mid-211,79),"万  灶  地  京",32,Color(PAPER,intro),422,true)
		draw_line(Vector2(mid-67,96),Vector2(mid+67,96),Color(HONEY,intro),1.6)
	var u := size.x-296
	_plate(Rect2(u,23,272,85),Color("0b1f27ce"),Color("76cbb15c"))
	var to: Vector3 = host.pointer-host.p
	var angle: float = atan2(to.x,-to.z) + host.yaw
	var center := Vector2(u+44,65)
	draw_arc(center,25,0,TAU,56,Color("d9bb719e"),1.75,true)
	var arrow := PackedVector2Array()
	for q in [Vector2(0,-18),Vector2(8,12),Vector2(0,7),Vector2(-8,12)]:
		arrow.append(center + q.rotated(angle))
	draw_colored_polygon(arrow,TEA)
	_line(Vector2(u+86,60),host.target,21,PAPER,162)
	var distance := "%d 米" % ceili(host.destination.distance_to(host.p)) if host.destination.distance_to(host.p) > .25 else "已抵达"
	if host.next_stop != "":
		distance = host.next_stop
	_line(Vector2(u+86,88),distance+"　·　旅图",16,TEA,169)
	hits["map"] = Rect2(u,23,272,85)
	var y := size.y-111
	var recipe_index: int = s.dish if s.dish >= 0 else s.choice
	var recipe: String = host.region.atlas.recipes[recipe_index].name
	if not host.touch:
		_plate(Rect2(24,y,311,86),Color("0d1c26c9"))
		_line(Vector2(43,y+32),"‹　%02d  %s　›" % [recipe_index+1,recipe],20,HONEY)
		for i in range(8):
			var f: Color = HONEY if s.made&(1<<i) else TEA if s.pantry&(1<<i) else Color("677179")
			_gem(Vector2(53+i*25,y+60),8 if recipe_index==i else 5,f)
		_line(Vector2(258,y+66),"Q / F",16,DIM)
		if size.x > 1090:
			_line(Vector2(size.x-362,size.y-46),"Tab 旅图　H 手记　F5 存　F9 读",17,PAPER,328,true)
			_line(Vector2(size.x-362,size.y-77),"WASD 走　Shift 跑　右键环看",17,DIM,328,true)
	else:
		_button(Rect2(24,120,101,49),"手记","help")
		_button(Rect2(138,120,191,49),recipe+"　›","next")
		var stick: Vector2 = host.touch_start if host.touch_walk >= 0 else Vector2(143,size.y-129)
		draw_circle(stick,79,Color("15283487"))
		draw_arc(stick,77,0,TAU,56,Color("ffe7bb79"),2,true)
		draw_circle(stick+Vector2(host.touch_stick)*58,28,Color("ffdf90c4"))
	var action := ""
	var command := "act"
	var a: Dictionary = host.context
	if s.phase == "feast":
		action = "打包剩菜"
		command = "pack"
	elif s.seat >= 0:
		action = "起身"
		command = "rise"
	elif not a.is_empty():
		var desc: String = a.title
		match a.kind:
			"harvest": desc = ("看" if s.pantry & (1<<int(a.item)) else "取") + desc
			"stove": desc = ("开锅　"+recipe) if s.phase=="idle" else "看火候" if s.phase=="simmer" else "端菜到长席"
			"seat": desc = "入席开宴" if s.phase=="ready" else "坐下歇脚"
			"return": desc = "存档并结束本程"
			"story": desc = a.verb
		action = desc
	if not action.is_empty():
		var box := Rect2(mid-146,size.y-110,292,61) if not host.touch else Rect2(size.x-320,size.y-116,286,72)
		var shortcut := {"pack":"R","rise":"空格","act":"E"}
		_button(box,("" if host.touch else str(shortcut[command])+"　")+action,command,true)
		if s.phase=="feast":
			_button(Rect2(box.position.x,box.position.y-59,box.size.x,48),"换座　/　起身","rise")
		elif a.get("kind") == "story":
			var gift: Dictionary = host.region.offered_at(a)
			if not gift.is_empty():
				_button(Rect2(box.position.x,box.position.y-59,box.size.x,48),("" if host.touch else "G　")+"收下"+str(gift.title),"gift")
	if s.phase == "simmer":
		_plate(Rect2(mid-145,size.y-151,290,15),Color("261c21dd"))
		draw_rect(Rect2(mid-141,size.y-147,282*clampf(float(s.heat)/2.8,0,1),7),HONEY)
	if host.ttl > 0 and host.toast != "":
		var message: String = host.toast
		var length := clampf(font.get_string_size(message,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x+65,215,size.x-60)
		var top := 136.0
		if host.touch or (intro>.05 and size.x < 1100):
			top = 189
		_plate(Rect2(mid-length*.5,top,length,53),Color("102935ed"),Color("77d3be64"))
		_line(Vector2(mid-length*.5+12,top+34),message,20,PAPER,length-24,true)

func _guide() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("060e1b9a"))
	var box := Rect2(size.x*.5-384,size.y*.5-318,768,636)
	_plate(box)
	var base := box.position
	_line(base+Vector2(44,63),"万 灶 地 京　 ·　 旅 人 手 记",29,HONEY)
	var lines := [
		"先到桥前的藕摊取一份莲藕，顺蒸汽过三座坡桥。",
		"大灶前开锅，出锅后走近长席。入席可打包，也可换座。",
		"带菜回接引台东侧留灯。旅图 Z 看四口，T 指向存退处。",
		"V 查四坊旧事，Q / F 翻页，回车寻访。到案前 E 动手，G 收礼。",
		"WASD 移动　方向键或鼠标右键环看　C 朝向指引　Shift 跑",
		"E 取物、开灶、入席　R 打包　空格起身　数字 1 至 8 选菜",
		"手柄双摇杆移动环看　A 交互　Y 打包　B 起身　肩键换菜",
		"触屏左侧拖动行走，右侧拖动环看，点右上角展开旅图。"]
	for i in range(lines.size()):
		_line(base+Vector2(44,114+35*i),lines[i],19,PAPER if i<4 else DIM,700)
	for j in range(3):
		var level: float = host.region.audio.volumes[j]
		var label: String = ["1 环境", "2 动作", "3 琴声"][j]
		_button(Rect2(base+Vector2(39+j*231,401),Vector2(220,46)),label+"　%d%%" % roundi(level*100),"volume_"+str(j))
	for j in range(5):
		_button(Rect2(base+Vector2(39+j*139,460),Vector2(128,46)),["N 明暗","L 画质","M 静音" if host.region.audio.enabled else "M 恢复","F5 存档","F9 读档"][j],["night","detail","mute","save","load"][j])
	_button(Rect2(base+Vector2(39,544),Vector2(159,54)),"另开旅笺 J","fresh")
	_button(Rect2(base+Vector2(211,544),Vector2(159,54)),"换册续读 K","switch")
	_button(Rect2(base+Vector2(383,544),Vector2(159,54)),"旅图 Tab","map")
	_button(Rect2(base+Vector2(555,544),Vector2(159,54)),"继续 Esc","back",true)
	if host.ttl>0:
		_line(base+Vector2(31,532),host.toast,16,TEA,702,true)

func _map() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("07141efa"))
	if host.story_page:
		_tales()
		return
	var mid := size*.5
	var near: bool = not host.map_far()
	var factor := minf((size.y-168)/(322.0 if near else 4250.0),(size.x-386)/(322.0 if near else 4250.0))
	mid.x += 94
	var data: Dictionary = host.region.atlas
	_line(Vector2(41,63),"万灶地京　 /　 "+("四层街巷" if near else "山腹全图"),26,HONEY)
	_line(Vector2(43,100),"北 ↑　　" + host.district(),18,DIM)
	if near:
		for t in data.trails:
			var rect := Rect2(mid+Vector2(t[1],t[4])*factor,Vector2(t[2]-t[1],t[5]-t[4])*factor)
			_plate(rect,Color("183344"),Color("467578"),4)
			_line(Vector2(rect.end.x+16,rect.get_center().y+7),str(t[0]),17,TEA)
		for house in data.buildings:
			var pt := mid+Vector2(house.position[0],house.position[2])*factor
			var sz := Vector2(house.width,house.depth)*factor
			draw_rect(Rect2(pt-sz*.5,sz),Color("986748") if house.inside else Color("445863"))
	for edge in data.links:
		if edge[1] not in ["ramp","port","under","main"]:
			continue
		var line := PackedVector2Array()
		for v in edge[2]:
			line.append(mid+Vector2(v[0],v[2])*factor)
		var tint := HONEY if edge[1] == "main" else Color("458b9e") if edge[1]=="under" else Color("a58562")
		draw_polyline(line,tint,3.6 if near else 2.2,true)
	if host.route_to != "":
		var route: PackedVector3Array = host.paths.route(host.p, host.route_to, host.region.walker)
		var guide := PackedVector2Array([mid + Vector2(host.p.x, host.p.z) * factor])
		for p in route:
			var point := mid + Vector2(p.x, p.z) * factor
			if point.distance_squared_to(guide[-1]) > .04:
				guide.append(point)
		if guide.size() > 1:
			draw_polyline(guide, Color("422815"), 6.0, true)
			draw_polyline(guide, HONEY, 3.0, true)
			draw_arc(guide[-1], 12, 0, TAU, 36, HONEY, 2.0, true)
	if not near:
		var number := 0
		for a in data.ports:
			var pt := mid+Vector2(a.position[0],a.position[2])*factor
			_gem(pt,11 if number == host.trail_pick else 8,HONEY)
			_line(pt+Vector2(-83,37 if pt.y < 125 else -16),str(a.id),17,PAPER,166,true)
			number += 1
	else:
		for e in data.sites:
			if e.kind in ["harvest","stove","story","return","home_table"]:
				var pt := mid+Vector2(e.position[0],e.position[2])*factor
				_gem(pt,7.5 if e.kind!="story" else 4.6,TEA if e.kind=="story" else HONEY)
		_line(mid+Vector2(-32,-118)*factor+Vector2(-49,0),"千家铜灶",17,HONEY,98,true)
	var pos := mid+Vector2(host.p.x,host.p.z)*factor
	draw_circle(pos,10,SEAL)
	var fwd := Vector2.UP.rotated(-host.yaw)
	draw_line(pos,pos+fwd*24,PAPER,3,true)
	var book: Dictionary = host.region.table.ledger
	_plate(Rect2(38,143,280,425),Color("0a1926f8"))
	if near:
		_line(Vector2(63,184),"灶　谱　　  Q / F 选菜",19,TEA)
		for i in range(8):
			var state := "已留" if book.shared&(1<<i) else "已装" if book.made&(1<<i) else "可做" if host.region.table.missing(i)=="" else "待采"
			var color := HONEY if book.choice==i else PAPER
			_line(Vector2(63,228+i*40),"%d　%s" % [i+1,data.recipes[i].name],19,color)
			_line(Vector2(230,228+i*40),state,17,TEA if state!="待采" else DIM)
			hits["recipe_" + str(i)] = Rect2(49, 201+i*40, 256, 37)
		_line(Vector2(42,size.y-76),"琥珀为食材与灶台　青绿为旧事",17,DIM)
		_line(Vector2(42,size.y-42),"蓝线从楼板下穿过　朱红为当前位置",17,DIM)
	else:
		_line(Vector2(60,183),"山腹四路　 Q / F 选路",19,TEA)
		for i in range(data.ports.size()):
			var id: String = "23_hearth_end_" + str(data.ports[i].id)
			var label: String = str(i + 1) + "　" + str(host.region.by_id[id].title)
			if host.trail_target == id:
				label += "　收起"
			_button(Rect2(54,208+64*i,248,54),label,"port_"+str(i),i==host.trail_pick)
		_line(Vector2(61,497),"按 Enter 或点选山路。",17,PAPER)
		_line(Vector2(61,532),"闩内止步，交互后引路回城。",17,DIM)
		_line(Vector2(42,size.y-76),"金线从你所在处连到终点",17,DIM)
		_line(Vector2(42,size.y-42),"在城里可按 Z 再看楼层与灶谱",17,DIM)
	if maxf(absf(host.p.x), absf(host.p.z)) < 215:
		_button(Rect2(size.x-382,32,173,51),"山腹四路　Z" if near else "回城内图　Z","zoom")
	_button(Rect2(size.x-193,32,158,51),"收起　Tab","map",true)
	_button(Rect2(38,581,280,48),"四坊旧事　V","stories")
	_button(Rect2(38,641,280,48),"收起返程指引　T" if host.trail_target == "23_hearth_return" else "回接引台　T","home")

func _tales() -> void:
	var book: Dictionary = host.region.table.ledger
	var atlas: Dictionary = host.region.atlas
	var idx: int = host.selection
	var site: Dictionary = host.region.by_id["23_hearth_story_%02d" % idx]
	var seen: bool = (book.stories & (1 << idx)) != 0
	var count := 0
	for i in range(12):
		if book.stories & (1 << i):
			count += 1
	var width := minf(1140, size.x - 64)
	var height := minf(648, size.y - 54)
	var corner := (size - Vector2(width, height)) * .5
	var left := width * .46
	_plate(Rect2(corner, Vector2(width, height)))
	_line(corner + Vector2(35, 50), "四 坊 旧 事", 28, HONEY)
	_line(corner + Vector2(232, 48), "已点灯　%d / 12" % count, 18, TEA)
	var row := (height - 164) / 12.0
	for i in range(12):
		var y := 83 + row*i
		var box := Rect2(corner + Vector2(26, y), Vector2(left - 48, row - 2))
		if idx == i:
			_plate(box, Color("3c352c"), HONEY, 5)
		if book.stories & (1 << i):
			_gem(box.position + Vector2(18, row*.47), 6, HONEY)
		_line(box.position + Vector2(34, row*.48+6), atlas.trails[floori(i/3.0)][0], 16, TEA)
		_line(box.position + Vector2(140, row*.48+7), host.gallery_names[i], 19, PAPER, left - 195)
		hits["tale_"+str(i)] = box
	var text_pos := corner + Vector2(left + 27, 95)
	draw_line(corner + Vector2(left, 78), corner + Vector2(left, height-79), Color("bc965366"), 1.5)
	_line(text_pos, host.gallery_names[idx] + "　·　" + str(site.verb), 22, TEA)
	_line(text_pos + Vector2(0, 65), site.title if seen else "一盏灯，等你亲手点亮", 26, HONEY)
	var text: String = site.line if seen else "走过街口，进屋到手艺人的案前。沿旅图上的金线可到门口，故事听完仍可回来。"
	var max_width := width - left - 68
	draw_multiline_string(font, text_pos+Vector2(0,123), text, HORIZONTAL_ALIGNMENT_LEFT, max_width, 21, 5, PAPER)
	var hint: String = "应时菜　" + str(atlas.recipes[Workshop.RECIPES[idx]].name)
	var ingredient: int = Workshop.GIFTS[idx]
	if ingredient >= 0:
		hint += "　·　" + str(host.region.by_id["23_hearth_crop_" + str(ingredient)].title)
		hint += "已备" if (book.pantry & (1 << ingredient)) else "待取"
	_line(text_pos + Vector2(0, height - 276), hint, 17, TEA, max_width)
	_button(Rect2(text_pos+Vector2(0,height-237),Vector2(max_width,54)), "收起指引" if host.tracking == idx else "沿灯寻访　Enter", "follow", true)
	_line(corner + Vector2(35, height-37), "Q / F　翻阅　　　金灯为已读", 17, DIM)
	_button(Rect2(corner+Vector2(width-357,height-64), Vector2(156,44)), "旅图　V", "stories")
	_button(Rect2(corner+Vector2(width-185,height-64), Vector2(154,44)), "收起　Tab", "map")

func _finish() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("071521dc"))
	var x := size.x*.5
	var y := size.y*.5
	_line(Vector2(x-390,y-135),"本 程 已 存　 ·　 灯 火 长 留",33,HONEY,780,true)
	var dishes := PackedStringArray()
	for i in range(8):
		if host.region.table.ledger.shared & (1<<i):
			dishes.append(host.region.atlas.recipes[i].name)
	var line := "下回归来，总有一席。" if dishes.is_empty() else "渡口留下了　" + "　".join(dishes)
	_line(Vector2(x-510,y-53),line,19,PAPER,1020,true)
	_line(Vector2(x-410,y+4),"旅笺已在本区收好。下次仍从接引台出发。",20,TEA,820,true)
	_button(Rect2(x-320,y+78,295,57),"再走走　Enter","accept")
	_button(Rect2(x+25,y+78,295,57),"结束旅程　Esc","back",true)
