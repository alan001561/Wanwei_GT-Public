extends RefCounted

# 局部批次。不同表面共用着色器，以顶点色、釉带与切面控制局部变化。
const CLAY := 0
const GLAZE := 1
const TIMBER := 2
const LIGHT := 3
const LEAF := 4
const FOAM := 5
const WING := 6
const STEAM := 7
const LACE := 8
const CLOTH := 9
const SIGNAL := 10
const RUSH := 11
const PINE := Color("174753")
const JADE := Color("46bcaa")
const IVORY := Color("ffefbc")
const INK := Color("193746")
const AMBER := Color("ff9c34")
const MINT := Color("83f7df")
const TEAK := Color("9f613b")
const BARK := Color("5b382d")
var surface := SurfaceTool.new()

func _init() -> void:
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)

func point(p: Vector3,c: Color,kind: int,w := 1.0) -> void:
	surface.set_color(c)
	surface.set_uv(Vector2(kind,w))
	surface.add_vertex(p)

func tri(a: Vector3,b: Vector3,c: Vector3,col: Color,kind := 0) -> void:
	point(a,col,kind)
	point(b,col,kind)
	point(c,col,kind)

func quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,col: Color,kind := 0) -> void:
	tri(a,b,c,col,kind)
	tri(a,c,d,col,kind)

func finish(parent: Node3D,label: String,material: Material,origin := Vector3.ZERO) -> MeshInstance3D:
	surface.generate_normals()
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = surface.commit()
	node.position = origin
	node.material_override = material
	parent.add_child(node)
	return node

func stave(a: Vector3,b: Vector3,r: float,end_r: float,col: Color,kind := TIMBER,sides := 7,caps := true) -> void:
	var axis := (b-a).normalized()
	var u := axis.cross(Vector3.FORWARD if absf(axis.z)<0.85 else Vector3.UP).normalized()
	var v := u.cross(axis)
	var prev := u
	for i in range(1,sides+1):
		var t := TAU*i/sides
		var now := u*cos(t)+v*sin(t)
		var tone := col.lightened(0.055*(i%3))
		quad(a+prev*r,a+now*r,b+now*end_r,b+prev*end_r,tone,kind)
		if caps:
			tri(b,b+prev*end_r,b+now*end_r,tone,kind)
			tri(a,a+now*r,a+prev*r,col,kind)
		prev = now

# 每段轮廓由半径、相对高度定义。缩口、回折和内壁同一圈对齐。
func turn(p: Vector3,profile: Array,colors: Array,kind := GLAZE,n := 16) -> void:
	for k in range(1,profile.size()):
		var a: Vector2 = profile[k-1]
		var b: Vector2 = profile[k]
		var col: Color = colors[(k-1)%colors.size()]
		var u := Vector3.RIGHT
		for j in range(1,n+1):
			var t := TAU*j/n
			var v := Vector3(cos(t),0,sin(t))
			quad(p+u*a.x+Vector3.UP*a.y,p+v*a.x+Vector3.UP*a.y,
				p+v*b.x+Vector3.UP*b.y,p+u*b.x+Vector3.UP*b.y,col,kind)
			u = v

func vessel(p: Vector3,s: float,lid := true) -> void:
	turn(p,[Vector2(0.23,0)*s,Vector2(0.28,0.07)*s,Vector2(0.39,0.43)*s,
		Vector2(0.335,0.62)*s,Vector2(0.22,0.71)*s,Vector2(0.24,0.78)*s,
		Vector2(0.17,0.78)*s,Vector2(0.18,0.6)*s],[BARK,PINE,JADE,Color("8acfb3"),PINE,IVORY,INK])
	if lid:
		turn(p,[Vector2(0.29,0.76)*s,Vector2(0.09,0.855)*s,Vector2(0.04,0.90)*s],[Color("b34828"),AMBER],CLAY)

func mass(p: Vector3,r: Vector3,col: Color,phase: float,kind := CLAY,n := 8) -> void:
	var base: Array[Vector3] = []
	for j in range(4):
		var ring: Array[Vector3] = []
		var y: float = [-0.94,-0.36,0.5,0.86][j]
		var radius: float = [0.54,1.0,0.86,0.51][j]
		for i in range(n):
			var a := TAU*i/n+phase+j*0.17
			var d := radius*(1.0+0.14*sin(3*a+phase)+0.06*cos(5*a))
			ring.append(p+Vector3(cos(a)*d+0.13*y,y+0.089*sin(a*2.0+phase),sin(a)*d)*r)
		for i in range(n):
			var k := (i+1)%n
			if j == 0:
				tri(ring[k],ring[i],p-Vector3.UP*r.y,col.darkened(0.24),kind)
			else:
				var tone := col.darkened(0.08*(3-j)).lightened(0.035*sin(i*2.2+phase)+0.035)
				quad(base[i],base[k],ring[k],ring[i],tone,kind)
			if j == 3:
				tri(ring[i],ring[k],p+Vector3.UP*r.y,col.lightened(0.13),kind)
		base = ring

func rope(a: Vector3,b: Vector3,sag: float,r: float,col: Color) -> void:
	var prev := a
	for i in range(1,7):
		var t := i/6.0
		var q := a.lerp(b,t) - Vector3.UP*(4.0*t*(1-t)*sag)
		stave(prev,q,r,r,col,CLAY,5,false)
		prev = q

func gull(p: Vector3,s: float) -> void:
	for side in [-1.0,1.0]:
		var bend := p+Vector3(0.57*side,0.3,0.03)*s
		var tip := p+Vector3(1.2*side,0.08,0.26)*s
		var tail := p+Vector3(0,0,0.29)*s
		point(p,IVORY,WING,0)
		point(bend,Color.WHITE,WING,0.4)
		point(tail,Color("e0eee5"),WING,0)
		point(tail,IVORY,WING,0)
		point(bend,Color.WHITE,WING,0.4)
		point(tip,INK,WING,1)
	tri(p,p+Vector3(0.09,0.07,0.22)*s,p+Vector3(0,0,-0.22)*s,AMBER,WING)

func surf(p: Vector3,rx: float,rz: float,start: float,span: float,width: float) -> void:
	var last := Vector3.ZERO
	var prev := Vector3.ZERO
	for j in range(25):
		var t := start+span*j/24
		var d := Vector3(cos(t),0,sin(t))
		var q := p+d*Vector3(rx,0,rz)+d*(0.28*sin(6*t)+0.13*cos(13*t))
		var b := q+d*width*(0.56+0.43*sin(j*1.7))
		if j != 0 and j%9 != 0:
			quad(last,q,b,prev,Color("d6fff2") if j%3 else Color("9ddccc"),FOAM)
		last = q
		prev = b
