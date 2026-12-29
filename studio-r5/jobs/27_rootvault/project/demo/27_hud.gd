extends Control
## 铜扣、栽培札记与根脉地图全部按视口重新排版，无外置字形文件。
const Ground := preload("res://districts/glass_deep/27_rootvault/logic/27_ground.gd")
const Pocket:=preload("27_pocket.gd")
const NIGHT := Color("102b2c")
const INK := Color("183638")
const DIM := Color("56736a")
const MINT := Color("b4debf")
const PAPER := Color("f2e9cd")
const HONEY := Color("f4c172")
const RUST := Color("a44b2e")
const PAN := Color(.04,.126,.13,.9)
const TABS := ["百草笺","八畦记","近旁旧事","山路图","行囊与按键"]
const NAMES := ["西 · 片岩门","东 · 露桥门","北 · 镜根门","南 · 锦穗门"]
var demo
var regular := SystemFont.new()
var literary := SystemFont.new()
var hitboxes: Array=[]
var factor:=1.
var off:=Vector2.ZERO
var row:=0
var tab:=0
var open:=false:
	set(value):
		if open==value:return
		open=value
		reset_targets()
var summary:=false:
	set(value):
		if summary==value:return
		summary=value
		reset_targets()
var touches:=false
var controller:=false
var pad_origin:=Vector2(-1,-1)
var pad_delta:=Vector2.ZERO
var notice:=""
var elapsed:=0.
var duration:=0.
var good:=true
var stamp:=0.
var last_time:=0.
var map_mode:=0
var guidance:=true
var pocket:=Pocket.new()
var text_styles:={}
var hovered:=""
var last_instruction:=Rect2()
var last_actions:=[]
var last_notice:=Rect2()

func _ready() -> void:
	regular.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","PingFang SC","Source Han Sans SC","WenQuanYi Zen Hei"])
	literary.font_names=PackedStringArray(["STKaiti","KaiTi","Songti SC","SimSun","Noto Serif CJK SC","Microsoft YaHei"])
	regular.allow_system_fallback=true
	literary.allow_system_fallback=true
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	touches=DisplayServer.is_touchscreen_available()

func toast(msg: String,positive: bool=true,seconds: float=3.1) -> void:
	notice=msg
	elapsed=0.
	duration=seconds
	good=positive
	queue_redraw()

func _process(dt: float) -> void:
	elapsed+=dt
	stamp+=dt
	if stamp-last_time>1./45.:
		queue_redraw()
		last_time=stamp

func local_pt(p: Vector2) -> Vector2:
	return (p-off)/maxf(.01,factor)

func reset_targets() -> void:
	hitboxes.clear()
	hovered=""
	queue_redraw()

func hit(p: Vector2) -> String:
	var at:=local_pt(p)
	for a in hitboxes:
		if a[0].has_point(at):return a[1]
	return ""

func text(p: Vector2,s: String,pt: int=20,c: Color=PAPER,w: float=-1,align: int=HORIZONTAL_ALIGNMENT_LEFT,serif: bool=false) -> void:
	var font:=literary if serif else regular
	if w>0. and s.length()*pt>w:
		var span:=font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x
		if span>w:
			pt=maxi(ceili(pt*.803),floori(pt*w/span))
			if font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x>w:
				var count:=mini(s.length()-1,ceili(w/pt)+6)
				while count>0 and font.get_string_size(s.left(count)+"…",HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x>w:count-=1
				s=s.left(count)+"…"
	draw_string(font,p,s,align,w,pt,c)

func para(p: Vector2,s: String,w: float,pt: int=20,c: Color=INK,lines: int=4) -> void:
	draw_multiline_string(regular,p,s,HORIZONTAL_ALIGNMENT_LEFT,w,pt,lines,c,TextServer.BREAK_MANDATORY|TextServer.BREAK_GRAPHEME_BOUND)

func panel(rect: Rect2,bg: Color=PAN,border: Color=Color(.82,.71,.45,.42),r: int=11) -> void:
	var key:=bg.to_html()+border.to_html()+str(r)
	if not text_styles.has(key):
		var style:=StyleBoxFlat.new()
		style.bg_color=bg
		style.set_corner_radius_all(r)
		style.set_border_width_all(1)
		style.border_color=border
		style.anti_aliasing=true
		text_styles[key]=style
	draw_style_box(text_styles[key],rect)

func button(rect: Rect2,cmd: String,caption: String,light: bool=false,pt: int=19) -> void:
	if controller and open and tab==0:
		var glyph: String={"select_seed":"南","select_cut":"西","find_herb":"右摇杆","find_wild":"北"}.get(cmd,"")
		if glyph!="":
			caption=glyph+" · "+("圃内" if cmd=="find_herb" else "野外" if cmd=="find_wild" else caption)
	var active:=hovered==cmd
	var bg: Color=RUST if light else INK
	if active:bg=bg.lightened(.14)
	panel(rect,bg,Color(.86,.7,.42,.77),9)
	text(rect.position+Vector2(0,rect.size.y*.5+pt*.344),caption,pt,PAPER,rect.size.x,HORIZONTAL_ALIGNMENT_CENTER)
	hitboxes.append([rect,cmd])

func stroke(points: Array,c: Color,width: float=1.5) -> void:
	draw_polyline(PackedVector2Array(points),c,width,true)

func jewel(p: Vector2,r: float,c: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p+Vector2(0,-r),p+Vector2(r*.73,0),p+Vector2(0,r),p-Vector2(r*.73,0)]),c)

