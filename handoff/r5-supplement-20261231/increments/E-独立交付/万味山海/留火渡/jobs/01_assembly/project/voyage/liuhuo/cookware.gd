extends Node3D
## 每只摊位只做摆台。近处开工才取骨骼姿势，并按同一条四秒时间轴更新食物。
const TAP=preload("res://voyage/liuhuo/mould.wav")
const WATER=preload("res://voyage/liuhuo/plop.wav")
const FIRE_TIMES:=[.72,1.37,2.85]
const BALL_TIMES:=[.81,2.56]
const MOUTH:=Vector3(.162,1.017,.946)
const LEFT:=Vector3(-.265,1.006,.863)
const VAT:=Vector3(.123,1.038,.89)
const SOUP:=Vector3(.066,1.031,.987)
var pier
var slot:int
var plate:MeshInstance3D
var noodles:MeshInstance3D
var chopsticks:MeshInstance3D
var prop:MeshInstance3D
var ring:MeshInstance3D
var clay:MeshInstance3D
var fry:MeshInstance3D
var bubbling:Array[MeshInstance3D]=[]
var filament:ImmediateMesh
var thin:StandardMaterial3D
var on_stage:=false
var previous:=-1.
var sound:AudioStreamPlayer
var actor:Node3D
var sk:Skeleton3D
var joint:={}
var launch:=Vector3.ZERO
var pinch:=Vector3.ZERO
var ladle:=Vector3.ZERO
var palm:=Vector3.ZERO
var cues:=0

func item(model:String,p:Vector3,s:=1.,y:=0.) -> MeshInstance3D:
	var mesh:MeshInstance3D=pier._piece(model,p,y,self)
	mesh.scale*=s
	return mesh

func connect_stove(area,n:int) -> void:
	pier=area
	slot=n
	position=pier.POST[n]
	rotation.y=pier.AZ[n]
	name="Hearth%d"%n
	pier.add_child(self)
	var serve:=Vector3(.048,.895,1.086)
	if n==0:
		item("RiceChina",LEFT-Vector3.UP*.111)
		item("RiceBridge",MOUTH-Vector3.UP*.122)
		noodles=item("ServingNoodles",MOUTH-Vector3.UP*.122)
		chopsticks=item("CrossedPair",Vector3(-.045,.896,1.18),.71,-.097)
		filament=ImmediateMesh.new()
		thin=StandardMaterial3D.new()
		thin.albedo_color=Color("fff2d9")
		thin.roughness=.63
		thin.cull_mode=BaseMaterial3D.CULL_DISABLED
		thin.emission_enabled=true
		thin.emission=Color("efb669")
		thin.emission_energy_multiplier=.16
		prop=MeshInstance3D.new()
		prop.mesh=filament
		prop.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(prop)
	else:
		if n==3:serve=Vector3(.209,.895,.979)
		if n==4:serve=Vector3(-.327,.894,1.14)
		if n==5:serve=SOUP-Vector3.UP*.136
		if n==6:serve=Vector3(.155,.895,1.052)
		if n in [1,2,7,8]:serve=Vector3(.164,.895,1.048)
		plate=item("Food%d"%n,serve,.69 if n==4 else 1.)
	match n:
		1:item("TeaCup",Vector3(-.252,.893,1.05),.94)
		2:item("ButterStamp",Vector3(-.241,.895,.992),1.,PI*.25)
		3:prop=item("Pepper",Vector3.ZERO)
		4:
			item("Boiler",VAT-Vector3.UP*.143)
			prop=item("Leaf",Vector3.ZERO)
		5:prop=item("Pearl",Vector3.ZERO)
		6:clay=item("ClayJar",Vector3(-.321,.895,.963),.84)
		7:item("MoonStamp",Vector3(-.251,.895,1.013),.965,.16)
		8:
			item("BlueRim",Vector3(-.247,.895,1.08),.91)
			fry=item("PotCrust",Vector3(-.247,.938,1.075),.87)
	if n in [4,5,6]:
		ring=item("Ringlet",Vector3.ZERO)
		for k in 6:bubbling.append(item("Bubble",Vector3.ZERO))
	reset()

func remember() -> void:
	if slot==0:
		chopsticks.visible=bool(pier.game.firelights&1)
		if not on_stage:
			noodles.visible=bool(pier.game.firelights&1)
			noodles.scale=Vector3.ONE
			noodles.position.y=MOUTH.y-.122
	if slot==8:fry.visible=bool(pier.game.seatings) or on_stage

func reset() -> void:
	if prop:prop.hide()
	if ring:ring.hide()
	if sound:sound.stop()
	if filament:filament.clear_surfaces()
	for m in bubbling:m.hide()
	on_stage=false
	previous=-1.
	joint.clear()
	sk=null
	actor=null
	remember()

