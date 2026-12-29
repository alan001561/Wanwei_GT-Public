extends RefCounted

## 园路的石肩、湿砌、土窝与行旅地标。所有饰面在本区网格上增层，碰撞仍在原路面。
const Land=preload("38_land.gd")
const Shade=preload("38_shade.gdshader")
const UP:=Vector3.UP
var soil:=[]
var pebbles:=[]
var gallery
var f
var land
var rng:=RandomNumberGenerator.new()

func dress(owner):
	gallery=owner
	land=owner.land
	f=owner.f
	rng.seed=381110
	var plants:=[]
	var clumps:=[]
	for item in owner.trees:
		var trunk:MeshInstance3D=item[0]
		if trunk.position.length()>44.:
			continue
		var p:=trunk.position
		var age:int=int(item[2].substr(1))
		var spread:float=[.69,1.24,.94][age]
		_patch(p,Vector2(spread,spread*1.13),Color(.057,.076,.038,.63),.021)
		_patch(p+Vector3(-.48,0,.28),Vector2(spread*1.94,spread*1.55),Color(.083,.177,.06,.38),.015)
		for k in 13:
			var radial:=Vector3(sin(k*2.4),0,cos(k*2.4))
			var offset:=radial*spread*rng.randf_range(.7,2.26)
			if _on_route(p+offset,1.):
				continue
			var size:=Vector3(rng.randf_range(.14,.49),rng.randf_range(.066,.149),rng.randf_range(.16,.31))
			clumps.append(Transform3D(Basis(UP,k*2.4).scaled(size),p+offset-UP*.031))
			if k%2==0:
				plants.append(Transform3D(Basis(UP,k*.97).scaled(Vector3.ONE*rng.randf_range(.39,.97)),p+offset))
	for k in 4:
		var center:Vector3=Land.SHOP[k]
		var rot:float=Land.ROT[k]
		_patch(center,Vector2(5.8,4.91) if k%2==0 else Vector2(4.91,5.8),Color(.065,.041,.029,.36),.029)
		for x in [-4.26,4.26]:
			for j in range(11):
				var z:float=-3.45+.67*j
				var v:=Vector3(x,0,z).rotated(UP,rot)
				_patch(center+v,Vector2(.66,.66),Color(.064,.065,.042,.63),.038)
				if j%2:
					var p:=center+v+Vector3(x*.091,0,0).rotated(UP,rot)
					var size:=Vector3(.251,.103,.268)
					clumps.append(Transform3D(Basis(UP,j*1.41).scaled(size),p-UP*.041))
		for m in [-2.48,0.,2.48]:
			var p:=center+Vector3(m,0,-1.77).rotated(UP,rot)
			_patch(p,Vector2(1.26,.91) if k%2==0 else Vector2(.91,1.26),Color(.062,.043,.028,.51),.032)
	for obj in land.barriers:
		if obj[3] in ["础石","引路灯","望桥墩","拾遗","采架立柱"]:
			_patch(obj[0],Vector2(.57,.55),Color(.071,.069,.044,.54),.037)
	# 路肩不是等宽直带。楔石向沟边逐渐减小并间断，水道旁补苔。
	for lane in land.walkways:
		var path:Array=lane[0]
		var width:float=lane[1]
		for i in range(1,path.size()):
			var a:Vector3=path[i-1]
			var b:Vector3=path[i]
			var d:=(b-a).normalized()
			var side:=d.cross(UP)
			var next:=.22
			while next<a.distance_to(b)-.41:
				var len_sl:=rng.randf_range(.31,.64)
				for sign_x:int in [-1,1]:
					var center:=a+next*d+side*sign_x*(width+.24+rng.randf_range(-.023,.072))
					if not is_finite(land.at(center)) or _in_porch(center):
						continue
					var wide:=rng.randf_range(.081,.16)
					var h:=rng.randf_range(.043,.1)
					_cobble(center,d,side,len_sl*.47,wide,h)
					var mote:=center+side*sign_x*rng.randf_range(.19,.55)
					var size:=rng.randf_range(.019,.089)
					pebbles.append(Transform3D(Basis(UP,next).scaled(Vector3(size,.041,size*.76)),mote))
					if rng.randf()<.22 and mote.length()>4.5:
						plants.append(Transform3D(Basis(UP,next*1.33).scaled(Vector3.ONE*rng.randf_range(.26,.69)),mote))
				next+=len_sl+.037
	for i in range(29):
		var t:=TAU*i/29.
		var dir:=Vector3(cos(t),0,sin(t))
		var center:=dir*rng.randf_range(14.,37.)
		if _on_route(center,1.84) or _in_porch(center) or not is_finite(land.at(center)):
			continue
		_patch(center,Vector2(2.9,2.2),Color(.093,.21,.056,.42),.014)
		for j in 14:
			var q:=center+Vector3(cos(j*2.4),0,sin(j*2.4))*rng.randf_range(.3,2.34)
			plants.append(Transform3D(Basis(UP,t*j).scaled(Vector3.ONE*rng.randf_range(.72,1.31)),q))
	owner.f.batch("herbs_1",plants,owner.local_detail,67.)
	owner.f.batch("slate_1",pebbles,owner.local_detail,39.)
	owner.f.batch("slate_1",clumps,owner.hall,72.)
	_shadows()
	_long_roofs()

