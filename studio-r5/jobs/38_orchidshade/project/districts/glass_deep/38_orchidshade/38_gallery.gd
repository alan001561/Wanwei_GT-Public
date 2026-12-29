extends RefCounted

const Land=preload("38_land.gd")
const Harvest=preload("38_harvest.gd")
const Valley=preload("38_valley.gd")
const Rills=preload("38_rills.gd")
const Rock=preload("38_rock.gd")
const UP:=Vector3.UP
var f
var land
var hall:Node3D
var local_detail:Node3D
var trees:=[]
var channels:=[]
var letters:=[]
var work:=[]
var changes:={}
var specimens:={}
var bud_sites:=[]
var visiting:=[]
var lights:=[]
var lamps:=[]
var moving:=[]
var pages:={}
var current:={}
var detail:=false
var season:=-1
var pos:=Vector3.ZERO
var elapsed:=0.
var weather:=0.
var wind:=.44
var _r:=RandomNumberGenerator.new()
var _around:=Vector3.INF
var _cut_start:=-2.
var _shake_start:=-2.
var _blade_origin:=Vector3.ZERO
var _blade_edge:=Vector3.ZERO
var honey:ShaderMaterial
var cure_level:=-1.

func _node(parent:Node,name:String) -> Node3D:
	var obj:=Node3D.new()
	obj.name="38_"+name
	parent.add_child(obj)
	return obj

func build(parent:Node3D,ground,library):
	land=ground
	f=library
	_r.seed=380116
	hall=_node(parent,"花谷")
	local_detail=_node(hall,"花影草木")
	_cloud_vault()
	_gardens()
	_crafts()
	_banks()
	_terraces()
	_pages()
	Valley.new().dress(self)
	Rock.new().wrap(land)
	for item in Harvest.NOTES.size():
		var at:Vector3=Harvest.NOTES[item][1]
		var kind:String=["hamper","scale","hamper","herbs","letter","jar","hamper","plate","letter","jar","hamper","table"][item]
		var a:=at
		if item==8:
			a.z-=.83
		if item==7:
			var t:=_prop("table",at,0.)
			a+=UP*.84
			land._obstacle(t.position,Vector2(.96,.568),.87,"雁席")
			changes.book=_prop("letter",Land.RETURN_BOOK,-1.51,1.28)
			changes.book.name="38_归雁案上果笺"
		if item==11:
			land._obstacle(at,Vector2(.96,.566),.86,"合席")
		if kind=="letter":
			a.y=_paper_base(a)
		var prop:=_prop(kind,a,.07*sin(item*3.))
		if kind in ["jar","hamper","scale"]:
			land._obstacle(a,Vector2(.34,.34),.73,"拾遗",true)
		if kind=="letter":
			letters.append(prop)
		else:
			var slip:=a+Vector3(.18,.0,.52)
			if item in [7,11]:
				slip=at+Vector3(.571,.841,-.173)
			else:
				slip.y=_paper_base(slip)
			letters.append(_prop("letter",slip,.27))
	f.make_geo(land.surfaces,parent)
	land.surfaces.clear()
	# 第一件交互的蜂蝶各有不同的访花轨迹和相位。
	for j in 10:
		var node=f.make(("bee" if j%3==0 else "wing")+"_0",hall,Vector3.ZERO,0.,.88+float(j%3)*.12)
		visiting.append(node)

func _paper_base(p:Vector3) -> float:
	# 纸页很薄，须贴在铺面上层。不能直接取几厘米以下的行走碰撞。
	var ground:float=land.at(p)
	var a:=p+UP*.14
	var b:=p-UP*.12
	for key in ["loam","flagstone","gneiss","cedar","step"]:
		if not land.surfaces.has(key):continue
		var v:PackedVector3Array=land.surfaces[key][0]
		for j in range(0,v.size(),3):
			var hit=Geometry3D.segment_intersects_triangle(a,b,v[j],v[j+1],v[j+2])
			if hit!=null:
				ground=maxf(ground,hit.y)
	return ground+.001

func _prop(key:String,p:Vector3,rot:float=0.,scale:float=1.) -> MeshInstance3D:
	var obj=f.make(key+"_0",hall,p,rot,scale)
	work.append([obj,key])
	return obj

