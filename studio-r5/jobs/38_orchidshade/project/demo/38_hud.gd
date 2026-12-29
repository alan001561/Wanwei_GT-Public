extends Control

## 本地手札按视口重排。图面取实走样条、树位和屋脊，触控热区随版式一起变化。
const PAPER:=Color("f6edd6")
const MIST:=Color("fff8e8")
const INK:=Color("213d39")
const MOSS:=Color("355d4c")
const EMBER:=Color("a33a24")
const RED_INK:=Color("601508")
const GOLD:=Color("edbb68")
const WATER:=Color("43777a")
const SHADE:=Color(.055,.117,.116,.82)
const NS:="38_orchidshade/"
var guest
var body:=SystemFont.new()
var serif:=SystemFont.new()
var hits:=[]
var occupied:=[]
var menu:=[["继续漫游",KEY_ESCAPE],["花谷手绘图",KEY_M],["留一份果笺",KEY_F5],["接续上次",KEY_F9],
	["远近镜头",KEY_V],["晴雨",KEY_T],["日暮",KEY_Y],["风力",KEY_B],["画质",KEY_L],["声音",KEY_R],["归园引导",KEY_N],["藏起手札",KEY_P]]
var targets:=[]
var last_dir:=Vector3.ZERO
var update_dir:=-1.

func _ready():
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	body.font_names=PackedStringArray(["Microsoft YaHei UI","Noto Sans CJK SC","PingFang SC","DengXian","WenQuanYi Micro Hei"])
	serif.font_names=PackedStringArray(["SimSun","Noto Serif CJK SC","Songti SC","Microsoft YaHei"])
	serif.font_weight=680
	targets=[["谷口",Vector3.ZERO],["归途",Vector3(0,0,7)],["低枝桃",Vector3(1.97,0,-8.1)],["高枝梨",Vector3(-5.53,0,-16.45)],
		["绯露果铺",Vector3(5,0,-11)],["归燕茶房 · 花历",Vector3(-20,0,-15)],["金桂蜜铺",Vector3(23,0,15)],["旧枝种馆",Vector3(-20,0,16)],
		["望桥",Vector3(0,0,-32)],["泉眼",Vector3(0,0,-38)],["合席",Vector3(-9.4,0,27.5)]]
	for id in guest.zone.Land.GATES:
		targets.append([{"D37_38":"西 · 砧声岭","D38_39":"东 · 橘井堤","D38_43":"南 · 蜜灯埠"}[id],guest.zone.Land.GATES[id][0]])
	for k in guest.zone.Harvest.SMALL.size():
		var key:String=guest.zone.Harvest.SMALL[k]
		targets.append([guest.zone.Harvest.SPECIES[k+2],guest.zone.gallery.specimens[key].position])

func _words(text:String,p:Vector2,s:int,col:Color,center:bool=false,halo:bool=false,fancy:bool=false):
	var font:Font=serif if fancy else body
	if guest.strong_ink:
		if halo:
			s+=2
			col=Color(1.,.995,.95,col.a)
		else:
			col=Color.WHITE if col.get_luminance()>.68 else Color(.016,.052,.049)
	if center:
		p.x-=font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,s).x*.5
	if halo:
		var outline:=Color(.015,.051,.045,col.a) if guest.strong_ink else Color(SHADE,SHADE.a*col.a)
		draw_string_outline(font,p,text,HORIZONTAL_ALIGNMENT_LEFT,-1,s,7 if guest.strong_ink else 5,outline)
	draw_string(font,p,text,HORIZONTAL_ALIGNMENT_LEFT,-1,s,col)

func _pill(r:Rect2,c:Color,radius:float=14.):
	var style:=StyleBoxFlat.new()
	style.bg_color=c
	style.set_corner_radius_all(roundi(minf(radius,r.size.y*.5)))
	draw_style_box(style,r)

func _petal(p:Vector2,r:float,c:Color):
	for i in 5:
		var t:=i*TAU/5.-PI*.5
		var d:=Vector2.from_angle(t)
		var o:=d.orthogonal()
		draw_colored_polygon(PackedVector2Array([p,p+d*r*.38+o*r*.34,p+d*r*.88+o*r*.23,p+d*r*.99,p+d*r*.88-o*r*.23,p+d*r*.38-o*r*.34]),c)
	draw_circle(p,r*.23,GOLD,true,-1.,true)

