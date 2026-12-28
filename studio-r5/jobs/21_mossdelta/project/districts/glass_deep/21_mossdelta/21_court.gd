extends RefCounted
## 栈桥灯、归席、竹甑、六棚、岸边器具和草木。坐标全部相对于泽心。
const Land = preload("21_land.gd")
const Kit = preload("21_mesh.gd")
const Trip = preload("21_catch.gd")
const CAGE := Vector2(-.65,-22.)
const OBSERVE := Vector2(3.,-51.)
const TABLE := Vector3(-3.35,0.,7.75)
const TRACES := [
	["归舟双碗",-3.35,7.75,"两双箸，只有一只碗留着热气。守渡人把另一双留给晚舟。"],
	["一线红扣",-4.65,-20.9,"旧篾圈接了一截红绳。水涨时，顺着红头也摸得着笼口。"],
	["螺壳沙标",-4.6,-35.5,"壳口一齐朝北。上一场急水把它们推到砂脊背面。"],
	["伏叶虾须",5.6,-52.6,"伞叶的影子逆流一晃，几对青须从叶柄下探出来。"],
	["隔夜米香",20.1,-60.2,"锅沿压着去年的荷叶梗。灶上人说，叶子卷得松，热气才转得开。"],
	["湿布风铃",26.3,-55.15,"铃舌缠了湿布。夜里开灶，轻响两声便有人端碗来。"],
	["北桥补绳",16.7,-75.9,"新绳浅黄，旧绳发黑，交接处的双扣是归舟人的手法。"],
	["落差三声",-97.8,-72.1,"细流像筷尖，宽瀑像鼓，最远那道落水，隔了半息才听得见。"],
	["苇灰封瓮",-39.5,45.8,"瓮口薄薄一层白灰。泡茶的清水，单独从滴岩下接来。"],
	["双季刻痕",39.5,61.8,"水尺上多了一行短划。去年满水，竹筏能贴着窗沿过。"],
	["未收的篾梭",-31.5,-26.2,"还有一梭没穿完。补网人听见开灶铃，扔下梭子就跑了。"],
	["压油石",104.5,-44.2,"灯油瓮顶压着一枚泽石，免得好奇的小虾把瓮盖顶开。"]
]
const ROOF := ["345b60","466763","5a6754","477573","395860","4b6167"]
const WOOD := ["865332","825435","74472e","755939","85502e","72523e"]
var land
var base:Node3D
var solid:ShaderMaterial
var mist:ShaderMaterial
var cache := {}
var used := {}
var lod_nodes := []
var glow_points := []
var details := []
var batches := {}
var huts := {}
var home:Node3D
var dish:Node3D
var caged:Node3D
var trap:MeshInstance3D
var tether:MeshInstance3D
var basket_floor := Vector3.ZERO
var basket_rack := Vector3.ZERO
var table_lamp:MeshInstance3D
var lid:MeshInstance3D
var hot:Node3D
var vapor_puffs := []
var fire_glow:OmniLight3D
var lamp_glow:OmniLight3D
var tiny := false
var last_focus := Vector3(0,999,0)
var last_stage := -1
var was_packed := false
var cord_node:MeshInstance3D
var clips := []

func cancel_animation() -> void:
	for t in clips:
		if t.is_valid():t.kill()
	clips.clear()

func build(host:Node3D,ground,materials:Dictionary,waterbed) -> void:
	base=host
	land=ground
	solid=materials.craft
	mist=materials.steam
	for room in land.huts: _house(room,huts.size())
	_fishing()
	_feast()
	_signs(waterbed)
	_bank()
	_court_objects()
	_flush()
	focus(Vector3.ZERO,false,true)

func model(key:String) -> ArrayMesh:
	if not cache.has(key):
		cache[key]=Kit.new().unpack(key,solid)
	return cache[key]