func begin(npc:Node3D) -> void:
	if on_stage and actor==npc:return
	reset()
	actor=npc
	var skeletons=actor.find_children("*","Skeleton3D",true,false)
	if skeletons.is_empty():
		push_error("找不到掌灶人骨架 %d"%slot)
		return
	sk=skeletons.front() as Skeleton3D
	for key in ["hand.L","hand.R","utensil" if slot in [4,5] else "staff"]:
		var i:=sk.find_bone(key)
		if i<0:
			push_error("缺失手持物锚点 %s %d"%[key,slot]);return
		joint[key]=[i,sk.get_bone_global_rest(i).affine_inverse()*sk.global_transform.affine_inverse()*actor.global_transform]
	on_stage=true
	cues=0
	if not sound and slot in [2,4,5,7,8]:
		sound=AudioStreamPlayer.new()
		sound.stream=WATER if slot in [4,5] else TAP
		sound.bus=&"SFX"
		sound.volume_db=-9.2 if slot in [4,5] else -10.3
		add_child(sound)

func local_bone(key:String,p:Vector3) -> Vector3:
	var pair:Array=joint[key]
	return to_local(sk.to_global(sk.get_bone_global_pose(pair[0])*(pair[1]*p)))

func note(t:float,at:float,pitch:=1.) -> void:
	if previous<at and at<=t and previous>=0. and t-previous<.24:
		cues+=1
		sound.pitch_scale=pitch
		sound.play()

func animate(t:float) -> void:
	if not on_stage or not is_instance_valid(sk):return
	if previous>t:previous=-.001
	match slot:
		0:rice(t)
		2:note(t,1.29,.76)
		3:
			var v:=clampf((t-2.46)/.421,0.,1.)
			prop.visible=v>0. and v<1.
			prop.position=plate.position+Vector3(-.088+.16*v,.093+.273*(1-v*v),.043*sin(v*TAU))
			prop.rotation.y=3.4*v
		4:knife(t)
		5:fish(t)
		6:
			var s:=fposmod(t+.2,2.)
			splash(s/.63,plate.position+Vector3(.081,.126,.072),.57)
		7:note(t,1.63,1.14)
		8:
			fry.visible=t>1.597 or bool(pier.game.seatings)
			fry.position.y=.936+.132*(1.-smoothstep(1.597,1.883,t)) if not pier.game.seatings else .936
			note(t,1.874,1.38)
	previous=t

# 从同一双筷的实际位置取曲线顶点。两端分别落向米线原碗和汤碗，离筷后下垂收拢。
func rice(t:float) -> void:
	var axis:=Vector3(.745,-.349,.567).normalized()
	pinch=local_bone("staff",(Vector3(-.30,1.14,.35)+axis*.339)*1.018)
	var active:=t>.472 and t<3.27
	prop.visible=active
	filament.clear_surfaces()
	noodles.visible=t>=1.41
	var progress:=smoothstep(1.4,3.137,t)
	if noodles.visible:
		noodles.scale=Vector3(.25+.75*progress,.84+.16*progress,.25+.75*progress)
		noodles.position.y=MOUTH.y-.122+.019*(1.-progress)
	if not active:return
	var started:=false
	for i in 9:
		var w:=float(i-4)
		var p:=local_bone("staff",(Vector3(-.3,1.14,.35)+axis*(.322+w*.0062))*1.018)
		var j:=i*.019
		var leave:=smoothstep(2.31+j,2.69+j,t)
		var release:=smoothstep(2.94+j,3.11+j,t)
		var y:=smoothstep(.472,.69+j,t)
		p=LEFT.lerp(p,y).lerp(MOUTH+Vector3(.021*sin(i),.011,.02*cos(i)),release)
		var a:=LEFT+Vector3(.046+.010*w,.017,.013*cos(i*3.1))
		var b:=MOUTH+Vector3(-.062+.013*w,.014,.044*sin(i*2.4))
		# 提起时两端同在左碗，跨碗时仅移动靠汤的一端。
		var end:=smoothstep(.97+j,1.549+j,t)
		var d:=a.lerp(b,end)
		d.y+=.181*sin(end*PI)
		var start:=a.lerp(b,leave)
		start.y+=.097*sin(leave*PI)
		if release>.99:continue
		if not started:
			filament.surface_begin(Mesh.PRIMITIVE_TRIANGLES,thin)
			started=true
		var points:=PackedVector3Array()
		for seg in 2:
			var tip:=p+Vector3(-.012 if seg==0 else .012,.007,.003*cos(i))
			var tail:=start if seg==0 else d
			var reach:=absf(tail.x-tip.x)
			var v1:=tail+Vector3(0,.056+reach*.39,.012*sin(i))
			var v2:=tip+Vector3(0,-(.127 if reach>.05 else .048),.014*cos(i))
			for k in 11:
				var f:float=k*.1 if seg==0 else 1.-k*.1
				var dot:=tail.bezier_interpolate(v1,v2,tip,f)
				dot.x+=.007*sin(f*8.2+1.34*i+t*3.)*sin(f*PI)
				dot.y=maxf(dot.y,1.003)
				points.append(dot)
		filament_strip(points,.0032+.00044*sin(i))
	if started:filament.surface_end()
	else:prop.hide()