func _button(box:Rect2,text:String,code:int,active:bool=false):
	var selected:=RED_INK if guest.strong_ink else EMBER
	_pill(box,selected if active else PAPER,9.)
	if active:
		var corner:=box.position+Vector2(12.,box.size.y*.5)
		_petal(corner,6.,MIST)
	_words(text,box.get_center()+Vector2(0,7),20,MIST if active else INK,true)
	hits.append([box,code])

func hit(p:Vector2) -> bool:
	for button in hits:
		if button[0].has_point(p):
			var code:int=button[1]
			if code<0:
				guest.menu_action(-code-1)
			elif code==KEY_SHIFT:
				guest.touch_dash=not guest.touch_dash
			else:
				guest._key(code)
			return true
	return false

func _draw():
	hits.clear()
	if guest==null or not guest.ready_input or not guest.show_hud:
		return
	match guest.overlay:
		"map":_map()
		"menu":_menu()
		"pouch":_pouch()
		"finished":_end()
		_:_travel()

func _travel():
	var data=guest.zone.harvest.data
	var w:=size.x
	var h:=size.y
	var compact:=w<1080.
	var origin:=Vector2(39,49)
	_petal(origin+Vector2(7,-6),15.,Color("f6bca1"))
	_words("花阴百果园",origin+Vector2(34,3),30,MIST,false,true,true)
	_words("北庭　·　"+guest.zone.Harvest.SEASONS[data.season],origin+Vector2(35,32),18,Color("ffdb9d"),false,true)
	draw_line(origin+Vector2(34,46),origin+Vector2(194,46),Color(.99,.86,.59,.69),1.6,true)
	_words(guest.zone.harvest.lead(),origin+Vector2(3,78),20,MIST,false,true)
	for i in 5:
		var p:=origin+Vector2(11+i*27,104)
		draw_circle(p,5.,SHADE,true,-1.,true)
		if data.phase>i or (i==0 and data.picked.size()==1):
			_petal(p,8.,GOLD)
		else:
			draw_circle(p,4.,PAPER,false,1.47,true)
	if data.pouch:
		_words("蜜脯 一包　·　尝鲜 %d / 6"%guest.zone.harvest.tried(),origin+Vector2(152,111),19,MIST,false,true)
		if guest.touch:
			_button(Rect2(39,180,161,49),"看看蜜脯包",KEY_G)
		else:
			_words("十字键上  看蜜脯包" if guest.use_pad else "G  看蜜脯包",origin+Vector2(3,147),18,MIST,false,true)
	elif data.phase==0:
		_words("果篓  %d / 2"%data.picked.size(),origin+Vector2(152,111),18,MIST,false,true)
	var corner:=Vector2(w-64.,57.)
	draw_arc(corner,25.5,.1,TAU-.1,44,MIST,1.9,true)
	var a:=Vector2.UP.rotated(-guest.yaw)
	draw_colored_polygon(PackedVector2Array([corner+a*19,corner+a.orthogonal()*7,corner-a*6,corner-a.orthogonal()*7]),GOLD)
	_words("北",corner+Vector2(0,49),18,MIST,true,true)
	if guest.touch:
		_button(Rect2(w-261,31,81,49),"地图",KEY_M)
		_button(Rect2(w-169,31,68,49),"手札",KEY_F1)
		_button(Rect2(w-146,h-115,103,59),"缓行" if guest.touch_dash else "快跑",KEY_SHIFT)
		var p:=Vector2(146,h-122.)
		draw_circle(p,68.,Color(.12,.23,.23,.13),true,-1.,true)
		draw_circle(p,68.,Color(.99,.97,.87,.72),false,2.,true)
		draw_circle(p+guest.touch_walk*48.,16.,PAPER,true,-1.,true)
	else:
		_words("X  地图　Start  手札" if guest.use_pad else "M  地图　 F1  手札",Vector2(w-302,57),19,MIST,false,true)
		if not compact:
			_words("左摇杆  行走　　右摇杆  环视　　LB  快跑" if guest.use_pad else "W A S D　行走　　 拖动　环视　　 Shift　快跑",Vector2(38,h-33),18,MIST,false,true)
	if guest.auto_guide:
		if update_dir<guest.elapsed:
			last_dir=guest.direction_home()
			update_dir=guest.elapsed+.17
		var bear:=Vector2(last_dir.x,last_dir.z).normalized().rotated(-guest.yaw)
		var marker:=Vector2(w*.5,h*.79)
		if bear.length_squared()>.01:
			draw_colored_polygon(PackedVector2Array([marker+bear*22,marker-bear*9+bear.orthogonal()*16,marker,marker-bear*9-bear.orthogonal()*16]),GOLD)
		_words("归园",marker+Vector2(0,48),18,MIST,true,true)
	if not guest.hand.is_empty():
		var msg:String=guest.hand.label
		# 触摸时为右端的快跑键留出独立区域。靠近果实后两键也不能相交。
		var px:=w*.68 if not guest.touch else w-310.
		var rect:=Rect2(px-145.,h-135.,290.,58.)
		_pill(rect,Color(.985,.943,.818,.965),28)
		draw_circle(rect.position+Vector2(34,29),20.,RED_INK if guest.strong_ink else EMBER,true,-1.,true)
		_words(("取" if guest.touch else "A" if guest.use_pad else "E"),rect.position+Vector2(34,36),19,MIST,true)
		_words(msg,rect.position+Vector2(64,36),19,INK)
		hits.append([rect,KEY_E])
	if guest.remain>.0:
		var text:String=guest.message
		var alpha:=clampf(guest.remain/.52,0.,1.)
		var line:=maxi(21,mini(40,int(w/32)))
		var n:=ceili(text.length()/float(line))
		var t:=clampf(guest.notify_age/.28,.0,1.)
		var y:=h-169.-(n-1)*29.+pow(1.-t,2.)*(14.-31.*t)
		for j in n:
			_words(text.substr(j*line,line),Vector2(w*.5,y+j*29.),21,Color(1.,.973,.851,alpha),true,true)