func prop(key:String,p:Vector3,yaw:float=0.,size:float=1.,parent:Node3D=null) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name="21_"+key
	piece.mesh=model(key)
	piece.position=p
	piece.rotation.y=yaw
	piece.scale=Vector3.ONE*size
	piece.visibility_range_end=105.0
	if parent==null: parent=base
	parent.add_child(piece)
	used[key.trim_suffix("_lo")]=true
	if key in ["trap","lamp","reeds","rock0","rock1","rock2","rock3","leaf0","leaf1","leaf2"]:
		lod_nodes.append([piece,key])
	return piece

func _batch(key:String,p:Vector3,yaw:float,sz:Vector3,group:String="岸") -> void:
	var bucket := "%s/%s/%d/%d"%[group,key,floori(p.x/48.),floori(p.z/48.)]
	if not batches.has(bucket): batches[bucket]=[]
	batches[bucket].append(Transform3D(Basis(Vector3.UP,yaw).scaled_local(sz),p))
	used[key.trim_suffix("_lo")]=true

func _flush() -> void:
	for key in batches:
		var data:Array=batches[key]
		var split:PackedStringArray = key.split("/")
		var name := split[1]
		var g := MultiMeshInstance3D.new()
		g.name="21_"+key.replace("/","_")
		var mm := MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=model(name)
		mm.instance_count=data.size()
		for i in range(data.size()): mm.set_instance_transform(i,data[i])
		g.multimesh=mm
		g.visibility_range_end=180. if split[0]=="灯" else 89.
		g.visibility_range_end_margin=4.
		base.add_child(g)
		var mid := mm.get_aabb().get_center()
		details.append([g,mid,split[0],name])
	batches.clear()

func focus(p:Vector3,low:bool,force:bool=false) -> void:
	if not force and tiny==low and last_focus.distance_squared_to(p)<16.:return
	if force or tiny!=low:
		for p2 in lod_nodes:
			p2[0].mesh=model(p2[1]+("_lo" if low else ""))
	last_focus=p
	tiny=low
	for d in details:
		var node:MultiMeshInstance3D=d[0]
		var ds:float=p.distance_squared_to(d[1])
		var radius := 205.0 if d[2]=="灯" else (64. if low else 118.)
		node.visible=ds<radius*radius and not (low and d[2]=="细")
		if not node.visible:continue
		var key:String=d[3]
		if key!="lotus":
			var coarse:bool = low or ds>2209.
			node.multimesh.mesh=model(key+("_lo" if coarse else ""))
	for g in glow_points:
		var lamp:OmniLight3D=g[0]
		lamp.visible=lamp.position.distance_squared_to(p)<(420. if low else 1940.) and (not low or g[1])

func _light(p:Vector3,color:Color,radius:float,power:float,always:bool) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.name="21_水灯"
	lamp.light_color=color
	lamp.light_energy=power
	lamp.omni_range=radius
	lamp.shadow_enabled=false
	lamp.position=p
	lamp.omni_attenuation=1.22
	base.add_child(lamp)
	glow_points.append([lamp,always,power])
	return lamp

func _at(x:float,z:float) -> Vector3:
	return Vector3(x,land.grid(x,z),z)

