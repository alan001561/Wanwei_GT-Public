extends RefCounted

## 水蚀岩岸、烧窑裂谷与滴水天井。每段散石和植物只与本段岩层、断面收放、水迹关联。
## 岩壁从道路剖面向外生长，末端的接缝轮廓始终由 Road.ARCH 独占。
const Road := preload("res://districts/glass_deep/43_hearthwheel/43_paths.gd")
const Art := preload("res://districts/glass_deep/43_hearthwheel/43_art.gd")
const Batch := preload("res://districts/glass_deep/43_hearthwheel/43_batch.gd")
const O := Road.ORIGIN
const U := Vector3.UP
const PLACES := {
	"D42_43":[[25,1,"滴青埠","沉下的木槽是旧水位。坐凳上那一道青线，记着最高的一场水。"],
		[78,-1,"回舟滩","岩舟搁在冲出来的沙脊上。水位高时，米从这里换小船。"],
		[147,1,"白浪枢","两盘草绳，一盘留给水车，一盘绑住冬天的柴。"]],
	"D43_44":[[31,1,"初炭窑","窑工把第一把火留给山里的长夜。暖手后再走吧。"],
		[94,-1,"飞梁仓","高处的木架吹干谷衣。晒谷人歇下时，篮子仍在走。"],
		[153,1,"照壁井","回栈的灯挂在迎风面，进窑的灯压在檐下。"]],
	"D38_43":[[28,-1,"露芽台","一夜的露水能满一瓮。饭铺取头一道水来醒米。"],
		[93,1,"听潮窟","一滴撞上铜钵，下一滴落进潭里。闭眼也能认出岔口。"],
		[157,-1,"悬穗门","最后一束谷穗留在北门。认得它，就认得回家的路。"]]
}
# 溶厅中心、半跨格数、侧别、岩厅深度、拱升、岸下水深。各线在不同高程开合。
const VAULTS := {
	"D42_43":[[25,14,1,17,13,4.2],[56,8,-1,8,4,1.3],[79,23,-1,25,10,5.8],[114,11,1,9,6,2.8],[147,19,1,22,19,4.9],[168,8,-1,5,6,1.3]],
	"D43_44":[[17,8,-1,6,5,1.1],[31,13,1,16,14,2.5],[61,14,-1,8,12,1.2],[93,21,-1,23,23,5.6],[121,12,1,9,9,3.3],[153,17,1,26,18,4.1],[177,7,-1,10,7,2.1]],
	"D38_43":[[28,15,-1,16,25,2.7],[57,14,1,12,12,1.5],[93,23,1,20,32,6.4],[119,12,-1,9,12,1.5],[157,24,-1,22,27,7.7],[180,8,1,8,13,2.2]]
}
var alcoves := {}
var sections := {}
var panels := []
var clusters := []
var light_wells := []
var strata := 0
var rills := 0
var leaves := 0
var walls := 0
var current_cell := Vector2i(-99999,-99999)
var current_low := false

