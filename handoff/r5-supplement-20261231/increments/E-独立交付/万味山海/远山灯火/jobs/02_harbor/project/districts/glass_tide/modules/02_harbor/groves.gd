extends Node3D
## One prebuilt fir mesh per silhouette, divided into spatial batches. Trees touch the same
## triangles a walker encounters. Low quality preserves every trunk and reduces crown triangles.
const FIR=preload("fir.gdshader")
const STEP:=17.
const GRID:=320.
const MASK_ORIGIN:=Vector2(-768.,-928.)
const MASK_SIZE:=1536
const VILLAGES:=[Vector2(-265,-41),Vector2(-181,-54),Vector2(-419,142),Vector2(-182,195)]
var hamlets:=preload("bay_houses.gd").new()
var fir_shapes:Array=[]
var variants:Array[int]=[]
var material:=ShaderMaterial.new()
var batches:Array[MultiMesh]=[]
var spots:Dictionary={}
var trunks:Dictionary={}
var census:=0
var terrain:Node3D
var _rng:=RandomNumberGenerator.new()
var _shade:=Image.create(MASK_SIZE,MASK_SIZE,false,Image.FORMAT_R8)
var _cache:Dictionary={}
var _clusters:Dictionary={}
var low:=false

func _id(x:float,z:float)->Vector2i:
	return Vector2i(floori(x/STEP),floori(z/STEP))

func blocked(p:Vector3)->bool:
	if p.y<.1:return false
	if hamlets.blocked(p):return true
	var k:=_id(p.x,p.z)
	if not trunks.has(k):return false
	for s:Vector4 in trunks[k]:
		var dx:=s.x-p.x;var dz:=s.z-p.z
		if dx*dx+dz*dz<s.w*s.w and p.y<s.y+3.8:return true
	return false

func _trunk(p:Vector3,r:float)->void:
	var point:=Vector4(p.x,p.y,p.z,r)
	var lo:=_id(p.x-r,p.z-r);var hi:=_id(p.x+r,p.z+r)
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			var cell:=Vector2i(x,z)
			if not trunks.has(cell):trunks[cell]=[]
			trunks[cell].append(point)

func _make_fir(kind:int,simple:=false)->ArrayMesh:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var random:=RandomNumberGenerator.new();random.seed=6908+kind
	# Six to eight boughs per whorl have an uneven tip, lip and shaded underside.
	var trees:=[[[.15,.66,.193],[.34,.81,.165],[.53,.932,.117],[.69,1.02,.085]],[[.22,.64,.25],[.35,.72,.226],[.485,.84,.189],[.64,.97,.123]]]
	var whorls:Array=trees[kind]
	for section in range(-1,whorls.size()):
		var stem:=section<0
		var parts:Array=[-.096,.754,.014] if stem else whorls[section]
		var count:=(3 if stem else 5) if simple else (5 if stem else (8 if kind==0 else 9))
		var lo:=PackedVector3Array();var mid:=PackedVector3Array();var top:=PackedVector3Array()
		var start:=random.randf_range(0.,TAU)
		for i in count:
			var a:=start+TAU*float(i)/float(count)
			var dir:=Vector3(cos(a),0.,sin(a))
			var rad:float=parts[2]*(1. if stem else random.randf_range(.76,1.2))
			var bump:=.0 if stem else random.randf_range(-.042,.046)
			lo.append(dir*rad+Vector3.UP*(parts[0]+bump))
			mid.append(dir*rad*(.48 if kind==0 else .79)+Vector3.UP*(lerpf(parts[0],parts[1],.39)+bump*.65))
			top.append(dir*(.006 if stem else 0.)+Vector3.UP*parts[1])
		for i in count:
			var j:=(i+1)%count
			var a:Vector3=lo[i];var b:Vector3=lo[j];var c:Vector3=top[i];var d:Vector3=top[j]
			if stem:
				_tri(st,a,b,c,true,.31,.23,.69);_tri(st,c,b,d,true,.69,.23,.69)
			elif simple:
				_tri(st,a,b,c,false,.23,.58,.96)
			else:
				var l:=random.randf_range(.53,.93)
				var m:Vector3=mid[i];var n:Vector3=mid[j]
				_tri(st,a,b,m,false,.20,.32,l);_tri(st,b,n,m,false,.32,l+.06,l)
				_tri(st,m,n,c,false,l,l+.06,1. if section==3 else .39)
				if section==0:_tri(st,a,Vector3.UP*(parts[0]+.038),b,false,.26,.07,.24)
	return st.commit()

func _tri(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,stem:bool,u:float,v:float,w:float)->void:
	var face:=(c-a).cross(b-a).normalized()
	var n:Vector3
	for i in 3:
		var p:Vector3=[a,b,c][i]
		n=Vector3(p.x,0.,p.z).normalized()
		n=(face*.58+n*.42+Vector3.UP*(.09 if not stem else 0.)).normalized()
		st.set_uv(Vector2(1. if stem else 0.,[u,v,w][i]));st.set_normal(n);st.add_vertex(p)

