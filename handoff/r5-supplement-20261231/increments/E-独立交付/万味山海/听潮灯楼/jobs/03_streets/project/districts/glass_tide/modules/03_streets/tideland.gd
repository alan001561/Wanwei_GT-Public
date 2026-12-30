extends Node3D
## 海岸只在已测的岸坡上布置，沿岸断开数处，给河口和踩水处留白。
const Kit=preload("joinery.gd")
const STONE=preload("tideland.gdshader")
const TOWER:=Vector2(-207.,4.)
const CELL:=10.
var rng:=RandomNumberGenerator.new()
var ground:Node3D
var street:Node3D
var finish:=ShaderMaterial.new()
var small:Array[MeshInstance3D]=[]
var shapes:Dictionary={}
var rocks:=0
var reeds:=0
var trees:=0
var anchors:Array[Vector3]=[]
var fringe:Array[MultiMeshInstance3D]=[]
var groves:Dictionary={}
var tree_sites:Array[Vector3]=[]
var shadows:Array[MeshInstance3D]=[]
var cheap:=false

func build(host:Node3D,terrain:Node3D)->void:
	street=host;ground=terrain;rng.seed=752601
	finish.shader=STONE
	finish.set_shader_parameter("rock_map",preload("surfaces/rock_pitted_mossy/Diffuse.jpg"))
	# 岬角与河口分开。尺寸为岩组半径、出露高度，海侧为 +Z，靠城岸随地势转向。
	var bands:=[
		[Vector4(-287,-8,6.1,3.5),Vector4(-263,-4,8.3,3.9),Vector4(-252,1,4.4,1.72),Vector4(-240,1,3.6,1.13),Vector4(-229,4,5.7,2.45),Vector4(-220,6,5.5,2.1),Vector4(-214.6,9,3.2,1.7)],
		[Vector4(-200.7,8.2,3.1,1.45),Vector4(-196,6.5,4.25,2.35),Vector4(-190,6.7,5.7,3.15),Vector4(-181,8.,4.9,1.97),Vector4(-170,10,7.2,2.88),Vector4(-161.8,14.2,3.8,1.27),Vector4(-156.1,17.6,2.48,.85)],
		[Vector4(-136.4,19.9,2.26,.99),Vector4(-132.,19.5,3.06,1.75),Vector4(-120,18.,3.73,1.46),Vector4(-115.4,19.03,2.77,1.71),Vector4(-107,26.4,3.21,1.07),Vector4(-101.,21.2,3.23,1.28),Vector4(-91.85,29.4,2.17,.82),Vector4(-87,35.8,2.72,1.38),Vector4(-84.72,45.5,2.11,1.07),Vector4(-81.1,49.9,2.15,.77)],
		[Vector4(-95.2,92.7,2.61,.87),Vector4(-103.5,96.1,3.51,1.52),Vector4(-112.6,110.,3.24,1.2),Vector4(-124,102.,3.6,1.01),Vector4(-150.,114.1,5.21,1.28),Vector4(-159.2,107.05,3.37,1.07),Vector4(-179,116.5,3.2,1.73),Vector4(-191,119,6.35,2.76),Vector4(-207.,122,5.12,2.23),Vector4(-233.,123,4.45,1.5),Vector4(-260.,125.,8.9,3.73)]
	]
	for band:Array in bands:
		var solid:=Kit.new();var tufts:=Kit.new()
		for reef:Vector4 in band:_group(solid,tufts,reef,1. if reef.y<64. else -1.)
		if solid.points.size():
			var part:=solid.bake(self,"潮痕礁组",finish)
			part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
			part.visibility_range_end=515.
		if tufts.points.size():_trim(tufts,"风芦与金穗",172.)
	_trees()
	_root_plants()
	street=null;ground=null

func _trim(k:Kit,label:String,dist:float)->void:
	var part:=k.bake(self,label,finish)
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.visibility_range_end=dist
	part.visibility_range_end_margin=5.
	small.append(part)

func weather(night:float,rain:bool)->void:
	finish.set_shader_parameter("night",night)
	finish.set_shader_parameter("rain",1. if rain else 0.)

func detail(economy:bool)->void:
	if cheap==economy:return
	cheap=economy
	for plant in shadows:
		plant.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if economy else GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	for item in small:item.visible=not economy
	for item in fringe:item.visible=not economy
	finish.set_shader_parameter("simple",economy)