func _in_porch(p:Vector3) -> bool:
	for k in Land.SHOP.size():
		var local:Vector3=(p-Land.SHOP[k]).rotated(UP,-Land.ROT[k])
		if absf(local.x)<4.46 and absf(local.z)<3.9:
			return true
	return false

func _on_route(p:Vector3,margin:float) -> bool:
	if p.length()<4.4 or absf(p.z)<3.89 or (p.z>0 and absf(p.x)<3.82):
		return true
	for lane in land.walkways:
		for i in range(1,lane[0].size()):
			var q:=Geometry3D.get_closest_point_to_segment(p,lane[0][i-1],lane[0][i])
			if q.distance_to(p)<lane[1]+margin:
				return true
	return false

func _cobble(p:Vector3,d:Vector3,v:Vector3,a:float,b:float,h:float):
	var corners:=[]
	for u in [Vector2(-1.,-.6),Vector2(-.79,-1.),Vector2(.78,-1.),Vector2(1.,-.64),Vector2(1.,.81),Vector2(.65,1.),Vector2(-.76,1.),Vector2(-1.,.61)]:
		corners.append(d*a*u.x+v*b*u.y)
	var c:=Color(.75,.74,.658)*rng.randf_range(.87,1.21)
	var top:=p+UP*h
	for i in 8:
		var q:Vector3=corners[i]
		var r:Vector3=corners[(i+1)%8]
		land.quad("step",p+q,p+r,top+r*.89,top+q*.89,c,-1,0.,1.61)
		land._draw_tri("step",top,top+q*.89,top+r*.89,c,Vector2(p.x,p.z),Vector2(p.x+q.x,p.z+q.z),Vector2(p.x+r.x,p.z+r.z))

func _patch(p:Vector3,radius:Vector2,col:Color,h:float):
	soil.append([p+UP*h,radius,col])

func _shadows():
	var m:=ShaderMaterial.new()
	m.resource_name="38_墙脚与根际"
	m.shader=Shade
	m.set_shader_parameter("fleck",load("res://districts/glass_deep/38_orchidshade/tile/38_loam.png"))
	var arr:=[]
	arr.resize(Mesh.ARRAY_MAX)
	var vertices:=PackedVector3Array()
	var uvs:=PackedVector2Array()
	var colors:=PackedColorArray()
	for item in soil:
		for k in [0,1,2,0,2,3]:
			var uv:Vector2=[Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN][k]
			var d:Vector2=(uv*2.-Vector2.ONE)*item[1]
			vertices.append(item[0]+Vector3(d.x,0,d.y))
			uvs.append(uv)
			colors.append(item[2])
	arr[Mesh.ARRAY_VERTEX]=vertices
	arr[Mesh.ARRAY_TEX_UV]=uvs
	arr[Mesh.ARRAY_COLOR]=colors
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	mesh.surface_set_material(0,m)
	var node:=MeshInstance3D.new()
	node.mesh=mesh
	node.name="38_润土"
	node.visibility_range_end=95.
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gallery.hall.add_child(node)

