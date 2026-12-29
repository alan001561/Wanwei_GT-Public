extends RefCounted

const M=preload("32_mesh.gd")
const B=preload("32_boatwright.gd")
const C=preload("../core/32_chart.gd")
const K=preload("../core/32_keel.gd")
var state
var root: Node3D
var mat: Material
var water: ShaderMaterial
var ship: Node3D
var changes: Node3D
var strings: Node3D
var suspended
var socket: Marker3D
var timber: MeshInstance3D
var low := false
var last_design := ""
var last_cord := ""
var last_depot := ""
var drop := 0.
var work_time := 0.
var pulse := 0.
var glints := []
var effect: Node3D
var spray: Node3D
var mist: Node3D

func build(site: Node3D,material: Material,surface: ShaderMaterial,j,gantry) -> void:
	root=site
	mat=material
	water=surface
	state=j
	suspended=gantry
	ship=group("行舟")
	changes=group("坞中留记")
	strings=group("系船索")
	socket=Marker3D.new()
	socket.name="32_舟上承接"
	ship.add_child(socket)
	effect=group("短促铜屑")
	spray=group("桨花")
	mist=group("席烟")
	make_fx()
	refresh()
	update(0.)

func group(tag: String) -> Node3D:
	var n:=Node3D.new()
	n.name="32_"+tag
	root.add_child(n)
	return n

func release(parent: Node3D) -> void:
	for node in parent.get_children():
		if node!=socket:
			node.free()

func refresh() -> void:
	var e: Dictionary=state.entry()
	var boat=state.boat
	var key:=str([state.index,e.stage,e.joint,e.lacquer,e.pattern,e.stored,boat.cargo,boat.fittings,boat.health<100,low])
	if key!=last_design:
		last_design=key
		release(ship)
		if e.stage>=3 and not e.stored:
			B.outfit(ship,mat,e,boat,low)
			var hull: MeshInstance3D=ship.get_node("32_舷壳")
			var body:=StaticBody3D.new()
			body.name="32_艇身接触"
			body.collision_layer=4
			body.collision_mask=0
			var shape:=CollisionShape3D.new()
			shape.name="32_真舷"
			shape.shape=hull.mesh.create_convex_shape(true,false)
			body.add_child(shape)
			ship.add_child(body)
		ship.visible=e.stage>=3 and not e.stored
		socket.position=Vector3(0,.37,0)
	var cord_key:=str([boat.moored,e.stage,state.index,e.stored,boat.cargo])
	if cord_key!=last_cord:
		last_cord=cord_key
		release(strings)
		if boat.moored>=0 and e.stage>=3 and not e.stored:
			cables()
	var depot_key:=str([state.revision,low])
	if depot_key!=last_depot:
		last_depot=depot_key
		release(changes)
		keep_changes()

func cables() -> void:
	var boat=state.boat
	var e: Dictionary=state.entry()
	var k:=1. if boat.moored==0 else -1.
	var z:=C.SOUTH if boat.moored==0 else C.NORTH
	var m=M.new()
	for sign_x in [-1.,1.]:
		var q:=Vector3(3.68*sign_x,.61,z+k*.84)
		var p:=Vector3(0,C.WATER+B.rise(1.,state.index)+.08-float(K.TYPES[state.index][4])*boat.load_ratio(),boat.pos.y+k*(float(K.TYPES[state.index][1])*.5+.13))
		if e.stage<5:
			for h in [-1.58,1.58]:
				var a:=Vector3(sign_x*K.outline(h*.28,state.index),1.78,boat.pos.y+h)
				m.line_sag(a,Vector3(sign_x*5.,5.91,z-k*4.1),.079,.039,M.SILK)
		else:
			m.line_sag(p,q,.176,.032,M.TUNG)
	m.place(strings,"系舟",mat,false)

func keep_changes() -> void:
	var e: Dictionary=state.entry()
	for i in 3:
		var record: Dictionary=state.fleet[i]
		if record.stored:
			var stored:=Node3D.new()
			stored.name="32_归架_%d"%i
			changes.add_child(stored)
			stored.position=suspended.lifts[i]
			var k=K.new()
			k.unpack(record.boat)
			B.outfit(stored,mat,record,k,low)
			stored.get_node("32_升降桅").scale.y=.39
	if e.stage in [1,2]:
		var wood=M.new()
		var base:=Vector3(-21.,.98,-9.31) if e.stage==1 else Vector3(-2.35,.2,-16.39)
		for s in [-1.,1.]:
			var a:=base+Vector3(s*.39,.126,0.)
			if e.stage==1:
				wood.beam(a-Vector3.RIGHT*1.13,a+Vector3.RIGHT*1.13,.149,.21,B.TIMBERS[state.index])
			else:
				var strake:=PackedVector3Array()
				for j in 17:
					var t:=j/8.-1.
					strake.append(a+Vector3(s*K.outline(t,state.index)*.4,.37*t*t,t*2.18))
				wood.cord(strake,.14,B.TIMBERS[state.index],M.WOOD,8)
		wood.place(changes,"待装舷材",mat)
	if state.delivery>state.consumed:
		var count:=mini(5,state.delivery-state.consumed)
		B.cargo(Vector3(2.93,.025,-16.2),count).place(changes,"岸上香木",mat)
	if state.meals>0:
		var table=M.new()
		var p:=Vector3(12.,1.067,19.56)
		table.lathe(p,[[.004,.158],[.036,.25],[.149,.21],[.202,.04]],Color("ce7837"),M.LACQUER,13,true,1.38)
		for j in 7:
			var a:=j*2.26
			var u:=p+Vector3(.168*cos(a),.141,.14*sin(a))
			table.pipe(u,u+Vector3(.08*cos(a),.029,.08*sin(a)),.025,M.MOSS,M.LEAF,6,.014)
		for x in [-2.,-1.,1.,2.]:
			var u:=p+Vector3(.994*x,.0,0)
			table.lathe(u,[[0.,.184],[.044,.19],[.12,.083],[.139,.008]],M.SILK,M.CLAY,10)
		for j in 2:
			table.pipe(p+Vector3(-.258,-.122,-.55-.038*j),p+Vector3(.24,-.122,-.56-.038*j),.015,M.RED,M.LACQUER,7)
		table.place(changes,"一饭相邀",mat)
	mist.visible=state.meals>0