func _cell(p:Vector2)->Vector2i:
	return Vector2i(floori(p.x/CELL),floori(p.y/CELL))

func _register(p:Vector3,s:Vector2,top:float)->void:
	var at:=Vector2(p.x,p.z)
	var lo:=_cell(at-s);var hi:=_cell(at+s)
	var fact:=Vector2(1./s.x,1./s.y)
	var entry:=[at,fact,top]
	for ix in range(lo.x,hi.x+1):
		for iz in range(lo.y,hi.y+1):
			var key:=Vector2i(ix,iz)
			if not shapes.has(key):shapes[key]=[]
			shapes[key].append(entry)

func blocked(p:Vector3)->bool:
	var q:=Vector2(p.x,p.z)
	var cell:=_cell(q)
	if not shapes.has(cell):return false
	for shape:Array in shapes[cell]:
		if p.y<=shape[2] and ((q-shape[0])*shape[1]).length_squared()<=1.:return true
	return false

func _free(p:Vector3,r:float)->bool:
	var q:=Vector2(p.x,p.z)
	if q.distance_to(TOWER)<8.05+r or (p.x< -89. and absf(p.z-64.)<25.6+r):return false
	if Rect2(-164.,-35.,15.,55.).has_point(q) and p.x> -154.:return false
	if p.x< -194. and p.x> -224. and p.z<4. and p.z> -14.:
		var steps:=(q-TOWER).rotated(PI*3./8.)
		if absf(steps.y)<r+2.3:return false
	if p.x> -181.:
		for segment:Dictionary in street._street_segments:
			var a:=Vector2(segment.a.x,segment.a.z);var b:=Vector2(segment.b.x,segment.b.z)
			var radius:float=segment.width*.5+r+.38
			if not Rect2(a,Vector2.ZERO).expand(b).grow(radius).has_point(q):continue
			if q.distance_to(Geometry2D.get_closest_point_to_segment(q,a,b))<radius:return false
		if Rect2(-126,-31,18,23).grow(r).has_point(q) or Rect2(-96,-11,16,17).grow(r).has_point(q):return false
		if Rect2(-178,96,21,18).grow(r).has_point(q) or Rect2(-138,91,18,17).grow(r).has_point(q):return false
	return true

func _point(x:float,z:float)->Vector3:
	var p:=Vector3(x,0,z);p.y=ground.floor_height(p);return p

func _group(rock:Kit,grass:Kit,bank:Vector4,water:float)->void:
	var center:=_point(bank.x,bank.y)
	if not center.is_finite():return
	var radius:=bank.z
	for i in 13:
		var angle:=i*2.39996+rng.randf_range(-.28,.28)
		var bias:=0. if i==0 else rng.randf_range(.68,1.46)
		var p:=_point(bank.x+radius*cos(angle)*bias,bank.y+water*radius*sin(angle)*bias*.73)
		var scale:=1. if i==0 else rng.randf_range(.30,.67) if i<6 else rng.randf_range(.08,.29)
		var r:=radius*scale
		if not p.is_finite() or p.y<-.76 or not _free(p,r*.93):continue
		var h:=bank.w*scale*rng.randf_range(.69,1.21)
		if p.y+h<.025:continue
		var width:=r*rng.randf_range(.50,.87)
		_shale(rock,p,r,width,h)
		if h>.18:_register(p,Vector2(r*.97+.13,width*.99+.13),p.y+h+.16)
		rocks+=1;anchors.append(p)
	# Shore grass grows in clumps, with crowns only on dry sand and never in a walking lane.
	for i in 10:
		var origin:=Vector2(bank.x+radius*rng.randf_range(-1.72,1.72),bank.y-water*radius*rng.randf_range(.18,1.32))
		var height:=rng.randf_range(.43,1.16)
		for j in 7:
			var p:=_point(origin.x+rng.randf_range(-1.,1.),origin.y+rng.randf_range(-.62,.62))
			if p.y<.13 or blocked(p) or (j==0 and not _free(p,.28)):continue
			if absf(p.z-64.)<10.:continue
			_blades(grass,p-Vector3.UP*.054,height*rng.randf_range(.54,1.23),j<2)

