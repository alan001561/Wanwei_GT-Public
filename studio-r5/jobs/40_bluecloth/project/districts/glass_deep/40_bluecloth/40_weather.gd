extends RefCounted

const Geo=preload("40_mesh.gd")
const Paths=preload("40_paths.gd")
const Life=preload("40_life.gd")
const MASK:=Transform3D(Basis(Vector3(.0001,0,0),Vector3(0,.0001,0),Vector3(0,0,.0001)),Vector3(0,-94,0))
var rain:MultiMeshInstance3D
var drops:MultiMeshInstance3D
var steam:MultiMeshInstance3D
var rings:MultiMeshInstance3D
var wet_steps:MultiMeshInstance3D
var dry_steps:MultiMeshInstance3D
var winds:=PackedVector3Array()
var marks:Array=[]
var rng:=RandomNumberGenerator.new()
var pool
var town
var deck
var root:Node3D
var running:=0.
var carry_time:=0.
var last_render:=-1.
var side:=1.
var foot_index:=0
var last_step:=Vector3.ZERO
var slope_drops:=PackedVector3Array()
var last_shelter:=false
var feet_wet:=.12
var step_kinds:={"wet":0,"dry":0}
var rain_covers: Array[Rect2]=[]
var outlet_start:=PackedVector3Array()
var outlet_end:=PackedVector3Array()
var drops_on:=PackedInt32Array()
var sky_count:=0
var rain_ticks:=0
var hidden_canopy:=0
var personal_shade:=false
var canopy_center:=Vector3.ZERO

func _batch(tag:String,mesh:ArrayMesh,quantity:int,center:=Vector3.ZERO) -> MultiMeshInstance3D:
	var batch:=MultiMeshInstance3D.new()
	var pieces:=MultiMesh.new()
	pieces.transform_format=MultiMesh.TRANSFORM_3D
	pieces.mesh=mesh
	pieces.instance_count=quantity
	for i in quantity:pieces.set_instance_transform(i,MASK)
	batch.name="40_"+tag
	batch.multimesh=pieces
	batch.position=center
	batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(batch)
	return batch

func _sole(tone:String) -> ArrayMesh:
	var geo:=Geo.new(pool.material)
	# 鞋掌和鞋跟分开刻。鞋尖指向本地 -Z，双侧刻口大小不同。
	for part in 2:
		var z:float=-.051 if part==0 else .092
		var rx:float=.052 if part==0 else .038
		var rz:float=.094 if part==0 else .043
		for i in 16:
			var a:=TAU*i/16.
			var b:=TAU*(i+1)/16.
			var p:=Vector3(cos(a)*rx,0,z+sin(a)*rz)
			var q:=Vector3(cos(b)*rx,0,z+sin(b)*rz)
			if part==0 and i in [2,3,4]:p.x*=.71
			if part==0 and (i+1) in [2,3,4]:q.x*=.71
			geo.tri(Vector3(.0,.0,z),p,q,tone,Vector3.UP,.152)
	return geo.make_mesh()

func build(parent:Node3D,objects,market,ground) -> void:
	pool=objects
	town=market
	deck=ground
	rng.seed=40054
	root=Node3D.new()
	root.name="40_雨声可见处"
	parent.add_child(root)
	var g:=Geo.new(pool.material)
	g.tri(Vector3(-.005,.19,0.),Vector3(.005,.19,0.),Vector3(.0,0,0.),"drop",Vector3.BACK,.26)
	g.tri(Vector3(0.,.19,-.005),Vector3(0.,.19,.005),Vector3.ZERO,"drop",Vector3.RIGHT,.26)
	rain=_batch("细雨",g.make_mesh(),276)
	rain.custom_aabb=AABB(Vector3(-14.,-.9,-14.),Vector3(28.,12.,28.))
	for i in 276:winds.append(Vector3(rng.randf_range(-11.,11.),rng.randf_range(0.,8.),rng.randf_range(-11.,11.)))
	g=Geo.new(pool.material)
	g.spindle(Vector3.ZERO,Vector3.UP*.053,.018,.002,"drop",5)
	drops=_batch("檐滴",g.make_mesh(),36)
	g=Geo.new(pool.material)
	for j in 14:
		var a:=TAU*j/14.
		var b:=TAU*(j+1)/14.
		var p:=Vector3(cos(a),0,sin(a))
		var q:=Vector3(cos(b),0,sin(b))
		g.quad(p,q,q*.922,p*.922,"foam",Vector3.UP,.62)
	rings=_batch("瓮心涟漪",g.make_mesh(),8)
	g=Geo.new(pool.material)
	g.cord(PackedVector3Array([Vector3.ZERO,Vector3(.013,.043,.0),Vector3(-.006,.087,.006),Vector3(.004,.129,.008)]),.003,"foam",4)
	steam=_batch("一盏热气",g.make_mesh(),14)
	wet_steps=_batch("湿鞋印",_sole("wetprint"),28)
	dry_steps=_batch("干尘印",_sole("dustprint"),28)
	for i in 28:marks.append({})

