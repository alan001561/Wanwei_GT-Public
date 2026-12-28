extends RefCounted
## 本区的实例和工艺状态。外部宿主只拥有模块节点；不注册全局材质参数。
const A=preload("24_atlas.gd")
const P=preload("24_places.gd")
const Surf=preload("24_surface.gd")
const Traces=preload("24_traces.gd")
const LIB=preload("24_workshop.res")
const DYE=preload("24_pigment.gdshader")
const WATER=preload("24_river.gdshader")
var hub:Node3D
var removable:Node3D
var interactive:Node3D
var mats:Dictionary={}
var models:Dictionary={}
var installed:Dictionary={}
var gate_nodes:Dictionary={}
var light_nodes:Array[OmniLight3D]=[]
var rooms:Dictionary={}
var objects:Dictionary={}
var notices:Dictionary={}
var sheaves:Dictionary={}
var windflags:Array=[]
var particles:Array=[]
var phase:float=0
var hush:=false
var dusk:=0.0
var focus:=A.START
var rotor:MeshInstance3D
var wheel:MeshInstance3D
var powder:MeshInstance3D
var lid:MeshInstance3D
var meal:MeshInstance3D
var coals:MeshInstance3D
var supper:MeshInstance3D
var fresh:MeshInstance3D
var fireflies:OmniLight3D
var flour_signal:MeshInstance3D
var steam_signal:MeshInstance3D
var hearth:OmniLight3D
var welcome:OmniLight3D
var smoke:Array=[]
var pulse_root:Node3D
var pulse_time:=1.0
var pulse_count:=0

func branch(parent:Node3D,label:String) -> Node3D:
	var child:=Node3D.new()
	child.name=label
	parent.add_child(child)
	return child

func init(host:Node3D) -> void:
	hub=host
	removable=branch(host,"24_可拆饰物")
	interactive=branch(host,"24_风磨人家")
	for j in LIB.get_item_list():
		models[LIB.get_item_name(j).trim_prefix("24_")]=LIB.get_item_mesh(j)
	for kind in {"slate":12,"rock":13,"wood":14,"object":-1,"mantle":3,"gilt":2,"lumen":8,"cloth":5}:
		var mat:=ShaderMaterial.new()
		mat.shader=DYE
		mat.resource_name="deep_slate_01" if kind=="slate" else "24_"+kind
		mat.set_shader_parameter("surface",{"slate":12,"rock":13,"wood":14,"object":-1,"mantle":3,"gilt":2,"lumen":8,"cloth":5}[kind])
		mats[kind]=mat
	for kind in ["river","pour"]:
		var mat:=ShaderMaterial.new()
		mat.shader=WATER
		mat.resource_name="24_"+kind
		mat.set_shader_parameter("pour",kind=="pour")
		mats[kind]=mat

func item(parent:Node3D,model:String,p:Vector3,rot:=Basis.IDENTITY,solid:=false,range_end:=160.0) -> MeshInstance3D:
	var mesh:=MeshInstance3D.new()
	mesh.name="24_"+model
	mesh.mesh=models[model]
	mesh.material_override=mats.object
	mesh.transform=Transform3D(rot,p)
	mesh.visibility_range_end=range_end
	mesh.visibility_range_end_margin=range_end*.11
	mesh.extra_cull_margin=.75
	installed[model]=int(installed.get(model,0))+1
	parent.add_child(mesh)
	if solid:
		# 照原件面片生成碰撞，四角柱与屋檐都保留，室内无包围盒封门。
		Surf.collide(mesh,"24_原件碰撞",mesh.mesh.get_faces(),2)
	return mesh

func lamp(parent:Node3D,p:Vector3,r:float,power:float) -> OmniLight3D:
	var l:=OmniLight3D.new()
	l.name="24_炉灯"
	l.position=p
	l.light_color=Color("#ffba70")
	l.light_energy=power
	l.set_meta("nominal",power)
	l.omni_range=r
	l.omni_attenuation=1.32
	l.distance_fade_enabled=true
	l.distance_fade_begin=25
	l.distance_fade_length=15
	l.shadow_enabled=false
	parent.add_child(l)
	light_nodes.append(l)
	return l

static func facing(d:Vector3) -> Basis:
	return Basis(Vector3.UP,atan2(-d.z,d.x))

func flag(p:Vector3,d:Vector3) -> Node3D:
	var node:=item(interactive,"standard",p,facing(d),true,170.0)
	windflags.append([p,d,node])
	return node

func waypoint_gates() -> void:
	for id in A.GATES:
		var pos:=A.end_of_trip(id)
		var gate:=branch(interactive,"24_止步_"+id)
		gate.position=pos
		gate.basis=Basis.looking_at(A.GATES[id][1],Vector3.UP)
		var curtain:=item(gate,"hurdle",Vector3.ZERO,Basis.IDENTITY,false,145.0)
		var body:=Surf.collide(curtain,"24_界帘碰撞",curtain.mesh.get_faces(),4)
		gate_nodes[id]=[gate,body]
		for signum in [-1,1]:
			var light:=item(gate,"beacon",Vector3(4.4*signum,0,2.84),Basis(Vector3.UP,PI if signum>0 else 0.0))
			light.set_meta("guide",id)
		lamp(gate,Vector3(0,2.9,1.82),7.1,2.2)

