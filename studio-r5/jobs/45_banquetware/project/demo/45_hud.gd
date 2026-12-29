extends Control
## 只画本院的引导和交互提示。中央保留取食、持碗和视线空间。

const PAPER := Color("fff2d5")
const LIGHT := Color("ffcd79")
const INK := Color("152e30")
const TEA := Color("8b361f")
const JADE := Color("1d5151")
var face := SystemFont.new()
var title := ""
var objective := ""
var verb := ""
var footer := ""
var note := ""
var target := Vector2.ZERO
var at_target := false
var inspect := false
var finished := false
var touch := false
var pad := false
var help := false
var contrast:=false
var pref_index:=0
var mixer
var brief := false
var bearing := 0.
var button_offset := Vector2.ZERO
var fade := 0.
var pulse := 0.
var hidden_for_proof := false
var label_line := ""
var _last_draw := 0.
var map_open:=false
var orientation:=0.
var foot:=Vector3.ZERO
var zoom:=0
var kitchen:=-1
var nav
var compass
var service
var chart: Dictionary
var relief: Array=[]
var hits: Array=[]
var label_bounds: Array=[]
var map_rect: Rect2
var origin: Vector2
var scale_m:=1.
const MAP_INK:=Color("274e4a")
const MAP_TAN:=Color("f1dfb9")
const MAP_LIGHT:=Color("fff4d6")
const MAP_SEA:=Color("8cb5aa")
const MAP_HOT:=Color("a63820")

func setup(layout: Dictionary,route,order):
	chart=layout
	compass=route
	nav=route.nav
	service=order
	for obj in layout.props:
		if obj[0] in ["45_reef","45_strata"] and obj[6] in ["ridge","crag","edge"]:
			relief.append([Vector2(obj[1][0],obj[1][2]),float(obj[3][0]),float(obj[2]),float(obj[3][1])])

func _ready():
	face.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC", "PingFang SC", "SimHei", "Arial"])
	face.allow_system_fallback = true
	face.font_weight = 570
	face.antialiasing = TextServer.FONT_ANTIALIASING_GRAY

func message(text: String, seconds := 3.1):
	note = text
	fade = seconds
	pulse = .28
	queue_redraw()

func control_center(id: String) -> Vector2:
	match id:
		"move": return Vector2(168, size.y-141)
		"act": return size - Vector2(118,132)
		"inspect": return size - Vector2(262,104)
		"more": return Vector2(size.x-77,71)
		"sheet": return size - Vector2(210,246)
		"map": return Vector2(size.x-189,71)
		"menu": return Vector2(size.x-301,71)
	return Vector2.ZERO

func _process(delta: float):
	pulse = maxf(0.,pulse-delta)
	fade = maxf(0.,fade-delta)
	if map_open or help:
		return
	_last_draw += delta
	if _last_draw > .033 or pulse > 0.:
		_last_draw = 0.
		queue_redraw()

