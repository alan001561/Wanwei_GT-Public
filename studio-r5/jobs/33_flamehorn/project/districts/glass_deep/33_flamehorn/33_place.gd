extends Node3D
## 石庭实际搭建。门轴、桥墩、桌案和炉台同时登记到步行与物理世界。
const Ground := preload("33_ground.gd")
const DIR := "res://districts/glass_deep/33_flamehorn/"
const STORY := [
	["dinner","缺一副筷子","短筷丢了一根。给麦穗貘掰开米团，它就能跟大家一起吃。"],
	["fans","两把反扇","青扇引凉气，朱扇把热风送回炉底。弓弦借了同一股风。"],
	["tea","夜班的茶","杯沿朝外，壶嘴向里。留给接班人的第一盏，总是温的。"],
	["ledger","香火薄","末页画着一盏分九碗的灯。守炉兽每隔三拍便换一次脚。"],
	["incense","五寸存香","长短不齐的香签记着水位。最长的一根也够不到从前的洪痕。"],
	["tongs","夹炭留花","炭钳没有夹碎花芯。留点活火，回程便用不着重新钻木。"],
	["tracks","学步的蹄印","两步深，一步浅。幼兽练习跟着铃声走，走到暖炉边便睡着了。"],
	["potclip","金缮的三只罐","去年的落石砸坏了盐罐。补罐的人把裂纹接成一条回家的河。"],
	["chime","轮值风铃","风往桥下走时，最短的那只先响。听见铃声，添炭人便抬头望水。"],
	["sled","停在坡顶的炭橇","绳结系在两边，拉橇的食兽能自己挣开。空橇总被推到顺坡那一侧。"],
	["spout","第一口凉泉","泉眼从桥脚移到了石缝。旧竹管接长一截，过路人又能喝上凉水。"],
	["nest","借来的围巾","露团雀把围巾头衔进了巢。另一头仍留在檐下，好让主人找得回来。"]
]
const OUTSIDE := [Vector2(-3.7,-11.5),Vector2(7.,-24.),Vector2(-12.,-71.),Vector2(7.,-78.),Vector2(-10.,-111.),Vector2(7.,-161.)]
const GATE_NAMES := {"D32_33":"西口 · 炭烟坡","D33_34":"东口 · 走泉峡","D28_33":"北口 · 九盏廊"}
var library
var land
var garden: Dictionary
var registry := {}
var garden_live := {}
var garden_focus := Vector2i(-999,-999)
var restricted := false
var anchors := []
var rooms := []
var remote_lamps := []
var near_detail: Node3D
var near_core: Node3D
var deck: Node3D
var hot: Node3D
var hearth_light: OmniLight3D
var cense: Node3D
var lid: Node3D
var coals: Node3D
var steam: Node3D
var gate_nodes := {}
var gate_collision := {}
var gate_open := {}
var censor_ratio:=0.
var want_upright:=false
var bright:=false
var tilt_y:=0.
var lid_y:=0.
var now:=0.
var flame: Node3D
var decor := []
var distant := false
var water: Node3D
var core_origin := Vector3(0,-230,8124)

func setup(craft: RefCounted, terrain: RefCounted) -> void:
	library=craft
	land=terrain
	garden = JSON.parse_string(FileAccess.get_file_as_string(DIR+"33_gardens.json"))
	near_core=child(self,"33_炉巷")
	near_detail=child(near_core,"33_可拆近饰")
	deck=child(near_core,"33_响木桥")
	_halls()
	_crossing()
	_camp()
	_legend()
	_ends()
	_rest_stops()

func child(parent: Node, title: String) -> Node3D:
	var item:=Node3D.new()
	item.name=title
	parent.add_child(item)
	return item

func at(x: float,z: float) -> Vector3:
	return Vector3(x,land.sample(x,8192.+z),8192.+z)