func _shale(k:Kit,p:Vector3,r:float,w:float,h:float)->void:
	# Broad cleft sides, a common bedding direction and a fractured crest.
	var count:=rng.randi_range(7,10);var phase:=rng.randf()*.54
	var lip:=rng.randf_range(.46,.91)
	var hue:=Color("#586969").lerp(Color("#9f9178"),rng.randf())
	var belt:=[PackedVector3Array(),PackedVector3Array(),PackedVector3Array(),PackedVector3Array()]
	var cut:=sin(p.x*14.2+p.z*3.3)
	var peak:=p+Vector3(-r*(.09+.12*cut),h*(1.03+.075*cut),w*(.03+.14*cut))
	for i in count:
		var a:=TAU*i/count+phase+rng.randf_range(-.08,.08)
		var arm:=Vector3(cos(a)*r,0,sin(a)*w)*rng.randf_range(.82,1.056)
		var height:=h*(.84+.19*cos(a-.53+cut*2.4)+rng.randf_range(-.15,.117))
		belt[0].append(p+arm*.81-Vector3.UP*maxf(.47,.6*r))
		belt[1].append(p+arm+Vector3.UP*height*.22)
		belt[2].append(p+arm*lip+Vector3.UP*height*.77+Vector3.LEFT*.05*r)
		belt[3].append(p+arm*lip*(.69-.17*cut)+Vector3.UP*height+Vector3.LEFT*(.103+.096*cut)*r)
	for i in count:
		var b:=(i+1)%count
		for j in 3:
			var c:=hue.darkened((2-j)*.079+rng.randf_range(.01,.09))
			k.quad(belt[j][i],belt[j+1][i],belt[j+1][b],belt[j][b],c)
		_triangle(k,peak,belt[3][b],belt[3][i],hue.lightened(.045),0.,0.)

func _triangle(k:Kit,a:Vector3,b:Vector3,c:Vector3,tint:Color,kind:float,tip:float)->void:
	var n:=(b-a).cross(c-a).normalized();var j:=k.points.size()
	if n.length_squared()<.5:return
	k.points.append_array([a,b,c]);k.normals.append_array([n,n,n])
	k.colors.append_array([tint,tint,tint]);k.uv.append_array([Vector2.ZERO,Vector2.RIGHT,Vector2.DOWN])
	k.craft.append_array([Vector2(kind,tip*.58),Vector2(kind,tip*.58),Vector2(kind,tip)])
	k.indices.append_array([j,j+2,j+1])

func _blades(k:Kit,root:Vector3,h:float,head:bool)->void:
	reeds+=1
	var tint:=Color("#547039").lerp(Color("#d1b760"),rng.randf()*.74)
	for i in 8:
		var a:=rng.randf()*TAU;var dir:=Vector3(cos(a),0,sin(a))
		var d:=dir.cross(Vector3.UP)*h*rng.randf_range(.019,.046)
		var p:=root+dir*rng.randf_range(.0,.096)
		var stem:=Vector3.UP*h*rng.randf_range(.51,1.04)
		var side:=dir*rng.randf_range(.19,.45)*h
		var mid:=p+stem*.62+side*.25;var top:=p+stem+side+Vector3.LEFT*h*.09
		var col:=tint.darkened(.09*(i%4))
		var start:=k.points.size()
		k.quad(p-d,p+d,mid+d*.77,mid-d*.77,col,1)
		for v in [start+2,start+3]:k.craft[v]=Vector2(1.,.53)
		_triangle(k,mid-d*.77,mid+d*.77,top,col.lightened(.071),1.,1.)
	if head:
		var ear:=root+Vector3(-.21,1.15,rng.randf_range(-.17,.17))*h
		var u:=Vector3.RIGHT*.014
		var j:=k.points.size();k.quad(root-u,root+u,ear+u,ear-u,Color("#ad9653"),1)
		k.craft[j+2]=Vector2(1.,1.);k.craft[j+3]=Vector2(1.,1.)
		for i in 6:
			var v:=Vector3.RIGHT.rotated(Vector3.UP,i*1.0472)*h*.046
			var next:=v.rotated(Vector3.UP,1.0472)
			_triangle(k,ear+v,ear+next,ear+Vector3(-.135,.259,.0)*h,Color("#e5c987"),1.,1.)

