extends RefCounted

## 离线制模工具。长度单位与岛一致，UV 以米计，UV2 为材质种类及局部遮蔽。
const UP := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
enum { STONE, OAK, CANE, IRON, BRASS, JADE, CORD, FABRIC, GLOW, COAL, FOOD, BRAID }
const MORTAR := Color("#524642")
const ROCK := Color("#a08870")
const PALE := Color("#d9b68a")
const TILE := Color("#266164")
const WOOD := Color("#995431")
const BARK := Color("#5a3021")
const MAPLE := Color("#c67f42")
const BAMBOO := Color("#e8a84e")
const INK := Color("#383339")
const RUST := Color("#754432")
const TIN := Color("#605455")
const COPPER := Color("#c06b33")
const GOLD := Color("#f6bd58")
const TWINE := Color("#c99354")
const RED := Color("#ae3021")
const LIT := Color("#ffa73d")
const SAGE := Color("#597447")
const SHADOW := Color("#271922")
const P = preload("plan.gd")

class Batch:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var tags := PackedVector2Array()
	var colors := PackedColorArray()
	var idx := PackedInt32Array()

	func v(p: Vector3,n: Vector3,tex: Vector2,color: Color,category: float,occl := 1.0) -> void:
		verts.append(p)
		normals.append(n)
		uv.append(tex)
		tags.append(Vector2(category,occl))
		colors.append(color)

	func panel(a: Vector3,b: Vector3,c: Vector3,d: Vector3,tint: Color,kind: float,shade := 1.0) -> void:
		var n := (b-a).cross(d-a).normalized()
		var u := (b-a).length()
		var w := (a-d).length()
		var i := verts.size()
		v(a,n,Vector2.ZERO,tint,kind,shade)
		v(b,n,Vector2(u,0),tint,kind,shade)
		v(c,n,Vector2(u,w),tint,kind)
		v(d,n,Vector2(0,w),tint,kind)
		idx.append_array(PackedInt32Array([i,i+2,i+1,i,i+3,i+2]))

	func facet(a: Vector3,b: Vector3,c: Vector3,tint: Color,kind: float) -> void:
		var n := (b-a).cross(c-a).normalized()
		var i := verts.size()
		v(a,n,Vector2.ZERO,tint,kind)
		v(b,n,Vector2((a-b).length(),0),tint,kind)
		v(c,n,Vector2(0,(a-c).length()),tint,kind)
		idx.append_array(PackedInt32Array([i,i+2,i+1]))

	func commit() -> ArrayMesh:
		var data := []
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX] = verts
		data[Mesh.ARRAY_NORMAL] = normals
		data[Mesh.ARRAY_COLOR] = colors
		data[Mesh.ARRAY_TEX_UV] = uv
		data[Mesh.ARRAY_TEX_UV2] = tags
		data[Mesh.ARRAY_INDEX] = idx
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		return mesh

var main := Batch.new()
var fine := Batch.new()
var steam := Batch.new()
var spark := Batch.new()
var g := main
var rng := RandomNumberGenerator.new()

func _init() -> void:
	rng.seed = 604026

func tint(c: Color, amount := 0.1) -> Color:
	var gain := rng.randf_range(1-amount,1+amount)
	return Color(c.r*gain,c.g*gain,c.b*gain)

func radial(t: float) -> Vector3:
	return Vector3(sin(t),0,cos(t))

# 车旋剖面用相邻环共用顶点，锅腹和卷口保留连续的金属高光。
func lathe(p: Vector3, profile: Array, color: Color, kind: int, n := 32, smooth := true) -> void:
	var uvs := 0.0
	var perimeter: float = profile[0][0]*TAU
	if perimeter<0.05:
		perimeter = profile[1][0]*TAU
	var first := g.verts.size()
	for j in profile.size():
		var now: Array = profile[j]
		var prev: Array = profile[maxi(0,j-1)]
		var after: Array = profile[mini(profile.size()-1,j+1)]
		var dr: float = after[0]-prev[0]
		var dy: float = after[1]-prev[1]
		uvs += Vector2(now[0]-prev[0],now[1]-prev[1]).length()
		var shade := float(now[2]) if now.size()>2 else 1.0
		for k in n+1:
			var axis := radial(TAU*k/n)
			var normal := (axis*dy-UP*dr).normalized() if smooth else axis
			var i := first+j*(n+1)+k
			g.v(p+axis*now[0]+UP*now[1],normal,Vector2(perimeter*k/n,uvs),color,kind,shade)
			if k and j:
				if prev[0]>0.0001:
					g.idx.append_array(PackedInt32Array([i-n-2,i-1,i-n-1]))
				if now[0]>0.0001:
					g.idx.append_array(PackedInt32Array([i-n-1,i-1,i]))

