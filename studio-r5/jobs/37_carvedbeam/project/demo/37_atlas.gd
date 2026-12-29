extends Control
## 地图以实际道路、楼体外轮廓和当前高度重绘。近处可读工坊名称和回廊。
const INK:=Color("34261e")
const SHORE:=Color("956a41")
const GOLD:=Color("d9ae5b")
const BLUE:=Color("195057")
const CINNABAR:=Color("922f1b")
const IVORY:=Color("f5e4bd")
var demo
var face:Font
var center:=Vector2.ZERO
var scale_m:=1.0
var taken: Array[Rect2]=[]
var routes: Array[PackedVector2Array]=[]
var roof_inks: Array[Color]=[Color("426064"), Color("435256"), Color("72423b")]
var clip_area:=Rect2()
var floor_index:=0
var room_items:Array=[]
var door_arcs:=0
var icons:=0
var drawn_labels:Array[String]=[]
var floor_button:=Rect2(317,17,190,52)
const TEXT_LEVEL:=["一层","二层","三层"]
const GOODS:={"bench":Vector2(2.52,1.03),"seat":Vector2(.75,.54),"selection":Vector2(2.38,.974),
	"feast":Vector2(3.5,1.61),"pile":Vector2(2.27,1.112)}

func bind(host,font: Font) -> void:
	demo=host
	face=font
	visible=false
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for key in demo.land.district.paths:
		var line:=PackedVector2Array()
		for p in demo.land.district.paths[key]: line.append(Vector2(p[0],p[2]))
		routes.append(line)
	# 按真实布置放置桌案、物架和留物。两处低桥下仍保留地面动线。
	for page in demo.land.fabric.pages.values():
		for part in page:
			var key:String=part[0]
			var dim:Vector2=GOODS.get(key,Vector2.ZERO)
			if key.begins_with("relic"):dim=Vector2(1.35,.779)
			if key.begins_with("shelf"):dim=Vector2(1.88,.62)
			if key.begins_with("desk_"):dim=Vector2(2.89,1.227)
			if dim==Vector2.ZERO:continue
			room_items.append([key,Vector2(part[1][0],part[1][2]),dim,-part[2],roundi(part[1][1]/4.2)])

func player() -> Vector2:
	var p: Vector3=demo.rider.position-demo.land.START
	return Vector2(p.x,p.z)

func home(district: bool) -> void:
	floor_index=clampi(roundi((demo.rider.position.y-demo.land.START.y)/4.2),0,2)
	if district:
		center=Vector2(0,0)
		scale_m=minf(size.x,size.y)/5136.0
	else:
		center=player()
		if player().distance_to(Vector2(0,-52))<117.0: center=Vector2(0,-51)
		scale_m=minf(size.y/196.0,size.x/221.0)
	queue_redraw()

func next_floor() -> void:
	floor_index=posmod(floor_index+1,3)
	if scale_m<6.4:
		center=Vector2(0,-52) if player().distance_to(Vector2(0,-52))>130 else player()
		scale_m=8.82
	queue_redraw()

func at(p: Vector2) -> Vector2:
	return (p-center)*scale_m+size*.5

func zoom(ratio: float, pivot: Vector2) -> void:
	var before:Vector2=(pivot-size*.5)/scale_m
	scale_m=clampf(scale_m*ratio,minf(size.x,size.y)/5672,41.0)
	center=(center+before-(pivot-size*.5)/scale_m).clamp(Vector2(-2048,-2048),Vector2(2048,2048))
	queue_redraw()

func pan(delta: Vector2) -> void:
	center=(center-delta/scale_m).clamp(Vector2(-2048,-2048),Vector2(2048,2048))
	queue_redraw()

func _text(s: String,p: Vector2,sz: int,ink: Color,align:=HORIZONTAL_ALIGNMENT_LEFT,span:float=-1) -> void:
	draw_string(face,p,s,align,span,sz,ink)

func _label(text: String,p: Vector2,ink: Color,sz:=20,priority:=false) -> void:
	var width:=face.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x+14
	var shifts:=[0,-1,1] if priority else [0]
	for j in shifts:
		var area:=Rect2(p-Vector2(width*.5,sz*.6)+Vector2(0,(sz+14)*j),Vector2(width,sz+9.0))
		if not clip_area.encloses(area): continue
		var ok:=true
		for other in taken:
			if area.grow(3).intersects(other):
				ok=false
				break
		if not ok:continue
		taken.append(area)
		drawn_labels.append(text)
		draw_rect(area,Color("f3e5c5f5"))
		_text(text,area.position+Vector2(0,sz+1),sz,ink,HORIZONTAL_ALIGNMENT_CENTER,width)
		return