func _lamp(p:Vector3,e:float,d:float):
	var l:=OmniLight3D.new()
	l.name="38_杏灯"
	l.position=p
	l.light_color=Color(1.,.57,.28)
	l.light_energy=e
	l.omni_range=d
	l.omni_attenuation=1.58
	l.shadow_enabled=false
	hall.add_child(l,true)
	lights.append([l,e])

func _crafts():
	for k in 4:
		var at:Vector3=Land.SHOP[k]
		var yaw:float=Land.ROT[k]
		_prop("shop%d"%k,at,yaw)
		_lamp(at+Vector3(.3,2.4,-.48).rotated(UP,yaw),1.48,7.7)
		for s in [-1.,1.]:
			_lamp(at+Vector3(3.68*s,2.47,3.65).rotated(UP,yaw),.53,3.71)
		if k>0:
			for x in [-1.62,1.62]:
				var p:=at+Vector3(x,0,-1.77).rotated(UP,yaw)
				_prop("table",p,yaw)
				_prop(["","tea","jar","hamper"][k] if x<0 else ["","letter","scale","jar"][k],p+UP*.84,yaw)
				if k==1 and x>0:
					_prop("calendar",p+UP*.84+Vector3(0,0,-.21).rotated(UP,yaw),yaw)
		for j in 9:
			var v:=4.66 if j%2==0 else -4.66
			var u:=Vector3(v,0,-3.2+j*.79).rotated(UP,yaw)
			f.make("herbs_1",local_detail,at+u,j*2.4,.83+.19*sin(j))
	for j in 3:
		_prop(["wash","cut","sun"][j],Vector3(2.52+j*2.48,0,-12.77))
	_blade_origin=Vector3(5.,0.,-12.77)+f.hook("cut_0","执刀")
	_blade_edge=Vector3(4.28,.874,-12.971)
	changes.knife=_prop("knife",_blade_edge,-PI*.5)
	changes.knife.rotation.x=PI*.5
	_prop("scaffold",Land.RACK)
	for item in [
		["peach","fruit0",Land.PEACH+f.hook("tree02_0","采摘接枝")],
		["pear","fruit1",Land.PEAR+f.hook("tree11_0","采摘接枝")],
		["wet_p","fruit0",Vector3(2.42,1.19,-12.8)],["wet_y","fruit1",Vector3(2.72,1.19,-12.72)],
		["board","slices",Vector3(5,.921,-12.75)],["tray_l","slices",Vector3(7.04,.986,-12.77)],
		["tray_r","slices",Vector3(7.92,.986,-12.77)],["shared","plate",Vector3(-9.4,.84,27.5)],
		["gift","pouch",Vector3(5,.926,-12.77)]]:
		changes[item[0]]=_prop(item[1],item[2])
		changes[item[0]].name="38_实物_"+item[0]
	honey=f.material("skin").duplicate()
	honey.resource_name="38_晒屉糖衣"
	for tray in [changes.tray_l,changes.tray_r]:
		tray.set_surface_override_material(0,honey)
	for p in [Vector3(2.29,0,3.96),Vector3(-2.83,0,7.1),Vector3(-8.11,0,-8.8),Vector3(10.1,0,-5.2),Vector3(-13.1,0,-13.4),Vector3(18.9,0,8.7),Vector3(-15.4,0,13.),Vector3(4.9,0,-32.2)+UP*4.65]:
		_prop("lantern",p,0.)
		land._obstacle(p,Vector2(.23,.23),2.52,"引路灯",true)
	_lamp(Vector3(2.53,1.74,3.88),.69,4.7)
	_lamp(Vector3(-7.58,1.78,-8.8),.78,5.7)
	for j in 12:
		var p:=Land.PEACH+Vector3(-.45+sin(j*3.1)*.83,.221,-.92+cos(j*1.94)*.6)
		p.z=maxf(-6.85,p.z)
		if j%3==0:
			_prop("fruit0",p,TAU*j/12.,.77)