func filament_strip(pts:PackedVector3Array,r:float) -> void:
	var before:=Vector3.ZERO
	var last:=Vector3.ZERO
	var p:Vector3
	var z:=Vector3.BACK
	for j in pts.size():
		p=pts[j]
		var f:Vector3=(pts[mini(pts.size()-1,j+1)]-pts[maxi(0,j-1)]).normalized()
		var axis:=z.cross(f).normalized()
		if axis==Vector3.ZERO:axis=Vector3.RIGHT
		if before.dot(axis)<0.:axis=-axis
		if j>0:
			for q in [last+before*r,last-before*r,p+axis*r,p+axis*r,last-before*r,p-axis*r]:
				filament.surface_set_normal(Vector3(0,.39,.921).normalized())
				filament.surface_add_vertex(q)
		last=p
		before=axis

func splash(t:float,where:Vector3,k:=1.) -> void:
	ring.visible=t>0. and t<1.
	if ring.visible:
		ring.position=where+Vector3.UP*.005
		ring.scale=Vector3.ONE*(.29+.84*t)*k
	for z in bubbling.size():
		var m:=bubbling[z]
		var v:float=t*(1.+.07*z)
		m.visible=v>=.0 and v<1.
		if m.visible:
			m.position=where+Vector3(.092*cos(2.4*z)*v,(.091+.038*cos(z))*4.*v*(1.-v),.084*sin(2.4*z)*v)*k
			m.scale=Vector3.ONE*((1.18-.6*v)*k)

func knife(t:float) -> void:
	var blade:=local_bone("utensil",(Vector3(-.26,1.22,.28)+Vector3(.849,-.016,.508).normalized()*.268)*.995)
	palm=local_bone("hand.L",Vector3(.13,1.07,.37)*.995)
	var z:=-1
	for i in FIRE_TIMES.size():
		if t>=FIRE_TIMES[i]-.08:z=i
	prop.hide()
	splash(-1.,VAT)
	if z<0:return
	var start:float=FIRE_TIMES[z]
	var v:float=(t-start)/.346
	if v<0. or previous<start:launch=blade
	var end:Vector3=VAT+Vector3(.051*(z-1),.009,.042*sin(float(z)*2.52))
	if v>=0. and v<=1.:
		prop.show()
		prop.position=launch.lerp(end,v)+Vector3.UP*(.141*4.*v*(1.-v))
		prop.rotation=Vector3(.44*sin(v*TAU),.25+v*.858+.246*z,-.67*sin(PI*v)+1.09*v*v)
		prop.scale=Vector3.ONE*(.28+.72*smoothstep(0.,.22,v))
	note(t,start+.346,[1.19,.97,1.083][z])
	splash((t-start-.346)/.32,end)

func fish(t:float) -> void:
	var idx:=int(t>2.08)
	var at:float=BALL_TIMES[idx]
	var v:=t-at
	palm=local_bone("hand.L",Vector3(.118,1.262,.372)*.953)
	ladle=local_bone("utensil",(Vector3(-.26,1.19,.31)+Vector3(.851,.044,.51).normalized()*.292+Vector3.UP*.023)*.953)
	var tip:=palm+Vector3(-.023,.044,.013)
	prop.visible=v>-.569 and v<.738
	if prop.visible:
		var size:=smoothstep(-.569,-.137,v)
		var start:=palm.lerp(tip,size)
		prop.scale=(.333+.67*size)*Vector3(1.,1.12-.12*size,1.)
		prop.position=start.lerp(ladle,smoothstep(-.136,.071,v))
		if v<.425 or previous<at+.425:launch=ladle
		if v>=.425:
			var f:float=clampf((v-.425)/.313,0.,1.)
			prop.position=launch.lerp(SOUP+Vector3(-.072 if idx==0 else .063,0,-.034),f)+Vector3.UP*.24*f*(1.-f)
	note(t,at+.738,1.37-.11*idx)
	splash((v-.738)/.35,SOUP+Vector3(-.072 if idx==0 else .063,.012,-.034),.67)