func sheltered(p:Vector3) -> bool:
	if p.y< -1. and p.z> -28. and p.z< -22.:
		for span in Paths.LANES:
			if p.x>span[0] and p.x<span[1]:return true
	if p.z>6.89 and p.z<12. and absf(p.x)<5.41:return true
	for body:Dictionary in town.bodies.values():
		if absf(p.x-body.center.x)<body.depth*.5+1.14 and absf(p.z-body.center.z)<body.width*.5+.2:return true
	var spot:=Vector2(p.x,p.z)
	for cover in rain_covers:
		if cover.has_point(spot):return true
	return false

func _shades(s:Dictionary,open:PackedFloat32Array) -> void:
	rain_covers.clear()
	# 固定外摊和四顶能开合的雨棚。以同一裁布宽度和出挑量计算落雨遮挡。
	rain_covers.append(Rect2(-4.63,-18.22,1.326,2.68))
	for tip:Dictionary in town.tips:
		var i:int=tip.i
		var spec:Dictionary=pool.library["cloth%02d"%(i+1)].traits
		var len_m:float=spec.depth*lerpf(.1,1.,open[i])
		var x:float=tip.base.x+minf(0.,len_m*Life.FABRICS[i][3])
		rain_covers.append(Rect2(x,tip.base.z-spec.width*.5,len_m,spec.width))
	personal_shade=s.stage in [2,3,4,5,6] and open[1]>.8 and town.fabrics[1].visible
	if personal_shade:canopy_center=town.fabrics[1].global_position-root.global_position

func _covered(q:Vector3,near:bool) -> bool:
	if absf(q.x)>2047.94 or absf(q.z)>2047.94:return true
	if near:
		if q.y<4.02 and sheltered(q):return true
		if personal_shade and q.y<canopy_center.y+.823 and Vector2(q.x-canopy_center.x,q.z-canopy_center.z).length_squared()<1.083:return true
	else:
		# 最后十六米为完整拱段，前十二米有过渡岩顶，洞内不穿雨。
		if q.x< -2020. and absf(q.z-480.)<6.:return true
		if q.z>2020. and absf(q.x+608.)<6.:return true
	return false

func step(p:Vector3,yaw:float,damp:float,force:=false) -> String:
	if not force and last_step.distance_to(p)<.552:return ""
	last_step=p
	side=-side
	var shade:=sheltered(p)
	if not shade:feet_wet=maxf(feet_wet-.087,damp)
	else:feet_wet=maxf(0.,feet_wet-.215)
	var wet:=feet_wet>.24
	var pos:=p+Vector3(side*.119,0.,.033).rotated(Vector3.UP,yaw)
	var h:float=deck.floor_at(pos)
	if h==-INF or absf(h-p.y)>.21:return ""
	var l:float=deck.floor_at(pos+Vector3.RIGHT*.08)
	var f:float=deck.floor_at(pos+Vector3.BACK*.08)
	var normal:=Vector3.UP
	if is_finite(l) and is_finite(f) and absf(l-h)<.05 and absf(f-h)<.05:
		normal=Vector3(h-l,.08,h-f).normalized()
	pos.y=h+.017
	var basis:=Basis(Quaternion(Vector3.UP,normal))*Basis(Vector3.UP,yaw-.09*side)
	var trans:=Transform3D(basis,pos)
	marks[foot_index]={"wet":wet,"at":running,"pose":trans}
	wet_steps.multimesh.set_instance_transform(foot_index,trans if wet else MASK)
	dry_steps.multimesh.set_instance_transform(foot_index,MASK if wet else trans)
	foot_index=(foot_index+1)%marks.size()
	step_kinds["wet" if wet else "dry"]+=1
	if shade or (p.z> -28. and p.z< -22. and p.y> -.5):return "board"
	return "wet" if wet else "step"

func _update_feet() -> void:
	for i in marks.size():
		var mark:Dictionary=marks[i]
		if mark.is_empty():continue
		var lifespan:=7.2 if mark.wet else 3.7
		var remaining:=1.-(running-float(mark.at))/lifespan
		var group:=wet_steps if mark.wet else dry_steps
		if remaining<=0.:
			group.multimesh.set_instance_transform(i,MASK)
			marks[i]={}
		elif remaining<.27:
			var pose:Transform3D=mark.pose
			pose.basis=pose.basis.scaled_local(Vector3.ONE*maxf(.002,remaining/.27))
			group.multimesh.set_instance_transform(i,pose)