static func _ring(a: Vector3,b: Vector3,id: String,index: int) -> Dictionary:
	var c := (a+b)*.5
	var x := (b-a)/12.0
	var dist: float = c.distance_to(Road.PORTS[id][0])
	var ease := smoothstep(0.0,6.0,index)*smoothstep(27.0,115.0,dist)
	var phase := index*.386+(2.63 if id=="D42_43" else 1.23)
	var l := 0.0
	var r := 0.0
	var rise := 0.0
	var g := 0.0
	for pocket in VAULTS[id]:
		var u := 1.0-smoothstep(0.0,pocket[1],absf(index-pocket[0]))
		if pocket[2]<0:
			l += u*pocket[3]
		else:
			r += u*pocket[3]
		rise += u*pocket[4]
		g += u*pocket[5]
	var arch := PackedVector3Array()
	var bank := {}
	var cavern := {}
	for sign_side in [-1.0,1.0]:
		var s := float(sign_side)
		var depth := (l if s<0 else r)
		var wave := sin(phase*1.03+s)+.41*cos(phase*3.7-1.4*s)
		var d := 1.61+.8*wave+depth
		var rim := c+x*6.0*s
		var cliff := d*(.95+.056*sin(phase*1.75+s))
		var drop := minf(1.0,depth*.2)*g
		var roof := 3.2+rise+.86*wave+2.4*cos(phase*.419+s)
		var course := [
			Vector2(6,0),Vector2(6,0),Vector2(6,0),Vector2(6,0),Vector2(6,0),
			Vector2(6,2.9),Vector2(6,7),Vector2(4,9),Vector2(1.73,9.5675)
		]
		var carved := [
			Vector2(6,0),Vector2(6.16+.09*wave,.09-.29*drop),Vector2(6+.17*cliff,.39-.91*drop),
			Vector2(6+.71*cliff,-drop+.97+.09*wave),Vector2(6+cliff,1.42+.74*wave),
			Vector2(6+.93*cliff,4.08+.22*rise+1.12*wave),Vector2(6+cliff*.68,7.0+.6*roof),
			Vector2(4.3+cliff*.47,9+roof*.88),Vector2(1.78+cliff*.16,9.4+roof)
		]
		var side := PackedVector3Array()
		for j in course.size():
			var profile: Vector2 = course[j].lerp(carved[j],ease)
			side.append(c+x*s*profile.x+U*profile.y)
		bank[int(s)] = side
		cavern[int(s)] = [depth*ease,drop*ease]
		if s>0:
			arch.append(c+U*(10+ease*(3.75+rise+1.31*sin(phase*.641))))
			side = side.duplicate()
			side.reverse()
		arch.append_array(side)
	return {"c":c,"x":x,"arch":arch,"bank":bank,"open":cavern,"ease":ease,"k":index,"id":id}

func _strata(g: Batch,wet: Batch,ground,one: Dictionary,two: Dictionary) -> void:
	var arch: PackedVector3Array = one.arch
	var other: PackedVector3Array = two.arch
	var east: bool = one.id=="D43_44"
	for j in arch.size()-1:
		var a := arch[j]
		var b := arch[j+1]
		var c := other[j+1]
		var d := other[j]
		if a==b and c==d:
			continue
		var k := mini(j,arch.size()-2-j)
		var mat := 12 if k<=3 or k==6 else 0
		if east and k==4:
			mat = 14
		var shade := .722+.124*cos(one.k*.271+j*1.94)
		if a==b:
			g.quad(c,d,a,b,mat,shade,2.86)
		else:
			g.quad(a,b,c,d,mat,shade,2.86)
		if a!=b and c!=d:
			ground._faces(ground.wall_faces,a,b,c,d)
		walls += 1
		# 同一层理厚薄相接。将硬薄石层挑出来，软层向内退让。
		if k in [4,5,6] and one.ease>.73 and two.ease>.73:
			var s := -1.0 if j<9 else 1.0
			var wall1: PackedVector3Array = one.bank[int(s)]
			var wall2: PackedVector3Array = two.bank[int(s)]
			var u := .28+.155*sin(k*1.32+one.k*.296)
			var v := .28+.155*sin(k*1.32+two.k*.296)
			var m := wall1[k].lerp(wall1[k+1],u)
			var n := wall2[k].lerp(wall2[k+1],v)
			var lip: Vector3 = m-one.x*s*(.19+.62*u)
			var next: Vector3 = n-two.x*s*(.19+.62*v)
			g.quad(m,lip,next,n,mat,shade*1.07,2.1)
			g.quad(lip,wall1[k].lerp(wall1[k+1],u-.17),wall2[k].lerp(wall2[k+1],v-.17),next,0,shade*.73,2.1)
			strata += 1
	for s in [-1,1]:
		var f: PackedVector3Array = one.bank[s]
		var t: PackedVector3Array = two.bank[s]
		var width := minf(one.open[s][0],two.open[s][0])
		if width>2.7:
			# 悬岸的水线沿同侧汇向低处。每个横断面只算一次，同一水唇两片共点。
			var a := f[1].lerp(f[2],.17)
			var b := t[1].lerp(t[2],.17)
			var c := t[3].lerp(t[4],.31)
			var d := f[3].lerp(f[4],.31)
			a.y = one.c.y-.214-.37*float(one.open[s][1])
			d.y = a.y
			b.y = two.c.y-.214-.37*float(two.open[s][1])
			c.y = b.y
			if not east or width>12.0:
				wet.top(a,b,c,d,0,.97,1.428)
				rills += 1
			if width>7.3:
				var dir := f[0].direction_to(t[0])
				var p: Vector3 = f[0]+U*.036-dir.cross(U)*s*.164
				var q: Vector3 = t[0]+U*.036-dir.cross(U)*s*.164
				# 溶厅挑空一侧设两股麻缆与压脚的石柱。
				var steps := ceili(p.distance_to(q)/3.43)
				for h in steps:
					var src := p.lerp(q,float(h)/steps)
					var dest := p.lerp(q,float(h+1)/steps)
					g.prism(src-U*.17,src+U*1.092,.142,.153,1)
					g.prism(src+U*.923,src+U*1.012,.163,.171,4)
					for y in [.48,.96]:
						var mid: Vector3 = src.lerp(dest,.5)+U*(y-.11)
						g.rope(src+U*y,mid,.033,9)
						g.rope(mid,dest+U*y,.033,9)
				g.prism(q-U*.17,q+U*1.092,.142,.153,1)
				var yaw := atan2(dir.x,dir.z)
				ground.rail_rows.append([(p+q)*.5+U*.5,Vector3(.172,1.16,p.distance_to(q)),yaw])

