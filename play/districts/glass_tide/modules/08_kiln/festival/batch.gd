extends RefCounted

# 同一表面内合并彩绘几何。传入顺序按外法线，索引使用引擎顺时针。
var points := PackedVector3Array()
var normals := PackedVector3Array()
var shades := PackedColorArray()
var indices := PackedInt32Array()
var texcoords := PackedVector2Array()

func tri(a: Vector3,b: Vector3,c: Vector3,t: Color) -> void:
	var n := (b-a).cross(c-a).normalized()
	if n.is_zero_approx(): return
	var k := points.size()
	points.append_array(PackedVector3Array([a,b,c]))
	normals.append_array(PackedVector3Array([n,n,n]))
	shades.append_array(PackedColorArray([t,t,t]))
	indices.append_array(PackedInt32Array([k,k+2,k+1]))

func quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,t: Color,top := Color(-1,0,0)) -> void:
	var n := (c-a).cross(d-b).normalized()
	if n.is_zero_approx(): return
	var k := points.size()
	if top.r<0: top=t
	points.append_array(PackedVector3Array([a,b,c,d]))
	normals.append_array(PackedVector3Array([n,n,n,n]))
	shades.append_array(PackedColorArray([t,t,top,top]))
	indices.append_array(PackedInt32Array([k,k+2,k+1,k,k+3,k+2]))

func surface(parent: Node3D,label: String,mat: Material) -> MeshInstance3D:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=points
	a[Mesh.ARRAY_NORMAL]=normals
	a[Mesh.ARRAY_COLOR]=shades
	a[Mesh.ARRAY_INDEX]=indices
	if not texcoords.is_empty(): a[Mesh.ARRAY_TEX_UV]=texcoords
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	mesh.surface_set_material(0,mat)
	var node := MeshInstance3D.new()
	node.name=label
	node.mesh=mesh
	parent.add_child(node)
	return node

func spin(p: Vector3,profile: Array,colors: Array,sides: int,rough:=0.0,lean:=Vector3.ZERO) -> void:
	var prev := PackedVector3Array()
	for j in profile.size():
		var row := PackedVector3Array()
		var r: float = profile[j][0]
		var y: float = profile[j][1]
		for i in sides:
			var t := i*TAU/sides
			var radius := r*(1+rough*(0.7*sin(5*t+p.x)+0.3*cos(7*t+y*0.35)))
			row.append(p+Vector3(radius*cos(t),y,radius*sin(t))+lean*y)
		if j>0:
			var color: Color = colors[(j-1)%colors.size()]
			for i in sides:
				var shade := color.darkened(0.038*(1+sin(1.89*i+j*0.47)))
				if r==0: tri(prev[i-1],row[i],prev[i],shade)
				elif profile[j-1][0]==0: tri(prev[i],row[i-1],row[i],shade)
				else: quad(prev[i],prev[i-1],row[i-1],row[i],shade.darkened(0.09),shade)
		prev=row

# 让截面沿切线连续平移，弯椒、锅耳、面条和拱形栏杆均可有锥度。
func sweep(path: Array,radii: Array,col: Color,sides:=7,end:=Color(-1,0,0),caps:=true) -> void:
	var prev := PackedVector3Array()
	var x := Vector3.ZERO
	if end.r<0: end=col
	for j in path.size():
		var dir: Vector3 = (path[mini(path.size()-1,j+1)]-path[maxi(0,j-1)]).normalized()
		if j==0: x=dir.cross(Vector3.UP if absf(dir.y)<0.92 else Vector3.RIGHT).normalized()
		else: x=(x-dir*x.dot(dir)).normalized()
		var y := dir.cross(x)
		var row := PackedVector3Array()
		var r: float = radii[mini(j,radii.size()-1)]
		for i in sides:
			var a := i*TAU/sides
			row.append(path[j]+r*(x*cos(a)+y*sin(a)))
		var tint := col.lerp(end,j/float(path.size()-1))
		for i in sides:
			if j>0:
				var shade := tint.darkened(0.066*(1+cos(i*TAU/sides)))
				quad(prev[i-1],prev[i],row[i],row[i-1],shade.darkened(0.055),shade)
			if caps and j==0: tri(path[j],row[i],row[i-1],col)
			if caps and j==path.size()-1: tri(path[j],row[i-1],row[i],end)
		prev=row

func rod(a: Vector3,b: Vector3,r: float,tint: Color,sides:=6) -> void:
	sweep([a,b],[r],tint,sides)

func bead(p: Vector3,r: float,tint: Color,n:=8) -> void:
	spin(p,[[0,-r],[r*0.81,-r*0.58],[r,0],[r*0.81,r*0.58],[0,r]],
		[tint.darkened(0.22),tint.darkened(0.09),tint,tint.lightened(0.12)],n)