func _text(s: String, pos: Vector2, px: int, color := PAPER, centered := false, shadow := true):
	var w := face.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var origin := pos - (Vector2(w*.5,0.) if centered else Vector2.ZERO)
	if contrast and shadow:
		draw_rect(Rect2(origin-Vector2(6,px+3),Vector2(w+12,px+12)),INK)
		shadow=false
	if shadow:
		draw_string_outline(face,origin,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,6,Color(.04,.105,.112,.94))
	draw_string(face,origin,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func _bracket(c: Vector2,r: float,shade: Color):
	draw_arc(c,r,.17,PI-.17,28,shade,2.8,true)
	draw_line(c+Vector2(-r-3,0),c+Vector2(r+3,0),shade,2.55,true)
	for x in [-.43,0,.43]:
		var wave := PackedVector2Array()
		for i in 11:
			wave.append(c+Vector2(x*r+sin(i*.6)*.11*r,-r*(.24+.055*i)))
		draw_polyline(wave,shade,1.76,true)

func _pill(c: Vector2, words: String, wide := false):
	var r := 55. if wide else 44.
	draw_circle(c,r+3,INK)
	draw_circle(c,r,TEA if wide else JADE)
	draw_arc(c,r-4.,0,TAU,56,LIGHT,1.6,true)
	_text(words,c+Vector2(0,8),22,PAPER,true,false)

func sheet_origin()->Vector2:
	return Vector2(size.x-810.,clampf(size.y*.5-243.,102.,158.))

func option_rect(i:int)->Rect2:
	return Rect2(sheet_origin()+Vector2(392,84+71*i),Vector2(344,59))

func option_hit(p:Vector2)->Vector2i:
	for i in 4:
		var b:=option_rect(i)
		if b.has_point(p):
			return Vector2i(i,1 if p.x>=b.get_center().x else -1)
	return Vector2i(-1,0)

func _draw_help():
	var corner:=sheet_origin()
	var bg := Rect2(corner,Vector2(762,484))
	draw_rect(bg,MAP_LIGHT)
	draw_rect(bg.grow(-7.),TEA,false,2.)
	draw_line(corner+Vector2(370,24),corner+Vector2(370,457),JADE,1.65)
	var lines := [
		"瓷宴馆 · 操作",
		"移动  WASD / 左摇杆",
		"转向  按住右键拖动 / 右摇杆",
		"动手  E / A       近看  F / Y",
		"存档  F5            读取  F9",
		"细节  L    昼夜  N    晴雨  G",
		"前推 + H / 右肩 循灯    静音 M",
		"舆图  J / 选择键    换菜  Q / 左肩",
		"院内选菜  1 至 4    读物  R",
		"双灯归处  Home    逆光  V",
		"奔跑  Shift / 按住左摇杆",
		"收起  Tab / B / 轻触右上角"
	]
	for j in lines.size():
		_text(lines[j],corner+Vector2(24,48+j*36),21,TEA if not j else INK,false,false)
	_text("此趟的声音与文字",corner+Vector2(396,48),24,TEA,false,false)
	for j in 4:
		var b:=option_rect(j)
		var active:=j==pref_index
		if active:
			draw_rect(b.grow(4),TEA,false,2.5)
			draw_rect(b,JADE)
		var label:String=["环境","动作","乐句","文字衬底"][j]
		var value:String=("开" if contrast else "关") if j==3 else "%d%%"%roundi(100.*mixer.volume[mixer.LANES[j]])
		var c:=PAPER if active else INK
		_text("−",b.position+Vector2(18,37),25,c,false,false)
		_text("+",b.end-Vector2(35,22),25,c,false,false)
		_text(label,b.position+Vector2(61,37),22,c,false,false)
		_text(value,b.position+Vector2(248,37),22,LIGHT if active else TEA,true,false)
	_text("轻触两侧调整" if touch else "上下选项    左右调整",corner+Vector2(396,406),21,INK,false,false)
	_text("在归处存档后保留设置",corner+Vector2(396,446),20,JADE,false,false)

func map_hit(p:Vector2) -> int:
	# 从开启舆图的第一拍起即可点选；无窗口复测和低刷新率触屏不依赖绘制回调。
	var dy: float=(size.y-167.)/compass.TITLES.size()
	if p.x>=35 and p.x<299 and p.y>=74 and p.y<74.+dy*compass.TITLES.size():
		return floori((p.y-74.)/dy)
	for i in 4:
		var bw:=(size.x-361.)/4.
		if Rect2(323.+i*bw,size.y-78.,bw-13.,51.).has_point(p):
			return [-5,-2,-3,-4][i]
	for item in hits:
		if item[0].has_point(p):
			return item[1]
	return -1

func _map_pt(v:Vector3) -> Vector2:
	return origin+Vector2(v.x,v.z)*scale_m

func _segment(a:Vector2,b:Vector2,c:Color,w:float):
	var delta:=b-a
	var start:=0.
	var end:=1.
	for ax in 2:
		if is_zero_approx(delta[ax]):
			if a[ax]<map_rect.position[ax] or a[ax]>map_rect.end[ax]:
				return
		else:
			var low: float=(map_rect.position[ax]-a[ax])/delta[ax]
			var high: float=(map_rect.end[ax]-a[ax])/delta[ax]
			start=maxf(start,minf(low,high))
			end=minf(end,maxf(low,high))
			if start>end:
				return
	draw_line(a+delta*start,a+delta*end,c,w,true)

func _pin(pos:Vector2,text:String,color:Color,priority:bool,item:=-1):
	if not map_rect.grow(-6.).has_point(pos):
		return
	var radius:=7. if priority else 5.
	draw_circle(pos,radius+2.,MAP_LIGHT)
	draw_circle(pos,radius,color)
	if item>=0:
		hits.append([Rect2(pos-Vector2(13,13),Vector2(26,26)),item])
	var font_px:=22 if priority else 18
	for dir in [Vector2(1,-1),Vector2(-1,-1),Vector2(1,1),Vector2(-1,1),Vector2(1,-2)]:
		var w:=float(font_px)*text.length()+9.
		var offset:=Vector2(12. if dir.x>0 else -w-12.,-32.*absf(dir.y) if dir.y<0 else 6.)
		var box:=Rect2(pos+offset,Vector2(w,28))
		if not map_rect.encloses(box):
			continue
		var free:=true
		for occupied in label_bounds:
			if occupied.intersects(box):
				free=false
				break
		if not free:
			continue
		label_bounds.append(box)
		draw_line(pos,box.get_center(),color,1.7)
		draw_rect(box,MAP_LIGHT)
		_text(text,box.position+Vector2(4,21),font_px,color,false,false)
		if item>=0:
			hits.append([box,item])
		return

func _same_storey(y:float)->bool:
	return zoom<2 or absf(y-foot.y)<9.

func _furniture(box:Array):
	var key:String=box[3]
	if key not in ["board","hearth","plate","table","urn","post","window","story","stool","well","kiln"]:
		return
	if not _same_storey(box[0][1]):
		return
	var center:Vector2=origin+Vector2(box[0][0],box[0][2])*scale_m
	var half:=Vector2(box[1][0],box[1][2])*.5*scale_m
	if not map_rect.grow(-half.length()-1.).has_point(center):
		return
	var angle:float=-box[2]
	if key in ["hearth","urn","stool","well","kiln","post"]:
		var r:=maxf(1.1,minf(half.x,half.y))
		draw_circle(center,r,MAP_INK)
		if r>3.:
			draw_circle(center,r-1.7,MAP_TAN)
			draw_circle(center,.49*r,TEA if key in ["hearth","kiln"] else JADE)
		return
	var shape:=PackedVector2Array()
	for q in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
		shape.append(center+(half*q).rotated(angle))
	draw_colored_polygon(shape,TEA if key=="story" else Color("986949"))
	shape.append(shape[0])
	draw_polyline(shape,INK,1.35,true)
	if zoom==3 and key in ["table","plate","board"]:
		var u:=(Vector2.RIGHT*half.x*.91).rotated(angle)
		draw_line(center-u,center+u,LIGHT,1.76,true)

func _street_detail():
	for box in chart.collision:
		_furniture(box)
	for zone in chart.roofs:
		if not _same_storey(zone[0][1]):
			continue
		var p:Vector2=origin+Vector2(zone[0][0],zone[0][2])*scale_m
		var wh:=Vector2(zone[1][0],zone[1][1])*scale_m
		var rect:=Rect2(p-wh,wh*2.)
		if map_rect.encloses(rect):
			draw_rect(rect,Color("726046"),false,2.)
			if zoom==3:
				for ax in [-1,1]:
					for ay in [-1,1]:
						var q:=p+wh*Vector2(ax,ay)
						draw_line(q,q-Vector2(13*ax,0),JADE,4.,true)
						draw_line(q,q-Vector2(0,13*ay),JADE,4.,true)
	if zoom==3:
		for j in chart.plates.size():
			var at:Array=chart.plates[j].pos
			if not _same_storey(at[1]):continue
			var q:=origin+Vector2(at[0],at[2])*scale_m
			if not map_rect.grow(-7).has_point(q):continue
			draw_circle(q,5.6,INK)
			if service.is_seated(j):
				draw_circle(q,4.,LIGHT)
			else:
				draw_arc(q,3.5,0,TAU,12,MAP_LIGHT,1.5,true)
	for pair in chart.rims:
		if not _same_storey(pair[0][1]):continue
		var p:=origin+Vector2(pair[0][0],pair[0][2])*scale_m
		var q:=origin+Vector2(pair[1][0],pair[1][2])*scale_m
		_segment(p,q,JADE,1.47)

func _draw_sheet():
	hits.clear()
	label_bounds.clear()
	draw_rect(Rect2(Vector2.ZERO,size),Color("172e30dd"))
	map_rect=Rect2(330,74,size.x-375.,size.y-178.)
	draw_rect(map_rect.grow(6),MAP_TAN)
	draw_rect(map_rect,MAP_SEA)
	# 比例随画布自适应。远层只标环楼、两口及归处，近层才显厨房、厅内站点和器物。
	var centers: Array=[Vector2(-821,-756),Vector2(-105,-237),Vector2(foot.x,foot.z),Vector2(foot.x,foot.z)]
	var spans: Array=[Vector2(2710,2730),Vector2(1060,772),Vector2(208,148),Vector2(47,36)]
	scale_m=minf(map_rect.size.x/spans[zoom].x,map_rect.size.y/spans[zoom].y)
	origin=map_rect.get_center()-centers[zoom]*scale_m
	for rock in relief:
		var pos: Vector2=origin+rock[0]*scale_m
		var radius: float=rock[1]*scale_m
		if radius<2. or radius>map_rect.size.x*.66 or not map_rect.grow(-radius*1.18).has_point(pos):
			continue
		for level in 3:
			var curve:=PackedVector2Array()
			for n in 17:
				var a:=TAU*n/16.
				var r: float=radius*(.91-.206*level+.072*sin(a*3.+rock[2]))
				curve.append(pos+Vector2(r*cos(a),r*.73*sin(a)).rotated(rock[2]))
			draw_colored_polygon(curve,Color("b6c1a0") if level==0 else Color("c7c9a4"))
			draw_polyline(curve,Color("8e9f86"),1.37,true)
	for river in nav.drawings:
		for j in range(1,river.size()):
			_segment(origin+river[j-1]*scale_m,origin+river[j]*scale_m,Color("4c9091"),clampf(scale_m*6.,2.,84.))
	for court in chart.courts:
		if not _same_storey(court[1][1]):
			continue
		var p: Vector2=origin+Vector2(court[1][0],court[1][2])*scale_m
		var wh:=Vector2(court[2],court[3])*scale_m
		var rect:=map_rect.intersection(Rect2(p-wh*.5,wh))
		if rect.has_area():
			draw_rect(rect,MAP_TAN)
			draw_rect(rect,MAP_INK,false,1.64)
	# 楼底与上层同一投影时先画异层虚线，不让一条实线误导玩家从此处跨层。
	if zoom>=2:
		for line in nav.lines:
			var route:PackedVector3Array=line[3]
			for j in range(1,route.size()):
				if _same_storey((route[j-1].y+route[j].y)*.5):continue
				var a:=_map_pt(route[j-1])
				var b:=_map_pt(route[j])
				_segment(a,a.lerp(b,.63),Color("557774"),2.1)
	for pass_i in 2:
		for line in nav.lines:
			var width:=clampf((17.6 if line[4]=="ring" else 8.)*scale_m,3.0,102.)
			var points: PackedVector3Array=line[3]
			var color:=MAP_INK if pass_i==0 else (Color("cec3a3") if line[4]=="brook" else MAP_LIGHT)
			for j in range(1,points.size()):
				if not _same_storey((points[j-1].y+points[j].y)*.5):continue
				_segment(_map_pt(points[j-1]),_map_pt(points[j]),color,width+(2.8 if pass_i==0 else 0.))
	if zoom>=2:
		_street_detail()
	var before:=_map_pt(foot)
	for n in range(compass.cursor,compass.trail.size()):
		var q:=_map_pt(compass.trail[n])
		if _same_storey(compass.trail[n].y):
			_segment(before,q,MAP_HOT,3.8)
		else:
			_segment(before,before.lerp(q,.7),MAP_HOT,2.7)
		before=q
	if map_rect.has_point(_map_pt(foot)):
		var player:=_map_pt(foot)
		label_bounds.append(Rect2(player-Vector2(13,13),Vector2(26,26)))
		draw_circle(player,12.,INK)
		var direction:=Vector2.UP.rotated(-orientation)
		draw_colored_polygon(PackedVector2Array([player+direction*16.,player+direction.orthogonal()*7.-direction*6.,
			player-direction.orthogonal()*7.-direction*6.]),LIGHT)
	var layer:=" · 上层" if compass.destination.y>foot.y else " · 下层"
	_pin(_map_pt(compass.destination),compass.title+("" if _same_storey(compass.destination.y) else layer),MAP_HOT,true)
	for i in [7,12,13,14,1,2,3,4,5,6,8,9,10,11]:
		if i==compass.choice or (zoom==0 and i<7):
			continue
		if not _same_storey(nav.coords[compass.DEST[i]].y):continue
		_pin(_map_pt(nav.coords[compass.DEST[i]]),compass.TITLES[i],MAP_INK,i==7,i)
	if zoom>=2:
		for j in chart.stories.size():
			var q: Vector3=nav.coords["story_"+str(j)]
			if absf(q.y-foot.y)<5.:
				_pin(_map_pt(q),chart.stories[j].title,MAP_INK if service.read_bits&(1<<j) else TEA,false)
	if zoom==3 and kitchen>=0:
		for kind in ["board","hearth","plate"]:
			_pin(_map_pt(nav.coords[chart.kitchens[kitchen].hub+"_"+kind]),compass.STATIONS[kind],MAP_INK,false)
	var north:=map_rect.position+Vector2(34,44)
	draw_line(north,north+Vector2.UP*20,MAP_INK,3.4)
	_text("北",north+Vector2(-10,23),20,MAP_INK,false,false)
	var rule: float=[500.,100.,20.,5.][zoom]
	var from:=map_rect.position+Vector2(31,map_rect.size.y-25.)
	draw_line(from,from+Vector2(rule*scale_m,0),MAP_INK,4.)
	_text("%d 米"%int(rule),from+Vector2(0,-9.),18,MAP_INK,false,false)
	if zoom>=2:
		_text("本层实线  ·  异层虚线",map_rect.end-Vector2(234.,23.),18,PAPER)
	_text("北庭 · 瓷宴路引",Vector2(42,55),30,LIGHT)
	_text(["全谷","环楼与六灶","街巷","近旁"][zoom]+"   /   "+compass.title+"   %.1f 米"%compass.remaining,
		Vector2(339,53),24,PAPER)
	_text("合席  %d / 24    旧事  %d / 12"%[service.banquet.size(),story_count()],Vector2(size.x-388,53),21,LIGHT)
	var dy: float=(size.y-167.)/compass.TITLES.size()
	for n in compass.TITLES.size():
		var box:=Rect2(35,74+n*dy,264,dy-2)
		hits.append([box,n])
		if compass.choice==n and compass.story<0:
			draw_rect(box,TEA)
			draw_rect(box,LIGHT,false,2.4)
		var extra:=""
		if n>=1 and n<=6:
			var meals:=0
			for j in 4:
				meals+=int(service.is_seated((n-1)*4+j))
			extra="   %d/4"%meals
		_text(compass.TITLES[n]+extra,box.position+Vector2(16,dy*.5+7.),22,PAPER)
	var buttons: Array=["收起","缩放","寻旧物","循灯出发"] if touch else (["B 收起","Y 缩放","X 寻旧物","A 循灯出发"] if pad else ["J 收起","F 缩放","R 寻旧物","E 循灯出发"])
	_text("方向键选路" if not touch else "轻触地名选路",Vector2(44,size.y-48),21,LIGHT)
	for i in 4:
		var bw:=(size.x-361.)/4.
		var rect:=Rect2(323.+i*bw,size.y-78.,bw-13.,51.)
		hits.append([rect,[-5,-2,-3,-4][i]])
		draw_rect(rect,TEA if i==3 else JADE)
		_text(buttons[i],rect.get_center()+Vector2(0,8),22,PAPER,true,false)

func story_count() -> int:
	var total:=0
	for i in 12:
		if service.read_bits&(1<<i):
			total+=1
	return total

func _draw():
	if hidden_for_proof or size.x < 1:
		return
	var width := size.x
	var height := size.y
	if map_open:
		_draw_sheet()
		return
	if help:
		_draw_help()
		if touch:
			_pill(control_center("more"),"收起")
		return
	if finished:
		draw_rect(Rect2(Vector2.ZERO,size),Color(.047,.108,.108,.58))
		_bracket(size*.5-Vector2(0,118),26.,LIGHT)
		_text("听 汤 · 此 席 留 灯" if brief else "听 汤 · 下 回 再 聚",size*.5-Vector2(0,30),44,LIGHT,true)
		_text("行程已存于本组。下次归来，仍从这里启程。",size*.5+Vector2(0,28),25,PAPER,true)
		_text("继续行走  E / A              结束试玩  Enter / 开始键",size*.5+Vector2(0,109),23,PAPER,true)
		if touch:
			_pill(control_center("act"),"继续",true)
			_pill(control_center("inspect"),"结束")
		return
	if not inspect:
		draw_circle(Vector2(66,59),26,INK)
		_bracket(Vector2(66,59),14.,LIGHT)
		_text("北庭  /  百味瓷宴馆",Vector2(109,53),21,LIGHT)
		_text(title,Vector2(108,91),28,PAPER)
		_text(objective,Vector2(46,134),23,PAPER)
		if kitchen>=0 and service.switchable() and not help:
			var words:=""
			for i in 4:
				var k:=kitchen*4+i
				words+=("   " if i else "")+str(i+1)+" "+service.art.menus.menu[k].name
				if service.is_seated(k):
					words+=" · 已上"
			_text(words,Vector2(46,169),18,LIGHT)
		if not at_target:
			var mark := target
			var direction := Vector2.from_angle(bearing)
			var prev := mark + Vector2(0,-16)
			draw_circle(prev,17.,INK)
			var rot := direction.orthogonal()
			draw_colored_polygon(PackedVector2Array([prev+direction*13,prev-direction*8+rot*8,
				prev-direction*4,prev-direction*8-rot*8]),LIGHT)
			_text(label_line,mark+Vector2(0,26),21,PAPER,true)
		if not touch:
			_text("操作  Tab" if not pad else "操作  开始键",Vector2(width-187,60),21,PAPER)
	else:
		_text(title,Vector2(47,65),31,LIGHT)
		_text(objective,Vector2(47,103),23,PAPER)
	if fade > 0. and not note.is_empty():
		var p := Vector2(width*.5,height-(226 if touch else 146))
		var lines := note.split(" · ",false,1) if note.length()>26 else PackedStringArray([note])
		for j in lines.size():
			var text := lines[j]
			var px := 23 if text.length() < 38 else 21
			_text(text,p+Vector2(0,32*j-10*pulse),px,LIGHT if j == 0 else PAPER,true)
	if not verb.is_empty():
		var lab := face.get_string_size(verb,HORIZONTAL_ALIGNMENT_LEFT,-1,25)
		var pos := Vector2(width*.5,height-86)
		var half := maxf(95.,lab.x*.5+47.)
		var pts := PackedVector2Array([pos+Vector2(-half-9,0),pos+Vector2(-half+6,-25),
			pos+Vector2(half-6,-25),pos+Vector2(half+9,0),pos+Vector2(half-6,25),pos+Vector2(-half+6,25)])
		draw_colored_polygon(pts,TEA)
		pts.append(pts[0])
		draw_polyline(pts,LIGHT,1.6,true)
		_text(verb,pos+Vector2(0,9),25,PAPER,true,false)
	if not touch:
		_text(footer,Vector2(width*.5,height-24),20,PAPER,true)
	else:
		var joy := control_center("move")
		draw_circle(joy,85.,Color("16363886"))
		draw_arc(joy,85,0,TAU,50,PAPER,2.0,true)
		draw_circle(joy+button_offset,31.,Color("fff3d1dc"))
		_pill(control_center("act"),"动手",true)
		_pill(control_center("inspect"),"退出" if inspect else "近看")
		_pill(control_center("more"),"说明")
		if not inspect:
			_pill(control_center("sheet"),"循灯")
			_pill(control_center("map"),"舆图")
			if kitchen>=0:
				_pill(control_center("menu"),"换菜")
