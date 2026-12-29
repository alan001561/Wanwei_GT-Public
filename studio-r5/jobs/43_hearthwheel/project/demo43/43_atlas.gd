extends Control

## 演示层行旅图。外廊线、栈台轮廓、桥面层与工位都直接取本局的岛内几何。
const Road := preload("res://districts/glass_deep/43_hearthwheel/43_paths.gd")
const O := Road.ORIGIN
const ORDER := ["","return","D42_43","D43_44","D38_43"]
const CHOICES := ["随手艺引路","回南栈口","西缆  ·  水蚀岸","东缆  ·  烟火窑","北缆  ·  悬穗门"]
const LABELS := {"D42_43":"水蚀岸  ·  西缆","D43_44":"烟火窑  ·  东缆","D38_43":"悬穗门  ·  北缆","return":"南栈口"}
const PAPER := Color("f5e4bf")
const EDGE := Color("d1b787")
const INK := Color("182f34")
const MOSS := Color("164937")
const RUST := Color("712a18")
const DARK := Color("142b32")
const GOLD := Color("f9d58d")
const BANDS := [Vector2(4460,2800),Vector2(363,227),Vector2(156,101),Vector2(67,48)]
var road: Road
var face: Font
var annotations := {}
var feet := O
var yaw := 0.0
var scale_px := 1.0
var origin := Vector2.ZERO
var centre := Vector2.ZERO
var pan := Vector2.ZERO
var rect := Rect2()
var row_rects: Array[Rect2] = []
var occupied: Array[Rect2] = []
var checked := []
var zoom := 0
var cursor := 0
var dragging := false
var touch_id := -1
var lines := {}
var active_names := []
var pad := false

func bind(module) -> void:
	road = module.road
	face = module.art.font
	annotations = module.ground.gallery.alcoves
	for id in road.trails:
		lines[id] = road.trails[id]
	for id in ["under","bridge","estair","wstair","ehome","whome"]:
		lines[id] = road.legs[id]
	for s in [-62,62]:
		lines["返回"+str(s)] = PackedVector3Array([O+Vector3(s,0,7),O+Vector3(s,0,-105)])
	lines["轮栈"] = PackedVector3Array([O+Vector3(0,0,7),O+Vector3(0,0,-50)])
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

func open_map(p: Vector3,angle: float,stories: Array,target: String,device: bool) -> void:
	feet = p
	yaw = angle
	checked = stories.duplicate()
	cursor = maxi(0,ORDER.find(target))
	pad = device
	dragging = false
	touch_id = -1
	pan = Vector2.ZERO
	visible = true
	grab_focus()
	layout_map()
	queue_redraw()

func close_map() -> void:
	dragging = false
	touch_id = -1
	release_focus()
	visible = false

func layout_map() -> void:
	var margin := maxf(26.0,size.x*.032)
	rect = Rect2(margin,107,size.x*.75-margin*1.6,size.y-187)
	origin = rect.get_center()
	scale_px = minf(rect.size.x/BANDS[zoom].x,rect.size.y/BANDS[zoom].y)
	centre = (Vector2(0,O.z-849.0) if zoom==0 else Road.flat(feet))+pan
	row_rects.clear()
	for i in ORDER.size():
		row_rects.append(Rect2(size.x*.75,166+i*70,size.x*.25-margin,58))

func at(p: Vector3) -> Vector2:
	return origin+(Road.flat(p)-centre)*scale_px

func zoom_by(change: int) -> void:
	zoom = clampi(zoom+change,0,BANDS.size()-1)
	pan = Vector2.ZERO
	layout_map()
	queue_redraw()

func shift(delta: Vector2) -> void:
	var xz := pan-delta/maxf(.01,scale_px)
	var anchor := centre-pan
	pan = (xz+anchor).clamp(Vector2(-2048,-10240),Vector2(2048,-6144))-anchor
	layout_map()
	queue_redraw()

func move_focus(index: int) -> void:
	cursor = posmod(cursor+index,ORDER.size())
	queue_redraw()

func row_at(point: Vector2) -> int:
	for i in row_rects.size():
		if row_rects[i].has_point(point):
			return i
	return -1

func title(p: Vector2,value: String,px: int,c: Color,outline:=false) -> void:
	if outline:
		draw_string_outline(face,p,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,5,PAPER)
	draw_string(face,p,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,c)

