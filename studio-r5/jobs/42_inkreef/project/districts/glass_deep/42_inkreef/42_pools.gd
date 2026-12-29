extends RefCounted

const L=preload("42_layout.gd")
const Ground=preload("42_ground.gd")
const Sheet=preload("42_mesh.gd")
const Palette=preload("42_palette.gd")
const Stream=preload("42_stream.gd")
const UP:=Vector3.UP
var root:Node3D
var site:Ground
var art:Palette
var deco:Stream
var pool_meshes:Array[MeshInstance3D]=[]
var rng:=RandomNumberGenerator.new()
var upper:Node3D
var water_faces:=[]
var bones:=Sheet.new()
var seams:=Sheet.new()

func _init(parent:Node3D,ground:Ground,palette:Palette,props:Stream) -> void:
	root=Node3D.new()
	root.name="42_六庭同潮"
	parent.add_child(root)
	site=ground
	art=palette
	deco=props
	rng.seed=420039
	upper=Node3D.new()
	upper.name="42_潮池细缘"
	root.add_child(upper)
	for k in 6:
		var face:=_near_surface(k) if k<4 else _deep_surface(k)
		var mesh:=face.instance(root,"潮池_"+str(k+1),art.water[k],false)
		# 着色器将床面提升至潮位，保留准确的可见性包围。
		var volume:=mesh.get_aabb()
		volume.size.y+=maxf(1.2,L.S.y-volume.position.y+1.2-volume.size.y)
		mesh.custom_aabb=volume
		pool_meshes.append(mesh)
		water_faces.append(face.vertices.size()/3)
		if k<4: _shore(k)
		else: _nursery(k)
	bones.instance(root,"潮下礁盆",art.mat("rock"))
	seams.instance(upper,"半沉盐脉",art.mat("nacre"),false)
	_gatherables()

func _near_surface(k:int) -> Sheet:
	var out:=Sheet.new()
	var center:=L.center(k)
	var t:Array=L.PONDS[k]
	var nodes:=site.deck.vertices
	for i in range(0,nodes.size(),3):
		var p:=nodes[i]
		if absf(p.x-center.x)>t[2]+3. or absf(p.z-center.z)>t[3]+3.: continue
		if minf(nodes[i].y,minf(nodes[i+1].y,nodes[i+2].y))>=L.S.y+t[4]+t[6]+.041: continue
		if L.radial(p,k)>1.24: continue
		out.tri(nodes[i],nodes[i+1],nodes[i+2],Color.WHITE,UP)
	return out

func _drop_point(k:int,angle:float,q:float) -> Vector3:
	var pos:=L.point(k,angle,q)
	pos.y=site.floor_at(pos)
	return pos

func _shore(k:int) -> void:
	# 大礁扎在低水线内，小壳随冲淤积在水线外。为玩家沿岸留出一条退潮脚印带。
	for i in range(33):
		var angle:float=i*2.4+k*.52
		var q:=rng.randf_range(.19,.635)
		var pos:=_drop_point(k,angle,q)
		var scale:=rng.randf_range(.51,1.32)
		if i%3==2:
			deco.drop("stone"+str((i+k*3)%8),pos-UP*.12,angle,scale*.71)
		else:
			deco.drop("fan"+str((i+k*5)%8),pos-UP*.092,angle*.53,scale)
	for i in range(52):
		var a:=TAU*(i+.32*rng.randf())/52.
		var q:=rng.randf_range(.876,1.027)
		var pos:=_drop_point(k,a,q)
		var tilt:=site.normal_at(pos)
		if (pos.distance_to(site.data.places.shell.position)<1.33 or pos.distance_to(site.data.places.leaf.position)<1.41): continue
		var model:=("shell"+str((i+k)%8)) if i%2 else ("stone"+str((i+k)%8))
		deco.drop(model,pos-tilt*.019,a+.41,rng.randf_range(.52,.94) if i%2 else rng.randf_range(.064,.221),"",tilt)
		if i%7==0:
			var pp:=_drop_point(k,a-.08,.759)
			deco.drop("kelp",pp-UP*.041,a,.75)
	# 各自的半埋退潮痕断续贴坡，是真实弧面。
	for i in range(77):
		if i%7==2 or i%19 in [4,6,7]: continue
		var u:=TAU*i/77.
		var v:=TAU*(i+1)/77.
		var w:=.948+rng.randf_range(-.022,.018)
		var aa:=_drop_point(k,u,w)
		var bb:=_drop_point(k,v,w)
		var cc:=_drop_point(k,v,w+.008)
		var dd:=_drop_point(k,u,w+.011)
		seams.quad(aa+UP*.012,bb+UP*.011,cc+UP*.006,dd+UP*.008,Color(.49,.54,.44),UP)

