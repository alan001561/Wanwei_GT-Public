extends RefCounted

## 河道截面、房门和陈设都从制作数据投到纸面。缩至全区时只留下有用的轮廓。
const INDIGO:=Color("34535a")
const RUSSET:=Color("995738")
const BRASS:=Color("eec180")
const TILE:=Color("57797b")
const MARL:=Color("e6c39c")
const REED:=Color("497c66")
const BONE:=Color("fff7e2")
const WATER:=Color("95bdae")
var channels: Array=[]
var edges: Array=[]
var icons: Array=[]
var pools: Array=[]
var rooms: Array=[]
var basins: Array=[]
var wheel:=Vector2.ZERO
var extent:=Rect2()
var scale_m:=1.
var detail:={}

static func flat(v: Array) -> Vector2:
	return Vector2(v[0],v[2])

static func bounds(q: PackedVector2Array) -> Rect2:
	var r:=Rect2(q[0],Vector2.ZERO)
	for p in q:r=r.expand(p)
	return r

func bind(area) -> void:
	var source: Dictionary=area.layout.special
	for channel in source.rivers:
		var last:=PackedVector2Array()
		for row in channel:
			var now:=PackedVector2Array([Vector2(row[0][0],row[0][1]),Vector2(row[1][0],row[1][1])])
			if last.size()==2:
				var quad:=PackedVector2Array([last[0],last[1],now[1],now[0]])
				channels.append([quad,bounds(quad)])
			last=now
	for dot in source.ink:
		icons.append([dot[0],Vector2(dot[1],dot[2]),float(dot[3]),float(dot[4]),float(dot[5])])
	for roof in area.layout.rooms:
		rooms.append([flat(roof.q),flat(roof.door),roof.id])
	for box in area.ground.boxes:
		var label: String=box[3]
		if label not in ["侧墙","背墙","窗墙","长案","蒸灶","陈设","陶罐","桥栏","桥墩","廊柱","系舟"]:continue
		var p: Vector3=box[0]
		var half: Vector3=box[1]
		var angle: float=box[2]
		var c:=Vector2(p.x,p.z)
		var u:=Vector2.RIGHT.rotated(-angle)*half.x
		var v:=Vector2.DOWN.rotated(-angle)*half.z
		edges.append([label,c,PackedVector2Array([c-u-v,c+u-v,c+u+v,c-u+v])])
	for k in range(area.layout.puddles.size()):
		var pond: Dictionary=area.layout.puddles[k]
		var contour:=PackedVector2Array()
		for j in range(32):
			var a:=TAU*j/32.
			var r:=1.+.132*sin(a*3+k)+.032*cos(a*7-k*3)+.062*sin(a*9)
			contour.append(flat(pond.q)+Vector2(pond.rx*cos(a),pond.rz*sin(a))*r)
		var stream:=PackedVector2Array()
		for value in pond.overflow:stream.append(flat(value))
		pools.append([contour,stream])
	for key in ["fork_e","fork_s"]:basins.append(flat(area.layout.nodes[key]))
	wheel=flat(source.wheel)

func screen(points: PackedVector2Array) -> PackedVector2Array:
	var result:=PackedVector2Array()
	for p in points:result.append((p-extent.position)*scale_m)
	return result

func water(h) -> void:
	scale_m=h.mag
	var dimensions: Vector2=h.size/scale_m
	extent=Rect2(h.paper_center-dimensions*.5,dimensions)
	detail={"河段":0,"平面":0,"廊桥":0,"水迹":0,"屋檐":0,"实物":0}
	for center in basins:
		if extent.grow(43.).has_point(center):
			var p: Vector2=h._xy(center)
			h.draw_circle(p,43.*scale_m,WATER,true,-1,true)
			for r in [43.,40.6,37.2]:
				h.draw_arc(p,scale_m*r,.125,TAU-.082,68,TILE,1.17,true)
	for row in channels:
		if not extent.intersects(row[1],true):continue
		var q:=screen(row[0])
		# 与运行几何一样沿 0→2 剖开，河弯很急时仍留有内岸。
		h.draw_colored_polygon(PackedVector2Array([q[0],q[1],q[2]]),WATER)
		h.draw_colored_polygon(PackedVector2Array([q[0],q[2],q[3]]),WATER)
		for t in [0.,1.,.277,.655]:
			if scale_m<.6 and t>0. and t<1.:continue
			var lip: bool=t==0. or t==1.
			h.draw_line(q[0].lerp(q[1],t),q[3].lerp(q[2],t),TILE if lip else Color("b5d0bb"),1.26 if lip else .84,true)
		detail["河段"]+=1

