extends RefCounted

const A=preload("25_atlas.gd")
const L=preload("25_loom.gd")
const P:=A.POOL
const AX:=A.AXES
const LIFE:=[
	["月梭鲥","迎潮结队，分离、对齐与归群",23,.43,0,.904,3.8],
	["盏纹鳅","砂缝停伏，听到入水声短冲",6,1.45,0,.884,2.55],
	["茶灯水母","伞缘收舒，脉动浮沉",7,3.48,1,.818,.67],
	["云页鳐","展翼沿暖流滑翔",4,6.14,1,.732,2.43],
	["青穗鲹","交替换领，双弧追逐",9,8.72,2,.68,3.45],
	["花瓷翼螺","螺旋缓降，随涡折返",5,12.4,2,.605,.47],
	["流苏晶虾","触须趋光，尾足弹退",8,16.85,3,.512,1.77],
	["紫霞绸尾","深潭长游，随潮换向",4,24.38,3,.36,1.81]]
const UP:=Vector3.UP
var shoals: Array=[]
var veins: Array=[]
var reef: Array=[]
var envelope: Node3D
var simple:=false
var water:=P.y
var clock:=0.
var delay:=0.
var level:=0
var play:=true
var strands: Array=[]
var peak_radius:=0.
var repulsions:=0
var catches: Array=[]
var _harbor:=Vector2(1.3,54.)
var _today:=false

func make(parent: Node3D,workshop,mat: ShaderMaterial,habitat) -> void:
	envelope=Node3D.new()
	envelope.name="25_四层生灵"
	envelope.position=P
	parent.add_child(envelope)
	for i in 23:
		var a:=-.35+i*.16
		var q:=Vector2(72.*cos(a),-55.*sin(a)-7.)
		if q.y>= -9. or q.x>62.: continue
		reef.append([q,11.0])
	reef.append([Vector2(-32.,-37.),17.])
	reef.append([Vector2(.0,-38.),12.])
	reef.append([Vector2(.0,65.),4.2])
	for kind in LIFE.size():
		var info: Array=LIFE[kind]
		var inst:=MultiMeshInstance3D.new()
		inst.name="25_"+info[0]
		var mult:=MultiMesh.new()
		mult.transform_format=MultiMesh.TRANSFORM_3D
		mult.mesh=workshop.library["25_fish"+str(kind)]
		mult.instance_count=info[2]+(6 if kind==0 else 0)
		mult.custom_aabb=AABB(Vector3(-96,-42,-71),Vector3(192,49,142))
		inst.multimesh=mult
		inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		envelope.add_child(inst)
		workshop.count["25_fish"+str(kind)]+=1
		veins.append(inst)
		var fishes: Array=[]
		for i in mult.instance_count:
			var base: Vector2=_goal(kind,i,.0,false)
			var a:=i*2.39996+.13*kind
			var q:=base+Vector2(cos(a),sin(a))*sqrt(i+1.)*.63
			var vel:=Vector2(cos(a),sin(a))*.62
			var depth: float=info[3]
			var scale: float=.77+.23*sin(a+.26)+.25
			if kind==0 and i>=info[2]: scale*=.42
			q=_safe(q,kind,depth)
			fishes.append({"pos":q,"vel":vel,"h":depth,"size":scale,"seed":a,"start":q})
		shoals.append(fishes)
	var crest=L.new()
	for k in [-1.,1.]:
		crest.scroll(Vector3(.16,0,.12*k),Vector3(-1.49,0,.35*k),Vector3(-.32,.021,.28*k),.016,Color("acded8"),L.FOAM,6)
	var tail=crest.make(mat)
	for i in 8:
		var wet:=MeshInstance3D.new()
		wet.mesh=tail
		wet.name="25_银星水线"+str(i)
		wet.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		envelope.add_child(wet)
		strands.append(wet)
	_visible_count()
	_draw()

func sync(creel,cheap: bool) -> void:
	simple=cheap
	envelope.position.y=creel.water
	water=creel.water
	level=creel.level
	_today=creel.switches.get("north",false)
	_visible_count()
	_draw()

func _visible_count() -> void:
	for k in LIFE.size():
		var total: int=LIFE[k][2]
		if simple: total=maxi(2,ceili(total*.56))
		if k==0 and level>=3: total+=6
		veins[k].multimesh.visible_instance_count=total

func focus(p: Vector3) -> void:
	play=p.distance_squared_to(P)<(183. if simple else 260.)**2
	envelope.visible=play

func _goal(k: int,i: int,t: float,recent: bool) -> Vector2:
	var a:=2.39996*i
	match k:
		0:
			var group:=Vector2(12.*sin(t*.177)+3.8*sin(t*.47),49.3+4.8*cos(.231*t))
			if _today:
				group.x=lerpf(group.x,-8.,.5+.5*cos(.37*t))
			if level>=3 and i>=23:
				group+=Vector2(3.6+2.38*cos(t),-.34)
			return group+Vector2(3.89*cos(a+t*.39),2.91*sin(a+t*.29))
		1:
			var dart:=1. if recent else pow(maxf(0.,cos(.91*t+a)),9.)
			return Vector2(-41.+4.3*i+dart*5.2,37.6+sin(a)*6.+2.17*dart)
		2:
			return Vector2(26.+4.1*cos(t*.177+a)+i*1.26,19.2+11.4*sin(.071*t+a))
		3:
			return Vector2(49.*sin(a+.092*t),17.+18.*sin(.159*t+a+.27))
		4:
			var u:=.25*t+i*.29
			return Vector2(18.*sin(u),18.5+11.*sin(2*u))
		5:
			var r:=2.6+1.57*sin(.29*t+a)
			return Vector2(-18.+i*1.44+r*cos(.21*t+a),15.8+r*sin(.21*t+a))
		6:
			var jump:=maxf(.0,sin(.782*t+a))
			return Vector2(14.+5.7*cos(a)+3.*pow(jump,9.),7.+6.7*sin(a)+1.75*jump)
		_:
			return Vector2(21.6*sin(.067*t+a),6.6+11.3*cos(.054*t+a))

