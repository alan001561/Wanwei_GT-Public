extends RefCounted
## 横屏手札。触屏用分页和大字，正文、按钮和翻页仍由同一个 HUD 做命中反算。
const G:=preload("res://districts/glass_deep/27_rootvault/logic/27_ground.gd")
const NIGHT:=Color("102b2c")
const INK:=Color("183638")
const DIM:=Color("446457")
const PAPER:=Color("f2e9cd")
const GOLD:=Color("f4c172")
const RUST:=Color("a44b2e")
const JADE:=Color("30574b")
var ui
var demo
var farm

func write(p: Vector2,s: String,pt: int=28,ink: Color=INK,w: float=-1.) -> void:
	ui.text(p,s,pt,ink,w)

func key(x: int,y: int,w: int,cmd: String,title: String,on: bool=false,pt: int=28) -> void:
	ui.button(Rect2(x,y,w,92),cmd,title,on,pt)

func column() -> void:
	var count: int=ui.row_count()
	var per:=4 if count==8 else 6
	var first:=floori(ui.row/float(per))*per
	var stride:=141 if per==4 else 94
	for n in per:
		var i:=first+n
		var label: String
		var suffix: String=""
		if ui.tab==0:
			label=farm.label(i)
			var z: int=farm.state.bag.seeds[i]+farm.state.bag.cuts[i]
			suffix="×"+str(z) if z>0 else ("已辨" if farm.state.seen[i] else "")
		elif ui.tab==1:
			var bed: Dictionary=farm.state.plots[i]
			label=farm.label(bed.herb)
			if bed.herb>=0:suffix="干叶" if bed.dry else "%d%%"%roundi(bed.age*100.)
		else:
			label=demo.zone.geometry.stories[i][0]
			suffix="已读" if farm.state.stories[i] else ""
		var rect:=Rect2(68,165+n*stride,341,stride-5)
		var y:=rect.position.y+rect.size.y*.5+10.
		if ui.row==i:ui.panel(rect,JADE,GOLD,12)
		var ink:=PAPER if ui.row==i else INK
		write(Vector2(86,y),"%02d"%[i+1],25,GOLD if ui.row==i else RUST)
		write(Vector2(147,y),label,29,ink,172)
		write(Vector2(312,y),suffix,23,ink,94)
		ui.hitboxes.append([rect,"row_"+str(i)])
	key(68,739,164,"column_prev","前一页",false,26)
	key(245,739,164,"column_next","后一页",false,26)
	ui.draw_line(Vector2(432,174),Vector2(432,826),Color("c1ba95"),2.,true)

func herbs() -> void:
	var k: int=ui.row
	var spec: Dictionary=farm.species[k]
	ui.text(Vector2(465,234),spec.name,48,INK,500,0,true)
	write(Vector2(467,288),"百草笺　%02d / 12　·　%s"%[k+1,"已辨" if farm.state.seen[k] else "待访"],26,RUST)
	ui.para(Vector2(466,360),spec.hint,557,32,INK,3)
	write(Vector2(467,471),"喜阴 %d%%　喜水 %d%%　适合%s"%[roundi(spec.shade*100.),roundi(spec.moist*100.),farm.SOILS[spec.soil]],28,DIM)
	write(Vector2(467,534),"种 %d　苗 %d　叶 %d　茶 %d"%[farm.state.bag.seeds[k],farm.state.bag.cuts[k],farm.state.bag.leaf[k],farm.state.bag.tea[k]],28,DIM)
	ui.illustration(Vector2(1185,371),k,1.38)
	if farm.state.brewed[k]:
		write(Vector2(467,605),farm.AROMAS[k]+"香　·　煎过 %d 盏　留席 %d 盏"%[farm.state.brewed[k],farm.state.shared[k]],27,RUST)
		ui.para(Vector2(467,660),"「"+spec.voice+"」",891,30,INK,2)
	else:
		ui.para(Vector2(467,617),"把收好的叶带去茶灶，听听它的茶语。",877,29,INK,2)
	key(460,733,212,"select_seed","选作种子",true)
	key(687,733,211,"select_cut","选作分苗")
	key(913,733,219,"find_herb","圃内找母株")
	key(1147,733,218,"find_wild","去野外辨叶")

