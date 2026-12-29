extends RefCounted

## 可见食材完全由当前工位和进度还原。不引入单独的产量、时钟或领料入口。
const Batch := preload("res://districts/glass_deep/43_hearthwheel/43_batch.gd")
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
var stations := {}
var lids := {}

func _grain(b: Batch,p: Vector3,angle: float,tone: float) -> void:
	var long := X.rotated(U,angle)*.021
	var width := Z.rotated(U,angle)*.008
	var ridge := U*.008
	b.top(p-long,p+width,p+long,p+ridge,11,tone)
	b.top(p+long,p-width,p-long,p+ridge,11,tone*.952)

func _mortar(b: Batch) -> void:
	# 臼内坡壁下的糯米环，给铁靴及其箍圈留 16 毫米径向空隙。
	for j in 36:
		var a := X.rotated(U,j*TAU/36)
		var c := X.rotated(U,(j+1)*TAU/36)
		b.top(a*.155-U*.016,a*.257,c*.257,c*.155-U*.016,11,.947+.056*sin(j))
		b.quad(c*.155-U*.016,c*.155-U*.052,a*.155-U*.052,a*.155-U*.016,11,.81)
	for j in 135:
		var angle := j*2.399963
		var d := .18+.064*fposmod(j*.411,1.0)
		var p := X.rotated(U,angle)*d+U*((d-.257)*.157+.0025)
		_grain(b,p,angle+.39*cos(17.0*j),.9+.117*sin(j*4.77))

func _flour(b: Batch) -> void:
	# 筛上的米粉从落点向边沿摊薄，轮廓被轻摇的筛框压成浅褶。
	var previous := PackedVector3Array()
	for j in 6:
		var ring := PackedVector3Array()
		for n in 32:
			var a := TAU*n/32.0
			var radius := (.023+j*.085)*(.974+.043*cos(5.0*a+.12*j)+.028*sin(a*7.0))
			var y := pow(1.0-j*.2,1.53)*(.111+.0038*sin(3.0*a+j))
			ring.append(Vector3(cos(a)*radius,y,sin(a)*radius))
		for n in 32:
			var k := (n+1)%32
			if j==0:
				b.top(ring[n],ring[k],U*.119,U*.119,11,.99)
			else:
				b.top(previous[n],ring[n],ring[k],previous[k],11,.941+.04*cos(n*.34+j))
		previous = ring
	for j in 40:
		var angle := j*2.399963
		_grain(b,X.rotated(U,angle)*(.456+.041*cos(4*j)),angle*7.1,.87)

func mount(w,key: String,base: MeshInstance3D) -> void:
	var root := Node3D.new()
	root.name = "43_当批食材_"+key
	w.host.add_child(root)
	stations[key] = root
	root.basis = base.basis
	var food := Batch.new()
	if key in ["catch","foot"]:
		root.position = base.position+U*.381
		_mortar(food)
	elif key in ["grind","stone"]:
		root.position = base.transform*w.art.hook("sieve","筛心")
		_flour(food)
	else:
		root.position = base.transform*w.art.hook("steamer","屉底")
		for s in [-1,1]:
			var cake: MeshInstance3D = w._put("cake",root.position,0.0,false)
			cake.reparent(root,false)
			cake.position = X*.191*s
			cake.rotation.y = .192*s
		var hat: MeshInstance3D = w.machines[key]
		lids[key] = [hat,hat.transform,hat.basis*Vector3(0,0,-.51)]
		return
	var meal := food.finish(w.art.surface,"43_谷粒" if key in ["catch","foot"] else "43_现磨粉")
	meal.visibility_range_end = 34.0
	root.add_child(meal)

func sync(s: Dictionary) -> void:
	for key in stations:
		var food: Node3D = stations[key]
		var active: bool = key==s.work
		if not active and not food.visible:
			continue
		food.visible = active
		var t := float(s.progress) if active else 0.0
		if key in ["catch","foot"]:
			food.rotation.y = .06*sin(t*TAU*5)
		elif key in ["grind","stone"]:
			var r := .165+.835*sqrt(t)
			food.scale = Vector3(r,.16+.84*t,r)
		else:
			var pair: Array = lids[key]
			var hat: MeshInstance3D = pair[0]
			var rest: Transform3D = pair[1]
			var hinge: Vector3 = pair[2]
			var open := smoothstep(.61,.89,t)
			var tilt := Basis(rest.basis.x,-open*1.128)
			hat.transform = Transform3D(tilt*rest.basis,rest.origin+hinge-tilt*hinge+U*absf(sin(t*TAU*4))*.029*(1.0-open))
			food.scale = Vector3(1.0,.28+.72*smoothstep(.0,.77,t),1.0)