func _tree(ix:int,age:int,p:Vector3,angle:float,size:float,solid:bool):
	var trunk:=MeshInstance3D.new()
	var crop:=MeshInstance3D.new()
	var label:="%d%d"%[ix,age]
	trunk.name="38_"+Harvest.SPECIES[ix]
	trunk.position=p
	trunk.rotation.y=angle
	trunk.scale=Vector3.ONE*size
	trunk.add_child(crop)
	hall.add_child(trunk,true)
	crop.name="38_花果"
	trees.append([trunk,crop,label,-1,-1])
	if solid:
		var r:float=[.177,.53,.4][age]*size
		land._obstacle(p,Vector2(r,r),3.26*size,"园树",true)

func _gardens():
	_tree(0,2,Land.PEACH,0.,1.,false)
	_tree(1,1,Land.PEAR,0.,1.,false)
	var sites:=[
		Vector3(11.1,0,-8.8),Vector3(15.1,0,-16.7),Vector3(11.8,0,-23.4),
		Vector3(21.5,0,-7.81),Vector3(25.37,0,-19.43),Vector3(31.2,0,-22.15),
		Vector3(-13.82,0,-19.88),Vector3(-20.28,0,-24.85),Vector3(-29.4,0,-17.4),
		Vector3(-28.2,0,-6.81),Vector3(-17.45,0,-6.2),Vector3(-10.6,0,-4.4),
		Vector3(-8.44,0,7.61),Vector3(-12.35,0,16.55),Vector3(-16.36,0,24.4),
		Vector3(-3.99,0,19.11),Vector3(-8.69,0,23.66),Vector3(5.84,0,25.37),
		Vector3(11.62,0,14.37),Vector3(14.34,0,22.59),Vector3(23.1,0,23.1),
		Vector3(32.44,0,15.6),Vector3(30.36,0,8.41),Vector3(13.71,0,5.95)]
	for j in sites.size():
		var ix:int=(j/3+2)%8
		var size:=.87+.18*_r.randf()
		_tree(ix,j%3,sites[j],j*2.39996,size,true)
		if ix>=2 and j%3==0:
			var parent:MeshInstance3D=trees[-1][0]
			var spot:Vector3=parent.transform*f.hook("tree%d0_0"%ix,"采摘接枝")
			var key:String=Harvest.SMALL[ix-2]
			specimens[key]=_prop("fruit%d"%ix,spot,j*2.39996,size)
			bud_sites.append(_prop("flower%d"%ix,spot,j*2.39996,1.45*size))
	bud_sites.append(_prop("flower0",Land.PEACH+f.hook("tree02_0","采摘接枝"),0.,1.56))
	bud_sites.append(_prop("flower1",Land.PEAR+f.hook("tree11_0","采摘接枝"),0.,1.51))

func _terraces():
	Rills.new().plant(self)
	for p in [Vector3(2.48,0,-37.87),Vector3(-1.4,0,-39.8)]:
		_prop("slate",p,.6,.62)
	for j in range(36):
		var x:=-17.+float(j)
		var p:=Vector3(x,.024,-43.+1.4*cos(x*.31))
		var q:=Vector3(x+1,.024,-43.+1.4*cos((x+1)*.31))
		land.quad("brook",p,q,q-Vector3.BACK*5.5,p-Vector3.BACK*5.5,Color(.93,1.,1.),-1,0.,.43)

