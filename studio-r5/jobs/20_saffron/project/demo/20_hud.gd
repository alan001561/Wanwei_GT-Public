extends Control
## 铜秤刻度、缀花角和暗青釉底。图内的线条直接使用可走路段，跟随引导目标。
const PAPER := Color("ffecc7")
const MUTED := Color("dfc7a6")
const GOLD := Color("ffca69")
const JADE := Color("8de6cf")
const BACK := Color(.072,.092,.123,.911)
const BRONZE := Color(.865,.643,.351,.66)
const DARK := Color(.027,.046,.064,.87)
const CLAY := Color("f88a69")

var demo
var font: Font
var notice := ""
var elapsed := 10.0
var successful := true
var life := 3.8
var taps := {}
var hint_at := Vector2.ZERO
var layer := ""
var icon_visible := false
var s := Vector2.ZERO
var basis_scale := 1.0
var offset := Vector2.ZERO
var pulse := 0.0

func setup(owner_demo) -> void:
	demo = owner_demo
	font = demo.area.flair.font
	name = "20_saffron_行旅"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func info(text: String,ok: bool=true,duration: float=3.8) -> void:
	notice = text
	elapsed = 0
	life = duration
	successful = ok

func _process(delta: float) -> void:
	elapsed += delta
	pulse += delta
	if pulse>=1.0/35.0:
		pulse = 0
		queue_redraw()

func _words(p: Vector2,text: String,n: int=17,c: Color=PAPER,align: int=HORIZONTAL_ALIGNMENT_LEFT,w: float=-1) -> void:
	draw_string(font,p+Vector2(1,2),text,align,w,n,Color(.03,.025,.031,.68))
	draw_string(font,p,text,align,w,n,c)

func _center(p: Vector2,text: String,n: int,c: Color=PAPER) -> void:
	var w := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,n).x
	_words(p-Vector2(w*.5,0),text,n,c)

func _wrap(p: Vector2,text: String,n: int,limit: float,c: Color=PAPER) -> void:
	var line := ""
	var pos := p
	for ch in text:
		if ch=="\n" or font.get_string_size(line+ch,HORIZONTAL_ALIGNMENT_LEFT,-1,n).x>limit:
			_words(pos,line,n,c)
			pos.y += n+10
			line = ""
		if ch!="\n":
			line += ch
	if not line.is_empty():
		_words(pos,line,n,c)

func diamond(p: Vector2,r: float,col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p+Vector2(0,-r),p+Vector2(r,0),p+Vector2(0,r),p+Vector2(-r,0)]),col)

func panel(p: Vector2,sz: Vector2,bg: Color=BACK,edge: Color=BRONZE,cut: float=11.0) -> void:
	var a := PackedVector2Array([p+Vector2(cut,0),p+Vector2(sz.x-cut,0),p+Vector2(sz.x,cut),p+sz-Vector2(0,cut),p+sz-Vector2(cut,0),p+Vector2(cut,sz.y),p+Vector2(0,sz.y-cut),p+Vector2(0,cut)])
	draw_colored_polygon(a,bg)
	a.append(a[0])
	draw_polyline(a,edge,1.05,true)

func _petal(p: Vector2,r: float,c: Color) -> void:
	for j in 6:
		var angle := j*PI/3.0
		var poly := PackedVector2Array()
		for t in 14:
			var a := TAU*t/14.0
			poly.append(p+Vector2(.53+.44*cos(a),.176*sin(a)).rotated(angle)*r)
		draw_colored_polygon(poly,c if j%2==0 else c.darkened(.21))
	draw_circle(p,r*.17,PAPER)

func button(id: String,p: Vector2,w: float,label: String,on: bool=false) -> void:
	var box := Rect2(p,Vector2(w,47))
	panel(p,box.size,Color(.16,.316,.31,.975) if on else DARK,GOLD if on else BRONZE,7)
	_center(p+Vector2(w*.5,30),label,18,GOLD if on else PAPER)
	taps[id] = box

func hit(screen: Vector2) -> String:
	var p := (screen-offset)/basis_scale
	for key in taps:
		if taps[key].has_point(p):
			return key
	return ""

