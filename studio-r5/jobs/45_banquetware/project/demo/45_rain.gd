extends Node3D
## 每根落水都有三棱截面和收尖，避开屋顶下的脚下区域。只随演示镜头启用。
var drops: MultiMeshInstance3D
var drips: MultiMeshInstance3D
var shelters: Array=[]
var lines: Array=[]
var time:=0.
var covered:=false
var active:=false
var weather_position:=Vector3.INF
var count:=0
const RING := Vector3(0,22,-211)
const HOME := Vector3(8192,-228,-8192)

func _rays(art,n:int,title:String) -> MultiMeshInstance3D:
	var stream:=SurfaceTool.new()
	stream.begin(Mesh.PRIMITIVE_TRIANGLES)
	stream.set_material(art.material("mist"))
	for k in 3:
		var a:=k*TAU/3.
		var b:=a+TAU/3.
		var p:=Vector3(cos(a)*.0034,0.,sin(a)*.0034)
		var q:=Vector3(cos(b)*.0034,0.,sin(b)*.0034)
		for pt in [p,q,Vector3(-.021,.167,0),q,p,Vector3(0,-.018,0)]:
			stream.set_color(Color("abcfcc"))
			stream.set_uv(Vector2((k+.2)/3.,pt.y*4.))
			stream.add_vertex(pt)
	stream.generate_normals()
	var item:=MultiMeshInstance3D.new()
	item.name=title
	item.multimesh=MultiMesh.new()
	item.multimesh.transform_format=MultiMesh.TRANSFORM_3D
	item.multimesh.mesh=stream.commit()
	item.multimesh.instance_count=n
	item.multimesh.visible_instance_count=0
	item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(item)
	return item

func build(yard):
	position=HOME
	drops=_rays(yard.art,192,"45_Rainfall")
	drips=_rays(yard.art,72,"45_Gutter")
	for item in yard.yard.roofs:
		var center: Vector3=yard.art.vec(item[0])
		var w:=Vector2(item[1][0],item[1][1])
		shelters.append([center,Rect2(Vector2(center.x,center.z)-w,w*2.)])
	for k in range(1,6):
		var pos: Vector3=yard.art.vec(yard.yard.kitchens[k].site)
		var line: MeshInstance3D=yard.art.show_piece(self,"45_entry_rainline",pos+Vector3(0,0,3.3))
		lines.append(line)
	visible=false

func under_roof(p:Vector3) -> bool:
	var pt:=Vector2(p.x,p.z)
	if absf(pt.distance_to(Vector2(0,-211))-76.)<10.51:
		return true
	for item in shelters:
		if item[0].y>=p.y-1. and item[1].has_point(pt):
			return true
	return false

func weather(here:Vector3,delta:float,rain:float,low:bool):
	active=rain>.12
	visible=active
	covered=under_roof(here)
	if not active:
		count=0
		return
	time+=delta
	var limit:=64 if low else 192
	drops.position=here
	count=0
	for j in limit:
		var h:=fposmod(j*3.778-time*(8.03+.43*(j%5)),6.48)
		var r:=.67+6.54*sqrt(float((j*137)%193)/193.)
		var p:=Vector3(cos(j*2.38)*r-h*.13,h,sin(j*2.38)*r)
		if not under_roof(here+Vector3(p.x,0.,p.z)):
			drops.multimesh.set_instance_transform(count,Transform3D(Basis.IDENTITY,p))
			count+=1
	drops.multimesh.visible_instance_count=count
	var n:=0
	for item in shelters:
		var center: Vector3=item[0]
		if center.distance_squared_to(here)>23.*23. or n>=72:
			continue
		var rect: Rect2=item[1]
		var total:=9 if low else 23
		for j in total:
			var h:=fposmod(2.397*j-time*5.64,3.19)
			var offset:=Vector3((float(j%7)/6.-.5)*rect.size.x*.87,h,rect.size.y*.51)
			drips.multimesh.set_instance_transform(n,Transform3D(Basis.IDENTITY,center+offset))
			n+=1
			if n>=72:
				break
	drips.multimesh.visible_instance_count=n
	for line in lines:
		line.visible=not low and line.position.distance_squared_to(here)<61.*61.
