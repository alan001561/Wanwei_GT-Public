extends RefCounted

## 从冲积扇和三个汇流坪的坡脚接出石岸。按真实弯路截出通道，在路基以下接拢。
const UP:=Vector3.UP
const WIDE:=[0.,3.2,7.4,13.,21.,27.,34.,43.,55.,67.,77.,90.,107.,124.]
const HIGH:=[-.86,-.4,.35,.88,3.7,5.32,10.,12.2,18.,25.2,27.8,39.9,54.,72.]
const NARROW:=[0.,2.4,4.6,7.5,12.,15.4,20.6,24.5,30.2,38.6,46.]
const LOW:=[-.41,-.56,.1,.76,1.9,4.2,6.1,11.5,18.,27.,40.]
const LIGHT:=[Color(.74,.83,.72),Color(.72,.81,.87),Color(.62,.8,.71),Color(.84,.72,.59)]
var routes:=[]
var land

func _segments(center:Vector3,limit:float):
	routes.clear()
	for k in land.paths.size():
		var path:PackedVector3Array=land.paths[k]
		for i in range(1,path.size()):
			if path[i].distance_to(center)>limit:continue
			routes.append([Vector2(path[i-1].x,path[i-1].z),Vector2(path[i].x,path[i].z)])

func _width(p:Vector3) -> float:
	var xz:=Vector2(p.x,p.z)
	var margin:=30.*30.
	for pair in routes:
		var nearest:=Geometry2D.get_closest_point_to_segment(xz,pair[0],pair[1])
		margin=minf(margin,xz.distance_squared_to(nearest))
	return sqrt(margin)

func _section(center:Vector3,edge:Vector3,kind:int) -> PackedVector3Array:
	var row:=PackedVector3Array()
	row.append(edge)
	var vec:=edge-center
	var ray:=Vector3(vec.x,0.,vec.z).normalized()
	var theta:=atan2(ray.z,ray.x)
	var wide:=kind==0
	var radii:Array=WIDE if wide else NARROW
	var levels:Array=HIGH if wide else LOW
	var line:=.92+.067*cos(theta*7.+kind)+.034*sin(theta*11.)
	for j in range(1,radii.size()):
		var progress:float=radii[j]/radii[-1]
		var scale:float=line+.027*sin(theta*7.+j*.76)
		var p:Vector3=edge+ray*radii[j]*scale
		var margin:=_width(p)
		var skirt:=smoothstep(9.,21.5 if wide else 17.7,margin)
		var fold:=sin(theta*13.+j*.92)+.56*cos(theta*23.-.25*j)
		var y:float=levels[j]+fold*(.34+progress*3.4)+levels[j]*.085*cos(theta*5.+kind)
		var below:float=-.52-smoothstep(.16,1.,progress)*(8.7 if wide else 6.)
		y=lerpf(below,y,skirt)
		# 母树坡在前，北部背岩只从三层果台后侧抬升。
		if wide and p.z< -47.:
			var behind:=smoothstep(67.,79.,absf(p.x))
			var under:=maxf(-.89,(-p.z-51.)*.257-.6)
			y=lerpf(minf(y,under),y,maxf(behind,smoothstep(126.,151.,-p.z)))
		p.y=center.y+y
		row.append(p)
	return row

func _ceiling(center:Vector3,edge:Vector3,kind:int) -> PackedVector3Array:
	var dir:=edge-center
	var theta:=atan2(dir.z,dir.x)
	var radial:=Vector3(dir.x,0.,dir.z).normalized()
	var roof:=PackedVector3Array()
	for k in 7:
		var u:=k/6.
		var wave:=sin(8.*theta+u*6.)*2.6+cos(15.*theta-u*2.)*1.13
		var h:=45.2+kind*1.76-9.*u*u+wave*u
		roof.append(center+radial*(69.*u)+UP*h)
	return roof

func wrap(terrain):
	land=terrain
	for k in land.skirts.size():
		var center:Vector3=land.skirts[k][0]
		var rim:PackedVector3Array=land.skirts[k][1]
		_segments(center,241. if k==0 else 101.)
		var prev:=PackedVector3Array()
		var last_roof:=PackedVector3Array()
		var count:=rim.size()*3
		for i in range(count+1):
			var segment:=int(i/3)%rim.size()
			var edge:=rim[segment].lerp(rim[(segment+1)%rim.size()],float(i%3)/3.)
			var row:=_section(center,edge,k)
			var roof:=_ceiling(center,edge,k) if k!=0 else PackedVector3Array()
			if i>0:
				for j in range(1,row.size()):
					var mat:="moss" if j<4 else "gneiss" if j<7 else "chasm"
					var col:Color=LIGHT[k]*clampf(.96-.027*j+.063*sin(i*.367+j*.76),.57,1.)
					land.quad(mat,prev[j-1],row[j-1],row[j],prev[j],col,-1,j*3.2,.18 if j<6 else .083)
				for j in range(1,roof.size()):
					land.quad("chasm",last_roof[j-1],roof[j-1],roof[j],last_roof[j],LIGHT[k]*.71,-1,j*11.,.11)
			prev=row
			last_roof=roof