func leaf_at(a: Vector2,b: Vector2,width: float,paint: Color,kind: String,lines: bool=true) -> void:
	var dir:=b-a
	if dir.length_squared()<.05:return
	var side:=dir.normalized().orthogonal()
	var edge:=PackedVector2Array()
	var count:=22 if lines else 8
	for sg in [-1,1]:
		for j in range(count+1):
			if sg==1 and (j==0 or j==count):continue
			var u: float=float(j)/count if sg==-1 else 1.-float(j)/count
			var half:=pow(maxf(.0,sin(PI*u)),.72)
			match kind:
				"spoon":half*=.45+.91*u
				"maple":half*=.89+.31*cos((u-.45)*5*PI)
				"lotus":half=pow(half,.56)*1.19
				"heart":half*=1.9-1.64*u
				"trio":half*=.33+u*1.3
				"strap","plume","bamboo":half*=.41
				"saw","star":half*=.88+.16*cos(22.*PI*u)
			edge.append(a+dir*u+side*(half*width*sg+sin(PI*u)*.12*width))
	draw_colored_polygon(edge,paint)
	if lines:
		stroke([a,a.lerp(b,.48)+side*width*.12,b],paint.lightened(.47),1.23)
		for u in [.22,.39,.56,.72]:
			for sg in [-1,1]:
				var pos: Vector2=a+dir*float(u)+side*width*.08
				var w:=.28 if kind in ["plume","strap","bamboo"] else .64
				draw_line(pos,pos+dir*.13+side*width*sg*w,paint.lightened(.32),1.,true)

