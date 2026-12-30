extends Node3D
## 连续山脊的松林和草地。远木按支脉结群，近草只取可踩的土面。
const Profile=preload("terrain_profile.gd")
const Kit=preload("../03_streets/joinery.gd")
const LEAVES=preload("hillside.gdshader")
var mat:=ShaderMaterial.new()
var rng:=RandomNumberGenerator.new()
var grove:Mesh
var sedge:Mesh
var land:Node3D
var patches:Array[MultiMeshInstance3D]=[]
var forest:Array[MultiMeshInstance3D]=[]
var grass_count:=0
var tree_count:=0
var roots:=PackedVector3Array()
var thinned:=false
var off:=false

func build(terrain:Node3D)->void:
	land=terrain;mat.shader=LEAVES;rng.seed=614179
	grove=_evergreen();sedge=_blades()
	var slopes:={}
	for i in 366:
		var ridge:Array=Profile.HEADLANDS[i%Profile.HEADLANDS.size()]
		var dx:=rng.randf_range(-.96,.96);var dz:=rng.randf_range(-.97,.97)
		var cx:=float(ridge[0])+dx*float(ridge[2])-float(ridge[5])*dz*float(ridge[3]);var cz:=float(ridge[1])+dz*float(ridge[3])
		var radius:=rng.randf_range(13.,47.);var h:=rng.randf_range(5.,12.5)
		for j in rng.randi_range(9,28):
			var a:=j*2.39996+rng.randf()*.59;var d:=sqrt(rng.randf())*radius
			var p:=Vector3(cx+d*cos(a),0.,cz+d*sin(a)*.71)
			if absf(p.x)>967. or absf(p.z)>967. or (p.x> -211. and p.x<316. and p.z> -271. and p.z<169.):continue
			if p.x> -174. and p.z<155. and absf(p.x+p.z)<213.:continue
			p.y=land.floor_height(p)
			if p.y<3.4 or p.y>111.+rng.randf_range(-20.,35.):continue
			var size:=h*rng.randf_range(.58,1.22)*(1.-.23*d/radius)
			var key:=Vector2i(floori(p.x/332.),floori(p.z/332.))
			if not slopes.has(key):slopes[key]=[]
			var r:=size*rng.randf_range(.68,1.36)
			var b:=Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(r,size,r))
			slopes[key].append(Transform3D(b,p-Vector3.UP*.45));tree_count+=1
	for key:Vector2i in slopes:_batch(slopes[key],false)
	# Small, several-centimetre blades grow in spaced tufts. Avoid paths, flat pads and water.
	for bx in range(-5,5):
		for bz in range(-4,4):
			var items:=[]
			for j in (172 if abs(bx)<=2 and abs(bz)<=2 else 89):
				var x:=(bx+rng.randf())*53.;var z:=(bz+rng.randf())*53.
				var site:=Profile.surface(Vector2(x,z))
				if site.x-site.y<1.37 or site.z<.74 or site.w>.2:continue
				var size:=rng.randf_range(.43,1.63)
				for n in 5:
					var p:=Vector3(x+rng.randf_range(-.84,.84),0.,z+rng.randf_range(-.73,.73))
					if site.z<1.87 and Profile.surface(Vector2(p.x,p.z)).z<.48:continue
					if p.x> -73. and p.x< -57. and absf(p.z-64.)<8.6:continue
					p.y=land.floor_height(p)
					if absf(p.y-site.x)>.5:continue
					var t:=size*rng.randf_range(.66,1.25)
					items.append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(t,t,t)),p-Vector3.UP*.037))
					grass_count+=1;roots.append(p)
			_batch(items,true)
	land=null

func _batch(items:Array,fine:bool)->void:
	if items.is_empty():return
	var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=sedge if fine else grove;mm.instance_count=items.size()
	for j in items.size():mm.set_instance_transform(j,items[j])
	var draw:=MultiMeshInstance3D.new();draw.multimesh=mm
	draw.name="径边短草" if fine else "叠翠岭松"
	draw.visibility_range_end=102. if fine else 1600.
	draw.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	draw.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	add_child(draw)
	if fine:patches.append(draw)
	else:forest.append(draw)

func _mesh(k:Kit)->Mesh:
	var node:=k.bake(self,"source",mat);var mesh:=node.mesh;node.free();return mesh

func _evergreen()->Mesh:
	var k:=Kit.new()
	k.rod(Vector3.DOWN*.09,Vector3.UP*.62,.026,Color("#473727"),0,4,.013)
	for layer in 3:
		var y:=.21+layer*.187
		var ray:=.251-.042*layer
		var a:=Vector3(-.033*layer,y,0.)
		var tint:=Color("#224335").lerp(Color("#537033"),layer*.24)
		for i in 6:
			var u:=TAU*i/6.+layer*.5;var v:=u+TAU/6.
			var left:=Vector3(cos(u),-.22*cos(u*3.),sin(u))*ray*(.93+.15*cos(2.*u))
			var right:=Vector3(cos(v),-.22*cos(v*3.),sin(v))*ray*(.93+.15*cos(2.*v))
			var top:=a+Vector3(-.052,.344,-.014)
			k.quad(a+left,top+left*.044,top+right*.044,a+right,tint,0,.4+layer*.24)
	return _mesh(k)

func _blades()->Mesh:
	var k:=Kit.new()
	for i in 16:
		var a:=rng.randf()*TAU;var d:=Vector3(cos(a),0.,sin(a))
		var p:=d*rng.randf_range(.0,.17);var v:=d.cross(Vector3.UP)*rng.randf_range(.011,.025)
		var tip:=p+Vector3.UP*rng.randf_range(.113,.31)+d*rng.randf_range(.037,.138)
		var start:=k.points.size()
		k.quad(p-v,p+v,tip+v*.066,tip-v*.066,Color("#576a2e").lerp(Color("#a09349"),rng.randf()*.83),1)
		k.craft[start+2]=Vector2.ONE;k.craft[start+3]=Vector2.ONE
	return _mesh(k)

# 03 的斜道与 02 地表铺装并非同一份数据。道路建好后才可剔除重叠的草簇。
func exclude_decks(street:Node3D)->void:
	if thinned:return
	thinned=true
	roots.clear();grass_count=0
	for draw in patches:
		var mm:=draw.multimesh
		var kept:Array[Transform3D]=[]
		for i in mm.instance_count:
			var t:=mm.get_instance_transform(i);var q:=t.origin+Vector3.UP*.037
			var skip:=is_finite(street.floor_height(q))
			if not skip and q.x> -192. and q.z> -196.:
				for v:Vector3 in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
					if is_finite(street.floor_height(q+v*.44)):
						skip=true;break
			if skip:continue
			kept.append(t);roots.append(q)
		mm.instance_count=kept.size()
		grass_count+=kept.size()
		for i in kept.size():mm.set_instance_transform(i,kept[i])

func detail(value:bool)->void:
	off=value
	for draw in patches:draw.visible=not off
	for draw in forest:draw.multimesh.visible_instance_count=int(draw.multimesh.instance_count*.48) if off else -1

func weather(night:float)->void:
	mat.set_shader_parameter("night",night)