func anchor(label: String, p: Vector3, kind: String, title: String, extra:={}) -> void:
	var item:={"id":"33_flamehorn/"+label,"position":p,"kind":kind,"title":title}
	item.merge(extra)
	anchors.append(item)

func _bin(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x/32.),floori(p.z/32.))

func _register(p: Vector3, half: Vector3, cylinder: bool, zone: String) -> void:
	var record := [p,half,cylinder,zone]
	var d:=Vector3(.51,0,.51)
	var a:=_bin(p-half-d)
	var b:=_bin(p+half+d)
	for i in range(a.x,b.x+1):
		for j in range(a.y,b.y+1):
			var k:=Vector2i(i,j)
			if not registry.has(k):registry[k]=[]
			registry[k].append(record)

func solid(parent: Node3D,p: Vector3,size: Vector3,tag: String, cylinder:=false,zone:="",register:=true) -> CollisionShape3D:
	var body:=StaticBody3D.new()
	body.position=p
	body.name="33_"+tag
	body.collision_layer=1
	body.collision_mask=0
	var hit:=CollisionShape3D.new()
	if cylinder:
		var shape:=CylinderShape3D.new();shape.height=size.y;shape.radius=size.x*.5;hit.shape=shape
	else:
		var shape:=BoxShape3D.new();shape.size=size;hit.shape=shape
	body.add_child(hit)
	parent.add_child(body)
	if register:_register(p,.5*size,cylinder,zone)
	return hit

func blocked(p: Vector3, radius:=.33, tall:=1.76) -> bool:
	var near_edge:=minf(2048.-absf(p.x),minf(p.z-6144.,10240.-p.z))<17.
	if near_edge:
		var mouth:=false
		for id in Ground.SEAMS:
			var target: Array=Ground.SEAMS[id]
			var offset: Vector3=p-target[0]
			var lateral:=absf(offset.dot(target[2]))
			var depth:=-offset.dot(target[1])
			if lateral<=6.+radius and depth<=16.+radius:
				if lateral>6.-radius:return true
				if not gate_open[id] and depth<=10.+radius+.19:return true
				mouth=true
		if not mouth and minf(2048.-absf(p.x),minf(p.z-6144.,10240.-p.z))<=radius:return true
	if not registry.has(_bin(p)):return false
	for hit in registry[_bin(p)]:
		var q: Vector3 = p-hit[0]
		var half: Vector3 = hit[1]
		if q.y>=half.y-.022 or q.y+tall< -half.y:continue
		if hit[2]:
			if q.x*q.x+q.z*q.z<(radius+half.x)*(radius+half.x):return true
		elif absf(q.x)<half.x+radius and absf(q.z)<half.z+radius:return true
	return false