func _cloud_vault():
	# 层理向蜂窝状的洞顶弯折。天光只落在上端，所有顶点仍在地下制作层。
	var old:=[]
	for j in range(89):
		var t:=TAU*j/88.
		var d:=Vector3(cos(t),0,sin(t))
		var range_x:=143.+14.*sin(t*7.)+9.*cos(t*11.)
		var row:=[]
		for i in 10:
			var k:float=[1.03,1.,.978,1.03,.94,.81,.69,.47,.27,.095][i]
			var y:float=[-12.,8.,19.,42.,55.,68.,83.,91.,98.,109.][i]
			var offset:=d*(range_x*k+6.*cos(t*12.+i*.72))+Vector3(0,y+5.4*sin(t*3.+i),-21.)
			row.append(offset)
		if j>0:
			for i in 9:
				if i<2:
					continue
				var col:=Color(.53+i*.022,.62+i*.021,.73+i*.014)
				land.quad("chasm",old[i],old[i+1],row[i+1],row[i],col,-1,0.,.083)
			land.quad("veil",old[9],row[9],Vector3(0,112.,-20.7),Vector3(0,112.,-21.),Color(.98,.87,.65),-1,0.,.04)
		old=row
	# 外围四面封岩按口实际截断，无跨区网格。边口上方用同一断面的拱肩封闭。
	for spec in [[Vector3.LEFT,-100.,224.],[Vector3.RIGHT,-104.,-608.],[Vector3.BACK,-81.,736.],[Vector3.FORWARD,-95.,-6000.]]:
		var outward:Vector3=spec[0]
		var along:=Vector3.RIGHT if outward.z!=0 else Vector3.BACK
		var o:=outward*2048.
		var mid:float=spec[2]
		var steps:=[-2048.,2048.]
		if mid>-2048.:
			steps.insert(1,mid-6.)
			steps.insert(2,mid+6.)
		for k in range(steps.size()-1):
			if steps.size()==4 and k==1:
				continue
			var a:Vector3=o+along*steps[k]
			var b:Vector3=o+along*steps[k+1]
			land.quad("chasm",a-UP*127.,b-UP*127.,b+UP*95.,a+UP*95.,Color(.32,.45,.53),-1,0.,.05)
	for id in land.seams:
		var arch:Array=land.seams[id].arch
		for i in range(1,5):
			var p:Vector3=arch[i]
			var q:Vector3=arch[i+1]
			land.quad("chasm",p,q,Vector3(q.x,95.,q.z),Vector3(p.x,95.,p.z),Color(.39,.51,.56))

func _banks():
	var bunches:=[]
	var stones:=[]
	for j in range(127):
		var t:=TAU*j/127.
		var p:=Vector3(cos(t)*(43.6+2.*sin(t*4.)),0,sin(t)*(41.+1.8*sin(t*5.))-4.)
		if absf(p.z)<6. or (p.z>15 and absf(p.x-5.)<11.) or p.z< -27.:
			continue
		stones.append(Transform3D(Basis(UP,t*7.).scaled(Vector3.ONE*_r.randf_range(.75,2.7)),p))
	for tree in trees:
		var p:Vector3=tree[0].position
		if absf(p.x)>38 or absf(p.z)>41:
			continue
		for j in 12:
			var theta:=j*2.4
			var d:=_r.randf_range(.35,1.77)
			var q:=p+Vector3(cos(theta)*d,.014,sin(theta)*d)
			if q.distance_to(Land.PEACH)<1.24 and q.x<Land.PEACH.x:
				continue
			bunches.append(Transform3D(Basis(UP,theta).scaled(Vector3.ONE*_r.randf_range(.49,1.12)),q))
	for j in range(93):
		var angle:=j*2.398
		var p:=Vector3(sin(angle)*1.72,.0,-.08*j)
		if j%3==0:
			p.z+=.5
			p.x+=1.32
		var size:=_r.randf_range(.29,.63)
		if p.z< -4.6:
			bunches.append(Transform3D(Basis(UP,angle).scaled(Vector3.ONE*size),p))
		var loc:=Vector3(.68+sin(angle)*.66+float(j)*.006,.036,-.079*j)
		var petal=f.make("petals_1",local_detail,loc,angle,size)
		petal.rotation.x=.037*cos(float(j))
	f.batch("herbs_1",bunches,local_detail,81.)
	f.batch("slate_1",stones,hall,147.)
	for j in 8:
		var x:=3.56*cos(TAU*j/8.)
		var z:=3.56*sin(TAU*j/8.)
		if j%2==0:
			continue
		f.make("petals_0",local_detail,Vector3(x,.033,z),j*2.3,.88)
	for k in 3:
		var lead:=Vector3.ZERO
		var old:=[]
		var course:=PackedVector3Array()
		for j in range(30):
			lead=Vector3(0,0,-38.+float(j)*2.3)
			if k==0:
				lead.x=14.+2.53*sin(.23*j)
			elif k==1:
				lead.x=-25.7-1.28*sin(.31*j)
			else:
				lead=Vector3(-31.+j*2.,0,27.9+1.85*cos(.219*j))
			var side:=Vector3.RIGHT if k<2 else Vector3.BACK
			course.append(lead)
			var row:=[lead-side*.57,lead-side*.38,lead+side*.38,lead+side*.57]
			var crossing:=absf(lead.z)<4.7 or (k==2 and absf(lead.x)<7.) or lead.z< -29.
			if j>0:
				for i in 3:
					var mat:="brook" if i==1 else "gneiss"
					var y:=.022 if i==1 else .066
					if crossing:
						y=.039
						mat="cedar"
					land.quad(mat,old[i]+UP*y,old[i+1]+UP*y,row[i+1]+UP*y,row[i]+UP*y,Color(.79,.9,.88),-1,2.3*j)
			if not crossing:
				f.make("herbs_1",local_detail,lead+side*.69,1.*j,.64)
			old=row
		land.brooks.append(course)