func _paving(g: Batch,strip: PackedVector3Array) -> void:
	# 让大段路面随各自岩厅一起收放。中点和两侧共用米制纹理，轮迹贴在这张踏面上。
	var origin := g.vertices.size()
	var length := strip[4].distance_to(strip[5])/1.61
	var width := 12.0/1.61
	var t := PackedVector2Array([Vector2.ZERO,Vector2(length,0),Vector2(length,width),Vector2(0,width),
		Vector2(0,width*.5),Vector2(length,width*.5)])
	var norm := (strip[3]-strip[0]).cross(strip[1]-strip[0]).normalized()
	for k in 6:
		g.vertices.append(strip[k]-g.base)
		g.normals.append(norm)
		g.texels.append(t[k])
		g.tags.append(Vector2(0,.93))
	for index in Road.STRIP:
		g.indices.append(origin+index)
	for side in [0,3]:
		var a := strip[side]
		var b := strip[1 if side==0 else 2]
		var inset := a.direction_to(strip[4])*.73
		var end := b.direction_to(strip[5])*.73
		g.top(a+U*.008,b+U*.008,b+end+U*.008,a+inset+U*.008,12,.86,1.53)

func _surface_detail(batch: Batch,v: PackedVector3Array,id: String,k: int,rng: RandomNumberGenerator) -> void:
	# 榫缝跟随斜率，主带随行走磨亮。两条细车辙在潮湿时进一步吃色。
	var a := v[0].lerp(v[3],.5)
	var d := v[1].lerp(v[2],.5)
	var dir := a.direction_to(d)
	var n := ceili(a.distance_to(d)/1.52)
	var drift := .44*cos(.571*k)+.23*sin(.117*k)
	var end_drift := .44*cos(.571*(k+1))+.23*sin(.117*(k+1))
	var band := 1 if id=="D43_44" else 0
	for j in n:
		var t := float(j)/n
		var u := float(j+1)/n
		var x := (v[3]-v[0]).lerp(v[2]-v[1],t)/12
		var x2 := (v[3]-v[0]).lerp(v[2]-v[1],u)/12
		var m := a.lerp(d,t)+dir*.018+U*.012+x*lerpf(drift,end_drift,t)
		var q := a.lerp(d,u)-dir*.018+U*.012+x2*lerpf(drift,end_drift,u)
		var joint := rng.randf_range(-.39,.4)
		for s in [-1,1]:
			var start: Vector3 = m+x*(joint+s*.014)
			var finish: Vector3 = q+x2*(joint+s*.014)
			var width := rng.randf_range(1.775,1.927)
			batch.top(start,finish,q+x2*s*width,m+x*s*width,band if (k+j)%11==2 else 0,rng.randf_range(.887,1.098),1.89,Vector2(rand_shift(k,j),u))
			var tyre: Vector3 = m+x*.986*s+U*.006
			var end_tyre: Vector3 = q+x2*.986*s+U*.006
			batch.top(tyre,tyre+x*.069,end_tyre+x2*.069,end_tyre,0,.69,.67)
			if j%3==0:
				var offset := rng.randf_range(4.19,5.01)
				var off: Vector3 = m+x*s*offset
				var last: Vector3 = q+x2*s*offset
				batch.top(off,last,last+x2*s*.42,off+x*s*.42,12,.84,.946)

static func rand_shift(k: int,j: int) -> float:
	return fposmod(7.512*k+2.391*j,1.0)

