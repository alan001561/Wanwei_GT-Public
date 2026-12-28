extends RefCounted

const B = preload("basin.gd")
const Cut = preload("carving.gd")
const TEAL := Color("#1c8297")
const FROST := Color("#c4f1fc")
const CRYSTAL := Color("#6bd8ec")
const CUTS := [10.0,11.8,14.0,18.3,22.0,23.7,26.3,31.0,35.6,38.1,39.7,44.0,48.0,50.55,52.0]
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
	rock.mount(host,"Moraine",0.42).mesh.surface_set_material(0,host.snow_mat)
	snow.mount(host,"SnowCapsAndRime",0.84).mesh.surface_set_material(0,host.snow_mat)
	ice.mount(host,"ForkedGlacier",0.18,0.71).mesh.surface_set_material(0,host.crystal_mat)
	river.mount(host,"Meltwater",0.14,0.79).mesh.surface_set_material(0,host.water_mat)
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
	mesh.surface_set_material(0,host.snow_mat)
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
				lace.ribbon(lip+up,mid,Vector3.BACK,0.07,0.032,FROST)
				lace.ribbon(mid,mid+Vector3(s,0,2.5),Vector3.RIGHT,0.054,0.01,TEAL)
				lace.ribbon(mid,mid+Vector3(-s*0.7,0,2),Vector3.RIGHT,0.04,0.01,FROST)
	# 只在航带外侧的冷水与暖岸交界加两缕贴水蒸汽；不放额外发射器。
	for s in [-1,1]:
		for i in 8:
			var a := Vector3(6+s*(7.24+0.32*sin(i*1.3)),0.045,-9712+i*1.5)
			var b := Vector3(6+s*(7.24+0.32*sin((i+1)*1.3)),0.045,-9712+(i+1)*1.5)
			var lift := Vector3(s*0.54,1.07,0.0)
			river.quad(a,b,b+lift,a+lift,FROST)
	for i in 26:
		var p := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/26)
		var q := Vector3.RIGHT.rotated(Vector3.UP,(i+1)*TAU/26)
		var r := 6+0.48*sin(3.2*i)
		river.tri(B.SPRING,B.SPRING+p*6.2,B.SPRING+q*6.2,Color("#4ad5bd"))
		rock.spar(B.SPRING+p*r-Vector3.UP*1.32,B.SPRING+p*r+Vector3.UP*0.35,1.21,0.86,Color("#456470"))

func bowl_wall() -> void:
	# 竖肋插回原雪盆，横向石带沿溢流线压弯，不挪动地表采样。
	var xs := [2.4,5.6,8.0,10.6,14.5,19.0,21.6,23.1,26.8,34.0,37.5,39.5,44.1,49.8,52.8,55.4,60.3]
	var ribs := [1.0,3.6,2.8,1.5,0.2,0.5,1.4,2.0,0.3,0.0,1.4,2.1,0.4,0.5,2.4,3.5,1.1]
	var heights := [-1.0,6.7,17.5,19.3,33.5,44.1,45.6,59.4,71.2,76.6,79.8]
	var last := PackedVector3Array()
	for j in heights.size():
		var line := PackedVector3Array()
		for i in xs.size():
			var x: float = xs[i]
			var h: float = heights[j]
			var y := h+sin(h*0.04)*1.6*sin(x*0.32+0.076*h)
			var z: float = -9866.9 + ribs[i] + 0.6*cos(0.29*h+x*0.12)
			if j in [2,5,8]:
				z += 0.57
			line.append(Vector3(x+0.36*sin(0.11*h+i),y,z))
			if i==0:
				continue
			if j>0:
				var shade := Color("#133444").lerp(Color("#458296"),0.17+0.12*cos(x)+0.52*ribs[i]/3.6)
				if j in [3,6,9]:
					shade = shade.lightened(0.12)
				rock.quad(last[i-1],last[i],line[i],line[i-1],shade)
			if j==heights.size()-1:
				var back := Vector3(0,0.14,-4.3)
				snow.quad(line[i-1],line[i],line[i]+back,line[i-1]+back,FROST)
			if j in [2,5,8] and (i<4 or i>13):
				var edge := Vector3(0,0.24,0.41)
				snow.quad(line[i-1],line[i],line[i]+edge,line[i-1]+edge,FROST)
				ice.spar(line[i],line[i]+Vector3(0.38,-3.5-2.3*sin(i*j),0.73),0.54,0.026,CRYSTAL,5)
		last = line

