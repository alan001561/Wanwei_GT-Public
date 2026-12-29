extends RefCounted
# 可直接改截面与控制点的小件。米制、Y 向上，和原件共享 5×5 图集及顶点材质编号。
var xyz:=PackedVector3Array()
var normals:=PackedVector3Array()
var uv:=PackedVector2Array()
var colors:=PackedColorArray()

func face(a:Vector3,b:Vector3,c:Vector3,material:int,value:=1.) -> void:
	var n:=(b-a).cross(c-a)
	if n.length_squared()<1.e-15:return
	n=n.normalized()
	var axis:=n.abs().max_axis_index()
	var shade:=Color(value,value,value,float(material)/32.)
	for p in [a,c,b]:
		xyz.append(p)
		normals.append(n)
		colors.append(shade)
		uv.append(Vector2(p[(axis+1)%3],p[(axis+2)%3])*1.85+Vector2(.347,.295))

func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,material:int,value:=1.) -> void:
	face(a,b,c,material,value)
	face(a,c,d,material,value)

func turn(p:Vector3,profile:Array,mat:int,segments:=24,shade:=1.,arc:=TAU,start:=0.) -> void:
	for j in segments:
		var alpha:=start+arc*float(j)/segments
		var beta:=start+arc*float(j+1)/segments
		var u:=Vector3(cos(alpha),0,sin(alpha))
		var v:=Vector3(cos(beta),0,sin(beta))
		for i in range(1,profile.size()):
			var a:Vector3=p+Vector3.UP*profile[i-1][1]
			var b:Vector3=p+Vector3.UP*profile[i][1]
			quad(a+u*profile[i-1][0],b+u*profile[i][0],b+v*profile[i][0],a+v*profile[i-1][0],mat,shade)

func hoop(p:Vector3,r:float,wire:float,mat:int,n:=20) -> void:
	var section:=[]
	for i in 7:
		var angle:=TAU*i/6.
		section.append([r+wire*cos(angle),wire*sin(angle)])
	turn(p,section,mat,n)

func rod(a:Vector3,b:Vector3,r:float,mat:int,tip:=-1.,sides:=8,shade:=1.) -> void:
	var z:=(b-a).normalized()
	if z.is_zero_approx():return
	var x:=z.cross(Vector3.UP if absf(z.y)<.92 else Vector3.RIGHT).normalized()
	var y:=z.cross(x)
	var radius:=tip if tip>=0 else r
	var prev:=x
	for j in sides:
		var alpha:=TAU*(j+1.)/sides
		var v:=x*cos(alpha)+y*sin(alpha)
		quad(a+prev*r,a+v*r,b+v*radius,b+prev*radius,mat,shade)
		face(a,a+v*r,a+prev*r,mat,shade)
		face(b,b+prev*radius,b+v*radius,mat,shade)
		prev=v

func twig(a:Vector3,b:Vector3,count:int,reverse:=false) -> void:
	rod(a,b,.014,6,.006)
	var tangent:=(b-a).normalized()
	var side:=Vector3.UP.cross(tangent).normalized()
	for i in count:
		var p:=a.lerp(b,(i+.35)/count)
		var tip:=p+tangent*(.195+.035*cos(i*2.8))+side*(.14 if i%2 else -.14)+Vector3.UP*(.033+.021*sin(i*1.74))
		var cross_axis:=Vector3.UP.cross(tip-p).normalized()*.058
		var center:=(p+tip)*.5+Vector3.UP*.029
		var vein:=center+Vector3.UP*.012
		for s in [-1.,1.]:
			var rim:Vector3=center+s*cross_axis
			quad(p,rim,tip,vein,9,(1.07 if reverse else .84)+.052*s)
		rod(p,vein,.0027,11,.0015,4,.73)
		rod(vein,tip,.0015,11,.0006,4,.71)
		if i%3==0:turn(p,[[0,0],[.022,.016],[.02,.036],[0,.047]],10,7)

func dish(p:Vector3,glaze:int,r:=1.) -> void:
	var profile:=[]
	for pair in [[0,0],[.173,0],[.187,.023],[.267,.052],[.291,.088],[.27,.103],[.192,.054],[0,.054]]:
		profile.append([pair[0]*r,pair[1]*r])
	turn(p,profile,glaze,24)
	hoop(p+Vector3.UP*.099*r,.276*r,.008*r,7)

func knot(p:Vector3,mat:int,size:float) -> void:
	for s in [-1.,1.]:
		var prev:=p
		for i in 12:
			var t:=TAU*(i+1.)/12.
			var v:=p+Vector3(s*.076*(1.-cos(t)),.044*sin(t)+.016*(1.-cos(t)),.024*sin(t))*size
			rod(prev,v,.012*size,mat,-1,5)
			prev=v
		rod(p,p+Vector3(.071*s,-.158,.027)*size,.015*size,mat,.009*size,6)
	turn(p,[[0,-.023*size],[.034*size,0],[0,.029*size]],mat,9)

func finish(id:String,stone:ShaderMaterial) -> ArrayMesh:
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=xyz
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_COLOR]=colors
	var model:=ArrayMesh.new()
	model.resource_name="41_"+id
	model.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	model.surface_set_material(0,stone)
	return model