func _shower(p:Vector3,s:Dictionary,low:bool) -> void:
	var n:=roundi((74. if low else 276.)*s.rain)
	rain.visible=n>0
	sky_count=0
	hidden_canopy=0
	rain_ticks+=1
	rain.multimesh.visible_instance_count=n
	last_shelter=sheltered(p)
	if n==0:return
	rain.position=Vector3(floorf(p.x/3.)*3.,p.y,floorf(p.z/3.)*3.)
	var axis:=Basis(Vector3.FORWARD,-.127+.024*sin(running*1.62))
	var in_town:=absf(p.x)<85. and absf(p.z)<90.
	for i in n:
		var q:=winds[i]
		q.y=fposmod(q.y-running*(7.8+float(i%5)*.418),8.17)
		q.x+=.124*q.y-.33
		var spot:=q+rain.position
		if _covered(spot,in_town) or (spot-p).length_squared()<1.81:
			hidden_canopy+=1
			rain.multimesh.set_instance_transform(i,MASK)
		else:
			sky_count+=1
			rain.multimesh.set_instance_transform(i,Transform3D(axis,q))

func _catch(s:Dictionary,open:PackedFloat32Array) -> void:
	slope_drops.clear()
	outlet_start.clear()
	outlet_end.clear()
	drops_on.clear()
	drops.visible=s.rain>.017
	rings.visible=drops.visible
	for i in town.tips.size():
		var tip:Dictionary=town.tips[i]
		var h:=.471+.327*float(s.jar if i==0 else s.pots[i-1])
		tip.plane.position=tip.jar+Vector3.UP*h
		var lip:Vector3=tip.lip
		var amount:float=open[tip.i]
		var width:float=pool.library["cloth%02d"%(int(tip.i)+1)].traits.width
		var weight:=1.-.4*minf(1.,absf(lip.x/(width*.5)))
		lip.z*=lerpf(.1,1.,amount)
		lip.y=lip.y*lerpf(.36,1.,amount)-s.damp*weight*weight*.154*amount
		var start:Vector3=tip.base+lip.rotated(Vector3.UP,tip.yaw)
		var end:Vector3=tip.plane.position+Vector3.UP*.014
		var dt:=sqrt(maxf(.001,2.*(start.y-end.y)/9.81))
		slope_drops.append(end-start)
		outlet_start.append(start)
		outlet_end.append(end)
		var quantity:=0
		for j in 9:
			var index:int=i*9+j
			var t:=fposmod(running/dt+j*.303+i*.37,1.)
			var at:=start.lerp(end,t)
			at.y=lerpf(start.y,end.y,t*t)
			at.x+=.024*sin(j*3.431)*t
			var scale_y:=.534+t*1.61
			var active:bool=s.rain>(j+.12)/10. and amount>.982
			if active:quantity+=1
			drops.multimesh.set_instance_transform(index,Transform3D(Basis.from_scale(Vector3(1.,scale_y,1.)),at) if active else MASK)
		drops_on.append(quantity)
		for j in 2:
			var life:=fposmod(running*1.42+.5*j+.12*i,1.)
			var r:=.024+life*.284
			var visible:bool=life<.926 and amount>.982 and s.rain>.15
			rings.multimesh.set_instance_transform(i*2+j,Transform3D(Basis.from_scale(Vector3.ONE*r),end) if visible else MASK)

func _tea(s:Dictionary) -> void:
	var at:=Life.FOOD+Vector3.UP*1.184
	if s.stage==3:at=town.caddy.global_position-root.global_position+Vector3.UP*.38
	elif s.stage>=4:at=Life.TEA+Vector3.UP*.953
	for j in 14:
		var t:=fposmod(running*.976+j*.552,1.)
		var off:=Vector3(.019*sin(j*1.291)+.048*t*t,.261*t,.053*cos(2.11*j))
		if s.stage>=4:off.z+=.49 if j%2==0 else -.49
		var place:=at+off
		var sc:=.56*(1.-t)+.11
		steam.multimesh.set_instance_transform(j,Transform3D(Basis(Vector3.UP,j*.72+running*.39).scaled(Vector3.ONE*sc),place))

func update(p:Vector3,s:Dictionary,open:PackedFloat32Array,dt:float,low:bool,force:=false) -> void:
	running+=dt
	if not force and running-last_render<(.062 if low else .033):return
	last_render=running
	_update_feet()
	_shades(s,open)
	_shower(p,s,low)
	var close:=absf(p.x)<86. and absf(p.z)<98.
	if close:
		_catch(s,open)
		_tea(s)
	else:
		rings.visible=false
		drops.visible=false
	steam.visible=close and not low and (s.stage!=3 or town.caddy.visible)