func _house(room:Dictionary,j:int) -> void:
	var data := Node3D.new()
	data.name="21_"+room.title
	base.add_child(data)
	huts[room.key]=data
	var p:Vector3 = room.p
	var wood := Kit.tone(WOOD[j],0)
	var brace := Kit.tone("b17d4c",0)
	var joist := Kit.tone("563b30",0)
	var red := Kit.tone("ab4826",7)
	var tile := Kit.tone(ROOF[j],2)
	var tile_edge := Kit.tone("82a294",2)
	var pole := Kit.new()
	var roof := Kit.new()
	var cloth := Kit.new()
	var w := 3.55+j%3*.19
	var h := 3.34+.14*(j%2)
	var d := 2.96
	var back := p-Vector3.BACK*d
	for sx in [-1.,1.]:
		for z in [-d,0.,d]:
			var post:Vector3 = p+Vector3(w*sx,0,z)
			pole.beam(post,post+Vector3.UP*h,.265,.265,wood,.34)
			pole.beam(post,post+Vector3.UP*.26,.38,.38,Kit.tone("616c63",2),.27)
			pole.beam(post+Vector3.UP*(h-.79),post+Vector3(-.8*sx,h,0),.125,.152,brace)
			land.obstacle(post+Vector3.UP*(h*.5),Vector3(.183,h*.5,.183))
		var x:float = w*sx
		for y in [.24,1.01,h-0.08]:
			pole.beam(p+Vector3(x,y,-d),p+Vector3(x,y,d),.138,.174,wood)
		land.obstacle(p+Vector3(x,.56,0),Vector3(.093,.56,d))
		for l in range(12):
			var z := -d+(l+.5)*d/6.
			pole.beam(p+Vector3(x,0,z),p+Vector3(x,1,z),d/6.-.017,.085,Kit.tone(WOOD[j],0,.89+.12*cos(l*1.92)))
		for k in range(1,9):
			var z := -d+(2.*d*k)/9.
			pole.beam(p+Vector3(x,1.,z),p+Vector3(x,h-.04,z),.039,.048,brace)
		for sign_z in [-1.,1.]:
			var z:float=sign_z*d
			pole.beam(p+Vector3(x,h,z),p+Vector3(0,h+1.77,z),.158,.18,wood)
		# 低瓦边向上翘，压每道瓦垄。两坡在脊梁合拢，雨水流到侧窗外。
		for row in range(16):
			var low_edge := []
			var high_edge := []
			for col in range(13):
				var a := float(col)/12.
				var xx:float = (w+.85)*sx*a
				var yy := h+1.95-2.13*a+.45*pow(a,5.1)
				var z0 := -d-1.+row*(2.*d+2.)/16.
				var z1 := -d-1.+(row+1)*(2.*d+2.)/16.
				var pt0 := p+Vector3(xx,yy+.39*pow(absf(z0)/(d+1.),4.)*a,z0)
				var pt1 := p+Vector3(xx,yy+.39*pow(absf(z1)/(d+1.),4.)*a,z1)
				low_edge.append(pt0)
				high_edge.append(pt1)
				if col>0:
					roof.panel(low_edge[col-1],pt0,pt1,high_edge[col-1],tile,Vector3.UP)
					if col%3==0: roof.cane([pt0,pt1],.025,Kit.tone("2d4341",2),5)
			roof.cane(low_edge,.05,tile_edge,6)
			if row==15: roof.cane(high_edge,.057,tile_edge,6)
			roof.cane([low_edge[-1],high_edge[-1]],.089,joist,7)
		# 缝线、短帘与开门净宽 3.8 米。
		for strip in range(3):
			var left:float = (1.93+strip*.43)*sx
			var right:float = (2.35+strip*.43)*sx
			var a:=p+Vector3(left,h-.13,d+.14)
			var b:=p+Vector3(right,h-.13,d+.14)
			var below := Vector3(0,-.72-.075*sin(strip*2.+j),.068)
			cloth.panel(a,b,b+below,a+below,red if strip==1 else Kit.tone("2a706c",7))
			cloth.panel(a+below+Vector3(0,.035,.004),b+below+Vector3(0,.035,.004),b+below+Vector3(0,.08,.004),a+below+Vector3(0,.08,.004),Kit.tone("f3c77e",7))
		var light_at := p+Vector3(sx*(w-.57),h-.99,d+.24)
		prop("lamp",light_at,.35*j,.86,data)
		_light(light_at+Vector3.UP*.39,Color("ffb168"),4.4,.86,j==0)
	for l in range(21):
		var xx := -w+(l+.5)*(2.*w/21.)
		var y := h-.024 if l<5 or l>15 else 1.24
		pole.beam(back+Vector3(xx,0,0),back+Vector3(xx,y,0),2.*w/21.-.015,.099,Kit.tone(WOOD[j],0,.94+sin(l*1.81)*.09))
		if y<2.:
			pole.beam(back+Vector3(xx,y,0),back+Vector3(xx,h,0),.037,.063,brace)
	land.obstacle(back+Vector3.UP*1.6,Vector3(w,1.6,.082))
	for y in [.17,1.22,h-.11]:
		pole.beam(back+Vector3(-w,y,0),back+Vector3(w,y,0),.164,.129,wood)
	pole.beam(p+Vector3(0,h+1.93,-d-1.18),p+Vector3(0,h+1.93,d+1.18),.29,.31,tile_edge,.34)
	for k in [-1,0,1]:
		pole.beam(p+Vector3(-w-.31,h,d*k),p+Vector3(w+.31,h,d*k),.21,.204,joist)
		pole.beam(p+Vector3(0,h,d*k),p+Vector3(0,h+2.,d*k),.14,.14,joist)
	pole.mount(data,"21_榫柱",solid,true)
	roof.mount(data,"21_翘瓦",solid,true)
	cloth.mount(data,"21_半帘",solid)
	prop("chime",p+Vector3(w-.18,h-.8,d+.49),j*.3,1.,data)
	for s in [-1.,1.]:
		var ref := p+Vector3(s*2.58,0,-2.13)
		var item:String = [["jar","spool"],["spool","trap"],["jar","jar"],["rod","spool"],["jar","jar"],["kettle","chime"]][j][0 if s<0 else 1]
		var decor := prop(item,ref+Vector3.UP*(1.93 if item=="chime" else .01),.73*s,1.,data)
		if item!="chime":
			land.obstacle(ref+Vector3.UP*.37,Vector3(.45,.38,.36))
			_hit_from(decor)
	var bench_pos := p+Vector3(0,0,-1.26)
	if room.key=="steam":
		var cooker := prop("steamer",bench_pos+Vector3.UP*.04,0.,1.,data)
		_hit_from(cooker)
		lid=prop("lid",bench_pos+Vector3.UP*.849,0.,1.,data)
		land.obstacle(bench_pos+Vector3.UP*.49,Vector3(.74,.53,.73))
		hot=plate(bench_pos+Vector3.UP*.791,data)
		fire_glow=_light(bench_pos+Vector3.UP*.51,Color("ffa253"),4.35,1.71,true)
		_steam(bench_pos+Vector3.UP*1.04,data)
	else:
		var bench := prop("desk",bench_pos,0.,1.,data)
		_hit_from(bench)
		land.obstacle(bench_pos+Vector3.UP*.45,Vector3(1.087,.48,.43))
		var center:MeshInstance3D=prop(["jar","spool","kettle","rod","lamp","chime"][j],bench_pos+Vector3.UP*.862,0.,.79,data)
		if j==5: center.position.y+=1.42

