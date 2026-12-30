extends Node3D
## 远岸渔村。每座房子的石墩跟随实测坡地，瓦面有举折，翼角与檐下门窗分色。
const FINISH=preload("hamlet.gdshader")
const TIMBER:=Color("653635")
const INK:=Color("402c32")
const ASHLAR:=Color("66686b")
const VERMILION:=Color("a75537")
const BRASS:=Color("ca9859")
const ROOFS:=[Color("285466"),Color("285456"),Color("304363"),Color("8e4540"),Color("3e5755")]
const LIME:=[Color("f1c999"),Color("e2dfbc"),Color("d29e61"),Color("b75238"),Color("bfceba")]
# x,z, front yaw, half-width, half-depth, floors, wall palette
const BLOCKS:=[
	[[-285.,-39.,.55,4.56,3.07,2,0],[-273.5,-44.5,.61,4.2,3.05,1,1],[-259.,-47.,.46,4.95,3.7,2,3],[-246.,-39.,.59,3.39,2.93,1,2],[-235.,-31.,.38,3.67,2.66,1,1],[-255.,-30.,.45,3.5,2.6,1,4]],
	[[-205.,-51.,.12,4.8,3.1,2,1],[-191.,-49.,-.24,4.85,3.37,1,3],[-180.,-57.,-.12,3.86,3.4,2,2],[-165.,-52.,-.56,4.5,3.21,2,0],[-173.,-40.,-.52,4.2,2.9,1,4]],
	[[-445.,127.,2.49,4.6,3.12,2,3],[-431.,124.,2.78,5.2,3.52,1,2],[-416.,130.,2.62,4.,3.,2,1],[-399.,133.,2.76,4.8,3.5,1,0],[-411.,145.,2.39,5.,3.6,2,2]],
	[[-206.,197.,3.02,4.8,3.27,2,2],[-190.,192.,2.55,5.5,3.78,2,3],[-177.,200.,2.69,4.12,3.1,1,1],[-164.,190.,2.87,4.91,3.42,2,0],[-156.,202.,2.74,3.68,3.,1,3]],
	[[-459.,8.,1.52,4.5,3.4,2,0],[-456.,-5.,1.78,4.3,3.,1,3],[-450.,-18.,1.39,4.1,3.27,2,1]]]
var material:=ShaderMaterial.new()
var blocks:Array[Dictionary]=[]
var walls:SurfaceTool
var pose:=Transform3D.IDENTITY
var terrain:Node3D
var points:Array[Vector3]=[]
var _rng:=RandomNumberGenerator.new()
var bases:Array[Vector4]=[]
var _width:=0.

func build(ground:Node3D)->void:
	terrain=ground;material.shader=FINISH;_rng.seed=75207
	var idx:=0
	for block:Array in BLOCKS:
		walls=SurfaceTool.new();walls.begin(Mesh.PRIMITIVE_TRIANGLES)
		var start:=blocks.size()
		for home:Array in block:_house(home)
		if blocks.size()==start:continue
		var group:=MeshInstance3D.new();group.name="渔灯_%02d"%idx;group.mesh=walls.commit();group.material_override=material
		group.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		group.visibility_range_end=1830.;group.visibility_range_end_margin=80.;add_child(group);idx+=1
	walls=null;terrain=null
	print("RIDGE HAMLETS ",blocks.size()," homes ",idx," clusters")

func blocked(p:Vector3)->bool:
	if p.y<=.04 or p.x> -139. or p.x< -480. or p.z< -75. or p.z>225.:return false
	for section:Dictionary in blocks:
		if p.distance_squared_to(section.center)>256.:continue
		var local:Vector3=section.inverse*p
		if local.y<section.top and absf(local.x)<section.x and absf(local.z)<section.z:return true
	return false

func _quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,hue:Color,kind:int,light:=0.,tile:=false)->void:
	var s:Vector3=pose*a;var t:Vector3=pose*b;var u:Vector3=pose*c;var v:Vector3=pose*d
	var n:=(t-s).cross(v-s).normalized()
	if n.is_zero_approx():return
	var w:=a.distance_to(b) if tile else 1.;var h:=a.distance_to(d) if tile else 1.
	var tex:=[Vector2.ZERO,Vector2(w,0.),Vector2(w,h),Vector2(0.,h)]
	var verts:=[s,t,u,v]
	for i in [0,2,1,0,3,2]:
		walls.set_color(hue);walls.set_uv(tex[i]);walls.set_uv2(Vector2(kind,light));walls.set_normal(n);walls.add_vertex(verts[i])

func _box(p:Vector3,r:Vector3,hue:Color,kind:=0,light:=0.)->void:
	for axis in 3:
		var i:=(axis+1)%3;var j:=(axis+2)%3
		var s:=Vector3.ZERO;var t:=Vector3.ZERO;var u:=Vector3.ZERO
		s[axis]=r[axis];t[i]=r[i];u[j]=r[j]
		_quad(p+s-t-u,p+s+t-u,p+s+t+u,p+s-t+u,hue,kind,light,true)
		_quad(p-s+t-u,p-s-t-u,p-s-t+u,p-s+t+u,hue,kind,light,true)