func beds() -> void:
	var k: int=ui.row
	var bed: Dictionary=farm.state.plots[k]
	ui.text(Vector2(464,235),"第%s畦　%s"%["一二三四五六七八"[k],farm.label(bed.herb)],42,INK,835,0,true)
	write(Vector2(467,288),farm.SOILS[bed.soil]+"　·　"+farm.SHADES[bed.shade]+"　·　"+farm.BORDERS[bed.border],27,RUST)
	var marks:=[["水分",bed.moist],["阴帘",bed.shade*.5],["长势",bed.age]]
	for i in 3:
		var y:=367+i*76
		var v: float=marks[i][1]
		write(Vector2(467,y),marks[i][0])
		ui.draw_line(Vector2(569,y-10),Vector2(889,y-10),Color("ccc3a8"),15.,true)
		if v>0.:ui.draw_line(Vector2(569,y-10),Vector2(569+320.*v,y-10),[Color("478985"),INK,RUST][i],15.,true)
		write(Vector2(911,y),"%d%%"%roundi(100.*v))
	if bed.herb>=0:ui.illustration(Vector2(1186,383),bed.herb,1.17)
	var text:="空畦可播种或移栽。邻畦种另一味，花粉也会往来。"
	if bed.herb>=0:
		text="已摘 %d 回。"%bed.cycles
		if bed.dry:text+="翻回干叶，收下一粒种子。"
		else:text+=("花粉往来，" if bed.cross else "照现在的水和光，")+"预计收 %d 枚。"%farm.estimate(bed)
	ui.para(Vector2(467,614),text,869,29,INK,2)
	key(461,733,276,"find_bed","走到这畦",true,30)
	write(Vector2(773,790),"带根团移栽，长势会保留。",27,DIM)

func stories() -> void:
	var k: int=ui.row
	var tale: Array=demo.zone.geometry.stories[k]
	var place: String="迎香坪" if k<4 else demo.zone.geometry.pads[demo.travel.FORKS[k-4]][2]
	var read: bool=farm.state.stories[k]>0
	ui.text(Vector2(465,237),tale[0],44,INK,542,0,true)
	key(1089,185,269,"find_story","循灯去看看",true)
	write(Vector2(467,291),place+"　·　"+("已摘录" if read else "尚未走到"),27,RUST)
	ui.para(Vector2(467,367),tale[1] if read else "在"+place+"找一件旧物，靠近细看。",842,31,INK,4)
	ui.draw_line(Vector2(468,526),Vector2(1351,526),Color("b9af85"),2.,true)
	write(Vector2(467,583),"近期手记",32,RUST)
	for i in mini(3,farm.state.journal.size()):
		ui.para(Vector2(467,644+i*68),farm.state.journal[i],875,24,INK,2)