func _halls() -> void:
	var i:=0
	for hall in land.layout.halls:
		var x:=float(hall[0]);var z:=float(hall[1]);var side:=float(hall[2]);var turn:=side*PI*.5
		var p:=Vector3(x,land.sample(x,z),z)
		var hut:=child(near_core,"33_"+str(hall[4]));hut.position=p;hut.rotation.y=turn
		var frames: Array=["kiln","mist","ember","mist","kiln","ember"]
		library.put(hut,"hall")
		library.put(hut,"roof_"+str(frames[i]))
		library.put(hut,"eaves_"+str(["silk","ribbon","indigo"][i%3]))
		var table_z:float=[-1.91,-1.46,-1.78,-2.08,-1.67,-1.52][i]
		library.put(hut,"table",Vector3(0,.004,table_z))
		library.put(hut,hall[3],Vector3(0,.765,table_z))
		library.put(hut,"weave",Vector3(0,.006,table_z+1.479))
		var offset:=Vector3(side,0,0)
		var counter:=p+offset*table_z
		var target:=counter+offset*1.51
		anchor("story/%02d"%i,counter,"room",hall[4],{"index":i,"stand":target,"entrance":p+offset*5.6})
		rooms.append([p+offset*5.6,target,counter,side,hall[4]])
		solid(near_core,counter+Vector3.UP*.733,Vector3(1.253,1.466,2.191),"桌案")
		solid(near_core,p+Vector3(0,3.597,0),Vector3(8.34,.41,9.73),"梁枋")
		solid(near_core,p+Vector3(-3.743*side,1.67,0),Vector3(.35,3.34,9.53),"后墙")
		solid(near_core,p+Vector3(3.847*side,2.992,0),Vector3(.423,.96,4.1),"门额")
		for s in [-1.,1.]:
			var signf33:=float(s)
			solid(near_core,p+Vector3(0,1.672,signf33*4.637),Vector3(7.697,3.344,.396),"侧壁")
			solid(near_core,p+Vector3(3.74*side,1.676,signf33*3.353),Vector3(.499,3.352,3.119),"门侧")
			var lamp:="lantern" if i%2==0 else "teal_lamp"
			library.put(hut,lamp,Vector3(2.218*signf33,2.779,4.404))
			for j in [-1.,1.]:
				library.put(hut,"weave",Vector3(3.16*signf33,.006,1.566*float(j)),PI*.16,Vector3(.78,1,.78))
		var side_obj: String=["lunch","potclip","incense","fans","tea","ledger"][i]
		var off:=Vector3(3.23 if i%2==0 else -3.23,.012,-1.746)
		library.put(hut,side_obj,off)
		solid(near_core,p+Basis(Vector3.UP,turn)*off+Vector3.UP*.47,Vector3(.947,.94,1.48),"侧置物")
		i+=1
	for j in OUTSIDE.size():
		var pos: Vector2=OUTSIDE[j]
		var p:=at(pos.x,pos.y)
		var thing: String=STORY[6+j][0]
		var turn:=float([.28,-.36,.21,-.42,.32,-.73][j])
		library.put(near_core,thing,p,turn)
		anchor("story/%02d"%(j+6),p,"memory",STORY[6+j][1],{"index":6+j})
		if j>0:
			var size: Vector3=[Vector3.ZERO,Vector3(1.42,1,1.42),Vector3(2.09,2.24,.61),Vector3(2.24,1.05,3.2),Vector3(1.44,1.85,1.85),Vector3(1.32,.61,1.32)][j]
			solid(near_core,p+Vector3.UP*size.y*.5,size,"故事_"+thing)
func _crossing() -> void:
	for j in 14:
		library.put(deck,"bridge",Vector3(0,-230,8050+4*j))
	for j in [-1.,1.]:
		var signf33:=float(j)
		var mid:=Vector3(0,-230,8076.+12.*signf33)
		library.put(deck,"brace",mid)
		for s in [-1.,1.]:
			solid(deck,mid+Vector3(2.448*float(s),-7.71,0),Vector3(1.273,14.33,1.273),"桥脚",true)
		solid(deck,Vector3(3.13*signf33,-229.31,8076),Vector3(.334,1.38,56.),"桥栏")
		for z in [-86.,-146.]:
			var pos:=at(3.93*signf33,z)
			var yaw:=0. if j>0 else PI
			library.put(deck,"lamp_post",pos,yaw)
			library.put(deck,"teal_lamp",pos+Vector3(signf33*.727,1.604,0),yaw)
			solid(deck,pos+Vector3.UP*1.36,Vector3(.62,2.72,.62),"桥灯",true)
	solid(deck,Vector3(0,-230.366,8076),Vector3(6.66,.732,56.),"实桥面")
	anchor("bridge/upper",Vector3(0,-230,8076),"bridge","响木桥 · 上")
	anchor("bridge/lower",Vector3(0,-243,8076),"underpass","走泉谷 · 下")
	water=child(near_core,"33_走泉")
	for s in [-1.,1.]:
		var z0:=8076.+float(s)*8.25
		var stream := PackedVector3Array()
		var normals:=PackedVector3Array();var ids:=PackedInt32Array()
		for j in range(99):
			var x:=j-49.
			var z:=z0+sin(.17*x)*.42+cos(.53*x)*.11
			var width:=.37+.104*sin(.18*x)
			for d in [-1.,1.]:
				stream.append(Vector3(x,-242.982,z+width*float(d)))
				normals.append(Vector3.UP)
			var k:=2*j
			if j>0:ids.append_array(PackedInt32Array([k-2,k,k-1,k-1,k,k+1]))
		var m:=ShaderMaterial.new();m.shader=preload("33_flow.gdshader")
		var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=stream;arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_INDEX]=ids
		var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays);mesh.surface_set_material(0,m)
		var node:=MeshInstance3D.new();node.mesh=mesh;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		water.add_child(node)

