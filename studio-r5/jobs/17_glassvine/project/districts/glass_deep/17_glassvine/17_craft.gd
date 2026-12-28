extends RefCounted

var presses:Array=[]
var jars:Array=[]
var cups:Array=[]
var banners:Node3D
var toast_material:ShaderMaterial
var streams:Array=[]
var spill:Node3D
var petals:Array=[]
var last_served:=-1
var tint_id:=-1

func _socket(parent:Node3D,id:String,p:Vector3) -> Node3D:
	var socket:=Node3D.new()
	socket.name="17_"+id
	parent.add_child(socket)
	socket.position=p
	return socket

func install(parent:Node3D,entries:Array,draw:Callable) -> void:
	for row in entries:
		var role:String=row[1]
		var pos:=Vector3(row[2][0],row[2][1],row[2][2])
		if role not in ["press","vat","serve"]:continue
		var socket:=_socket(parent,row[0],pos)
		if role=="press":
			draw.call(socket,"press",Vector3.ZERO)
			var piston=draw.call(socket,"piston",Vector3.UP*1.62)
			var grapes=draw.call(socket,"must",Vector3.ZERO)
			var stream=draw.call(socket,"pour",Vector3(0,.493,1.024))
			var juice=draw.call(socket,"bowl_juice",Vector3.ZERO)
			var stain=draw.call(socket,"stain",Vector3(.178,0,1.223))
			presses.append({"piston":piston,"grapes":grapes,"stream":stream,"juice":juice,"stain":stain})
		elif role=="vat":
			draw.call(socket,"vat",Vector3.ZERO)
			var lid=draw.call(socket,"mud",Vector3.UP*1.461)
			var bubbles=draw.call(socket,"foam",Vector3.UP*1.62)
			jars.append({"lid":lid,"bubbles":bubbles})
		else:
			draw.call(socket,"feast",Vector3.ZERO)
			for j in 5:
				var cup=draw.call(socket,"sip_"+str(j),Vector3.ZERO)
				cup.material_override=cup.material_override.duplicate()
				cups.append(cup)
			banners=draw.call(socket,"toast",Vector3.ZERO)
			toast_material=banners.material_override.duplicate()
			banners.material_override=toast_material
			spill=draw.call(socket,"pour",Vector3(0,1.189,.139))
			for j in 9:
				var fleck=draw.call(socket,"thread",Vector3.ZERO)
				petals.append(fleck)

func update(recipe,time:float) -> void:
	var s:Dictionary=recipe.s
	var ratio:float=recipe.progress()
	for i in presses.size():
		var p:Dictionary=presses[i]
		var active:bool=s.stage=="pressing" and s.press==i
		var stroke:=smoothstep(.06,.53,ratio)*(1.-smoothstep(.64,.975,ratio)) if active else 0.
		p.piston.position.y=1.604-.734*stroke+.014*sin(PI*ratio*12.)*stroke
		p.piston.rotation.y=stroke*TAU*1.27
		p.grapes.visible=active and ratio<.655
		p.grapes.scale.y=1.-.355*stroke
		p.grapes.position.z=(1.-smoothstep(0,.16,ratio))*.33 if active else 0.
		p.stream.visible=active and ratio>.388 and ratio<.922
		p.stream.scale.x=.28+.88*stroke
		p.stream.scale.z=p.stream.scale.x
		p.juice.visible=(active and ratio>.408) or (s.stage=="juice" and s.press==i)
		p.juice.position.y=-.164*(1.-smoothstep(.385,.91,ratio)) if active else 0.
		p.stain.visible=s.press_marks[i] or (active and ratio>.513)
	for j in jars.size():
		var vat:Dictionary=jars[j]
		var used:bool=s.vat==j
		var sealing:bool=used and s.stage=="sealing"
		vat.lid.visible=used and s.stage in ["sealing","rest","ready"]
		vat.lid.position.y=1.47+(.636*(1.-smoothstep(.045,.631,ratio)) if sealing else 0.)
		var widen:=smoothstep(.53,.996,ratio) if sealing else 1.
		vat.lid.rotation.y=(1.-widen)*1.92
		vat.lid.rotation.z=(1.-widen)*.155
		vat.lid.scale=Vector3(.69+.31*widen,1.4-.4*widen,.69+.31*widen)
		vat.bubbles.visible=used and s.stage in ["rest","ready"]
		vat.bubbles.position.y=1.618+.079*sin(time*3.6+j)
		vat.bubbles.rotation.y=time*.575
		vat.bubbles.scale=Vector3.ONE*(.65+.35*ratio)
	banners.visible=s.served>0 or s.dye!=0
	if tint_id!=s.dye:
		tint_id=s.dye
		toast_material.set_shader_parameter("dye",[Color.WHITE,Color("f6697a"),Color("72c3ad"),Color("ffbf5d")][s.dye])
	if last_served!=s.served:
		last_served=s.served
		for j in 5:
			var full:bool=j<s.cups.size()
			cups[j].visible=full
			if full:
				var dye:Color=[Color("dda461"),Color("ff9e7a"),Color("c698ff")][floori(float(s.cups[j])/8.)]
				if s.cups[j]%2:dye=Color("ffbd57")
				cups[j].material_override.set_shader_parameter("dye",dye)
	spill.visible=s.stage=="serving" and ratio>.127 and ratio<.925
	var x:float=mini(4,s.cups.size())*.584-1.168
	spill.position.x=x
	for j in petals.size():
		var a:=TAU*j/petals.size()
		var phase:float=(ratio-.719)*4.7
		petals[j].visible=s.stage=="serving" and phase>0 and phase<1
		if petals[j].visible:
			petals[j].position=Vector3(x+.365*phase*cos(a),1.03+.431*phase*(1.-phase)+phase*.17,.20+.369*phase*sin(a))
			petals[j].scale=Vector3(.57,.061*(1.-phase),.57)
			petals[j].rotation.z=sin(a)*phase

func sync_visuals() -> void:
	last_served=-1
	tint_id=-1