func _hit_from(p:MeshInstance3D) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	body.name="21_器物"
	shape.shape=p.mesh.create_trimesh_shape()
	body.add_child(shape)
	p.add_child(body)

func plate(p:Vector3,parent:Node3D) -> Node3D:
	var group := Node3D.new()
	group.name="21_荷叶蒸虾"
	group.position=p
	parent.add_child(group)
	prop("plate",Vector3.ZERO,0.,1.,group)
	# 盘上荷叶的三处支承高度由母件表面剖分测得，单位为米。
	var rests:=[.1433,.1471,.1471]
	for j in range(Trip.PORTION):
		var a := TAU*j/Trip.PORTION
		prop("prawn",Vector3(.175*cos(a),rests[j],.175*sin(a)),PI*.58-a,.78,group)
	return group

func _steam(p:Vector3,parent:Node3D) -> void:
	var m := Kit.new()
	m.panel(Vector3(-.5,-.5,0),Vector3(.5,-.5,0),Vector3(.5,.5,0),Vector3(-.5,.5,0),Color("ffeac9"),Vector3.BACK,true)
	var mesh := m.arraymesh(mist,"21_蒸汽")
	for i in range(8):
		var puff := MeshInstance3D.new()
		puff.mesh=mesh
		puff.position=p
		puff.name="21_汽"
		puff.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(puff)
		vapor_puffs.append([puff,p])