func _trees()->void:
	# Tree silhouettes follow the wind, with open gaps at the foot of the tower.
	# Combine nearby trunks and crowns instead of submitting one draw per tree.
	rng.seed=3124007
	var groups:=[Kit.new(),Kit.new(),Kit.new(),Kit.new()]
	var rows:=[[-322,-21,17,7],[-286,-25,21,9],[-255,-18,14,6],[-241,-8,12,4],[-222,-6,9,3],[-200,-16,12,5],[-186,-5,18,6],[-168,-3,11,4],[-146,9,9,3],[-129,9,8,3],[-104,11,7,3],[-85,20,6,3],[-119,123,11,3],[-156,130,13,6],[-189,127,16,5],[-223,141,19,9],[-272,142,18,8]]
	for row:Array in rows:
		var group:Kit=groups[(0 if row[0]<-224 else 1) if row[1]<64 else (2 if row[0]<-183 else 3)]
		for i in int(row[3]):
			var angle:=i*2.39996+rng.randf_range(-.48,.48)
			var f:=sqrt(float(i)/row[3]);var radius:=float(row[2])*.91*f
			var p:=_point(row[0]+radius*cos(angle),row[1]+radius*sin(angle)*.71)
			var h:=float(row[2])*rng.randf_range(.66,1.12)*(1.-.49*f)
			if p.y<.69 or not _free(p,h*.19) or blocked(p) or street._trees.blocked(p):continue
			if p.x< -240. or (p.x> -197. and p.x< -178. and p.z< -4.):h*=1.17
			var species:=rng.randf()
			if species<.13 and p.x< -148.:
				_stock_tree("Pine0",p,h*.91)
			elif species<.36:
				_stock_tree("Copse0",p,h*.87)
			else:
				_pine(group,p-Vector3.UP*.24,h)
			trees+=1;anchors.append(p);tree_sites.append(p)
			_register(p,Vector2.ONE*maxf(.45,h*.039),p.y+minf(h,6.))
	for group:Kit in groups:
		if group.points.is_empty():continue
		var cluster:=group.bake(self,"岸松",finish)
		cluster.visibility_range_end=566.;cluster.visibility_range_end_margin=15.
		cluster.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		shadows.append(cluster)
	for label:String in groves:_multi(label,groves[label],435.,false)
	var undergrowth:=[]
	for center:Vector3 in tree_sites:
		if center.x< -277. or rng.randf()>.72:continue
		var u:=Vector3.RIGHT.rotated(Vector3.UP,TAU*rng.randf())
		for i in 3:
			var p:=_point(center.x+u.x*(1.4+i)+rng.randf_range(-1.,1.),center.z+u.z*(1.4+i))
			if p.y<.56 or blocked(p) or not _free(p,.73) or street._trees.blocked(p):continue
			var k:=rng.randf_range(.68,1.94)/float(street._trees.stock["Shrub0"].get_aabb().size.y)
			undergrowth.append(Transform3D(Basis(Vector3.UP,TAU*rng.randf()).scaled(Vector3(k*1.13,k,k)),p-Vector3.UP*.12))
	_multi("Shrub0",undergrowth,172.,true)

func _stock_tree(label:String,p:Vector3,h:float)->void:
	if not groves.has(label):groves[label]=[]
	var bounds:AABB=street._trees.stock[label].get_aabb()
	var k:=h/bounds.size.y
	var origin:=p-Vector3.UP*(.21+bounds.position.y*k)
	groves[label].append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*k),origin))

func _multi(label:String,items:Array,radius:float,lightweight:bool)->void:
	if items.is_empty():return
	var mesh:=MultiMesh.new();mesh.transform_format=MultiMesh.TRANSFORM_3D
	mesh.mesh=street._trees.stock[label];mesh.instance_count=items.size()
	for i in items.size():mesh.set_instance_transform(i,items[i])
	var draw:=MultiMeshInstance3D.new();draw.multimesh=mesh;draw.name="海风林_"+label
	draw.visibility_range_end=radius;draw.visibility_range_end_margin=5.
	draw.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if lightweight else GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	add_child(draw)
	if lightweight:fringe.append(draw)