func open(id:String,enabled:bool) -> void:
	if not gate_nodes.has(id): return
	gate_nodes[id][0].visible=not enabled
	gate_nodes[id][1].collision_layer=0 if enabled else 4

func homes() -> void:
	for id in P.ROOMS:
		var data:Array=P.ROOMS[id]
		var hall:=item(interactive,data[0],A.at(id),P.room_basis(id),true,337.0)
		hall.name="24_屋_"+id
		rooms[id]=hall
		lamp(hall,Vector3(0,2.91,0),8.5,1.26)
	# 相邻两道门梁各留一盏报信灯，出粉点亮南门，揭笼点亮北门。
	flour_signal=item(rooms.mill,"lantern",Vector3(1.62,4.18-1.52*.83,3.5),Basis.IDENTITY.scaled(Vector3.ONE*.83),false,86.)
	steam_signal=item(rooms.steam,"lantern",Vector3(-1.62,4.18-1.52*.83,-3.5),Basis.IDENTITY.scaled(Vector3.ONE*.83),false,86.)
	for key:String in P.STOPS:
		var desc:Array=P.STOPS[key]
		var where:=P.point(key)
		var basis:=P.room_basis(desc[0])
		var food:=P.kind(key)=="harvest"
		var node:=item(interactive,desc[2],where,basis,not food,120.0)
		node.name="24_实物_"+key
		objects[key]=node
		if food:
			sheaves[key]=node
			for j in 3:
				var dir:=Vector3(cos(j*2.4),0,sin(j*2.4))
				item(removable,"sprout",where+dir*.51,Basis(Vector3.UP,1.2*j).scaled(Vector3.ONE*.84),false,52.0)
		elif P.kind(key)=="memory":
			notices[key]=Traces.mount(node,key,mats)
			if key=="glow":
				fireflies=lamp(notices[key],Vector3(.48,1.24,0),4.3,1.62)
				fireflies.light_color=Color("#e4fa86")
	var grind:MeshInstance3D=objects.mill
	rotor=item(grind,"runner",Vector3(0,.882,0))
	item(grind,"hopper",Vector3.ZERO,Basis.IDENTITY,true)
	powder=item(grind,"meal",Vector3(0,.141,1.127))
	meal=item(grind,"meal",Vector3(0,1.95,0),Basis.IDENTITY.scaled(Vector3(1.41,1.25,1.41)))
	var bed:=A.at("mill")+P.WHEEL-Vector3.UP*5.0
	item(interactive,"yoke",bed,Basis.IDENTITY,true,328)
	wheel=item(interactive,"wheel",bed+Vector3.UP*5.0,Basis.IDENTITY,false,362)
	# 转子单独按实际木斗轮廓碰撞，不以填实的大圆盘挡住轮间空隙。
	var spokes:=AnimatableBody3D.new()
	spokes.name="24_转轮轮廓"
	spokes.sync_to_physics=false
	spokes.collision_layer=2
	spokes.collision_mask=0
	var hub_shape:=CollisionShape3D.new()
	var hull:=ConcavePolygonShape3D.new()
	hull.set_faces(wheel.mesh.get_faces())
	hull.backface_collision=true
	hub_shape.shape=hull
	spokes.add_child(hub_shape)
	wheel.add_child(spokes)
	var stove:MeshInstance3D=objects.steam
	lid=item(stove,"lid",Vector3.UP*1.46)
	coals=item(stove,"embers",Vector3.ZERO)
	hearth=lamp(stove,Vector3(0,.68,.965),3.7,1.87)
	fresh=item(stove,"banquet",Vector3(0,1.365,0),Basis.IDENTITY.scaled(Vector3.ONE*.864))
	supper=item(objects.bench,"banquet",Vector3(0,.841,0))
	supper.mesh=Traces.single_bun(supper.mesh)
	welcome=lamp(objects.bench,Vector3(-.91,1.48,0),4.6,1.39)
	for i in 2:
		item(interactive,"beacon",A.START+Vector3(-3.85 if i==0 else 3.85,0,8.4),
			Basis(Vector3.UP,float(i)*PI),true)
	# 流动的水沿进水槽跌入轮斗，再从轮座下的格栅引出。
	var sheet:=Surf.new()
	for t in 13:
		var a:=float(t)/13.0
		var b:=float(t+1)/13.0
		var la:=Vector3(-3.52-.61*a,8.28-7.97*a*a,0)
		var lb:=Vector3(-3.52-.61*b,8.28-7.97*b*b,0)
		var za:=Vector3.BACK*(.47-.12*a)
		var zb:=Vector3.BACK*(.47-.12*b)
		sheet.quad(bed+la+za,bed+la-za,bed+lb-zb,bed+lb+zb,Color.WHITE)
	sheet.quad(bed+Vector3(-6.91,8.45,-.426),bed+Vector3(-6.91,8.45,.426),
		bed+Vector3(-3.52,8.28,.47),bed+Vector3(-3.52,8.28,-.47),Color.WHITE,true)
	sheet.mount(interactive,"24_落斗泉",mats.pour,0,293.0)
	var grate:=Surf.new()
	for j in 8:
		var x:float=-4.81+j*.185
		grate.quad(bed+Vector3(x,.017,-.73),bed+Vector3(x,.017,.73),bed+Vector3(x+.1,.017,.73),bed+Vector3(x+.1,.017,-.73),Color("#2c302d"),true)
	grate.mount(interactive,"24_排水篦",mats.wood,0,78.0)
	# 轻烟与抖落的孢丝统一在场景时钟上演算，无 GPU 粒子依赖。
	for i in 11:
		var steam:=item(stove,"filament",Vector3.UP*1.64,Basis.IDENTITY,false,42.0)
		steam.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		smoke.append(steam)
	pulse_root=branch(removable,"24_扬穗")
	pulse_root.position=A.START+Vector3.UP*.87
	pulse_root.visible=false
	for i in 13:
		var speck:=item(pulse_root,"filament",Vector3.ZERO,Basis.IDENTITY,false,46.0)
		speck.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		particles.append(speck)