func _roof(h,center: Vector2,door: Vector2,inside: bool) -> void:
	var d: Vector2=(door-center).normalized()
	var s:=d.orthogonal()
	var r:=3.49*scale_m
	var front:=center+d*r
	var back:=center-d*r
	var a:=front-s*r
	var b:=front+s*r
	var c:=back+s*r
	var e:=back-s*r
	h.draw_colored_polygon(PackedVector2Array([a,b,c,e]),MARL if inside else RUSSET)
	if scale_m<2.1:return
	if inside:
		# 高倍显示门内地板、两面窗墙和剖开的屋顶，留出真实门宽。
		for j in range(-10,11):
			var offset:=d*r*float(j)/11.
			h.draw_line(center+offset-s*r,center+offset+s*r,Color("d6ac82"),.91,true)
		var lintel:=s*1.743*scale_m
		h.draw_polyline(PackedVector2Array([front-lintel,a,e,c,b,front+lintel]),INDIGO,1.8,true)
		for sign36 in [-1.,1.]:
			var v: Vector2=lintel*sign36
			h.draw_line(front+v,front+v-d*1.33*scale_m,RUSSET,2.61,true)
			h.draw_circle(front+v,2.5,BONE,true,-1,true)
		detail["平面"]+=1
	else:
		# 屋脊、檐角、两坡瓦沟。门向随实际房屋旋转。
		h.draw_colored_polygon(PackedVector2Array([e,c,center+s*r*.73,center-s*r*.73]),TILE)
		h.draw_colored_polygon(PackedVector2Array([a,b,center+s*r*.73,center-s*r*.73]),Color("be7953"))
		h.draw_polyline(PackedVector2Array([a,e,c,b,a]),INDIGO,1.3,true)
		for sign36 in [-1.,1.]:
			var ridge: Vector2=center+s*r*.73*sign36
			h.draw_polyline(PackedVector2Array([back+s*r*sign36,ridge,front+s*r*sign36]),INDIGO,1.15,true)
		if scale_m>4.5:
			for j in range(-4,5):
				var ridge:=center+s*r*.143*j
				h.draw_line(ridge,ridge+d*r,BRASS,.89,true)
				h.draw_line(ridge,ridge-d*r,Color("99ad9f"),.89,true)
		h.draw_line(center-s*r*.838,center+s*r*.838,INDIGO,2.29,true)
		detail["屋檐"]+=1
	h.draw_line(front-s*r*.43,front+s*r*.43,BONE,3.,true)
	h.draw_polyline(PackedVector2Array([front-s*3.4+d*5.7,front,front+s*3.4+d*5.7]),INDIGO,2.,true)

func foreground(h) -> void:
	var close:=scale_m>=12.
	var visible:=extent.grow(6.)
	if scale_m>=4.5:
		for pool in pools:
			if not visible.has_point(pool[0][0]):continue
			var poly:=screen(pool[0])
			h.draw_colored_polygon(poly,Color("b2d2c5"))
			poly.append(poly[0])
			h.draw_polyline(poly,TILE,1.,true)
			h.draw_polyline(screen(pool[1]),WATER,maxf(1.,.12*scale_m),true)
			detail["水迹"]+=1
	for room in rooms:
		if visible.has_point(room[0]):_roof(h,h._xy(room[0]),h._xy(room[1]),close)
	if scale_m<1.3:return
	for row in edges:
		if not visible.has_point(row[1]):continue
		var shape: String=row[0]
		var outside: bool=shape in ["廊柱","桥栏","桥墩","系舟"]
		if not close and not outside:continue
		var q:=screen(row[2])
		var p: Vector2=h._xy(row[1])
		if shape in ["廊柱","系舟"]:
			h.draw_circle(p,maxf(1.8,.233*scale_m),INDIGO,true,-1,true)
		elif shape in ["蒸灶","陶罐"]:
			h.draw_circle(p,.621*scale_m,RUSSET,true,-1,true)
			h.draw_arc(p,.443*scale_m,0.,TAU,24,BRASS,1.6,true)
		else:
			var wood: bool=shape in ["长案","陈设","桥栏"]
			h.draw_colored_polygon(q,RUSSET if wood else INDIGO)
			if wood and close:
				h.draw_line(q[0].lerp(q[3],.5),q[1].lerp(q[2],.5),BRASS,1.4,true)
		if outside:detail["廊桥"]+=1
		else:detail["实物"]+=1
	for row in icons:
		if not visible.has_point(row[1]):continue
		var c: Vector2=h._xy(row[1])
		match row[0]:
			"willow":
				var r:=clampf(scale_m*.943*float(row[3]),2.6,25.)
				for j in range(5):
					var p:=c+Vector2.from_angle(j*TAU/5.)*.562*r
					h.draw_circle(p,r*.683,REED,true,-1,true)
					h.draw_line(c,p,Color("b2bf8d"),1.1,true)
			"skiff":
				var s:=Vector2.RIGHT.rotated(-float(row[2]))*float(row[3])*scale_m
				var d:=Vector2.DOWN.rotated(-float(row[2]))*float(row[4])*scale_m
				var hull:=PackedVector2Array([c-d*4.4,c-d*2.6+s*.77,c+s*.96,c+d*2.8+s*.73,c+d*4.4,
					c+d*2.8-s*.73,c-s*.96,c-d*2.6-s*.77])
				h.draw_colored_polygon(hull,RUSSET)
				hull.append(hull[0])
				h.draw_polyline(hull,INDIGO,1.4,true)
				for j in [-2,0,2]:h.draw_line(c+d*j+s*.7,c+d*j-s*.7,BRASS,1.2,true)
			"guide_light":
				if scale_m<3.8:continue
				h.draw_circle(c,3.27,RUSSET,true,-1,true)
				h.draw_circle(c,2.11,BRASS,true,-1,true)
			"bollard":
				if scale_m<4.7:continue
				h.draw_circle(c,.215*scale_m,INDIGO,true,-1,true)
			_:continue
		detail["实物"]+=1
	if extent.grow(11.).has_point(wheel):
		# 水轮为立式，俯视画作一轴双缘和三十六只汲斗。
		var c: Vector2=h._xy(wheel)
		for t in [-1.8,1.8]:
			h.draw_line(c+Vector2(-10.,t)*scale_m,c+Vector2(10.,t)*scale_m,INDIGO,2.13,true)
		for j in range(18):
			var x: float=10.*cos((j+.5)*PI/18.)
			h.draw_line(c+Vector2(x,-1.71)*scale_m,c+Vector2(x,1.71)*scale_m,RUSSET,1.33,true)
		h.draw_line(c+Vector2.UP*scale_m*2.7,c+Vector2.DOWN*scale_m*2.7,INDIGO,2.8,true)