func _pine(k:Kit,p:Vector3,h:float)->void:
	# Wind-pruned coastal pine. The crown is built from overlapping, offset boughs.
	var drift:=Vector3(rng.randf_range(-.24,-.056),0.,rng.randf_range(-.12,.12))*h
	var bark:=Color("#5b3930").lerp(Color("#3c312a"),rng.randf())
	var tint:=Color("#164536").lerp(Color("#859044"),rng.randf_range(.06,.62))
	var turn:=rng.randf()*TAU
	var broad:=rng.randf_range(.81,1.34)
	var start:=rng.randf_range(.34,.56)
	var knee:=p+Vector3.UP*h*start+drift*.22
	var neck:=p+Vector3.UP*h*.72+drift*.72
	var crown:=p+Vector3.UP*h*.93+drift
	k.rod(p,knee,h*.027,bark,2,6,h*.019)
	k.rod(knee,neck,h*.0195,bark,2,6,h*.012)
	k.rod(neck,crown,h*.013,bark,2,5,h*.004)
	var count:=rng.randi_range(7,10)
	for j in count:
		var t:=float(j)/count
		var a:=turn+j*2.39996+rng.randf_range(-.45,.45)
		var ray:=Vector3(cos(a),0.,sin(a))
		var branch:=knee.lerp(neck,t/.64) if t<.64 else neck.lerp(crown,(t-.64)/.36)
		var r:=h*broad*lerpf(.208,.085,t)*rng.randf_range(.82,1.24)
		var point:=branch+ray*r+Vector3.UP*h*rng.randf_range(.027,.114)+drift*.11
		var elbow:=branch.lerp(point,.67)-Vector3.UP*h*.039
		k.rod(branch,elbow,h*.0103,bark,2,5,h*.006)
		k.rod(elbow,point,h*.006,bark,2,4,h*.002)
		var c:=tint.darkened(rng.randf_range(.0,.19)+.12*(1.-t))
		_spray(k,point,ray,h*lerpf(.157,.112,t)*broad,h*rng.randf_range(.085,.16),c)
	_spray(k,crown,Vector3.RIGHT,.154*broad*h,.118*h,tint.lightened(.041))

func _spray(k:Kit,p:Vector3,dir:Vector3,r:float,height:float,tint:Color)->void:
	var sides:=8;var phase:=rng.randf()*TAU
	var across:=dir.cross(Vector3.UP)
	var rim:=PackedVector3Array();var crest:=PackedVector3Array()
	var top:=p+Vector3.UP*height*.92-dir*r*.15
	var base:=p-Vector3.UP*height*.27
	for i in sides:
		var a:=phase+TAU*i/sides
		var off:=(dir*cos(a)*.91+across*sin(a))*r*rng.randf_range(.78,1.19)
		rim.append(p+off+Vector3.UP*height*rng.randf_range(-.14,.31))
		crest.append(p+off*.59+Vector3.UP*height*rng.randf_range(.53,.96))
	for i in sides:
		var j:=(i+1)%sides
		var shade:=tint.darkened(rng.randf_range(.01,.18))
		k.quad(rim[i],crest[i],crest[j],rim[j],shade,2,.75)
		_triangle(k,top,crest[j],crest[i],tint.lightened(.046),2.,.84)
		_triangle(k,base,rim[i],rim[j],shade.darkened(.29),2.,.53)
		var edge:=rim[i].lerp(rim[j],.47)
		_triangle(k,rim[j],crest[i],p+(edge-p)*1.27-Vector3.UP*height*.14,shade,2.,.98)

func _root_plants()->void:
	# Reed-covered margins and small flowers at the public landing. Keep the stone apron clear.
	var grass:=Kit.new();var flowers:=[]
	for c:Vector2 in [Vector2(-76.,51.),Vector2(-82.3,43.7),Vector2(-79.5,79.),Vector2(-72.7,74.),Vector2(-72.55,54.6),Vector2(-96.,22.),Vector2(-112.,17.)]:
		for i in 76:
			var p:=_point(c.x+rng.randf_range(-2.25,2.25),c.y+rng.randf_range(-1.46,1.46))
			if p.y<.14 or is_finite(street.floor_height(p)) or blocked(p) or not _free(p,.23):continue
			_blades(grass,p-Vector3.UP*.047,rng.randf_range(.24,.81),i%7==0)
			if i%6==0:
				flowers.append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*rng.randf_range(1.28,2.48)),p-Vector3.UP*.023))
	if grass.points.size():_trim(grass,"码头石缝芒草",83.)
	_multi("Sunray0",flowers,77.,true)