func _label(p: Vector2,text: String,tint: Color,px:=19) -> void:
	var b := face.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px)
	for offset in [Vector2(13,6),Vector2(-13-b.x,6),Vector2(-b.x*.5,-17),Vector2(-b.x*.5,36),Vector2(13,-21)]:
		var pos: Vector2 = p+offset
		var area := Rect2(pos-Vector2(0,b.y*.81),b).grow(4)
		if not rect.grow(-5).encloses(area):
			continue
		var space := true
		for box in occupied:
			if box.intersects(area):
				space = false
				break
		if space:
			occupied.append(area)
			active_names.append(text)
			title(pos,text,px,tint,true)
			return

func _diamond(p: Vector2,r: float,c: Color) -> void:
	var pts := PackedVector2Array([p+Vector2(0,-r),p+Vector2(r,0),p+Vector2(0,r),p+Vector2(-r,0)])
	draw_colored_polygon(pts,c)

func _road_segment(a: Vector2,b: Vector2,c: Color,w: float) -> void:
	# 参数裁剪，不让高倍下的里程线跨入右侧选择列。
	var clip := rect.grow(-w*.55)
	var lo := 0.0
	var hi := 1.0
	var d := b-a
	for k in 2:
		if absf(d[k])<.00001:
			if a[k]<clip.position[k] or a[k]>clip.end[k]:
				return
			continue
		var l := (clip.position[k]-a[k])/d[k]
		var r := (clip.end[k]-a[k])/d[k]
		lo = maxf(lo,minf(l,r))
		hi = minf(hi,maxf(l,r))
	if lo<=hi:
		draw_line(a+d*lo,a+d*hi,c,w,true)

func _inkpath(pts: PackedVector3Array,c: Color,w: float) -> void:
	for j in pts.size()-1:
		_road_segment(at(pts[j]),at(pts[j+1]),c,w)

func _topography() -> void:
	for id in Road.PORTS:
		var path: PackedVector3Array = road.legs[id]
		if zoom>0:
			for side in [-1,1]:
				for i in 3:
					var last := Vector2.INF
					for j in path.size():
						var xz := Road.flat(path[mini(path.size()-1,j+1)]-path[maxi(j-1,0)])
						var distance: float = 6.0 if i==0 else 7.6+i*3.3+2.4*sin(.26*j+side*i)+.761*sin(2*j+i)
						var p: Vector2 = at(path[j])+xz.normalized().orthogonal()*side*distance*scale_px
						if last.is_finite():
							_road_segment(last,p,Color("ac996e") if i==0 else EDGE,1.4)
						last = p
		_inkpath(lines[id],INK,7 if zoom==0 else 5)
		_inkpath(lines[id],GOLD if id==ORDER[cursor] else Color("aad4ba"),3.5 if zoom==0 else 2.2)
		if zoom==0:
			var edge := at(Road.PORTS[id][0])
			if rect.grow(-10).has_point(edge):
				_diamond(edge,9,RUST)
				_label(edge,LABELS[id],RUST,22)
	if zoom==0:
		var wheel := at(O+Vector3(24,9.7,-67))
		if rect.grow(-24).has_point(wheel):
			draw_circle(wheel,21,PAPER)
			for j in 12:
				draw_line(wheel,wheel+Vector2(0,18).rotated(j*TAU/12),RUST,2.7,true)
			draw_arc(wheel,18,0,TAU,44,RUST,4,true)
			_label(wheel,"千轮灶栈",RUST,24)
		return
	for id in lines:
		if id in Road.PORTS:
			continue
		var h := 1.61 if id=="under" else 3.11
		_inkpath(lines[id],MOSS,h)
	for id in ["bridge","estair","wstair"]:
		_inkpath(lines[id],PAPER,9)
		_inkpath(lines[id],RUST,4)
	for row in road.patches:
		if row.kind in ["ridge","bridge","deck",Road.EDGE_ID]:
			continue
		for j in 4:
			_road_segment(at(row.p[j]),at(row.p[(j+1)%4]),INK if row.kind=="shop" else EDGE,1.66)
	if zoom>1:
		for pair in road.line_anchors:
			var a := at(pair[0])
			var b := at(pair[1])
			for j in range(0,50,2):
				_road_segment(a.lerp(b,j*.02),a.lerp(b,(j+1)*.02),MOSS,1.64)
	for id in ["sluice","return","send2","inn"]:
		var row: Array = road.stops[id]
		var p := at(row[0])
		if rect.grow(-9).has_point(p):
			_diamond(p,8,RUST)
			_label(p,row[1],RUST,19)
	for id in road.shops:
		if id=="inn":
			continue
		var room: Array = road.shops[id]
		var p := at(room[0])
		if rect.grow(-9).has_point(p):
			draw_circle(p,5.2,INK)
			_label(p,room[2],INK,18)
	if zoom>=2:
		for id in road.notes:
			var row: Array = road.notes[id]
			var p := at(row[0])
			if not rect.grow(-8).has_point(p):
				continue
			var seen := int(id.trim_prefix("note")) in checked
			draw_arc(p,6.2,0,TAU,20,MOSS,2,true)
			if seen:
				_diamond(p,4,RUST)
			if zoom==3:
				_label(p,row[1],MOSS,17)
	for id in ["under","bridge","estair","wstair"]:
		var line: PackedVector3Array = lines[id]
		_label(at(line[line.size()/2]),{"under":"下层  ·  桥底道","bridge":"上层  ·  笼桥","estair":"东坡","wstair":"西坡"}[id],INK)