func _long_roofs():
	for k in land.paths.size():
		var route:PackedVector3Array=land.paths[k]
		var prev:=[]
		var seep:=[]
		var arc:=.0
		for j in route.size():
			var p:=route[j]
			if j>0:arc+=p.distance_to(route[j-1])
			if land.junction_distance(p)<31.:
				prev=[]
				seep=[]
				continue
			if p.length()<76. or (k<3 and p.distance_to(Land.GATES.values()[k][0])<22.):
				continue
			var d:=(route[mini(j+1,route.size()-1)]-route[maxi(j-1,0)]).normalized()
			var side:=d.cross(UP).normalized()
			var c:=cos(.022*arc+float(k))
			var gap:=.5+.5*sin(.04*arc)
			var ht:float=15.+(k%3)*3.5+3.1*c+10.*gap
			# 坚硬矿层形成厚拱，潮蚀软层抬成厅。按沿程长度换断面，保留路心净高。
			# 木沿悬槽的渗水段保留宽拱肋，干燥石路和木栈只剩较窄的脊线。
			var seam:=pow(.5+.5*cos(.037*arc+k*1.77+.61*sin(.011*arc)),2.3 if k%3==1 else 5.)
			ht=lerpf(ht,9.32+.61*c,seam)
			var r:=19.+.95*sin(.031*arc)-4.8*seam
			var row:=[]
			for f2 in [Vector2(-1.,-.21),Vector2(-1.14,.46),Vector2(-.81,.79),Vector2(-.5,.97),Vector2(.11,1.05),Vector2(.58,1.),Vector2(.84,.83),Vector2(1.12,.52),Vector2(1.05,-.18)]:
				# 悬槽一侧的滴水岩随槽收进，另一岸仍是宽阔的冲刷面。
				var span:=minf(r,12.7+1.1*sin(.044*arc)) if k%3==1 and f2.x>.1 else r
				var q:Vector3=p+side*span*f2.x+UP*(ht*f2.y+.97*cos(j+f2.x*6.))
				q.x=clampf(q.x,-2047.98,2047.98)
				q.z=clampf(q.z,-2047.98,2047.98)
				row.append(q)
			if not prev.is_empty():
				for i in 8:
					var light:=.71+.12*cos(float(i)*1.65+k)
					var tint:=Color(.65,.76,.81)*light
					if k%3==1:tint=Color(.49,.71,.67)*light
					if k%3==2:tint=Color(.77,.685,.556)*light
					land.quad("chasm",prev[i],prev[i+1],row[i+1],row[i],tint,-1,arc,.11)
			prev=row
			# 东口引渠是一道带木沿的悬槽，南线用断续矮石槛泄水，西线保持自然石岸。
			var w:float=Land.WIDTH[k]+.31*sin(arc*.039+k)
			var lip:=p+side*(w-.12)
			var edge:=[]
			if k%3==1:
				for pt in [Vector2(0.,-.12),Vector2(0.,.62),Vector2(.14,.62),Vector2(.14,.51),Vector2(.75,.51),Vector2(.75,.62),Vector2(.89,.62),Vector2(.89,-.11)]:
					edge.append(lip+side*pt.x+UP*pt.y)
				if not seep.is_empty():
					for i in 7:
						land.quad("brook" if i==3 else "cedar",seep[i],seep[i+1],edge[i+1],edge[i],Color(.91,.86,.75),-1,arc,.63)
				seep=edge
			elif k%3==2:
				edge=[lip-UP*.14,lip+UP*.28,lip+UP*.28+side*.28,lip+side*.28-UP*.14]
				if not seep.is_empty() and j%6!=0:
					for i in 3:
						land.quad("gneiss",seep[i],seep[i+1],edge[i+1],edge[i],Color(.83,.87,.73),-1,arc,.54)
				seep=edge