func _fishing() -> void:
	var rig := Kit.new()
	var p := _at(CAGE.x,CAGE.y)
	basket_floor=p+Vector3.UP*.025
	basket_rack=p+Vector3(-1.12,1.02,.45)
	var post := _at(-2.69,-21.6)
	var post_head := post+Vector3.UP*1.63
	var c := Kit.tone("835635",0)
	rig.beam(post-Vector3.UP*.12,post_head,.115,.132,c,.3)
	rig.beam(post_head-Vector3.RIGHT*.1,post_head+Vector3.RIGHT*1.52,.096,.09,c)
	rig.beam(post_head-.53*Vector3.UP,post_head+.67*Vector3.RIGHT,.08,.09,c)
	for dx in [-.34,.34]:
		var pos:Vector3 = basket_rack+Vector3(dx,-.048,0)
		rig.beam(pos+Vector3.FORWARD*.33,pos+Vector3.BACK*.33,.094,.091,c)
		rig.beam(pos-.52*Vector3.UP,pos,.085,.087,c)
		rig.beam(pos-Vector3.UP*.52,post+Vector3.UP*.42,.088,.085,c)
	rig.mount(base,"21_下笼挑架",solid,true)
	land.obstacle(post+Vector3.UP*.64,Vector3(.082,.71,.082))
	land.obstacle(basket_rack-Vector3.UP*.23,Vector3(.535,.285,.348))
	trap=prop("trap",basket_rack)
	caged=Node3D.new()
	caged.name="21_入笼活虾"
	trap.add_child(caged)
	for j in range(Trip.PORTION): prop("shrimp",Vector3((j-1)*.26,.119+j*.032,.034*cos(j)),.37*j,.73,caged)
	var line := Kit.new()
	line.cane([post_head+Vector3.RIGHT*1.31,post_head+Vector3(1.63,-.27,-.18),basket_floor+Vector3.UP*.602],.014,Kit.tone("d79045",1))
	tether=line.mount(base,"21_湿索",solid)
	var latch := Kit.new()
	latch.cane([post_head+Vector3.RIGHT*.87,basket_rack+Vector3.UP*.584],.014,Kit.tone("c45029",7))
	cord_node=latch.mount(base,"21_挂索",solid)
	var buoy := _at(5.6,-52.6)
	prop("rod",buoy,.12,.78)
	land.obstacle(buoy+Vector3.UP*.8,Vector3(.11,.99,.086))
	var mark := _at(-4.6,-35.5)
	for j in range(9):
		var pt := _at(mark.x+.33*sin(j),mark.z+.135*j)
		_batch("rock3",pt,1.+.19*j,Vector3(.15,.205,.094))

func _feast() -> void:
	home=Node3D.new()
	home.name="21_留饭岸"
	base.add_child(home)
	var desk := prop("desk",TABLE,0.,1.,home)
	_hit_from(desk)
	land.obstacle(TABLE+Vector3.UP*.46,Vector3(1.087,.47,.43))
	dish=plate(TABLE+Vector3.UP*.86,home)
	table_lamp=prop("lamp",TABLE+Vector3(-.90,.862,.014),.42,.68,home)
	lamp_glow=_light(TABLE+Vector3(-.9,1.13,0),Color("ffad5b"),4.65,1.6,true)
	var seat := Kit.new()
	var walnut := Kit.tone("73452f",0)
	for l in [-1,1]:
		var p := TABLE+Vector3(l*.69,.39,-1.03)
		seat.beam(p-Vector3.RIGHT*.31,p+Vector3.RIGHT*.31,.4,.093,walnut)
		for i in [-1,1]:
			var q := p+Vector3(.237*i,0,0)
			seat.beam(q,q-Vector3.UP*.39,.083,.273,walnut)
		land.obstacle(p-Vector3.UP*.186,Vector3(.314,.237,.20))
	seat.mount(home,"21_双凳",solid,true)