func hoop(p: Vector3,r: float,depth: float,h: float,col: Color,kind: int,n := 36) -> void:
	var s := minf(depth*0.65,h*0.23)
	lathe(p,[[r-depth,-h/2,0.63],[r,-h/2+s],[r,h/2-s],[r-depth,h/2,0.88]],col,kind,n)

func pot(p: Vector3,r: float,h: float,col: Color,kind: int,n := 20) -> void:
	lathe(p,[[0,0],[r,0,0.74],[r,h],[0,h]],col,kind,n)

func bead(p: Vector3,r: float,h: float,col: Color,kind: int,n := 9) -> void:
	lathe(p,[[0,-h],[r*0.72,-h*0.71,0.78],[r,0],[r*0.72,h*0.71],[0,h]],col,kind,n)

func rod(a: Vector3,b: Vector3,r: float,end: float,col: Color,kind: int,n := 7,caps := false) -> void:
	var u := (b-a).normalized()
	var s := u.cross(UP if absf(u.y)<0.9 else X).normalized()
	var t := u.cross(s)
	var i := g.verts.size()
	var length_m := a.distance_to(b)
	for j in n+1:
		var v := s*cos(TAU*j/n)+t*sin(TAU*j/n)
		var normal := (v*length_m+u*(r-end)).normalized()
		var m := i+j*2
		g.v(a+v*r,normal,Vector2(0,TAU*r*j/n),col,kind,0.9)
		g.v(b+v*end,normal,Vector2(length_m,TAU*r*j/n),col,kind)
		if j:
			g.idx.append_array(PackedInt32Array([m-2,m-1,m,m,m-1,m+1]))
	if caps:
		for j in n:
			var v := s*cos(TAU*j/n)+t*sin(TAU*j/n)
			var w := s*cos(TAU*(j+1)/n)+t*sin(TAU*(j+1)/n)
			g.facet(a,a+w*r,a+v*r,col.darkened(0.15),kind)
			g.facet(b,b+v*end,b+w*end,col,kind)

# 八角削边顶面。横梁落在任意坡度时维持断面，砖缝由倒角接住阴影。
func block(p: Vector3,x: Vector3,y: Vector3,z: Vector3,col: Color,kind: int,bevel := 0.0,base := true) -> void:
	var dx := x.normalized()*bevel
	var dz := z.normalized()*bevel
	var lift := y.normalized()*bevel
	var top := p+y
	var bottom := p-y
	var rim := top-lift
	var axes := [x+z,-x+z,-x-z,x-z]
	var inset := [dx+dz,-dx+dz,-dx-dz,dx-dz]
	for j in 4:
		var a: Vector3 = axes[j]
		var b: Vector3 = axes[(j+1)%4]
		g.panel(bottom+b,bottom+a,rim+a,rim+b,col,kind,0.65 if kind==STONE else 0.84)
		if bevel>0:
			g.panel(rim+b,rim+a,top+a-inset[j],top+b-inset[(j+1)%4],col,kind)
	g.panel(top+x-dx+z-dz,top+x-dx-z+dz,top-x+dx-z+dz,top-x+dx+z-dz,col,kind)
	if base:
		g.panel(bottom-x+z,bottom-x-z,bottom+x-z,bottom+x+z,col,kind)

func beam(a: Vector3,b: Vector3,width: float,h: float,col: Color,kind := OAK,bevel := 0.0) -> void:
	var u := (b-a).normalized()
	var w := u.cross(UP if absf(u.y)<0.96 else X).normalized()
	block((a+b)*0.5,(b-a)*0.5,w.cross(u)*(h/2),w*(width/2),col,kind,bevel)

func rope(a: Vector3,b: Vector3,dip: float,r: float,col := TWINE,n := 14) -> void:
	var q := a
	for i in range(1,n+1):
		var t := float(i)/n
		var p := a.lerp(b,t)-UP*(4.0*t*(1.0-t)*dip)
		rod(q,p,r,r,col,CORD,6)
		q = p