func _course(x:float,z:float,level:float,width:float,depth:float,axis:Vector3,normal:Vector3,base:Color,open:bool)->void:
	var origin:=Vector3(x,level,z)
	var intervals:=3 if width>3.6 else 2
	var unit:=2.*width/intervals
	for i in intervals:
		var center:=origin+axis*(unit*(i+.5)-width)
		var left:=axis*(unit*.5)
		var top:=Vector3.UP*3.23
		_quad(center-left,center+left,center+left+top,center-left+top,base,1)
		var post:=center-left+normal*.031+Vector3.UP*1.62
		_box(post,Vector3(.107,1.65,.107),TIMBER)
		var bar:=axis*(unit*.365)
		var door:=open and i==1
		var low:=.03 if door else .91
		var seat:=center+normal*.035+Vector3.UP*low
		var cross:=center+normal*.035+Vector3.UP*2.52
		if door:
			_quad(seat-bar,seat+bar,cross+bar,cross-bar,TIMBER,0)
			seat+=Vector3.UP*1.24+normal*.027;cross+=normal*.027
		var glow:=_rng.randf_range(.56,1.18) if _rng.randf()>.18 else .06
		_quad(seat-bar,seat+bar,cross+bar,cross-bar,Color.WHITE,3,glow)
		for rim in [seat,cross]:_box(rim+normal*.044,Vector3(.05,.06,.05)+bar.abs(),INK)
		if door:
			for sign_x:float in [-1.,1.]:
				var tip:=cross+normal*.36+axis*unit*.398*sign_x
				_box(tip+Vector3.UP*.18,Vector3(.038,.33,.038),INK)
				_box(tip-Vector3.UP*.25,Vector3(.158,.23,.158),VERMILION,5,.92)
				_box(tip,Vector3(.175,.038,.175),BRASS)
				_box(tip-Vector3.UP*.52,Vector3(.13,.037,.13),TIMBER)

func _eave(a:float,b:float,y:float,raise_by:float,roof:Color)->void:
	var hip:=maxf(.5,a-.68*b)
	for side:float in [-1.,1.]:
		for j in 3:
			var v:=j/3.;var w:=(j+1)/3.
			for i in 8:
				var t:=i*.25-1.;var u:=t+.25
				var p:=_tile(a,b,y,hip,raise_by,t,v,side);var q:=_tile(a,b,y,hip,raise_by,u,v,side)
				var r:=_tile(a,b,y,hip,raise_by,u,w,side);var s:=_tile(a,b,y,hip,raise_by,t,w,side)
				if side>0.:_quad(p,q,r,s,roof,2,0.,true)
				else:_quad(q,p,s,r,roof,2,0.,true)
				if j==0:_quad(q,p,p-Vector3.UP*.17,q-Vector3.UP*.17,BRASS,0)
			var h1:=_tile(a,b,y,hip,raise_by,side,v,1.);var h2:=_tile(a,b,y,hip,raise_by,side,v,-1.)
			var h3:=_tile(a,b,y,hip,raise_by,side,w,-1.);var h4:=_tile(a,b,y,hip,raise_by,side,w,1.)
			if side>0.:_quad(h1,h2,h3,h4,roof,2,0.,true)
			else:_quad(h2,h1,h4,h3,roof,2,0.,true)
			if j==0:_quad(h1,h2,h2-Vector3.UP*.17,h1-Vector3.UP*.17,TIMBER,0)
		_box(Vector3(0.,y+raise_by,0.),Vector3(hip+.42,.14,.21),roof.lightened(.16))
	for s:float in [-1.,1.]:
		_box(Vector3((hip+.36)*s,y+raise_by+.19,0.),Vector3(.142,.23,.174),BRASS)

func _tile(a:float,b:float,y:float,hip:float,rise:float,t:float,v:float,side:float)->Vector3:
	return Vector3(lerpf(a,hip,v)*t,y+rise*(.55*v+.45*v*v)+.59*pow(absf(t),4.)*(1.-v),side*b*(1.-v))

func _house(home:Array)->void:
	var a:float=home[3];var b:float=home[4];var floors:int=home[5];var paint:int=home[6]
	var yaw:float=home[2];var center:=Vector3(home[0],0.,home[1]);var basis:=Basis(Vector3.UP,yaw)
	var bottom:=INF;var high:=-INF
	for x in [-a,0.,a]:
		for z in [-b,0.,b]:
			var v:float=terrain.floor_height(center+basis*Vector3(x,0,z))
			bottom=minf(bottom,v);high=maxf(high,v)
	if bottom<1. or high-bottom>8.5:return
	center.y=high+.22;pose=Transform3D(basis,center)
	var foundation:=high-bottom+1.5
	_box(Vector3.DOWN*foundation*.5,Vector3(a+.22,foundation*.5,b+.22),ASHLAR,4)
	_box(Vector3.ZERO,Vector3(a+.34,.17,b+.34),ASHLAR.lightened(.17),4)
	var roof:Color=ROOFS[(blocks.size()+paint)%ROOFS.size()]
	for i in floors:
		var y:=i*3.3
		var color:Color=LIME[paint] if not i else LIME[(paint+1)%LIME.size()]
		for s:float in [1.,-1.]:
			_course(0.,b*s,y,a,b,Vector3.RIGHT*s,Vector3.BACK*s,color,i==0 and s>0.)
			_course(a*s,0.,y,b,a,Vector3.FORWARD*s,Vector3.RIGHT*s,color,false)
		_box(Vector3.UP*(y+3.08),Vector3(a+.22,.17,b+.22),TIMBER)
		if i<floors-1:_box(Vector3.UP*(y+3.31),Vector3(a+.49,.12,b+.49),roof)
	_eave(a+.98,b+.94,3.3*floors-.1,b*.69,roof)
	blocks.append({"inverse":pose.affine_inverse(),"center":center,"top":3.3*floors+3.,"x":a+.51,"z":b+.51})
	points.append(center+pose.basis*Vector3(0.,2.,b+.4))
	bases.append(Vector4(center.x,center.z,bottom,high))