func _signs(world) -> void:
	var m := Kit.new()
	var timber := Kit.tone("6e4a31",0)
	for p in world.lanterns: _batch("lamp",p,0.,Vector3.ONE*.83,"灯")
	var points := [Vector2(-5.7,-3.8),Vector2(-5.4,-12),Vector2(-4.65,-20.9),Vector2(-4.9,-32.5),Vector2(5.7,-38),Vector2(8.4,-49),Vector2(15,-53),Vector2(27,-65),Vector2(21,-76),Vector2(-28,-76),Vector2(-25,-57),Vector2(-17,-40),Vector2(-14,-21),Vector2(-11,-9),Vector2(-8,3),Vector2(13,4),Vector2(21,-16),Vector2(25,-35)]
	for j in range(points.size()):
		var q:Vector2=points[j]
		var p := _at(q.x,q.y)
		var h := 2.26+.111*sin(j*1.96)
		var u:=Vector3.RIGHT*(1. if p.x<0 else -1.)
		m.beam(p-.18*Vector3.UP,p+h*Vector3.UP,.12,.12,timber,.35)
		m.beam(p+h*Vector3.UP-u*.14,p+h*Vector3.UP+u*.72,.104,.096,timber)
		m.beam(p+(h-.52)*Vector3.UP,p+h*Vector3.UP+u*.41,.07,.079,timber)
		land.obstacle(p+Vector3.UP*h*.5,Vector3(.063,h*.5,.063))
		var top := p+Vector3.UP*(h-.659)+u*.52
		prop("lamp",top,j,.79)
		_light(top+Vector3.UP*.3,Color("ffad60"),4.75,1.36,j in [0,2,5,6,8])
	m.mount(base,"21_引归灯杆",solid,true)

func _bank() -> void:
	var r := RandomNumberGenerator.new()
	r.seed=215321
	for i in range(3):
		for j in range(126):
			var z := r.randf_range(-137,137)
			var side := -1 if j%2 else 1
			var x := Land.axis(i,z)+Land.width(i,z)*side*r.randf_range(.73,1.42)
			if Vector2(x,z).length()<10.:continue
			var p := _at(x,z)
			if p.distance_to(basket_floor)<2.6: continue
			var wet:float = land.depth_at(x,z)
			var family := Land.environment_kind(i,z)
			for k in range(5):
				var q := _at(x+r.randf_range(-1.35,1.35),z+r.randf_range(-1.3,1.3))
				if absf(q.y-p.y)>1.4:continue
				var scale := r.randf_range(.075,.325)
				var rock:int = (j+i+k)%4
				if k%2 or family in [0,2,3]:
					_batch("rock%d"%rock,q,r.randf()*TAU,Vector3(scale,scale*r.randf_range(.4,1.03),scale*r.randf_range(.61,1.28)),"细" if k>=3 else "岸")
				elif wet<.51 and family!=2:
					var key := "reeds" if family==4 else "leaf%d"%((j+k)%3)
					var size := r.randf_range(.63,1.42)
					_batch(key,q,r.randf()*TAU,Vector3.ONE*size)
			if family in [1,4] and j%3==0: _batch("lotus",p,r.randf()*TAU,Vector3.ONE*r.randf_range(.76,1.25),"细")
	for j in range(28):
		var p := _at(4.45+1.25*sin(j*.83),-51.1+j*.24)
		_batch("leaf%d"%(j%3),p,j*.61,Vector3.ONE*(.61+.21*cos(j*4.)))
		if j%7==0: _batch("lotus",p+Vector3(.17,0,.09),j*.41,Vector3.ONE*.86)
	for j in range(50):
		var x := r.randf_range(-6.6,6.4)
		var z := r.randf_range(-28.,-12.)
		var q:=_at(x,z)
		if q.distance_to(basket_floor)<1.62: continue
		if land.depth_at(x,z)>.06 and j%2==1:
			_batch("leaf%d"%(j%3),q,j*.7,Vector3.ONE*r.randf_range(.45,.88),"细")
		else: _batch("rock%d"%(j%4),q,j,Vector3.ONE*r.randf_range(.09,.33))
	# 砾脊两缘沿冲淤曲线铺下扁石，石面低于水线，轻量档仍可辨出浅濑。
	for side in [-1.,1.]:
		for j in range(22):
			var x:=7.8+.407*j+.119*sin(j*1.67)
			var z:float=.054*x+.23*sin(x*.54)+side*(1.94+.29*cos(j*2.32))
			var size:=r.randf_range(.12,.30)
			_batch("rock%d"%(j%4),_at(x,z),.44*sin(j*1.62),Vector3(size,.074,size*.62))