func _draw() -> void:
	if face==null or not visible:
		return
	layout_map()
	occupied.clear()
	active_names.clear()
	draw_rect(Rect2(Vector2.ZERO,size),Color(DARK,.967))
	draw_rect(rect,PAPER)
	draw_rect(rect.grow(5),EDGE,false,2)
	var p := at(feet)
	if rect.has_point(p):
		occupied.append(Rect2(p-Vector2(17,17),Vector2(34,34)))
	_topography()
	for id in annotations:
		var place: Array = annotations[id]
		var dot := at(place[2])
		if rect.grow(-8).has_point(dot):
			draw_circle(dot,6.0,MOSS)
			draw_circle(dot,2.6,PAPER)
			_label(dot,place[5],MOSS,19)
	if rect.grow(-19).has_point(p):
		draw_circle(p,15,INK)
		var marker := PackedVector2Array([p+Vector2(0,-14).rotated(-yaw),p+Vector2(-9,8).rotated(-yaw),p+Vector2(9,8).rotated(-yaw)])
		draw_colored_polygon(marker,GOLD)
	var col := row_rects[0].position.x
	title(Vector2(rect.position.x,65),"千轮灶栈   /   "+["地海全图","栈道","坊巷","身边旧物"][zoom],31,GOLD)
	title(Vector2(rect.end.x-192,63),"－      放大 "+str(zoom+1)+" / 4     ＋",20,PAPER)
	title(Vector2(col,133),"沿哪条路走",26,GOLD)
	for i in ORDER.size():
		var b := row_rects[i]
		if cursor==i:
			draw_rect(b,GOLD)
			_diamond(b.position+Vector2(22,29),8,DARK)
		else:
			draw_line(b.end-Vector2(b.size.x,0),b.end,Color(EDGE,.36),1.5)
		title(b.position+Vector2(43,37),CHOICES[i],23,DARK if cursor==i else PAPER)
	title(Vector2(col,571),"旧物   %d / 12" % checked.size(),23,GOLD)
	title(Vector2(col,614),"实线是栈道，虚线是运索。",19,PAPER)
	title(Vector2(col,647),"铜色为上桥，青色为桥下。",19,PAPER)
	title(Vector2(col,680),"路口收缆，可随时往回走。",19,PAPER)
	var measure: float = [500,40,20,8][zoom]
	var ruler := Vector2(rect.position.x+25,rect.end.y-26)
	draw_line(ruler,ruler+Vector2(measure*scale_px,0),DARK,3)
	title(ruler+Vector2(0,-10),"%d 米" % measure,17,DARK,true)
	title(rect.position+Vector2(15,34),"↑ 北",19,INK,true)
	title(Vector2(rect.position.x,size.y-29),"方向键  选择    肩键  缩放    左杆  移图    A  引路    B  收起" if pad else "滚轮或 ±  缩放     拖动  移图     ↑ ↓  选择     回车  引路     M / Esc  收起",20,PAPER)
	title(Vector2(size.x-155,62),"收起  ×",24,GOLD)