func _safe(q: Vector2,k: int,depth: float) -> Vector2:
	var limit: float=LIFE[k][5]
	# 刹停只作最后一层保护，转向在下方按前视点提前进行。
	if (q/AX).length()>limit:
		q=(q/AX).normalized()*limit*AX
		repulsions+=1
	if depth<13.:
		for shape in reef:
			var out: Vector2=q-shape[0]
			if out.length_squared()<shape[1]*shape[1]:
				q=shape[0]+(out.normalized() if out.length_squared()>.0003 else Vector2.DOWN)*shape[1]
				repulsions+=1
	if (q/AX).length()>limit:
		q=(q/AX).normalized()*limit*AX
	peak_radius=maxf(peak_radius,(q/AX).length())
	return q

func advance(dt: float,creel) -> void:
	if not play or dt<=0: return
	delay+=minf(dt,.3)
	var quantum:=1./15. if simple else 1./30.
	if delay+1.e-8<quantum: return
	while delay>=quantum-1.e-8:
		delay-=quantum
		clock+=quantum
		for k in LIFE.size():
			_swim(k,quantum,creel)
	_draw()

func _swim(k: int,dt: float,creel) -> void:
	var fs: Array=shoals[k]
	var info: Array=LIFE[k]
	var after:=PackedVector2Array()
	var old:=PackedVector2Array()
	var actual: int=veins[k].multimesh.visible_instance_count
	var pull_in: bool=creel.on_line()
	for i in actual:
		var f: Dictionary=fs[i]
		var pos: Vector2=f.pos
		var velocity: Vector2=f.vel
		var local:=_goal(k,i,clock,creel.ripple_age<1.)
		if k==0 and pull_in and i<5:
			local=A.xz(creel.lure()-P)+Vector2.from_angle(f.seed+.75*clock)*2.42
		var want:=local-pos
		var bias:=Vector2.ZERO
		if k==0 or k==4:
			var avg:=Vector2.ZERO
			var heading:=Vector2.ZERO
			var nearby:=0
			for j in actual:
				if i==j: continue
				var delta: Vector2=pos-fs[j].pos
				var d2:=delta.length_squared()
				if d2<16.:
					avg+=fs[j].pos
					heading+=fs[j].vel
					nearby+=1
				if d2<1.75:
					bias+=delta*(1.75-d2)*1.38/maxf(.13,d2)
			if nearby:
				bias+=.141*(avg/nearby-pos)+.28*(heading/nearby-velocity)
		var lead:=pos+velocity*.94
		var ratio: float=(lead/AX).length()/info[5]
		if ratio>.875: bias-=lead.normalized()*(ratio-.875)*31.
		if f.h<13.:
			for rock in reef:
				var off: Vector2=lead-rock[0]
				var gap: float=off.length()-rock[1]
				if gap<3.7:
					bias+=off.normalized()*(3.7-gap)*1.8
		if creel.ripple_age<.44 and creel.ripple=="break" and k==0:
			bias+=(pos-A.xz(creel.ripple_at-P)).normalized()*5.
		var speed: float=info[6]
		if k==6: speed*=.31+1.77*pow(maxf(.0,cos(f.seed+.91*clock)),6.)
		var desired: Vector2=(want.limit_length(speed)+bias).limit_length(speed*1.33)
		var updated:=velocity.lerp(desired,1.-exp(-dt*(1.55 if k!=1 else 3.15)))
		old.append(updated)
		var h: float=info[3]
		var a: float=f.seed
		match k:
			0:
				h+=.125*sin(a+clock*2.8)-.337*pow(maxf(0.,cos(clock*1.29+i*.08)),4.)
			1: h+=.298*sin(a+clock*.67)
			2: h+=.48*sin(clock*1.76+a)+.22*cos(.218*clock)
			3: h+=.75*cos(a+clock*.38)
			4: h+=.88*sin(clock*.6+a)
			5: h+=.933*cos(clock*.39+a)
			6: h+=1.14*sin(clock*.52+a)
			7: h+=2.38*sin(clock*.15+a)
		f.h=maxf(.081,h)
		after.append(_safe(pos+updated*dt,k,f.h))
	for i in actual:
		fs[i].pos=after[i]
		fs[i].vel=old[i]

func _draw() -> void:
	for k in LIFE.size():
		var multi: MultiMesh=veins[k].multimesh
		var fs: Array=shoals[k]
		for i in multi.visible_instance_count:
			var f: Dictionary=fs[i]
			var q:=Vector3(f.pos.x,-f.h,f.pos.y)
			var heading: float=-f.vel.angle()
			var axis:=Basis(UP,heading)*Basis(Vector3.RIGHT,.106*sin(f.seed+clock*1.44))
			var size: float=f.size
			multi.set_instance_transform(i,Transform3D(axis.scaled(Vector3.ONE*size),q))
			if k==0 and i<strands.size():
				var crest: MeshInstance3D=strands[i]
				crest.visible=f.h<.327 and (not simple or i<4)
				crest.position=Vector3(q.x,.073,q.z)
				crest.rotation.y=heading