func _pages():
	for i in land.stations.size():
		var station=land.stations[i]
		var p:Vector3=station[0]
		var key:=Vector2i(floori(p.x/96.),floori(p.z/96.))
		if not pages.has(key):
			pages[key]=[]
		pages[key].append(station)

func _load_page(key:Vector2i):
	var parent:=_node(hall.get_parent(),"园路_%d_%d"%[key.x,key.y])
	current[key]=parent
	var grove:={}
	for st in pages[key]:
		var side:Vector3=st[1]
		var k:int=st[3]
		var j:int=st[4]
		for sign_x:int in [-1,1]:
			var v:Vector3=side*sign_x
			var theta:float=j*2.399+sign_x
			var index_side:=0 if sign_x<0 else 1
			var bed:Array=st[5][index_side]
			var location:Vector3=st[6][index_side]
			var size:=.87+.29*sin(theta)
			var index:=(j/2+k+sign_x+7)%8
			var age:=(j/2+sign_x+4)%3
			var label:="%d%d_2"%[index,age]
			for m in ["tree"+label,("crop" if season==0 else "bloom")+label]:
				if not grove.has(m):
					grove[m]=[]
				grove[m].append(Transform3D(Basis(UP,theta).scaled(Vector3.ONE*size),location))
			f.make("slate_1",parent,bed[1]+v*.28,theta,1.7+.83*sin(j))
			if not detail:
				for n in 5:
					var edge:Vector3=bed[3]
					var off:=edge.lerp(bed[2],.21+.13*sin(theta+n)).lerp(bed[4],.08+.189*n)
					f.make("herbs_1",parent,off,theta+n,.75)
		if j%6==0:
			f.make("lantern_1",parent,st[7],theta_from(side))
	for m in grove:
		f.batch(m,grove[m],parent,208.)

func theta_from(dir:Vector3) -> float:
	return atan2(-dir.z,dir.x)

func request(p:Vector3,low:bool,state:Dictionary,force:bool=false):
	pos=p
	var reset:bool=detail!=low or season!=state.season
	detail=low
	season=state.season
	if reset or force:
		for child in current.values():
			child.free()
		current.clear()
		for item in work:
			item[0].mesh=f.mesh(item[1]+("_1" if low else "_0"))
		for j in visiting.size():
			visiting[j].mesh=f.mesh(("bee" if j%3==0 else "wing")+("_1" if low else "_0"))
		local_detail.visible=not low
		_around=Vector3.INF
	_sync_props(state)
	if p.distance_squared_to(_around)<9. and not reset and not force:
		return
	_around=p
	f.focus_pages(p,low)
	hall.visible=p.length()<224.
	if hall.visible:
		for row in trees:
			var d:=p.distance_to(row[0].position)
			var near_cut:=15.
			var far_cut:=15. if low else 36.
			if not (force or reset):
				near_cut+=1.7 if row[3]==0 else -1.7
				far_cut+=-2.6 if row[3]==2 else 2.6
			var lod:=2 if d>far_cut else 1 if low or d>near_cut else 0
			if row[0].scale.x>5:
				lod=2 if low else 1
			if lod!=row[3] or season!=row[4]:
				var suffix:String=row[2]+"_"+str(lod)
				row[0].mesh=f.mesh("tree"+suffix)
				row[1].mesh=f.mesh(("crop" if season==0 else "bloom")+suffix)
				row[3]=lod
				row[4]=season
				row[0].cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if lod<2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cell:=Vector2i(floori(p.x/96.),floori(p.z/96.))
	var r:=1 if low else 2
	for key in current.keys():
		if absi(cell.x-key.x)>r or absi(cell.y-key.y)>r:
			current[key].free()
			current.erase(key)
	for x in range(cell.x-r,cell.x+r+1):
		for z in range(cell.y-r,cell.y+r+1):
			var key:=Vector2i(x,z)
			if not current.has(key) and pages.has(key):
				_load_page(key)