func _seat(mesh: MeshInstance3D, base: Vector3) -> float:
	var min_h:=-INF
	for v in mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var t: Vector3=mesh.basis*v
		min_h=maxf(min_h,land.sample(base.x+t.x,base.z+t.z)-base.y-t.y)
	return min_h

func _camp() -> void:
	var stove:=at(-5,-3)
	library.put(near_core,"hearth",stove,.52)
	solid(near_core,stove+Vector3.UP*.65,Vector3(1.86,1.3,1.86),"炉石",true)
	anchor("camp",stove,"hearth","合席灶")
	hot=child(near_core,"33_复燃")
	hot.position=stove
	flame=library.put(hot,"fire",Vector3(0,.087,.207))
	library.put(hot,"broth")
	steam=library.put(hot,"vapor",Vector3(0,.986,0))
	hearth_light=OmniLight3D.new();hearth_light.name="33_灶火"
	hearth_light.position=Vector3(0,1.398,.27);hearth_light.omni_range=7.46;hearth_light.light_color=Color("#ff9b43")
	hearth_light.light_energy=1.67;hot.add_child(hearth_light)
	hot.visible=false
	var cen:=at(2.,-9.)
	cense=library.put(near_core,"censer",cen)
	cense.rotation.z=-.995;tilt_y=_seat(cense,cen);cense.position.y+=tilt_y
	lid=library.put(near_core,"cover",at(2.974,-8.738))
	lid.rotation.z=-.496;lid_y=_seat(lid,lid.position);lid.position.y+=lid_y
	coals=library.put(near_core,"ember",cen+Vector3(0,.482,0));coals.visible=false
	anchor("censer",cen,"censer","倒下的双耳炉")
	solid(near_core,cen+Vector3(.186,.482,.037),Vector3(1.676,.964,1.119),"香炉")
	var basket:=at(-5.87,1.91)
	library.put(near_core,"lunch",basket,-.21)
	anchor("lunch",basket,"food","芝麻米团")
	solid(near_core,basket+Vector3.UP*.37,Vector3(.926,.74,.926),"米篮",true)
	for j in [-1.,1.]:
		var signf33:=float(j)
		var p:=at(signf33*2.431,10.71)
		library.put(near_core,"lamp_post",p,PI if j>0 else 0.)
		library.put(near_core,"lantern",p+Vector3(-signf33*.727,1.604,0))
		solid(near_core,p+Vector3.UP*1.366,Vector3(.635,2.732,.635),"迎灯",true)
	library.put(near_core,"weave",at(0,8)+Vector3.UP*.003,0.,Vector3(1.4,.72,1.4))
	for i in 3:
		var pos:=at([-6.86,-6.42,-3.41][i],[-4.13,-1.41,-5.74][i])
		var piece: Node3D = library.put(near_detail,"dinner",pos,PI*.52*i,Vector3.ONE*.53)
		piece.visible=false;decor.append(piece)

