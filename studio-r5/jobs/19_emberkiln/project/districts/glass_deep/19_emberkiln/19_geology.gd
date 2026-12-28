extends RefCounted

# 从熔岩冷缩柱、断层台地和沿裂隙下切的支流塑形。寻址仅用于网格分批。
const P = preload("19_plan.gd")
const B = preload("19_mesh.gd")
const M = preload("19_materials.gd")
const J = preload("19_joinery.gd")
const K = preload("19_kilns.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const FACE := Color("454250")
const DARK := Color("302f42")
const RUSSET := Color("654345")
const LAVA := Color("df5427")
const WATER := Color("28575e")
const HAZE := Color("435569")
const FOAM := Color("749c95")
var parent: Node3D
var bank: RefCounted
var lane: RefCounted
var page_map: Dictionary = {}
var pages: Array[MeshInstance3D] = []
var distances: Array[float] = []
var centers: Array[Vector3] = []
var node: Node3D
var last := Vector3(INF,INF,INF)
var nearby_count := 0
var passage: Array = []
var extra: Array[Node3D] = []
var rng := RandomNumberGenerator.new()
var tessellation := 0

func _init(root: Node3D, library: RefCounted, road: RefCounted, air: RefCounted) -> void:
	parent = root
	bank = library
	lane = road
	rng.seed = 190712
	node = Node3D.new()
	node.name = "19_火山与支流"
	node.position = P.O
	parent.add_child(node)
	for span in lane.spans:
		var a: Vector3 = span[2]-P.O
		var b: Vector3 = span[3]-P.O
		var low := Vector2(minf(a.x,b.x),minf(a.z,b.z))
		var high := Vector2(maxf(a.x,b.x),maxf(a.z,b.z))
		passage.append([Vector2(a.x,a.z),Vector2(b.x,b.z),low,high])
	_chamber(air)
	_along_faults()
	_channels()
	_bridge()
	_perimeter()
	_flush()

func _batch(local: Vector3) -> RefCounted:
	var key := P.cell(local+P.O)
	if not page_map.has(key):
		var f := B.new(bank)
		var p := Vector3(key.x*256-16384+128,0,key.y*256-16384+128)-Vector3(P.O.x,0,P.O.z)
		f.xf.origin = -p
		page_map[key] = [f,p]
	return page_map[key][0]

func _flush() -> void:
	for key in page_map:
		var part: Array = page_map[key]
		var mesh: MeshInstance3D = part[0].mount(node,"凝柱_%d_%d" % [key.x,key.y],part[1],530)
		mesh.set_meta("address",key)
		pages.append(mesh)
		var box := mesh.get_aabb()
		centers.append(P.O+mesh.position+box.get_center())
		distances.append(box.size.length()*0.5)
	page_map.clear()

func focus(p: Vector3, cheap: bool, force := false) -> void:
	if not force and last.distance_squared_to(p)<64.0:
		return
	last = p
	nearby_count = 0
	for i in range(pages.size()):
		var reach := distances[i]+(224.0 if cheap else 474.0)
		var show_page := centers[i].distance_squared_to(p)<reach*reach
		pages[i].visible = show_page
		if show_page:
			nearby_count += 1
	for n in extra:
		n.visible = not cheap

func _clear(p: Vector3, radius: float) -> bool:
	var margin := radius*1.3+7.8
	if absf(p.x)+margin>2048 or absf(p.z)+margin>2048:
		return false
	if absf(p.x)<35+radius and p.z>-76-radius and p.z<13+radius:
		return false
	var q := Vector2(p.x,p.z)
	for road in passage:
		var lo: Vector2 = road[2]
		var hi: Vector2 = road[3]
		if q.x<lo.x-margin or q.x>hi.x+margin or q.y<lo.y-margin or q.y>hi.y+margin:
			continue
		if Geometry2D.get_closest_point_to_segment(q,road[0],road[1]).distance_squared_to(q)<margin*margin:
			return false
	return true

func column(m: RefCounted, center: Vector3, radius: float, foot: float, top: float, tint: Color, count := 7, slant := 0.0) -> void:
	var angle := rng.randf_range(0,0.91)
	var k := rng.randf_range(0.75,1.25)
	var slope := Vector3(slant,0,slant*0.59)
	var ring: Array[Vector3] = []
	var base: Array[Vector3] = []
	var neck: Array[Vector3] = []
	var cap: Array[Vector3] = []
	var crown := Vector3(center.x,top,center.z)+slope
	for j in range(count):
		var t := angle+TAU*(j+rng.randf_range(-0.14,0.14))/count
		var r := radius*rng.randf_range(0.84,1.12)
		var off := Vector3(cos(t),0,sin(t)*k)*r
		var head := crown+Y*(r*0.11*sin(t+angle))
		base.append(Vector3(center.x,foot,center.z)+off*1.19)
		ring.append(head+off-Y*minf(radius*0.48,(top-foot)*0.42))
		neck.append(head+off*rng.randf_range(0.88,1.02)-Y*minf(r*0.15,(top-foot)*0.14))
		cap.append(head+off*rng.randf_range(0.67,0.84))
	for j in range(count):
		var h := (j+1)%count
		var color := tint.lightened(rng.randf_range(0,0.062))
		m.quad(M.BASALT,color,base[j],ring[j],ring[h],base[h])
		m.quad(M.BASALT,color.lightened(0.054),ring[j],neck[j],neck[h],ring[h])
		m.quad(M.BASALT,color,neck[j],cap[j],cap[h],neck[h])
		m.tri(M.BASALT,tint.lightened(0.08),crown,cap[h],cap[j])
	tessellation += 7*count

static func _kiln_clearance(point: Vector3, radius: float, crest: float) -> float:
	# 窑体坐落在相继开凿的台地上，上一阶的后壁不能刺穿下一阶的窑口。
	# 以每座窑旋转后的实体投影为界，给前拱和烟囱保留独立空间。
	for row in K.STAIR:
		var foot := Vector3(row[0],row[1],row[2])
		var q := Basis(Y,-float(row[3]))*(point-foot)
		var scale: float = row[4]
		var dx := maxf(absf(q.x)-scale*3.47,0.0)
		var dz := maxf(q.z-1.28*scale,-5.62*scale-q.z)
		dz = maxf(0.0,dz)
		if dx*dx+dz*dz<(radius*1.39)**2:
			crest = minf(crest,foot.y-0.34-radius*0.14)
	return crest

func _chamber(air: RefCounted) -> void:
	var m := _batch(Vector3(0,0,-56))
	# 高台下是长出的玄武岩脊，层间保留狭长的火线。
	for i in range(1,K.STAIR.size()):
		var row: Array = K.STAIR[i]
		var foot := Vector3(row[0],row[1],row[2])
		var frame := Basis(Y,row[3])
		for j in range(5):
			var pt := foot + frame*Vector3(-4.6+2.35*j,0,-4.2)
			column(m,pt,2.57,-31.0,foot.y-0.39+rng.randf_range(-0.68,0.19),RUSSET,7,-1.6)
		for j in range(4):
			var pt := foot+frame*Vector3(j*1.72-2,0,-11.3)
			var crest := _kiln_clearance(pt+Vector3(-1.4,0,-0.826),3.23,foot.y+2.2+6.4*sin(0.69*j+i))
			column(m,pt,3.23,-40.0,crest,FACE,6,-1.4)
	# 裂隙两缘参差错位，中间一线火从顶槽垂落。避开窑口大轮廓。
	for j in range(43):
		var t := TAU*(j+0.42)/43.0
		var r := 15.2+3.4*cos(5.4*t)
		var p := Vector3(52+r*cos(t),0,-135+r*sin(t))
		var h := 29.0+14.8*sin(2*t+0.51)+8.0*sin(5.0*t)
		h = _kiln_clearance(p,5.46,h)
		column(m,p,4.6,-45,h,FACE,7,2.3*cos(t))
		if j%3==0:
			column(m,p+Vector3(1.7,0,-1.3),1.7,h-6.2,h+4.9,RUSSET,6,0.71)
	var throat := [Vector3(44,43,-126),Vector3(46,35,-119),Vector3(44,26,-114),Vector3(44,20,-107),
		Vector3(36,19,-101),Vector3(33,16,-99),Vector3(26,14,-96),Vector3(24,10,-90),Vector3(17,7,-89),
		Vector3(14,4,-87),Vector3(4,2,-85),Vector3(-5,1,-78),Vector3(-10,-5,-71),Vector3(-14,-12,-69)]
	_stream(m,throat,M.FISSURE,LAVA,1.2,0.3)
	for j in range(65):
		var t := float(j)/64*PI*1.21-0.31
		var r := 97+8.4*sin(j*0.81)+15.4*cos(j*0.43)
		var p := Vector3(cos(t)*r,0,-46-sin(t)*r)
		if p.distance_to(Vector3(52,0,-131))<24.0 or not _clear(p,9.3):
			continue
		var top := 13.0+35.0*pow(0.54+0.45*sin(2.23*t+0.2),2)+8.9*sin(j*0.82)
		column(m,p,9.1,-66.0,_kiln_clearance(p,11.4,top),HAZE.lerp(FACE,0.43),8,2.73)
		column(m,p*1.16,12.8,-66.0,_kiln_clearance(p*1.16,18.8,top+23.0),HAZE,8,7.3)
	# 窑工凿出的前庭，入口和主坊下方只有石榫与支柱，桥下挑空。
	for poly_no in range(2):
		var shape: Array = P.PADS[poly_no]
		var hub := Vector3.ZERO if poly_no==0 else Vector3(0,-3.6,-46)
		for i in range(shape.size()):
			var a := Vector3(shape[i][0],hub.y,shape[i][1])
			var b := Vector3(shape[(i+1)%shape.size()][0],hub.y,shape[(i+1)%shape.size()][1])
			var cells := ceili(a.distance_to(b)/3.8)
			for j in range(cells):
				var p := a.lerp(b,float(j)/cells).lerp(hub,0.074)
				column(m,p,3.14,-43,hub.y-rng.randf_range(0.45,1.86),FACE,7,-0.43)
	for j in range(26):
		var p := Vector3(13.44+2.94*cos(j*0.52),0,-5.0-j*1.18)
		if _clear(p,1.5):
			column(m,p,1.59,-22,-6.46+2.2*cos(j*0.44),FACE,6,0.39)
	# 炉火照向岩下弯沟，一侧为黏土冲淤滩，另一侧沿岩脊沁出清泉。
	var channel := [Vector3(-39,-11,28),Vector3(-19,-10.6,17),Vector3(-12,-10.4,4),Vector3(-12,-10.29,-9),
		Vector3(-10,-10.16,-16),Vector3(-13,-9.86,-24),Vector3(-18,-9.6,-29),Vector3(-27,-9.3,-35),Vector3(-32,-8.9,-52),Vector3(-27,-8.4,-69),Vector3(-14,-8.1,-78)]
	_stream(m,channel,M.FISSURE,LAVA,2.18,0.18)
	var channel2 := [Vector3(18,-6.2,-25),Vector3(16,-6.34,-19),Vector3(14,-6.56,-10),Vector3(13,-6.82,2),
		Vector3(21,-7.3,14),Vector3(33,-8,19),Vector3(48,-8.5,25),Vector3(51,-9.1,41)]
	_stream(m,channel2,M.WELL,WATER,2.4,0.14)
	air.curtain(node,Vector3(17.8,3.47,-24.6),9.85,2.21)
	for j in range(6):
		var p := Vector3(13.7+1.53*j,0,-26.44-0.4*sin(j*2.81))
		column(m,p,1.99,-21.0,4.4-1.1*cos((j-2.5)*0.87),HAZE,7,0.24)
	for side in [-1,1]:
		for j in range(17):
			var p := Vector3(side*(22.43+7.3*sin(1.45*j)),0,-16.7+0.87*j)
			if _clear(p,2.4):
				column(m,p,rng.randf_range(1.21,2.64),-25,-4.9+5.12*cos(j*0.84),RUSSET if side==-1 else FACE,6)
	var upper := B.new(bank)
	for j in range(39):
		var t := PI*1.1*(j/39.0)-0.1
		var p := Vector3(cos(t)*(89+14*sin(8*t)),79,-56-sin(t)*80)
		var q := p-Vector3(7.44*sin(t*7),17+17*absf(cos(t*6.8)),0)
		upper.rod(M.BASALT,DARK,q,p,0.36,7.8,7)
		upper.rod(M.BASALT,FACE,q+X*5.8+Y*14,p+X*6.1,0.29,4.9,6)
	extra.append(upper.mount(node,"穹顶石乳",Vector3.ZERO,372))

func _stream(m: RefCounted, path: Array, type: int, tint: Color, half: float, drop: float) -> void:
	var sides: Array[Vector3] = []
	for j in range(path.size()):
		var d: Vector3 = path[mini(j+1,path.size()-1)]-path[maxi(0,j-1)]
		var normal := d.cross(Y).normalized()
		if normal.length_squared()<0.5:
			normal = X
		sides.append(normal*half*(1.0+0.19*sin(1.824*j)))
	for j in range(path.size()-1):
		var p: Vector3 = path[j]
		var q: Vector3 = path[j+1]
		var a := sides[j]
		var b := sides[j+1]
		m.quad(type,tint,p-a,q-b,q+b,p+a)
		for sign_side in [-1,1]:
			var e: Vector3 = p+a*sign_side
			var f: Vector3 = q+b*sign_side
			var g: Vector3 = p+a*sign_side*1.57+Y*drop
			var h: Vector3 = q+b*sign_side*1.57+Y*drop
			m.quad(M.BASALT,FACE,e,f,h,g)
			m.quad(M.BASALT,DARK,g,h,h-Y*17,g-Y*17)
			if type == M.WELL:
				m.quad(M.WELL,FOAM,e+Y*0.01,f+Y*0.01,f-b*sign_side*0.04+Y*0.01,e-a*sign_side*0.04+Y*0.01)

func _along_faults() -> void:
	for span in lane.spans:
		var route: int = span[0]
		var j: int = span[1]
		var a: Vector3 = span[2]-P.O
		var b: Vector3 = span[3]-P.O
		if route==0 or route>=7 or span[8] or (route==4 and minf(absf(a.x),absf(b.x))<=32.1):
			continue
		var dist := a.distance_to(b)
		var count := maxi(1,ceili(dist/19.0))
		var m := _batch((a+b)*0.5)
		var side := (b-a).cross(Y).normalized()
		var warm := route==2
		var px: Vector3 = span[4]-P.O
		var qx: Vector3 = span[5]-P.O
		var py: Vector3 = span[6]-P.O
		var qy: Vector3 = span[7]-P.O
		var drop := Y*(0.64 if route==4 else 2.21)
		var cut := Y*(17.5+4.3*cos(1.33*j))
		m.quad(M.BASALT,FACE,px-drop,qx-drop,qx-cut+side*6.4,px-cut+side*6.4)
		m.quad(M.BASALT,FACE,py-drop,qy-drop,qy-cut-side*5.9,py-cut-side*5.9)
		for l in range(count):
			var t := (float(l)+0.5)/count
			var c := a.lerp(b,t)
			var d := c.distance_to(Vector3.ZERO)
			for s in [-1,1]:
				var angle := absf(0.0096*c.x - 0.0056*c.z) + float(s)*0.74
				var reach := 17.6+8.4*sin(angle*3.5)+3.7*cos(angle*5.06)
				var q: Vector3 = c+side*reach*s
				var radius := rng.randf_range(3.47,8.23)
				if d>63.0 and _clear(q,radius):
					var h := 2.77+10.37*sin(angle*1.2)+rng.randf_range(-4.77,7.2)
					column(m,q,radius,c.y-37,c.y+h,RUSSET if warm else HAZE,6,1.7)
				var r: Vector3 = c+side*(58.7+17.3*cos(angle*1.82))*s
				if d>113.0 and _clear(r,19.0):
					column(m,r,18.3,c.y-57,c.y+37.42+21.73*sin(angle*1.73)+rng.randf_range(-6.41,5.66),FACE,7,-2.9)
			if dist>42.0 and l%2==0 and d>78.0:
				var under := c-Y*1.64
				column(m,under,6.4,c.y-31.0,under.y,DARK,7,0.48)

# 折点共用水口。河床向各自低处汇集；低处两端各自下切，汇到同一汀潭。
var waters: Dictionary = {}
func _channels() -> void:
	for route: int in [1,2,3,5,6]:
		var row: Array = P.PATHS[route][2]
		var course: Array[Vector3] = []
		var warm := route==2
		var last_index := row.size()-4 if route<=3 else row.size()-1
		var first_index := 1 if route<=3 else 0
		for j in range(first_index,last_index+1):
			var p := P.place(row[j])-P.O
			var normal := (P.place(row[mini(j+1,row.size()-1)])-P.place(row[maxi(j-1,0)])).cross(Y).normalized()
			var width := 10.8+0.7*cos(j*0.72)
			if route==5 and j==4:
				width = 10.8
			var at := p+normal*width-Y*6.73
			if not course.is_empty():
				var prev := course.back() as Vector3
				var cross_dir := (at-prev).cross(Y).normalized()
				var pieces := ceili(prev.distance_to(at)/15.0)
				for k in range(1,pieces):
					var u := float(k)/pieces
					course.append(prev.lerp(at,u)+cross_dir*(sin(PI*u)*1.16*sin(u*4.5+j)))
			course.append(at)
		waters[route] = course
		# 分段批入相邻岩页，页缝也使用同一对左右岸点。
		var offsets: Array[Vector3] = []
		for j in range(course.size()):
			var v := course[mini(j+1,course.size()-1)]-course[maxi(0,j-1)]
			var width := (1.49 if warm else 2.48)*(1.0+0.21*sin(j*0.57)+0.12*cos(j*1.13))
			offsets.append(v.cross(Y).normalized()*width)
		for j in range(course.size()-1):
			var a := course[j]
			var b := course[j+1]
			var m := _batch(a.lerp(b,0.5))
			var u := offsets[j]
			var v := offsets[j+1]
			m.quad(M.FISSURE if warm else M.WELL,LAVA if warm else WATER,a-u,b-v,b+v,a+u)
			for s in [-1,1]:
				var e: Vector3 = a+u*s
				var f: Vector3 = b+v*s
				var g: Vector3 = a+u*s*1.38+Y*0.37
				var h: Vector3 = b+v*s*1.38+Y*0.37
				m.quad(M.BASALT,RUSSET if warm else FACE,e,f,h,g)
				m.quad(M.BASALT,DARK,g,h,h-Y*23,g-Y*23)
				if not warm:
					m.quad(M.WELL,FOAM,e+Y*0.013,f+Y*0.013,f-v*s*0.053+Y*0.012,e-u*s*0.053+Y*0.012)
		for end in [0,course.size()-1]:
			var point := course[end]
			var m := _batch(point)
			var radius := 4.5 if warm else 6.1
			column(m,point,radius,point.y-25,point.y-0.61,DARK,10)
			m.spin(M.FISSURE if warm else M.WELL,LAVA if warm else WATER,point,[[0,-0.059],[radius*0.83,-0.058],[radius,-0.042]],18,6,0.085)

static func d_limit(a: Vector3, b: Vector3, pad: float) -> bool:
	return maxf(maxf(absf(a.x),absf(a.z)),maxf(absf(b.x),absf(b.z))) < 2048.0-pad

func _bridge() -> void:
	var m := _batch(Vector3(0,-2,153))
	J.arch(m,Vector3(0,-9.96,156.5),8.21,9.29,7.0,M.BASALT,Color("745558"),33,0.0014)
	J.arch(m,Vector3(0,-9.96,156.61),8.26,8.54,0.18,M.TILE,Color("397577"),33,0.0031)
	J.arch(m,Vector3(0,-9.96,149.58),8.26,8.54,0.18,M.TILE,Color("397577"),33,0.0031)
	for side in [-1,1]:
		for j in range(3):
			var p := Vector3(side*(10.53+j*8.61),-0.66,153)
			column(m,p,4.06,-43,p.y-0.61,FACE,7,-0.36)
			m.beam(M.BASALT,Color("574552"),p-Y*0.85-X*3.91,p-Y*0.85+X*3.91,6.98,1.68)
		for j in range(12):
			var x := j*0.66
			var a := Vector3(x*side,-9.96+sqrt(9.28*9.28-x*x),149.521)
			var b := Vector3((x+0.66)*side,-9.96+sqrt(9.28*9.28-pow(x+0.66,2)),149.521)
			var q := Vector3(a.x,-0.67,a.z)
			var r := Vector3(b.x,-0.67,b.z)
			m.quad(M.BASALT,FACE,a,b,r,q)
			m.quad(M.BASALT,FACE,a+Z*6.958,b+Z*6.958,r+Z*6.958,q+Z*6.958)
		m.beam(M.BASALT,FACE,Vector3(side*8.87,-14.55,153),Vector3(side*8.87,-9.91,153),6.96,1.27)
	for j in range(48):
		var t := float(j)/48.0
		var p := Vector3(27.0*cos(t*TAU),0,153+28.62*sin(t*TAU))
		if _clear(p,2.49):
			column(m,p,2.41,-44,-10.26+4.64*sin(t*16.43),RUSSET)

func _perimeter() -> void:
	# 边口各让出十二米和拱剖面。封闭岩壁和洞穹均在制作层内。
	var shell := B.new(bank)
	for side in [0,1,2,3]:
		var id: String = P.SEAMS.keys()[side] if side<3 else ""
		var anchor := Vector3(0,0,-2047.91) if id.is_empty() else P.SEAMS[id][0]-P.O as Vector3
		var v := X if side>=2 else Z
		var outward := Vector3.FORWARD if id.is_empty() else P.SEAMS[id][1] as Vector3
		var pos := anchor.dot(v)
		for end in [-1,1]:
			var start: Vector3 = anchor+v*end*(0.0 if id.is_empty() else 6.0)
			var stop: Vector3 = anchor+v*(2047.95*end-pos)
			var prev := start
			for i in range(1,25):
				var q := start.lerp(stop,i/24.0)-outward*(0.0 if i==24 else rng.randf_range(1.0,4.31))
				var a := Vector3(prev.x,-166,prev.z)
				var b := Vector3(q.x,-166,q.z)
				var c := Vector3(prev.x,86,prev.z)
				var d := Vector3(q.x,86,q.z)
				shell.quad(M.BASALT,DARK,a,b,d,c)
				shell.quad(M.BASALT,FACE,c,d,Vector3(d.x*0.51,62+6.1*cos(i),d.z*0.51),Vector3(c.x*0.51,62+6.1*cos(i-1),c.z*0.51))
				prev = q
		if id.is_empty():
			continue
		for j in range(1,P.SECTION.size()-2):
			var a := anchor+v*float(P.SECTION[j][0])+Y*float(P.SECTION[j][1])
			var b := anchor+v*float(P.SECTION[j+1][0])+Y*float(P.SECTION[j+1][1])
			shell.quad(M.BASALT,DARK,a,b,Vector3(b.x,86,b.z),Vector3(a.x,86,a.z))
		shell.quad(M.BASALT,DARK,anchor-v*6.0,anchor+v*6.0,anchor+v*6.0-Y*90,anchor-v*6.0-Y*90)
	# 央穴顶盖和远处熔壳只限本区，所有实际可走层仍由独立网格负责。
	for j in range(96):
		var a := TAU*j/96
		var b := TAU*(j+1)/96
		var c := Vector3(cos(a),0,sin(a))
		var d := Vector3(cos(b),0,sin(b))
		var r0 := c*1520.0+Y*70
		var r1 := d*1520.0+Y*70
		var q0 := c*122.0+Y*(68+6*cos(a*13))
		var q1 := d*122.0+Y*(68+6*cos(b*13))
		shell.quad(M.BASALT,DARK,r0,r1,q1,q0)
		shell.tri(M.BASALT,FACE,Y*77,q0,q1)
	shell.quad(M.BASALT,DARK,Vector3(-2047.9,-154,-2047.9),Vector3(-2047.9,-154,2047.9),
		Vector3(2047.9,-154,2047.9),Vector3(2047.9,-154,-2047.9))
	shell.mount(node,"洞穹与连续界岩")