func _stamp(p:Vector3,r:float)->void:
	var x:=roundi(p.x-MASK_ORIGIN.x);var z:=roundi(p.z-MASK_ORIGIN.y)
	if x<9 or z<9 or x>=MASK_SIZE-9 or z>=MASK_SIZE-9:return
	var radius:=clampi(roundi(r),2,8)
	if not _cache.has(radius):
		var values:=PackedVector3Array()
		for i in range(-radius,radius+1):
			for j in range(-radius,radius+1):
				var w:=clampf(1.-float(i*i+j*j)/float(radius*radius),0.,1.)
				if w>.04:values.append(Vector3(i,j,w*w))
		_cache[radius]=values
	for v:Vector3 in _cache[radius]:
		var a:=x+int(v.x);var b:=z+int(v.y)
		if _shade.get_pixel(a,b).r<v.z:_shade.set_pixel(a,b,Color(v.z,0,0))

func _plant(x:float,z:float,unit:float,shade:float,kind:int)->void:
	if x< -679. or z< -831. or z>439. or x>678.:return
	if x> -170. and z> -164. and z<171.:return
	if x+z> -169. and z< -100.:return
	if x> -338. and absf(z-64.)<86.:return
	if x> -230. and z> -94. and z<21. and x> -149.:return
	var point:=Vector2(x,z)
	for v:Vector2 in VILLAGES:
		if (point-v).abs().x<33. and absf(z-v.y)<15.:return
	for block:Dictionary in hamlets.blocks:
		var home:Vector3=block.center
		if Vector2(home.x-x,home.z-z).length_squared()<68.:return
	var key:=Vector2i(floori(x*.30),floori(z*.30))
	if spots.has(key):return
	var pos:=Vector3(x,0.,z);pos.y=terrain.floor_height(pos)
	if pos.y<1.8 or not is_finite(pos.y):return
	var slope:=absf(terrain.floor_height(pos+Vector3.RIGHT*2.)-pos.y)+absf(terrain.floor_height(pos+Vector3.BACK*2.)-pos.y)
	if slope>2.95 or not is_finite(slope):return
	var h:=unit*_rng.randf_range(.54,1.36)*lerpf(1.,.60,smoothstep(62.,150.,pos.y))
	var w:=h*_rng.randf_range(.78,1.26)
	var m:=Basis(Vector3.UP,_rng.randf()*TAU).scaled(Vector3(w,h,w))
	var cell:=Vector3i(floori(x/GRID),floori(z/GRID),kind)
	if not _clusters.has(cell):_clusters[cell]=[]
	var tint:=Color(_rng.randf(),_rng.randf(),clampf(shade+_rng.randf_range(-.19,.19),0.,1.),_rng.randf())
	_clusters[cell].append([Transform3D(m,pos),tint])
	spots[key]=pos;census+=1
	_trunk(pos,.29+.014*w);_stamp(pos,w*.38)

func build(host:Node3D)->void:
	terrain=host;material.shader=FIR;_rng.seed=703813
	var start:=Time.get_ticks_msec()
	hamlets.name="归灯渔村";add_child(hamlets);hamlets.build(host)
	for block:Dictionary in hamlets.blocks:_stamp(block.center,7.)
	for zone:Array in [
		[-601.,-112.,-398.,202.,85,13.8],[-440.,-2.,-288.,-15.,28,10.],
		[-377.,-69.,-250.,-28.,29,10.8],[-257.,-148.,-149.,-32.,58,9.],
		[-602.,-462.,-285.,-112.,155,15.6],[-571.,-694.,-77.,-290.,117,17.4],
		[-304.,-398.,50.,-171.,95,14.],[-464.,175.,-29.,314.,125,13.2],
		[-188.,225.,237.,410.,92,14.8],[282.,235.,595.,387.,53,16.],
		[-82.,-789.,191.,-284.,67,18.2]]:
		for group in int(zone[4]):
			var core:=Vector2(_rng.randf_range(zone[0],zone[2]),_rng.randf_range(zone[1],zone[3]))
			var radius:=_rng.randf_range(7.,26.);var tone:=_rng.randf_range(.06,.97)
			var species:=int(_rng.randf()<.26)
			for j in _rng.randi_range(7,20):
				var offset:=Vector2(_rng.randfn(0.,radius),_rng.randfn(0.,radius*.65))
				_plant(core.x+offset.x,core.y+offset.y,zone[5],tone,species)
	fir_shapes=[[_make_fir(0),_make_fir(1)],[_make_fir(0,true),_make_fir(1,true)]]
	for k:Vector3i in _clusters:
		var plants:Array=_clusters[k]
		var set3d:=MultiMesh.new();set3d.transform_format=MultiMesh.TRANSFORM_3D
		set3d.use_custom_data=true;set3d.mesh=fir_shapes[0][k.z];set3d.instance_count=plants.size()
		var at:=0
		for part in 2:
			for i in range(part,plants.size(),2):
				set3d.set_instance_transform(at,plants[i][0]);set3d.set_instance_custom_data(at,plants[i][1]);at+=1
		var grove:=MultiMeshInstance3D.new();grove.multimesh=set3d;grove.material_override=material
		grove.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		grove.name="松杉_%d_%d_%d"%[k.x,k.y,k.z]
		grove.visibility_range_end=2160.;grove.visibility_range_end_margin=80.
		add_child(grove);batches.append(set3d);variants.append(k.z)
	_clusters.clear();_cache.clear()
	_shade.generate_mipmaps()
	terrain._terrain_material.set_shader_parameter("grove_map",ImageTexture.create_from_image(_shade));_shade=null
	print("RIDGE FOREST ",census," trees ",batches.size()," batches ",Time.get_ticks_msec()-start," ms")

func detail(enabled:bool)->void:
	low=enabled;material.set_shader_parameter("winter_low",low)
	for i in batches.size():batches[i].mesh=fir_shapes[int(low)][variants[i]]