func _pouch():
	var c:=size*.5
	draw_rect(Rect2(Vector2.ZERO,size),Color(.037,.105,.103,.73))
	var side:=minf(size.y*.57,size.x*.73)
	draw_circle(c,side*.56,Color(.105,.212,.193,.96),true,-1.,true)
	for i in 9:
		var angle:=i*TAU/9.
		draw_arc(c,side*.521,angle+.031,angle+TAU/9.-.031,32,Color(.92,.786,.53,.68),1.7,true)
		_petal(c+Vector2.from_angle(angle)*side*.521,7.1,Color("ffd0a7"))
	_words("折荷蜜脯",c-Vector2(0,side*.62),35,MIST,true,true,true)
	var tex:Texture2D=guest.keepsake.get_texture()
	draw_texture_rect(tex,Rect2(c-Vector2.ONE*side*.5,Vector2.ONE*side),false)
	_words("绯桃与秋梨各半，一包带走，一碟留在树下。",c+Vector2(0,side*.641),22,MIST,true,true)
	var tip:="拖动翻看" if guest.touch else "摇杆翻看" if guest.use_pad else "拖动或方向键翻看"
	var label:="收好" if guest.touch else "B　收好" if guest.use_pad else "G　收好"
	_words(tip,c+Vector2(-86,side*.76),19,MIST,true,true)
	_button(Rect2(c+Vector2(39,side*.76-30.),Vector2(143,50)),label,KEY_G,true)

func _menu():
	draw_rect(Rect2(Vector2.ZERO,size),Color(.03,.098,.114,.44))
	var w:=minf(size.x-66.,885.)
	var h:=minf(size.y-52.,662.)
	var v:=size*.5-Vector2(w,h)*.5
	_pill(Rect2(v,Vector2(w,h)),Color("ede0c2"),23.)
	_petal(v+Vector2(54,52),19.,EMBER)
	_words("山中手札",v+Vector2(91,61),32,INK,false,false,true)
	_button(Rect2(v+Vector2(w-371,27),Vector2(154,45)),"对比度　Y" if guest.use_pad else "对比度　H",KEY_H,guest.strong_ink)
	_words("Esc / B　收起",v+Vector2(w-184,57),20,MOSS)
	_words("从谷口入园，登木架摘梨。回绯露铺，沿柜台从左到右洗、切、晒。",v+Vector2(44,108),19,INK)
	_words("归燕茶房有花历。三条园路相连，随时可沿原路回到谷口。",v+Vector2(44,139),19,INK)
	var width:=(w-108.)/3.
	var lines:float=(h-313.)/4.
	for j in menu.size():
		var r:=Rect2(v+Vector2(42+(j%3)*(width+12.),174+floorf(j/3.)*lines),Vector2(width,lines-11.))
		var key:String=OS.get_keycode_string(menu[j][1])
		_button(r,menu[j][0]+("" if guest.touch or guest.use_pad else "   "+key),-j-1,guest.menu_index==j)
	_words("WASD 行走　方向键或拖动环视　E 交互　Shift 快跑　I 反转光向",v+Vector2(43,h-101),18,INK)
	_words("手柄左、右摇杆移动和环视　A 确认　B 返回　X 地图　Y 引路　LB 快跑",v+Vector2(43,h-68),18,INK)
	_words("本区果笺只保留在隔离目录。回谷口近身留档，确认后可结束旅程。",v+Vector2(43,h-34),18,MOSS)