func _place(group: Dictionary,key: String,p: Vector3,scale: Vector3,rot: float) -> void:
	if not group.has(key):
		group[key] = []
	var b := Basis(U,rot).scaled_local(scale)
	group[key].append(Transform3D(b,p))

func _furnish(g: Batch,water: Batch,group: Dictionary,one: Dictionary,two: Dictionary,rng: RandomNumberGenerator) -> void:
	var k := int(one.k)
	var west: bool = one.id=="D42_43"
	var east: bool = one.id=="D43_44"
	for s in [-1,1]:
		var b: PackedVector3Array = one.bank[s]
		var q: PackedVector3Array = two.bank[s]
		var d := float(one.open[s][0])
		var dir := b[0].direction_to(q[0])
		var x: Vector3 = one.x*s
		var normal := -x
		var yaw := atan2(normal.x,normal.z)
		if d>5:
			var wall := b[3].lerp(b[4],.67)
			var height := rng.randf_range(2.47,8.6)
			_place(group,"rock",wall-U*1.3,Vector3(2.39,height,rng.randf_range(1.9,3.52)),yaw+rng.randf_range(-.32,.32))
			if east and k%3==0:
				# 旧窑的木脚横廊与架空晒席，立柱落到下层沉积岸。
				var end := q[3].lerp(q[4],.64)
				for p in [wall,end]:
					g.prism(p-U*1.78,p+U*8.17,.334,.335,1)
					g.prism(p+U*4.11,p+U*6.1-x*1.85,.181,.171,1)
				for i in 6:
					var v: Vector3 = -x*i*.35+U*6.21
					g.prism(wall+v,end+v,.34,.18,2 if i%3 else 1)
				g.rope(wall+U*7.81,end+U*7.81,.055,9)
				_place(group,"banner",wall.lerp(end,.48)+U*7.81,Vector3.ONE,yaw)
			elif not east and k%5==2 and d>10:
				var fall := b[6].lerp(b[5],.24)-x*.42
				var floor := b[2].lerp(b[3],.45)
				var bottom := Vector3(fall.x,one.c.y-1.04-one.open[s][1]*.41,fall.z)-x*1.27
				var shift := dir*rng.randf_range(.41,1.86)
				g.prism(fall-dir*.16,fall+shift,.23,.167,12)
				water.quad(fall,fall+shift,bottom+shift*.81,bottom,1,1.0,1.17)
				_place(group,"rock",floor-U*.67,Vector3(.933,1.42,1.53),yaw)
				light_wells.append([fall,bottom])
		if not east and k%3!=1 and one.ease>.25:
			var crown := b[7].lerp(b[8],.286)
			var length := rng.randf_range(1.314,4.81) if west else rng.randf_range(2.816,6.86)
			for j in range(2,5):
				var tip := crown+dir*j*.782
				var scale := rng.randf_range(.37,.97)
				var spike := Vector3(.446*scale,length*scale,.547*scale)
				var basis := Basis(U,yaw+j)*Basis(Vector3.RIGHT,PI)
				if not group.has("rock"):
					group.rock = []
				group.rock.append(Transform3D(basis.scaled_local(spike),tip+U*.33))
		if one.ease>.43 and not (k%13 in [0,5]):
			var seed := b[0].lerp(q[0],rng.randf_range(.11,.69))-x*.266
			var group_size := rng.randi_range(2,5) if not east else rng.randi_range(1,3)
			for i in group_size:
				var pos: Vector3 = seed+dir*rng.randf_range(-.38,1.69)-x*rng.randf_range(0,.242)
				var size := rng.randf_range(.27,.91)
				if east and i>0:
					_place(group,"rock",pos-U*.026,size*Vector3(.586,.256,.424),yaw+rng.randf())
				else:
					_place(group,"fern" if west or i%2 else "grass",pos-U*.011,Vector3.ONE*size,rng.randf_range(0,TAU))
					leaves += 1
		# 矿脊下横撑只跨硬岩，挑空处另设压脚。腰间一尺铜环辨识回栈方向。
		if k%7==2 and d<4 and one.ease>.23:
			var p := b[0]-x*.166
			var cap := b[6].lerp(b[7],.13)
			g.prism(p-U*.167,cap,.268,.311,1)
			g.prism(p+U*.227,p+U*.387,.365,.36,3)
			g.prism(p+U*.9,p+U*1.06,.307,.303,4)
			g.prism(cap,one.arch[9],.289,.171,1)
		if k%5==(1 if s<0 else 3) and one.ease>.24 and d<10.0:
			var foot := b[0]-x*.17
			var hook := foot+U*3.489-x*.764
			g.prism(foot-U*.039,foot+U*3.495,.167,.166,1)
			g.prism(foot+U*3.482,hook,.12,.106,1)
			g.prism(foot+U*2.73,hook+x*.19,.091,.093,2)
			_place(group,"lantern",hook,Vector3.ONE,yaw)

