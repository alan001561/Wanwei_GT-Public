extends RefCounted

const B = preload("basin.gd")
const Cut = preload("carving.gd")
const TEAL := Color("#1c8297")
const FROST := Color("#c4f1fc")
const CRYSTAL := Color("#6bd8ec")
var rock := Cut.new()
var snow := Cut.new()
var ice := Cut.new()
var river := Cut.new()
var lace := Cut.new()

func build(host) -> void:
	terrain(host)
	for s: int in [-1,1]:
		for i in 13:
			var z := -9954.0+i*36.5
			var x := s*(111.0+23.0*sin(i*2.32)+6*s)
			if s>0 and z>-9858 and z<-9640:
				x = maxf(123,x)
			var p := Vector3(x,B.ground(x,z)-13,z)
			var h := 46.0+24*sin(1.61*i+s)
			var shoulder := p+Vector3(-s*4,h,8)
			rock.spar(p,shoulder,25,12,Color("#416278"),8)
			snow.spar(shoulder-Vector3.UP*2,shoulder+Vector3(-s*5,10,-2),13,2,FROST,8)
			fork(shoulder-Vector3.UP*6,Vector3(-s*10,23+9*cos(i),6),5.2)
		for i in 6:
			var p := Vector3(6+s*(22+i*3),0,-9620+i*11)
			fork(p,Vector3(-s*10,16+7*i,-10),4.5+i*0.6)
	shore(host)
	falls(host)
	rock.mount(host,"Moraine",0.42)
	snow.mount(host,"SnowCapsAndRime",0.84)
	ice.mount(host,"ForkedGlacier",0.18,0.71)
	river.mount(host,"Meltwater",0.14,0.79)
	host.detail = lace.mount(host,"CracksAndSpindrift",0.24,0.85,0.15)

