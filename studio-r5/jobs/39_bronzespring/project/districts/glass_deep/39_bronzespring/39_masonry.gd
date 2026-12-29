extends RefCounted

# 以施工原点附近的相对顶点构建面片，避免在 12 公里坐标进行 UV 差分。
var mats:Dictionary={}
var pivot:=Vector3.ZERO
var tri_count:=0
var vertex_count:=0

func _init(at:=Vector3.ZERO) -> void:
	pivot=at

func triangle(m:String,a:Vector3,b:Vector3,c:Vector3,hint:Vector3,ta:Vector2,tb:Vector2,tc:Vector2) -> void:
	var n:Vector3=(c-a).cross(b-a)
	if n.length_squared()<.0000000000001:return
	if n.dot(hint)<0.:
		var p:=c
		c=b
		b=p
		var t:=tc
		tc=tb
		tb=t
		n= -n
	n=n.normalized()
	var s:=tb-ta
	var t:=tc-ta
	var determinant:=s.cross(t)
	var tangent:=((b-a)*t.y-(c-a)*s.y)
	if determinant<0.:tangent= -tangent
	if tangent.length_squared()<.00000000001:tangent=b-a
	tangent=tangent.normalized()
	var d:=1. if determinant<=0. else -1.
	if not mats.has(m):
		mats[m]=[PackedVector3Array(),PackedVector3Array(),PackedFloat32Array(),PackedVector2Array()]
	var arr:Array=mats[m]
	arr[0].append(a-pivot)
	arr[0].append(b-pivot)
	arr[0].append(c-pivot)
	for i in 3:
		arr[1].append(n)
		arr[2].append(tangent.x)
		arr[2].append(tangent.y)
		arr[2].append(tangent.z)
		arr[2].append(d)
	arr[3].append(ta)
	arr[3].append(tb)
	arr[3].append(tc)
	tri_count+=1
	vertex_count+=3

func quad(m:String,a:Vector3,b:Vector3,c:Vector3,d:Vector3,n:Vector3,unit:=1.,u:=0.,v:=0.) -> void:
	var s:float=(a.distance_to(b)+c.distance_to(d))*.5/unit
	var t:float=(a.distance_to(d)+c.distance_to(b))*.5/unit
	triangle(m,a,b,c,n,Vector2(u,v),Vector2(u+s,v),Vector2(u+s,v+t))
	triangle(m,a,c,d,n,Vector2(u,v),Vector2(u+s,v+t),Vector2(u,v+t))

func floor_tri(m:String,a:Vector3,b:Vector3,c:Vector3,unit:=2.4) -> void:
	triangle(m,a,b,c,Vector3.UP,Vector2(a.x,a.z)/unit,Vector2(b.x,b.z)/unit,Vector2(c.x,c.z)/unit)

func slab(m:String,p:Vector3,size:Vector3,yaw:=.0,cut:=.027) -> void:
	var h:=Vector3.UP*size.y
	var x:=size.x*.5
	var z:=size.z*.5
	var r:=minf(cut,minf(x,z)*.4)
	var rot:=Basis(Vector3.UP,yaw)
	var rim:Array[Vector3]=[]
	for w in [Vector3(-x+r,0,-z),Vector3(x-r,0,-z),Vector3(x,0,-z+r),Vector3(x,0,z-r),Vector3(x-r,0,z),Vector3(-x+r,0,z),Vector3(-x,0,z-r),Vector3(-x,0,-z+r)]:
		rim.append(rot*w)
	for j in 8:
		var start:=rim[j]
		var end:=rim[(j+1)%8]
		var scale_factor:=1.-minf(.056,r*.48/minf(x,z))
		var u:=p+start*scale_factor+h
		var v:=p+end*scale_factor+h
		var b:=p+start+h*.79
		var c:=p+end+h*.79
		quad(m,p+start,p+end,c,b,start+end,.88)
		quad(m,b,c,v,u,(start+end).normalized()+Vector3.UP,.88)
		floor_tri(m,p+h,u,v,1.09)