func _end():
	draw_rect(Rect2(Vector2.ZERO,size),Color(.038,.099,.111,.38))
	var c:=size*.5
	_pill(Rect2(c-Vector2(285.,156.),Vector2(570,312)),PAPER,20)
	_petal(c-Vector2(0,106),24.,EMBER)
	_words("一程花阴，留待来日",c-Vector2(0,37),32,INK,true,false,true)
	var state=guest.zone.harvest.data
	_words("果笺已存　·　拾得 %d 封手书　·　蜜脯 %d 包"%[state.letters.size(),state.pouch],c+Vector2(0,6),20,MOSS,true)
	_button(Rect2(c+Vector2(-239,56),Vector2(224,53)),"E / A　结束本程",KEY_E,true)
	_button(Rect2(c+Vector2(15,56),Vector2(224,53)),"Esc / B　回园",KEY_ESCAPE)

func _project(p:Vector3) -> Vector2:
	return size*.5+(Vector2(p.x,p.z)-guest.map_center)*guest.map_scale

func _strip(points:PackedVector2Array,width:float,col:Color):
	if points.size()>1:
		draw_polyline(points,col,width,true)

func _label(text:String,at:Vector2,priority:bool=false):
	var s:=19 if priority else 17
	var extent:=body.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,s)
	for offset in [Vector2(13,5),Vector2(9,-17),Vector2(-extent.x-13,5),Vector2(9,27)]:
		var v:Vector2=at+offset
		var r:=Rect2(v-Vector2(3,19),extent+Vector2(9,8))
		if not Rect2(22.,80.,size.x-42.,size.y-161.).encloses(r):
			continue
		var free:=true
		for prior in occupied:
			if prior.intersects(r):
				free=false
				break
		if free:
			occupied.append(r)
			_pill(r,Color(.973,.926,.829,.93),7.)
			_words(text,v,s,EMBER if priority else INK)
			return