func _brush(points: PackedVector2Array, ink: Color, w: float) -> void:
	if points.size()<2: return
	draw_polyline(points,ink,w,true)

func _line(a: Vector2,b: Vector2,c: Color,w: float=1.0) -> void:
	draw_line(at(a),at(b),c,w,true)

func _furniture() -> void:
	for row in room_items:
		if floor_index!=row[4]:continue
		var pt:Vector2=row[1]
		if not clip_area.grow(102).has_point(at(pt)):continue
		var half:Vector2=row[2]*.5
		var outline:=PackedVector2Array()
		for s in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
			outline.append(at(pt+(s*half).rotated(row[3])))
		var dark:bool=str(row[0]).begins_with("desk_") or str(row[0]) in ["feast","selection"]
		draw_colored_polygon(outline,Color("9e5637") if dark else Color("af9263"))
		outline.append(outline[0])
		_brush(outline,INK,1.24)
		if scale_m>13:
			var dir:=Vector2(half.x*.81,0).rotated(row[3])
			_line(pt-dir,pt+dir,IVORY,1.3)
		icons+=1
	for d in demo.land.doors.values():
		if roundi(d.base.y/4.2)!=floor_index:continue
		var pt:=Vector2(d.base.x,d.base.z)
		if not clip_area.grow(60).has_point(at(pt)): continue
		var x:=Vector2(1,0).rotated(-d.angle)
		_line(pt-x*1.53,pt+x*1.53,IVORY,5.7)
		for s in [-1,1]:
			var hinge:Vector2=pt+x*(s*1.57)
			var arc:=PackedVector2Array()
			for j in 9:arc.append(at(hinge-(x*(s*1.562)).rotated(s*PI*j/16)))
			_brush(arc,SHORE,1.38)
			draw_line(at(hinge),arc[-1] if d.want else arc[0],BLUE if d.want else CINNABAR,2.82,true)
			draw_circle(at(hinge),2.08,INK)
			door_arcs+=1