func illustration(center: Vector2,index: int,s: float) -> void:
	var herb: Dictionary=demo.zone.flowers[index]
	var primary:=Color(herb.colors[0])
	var secondary:=Color(herb.colors[1]).darkened(.08)
	var flower:=Color(herb.colors[2]).darkened(.06)
	var kind: String=herb.shape
	var start:=center+Vector2(-9,96)*s
	var tip:=center+Vector2(11,-89)*s
	var count:=12 if kind=="fern" else 5
	var stem:=[]
	for k in range(count+1):
		var pt:=start.lerp(tip,float(k)/count)+Vector2(sin(PI*float(k)/count)*13*s,0)
		stem.append(pt)
		if k==count or k==0:continue
		if kind=="bamboo":
			draw_line(pt-Vector2(7,0)*s,pt+Vector2(7,-1)*s,secondary,s*5.,true)
		for side in [-1,1]:
			if kind in ["heart","maple","trio","lotus"] and (k%2==0)==(side==1):continue
			var v: Vector2=Vector2(side*(91-absf(.4*count-k)*8),-24-k*4)*s
			var w:=s*(7.1 if kind=="fern" else 22.2)
			var tint:=primary.lerp(secondary,float(k)/count)
			if kind in ["trio","maple"]:
				var base:=pt+v*.57
				draw_line(pt,base,primary,2.*s,true)
				var lobes:=1 if kind=="trio" else 2
				for j in range(-lobes,lobes+1):
					var dir:=v.normalized().rotated(j*(1.14 if kind=="trio" else .666))
					leaf_at(base,base+dir*s*(46.-abs(j)*5.),s*(16. if kind=="trio" else 11.),tint,"trio" if kind=="trio" else "saw")
			elif kind=="lotus":
				var disk:=pt+v*.65
				draw_line(pt,disk,primary,2.*s,true)
				draw_circle(disk,32*s,tint,true,-1,true)
				for j in 9:
					var end:=disk+Vector2.RIGHT.rotated(j*TAU/9.)*31*s
					draw_line(disk,end,tint.lightened(.36),1.22*s,true)
				draw_circle(disk+Vector2(-8,-11)*s,4.6*s,Color("e4f0d6"),true,-1,true)
			elif kind in ["strap","plume"]:
				var peak:=start+Vector2(side*(33.+k*13.),-52.-21.*(5-k))*s
				var to:=peak+Vector2(side*(4.+k*1.7),20+k*7)*s
				var edge:=PackedVector2Array()
				for edge_sign in [-1,1]:
					for j in 15:
						if edge_sign==1 and j in [0,14]:continue
						var t: float=(j if edge_sign==-1 else 14-j)/14.
						var pos:=start.bezier_interpolate(start+Vector2(side*13,-90)*s,peak-Vector2(0,44)*s,to,t)
						# 横坐标沿叶片严格单调，两缘在叶尖折回时也不会形成自交。
						pos.y+=sin(PI*t)*(6.3 if kind=="strap" else 3.7)*edge_sign*s
						edge.append(pos)
				draw_colored_polygon(edge,tint)
			elif kind=="bead":
				var crown:=pt+v*.64
				draw_line(pt,crown,primary,3.*s,true)
				for j in 5:
					leaf_at(crown,crown+v.normalized().rotated(j*1.26)*25*s,10*s,tint,"bead",false)
			else:
				if kind=="fern":v*=.63+.3*sin(PI*k/count)
				leaf_at(pt,pt+v,w,tint,kind)
	stroke(stem,primary,3.*s)
	if kind=="fern":
		var curled:=[]
		for j in 28:curled.append(tip+Vector2(-16,0)*s+Vector2.RIGHT.rotated(-.292*j)*(16.-j*.51)*s)
		stroke(curled,secondary,3.9*s)
	elif kind=="plume":
		for j in 16:
			var pos:=tip+Vector2(0,j*3.25)*s
			leaf_at(pos,pos+Vector2(-28 if j%2 else 17,-25)*s,(5.+.115*j)*s,flower,"spoon",false)
	elif kind in ["strap","heart","saw"]:
		for j in 5:
			var head:=tip+Vector2((24-j*1.8)*(-1 if j%2 else 1),j*9.-10.)*s
			draw_line(tip+Vector2(0,j*9.)*s,head,primary,s*1.6,true)
			draw_circle(head+Vector2(0,18)*s,4.*s,HONEY,true,-1,true)
			leaf_at(head,head+Vector2(-2,18)*s,9.*s,flower,"spoon",false)
	elif kind=="bead":
		for j in 12:
			var q:=tip+Vector2(18*sin(j*2.38),j*4.6-9.)*s
			draw_circle(q,8.1*s,flower,true,-1,true)
			draw_circle(q-Vector2(2,2)*s,2.4*s,flower.lightened(.73),true,-1,true)
	else:
		var petals:=15 if kind=="star" else 10 if kind=="lotus" else 6
		for j in petals:
			var v:=Vector2.RIGHT.rotated(j*TAU/petals)*s
			leaf_at(tip,tip+v*29.,s*(5. if kind=="star" else 7.4),flower,"spoon",false)
		draw_circle(tip,8.*s,RUST,true,-1,true)
	for j in range(5):
		var t:=Vector2((j-2)*7,22+4*sin(j))*s
		stroke([start,start+t*.46+Vector2(4*s,0),start+t],Color("956638"),1.41)

func compass(center: Vector2) -> void:
	var yaw: float=demo.yaw
	draw_circle(center,48,PAN,true,-1,true)
	draw_arc(center,43,-PI,PI,60,HONEY,1,true)
	for i in 24:
		var a:=i*TAU/24.+yaw
		var v:=Vector2.UP.rotated(a)
		draw_line(center+v*37.,center+v*(28. if i%6==0 else 33.),MINT if i%6==0 else DIM,1.55,true)
	text(center+Vector2.UP.rotated(yaw)*25.+Vector2(-7,6),"北",15,HONEY)
	var v:=Vector2.UP
	draw_colored_polygon(PackedVector2Array([center+v*13.,center+Vector2(7,9),center,center+Vector2(-7,9)]),PAPER)
	var q: Vector3=demo.waymark()-demo.p
	if q.length()>.1:
		jewel(center+Vector2(q.x,q.z).normalized().rotated(yaw)*42.,6,HONEY)