func _court_objects() -> void:
	for xz in [Vector2(-6.96,-4.2),Vector2(-6.74,6.5),Vector2(-5.18,-20.73),Vector2(17.7,-75.8),Vector2(27.28,-57.4)]:
		var p := _at(xz.x,xz.y)
		var piece:=prop("spool" if xz.y< -10. else "jar",p,1.8,.91)
		_hit_from(piece)
		land.obstacle(p+.32*Vector3.UP,Vector3(.32,.32,.32))
	for j in range(3):
		var pos:Vector3 = land.huts[4].p+Vector3(2.58,.716,-2.13)+Vector3(j*.108-.11,0,0)
		_batch("rock2",pos,j*.94,Vector3(.139,.128,.097))

func refresh(stage:int,instant:bool=false,packed:bool=false) -> void:
	if stage==last_stage and was_packed==packed and not instant:return
	cancel_animation()
	var sunk := stage==1 or stage==2
	var goal := basket_floor if sunk else basket_rack
	var cover := land.huts[0].p as Vector3
	cover+=Vector3(0,.849,-1.26)
	var lid_goal := cover if stage<=4 else cover+Vector3(-1.08,-.826,.09)
	if instant or last_stage<0 or not base.is_inside_tree():
		trap.position=goal
		lid.position=lid_goal
	else:
		if trap.position.distance_to(goal)>.01:
			var motion := base.create_tween()
			clips.append(motion)
			motion.tween_property(trap,"position",goal,.62).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		if lid.position.distance_to(lid_goal)>.01:
			var open := base.create_tween()
			clips.append(open)
			open.tween_property(lid,"position",cover+Vector3.UP*.56,.29).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			open.tween_property(lid,"position",lid_goal,.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tether.visible=sunk
	cord_node.visible=not sunk
	caged.visible=stage==2
	dish.visible=stage==6
	hot.visible=stage==5 and not packed
	table_lamp.visible=stage==6
	lamp_glow.light_energy=1.95 if stage==6 else 0.
	fire_glow.light_energy=2.19 if stage==4 else .79
	last_stage=stage
	was_packed=packed

func animate(clock:float,stage:int) -> void:
	var active:bool = (stage==4 or (stage==5 and not was_packed) or stage==6)
	for j in range(vapor_puffs.size()):
		var puff:MeshInstance3D=vapor_puffs[j][0]
		puff.visible=active and (not tiny or j<3)
		if not puff.visible: continue
		var t:=fposmod(clock*.51+j*.134,1.)
		var p:Vector3 = TABLE+Vector3.UP*1.01 if stage==6 else vapor_puffs[j][1]
		puff.position=p+Vector3(.17*cos(j*3.+t*4.)+.28*t,1.21*t,.13*sin(j*2.45+t*4.3))
		puff.scale=Vector3.ONE*maxf(.008,sin(t*PI)*(.44+.67*t))*(1.0 if stage==4 else .63)
		puff.rotation.y=j*.98+clock*.22
	if stage==4: fire_glow.light_energy=2.15+.11*sin(clock*10.5)