func rod(m:String,a:Vector3,b:Vector3,r:float,segments:=6,end_radius:=-1.) -> void:
	var dir:=(b-a).normalized()
	if dir.is_zero_approx():return
	var u:=dir.cross(Vector3.UP if absf(dir.y)<.96 else Vector3.RIGHT).normalized()
	var v:=u.cross(dir)
	if end_radius<0:end_radius=r
	for i in range(segments):
		var l:float=TAU*i/segments
		var k:float=TAU*(i+1)/segments
		var axis0:=u*cos(l)+v*sin(l)
		var axis1:=u*cos(k)+v*sin(k)
		quad(m,a+axis0*r,b+axis0*end_radius,b+axis1*end_radius,a+axis1*r,axis0+axis1,maxf(.19,3.*r))
		triangle(m,b,b+axis0*end_radius,b+axis1*end_radius,dir,Vector2(.5,.5),Vector2(cos(l),sin(l)),Vector2(cos(k),sin(k)))
		triangle(m,a,a+axis0*r,a+axis1*r,-dir,Vector2(.5,.5),Vector2(cos(l),sin(l)),Vector2(cos(k),sin(k)))

func annulus(m:String,o:Vector3,r:Vector2,inner:float,y:float,count:=48,flute:=.0,offset:=.0) -> void:
	for i in range(count):
		var pts:Array[Vector3]=[]
		for t in [i,i+1]:
			var a:=TAU*float(t)/count+offset
			var basis:=Vector3(r.x*sin(a),0,r.y*cos(a))*(1.+flute*cos(5*a))
			pts.append(o+basis+Vector3.UP*y)
			pts.append(o+basis*inner+Vector3.UP*y)
		quad(m,pts[0],pts[2],pts[3],pts[1],Vector3.UP,1.08)

func terrace(m:String,o:Vector3,r:Vector2,y0:float,y1:float,inner:float,count:=32,roughness:=.07,seed_value:=.0) -> void:
	for i in range(count):
		var verts:Array[Vector3]=[]
		for k in [i,i+1]:
			var a:=TAU*float(k)/count
			var shape:=1.+roughness*(.67*cos(5*a+seed_value)+.233*sin(9*a+seed_value)+.211*cos(13*a))
			var off:=Vector3(r.x*sin(a),0,r.y*cos(a))*shape
			verts.append(o+off+Vector3.UP*y0)
			verts.append(o+off*(1.+roughness*.21)+Vector3.UP*lerpf(y0,y1,.82))
			verts.append(o+off*.988+Vector3.UP*y1)
			verts.append(o+off*inner+Vector3.UP*y1)
			verts.append(o+off*inner+Vector3.UP*y0)
		for j in range(4):
			var hint:Vector3=verts[2]-o-Vector3.UP*y1
			if j==1:hint=hint.normalized()+Vector3.UP
			if j==2:hint=Vector3.UP
			if j==3:hint= -hint
			quad(m,verts[j],verts[j+5],verts[j+6],verts[j+1],hint,1.84)

func finish(parent:Node3D,lib,name:String,range_end:=.0) -> MeshInstance3D:
	var mesh:=ArrayMesh.new()
	mesh.resource_name="39_"+name
	for id in mats:
		var arrays: Array=[]
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=mats[id][0]
		arrays[Mesh.ARRAY_NORMAL]=mats[id][1]
		arrays[Mesh.ARRAY_TANGENT]=mats[id][2]
		arrays[Mesh.ARRAY_TEX_UV]=mats[id][3]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		mesh.surface_set_material(mesh.get_surface_count()-1,lib.material(id))
		mesh.surface_set_name(mesh.get_surface_count()-1,"39_"+id)
	var node:=MeshInstance3D.new()
	node.mesh=mesh
	node.name=mesh.resource_name
	node.position=pivot
	node.visibility_range_end=range_end
	node.visibility_range_end_margin=6. if range_end>0 else .0
	parent.add_child(node)
	mats.clear()
	return node