func _landscape() -> void:
	# 沿谷底与水线的同一函数取等距刻线，近处用石墙及铺装读线。
	if scale_m<2.7:
		for j in range(-20,21):
			var line:=PackedVector2Array()
			for k in range(145):
				var z:float=k*4096.0/144.0-2048
				var x:=221*sin(z*.0062)-.174*z+j*97+41.0*sin(j*1.31+z*.0081)
				line.append(at(Vector2(x,z)))
			_brush(line,Color("8a756a49"),1.43 if j%4==0 else .811)
		var river:=PackedVector2Array()
		for k in range(176):
			var z:=4096.0*k/175-2048.0
			river.append(at(Vector2(221*sin(z*.0062)-.174*z,z)))
		_brush(river,Color("4c7a724f"),clampf(89*scale_m,4,105))
		_brush(river,Color("48696d78"),1.236)
	var poly:=PackedVector2Array()
	for v in [Vector2(-40,4),Vector2(-40,-108),Vector2(-16,-108),Vector2(-16,-132),Vector2(16,-132),
			Vector2(16,-108),Vector2(32,-108),Vector2(32,-100),Vector2(40,-100),Vector2(40,12),Vector2(32,12),
			Vector2(32,20),Vector2(-24,20),Vector2(-24,12),Vector2(-32,12),Vector2(-32,4)]:
		poly.append(at(v))
	draw_colored_polygon(poly,Color("ded1b3"))
	poly.append(poly[0])
	_brush(poly,SHORE,2.119)
	for n in routes.size():
		var line:=PackedVector2Array()
		for pt in routes[n]: line.append(at(pt))
		var width:=clampf(scale_m*7.7,4,81)
		_brush(line,Color("6f5545"),width+1.99)
		_brush(line,Color("f9eab9") if n<3 else Color("cfbc8c"),width)
		if scale_m>1.421:
			for j in range(0,line.size(),2):
				draw_circle(line[j],2.4,SHORE)
	if scale_m<.82: return
	for walk in demo.land.district.street:
		var p:=Vector2(walk[0],walk[1])
		var q:=Vector2(walk[2],walk[3])
		_line(p,q,Color("8e77645f"),scale_m*5.82)
		_line(p,q,IVORY,scale_m*5.42)
		var t:=(q-p).normalized().orthogonal()
		for i in range(1,int(p.distance_to(q))):
			var loc:=p.lerp(q,i/p.distance_to(q))
			_line(loc-t*2.6,loc+t*2.6,Color("967c543d"),1.0)
	for h in demo.land.district.houses:
		var p:=Vector2(h[1],h[2])
		var half:=Vector2(h[3],h[4])*.5
		var roof:=Rect2(at(p-half),half*2*scale_m)
		if not roof.intersects(Rect2(Vector2.ZERO,size)): continue
		var ink:=roof_inks[int(h[5])-1]
		if scale_m>=6.4:
			if floor_index>=int(h[5]):
				draw_rect(roof,Color("967c5464"),false,1.42)
				continue
			draw_rect(roof,Color("ecd8b3"))
			for k in range(1,roundi(h[4]*1.23)):
				var a:=p-half+Vector2(0,k/1.23)
				_line(a,a+Vector2(h[3],0),Color("76513e48"))
			draw_rect(roof,ink,false,3.54)
			continue
		draw_rect(Rect2(roof.position+Vector2(3,5),roof.size),Color("51372f5e"))
		draw_rect(roof,ink)
		var d:=minf(half.x*.48,1.82)
		_line(p+Vector2(-half.x+d,0),p+Vector2(half.x-d,0),GOLD,2.4)
		for k in [-1,1]:
			for j in [-1,1]:
				_line(p+Vector2((half.x-d)*k,0),p+Vector2(half.x*k,half.y*j),GOLD,1.3)
			for j in range(1,int(half.x*2)):
				_line(p+Vector2(j-half.x,0),p+Vector2(j-half.x,half.y*k),Color("f7da9833"),.9)
		_line(p+Vector2(-1.51,half.y),p+Vector2(1.51,half.y),CINNABAR,4.2)
		if scale_m>11:
			for j in int(h[5]):
				var pin:=at(p+Vector2(-half.x+.827,-half.y+1.08+j*.853))
				draw_circle(pin,3.2,GOLD)
	for seq in [[Vector2(0,-61),Vector2(0,-77)],[Vector2(0,-95),Vector2(0,-101),Vector2(-34,-101),Vector2(-34,-7)]]:
		if scale_m>=6.4 and floor_index<2:
			for j in seq.size()-1:
				var dir:Vector2=(seq[j+1]-seq[j]).normalized().orthogonal()
				for s in [-1,1]:
					draw_dashed_line(at(seq[j]+s*dir*2),at(seq[j+1]+s*dir*2),SHORE,1.7,6,true)
			continue
		for j in seq.size()-1:
			_line(seq[j],seq[j+1],CINNABAR,scale_m*3.89+1.3)
			_line(seq[j],seq[j+1],GOLD,scale_m*3.13)
	if scale_m>=5.8:
		for j in [-52,-86]:
			for a in [0,23]:
				if j==-86 and a!=0: continue
				for d in [2.5,5.8]:
					if scale_m>=6.4 and ((floor_index==0 and d<4) or (floor_index==2 and d>4)):continue
					for k in 11:
						var v:=Vector2(a+d,j-4+k*.878)
						_line(v-Vector2(1,0),v+Vector2(1,0),SHORE if scale_m>=6.4 else IVORY,1.4)
	if scale_m>=6.4:_furniture()
	if scale_m>2.3:
		var c:=at(Vector2(0,-157))
		draw_arc(c,scale_m*8.0,0,TAU,44,CINNABAR,3,true)
		for k in 12: draw_line(c,c+Vector2.from_angle(k*TAU/12)*scale_m*8,GOLD,2,true)