func puff(p:Vector3) -> void:
	pulse_root.position=p+Vector3.UP*.87
	pulse_time=0.0
	pulse_count+=1
	pulse_root.visible=true

func update_focus(p:Vector3) -> void:
	focus=p
	for key in mats:
		if key not in ["river","pour"]:
			mats[key].set_shader_parameter("observer",hub.to_global(p+Vector3.UP*1.33))

func low(value:bool) -> void:
	hush=value
	for key in mats:
		if key not in ["river","pour"]:
			mats[key].set_shader_parameter("simple",hush)
	for l in light_nodes:
		l.distance_fade_begin=13.0 if hush else 25.0

func night(amount:float) -> void:
	dusk=clampf(amount,0,1)
	for k in mats:
		mats[k].set_shader_parameter("night",dusk)
	for l in light_nodes:
		l.light_energy=l.get_meta("nominal")*(.51+.93*dusk)

func sync(pantry,dt:float) -> void:
	phase=pantry.clock
	var current:float=pantry.wind()
	mats.object.set_shader_parameter("gust",current)
	mats.river.set_shader_parameter("gust",current)
	mats.pour.set_shader_parameter("gust",current)
	wheel.rotation.z=pantry.wheel
	rotor.rotation.y=-pantry.turn
	for k in sheaves:
		sheaves[k].visible=not pantry.picked.has(k)
	for k in notices:
		notices[k].visible=pantry.read.has(k)
	# 接粉碗底高 .075，空磨和刚投穗时没有粉。粉丘随实磨角上升，未用完的整碗保留。
	var fraction:float=1.0 if pantry.flour>0 else pantry.turn/pantry.GRIND
	powder.visible=fraction>0.
	powder.position.y=.077+.152*fraction
	powder.scale=Vector3(.75+.25*fraction,.12+.88*fraction,.75+.25*fraction)
	meal.visible=pantry.grinding
	meal.position.y=2.11-.18*pantry.turn/pantry.GRIND
	supper.visible=pantry.served
	flour_signal.visible=pantry.flour>0
	steam_signal.visible=pantry.buns>=2
	fresh.visible=not pantry.steaming and pantry.buns>=2
	welcome.visible=pantry.served
	coals.visible=pantry.steaming or pantry.cooked>0
	hearth.visible=coals.visible
	var opening:float=0 if pantry.steaming or pantry.cooked==0 else 1
	lid.position=Vector3(-opening*.57,1.46+opening*.34+(.014*sin(27.0*phase) if pantry.steaming else 0.0),0)
	lid.rotation.z=opening*.45
	for i in smoke.size():
		var active:bool=pantry.steaming and (not hush or i%3==0)
		var part:MeshInstance3D=smoke[i]
		part.visible=active
		if active:
			var t:=fposmod(phase*.84+i*.38,1.)
			part.position=Vector3(.44*cos(i*2.4)+t*.31,1.43+1.04*t,.44*sin(i*2.4))
			part.scale=Vector3.ONE*(.1+.86*sin(PI*t))
			part.rotation.z=t*3
	if pulse_time<.34:
		pulse_time+=dt
		var t:=clampf(pulse_time/.34,0,1)
		for i in particles.size():
			var part:MeshInstance3D=particles[i]
			part.position=Vector3(cos(i*2.393)*.47*t+.56*t,1.52*t-1.19*t*t+.23*sin(i*2.4)*t,sin(i*2.393)*.54*t)
			part.scale=Vector3.ONE*maxf(.01,sin(PI*sqrt(t)))
			part.rotation.z=i*.52+t*2.2
		pulse_root.visible=t<1.0