func foam_crown(impact: Vector3,span: float,force: float) -> void:
	# 两道错开的冲击弧在低配也不消失。顺流收成细尾，避免满潭铺粒子。
	var center := impact+Vector3.RIGHT*(span*0.48)
	for k in 2:
		var tail := 1.5+k*2.1+force*2.6
		var prev := center
		var prev_inner := center
		for j in 8:
			var a := 0.18 + (PI-0.36)*j/7.0
			var outward := Vector3(cos(a)*span*0.64,0,sin(a)*tail)
			var tip := center+outward
			tip.y = 0.11+0.025*cos(a*5+impact.x)
			var inner := center+outward*(0.86+0.08*cos(impact.x+j))
			inner.y += (0.12+0.31*force)*sin(a)/(k+1)
			if j>0 and (k==0 or j!=4):
				snow.quad(prev_inner,prev,tip,inner,FROST.lerp(CRYSTAL,0.31*k))
			prev_inner = inner
			prev = tip

static func impact_at(i: int) -> Vector3:
	var force := smoothstep(1.55,4.6,CUTS[i+1]-CUTS[i])
	return Vector3(CUTS[i]+0.77*sin(i),0.1,-9859+1.18*cos(i*1.21)+4.4*force)

func falls(host) -> void:
	# 背壁沉积剖面、冰舌与水束错层；三处宽槽之间是窄而暗的岩肋。
	bowl_wall()
	river.plate(Vector3(31,80.42,-9895),Vector3(31,80.42,-9871),21,0.38,TEAL)
	for i in 14:
		var span: float = CUTS[i+1]-CUTS[i]
		var x: float = CUTS[i]
		var start := Vector3(x,80.4,-9871)
		var force := smoothstep(1.55,4.6,span)
		var lip := Vector3(x+0.23*sin(i),78,-9864+0.62*cos(i*1.21)+force)
		var impact := impact_at(i)
		var across := Vector3.RIGHT*span
		var crest := across*(0.88+0.13*force)
		river.quad(start,start+across,lip+crest,lip,CRYSTAL)
		var prev := lip
		var last_width := crest
		for j in range(1,10):
			var t := j/9.0
			var end := lip.lerp(impact,t)+Vector3.BACK*(1.5+force*1.6)*sin(t*PI)
			var width := crest*(1.0-0.19*sin(t*PI)+0.23*t*t)
			river.quad(prev,prev+last_width,end+width,end,TEAL.lerp(FROST,0.15+0.31*t+0.16*force))
			lace.ribbon(prev+Vector3.BACK*0.12,end+Vector3.BACK*0.12,Vector3.RIGHT,0.12,0.18,FROST)
			prev = end
			last_width = width
		if force<0.82:
			fork(lip+Vector3.BACK*1.3,Vector3(1.7*sin(i),-34-22*cos(i*2.2),6),1.5+0.38*span)
		foam_crown(impact,span,force)
		for k in 4:
			var a := impact+Vector3(k*span/4.0,0,0)
			var b := a+Vector3(2*sin(k+i),0,4+3*cos(i*k))
			lace.ribbon(a,b,Vector3.RIGHT,0.34,0.035,FROST)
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
	var foam := i%3 == 0
	# 前 30 个也轮遍各股瀑流。长水沫随流出潭；短飞沫 0.25~0.40 秒即收。
	var strand := (i*5+6)%14
	var speed := (0.5+0.125*(i%5)) if foam else (2.5+0.5*(i%4))
	var t := fmod(time*speed+i*0.618,1.0)
	var pos := impact_at(strand)
	pos.x += (CUTS[strand+1]-CUTS[strand])*(0.48+0.31*sin(3.18*i)) + 0.78*sin(i*3)*t
	pos.y += 0.06 if foam else (3.0+1.8*sin(i))*t*(1.0-t)
	pos.z += t*(16 if foam else 2.6)
	var scale := Vector3(0.52,0.074,2.55) if foam else Vector3(0.20,0.36,0.20)
	return Transform3D(Basis.from_scale(scale*(0.012+sin(t*PI))),pos)