func arch(p: Vector3,angle: float,r: float,thick: float,depth: float,rise: float,count := 13) -> void:
	var z := radial(angle)
	var x := UP.cross(z)
	var c := p+UP*rise
	var d := z*(depth*0.5)
	for j in count:
		var a := PI*(j+0.014)/count
		var b := PI*(j+0.986)/count
		var u := x*cos(a)+UP*sin(a)
		var v := x*cos(b)+UP*sin(b)
		var key := j==count/2
		var t := r+thick*(1.21 if key else 1.0)
		var col := PALE if key else tint(PALE.darkened(0.18))
		var front := d*1.15 if key else d
		g.panel(c+front+u*r,c+front+u*t,c+front+v*t,c+front+v*r,col,STONE,0.74)
		g.panel(c-d+v*r,c-d+v*t,c-d+u*t,c-d+u*r,col,STONE,0.74)
		g.panel(c+d+u*r,c+d+v*r,c-d+v*r,c-d+u*r,col.darkened(0.18),STONE)
		g.panel(c-d+u*t,c-d+v*t,c+front+v*t,c+front+u*t,col,STONE)
		for axis in [u,v]:
			g.panel(c-d+axis*r,c-d+axis*t,c+front+axis*t,c+front+axis*r,MORTAR,STONE)
	var courses := ceili(rise/thick)
	for side in [-1,1]:
		for j in courses:
			var q: Vector3 = p+x*side*(r+thick*0.5)+UP*(j+0.5)*rise/courses
			block(q,x*thick*0.5,UP*(rise/courses-0.012)*0.5,d,tint(PALE.darkened(0.24)),STONE,0.024)

func loop_handle(center: Vector3,axis: Vector3,rise: Vector3,r: float,col := TIN) -> void:
	var a := center+axis
	for j in range(1,13):
		var t := PI*j/12.0
		var b := center+axis*signf(cos(t))*pow(absf(cos(t)),0.65)+rise*pow(maxf(sin(t),0),0.61)
		rod(a,b,r,r,col,IRON,8)
		a = b

# 粒子起点在模型空间。实际网面为封闭的低模云团，在顶点着色器里膨胀、偏移和衰减。
func plume(p: Vector3,r: float,h: float,count := 7) -> void:
	for j in count:
		var phase := float(j)/count
		var c := p+radial(phase*19.0)*r*0.18
		var width := r*rng.randf_range(0.82,1.17)
		var start := steam.verts.size()
		var n := 10
		for i in 7:
			var a := PI*i/6-PI/2
			for k in n+1:
				var v := radial(TAU*k/n)*cos(a)+UP*sin(a)
				steam.v(c,v,Vector2(width,h),Color(phase,rng.randf_range(0.38,0.65),0.0),float(j)*1.772,0)
				var b := start+i*(n+1)+k
				if i and k:
					steam.idx.append_array(PackedInt32Array([b-n-2,b-1,b-n-1,b-n-1,b-1,b]))

func fire(p: Vector3,r: float) -> void:
	for j in 11:
		var scale := rng.randf_range(0.55,1.2)
		var c := p+radial(j*2.4)*r*sqrt(j/11.0)*0.85
		var first := spark.verts.size()
		var phase := rng.randf_range(0.0,TAU)
		var h := r*(1.68-0.082*j)*scale
		for k in 5:
			var f := k/4.0
			var width: float = [0.23,0.34,0.27,0.13,0.012][k]*r*scale
			for l in 7:
				var axis := radial(TAU*l/6)
				spark.v(c+axis*width+UP*f*h,axis,Vector2(f,phase),LIT,h,float(j))
				var i := first+k*7+l
				if k and l:
					spark.idx.append_array(PackedInt32Array([i-8,i-1,i-7,i-7,i-1,i]))
	for j in 13:
		var c := p+radial(j*2.4)*r*rng.randf()
		var a := spark.verts.size()
		var phase := j/13.0
		for axis in [X,-X,Z,-Z,UP*2.1,-UP*2.1]:
			spark.v(c+axis*0.019,axis.normalized(),Vector2(phase,12),LIT,r,j)
		for i in [0,2,4,2,1,4,1,3,4,3,0,4,2,0,5,1,2,5,3,1,5,0,3,5]:
			spark.idx.append(a+i)