func layout(viewport: Vector2) -> void:
	basis_scale = minf(viewport.x/1104.0,viewport.y/674.0)
	basis_scale = minf(basis_scale,1.25)
	if basis_scale<=0.0:
		basis_scale = 1.0
	s = viewport/basis_scale
	offset = Vector2.ZERO

func _draw() -> void:
	icon_visible = false
	if demo==null or not demo.ready_for_play or demo.no_hud:
		return
	layout(size)
	draw_set_transform(offset,0,Vector2.ONE*basis_scale)
	taps.clear()
	var pos: Vector3 = demo.feet.position - demo.area.ORIGIN
	var d: Dictionary = demo.area.ledger.data
	var nav = demo.nav
	layer = "廊市"
	if absf(pos.x)>78 or pos.z>68:
		layer = "岩脉商道"
	elif pos.y< -4.2:
		layer = "染坊暗街"
	elif pos.y>4.2:
		layer = "晾花屋顶"
	panel(Vector2(22,21),Vector2(256,72),Color(.101,.081,.108,.87))
	_petal(Vector2(59,56),24,GOLD)
	_words(Vector2(94,53),"金 蕊 岩 城",23)
	_words(Vector2(94,77),"千灶地海   /   "+layer,14,JADE)
	panel(Vector2(s.x-398,21),Vector2(376,50))
	_center(Vector2(s.x-210,53),"鲜蕊 %d    干蕊 %d    蕊粉 %d    香囊 %d    钱 %d" % [d.fresh,d.dried,d.powder,demo.area.ledger.count(),d.coins],16,PAPER)
	if demo.menu!="":
		_modal()
		return
	if not nav.target.is_empty():
		var a: Vector3 = nav.next-demo.feet.position
		var bearing := wrapf(atan2(a.x,-a.z)+demo.rig.yaw,-PI,PI)
		var o := Vector2(53,135)
		panel(Vector2(22,105),Vector2(330,60),BACK,Color(.84,.67,.43,.45))
		draw_arc(o,19,0,TAU,34,BRONZE,1.4,true)
		var v := Vector2.UP.rotated(bearing)
		draw_colored_polygon(PackedVector2Array([o+v*16,o+v.rotated(2.19)*11,o-v*4,o+v.rotated(-2.19)*11]),GOLD)
		_words(Vector2(84,132),nav.label,17,PAPER)
		_words(Vector2(84,151),"约 %d 米    G 换路标    R 朝向" % roundi(nav.length),13,MUTED)
		_pin()
	if not demo.nearby.is_empty():
		var point: Dictionary = demo.nearby
		var label: String = point.title
		if point.kind=="dry":
			var t: float = d.racks[int(point.rack)]
			label += "    收筛" if t==0 else ("    还需 %.1f 秒" % t if t>0 else "    摊开")
		if point.kind=="taste":
			label += "    "+demo.area.ledger.GUESTS[d.guest]
		if point.kind=="story":
			label += "    "+(point.use if int(point.shop) in d.stories else point.action)
		if point.kind=="post":
			label += "    "+("回看驿记" if int(point.post) in d.stamps else "点亮驿灯")
		var w := maxf(244,font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x+118)
		var q := Vector2((s.x-w)*.5,s.y-133)
		panel(q,Vector2(w,53),BACK,GOLD)
		diamond(q+Vector2(34,26),16,JADE)
		_center(q+Vector2(34,32),"E",17,DARK)
		_words(q+Vector2(66,34),label,19,GOLD)
		taps["use"] = Rect2(q,Vector2(w,53))
	if elapsed<life and not notice.is_empty():
		var a := minf(1,elapsed/.33)
		var dy := (1.0-a)*(1.0-a)*cos(a*5.6)*13
		var w := clampf(font.get_string_size(notice,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+66,269,s.x-245)
		var h := 56 if font.get_string_size(notice,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x<=w-46 else 88
		var start := Vector2((s.x-w)*.5,s.y-159-h+dy)
		if demo.rig.vista and notice.length()<=32:
			w = 330
			h = 89
			start = Vector2(22,179+dy)
		panel(start,Vector2(w,h),BACK,JADE if successful else CLAY)
		_wrap(start+Vector2(27,34),notice,18,w-46)
	if demo.touch_mode:
		var pad: Vector2 = demo.stick_origin/basis_scale if demo.stick_id>=0 else Vector2(119,s.y-123)
		draw_circle(pad,63,DARK)
		draw_arc(pad,62,0,TAU,48,BRONZE,2.0,true)
		draw_circle(pad+demo.stick*42,21,GOLD)
		button("use",Vector2(s.x-149,s.y-92),122,"动手",true)
		button("map",Vector2(s.x-149,s.y-155),122,"行图")
		button("guide",Vector2(s.x-149,s.y-218),122,"换路标")
		button("face",Vector2(s.x-149,s.y-281),122,"朝向")
		button("journal",Vector2(s.x-149,s.y-344),122,"香簿")
		button("back",Vector2(s.x-149,88),122,"手记")
	else:
		panel(Vector2(19,s.y-58),Vector2(823,40),Color(.038,.064,.091,.813),Color(.55,.43,.32,.46),6)
		_words(Vector2(37,s.y-32),"WASD 行走    Shift 赶路    右拖环视    E 动手    M 行图    B 香簿    V 望塔    N 昼夜    L 细节    T 声音",15,PAPER)
		_words(Vector2(s.x-186,s.y-29),("轻装" if demo.lite else "精细")+"  /  "+("静音" if demo.area.sound.muted else "有声")+"  /  Esc",14,PAPER)

func _pin() -> void:
	var cam: Camera3D = demo.cam
	var point: Dictionary = demo.area.sites[demo.nav.target]
	var p: Vector3 = point.position+Vector3.UP*.41
	icon_visible = false
	if demo.pin_target!=demo.nav.target or cam.is_position_behind(p) or demo.nav.length>29.0 or demo.nav.length<1.1:
		return
	var at := cam.unproject_position(p)/basis_scale
	if at.x<35 or at.x>s.x-35 or at.y<100 or at.y>s.y-167:
		return
	if absf(point.stand.y-demo.feet.position.y)>3.3:
		return
	icon_visible = true
	hint_at = at
	draw_line(at+Vector2(0,-35),at,BRONZE,1.42,true)
	diamond(at+Vector2(0,-39),8,GOLD)
	diamond(at+Vector2(0,-39),4,DARK)

func _modal() -> void:
	draw_rect(Rect2(Vector2.ZERO,s),Color(.018,.026,.044,.48))
	var p := s*.5-Vector2(342,232)
	var mode: String = demo.menu
	var d: Dictionary = demo.area.ledger.data
	if mode=="map":
		_map()
		return
	panel(p,Vector2(684,464),Color(.071,.108,.139,.984),BRONZE,21)
	var title: String = {"blend":"调一包三味香","trade":"三日换铺","return":"归灯台","journal":"百工走访" if demo.shop_book else "随身香簿","help":"山行手记","end":"关口风铃","finished":"归灯已亮","workshop":demo.nearby.get("title","手艺铺")}.get(mode,"金蕊岩城")
	if mode=="journal" and demo.road_book:
		title = "岩脉驿记"
	_petal(p+Vector2(53,48),22,GOLD)
	_words(p+Vector2(94,56),title,26,PAPER)
	draw_line(p+Vector2(39,86),p+Vector2(645,86),BRONZE,1.0)
	if mode=="blend":
		var mix: Array = demo.recipes[demo.recipe_index]
		for j in 3:
			var o := p+Vector2(67+j*194,128)
			var color: Color = [GOLD,JADE,CLAY][j]
			_words(o,"%s    %d 勺" % [demo.area.ledger.FLAVORS[j],mix[j]],19,color)
			for k in 4:
				var b := o+Vector2(k*35+10,33)
				diamond(b,12,color if mix[j]>k else Color(.21,.24,.26))
		button("prev",p+Vector2(47,196),112,"‹   上一配")
		button("next",p+Vector2(525,196),112,"下一配   ›")
		_center(p+Vector2(342,227),"六勺成囊     %02d / 10" % (demo.recipe_index+1),19)
		_wrap(p+Vector2(49,289),"每次缝一包，需一份蕊粉。  现有 %d 份" % d.powder,17,581,MUTED)
		if not d.tastes.is_empty():
			_wrap(p+Vector2(49,329),"上回试味  ·  "+d.tastes[-1].note,17,585,JADE)
		else:
			_wrap(p+Vector2(49,329),"初来不妨均分，听听小金汤的心愿再调。",17,585,JADE)
	elif mode=="trade":
		var q: Dictionary = demo.offer
		_wrap(p+Vector2(48,141),"行商为第 %d 批香囊开价" % q.batch,21,583)
		_center(p+Vector2(342,224),"茶钱   + %d" % q.price,39,GOLD)
		_center(p+Vector2(342,262),q.goods,17,JADE)
		_wrap(p+Vector2(48,323),"确认只交这一包。取消或离开，行囊和摊位都保持原样。",18,585,MUTED)
	elif mode=="workshop":
		var shop: Dictionary = demo.area.sites[demo.pending_site]
		_words(p+Vector2(46,131),shop.level+"    /    "+shop.action,18,GOLD)
		_wrap(p+Vector2(46,178),shop.body,19,581)
		_wrap(p+Vector2(46,255),shop.after,18,581,JADE)
		var action: String = {
			"mill":"用一筛干蕊，研三份粉。",
			"taste":"把最早的一包香交给"+demo.area.ledger.GUESTS[d.guest]+"试味。",
			"blend":"翻看十种配方，确认缝囊才用一份粉。",
			"trade":"先看行商给的价钱，再决定要不要换。",
			"night":"灯芯一明一暗，市集便换了天色。"
		}.get(shop.service,"这桩小事已记在香簿里。")
		_wrap(p+Vector2(46,322),action,17,584,MUTED)
	elif mode=="journal":
		_words(p+Vector2(44,127),"走访 %02d / 24 户      成囊 %d 批      合味 %d 次      换货 %d 次" % [d.stories.size(),d.batches.size(),d.perfect,d.trades.size()],18,JADE)
		button("page",p+Vector2(440,294),190,"F   查看配香" if demo.road_book else ("F   岩脉驿记" if demo.shop_book else "F   百工走访"))
		if demo.shop_book:
			var f: Dictionary = demo.area.sites["20_saffron_story_"+str(demo.shop_index)]
			var seen: bool = demo.shop_index in d.stories
			_words(p+Vector2(46,174),"%02d   %s   /   %s   ·   %s" % [demo.shop_index+1,f.level,f.title,f.use if seen else f.action],20,GOLD)
			_wrap(p+Vector2(46,211),f.body if seen else "还没到过这间铺子。沿门前的金线进店，在案前动手。",17,587)
			if seen:
				_wrap(p+Vector2(46,269),f.after,16,589,JADE)
			button("prev",p+Vector2(48,294),136,"前一户")
			button("next",p+Vector2(208,294),136,"后一户")
		elif demo.road_book:
			var note: Dictionary = demo.area.sites["20_saffron_post_"+str(demo.post_index)]
			var road: Dictionary = demo.area.index.routes[note.road]
			var found: bool = demo.post_index in d.stamps
			_words(p+Vector2(46,174),"%02d   %s   /   %s" % [demo.post_index+1,road.title,note.title],20,GOLD)
			_wrap(p+Vector2(46,211),note.body if found else "驿灯还没亮。沿这条商道寻到路旁的木案，停下来点一盏灯。",17,587)
			_words(p+Vector2(46,269),"已亮 %d / 12 盏   ·   %s" % [d.stamps.size(),"此处有灯" if found else "等你经过"],16,JADE)
			button("prev",p+Vector2(48,294),136,"前一站")
			button("next",p+Vector2(208,294),136,"后一站")
		elif d.batches.is_empty():
			_wrap(p+Vector2(44,188),"把鲜蕊晾干，再研成三份蕊粉。调过的配方、客人的话与换货记录都会留下。",19,572,MUTED)
		else:
			var i := clampi(demo.journal_index,0,d.batches.size()-1)
			var b: Dictionary = d.batches[i]
			_words(p+Vector2(44,177),"第 %d 批     金蕊 %d     青橘 %d     焙茴 %d" % [b.id,b.mix[0],b.mix[1],b.mix[2]],21,GOLD)
			var note := "封在行囊里。"
			for entry in d.tastes:
				if entry.batch==b.id:
					note = demo.area.ledger.GUESTS[int(entry.guest)]+"  ·  "+entry.note
			for sale in d.trades:
				if sale.batch==b.id:
					note = "交给行商，收下 %d 枚茶钱。" % sale.price
			_wrap(p+Vector2(44,221),note,18,596)
			button("prev",p+Vector2(48,294),136,"前一批")
			button("next",p+Vector2(208,294),136,"后一批")
	elif mode=="return" or mode=="finished":
		_wrap(p+Vector2(48,149),("仍可带着这本香簿继续走访，也可就此歇脚。" if mode=="finished" else "走过的店、晾着的蕊和每次试味都留在城里。"),21,577)
		_wrap(p+Vector2(48,253),"香簿共 %d 批  ·  同桌 %d 次  ·  合味 %d 次" % [d.batches.size(),d.tastes.size(),d.perfect],19,588,JADE)
		_wrap(p+Vector2(48,309),demo.store.status,17,575,MUTED)
	elif mode=="end":
		_wrap(p+Vector2(48,153),"再往前是本地旅途的边界。风铃记得你来过，转身沿商道回城吧。",22,585)
		_wrap(p+Vector2(48,276),"确认后路标指向归灯台，沿原路走回去即可。",18,585,JADE)
	else:
		_wrap(p+Vector2(46,127),"可以从任何一条路出发。采蕊、晾香、研磨，再给锅边的小金汤调一包香。",18,585,PAPER)
		_wrap(p+Vector2(46,188),"左摇杆行走，右摇杆环视。手柄南键动手，东键取消，西键换路标，北键看图。行图按 F 选回路，香簿按 F 选店。手柄用左肩键翻页。",17,586,MUTED)
		button("night",p+Vector2(43,284),135,"切换昼夜")
		button("low",p+Vector2(196,284),135,"切换细节")
		button("mute",p+Vector2(348,284),135,"切换声音")
		button("journal",p+Vector2(500,284),135,"随身香簿")
	var yes: String = {"blend":"E    缝一包","trade":"E    依价成交","return":"E    存档歇脚","end":"E    循路回城","finished":"E    结束旅程"}.get(mode,"")
	if mode=="workshop":
		yes = "E    "+demo.area.sites[demo.pending_site].use
	if mode=="journal" and demo.shop_book:
		yes = "E    引路到铺前"
	if mode=="journal" and demo.road_book:
		yes = "E    引路到驿灯"
	button("back",p+Vector2(43,384),191,"返回  /  Esc")
	if mode=="help":
		button("tower",p+Vector2(407,384),228,"V    空场望塔",true)
	if yes!="":
		button("use",p+Vector2(406,384),231,yes,true)

func _map() -> void:
	var p := s*.5-Vector2(474,285)
	var o := p+Vector2(291,267)
	var big: bool = demo.big_map
	var k := .156 if big else 2.74
	var bias := Vector2(80,-122) if big else Vector2.ZERO
	var view := Rect2(p+Vector2(25,26),Vector2(524,507))
	panel(p,Vector2(948,570),BACK,BRONZE,19)
	draw_rect(view,Color("15262c"))
	var projection := func(q: Vector3) -> Vector2:
		return o+bias+Vector2(q.x,q.z)*k
	var at: Vector2 = projection.call(demo.feet.position-demo.area.ORIGIN)
	for series in [demo.area.index.routes,demo.area.index.walks]:
		for key in series:
			var path: Array = series[key].points if series[key] is Dictionary else series[key]
			for i in range(1,path.size()):
				var a: Vector2 = projection.call(demo.area.vec(path[i-1]))
				var b: Vector2 = projection.call(demo.area.vec(path[i]))
				if view.has_point(a) and view.has_point(b):
					var color := Color("91a59b") if path[i][1]>-9 else Color("6e9dab")
					draw_line(a,b,color,2.5 if big else 3.8,true)
	if not big:
		for house in demo.area.index.houses:
			var b: Vector2 = projection.call(demo.area.vec(house.center))
			var target: bool = demo.nav.target==house.id.replace("_house_","_story_")
			var on_level: bool = (house.level=="暗街")==(layer=="染坊暗街") or target
			if on_level:
				draw_rect(Rect2(b-Vector2(11,11),Vector2(22,22)),Color(.57,.4,.267,.761))
				if target or int(house.id.get_slice("_",3)) in demo.area.ledger.data.stories:
					diamond(b,7 if target else 4,GOLD if target else JADE)
		for spot in demo.area.sites.values():
			if spot.kind not in ["end","story"]:
				diamond(projection.call(spot.stand-demo.area.ORIGIN),5,JADE if spot.stand.y< -231 else GOLD)
		_center(o+Vector2(0,-144),"拈花风塔",15,GOLD)
		_center(o+Vector2(0,129),"南坡 · 染坊",15,JADE)
		_center(o+Vector2(-181,-69),"西关",15,MUTED)
		_center(o+Vector2(179,-69),"回声天窗",15,MUTED)
	else:
		for spot in demo.area.sites.values():
			if spot.kind=="post":
				var target: bool = demo.nav.post==int(spot.post)
				var found: bool = int(spot.post) in demo.area.ledger.data.stamps
				diamond(projection.call(spot.stand-demo.area.ORIGIN),7 if target else 4,GOLD if target else (JADE if found else MUTED))
		_center(o+bias+Vector2(-277,13),"岩鳞关",16,GOLD)
		_center(o+bias+Vector2(-84,345),"盐花关",16,GOLD)
		_center(o+bias+Vector2(0,-27),"金蕊岩城",16,GOLD)
		_center(o+bias+Vector2(109,91),"回声天窗",14,JADE)
		for id in demo.area.index.junctions:
			var center: Vector2 = projection.call(demo.area.vec(demo.area.index.junctions[id]))
			diamond(center,6,JADE)
			_words(center+Vector2(10,6),{"west":"风铃洞","water":"蜗泉","salt":"盐莲台"}[id],14,JADE)
	for i in range(1,demo.nav.path.size()):
		var a: Vector2 = projection.call(demo.nav.path[i-1]-demo.area.ORIGIN)
		var b: Vector2 = projection.call(demo.nav.path[i]-demo.area.ORIGIN)
		if view.has_point(a) and view.has_point(b):
			draw_line(a,b,GOLD,3.0,true)
	if view.has_point(at):
		draw_circle(at,7,DARK)
		draw_circle(at,4.5,JADE)
		draw_line(at,at+Vector2.UP.rotated(-demo.rig.yaw)*18.0,JADE,2.2)
	_words(p+Vector2(50,61),"北 ↑",15,MUTED)
	_words(p+Vector2(582,67),"岩脉行图" if big else "三层市集",28)
	_words(p+Vector2(582,109),"所在  ·  "+layer,18,JADE)
	var trails = demo.nav.trails
	var chosen: int = trails.selected
	var caption: String = "循金线走到铺前，沿桥下暗街认染渠。香簿按 F 选店。"
	var heading: String = demo.nav.label
	if chosen>=0:
		heading = trails.NAMES[chosen]+"    约 %d 米" % roundi(demo.nav.length)
		caption = trails.LINES[chosen]
	elif demo.nav.shop>=0:
		var f: Dictionary = demo.area.sites[demo.nav.target]
		heading = f.level+"  ·  "+f.title
		caption = "行至店门再进拱廊。金菱是选中的铺子，青菱是走访过的人家。"
	elif demo.nav.post>=0:
		var f: Dictionary = demo.area.sites[demo.nav.target]
		heading = demo.area.index.routes[f.road].title+"  ·  "+f.title
		caption = "路旁的金菱是此行的目的地。停在案前点灯，沿途见闻会收入香簿。"
	_wrap(p+Vector2(582,157),heading,20,306,GOLD)
	_wrap(p+Vector2(582,211),caption,17,294,MUTED)
	button("page",p+Vector2(582,300),310,"F    下一条回路    %d / 4" % (chosen+1) if chosen>=0 else "F    看四条回路")
	button("zoom",p+Vector2(582,361),310,"切换城图 / 长路    ← →")
	button("guide",p+Vector2(582,422),310,"G    回到随香走" if chosen>=0 or demo.nav.shop>=0 or demo.nav.post>=0 else "G    换路标")
	button("back",p+Vector2(582,483),310,"返回  /  Esc",true)