func draw_world() -> void:
	var farm=demo.zone.garden
	var pos: Vector3=demo.p-Ground.ORIGIN
	var site: Dictionary=demo.near
	var here: String=demo.place_name()
	var compact:=touches or get_window().size.x<=960
	var intro: bool=demo.pivot_empty and pos.length()<6. and stamp<9. and not demo.travel.travelling
	compass(Vector2(90,83))
	panel(Rect2(145,42,286 if compact else 238,94 if compact else 79),PAN,Color(.7,.7,.5,.4),12)
	text(Vector2(164,81 if compact else 75),here,31 if compact else 26,PAPER,250 if compact else 205,0,true)
	text(Vector2(165,118 if compact else 102),("暮色" if demo.night>.4 else "露光")+"　地下 %d 米"%roundi(228-pos.y),23 if compact else 16,MINT,253 if compact else 207)
	var chosen: int=farm.state.held.get("herb",farm.state.selected)
	var pouch:=965. if compact else 1054.
	panel(Rect2(pouch,38,1389.-pouch,99 if compact else 83))
	leaf_at(Vector2(pouch+18,93),Vector2(pouch+47,57),10.,MINT,"spoon",false)
	text(Vector2(pouch+58,80 if compact else 71),farm.label(chosen),29 if compact else 22,PAPER,132)
	text(Vector2(1194 if compact else 1233,80 if compact else 71),"背篓 %02d / %d"%[farm.total(),farm.CAP],24 if compact else 17,HONEY,183 if compact else 140)
	if farm.state.held.is_empty():
		text(Vector2(pouch+21,118 if compact else 102),"种 %d　苗 %d　叶 %d　茶 %d"%[farm.sum_of("seeds"),farm.sum_of("cuts"),farm.sum_of("leaf"),farm.sum_of("tea")],23 if compact else 17,MINT,1349.-pouch)
	else:text(Vector2(pouch+21,118 if compact else 102),"手中有根团　·　走近空畦移栽",23 if compact else 17,HONEY,1349.-pouch)
	if demo.travel.travelling or guidance:
		var meters:=roundi(demo.p.distance_to(demo.target_point()))
		var label: String=demo.target_name()
		var x:=50.
		var w:=439 if compact else 376
		last_instruction=Rect2(x,151,w,(109 if compact else 91)+(35 if intro else 0))
		panel(last_instruction,Color(.048,.13,.128,.88),Color(.7,.62,.4,.47),12)
		jewel(Vector2(x+22,184),7,HONEY)
		text(Vector2(x+39,193),label,26 if compact else 20,HONEY,w-54)
		var cue:="点「循灯」" if touches else "十字上  循灯" if controller else "G  循灯同行"
		text(Vector2(x+20,232 if compact else 221),("随时移动可停下" if demo.travel.travelling else cue)+("　约 %d 米"%meters),23 if compact else 17,PAPER,w-35)
		if intro:
			var hint:="左侧行走，右侧拖动转身" if touches else "左摇杆行走，右摇杆转身" if controller else "WASD 走近草叶，拖动转身"
			text(Vector2(x+20,270 if compact else 252),hint,23 if compact else 17,MINT,w-35)
	if site:
		var desc: Array=farm.describe(site)
		var spot:=Ground.vec(site.p)+Ground.ORIGIN+Vector3.UP*(1.65 if site.kind in ["stock","wild","plot"] else 1.92)
		if not demo.camera.is_position_behind(spot):
			var cursor:=local_pt(demo.camera.unproject_position(spot))
			if Rect2(128,105,1184,562).has_point(cursor):
				cursor.y+=3.*sin(stamp*2.74)
				draw_circle(cursor,11.,NIGHT,true,-1,true)
				jewel(cursor,7.,HONEY)
		var rect:=Rect2(370,682,700,134) if not touches else (Rect2(319,554,804,296) if site.kind=="plot" else Rect2(319,651,804,199))
		panel(rect,Color(.037,.12,.115,.94),Color(.88,.73,.41,.85),18)
		var p:=rect.position
		jewel(p+Vector2(26,30),6,HONEY)
		text(p+Vector2(44,39),desc[0],28 if touches else 24,HONEY,709 if touches else 615,0,true)
		text(p+Vector2(24,72),desc[4],23 if touches else 18,MINT,753 if touches else 651)
		var actions:=[["primary","E",desc[1]],["secondary","Q",desc[2]],["tertiary","R",desc[3]]]
		if site.kind=="plot":actions.append_array([["soil","F","配土"],["lift","T","托根"],["border","B","搭篱"]])
		var pad_keys:={"primary":"南","secondary":"西","tertiary":"北","soil":"左肩","lift":"右肩","border":"右"}
		var xx:=p.x+23
		var k:=0
		for a in actions:
			if a[2]=="":continue
			var key: String=pad_keys[a[0]] if controller else a[1]
			var label: String=("" if touches else key+"  ")+a[2]
			last_actions.append(label)
			var w:=minf(99. if site.kind=="plot" else 201.,regular.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+(22 if site.kind=="plot" else 35))
			if touches:
				button(Rect2(p.x+20+259*(k%3),p.y+89+101*floori(k/3.),245,89),a[0],label,a[0]=="primary",28)
			else:button(Rect2(xx,p.y+83,w,39),a[0],label,a[0]=="primary",18)
			k+=1
			xx+=w+11
	if touches:
		var base:=pad_origin if pad_origin.x>=0. else Vector2(152,714)
		draw_circle(base,84,Color(.06,.15,.13,.56),true,-1,true)
		draw_arc(base,85,0,TAU,48,HONEY,1.7,true)
		draw_circle(base+pad_delta*61.,33,Color(.94,.89,.71,.63),true,-1,true)
		for j in range(4):
			button(Rect2(1175+(j%2)*111,660+floori(j/2.)*99,102,90),["book","fast","guide","cycle"][j],["手札","快行","循灯","换种"][j],false,26)
	else:
		panel(Rect2(396,842,648,37),Color(.03,.11,.12,.79),Color(.78,.65,.34,.22),13)
		var shortcuts:="开始  手札　选择  山图　十字下  换种　十字上  循灯　十字左  存档" if controller else "Tab  手札      M  山图      C  换种      G  循灯      H  操作      F5  存档"
		text(Vector2(396,868),shortcuts,16,PAPER,648,HORIZONTAL_ALIGNMENT_CENTER)