func _pins() -> void:
	taken.clear()
	drawn_labels.clear()
	var here:=at(player())
	taken.append(Rect2(here-Vector2(18,18),Vector2(36,36)))
	taken.append(Rect2(size.x-105,100,75,78))
	var height:float=demo.rider.position.y-demo.land.START.y
	if height>1.2 and clip_area.has_point(here):
		var place:="高廊" if height>7 else "折梯"
		for h in demo.land.district.houses:
			if absf(player().x-h[1])<h[3]*.5 and absf(player().y-h[2])<h[4]*.5:
				place=h[0]+(" · 三层" if height>7 else " · 二层")
		_label(place,here+Vector2(0,-43),BLUE,20,true)
	var home_pos:=at(Vector2(0,7.5))
	if scale_m>.6 and (scale_m<6.4 or floor_index==0):
		draw_circle(home_pos,6,CINNABAR)
		_label("归程石",home_pos+Vector2(0,26),CINNABAR,20)
	for g in demo.land.district.joints.values():
		var pin:=at(Vector2(g.center[0],g.center[2]))
		draw_circle(pin,8,BLUE)
		_label(g.name,pin+Vector2(0,22),BLUE,22,true)
	if scale_m<1.66:
		_label("百榫悬廊",at(Vector2(0,-52))-Vector2(0,47),CINNABAR,24,true)
		for mark in demo.land.district.marks:
			if mark.kind=="fork":
				var p:=at(Vector2(mark.p[0],mark.p[2]))
				draw_circle(p,4.8,BLUE)
				_label(mark.title,p+Vector2(0,21),INK,18)
		for landing in demo.land.district.landings:
			var v:=at(Vector2(landing[4][0],landing[4][2]))
			draw_circle(v,5.1,CINNABAR)
			if scale_m>.202:_label(landing[1],v-Vector2(0,23),CINNABAR,17,true)
	else:
		_label("百榫天轮",at(Vector2(0,-157))+Vector2(0,32),CINNABAR)
		for h in demo.land.district.houses:
			var mp:=at(Vector2(h[1],h[2]))
			if scale_m>=6.4:
				if int(h[5])<=floor_index:continue
				mp.y-=h[4]*.5*scale_m+19
			_label(h[0],mp,INK,19)
		for m in demo.land.district.marks:
			if m.kind not in ["story","select","fit","table","view","fork","workshop"]: continue
			if m.kind in ["story","workshop"] and scale_m<6.4: continue
			if scale_m>=6.4 and absf(m.p[0])<48 and absf(m.p[2])<165 and floor_index!=clampi(roundi(m.p[1]/4.2),0,2):continue
			var pin:=at(Vector2(m.p[0],m.p[2]))
			if not clip_area.has_point(pin):continue
			var color:=BLUE if m.id in demo.land.seen or m.id in demo.land.crafts.worked else CINNABAR
			draw_circle(pin,5.2,color)
			_label(m.title,pin+Vector2(0,22),color,18,m.kind in ["select","fit","table","workshop"])
	if clip_area.has_point(here):
		var ahead:=Vector2(-sin(demo.rider.yaw),-cos(demo.rider.yaw))
		draw_circle(here,13.8,IVORY)
		draw_circle(here,11,BLUE)
		draw_colored_polygon(PackedVector2Array([here+ahead*23,here+ahead*4+ahead.orthogonal()*7,here+ahead*4-ahead.orthogonal()*7]),CINNABAR)

func _draw() -> void:
	if not visible or not is_instance_valid(demo): return
	door_arcs=0
	icons=0
	clip_area=Rect2(Vector2(24,97),size-Vector2(48,174))
	draw_rect(Rect2(Vector2.ZERO,size),Color("eadabe"))
	_landscape()
	_pins()
	draw_rect(Rect2(0,0,size.x,85),IVORY)
	draw_line(Vector2(32,84),Vector2(size.x-32,84),SHORE,1.5)
	draw_rect(Rect2(0,size.y-66,size.x,66),IVORY)
	_text("北庭   /   百榫行图",Vector2(41,56),32,INK)
	draw_rect(floor_button,BLUE)
	var change:="触按" if demo.hud.touch else ("X" if demo.hud.controller else "Tab")
	_text(TEXT_LEVEL[floor_index]+"   /   "+change+" 换层",floor_button.position+Vector2(0,33),20,IVORY,HORIZONTAL_ALIGNMENT_CENTER,floor_button.size.x)
	var legend:="赤金高廊    ·    铜钉归路    ·    蓝点已访" if scale_m<6.4 else "虚线桥底    ·    青门已开    ·    蓝点已访"
	_text(legend,Vector2(size.x-447,53),21,BLUE)
	var c:=Vector2(size.x-69,139)
	draw_arc(c,28,0,TAU,42,SHORE,1.8,true)
	_text("北",c+Vector2(-11,8),22,INK)
	var metres:=pow(10,floor(log(155/scale_m)/log(10)))
	if metres*scale_m<51: metres*=5
	_text("%d 米"%int(metres),Vector2(41,size.y-22),20,INK)
	draw_line(Vector2(137,size.y-30),Vector2(137+metres*scale_m,size.y-30),INK,3)
	var hint:="滚轮缩放    拖动平移    空格切换城与山    M 返回"
	if demo.hud.controller:hint="肩键缩放    左摇杆平移    A 切换城与山    B 返回"
	if demo.hud.touch:hint="双指缩放    拖动平移    点此切换城与山    点页眉返回"
	_text(hint,Vector2(size.x-568,size.y-22),20,INK)