func _map():
	var scale_map:float=guest.map_scale
	var z=guest.zone
	occupied.clear()
	draw_rect(Rect2(Vector2.ZERO,size),Color("e5d8b9"))
	var bounds:=Rect2(Vector2(-80,-80),size+Vector2(160,160))
	# 小比例尺看层理，大比例尺看桥、铺位、树冠、滴水和手书。
	for k in range(19):
		var points:=PackedVector2Array()
		var rr:float=(k+2)*(5.77 if scale_map>.92 else 71.)
		for i in range(97):
			var t:=TAU*i/96.
			var r:=rr*(1.+.13*sin(3*t+.22*k)+.058*cos(t*8.+.21*k))
			points.append(_project(Vector3(r*cos(t),0,.72*r*sin(t)-12.)))
		_strip(points,1.31,Color(.32,.41,.31,.16))
	for k in z.land.paths.size():
		var trail:=PackedVector2Array()
		var creek:=PackedVector2Array()
		var path:PackedVector3Array=z.land.paths[k]
		for i in path.size():
			var p:=_project(path[i])
			var forward:=_project(path[mini(i+1,path.size()-1)])-_project(path[maxi(i-1,0)])
			trail.append(p)
			creek.append(p+forward.orthogonal().normalized()*maxf(6.,(z.Land.WIDTH[k]+.53)*scale_map))
		var width:=clampf(z.Land.WIDTH[k]*scale_map,3.,100.)
		_strip(creek,maxf(1.,1.32*scale_map),Color(.258,.464,.479,.72))
		_strip(trail,width+2.,Color("9e8868"))
		_strip(trail,width,Color("fff1cb") if k<3 else Color("c5b58e"))
		if scale_map>.5:
			_strip(trail,1.36,MOSS)
	if scale_map>1.12:
		for course in z.land.brooks:
			var points:=PackedVector2Array()
			for v in course:
				points.append(_project(v))
			_strip(points,maxf(2.,scale_map*1.1),WATER)
		for lane in z.land.walkways:
			var points:=PackedVector2Array()
			for v in lane[0]:
				points.append(_project(v))
			_strip(points,scale_map*lane[1]*2.+1.8,Color("b1956f"))
			_strip(points,scale_map*lane[1]*2.,Color("f5e9c9"))
		for t in z.gallery.trees:
			var p:=_project(t[0].position)
			if not bounds.has_point(p):
				continue
			var r:float=clampf(1.76*t[0].scale.x*scale_map,4.,75.)
			for k in 7:
				var a:=k*2.399
				var u:=p+Vector2.from_angle(a)*r*(.31+.092*sin(k))
				draw_circle(u,r*.64,Color(.31,.48,.31,.29),true,-1.,true)
				draw_arc(u,r*.64,a-1.11,a+1.22,11,Color(.24,.39,.26,.53),1.,true)
			_petal(p,minf(11.,r*.44),Color("a84a30") if z.harvest.data.season==0 else Color("ffb4af"))
		for k in 4:
			var p:=_project(z.Land.SHOP[k])
			var angle:float=-z.Land.ROT[k]
			for j in range(-4,5):
				var d:=Vector2(4.7,j*.94).rotated(angle)*scale_map
				var e:=Vector2(-4.7,j*.94).rotated(angle)*scale_map
				draw_line(p+d,p+e,Color("41685c") if j==0 else Color("6f8773"),scale_map*.83,true)
			draw_line(p+Vector2(-4.,4.).rotated(angle)*scale_map,p+Vector2(4.,4.).rotated(angle)*scale_map,EMBER,2.,true)
		for j in 3:
			var p:=_project(Vector3(-36.,0,-32.+(j-1)*1.83))
			var q:=_project(Vector3(36.,0,-32.+(j-1)*1.83))
			draw_line(p,q,MOSS if j!=1 else Color("b48851"),2. if j!=1 else 2.82*scale_map,true)
		for j in range(16):
			var p:=_project(Vector3(-6.,0,-14.85+j*.336))
			draw_line(p-Vector2(scale_map,0),p+Vector2(scale_map,0),Color("875c3b"),maxf(1.,.25*scale_map),true)
		if scale_map>5.7:
			for i in z.Harvest.NOTES.size():
				var rec=z.Harvest.NOTES[i]
				var p:=_project(rec[1])
				if not bounds.has_point(p):
					continue
				_petal(p,7.,MOSS if NS+"note%02d"%i in z.harvest.data.letters else EMBER)
	for i in targets.size():
		var q=targets[(guest.cursor+i)%targets.size()]
		var v:=_project(q[1])
		if (scale_map<1.12 and q[1].length()<90. and q[1]!=Vector3.ZERO and i>0) or not bounds.has_point(v):
			continue
		var col:=EMBER if i==0 else INK
		draw_circle(v,6.7 if i==0 else 4.5,col,true,-1.,true)
		_label(q[0],v,i==0)
	var me:=_project(guest.foot-z.O)
	var dir:=Vector2.UP.rotated(guest.yaw)
	draw_circle(me,14.9,PAPER,true,-1.,true)
	draw_circle(me,13.,EMBER,false,2.,true)
	draw_colored_polygon(PackedVector2Array([me+dir*17.,me-dir*8.+dir.orthogonal()*8.,me-dir*4.,me-dir*8.-dir.orthogonal()*8.]),EMBER)
	_pill(Rect2(21.,18.,366.,58.),PAPER)
	_words("花阴百果园　·　"+targets[guest.cursor][0],Vector2(44,56),22,INK)
	_button(Rect2(size.x-132.,23.,108.,51.),"收起" if guest.touch else "收起  B" if guest.use_pad else "收起  M",KEY_M)
	_button(Rect2(size.x-266.,23.,56.,51.),"−",KEY_MINUS)
	_button(Rect2(size.x-201.,23.,56.,51.),"＋",KEY_EQUAL)
	_button(Rect2(size.x-428.,23.,149.,51.),"下一处" if guest.touch else "下一处  A" if guest.use_pad else "下一处  E",KEY_E)
	var unit:=pow(10.,floorf(log(124./scale_map)/log(10.)))
	if unit*scale_map<60.:unit*=2.
	var at:=Vector2(39.,size.y-42.)
	draw_line(at,at+Vector2(unit*scale_map,0),INK,3.)
	for d in [0.,unit*scale_map]:
		draw_line(at+Vector2(d,-5.),at+Vector2(d,5.),INK,2.)
	_words("%d 米"%roundi(unit),at-Vector2(0,12),18,INK)
	_pill(Rect2(size.x*.5-303.,size.y-74.,606.,48.),PAPER)
	_words("北向上　·　拖动 / 摇杆平移　　滚轮 / 双指 / 肩键缩放",Vector2(size.x*.5,size.y-43.),19,INK,true)