func _cluster(host: Node3D,art: Art,group: Dictionary,base: Vector3,tag: String) -> void:
	for key in group:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = art.mesh("43_"+key,true)
		mm.instance_count = group[key].size()
		for i in group[key].size():
			var t: Transform3D = group[key][i]
			t.origin -= base
			mm.set_instance_transform(i,t)
		var inst := MultiMeshInstance3D.new()
		inst.multimesh = mm
		inst.name = "43_岸_"+tag+"_"+key
		inst.position = base
		inst.visibility_range_end = 295.0 if key=="rock" else (178.0 if key=="lantern" else 64.0)
		inst.visibility_range_end_margin = 6.0
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if key in ["grass","fern"] else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		host.add_child(inst)
		clusters.append([inst,key])

func build(host: Node3D,art: Art,road: Road,ground) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 43819871
	for id in Road.PORTS:
		var indices := []
		for row in road.patches:
			if row.tag==id and row.kind=="ridge":
				indices.append(row)
		var rings := []
		var count := indices.size()
		for row in indices:
			rings.append(_ring(row.p[0],row.p[3],id,row.index))
		rings.append(_ring(indices[-1].p[1],indices[-1].p[2],id,count))
		sections[id] = rings
		for place in PLACES[id]:
			var n := int(place[0])
			var ring: Dictionary = rings[n]
			var along: Vector3 = ring.c.direction_to(rings[n+1].c)
			var side: Vector3 = ring.x.normalized()*place[1]
			var aisle: Vector3 = ring.c+side*2.78
			aisle.y = road.floor_at(aisle)
			var key := "rest%d" % alcoves.size()
			alcoves[key] = [id,n,ring.c,along,side,place[2],place[3]]
			road.stops[key] = [aisle,place[2]+" · 听铃回栈",2.06]
		for start in range(0,count,8):
			var base: Vector3 = rings[start].c
			var g := Batch.new(base)
			var wet := Batch.new(base)
			var trim := Batch.new(base)
			var group := {}
			for j in range(start,mini(start+8,count)):
				_paving(g,indices[j].strip)
				_strata(g,wet,ground,rings[j],rings[j+1])
				if j>0 and j<count-2:
					_surface_detail(trim,indices[j].p,id,j,rng)
					_furnish(g,wet,group,rings[j],rings[j+1],rng)
			var tag: String = id+"_%03d"%start
			var sector := Node3D.new()
			sector.name = "43_分岩_"+tag
			host.add_child(sector)
			var shell := g.finish(art.surface,"43_岩层_"+tag)
			shell.visibility_range_end = 420.0
			sector.add_child(shell)
			if not wet.vertices.is_empty():
				var rill := wet.finish(art.water,"43_伏流_"+tag)
				rill.visibility_range_end = 268.0
				sector.add_child(rill)
			if not trim.vertices.is_empty():
				var worn := trim.finish(art.surface,"43_磨痕_"+tag)
				worn.visibility_range_end = 102
				worn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				sector.add_child(worn)
			_cluster(sector,art,group,base,tag)
			panels.append([sector,base.lerp(rings[mini(start+8,count)].c,.5)])
	for row in ground.rail_rows:
		road.add_obstacle(row[0],row[1],row[2],"溶厅护缆")
	focus(O,art.low)

func focus(p: Vector3,low: bool) -> void:
	var cell := Vector2i(floori(p.x/32.0),floori(p.z/32.0))
	if cell==current_cell and current_low==low:
		return
	var change := current_low!=low
	current_cell = cell
	current_low = low
	var distance := 386.0 if low else 573.0
	for panel in panels:
		panel[0].visible = p.distance_squared_to(panel[1])<distance*distance
	if change:
		for cluster in clusters:
			cluster[0].visible = not low or cluster[1] in ["rock","lantern"]