func draw_notice() -> void:
	if elapsed>=duration or not notice or summary:return
	var pt:=27 if touches or get_window().size.x<=960 else 20
	var y:=maxf(252.,last_instruction.end.y+16.)+18.*exp(-elapsed*13.)*cos(elapsed*22.)
	var span:=regular.get_string_size(notice,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x
	var width:=clampf(span+59.,360.,841.)
	var lines:=2 if span>width-47. else 1
	last_notice=Rect2(720.-width*.5,y,width,39+lines*(pt+9))
	panel(last_notice,Color(.054,.149,.13,.97) if good else Color(.38,.137,.097,.97),HONEY,13)
	para(Vector2(745.-width*.5,y+pt+19),notice,width-44.,pt,PAPER,lines)

func show_tab(i: int) -> void:
	open=true
	tab=posmod(i,TABS.size())
	row=demo.zone.garden.state.selected if tab==0 else 0
	demo.clear_controls()
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	reset_targets()

func row_count() -> int:
	if tab==3:return [5,6,16][map_mode]
	return [12,8,12,5,6][tab]

func set_map(i: int) -> void:
	map_mode=posmod(i,3)
	row=0
	reset_targets()

func column(items: Array) -> void:
	var h:=minf(56.,515./maxi(1,items.size()))
	for i in items.size():
		var r:=Rect2(167,239+i*h,324,h-3.)
		if row==i:
			panel(r,Color("30574b"),Color(.6,.58,.34,.43),7)
			jewel(r.position+Vector2(15,h*.48),5,HONEY)
		text(r.position+Vector2(29,h*.5+5.),"%02d　%s"%[i+1,items[i]],19,PAPER if row==i else INK,282)
		hitboxes.append([r,"row_"+str(i)])

func draw_flora() -> void:
	var farm=demo.zone.garden
	var labels:=[]
	for i in 12:
		var n: int=farm.state.bag.seeds[i]+farm.state.bag.cuts[i]
		labels.append(farm.label(i)+("　× %d"%n if n>0 else ("　· 已辨" if farm.state.seen[i] else "")))
	column(labels)
	var spec: Dictionary=farm.species[row]
	text(Vector2(566,297),spec.name,37,INK,-1,0,true)
	text(Vector2(566,340),"叶笺  /  %02d   ·   %s"%( [row+1,"已辨" if farm.state.seen[row] else "待访"] ),17,RUST)
	draw_line(Vector2(566,365),Vector2(945,365),Color("b5ad87"),1.5,true)
	para(Vector2(567,406),spec.hint,361,21,INK,3)
	text(Vector2(565,494),"喜阴 %d%%      喜水 %d%%"%[roundi(100*spec.shade),roundi(100*spec.moist)],19,DIM)
	text(Vector2(565,533),"适土  "+farm.SOILS[spec.soil]+"      采过 %d 回"%farm.state.harvests[row],19,DIM)
	illustration(Vector2(1090,393),row,1.10)
	text(Vector2(932,566),"种 %d　苗 %d　叶 %d　茶 %d"%[farm.state.bag.seeds[row],farm.state.bag.cuts[row],farm.state.bag.leaf[row],farm.state.bag.tea[row]],16,DIM,309,HORIZONTAL_ALIGNMENT_CENTER)
	if farm.state.brewed[row]:
		text(Vector2(567,605),farm.AROMAS[row]+"香　·　煎过 %d 盏　留席 %d 盏"%[farm.state.brewed[row],farm.state.shared[row]],18,RUST,630)
		para(Vector2(567,645),"「"+spec.voice+"」",650,22,INK,1)
	else:para(Vector2(567,622),"把收好的叶带去茶灶，听听它的茶语。",650,22,INK,2)
	button(Rect2(560,681,148,56),"select_seed","选作种子",true)
	button(Rect2(723,681,148,56),"select_cut","选作分苗")
	button(Rect2(886,681,165,56),"find_herb","圃内找母株")
	button(Rect2(1066,681,163,56),"find_wild","去野外辨叶")

func draw_beds() -> void:
	var farm=demo.zone.garden
	var names:=[]
	for p in farm.state.plots:
		names.append(farm.label(p.herb)+("　%03d%%"%roundi(p.age*100.) if p.herb!=-1 and not p.dry else ""))
	column(names)
	var p: Dictionary=farm.state.plots[row]
	text(Vector2(553,303),"第%s畦   %s"%["一二三四五六七八"[row],farm.label(p.herb)],32,INK,-1,0,true)
	text(Vector2(555,349),farm.SOILS[p.soil]+"  /  "+farm.SHADES[p.shade]+"  /  "+farm.BORDERS[p.border]+"   ·   "+("有花粉往来" if p.cross else "静候邻花"),19,RUST)
	var props:=[["水分",p.moist],["阴帘",p.shade*.5],["长势",p.age]]
	for i in 3:
		var v: float=props[i][1]
		var y:=403+i*57
		text(Vector2(555,y),props[i][0],18,DIM)
		draw_line(Vector2(625,y-6),Vector2(901,y-6),Color("ccc3a8"),11,true)
		if v>0.:draw_line(Vector2(625,y-6),Vector2(625+276.*v,y-6),[Color("478985"),INK,RUST][i],11,true)
		text(Vector2(917,y),"%d%%"%roundi(v*100),18,INK)
	if p.herb>=0:illustration(Vector2(1119,451),p.herb,.87)
	var line:="空畦可自由播种或移栽。相邻两畦种不同的草，花粉也会来往。"
	if p.herb>=0:
		line="已经摘过 %d 回。%s"%[p.cycles,"干叶回填可以留种。" if p.dry else "照现在的水和光，预计收 %d 枚。"%farm.estimate(p)]
	para(Vector2(555,593),line,650,20,DIM)
	button(Rect2(554,679,209,56),"find_bed","走到这畦",true)
	text(Vector2(778,714),"托根可移栽，原来的长势会保留。",17,DIM)

func draw_stories() -> void:
	var farm=demo.zone.garden
	var labels:=[]
	for i in 12:
		labels.append(demo.zone.geometry.stories[i][0]+("　已读" if farm.state.stories[i] else ""))
	column(labels)
	var tale: Array=demo.zone.geometry.stories[row]
	text(Vector2(555,296),tale[0],34,INK,-1,0,true)
	var unlocked: bool=farm.state.stories[row]>0
	var where: String="迎香坪" if row<4 else demo.zone.geometry.pads[["W1","W2","E1","E2","N1","N2","S1","S2"][row-4]][2]
	text(Vector2(555,339),where+"  ·  "+("已摘录" if unlocked else "尚未走到"),18,RUST)
	button(Rect2(1021,266,187,56),"find_story","循灯去看看",true)
	para(Vector2(557,399),tale[1] if unlocked else "在"+where+"找一件旧物，靠近细看。",605,23,INK,4)
	draw_line(Vector2(554,507),Vector2(1218,507),DIM,1.,true)
	text(Vector2(552,553),"近期手记",23,INK,-1,0,true)
	for i in mini(4,farm.state.journal.size()):
		text(Vector2(558,596+i*36),farm.state.journal[i],17,DIM,633)

func draw_map() -> void:
	var c:=Vector2(499,491)
	var xform:=5.51 if map_mode==1 else .122
	panel(Rect2(161,216,676,557),Color("dce0bf"),Color("c1b584"),12)
	var grid_col:=Color(.45,.57,.4,.128)
	for j in range(6):
		draw_arc(c,50.+j*43.,0.,TAU,96,grid_col,1.26,true)
	text(Vector2(174,245),"北",17,DIM)
	if map_mode!=1:
		for path in demo.zone.geometry.paths:
			var pts:=PackedVector2Array()
			for q in path.line:pts.append(c+Vector2(q[0],q[2])*xform)
			draw_polyline(pts,Color("628571") if path.b.length()==2 else RUST,3.2,true)
		for key in demo.zone.geometry.pads:
			var t: Array=demo.zone.geometry.pads[key]
			var position2:=c+Vector2(t[0][0],t[0][2])*xform
			draw_circle(position2,5.4,INK,true,-1,true)
			var align:=Vector2(7,-9) if key not in ["N1","S2","W1"] else Vector2(-65,18)
			if map_mode==0 or key=="A":text(position2+align,t[2],15,INK)
		for i in 4:
			var def: Array=demo.zone.geometry.seams["WENS"[i]].p
			var pt:=c+Vector2(def[0],def[2])*xform
			jewel(pt,9,RUST)
			text(pt+Vector2(-6,23 if i!=3 else -16),"西东北南"[i],17,RUST)
		if map_mode==2:
			for j in 16:
				var stop: Dictionary=demo.travel.stops[j]
				var pt:=c+Vector2(stop.p[0],stop.p[2])*xform
				draw_circle(pt,15. if row==j else 11.,RUST if row==j else INK,true,-1,true)
				text(pt+Vector2(-15,5),str(j+1),14,PAPER,30,HORIZONTAL_ALIGNMENT_CENTER)
				hitboxes.append([Rect2(pt-Vector2(14,14),Vector2(28,28)),"row_"+str(j)])
	else:
		for direction in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
			draw_line(c+direction*22,c+direction*224,Color("c0bf93"),8,true)
		var gallery:=PackedVector2Array()
		for xyz in demo.travel.gallery:
			var q: Vector3=xyz-Ground.ORIGIN
			gallery.append(c+Vector2(q.x,q.z)*xform)
		draw_polyline(gallery,Color("ae855a"),6.,true)
		for i in demo.zone.geometry.rooms.size():
			var room: Dictionary=demo.zone.geometry.rooms[i]
			var pt:=c+Vector2(room.center[0],room.center[2])*xform
			var box:=Vector2(room.width,room.depth)*xform
			if absf(sin(room.rot))>.7:box=Vector2(box.y,box.x)
			var rect:=Rect2(pt-box*.5,box)
			panel(rect,Color("edd093") if row==i else Color("e4e5c8"),RUST if row==i else DIM,6)
			jewel(pt+Vector2(0,-10),6,RUST)
			text(pt+Vector2(-51,16),room.name,16,INK,102,HORIZONTAL_ALIGNMENT_CENTER)
			hitboxes.append([rect,"room_"+str(i)])
		for site in demo.zone.geometry.sites:
			var v:=Vector2(site.p[0],site.p[2])
			if v.length()>54 or site.kind not in ["stock","plot","return","share","brew"]:continue
			draw_circle(c+v*xform,4.,RUST if site.kind!="stock" else DIM,true,-1,true)
		text(c+Vector2(-68,-6),"母株",15,DIM)
		text(c+Vector2(19,-115),"八畦",15,DIM)
		text(c+Vector2(-22,76),"归程门",15,RUST)
	var offset: Vector3=demo.p-Ground.ORIGIN
	var here:=c+Vector2(offset.x,offset.z)*xform
	if Rect2(165,222,655,537).has_point(here):
		draw_circle(here,9,PAPER,true,-1,true)
		jewel(here,8,RUST)
		draw_line(here,here+Vector2.UP.rotated(-demo.yaw)*17,RUST,3.,true)
	button(Rect2(180,702,144,53),"map_zoom","看全区" if map_mode==1 else "看迎香坪",map_mode==1,17)
	button(Rect2(333,702,144,53),"map_stops","看全区" if map_mode==2 else "看路歇",map_mode==2,17)
	text(Vector2(873,272),["山口循灯","迎香坪六处","沿途路歇"][map_mode],28,INK,-1,0,true)
	text(Vector2(874,311),"R  换图　沿路行走，随时可停。",17,DIM)
	if map_mode==1:
		for i in 6:
			var room: Dictionary=demo.zone.geometry.rooms[i]
			var title: String=demo.site(room.action).title
			button(Rect2(874,337+i*59,323,48),"room_"+str(i),room.name+"　·　"+title,row==i,18)
		text(Vector2(874,735),"沿两翼展坡，登廊可进悬柜种阁。",17,DIM)
		return
	if map_mode==2:
		var start:=floori(row/4.)*4
		for i in 4:
			var index:=start+i
			var s: Dictionary=demo.travel.stops[index]
			button(Rect2(867,338+i*61,364,50),"stop_"+str(index),"%02d　%s"%[index+1,s.title],row==index,17)
		button(Rect2(868,599,108,49),"page_up","上一列",false,16)
		button(Rect2(1111,599,117,49),"page_down","下一列",false,16)
		text(Vector2(978,631),"%d / 4"%(1+floori(row/4.)),19,INK,131,HORIZONTAL_ALIGNMENT_CENTER)
		para(Vector2(871,697),demo.travel.stops[row].tip,354,17,DIM,2)
		text(Vector2(872,741),"点图上编号查看，点地名出发。",16,DIM)
		return
	for i in 4:
		var key: String="WENS"[i]
		var gate: String=demo.zone.geometry.seams[key].id
		var start:=Vector2(874,337+i*63)
		button(Rect2(start,Vector2(185,49)),"route_"+key,NAMES[i],row==i,18)
		text(start+Vector2(202,30),gate+("  ✓" if gate in demo.zone.garden.state.walked else ""),16,DIM)
	button(Rect2(874,601,311,56),"route_A","循灯回迎香坪",row==4)
	text(Vector2(874,701),"中央铜轮下可通行，上层另有悬阁。",17,DIM)
	text(Vector2(874,736),"东西两侧的展坡通往阁内。",17,DIM)

func draw_help() -> void:
	var farm=demo.zone.garden
	var rows:=[
		["走动","W A S D　快行 Shift　拖动转身　滚轮拉近"],
		["动手","E 主动作　Q 分株或调帘　R 辨叶或浇水"],
		["栽培","F 换土　T 托根移栽　B 搭篱　C 换种"],
		["循灯","G 循灯或停止　M 山路图　Tab 记录册"],
		["昼夜","N 露光或暮色　L 细节　V 静音　F5 保存"],
		["手柄","双摇杆移动转身　南键动手　西键分株"],
		["手柄","北键浇水　肩键翻页或配土、托根　东键返回"]]
	if controller:
		rows=[["走动","左摇杆行走　右摇杆转身　右扳机快行"],
			["动手","南键主动作　西键分株或调帘　北键辨叶或浇水"],
			["栽培","左肩配土　右肩托根　十字右搭篱　十字下换种"],
			["循灯","十字上引路或停止　十字左存档"],
			["手札","开始键打开手札　选择键打开山图　东键合上"],
			["辨叶","百草笺按下右摇杆找圃内母株　北键访野外"],
			["山图","北键切图　十字上下选地点　南键出发"]]
	for i in rows.size():
		var p:=Vector2(182,271+i*58)
		text(p,rows[i][0],18,RUST)
		text(p+Vector2(87,0),rows[i][1],18,INK,629)
	text(Vector2(182,702),"背篓 %d / %d　木屉 %d 件　共席 %d 盏"%[farm.total(),farm.CAP,farm.total(farm.state.chest),farm.sum_of("shared")],20,DIM)
	text(Vector2(182,742),"十二味与暖胃茶均为虚构风物。",17,DIM)
	var controls:=[["night","切到露光" if demo.night>.4 else "切到暮色"],
		["low","精细布景" if demo.low else "轻量布景"],["mute","开声" if demo.audio.muted else "静音"],
		["tips","隐藏邀请" if guidance else "显示邀请"],["save","记下行程"],["home","循灯回席"]]
	for i in controls.size():
		button(Rect2(924,237+i*82,264,59),controls[i][0],controls[i][1],i==row)

func draw_book() -> void:
	if touches or get_window().size.x<=960:
		pocket.draw(self)
		return
	draw_rect(Rect2(-1560,-1020,4600,3000),Color(.013,.041,.046,.56))
	panel(Rect2(101,68,1238,768),NIGHT,Color("cbad68"),21)
	panel(Rect2(131,181,1178,620),PAPER,Color("886939"),13)
	text(Vector2(151,138),"盘根手札",33,HONEY,-1,0,true)
	for i in TABS.size():button(Rect2(314+i*165,95,155,58),"tab_"+str(i),TABS[i],i==tab,19)
	button(Rect2(1195,95,111,58),"exit_book","合上",false,19)
	if tab<3:draw_line(Vector2(519,224),Vector2(519,758),Color("c7bb8d"),1.42,true)
	match tab:
		0:draw_flora()
		1:draw_beds()
		2:draw_stories()
		3:draw_map()
		4:draw_help()

func draw_end() -> void:
	draw_rect(Rect2(-1560,-1020,4600,3000),Color(.01,.04,.046,.53))
	panel(Rect2(349,192,742,510),PAN,HONEY,24)
	var farm=demo.zone.garden
	text(Vector2(350,289),"一席留香",47,HONEY,740,HORIZONTAL_ALIGNMENT_CENTER,true)
	text(Vector2(350,343),"本地行程已记下",21,MINT,740,HORIZONTAL_ALIGNMENT_CENTER)
	text(Vector2(350,428),"辨过 %d 味     采过 %d 回     煎成 %d 盏     留席 %d 盏"%[farm.sum_of("seen"),farm.sum_of("harvests"),farm.sum_of("brewed"),farm.sum_of("shared")],22,PAPER,740,HORIZONTAL_ALIGNMENT_CENTER)
	text(Vector2(350,493),"归程门的灯会等你。",23,MINT,740,HORIZONTAL_ALIGNMENT_CENTER,true)
	var compact:=touches or get_window().size.x<=960
	button(Rect2(444,557,247,92 if compact else 63),"continue","再走一程",false,27 if compact else 19)
	button(Rect2(746,557,247,92 if compact else 63),"quit","结束本地旅程",true,27 if compact else 19)

func _draw() -> void:
	if not demo or not demo.ready_to_play:return
	var screen:=get_viewport_rect().size
	factor=minf(screen.x/1440.,screen.y/900.)
	off=(screen-Vector2(1440,900)*factor)*.5
	draw_set_transform(off,0,Vector2.ONE*factor)
	hitboxes.clear()
	last_actions.clear()
	last_notice=Rect2()
	last_instruction=Rect2()
	if summary:draw_end()
	elif open:draw_book()
	else:draw_world()
	if not open or notice.begins_with("手札") or not good:draw_notice()