func _legend() -> void:
	# 九盏向泉，一根柱芯穿过碗形岩盘。最高盏留出与洞顶的净空。
	var base:=at(35.,-146.)
	var cliff:=child(near_core,"33_九盏向泉");cliff.position=base
	library.put(cliff,"tower",Vector3(0,-4,0),-.4,Vector3(11,77,10))
	solid(near_core,base+Vector3.UP*34.,Vector3(21.,78.,21.),"九盏柱心",true)
	for i in 9:
		var a:=i*1.92+.67
		var r:=7.7+.44*i
		var p:=Vector3(6.5*cos(a),11+i*8.4,6.52*sin(a))
		library.put(cliff,"butte",p-Vector3.UP*6.6,a,Vector3(r*.896,6.38,r*.831))
		library.put(cliff,"lotus",p,a,Vector3(r,.552*r,r))
		if i<8:
			var foot:=p+Vector3(-r*.87,-p.y,r*.48)
			library.put(cliff,"cascade",foot,-.23,Vector3(.93,p.y,2.737))
			for k in [-1.,1.]:
				library.put(cliff,"lantern",p+Vector3(float(k)*r*.87,-1.85,r*.518),a,Vector3.ONE*2.3)
	anchor("vista",base+Vector3.UP*76.,"landmark","九盏向泉")
	for s in [-1.,1.]:
		for q in range(7):
			var signf33:=float(s)
			var a:=float(q)*.71
			var p:=at(signf33*(16.4+1.77*sin(a)),-22.-6.8*q)
			var scale3:=Vector3.ONE*(.54+.391*cos(a))
			library.put(near_detail,"fungus" if q%2==0 else "reed",p,a,scale3)

func _ends() -> void:
	for id in Ground.SEAMS:
		var seam: Array=Ground.SEAMS[id]
		var origin: Vector3=seam[0]-seam[1]*10.
		var gate: Node3D=library.put(self,"threshold",origin,atan2(-seam[1].x,-seam[1].z))
		var size:=Vector3(12.,7.,.379) if id=="D28_33" else Vector3(.379,7.,12.)
		gate_collision[id]=solid(self,origin+Vector3.UP*3.5,size,"封口_"+id,false,"",false)
		gate_nodes[id]=gate;gate_open[id]=false
		anchor("end/"+id,origin,"endpoint",GATE_NAMES[id],{"gate":id})

func open_gate(id: String, enabled: bool) -> void:
	if not gate_open.has(id):return
	gate_open[id]=enabled
	gate_nodes[id].visible=not enabled
	gate_collision[id].disabled=enabled
func _rest_stops() -> void:
	var i:=0
	var names:=["柿灰坎","赤盐坪","走水窑","玉露窝","半盏亭","暖桥头","夹炭垭","百蹄隘","回风埠","慢火矶","眠石岔","小满瓮"]
	for route in ["west","east","north","west_link","east_link","south_link"]:
		var points: Array=land.layout.routes[route]
		for t in [.341,.718]:
			var index:=int(float(points.size())*float(t))
			var f: Array=points[index];var a: Array=points[index-1]
			var forward:=Vector3(f[0]-a[0],0,f[2]-a[2]).normalized()
			var side:=forward.cross(Vector3.UP)
			if i%2==0:side=-side
			var p:=Vector3(f[0],f[1],f[2])+side*5.28
			p.y=land.sample(p.x,p.z)
			var yaw:=atan2(-side.x,-side.z)
			library.put(self,"chime",p,yaw)
			library.put(self,"lunch",p-side*.85,yaw,Vector3.ONE*.92)
			library.put(self,"lantern",p+Vector3.UP*2.283,yaw)
			solid(self,p+Vector3.UP*1.097,Vector3(2.327,2.194,2.327),"歇脚",true)
			anchor("stop/%02d"%i,p,"rest",names[i],{"route":route})
			i+=1
	# 远处岩体只登记一次。物理实体跟随寻址页，查询结果不取决于渲染档。
	for cell in garden:
		for it in garden[cell]:
			var rec:=_solid_info(it)
			if not rec.is_empty():_register(rec[0],rec[1]*.5,true,cell)