func terrain(host) -> void:
	# 近岸加密，整谷共用一张索引网格，接缝上仍以一米邻域求法线。
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var xs := range(-256,-96,8)+range(-96,96,2)+range(96,257,8)
	var zs := range(-9984,-9880,8)+range(-9880,-9840,2)+range(-9840,-9471,4)
	var palette := [Color.BLACK,Color("#125364"),Color("#385565"),Color("#839da9"),Color("#e1f3fa")]
	for z: int in zs:
		for x: int in xs:
			var h := B.ground(x,z)
			var normal := B.normal_at(x,z)
			var tint: Color = palette[B.state(h,normal)]
			var index := vertices.size()
			vertices.append(Vector3(x,h,z))
			normals.append(normal)
			colors.append(tint.darkened(0.054*(1+sin(0.52*h+z*0.09+x*0.12))))
			if x!=xs[0] and z!=zs[0]:
				var prev := index-xs.size()
				indices.append_array(PackedInt32Array([prev-1,prev,index,prev-1,index,index-1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.77
	mesh.surface_set_material(0,mat)
	var node := MeshInstance3D.new()
	node.name = "Snowline"
	node.mesh = mesh
	host.add_child(node)
	host.attach_shape(mesh.create_trimesh_shape())

func fork(p: Vector3,v: Vector3,r: float) -> void:
	var joint := p+v*0.52
	ice.spar(p,joint,r,r*0.66,TEAL,6)
	for i in [-1,0,1]:
		var tip := p+v*(1.24 if i==0 else 0.88)+Vector3(i*r*1.12,0,i*r*0.76)
		ice.spar(joint,tip,r*(0.62 if i==0 else 0.39),0.08,CRYSTAL.lightened(0.11*(i+1)),5)
		snow.spar(joint+Vector3.BACK*r*0.32,tip,0.06*r,0.02,FROST,4)

func shore(host) -> void:
	for z in range(-9868,-9472,4):
		var a := Vector3(B.center(z),0,z)
		var b := Vector3(B.center(z+4),0,z+4)
		for s: int in [-1,1]:
			var edge := a+Vector3.RIGHT*(B.width(z)+6)*s
			var next := b+Vector3.RIGHT*(B.width(z+4)+6)*s
			river.quad(a,edge,next,b,TEAL.lerp(Color("#47caca"),0.24+0.12*sin(z*0.06)))
			if z < -9800 or z > -9650:
				var lip := edge-Vector3.RIGHT*s*(5.8+1.6*sin(z*0.2))
				var end := next-Vector3.RIGHT*s*(5.8+1.6*sin((z+4)*0.2))
				var up := Vector3.UP*0.29
				ice.quad(edge+up,lip+up,end+up,next+up,CRYSTAL)
				ice.quad(lip+up,lip,end,end+up,FROST)
				host.register_ice(edge+up,lip+up,end+up,next+up)
				var mid := lip+Vector3(s*2.1,0.31,1)
				lace.spar(lip+up,mid,0.07,0.032,FROST,4)
				lace.spar(mid,mid+Vector3(s,0,2.5),0.054,0.01,TEAL,4)
				lace.spar(mid,mid+Vector3(-s*0.7,0,2),0.04,0.01,FROST,4)
	for i in 26:
		var p := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/26)
		var q := Vector3.RIGHT.rotated(Vector3.UP,(i+1)*TAU/26)
		var r := 6+0.48*sin(3.2*i)
		river.tri(B.SPRING,B.SPRING+p*6.2,B.SPRING+q*6.2,Color("#4ad5bd"))
		rock.spar(B.SPRING+p*r-Vector3.UP*1.32,B.SPRING+p*r+Vector3.UP*0.35,1.21,0.86,Color("#456470"))

func falls(host) -> void:
	# 冰舌前倾，下沿不齐，留出水帘和流向南侧的冲击扇。
	river.plate(Vector3(31,80.42,-9895),Vector3(31,80.42,-9871),21,0.38,TEAL)
	for i in 14:
		var x := 10.0+3*i
		var start := Vector3(x,80.4,-9871)
		var lip := Vector3(x+0.54*sin(i),78,-9864+1.8*cos(i*1.21))
		var impact := Vector3(x+0.95*sin(i),0.1,-9856+1.5*cos(i*1.21))
		var across := Vector3.RIGHT*3.24
		river.quad(start,start+across,lip+across,lip,CRYSTAL)
		var prev := lip
		for j in range(1,10):
			var t := j/9.0
			var end := lip.lerp(impact,t)+Vector3.BACK*2.8*sin(t*PI)
			river.quad(prev,prev+across,end+across,end,TEAL.lerp(FROST,0.25+0.34*t+0.12*sin(i)))
			lace.spar(prev,end,0.12,0.18,FROST,4)
			prev = end
		fork(lip+Vector3.BACK*2,Vector3(1.7*sin(i),-34-22*cos(i*2.2),6),3.2)
		for k in 4:
			var a := impact+Vector3(k,0,0)
			var b := a+Vector3(2*sin(k+i),0,4+3*cos(i*k))
			lace.spar(a,b,0.34,0.035,FROST,5)
	var mist := MultiMeshInstance3D.new()
	mist.name = "IcefallSpray"
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	var droplet := SphereMesh.new()
	droplet.radial_segments = 5
	droplet.rings = 2
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#e3fcffbc")
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.22
	droplet.material = mat
	batch.mesh = droplet
	batch.instance_count = 144
	batch.visible_instance_count = 144
	batch.custom_aabb = AABB(Vector3(1,-1,-9867),Vector3(61,16,39))
	mist.multimesh = batch
	mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	animate(batch,0)
	host.add_child(mist)
	host.spray = mist

static func animate(batch: MultiMesh,time: float) -> void:
	for i in batch.visible_instance_count:
		batch.set_instance_transform(i,droplet_at(i,time))

static func droplet_at(i: int,time: float) -> Transform3D:
	var t := fmod(time*(0.5+0.125*(i%5))+i*0.618,1)
	var foam := i%3 == 0
	var pos := Vector3(10+fmod(i*17.31,41)+1.4*sin(i*3)*t,0.16,-9856+cos(i)*1.5)
	pos.y += 0 if foam else (11+7*sin(i))*t*(1-t)
	pos.z += t*(17 if foam else 6)
	var scale := Vector3(0.55,0.08,2.9) if foam else Vector3(0.3,0.49,0.3)
	return Transform3D(Basis.from_scale(scale*(0.02+sin(t*PI))),pos)