func _deep_pos(k:int,u:float,v:float) -> Vector3:
	var ang:=TAU*u
	var pos:=L.point(k,ang,v)
	var h:float=L.PONDS[k][5]
	var fold:float=(sin(7.*ang+v*12.)*.34+cos(3.*ang-v*24.)*.23)*smoothstep(0.,.5,v)
	pos.y=L.S.y+h+(-h+.81)*smoothstep(.713,1.019,v)+fold
	return pos

func _deep_surface(k:int) -> Sheet:
	var water:=Sheet.new()
	for i in 84:
		for j in 18:
			var u:=i/84.
			var v:=(i+1)/84.
			var a:=_deep_pos(k,u,j/18.)
			var b:=_deep_pos(k,u,(j+1)/18.)
			var c:=_deep_pos(k,v,(j+1)/18.)
			var d:=_deep_pos(k,v,j/18.)
			water.quad(a,b,c,d,Color.WHITE,UP)
			var color:=Color(.54,.7,.74).lerp(Color(.84,.9,.79),j/18.)
			bones.quad(_cut_bed(k,a),_cut_bed(k,b),_cut_bed(k,c),_cut_bed(k,d),color,UP)
			if j==17:
				var e:=b-UP*12.
				var f:=c-UP*12.
				bones.quad(_cut_bed(k,b),_cut_bed(k,c),f,e,Color(.59,.62,.65),b-L.center(k))
	return water

func _cut_bed(k:int,a:Vector3) -> Vector3:
	# 水面的岸线仍取真实池缘，实体侧坡在廊体处留槽。
	if absf(a.x-L.center(k).x)<4.92:
		a.y=minf(a.y,L.S.y-10.14)
	# 桥面有完整的厚板和底面。两岸岩盆的起伏在梁下收平。
	if absf(a.z-L.S.z+126.)<5.1: a.y=minf(a.y,L.S.y-1.14)
	return a

func _nursery(k:int) -> void:
	var s:float=-1. if k==4 else 1.
	var x:float=L.PONDS[k][0]
	for i in 124:
		var a:=i*2.4
		var q:=rng.randf_range(.3,.87)
		var pos:=_deep_pos(k,a/TAU,q)
		if absf(pos.x-L.S.x-x)<4.55: continue
		var scale:=rng.randf_range(.74,2.13)
		var key:="fan"+str((i+k)%8) if i%3 else "stone"+str(i%8)
		deco.drop(key,pos-UP*.15,a,scale)
	# 高低错开的窗外扇林，避开券肋和廊内。保持真实水下大尺度。
	for side:int in [-1,1]:
		for i in 17:
			var xx:=x+side*rng.randf_range(5.08,6.83)
			var zz:float=-105.-2.63*i+rng.randf_range(-.6,.6)
			var delta:=L.p(xx,zz)-L.center(k)
			var pos:=_deep_pos(k,atan2(delta.z/L.PONDS[k][3],delta.x/L.PONDS[k][2])/TAU,L.radial(L.p(xx,zz),k))
			deco.drop("fan"+str((i+k+side+1)%8),pos-UP*.091,PI*.5+rng.randf_range(-.34,.34),rng.randf_range(1.37,2.65))
	# 侧盆外圈上游崖壁与沿岸生物，防止从桥上看穿池底。
	for i in 58:
		var pos:=_deep_pos(k,i/58.,.963)
		if absf(pos.x-L.S.x-x)<4.5 or absf(pos.z-L.S.z+126.)<4.: continue
		deco.drop("stone"+str((i+k)%8),pos-UP*.91,i*.43,rng.randf_range(1.71,3.14))
	for i in range(11):
		var point:=L.p(41.*s+rng.randf_range(-1.5,1.2),-91.-i*7.,-5.58)
		if absf(point.z-L.S.z+126.)>5.:
			deco.drop("stone"+str(1+3*(i%2)),point,i*1.2,rng.randf_range(4.8,7.9))

func _gatherables() -> void:
	for key in ["shell","leaf"]:
		var p:Vector3=site.data.places[key].position
		var up:=site.normal_at(p)
		var id:="shell0" if key=="shell" else "kelp"
		var s:float=1.72 if key=="shell" else 1.31
		deco.drop(id,p-up*.006,.33,s,key,up)
		if key=="leaf": deco.drop("kelp",p-UP*.031,.33,.24,"leaf_stub",up)
		else: deco.drop("shell1",p-up*.018,-.43,.34,"shell_chip",up)