func chart() -> void:
	var center:=Vector2(432,544)
	var zoom:=4.94 if ui.map_mode==1 else .128
	ui.panel(Rect2(67,275,732,555),Color("dce0bf"),Color("c1b584"),12)
	for i in 4:ui.draw_arc(center,76.+i*58.,0.,TAU,96,Color(.34,.5,.39,.2),2.,true)
	write(Vector2(84,313),"北",25,DIM)
	key(66,164,230,"map_world","全区",ui.map_mode==0)
	key(314,164,230,"map_zoom","迎香坪",ui.map_mode==1)
	key(562,164,235,"map_stops","沿途路歇",ui.map_mode==2)
	for route in demo.zone.geometry.paths:
		if ui.map_mode==1 and route.a!="UW":continue
		var points:=PackedVector2Array()
		for v in route.line:points.append(center+Vector2(v[0],v[2])*zoom)
		ui.draw_polyline(points,RUST if route.b.length()==1 else DIM,4.,true)
	if ui.map_mode==1:
		for i in 6:
			var room: Dictionary=demo.zone.geometry.rooms[i]
			var p:=center+Vector2(room.center[0],room.center[2])*zoom
			ui.jewel(p,14.,RUST if ui.row==i else INK)
			ui.text(p+Vector2(-74,37),room.name,23,INK,148,HORIZONTAL_ALIGNMENT_CENTER)
			key(839,165+i*112,520,"room_"+str(i),room.name+"　·　"+demo.site(room.action).title,ui.row==i)
		write(Vector2(245,787),"沿东西展坡登阁，北径从阁下穿过。",24,DIM)
	elif ui.map_mode==2:
		for j in 16:
			var s: Dictionary=demo.travel.stops[j]
			var p:=center+Vector2(s.p[0],s.p[2])*zoom
			ui.draw_circle(p,19. if ui.row==j else 14.,RUST if ui.row==j else INK,true,-1,true)
			ui.text(p+Vector2(-24,8),str(j+1),21,PAPER,48,HORIZONTAL_ALIGNMENT_CENTER)
		var top:=floori(ui.row/4.)*4
		for j in 4:
			var i:=top+j
			key(835,165+j*104,528,"stop_"+str(i),"%02d　%s"%[i+1,demo.travel.stops[i].title],i==ui.row,25)
		key(835,597,178,"page_up","上一列",false,26)
		key(1181,597,182,"page_down","下一列",false,26)
		write(Vector2(1067,652),"%d / 4"%int(1+top/4.),26)
		ui.para(Vector2(841,754),demo.travel.stops[ui.row].tip,512,26,DIM,2)
	else:
		for i in 4:
			var k: String="WENS"[i]
			var mouth: Dictionary=demo.zone.geometry.seams[k]
			var p:=center+Vector2(mouth.p[0],mouth.p[2])*zoom
			ui.jewel(p,11.,RUST)
			var delta: Vector2=[Vector2(-42,8),Vector2(17,8),Vector2(-46,17),Vector2(19,3)][i]
			write(p+delta,"西东北南"[i],25,RUST)
			var seen: bool=mouth.id in farm.state.walked
			key(835,165+i*110,527,"route_"+k,ui.NAMES[i]+("　到访过" if seen else ""),i==ui.row)
		key(835,610,527,"route_A","循灯回迎香坪",ui.row==4)
		write(Vector2(846,775),"可在中途移动接管，随时掉头。",26,DIM)
		var pts: Array=[["W1","西苔",Vector2(-86,14)],["E1","铃泉",Vector2(13,0)],["N1","根桥",Vector2(-45,-17)],["S1","风籽",Vector2(-51,29)]]
		for row in pts:
			var v: Array=demo.zone.geometry.pads[row[0]][0]
			write(center+Vector2(v[0],v[2])*zoom+Vector2(row[2]),row[1],23,DIM)
	var delta: Vector3=demo.p-G.ORIGIN
	var spot:=center+Vector2(delta.x,delta.z)*zoom
	if Rect2(79,292,709,530).has_point(spot):
		ui.draw_circle(spot,13.,PAPER,true,-1,true)
		ui.jewel(spot,11.,RUST)
		ui.draw_line(spot,spot+Vector2.UP.rotated(-demo.yaw)*27.,RUST,4.,true)

func settings() -> void:
	var help:=[["行走","左手按住拖动，右手拖动转身。"],["采种","靠近母株采种，也可以分株。"],
		["种植","靠近空畦，选土、落种、调帘和引泉。"],["移栽","托起带土的根，换到另一块空畦。"],
		["煎茶","把采下的叶带到小灶或茶房。"],["归席","带茶回空席，也可直接到归程门存退。"]]
	for i in 6:
		write(Vector2(90,232+i*82),help[i][0],30,RUST)
		write(Vector2(208,232+i*82),help[i][1],28,INK,716)
	write(Vector2(90,736),"背篓 %d / %d　　木屉 %d 件　　共席 %d 盏"%[farm.total(),farm.CAP,farm.total(farm.state.chest),farm.sum_of("shared")],27,DIM)
	write(Vector2(90,794),"十二味与暖胃茶均为虚构风物。",24,DIM)
	var settings_list:=[["night","切到露光" if demo.night>.4 else "切到暮色"],
		["low","精细布景" if demo.low else "轻量布景"],["mute","开声" if demo.audio.muted else "静音"],
		["tips","隐藏邀请" if ui.guidance else "显示邀请"],["save","记下行程"],["home","循灯回席"]]
	for i in 6:key(949,166+i*110,401,settings_list[i][0],settings_list[i][1],i==ui.row)

func draw(page) -> void:
	ui=page
	demo=page.demo
	farm=demo.zone.garden
	ui.draw_rect(Rect2(-1560,-1020,4600,3000),Color(.013,.041,.046,.59))
	ui.panel(Rect2(20,18,1400,864),NIGHT,Color("cbad68"),21)
	ui.panel(Rect2(45,144,1350,711),PAPER,Color("886939"),14)
	for j in 5:key(45+j*234,36,220,"tab_"+str(j),ui.TABS[j],j==ui.tab,28)
	key(1215,36,178,"exit_book","合上")
	if ui.tab<=2:column()
	match ui.tab:
		0:herbs()
		1:beds()
		2:stories()
		3:chart()
		4:settings()