func make_fx() -> void:
	var flake=M.new()
	flake.lathe(Vector3.ZERO,[[-.022,.004],[.001,.025],[.052,.002]],M.GILT,M.LAMP,5)
	var fleck_mesh=flake.as_mesh(mat,"32_铜屑")
	for i in 11:
		var f:=MeshInstance3D.new()
		f.name="32_碎光_%02d"%i
		f.mesh=fleck_mesh
		f.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		effect.add_child(f)
		glints.append(f)
	effect.visible=false
	var f=M.new()
	for s in [-1.,1.]:
		for j in 4:
			var pts:=PackedVector3Array()
			for i in 9:
				var t:=i/8.
				pts.append(Vector3(s*(1.+j*.069+.71*t),.016+.08*sin(t*PI),-1.36+2.74*t+.38*j))
			f.cord(pts,.018,M.SILK,M.FOAM,4)
	f.place(spray,"白浪",mat,false)
	for i in 3:
		var puff=M.new()
		var pts:=PackedVector3Array()
		for j in 15:
			var t:=j/14.
			pts.append(Vector3(.065*sin(t*TAU),t*.48,.052*cos(t*TAU)))
		puff.cord(pts,.007,M.SILK,M.FOAM,4)
		var n=puff.place(mist,"热气_%d"%i,mat,false)
		n.position=Vector3(11.89+i*.097,1.27,19.56)

func action(cue: String,where: Vector3) -> void:
	if cue=="launch":
		drop=1.
	if cue in ["launch","confirm","joint","brush","meal","wood","impact","rope"]:
		pulse=.33
		effect.position=where+Vector3.UP*.85
		effect.visible=true

func update(dt: float) -> void:
	work_time+=dt
	var k=state.boat
	var e: Dictionary=state.entry()
	var on_rack: bool=e.stage<5
	var sink: float=K.TYPES[k.kind][4]*k.load_ratio()
	var surge:=sin(work_time*1.68)*.018 if not on_rack else 0.
	var height: float=lerpf(C.WATER-sink+surge,1.12,1. if on_rack else drop*drop)
	ship.position=Vector3(k.pos.x,height,k.pos.y)
	ship.rotation=Vector3(surge*.33,-k.yaw,k.roll+surge*.47)
	strings.visible=drop<=0.
	if ship.has_node("32_升降桅"):
		ship.get_node("32_升降桅").scale.y=1.-.61*k.fold
	drop=move_toward(drop,0.,dt*1.31)
	water.set_shader_parameter("vessel",k.pos)
	water.set_shader_parameter("forward_axis",k.up_channel())
	water.set_shader_parameter("speed",k.wake)
	water.set_shader_parameter("mooring",drop)
	spray.visible=k.wake>.08 and not low
	if spray.visible:
		spray.position=Vector3(k.pos.x,C.WATER+.031,k.pos.y)
		spray.rotation.y=-k.yaw
		spray.scale=Vector3(K.outline(.0,k.kind)+.04,.83+.18*sin(work_time*7.),.66+k.wake)
	if pulse>0.:
		pulse=maxf(0.,pulse-dt)
		var t:=1.-pulse/.33
		for i in glints.size():
			var a:=i*2.27
			var r:=t*(.33+i*.026)
			glints[i].position=Vector3(cos(a)*r,t*(1.26+.28*i/11.)-1.32*t*t,sin(a)*r)
			glints[i].scale=Vector3.ONE*maxf(.005,1.-.98*t)
			glints[i].rotation.z=a+t*5.
		effect.visible=pulse>0. and not low
	if mist.visible:
		for i in mist.get_child_count():
			var n:=mist.get_child(i)
			n.rotation.y=work_time*1.84+i*2.47
			n.scale.y=.81+sin(work_time*1.6+i)*.29
	suspended.wheel.rotation.z=fmod(work_time*.033,TAU)