func _sync_props(data:Dictionary):
	changes.peach.visible=data.season==0 and not data.picked.has(Harvest.LOW)
	changes.pear.visible=data.season==0 and not data.picked.has(Harvest.HIGH)
	changes.wet_p.visible=data.phase==2
	changes.wet_y.visible=data.phase==2
	changes.board.visible=data.phase==3
	changes.tray_l.visible=data.phase==4
	changes.tray_r.visible=data.phase==4
	changes.shared.visible=data.shared
	changes.gift.visible=data.pouch==1
	cure(data.dry)
	for id in specimens:
		specimens[id].visible=data.season==0 and not data.tasted.has(Harvest.NS+id)
	for bloom in bud_sites:
		bloom.visible=data.season==1

func cure(seconds:float):
	var t:=smoothstep(0.,Harvest.DRY_TIME,seconds)
	if is_equal_approx(t,cure_level):
		return
	cure_level=t
	honey.set_shader_parameter("curing",t)
	for tray in [changes.tray_l,changes.tray_r]:
		tray.scale=Vector3(1.-t*.081,1.-t*.33,1.-t*.081)
		tray.position.y=.986+.003*t

func climate(n:float,r:float,breeze:float):
	weather=r
	wind=breeze
	f.apply_weather(n,r,breeze)
	honey.set_shader_parameter("dusk",n)
	honey.set_shader_parameter("dew",r)
	for item in lights:
		item[0].light_energy=item[1]*(.51+n*.87)
		item[0].visible=not detail or item[1]>1.4

func action(key:String):
	if key=="cut":
		_cut_start=elapsed
	elif key=="wash":
		_shake_start=elapsed

func animate(delta:float):
	elapsed+=delta
	if not hall.visible:
		return
	var beat:=elapsed-_cut_start
	if beat<.93:
		var lift:=smoothstep(0.,.2,beat)*(1.-smoothstep(.7,.93,beat))
		var position:=clampf((beat-.18)/.57,0.,1.)
		var pulse:=pow(absf(sin((beat-.17)*PI/.181)),1.37)*(1.-smoothstep(.56,.72,beat))
		var cut:=_blade_origin+Vector3(.091*sin(position*PI),.061*pulse,.201*sin(position*PI))
		changes.knife.position=_blade_edge.lerp(cut,lift)+UP*.17*sin(PI*lift)
		changes.knife.rotation=Vector3(PI*.5*(1.-lift),-PI*.5*(1.-lift),.139*pulse*lift)
		changes.board.scale=Vector3.ONE*(.29+.71*smoothstep(.17,.68,beat))
	else:
		changes.knife.position=_blade_edge
		changes.knife.rotation=Vector3(PI*.5,-PI*.5,0.)
		changes.board.scale=Vector3.ONE
	if changes.wet_p.visible:
		var burst:=exp(-3.1*(elapsed-_shake_start))
		changes.wet_p.position.y=1.19+sin(6.8*elapsed)*(.014+.064*burst)
		changes.wet_y.position.y=1.19+cos(6.8*elapsed)*(.012+.062*burst)
		changes.wet_p.rotation.z=.11*sin(2.31*elapsed)
	for i in visiting.size():
		var node:MeshInstance3D=visiting[i]
		var target:MeshInstance3D=changes.peach if i<6 else changes.pear
		node.visible=weather<.67 and (target.visible or season==1) and (not detail or i%3==0)
		if node.visible:
			var a:=elapsed*(1.32+i*.081)+i*2.399
			var r:float=.15+.49*(.5+.5*sin(.89*a+float(i)))
			node.position=target.position+Vector3(cos(a)*r,.04+.26*sin(1.67*a),sin(a)*r)
			node.rotation=Vector3(.11*cos(2.*a),-a+PI,.31*sin(3.*a))
			node.scale.x=.78+.26*sin(elapsed*29.+i)