func _solid_info(it: Array) -> Array:
	var p:=Vector3(it[1],it[2],it[3]);var scale3:=Vector3(it[5],it[6],it[7])
	var h:=0.;var r:=0.
	match it[0]:
		"stack","tower","butte","spur":
			h=1.07*scale3.y;r=1.29*maxf(scale3.x,scale3.z);p.y-=.05*scale3.y
		"tree":h=4.39*scale3.y;r=.507*scale3.x
		"lamp_post":h=2.77;r=.323
		"talus_0","talus_1","talus_2":h=.842*scale3.y;r=.924*scale3.x
		_:return []
	return [p+Vector3.UP*h*.5,Vector3(2.*r,h,2.*r)]

func _add_cell(id: String) -> void:
	var group:=child(self,"33_坡岸_"+id)
	garden_live[id]=group
	var batches:={}
	for it in garden[id]:
		var key: String = it[0]
		if restricted:
			if key in ["reed","fungus"]:continue
			if key in ["stack","tower","butte","spur"]:key="stack_far"
		if not batches.has(key):batches[key]=[]
		var basis3:=Basis(Vector3.UP,it[4]).scaled_local(Vector3(it[5],it[6],it[7]))
		batches[key].append(Transform3D(basis3,Vector3(it[1],it[2],it[3])))
		var rec:=_solid_info(it)
		if not rec.is_empty():solid(group,rec[0],rec[1],"岸石",true,id,false)
	for k in batches:library.batch(group,k,batches[k],not restricted and k in ["tree","lamp_post","stack","tower","butte"])

func focus(p: Vector3, cheap: bool) -> void:
	distant=p.distance_squared_to(core_origin)>430.*430.
	near_core.visible=not distant
	var point:=Vector2i(floori(p.x/256.),floori(p.z/256.))
	if point==garden_focus and restricted==cheap:return
	var changed:=restricted!=cheap
	restricted=cheap;garden_focus=point
	near_detail.visible=not cheap
	hearth_light.visible=not cheap
	var desired:={}
	for i in range(point.x-1,point.x+2):
		for j in range(point.y-1,point.y+2):
			var k:="%d_%d"%[i,j]
			if garden.has(k):desired[k]=true
	for k in garden_live.keys():
		if changed or not desired.has(k):
			var node: Node3D=garden_live[k]
			remove_child(node);node.free();garden_live.erase(k)
	for k in desired:
		if not garden_live.has(k):_add_cell(k)

func state(upright: bool, held: bool, lit: bool, instant:=false) -> void:
	if instant:censor_ratio=1. if upright else 0.
	want_upright=upright
	coals.visible=upright and not held and not lit
	bright=lit;hot.visible=lit
	for dish in decor:dish.visible=lit
	library.paint("warm",1. if lit else 0.)
	if instant:advance(0.)

func advance(dt: float) -> void:
	now+=dt
	if distant:return
	var end:=1. if want_upright else 0.
	censor_ratio=move_toward(censor_ratio,end,dt*1.693)
	var f:=smoothstep(0.,1.,censor_ratio)
	var p:=at(2.,-9.)
	cense.rotation.z=lerpf(-.995,0.,f)+sin(f*PI*3.)*(1.-f)*.038
	cense.position.y=p.y+tilt_y*(1.-f)+.083*sin(f*PI)
	var t:=at(2.974,-8.738);t.y+=lid_y
	lid.position=t.lerp(p,f)+Vector3.UP*.514*sin(f*PI)
	lid.rotation.z=-.496*(1.-f)
	if bright:
		hearth_light.light_energy=1.639+.153*sin(8.*now)+.129*sin(13.71*now)
		steam.rotation.y=now*.227
		flame.scale.y=.978+.158*sin(now*5.67)

