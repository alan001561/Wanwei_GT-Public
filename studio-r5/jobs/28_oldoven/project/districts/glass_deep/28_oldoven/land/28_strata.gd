extends RefCounted

const Map28=preload("28_routes.gd")
const Mason=preload("28_mason.gd")
const Trails=preload("28_trails.gd")
const SHALE:=Color("625362")
const STEEL:=Color("4c5161")
const KILN:=Color("b86940")
const DUST:=Color("ac7951")
const STONE:=Color("8d7165")
const SLATE:=Color("60616c")
const CLAY:=Color("995b42")
const GRAIN:=Color("bf9359")
const STREAM:=Color("387878")
const OAK:=Color("825137")
const NIGHT:=Color("3a384b")
var map
var contact
var bank
var ground:Node3D
var ornaments:Node3D
var rng:=RandomNumberGenerator.new()
var sectors:Array=[]
var chunks:Array=[]
var fork_cuts:Dictionary={}
var cliffs:Dictionary={}
var weeds:Dictionary={}
var markers:Array=[]
var detail:=false
var bridge_line:Array[Vector3]=[]
var cellar:Node3D

func build(root:Node3D,book,solver,gallery) -> void:
	map=book
	contact=solver
	bank=gallery
	rng.seed=281112
	ground=Node3D.new()
	ground.name="28_峡谷与实路"
	root.add_child(ground)
	ornaments=Node3D.new()
	ornaments.name="28_岩葩与路亭"
	root.add_child(ornaments)
	_hub()
	_overpass()
	for id in map.routes:_road(map.routes[id])
	for k in map.forks:_fork(k)
	_hub_rim()
	_flush_rocks()
	focus(Map28.START,true)

func focus(p:Vector3,force:=false) -> void:
	var limit:=240.0 if detail else 495.0
	for part in sectors:
		var dist:float=part.center.distance_squared_to(p)
		var show:bool=dist<pow(limit+part.r,2.)
		if force or part.node.visible!=show:
			part.node.visible=show
		var on:bool=dist<pow(99.0+part.r,2.)
		if (not part.shapes.is_empty()) and (force or part.live!=on):
			part.live=on
			for shape in part.shapes:
				shape.set_deferred("disabled",not on)

func _sector(node:Node3D,mid:Vector3,r:float) -> void:
	var shapes=node.find_children("*","CollisionShape3D",true,false)
	sectors.append({"node":node,"center":mid,"r":r,"shapes":shapes,"live":true})

func _hub() -> void:
	var ticks:Array=[]
	for n in range(-96,97,2):
		if abs(n)<=56 or n%4==0:ticks.append(n)
	var slab:=Mason.new(contact,Map28.START)
	for i in range(ticks.size()-1):
		for j in range(ticks.size()-1):
			var p:Vector3=_lot(ticks[i],ticks[j])
			var q:Vector3=_lot(ticks[i+1],ticks[j])
			var r:Vector3=_lot(ticks[i+1],ticks[j+1])
			var s:Vector3=_lot(ticks[i],ticks[j+1])
			var x:float=(p.x+r.x)*.5
			var z:float=(p.z+r.z)*.5-4096.0
			var d:float=minf(absf(x-sin(z*.161)*1.29),absf(z+sin(x*.132)*1.37))
			d=minf(d,absf(Vector2(x,z).distance_to(Vector2(-1,-6))-37.75)*1.6)
			var is_site=Map28.site((p+r)*.5)>=0
			var kind:=12
			var near:=smoothstep(1.7,6.35,d)
			var m:=Color("c08d61").lerp(Color("906446"),near)
			var damp:=sin(.21*x+.176*z+cos(.19*z)*1.56)
			m=m.lerp(Color("68585a"),.14+.122*damp)
			if is_site:m=Color("ab7955").lerp(GRAIN,.116+.069*damp)
			if Vector2(x,z).length()<=5.3:
				kind=2
				m=Color("ac886d")
			slab.quad(p,q,r,s,m*rng.randf_range(.969,1.028),kind,"28_clay" if kind==12 else "28_thresher")
	var piece:=slab.commit(ground,bank.material,"晒麦坪")
	chunks.append(piece)
	# 地面窑砖嵌线环绕出生地，主路向四方引出，但不占用脚下碰撞高度。
	var ring:=Mason.new(contact,Map28.START)
	for i in 64:
		var a:=TAU*i/64.
		var b:=TAU*(i+.973)/64.
		var ra:=Vector3(cos(a),0,sin(a))
		var rb:=Vector3(cos(b),0,sin(b))
		var origin:=Map28.START+Vector3.UP*.006
		ring.quad(origin+ra*3.697,origin+ra*4.053,origin+rb*4.053,origin+rb*3.697,KILN if i%4 else GRAIN,1)
		if i%4==0:
			ring.tri(origin+ra*3.684,origin+ra*3.294,origin+rb*3.685,GRAIN,1)
	for i in 54:
		var side:=1 if i%2 else -1
		var mid:=Map28.local(side*(1.93+.21*sin(i*.613)),4.-.829*i)+Vector3.UP*.012
		var dx:=Vector3(.14+.019*sin(i*.5),0,0)
		var dz:=Vector3(0,0,.717)
		ring.quad(mid-dx-dz,mid+dx-dz,mid+dx+dz,mid-dx+dz,KILN.lerp(GRAIN,.23+sin(i)*.13),1)
	ring.commit(ground,bank.material,"日晷嵌砖",129.)

func _lot(x:float,z:float) -> Vector3:
	return Map28.local(x,z,Map28.hub_y(x,z))

func _overpass() -> void:
	# 石拱下东西穿行，上层谷桥南北通车。两头与晒麦坪在同一个 y 收口。
	var core:=Map28.local(62,0)
	var m:=Mason.new(contact,core)
	var last:Vector3
	for j in range(-28,29):
		var z:=j*2.
		var y:=7.22*(1.-smoothstep(10.,56.,absf(z)))
		var mid:=core+Vector3(0,y,z)
		bridge_line.append(mid)
		if j> -28:
			var ax:=Vector3(3.6,0,0)
			m.quad(last-ax,last+ax,mid+ax,mid-ax,STONE*rng.randf_range(.89,1.07),2,"28_viaduct")
			var h:=Vector3.UP*.418
			m.quad(last-ax-h,mid-ax-h,mid+ax-h,last+ax-h,SHALE,2,"",true,Vector3.DOWN)
			for side in [-1,1]:
				var a:Vector3=last+side*ax
				var b:Vector3=mid+side*ax
				m.quad(a-h,b-h,b,a,STONE.darkened(.15),2,"",true,Vector3.RIGHT*side)
				for height in [.53,1.046]:
					m.beam(a+Vector3.UP*height,b+Vector3.UP*height,.113,.112,OAK,0,true)
				if j%2==0:bank.put(ornaments,"post",b,0.,Vector3.ONE,125.)
				contact.box(null,(a+b)*.5+Vector3.UP*.565,Vector3(.228,1.178,2.018),0.,"28_桥栏")
			if y>1.0:
				var slab=contact.box(null,(mid+last)*.5-Vector3.UP*.209,Vector3(7.2,.418,2.),0.,"28_桥底")
				slab.grade=(mid.y-last.y)/2.
				slab.bottom_grade=slab.grade
				slab.walk_top=true
			if absf(z-1.0)>=10.:
				var base:=0.5*(mid+last)
				var h0:=base.y-core.y-.418
				if h0>.0:
					var l:=base-Vector3.UP*(h0*.5+.418)
					var foot=contact.box(null,l,Vector3(6.38,h0,2.0),0.,"28_桥坡")
					foot.grade=(mid.y-last.y)/2.
					for side in [-1,1]:
						var edge:=Vector3.RIGHT*3.19*float(side)
						var u:=last+edge-h
						var v:=mid+edge-h
						m.quad(Vector3(u.x,core.y,u.z),Vector3(v.x,core.y,v.z),v,u,SHALE.lerp(STONE,.69),2,"",true,edge)
					if absf(z-1.0)==11.:
						var stop:=core+Vector3.BACK*signf(z-1.0)*10.
						var width:=Vector3.RIGHT*3.19
						m.quad(stop-width,stop+width,stop+width+Vector3.UP*6.802,stop-width+Vector3.UP*6.802,STONE,2,"",true,Vector3.FORWARD*signf(z-1.))
		last=mid
	for side in [-1,1]:
		var prev:Vector3
		for i in range(25):
			var t:=float(i)*PI/24.
			var now:=core+Vector3(3.277*side,.51+sin(t)*5.656,cos(t)*10.02)
			if i>0:m.beam(prev,now,.577,.815,KILN if i%4==0 else STONE,2,true)
			prev=now
	m.commit(ground,bank.material,"双孔谷桥")

func _cross_section(sec:Dictionary,i:int) -> Dictionary:
	var pts:Array=sec.pts
	var p:Vector3=pts[i]
	var along:float=sec.arc[i]
	var remain:float=sec.length-along
	var forward:Vector3=pts[mini(pts.size()-1,i+1)]-pts[maxi(0,i-1)]
	forward.y=0.
	forward=forward.normalized()
	if sec.gate and remain<50.0:forward=Map28.PORTS[sec.to][1]
	var side:=forward.cross(Vector3.UP)
	var ramp:=smoothstep(8.,55.,minf(along,remain))
	var phase:=along*.013+float(sec.id.unicode_at(0))*2.03
	var half:=6.+ramp*(1.14+.904*sin(phase)+.542*cos(phase*.47))
	var vault:=0.
	if sec.gate:
		vault=1.-smoothstep(23.,79.,remain)
		half=lerpf(half,6.,vault)
	var row:Array[Vector3]=[]
	for k in range(-2,3):
		var q:Vector3=p+side*k*.5*half
		q.y+=ramp*(1.-vault)*float(k*k)*.013*(.355+cos(phase))
		row.append(q)
	var arched:Array[Vector3]=[]
	for station in Map28.PROFILE:
		arched.append(p+side*station.x+Vector3.UP*station.y)
	return {"row":row,"profile":arched,"half":half,"p":p,"side":side,"ramp":ramp,"vault":vault,"remain":remain,"at":along,"phase":phase}

func _road(sec:Dictionary) -> void:
	var rows:=[]
	for i in sec.pts.size():rows.append(_cross_section(sec,i))
	if sec.gate:
		var outer:Dictionary=rows[-1]
		var floor0:Array=outer.row.duplicate()
		var profile0:Array=outer.profile.duplicate()
		var inner:Array=[]
		for f in rows:
			if absf(f.remain-16.0)<.002:inner=f.row.duplicate()
		if outer.side.dot(Map28.edge_axis(sec.to))<0:
			floor0.reverse()
			profile0.reverse()
			inner.reverse()
		var normal:Vector3=(floor0[1]-floor0[0]).cross(inner[0]-floor0[0]).normalized()
		if normal.y<0:normal=-normal
		map.border[sec.to]={"floor":floor0,"profile":profile0,"inner":inner,"normal":normal,"material":"deep_slate_01"}
	var first:=0
	var last:=rows.size()-1
	if map.forks.has(sec.from):
		first=2
		_cut(sec.from,rows[first])
	if map.forks.has(sec.to):
		last-=2
		_cut(sec.to,rows[last])
	var builder=Mason.new(contact,rows[first].p)
	var chunk_start:Vector3=rows[first].p
	var last_stop:float=-287.
	for i in range(first,last):
		var a:Dictionary=rows[i]
		var b:Dictionary=rows[i+1]
		var final_slate:bool=sec.gate and b.remain<30.
		# 吊顶下的最后十六米与接口完全共面。
		var ink:=SLATE if final_slate else DUST.lerp(STONE,.47+sin(a.phase*.33)*.38)
		for k in 4:
			var c:=ink if final_slate else ink*rng.randf_range(.94,1.068)
			builder.quad(a.row[k],a.row[k+1],b.row[k+1],b.row[k],c,2 if final_slate else 12,"deep_slate_01" if final_slate else "28_haul")
		# 过渡带在距边 23 米处完全收成冻结端拱。20 米到边沿用同一断面。
		# 若提前切换，侧槽与拱顶会留下豁口。
		if sec.gate and a.remain<=20.001:
			for l in 6:
				var facing:Vector3=Vector3.DOWN if l not in [0,5] else a.side*(1 if l==0 else -1)
				builder.quad(a.profile[l],b.profile[l],b.profile[l+1],a.profile[l+1],STEEL if l in [0,5] else SHALE,2,"",true,facing)
		else:
			for s in [-1,1]:_wall(builder,a,b,s,i)
		if a.at-last_stop>323.0 and a.remain>130.0 and a.at>83.0:
			_stop(a,sec.id,i)
			last_stop=a.at
		if i==last-1 or i-first>0 and (i-first)%18==0:
			var node=builder.commit(ground,bank.material,"地脉_"+sec.id+"_"+str(i))
			var middle:Vector3=chunk_start.lerp(b.p,.5)
			_sector(node,middle,chunk_start.distance_to(b.p)*.5+39.)
			chunks.append(node)
			chunk_start=b.p
			builder=Mason.new(contact,chunk_start)

func _stratum(row:Dictionary,s:int) -> Array:
	var foot:Vector3=row.row[0 if s<0 else 4]
	var side:Vector3=row.side*s
	var w:float=row.phase+.621*s
	var f:float=row.ramp
	var shelf:float=(2.73+1.651*sin(w*.813))*f
	var open:float=smoothstep(-.291,.655,sin(w*.277))*f
	var high:float=12.3+(9.2+5.8*cos(w*.29))*f
	var points:=[
		foot,
		foot+side*(shelf+.31)+Vector3.UP*(.26+.39*cos(w)-1.8*open),
		foot+side*(shelf+3.34+8.56*open)+Vector3.UP*(1.63+sin(w*1.47)-2.75*open),
		foot+side*(shelf+4.702+9.4*open)+Vector3.UP*(5.732+cos(w*.62)*1.361),
		foot+side*(shelf+4.081+12.4*open)+Vector3.UP*(7.26+sin(w)*1.247),
		foot+side*(shelf+7.332+13.41*open)+Vector3.UP*(high*.717),
		foot+side*(shelf+3.887+9.71*open)+Vector3.UP*(high*.91),
		foot+side*(-.942+7.223*open)+Vector3.UP*high,
		foot+side*(-row.half-1.44)+Vector3.UP*(high+5.863)
	]
	if row.vault>0.:
		var p0:Vector3=row.p+side*6.
		var targets:=[p0,p0+Vector3.UP*.9,p0+Vector3.UP*2.54,p0+Vector3.UP*4.23,p0+Vector3.UP*5.56,p0+Vector3.UP*7.,row.p+side*4.+Vector3.UP*9.,row.p+side*2.+Vector3.UP*9.5,row.p+Vector3.UP*10.]
		for i in range(1,points.size()):points[i]=points[i].lerp(targets[i],row.vault)
	return points

func _wall(builder,a:Dictionary,b:Dictionary,s:int,i:int) -> void:
	var u:=_stratum(a,s)
	var v:=_stratum(b,s)
	var inward:Vector3=-a.side*s
	var colors:=[CLAY,STONE,SHALE,STEEL,KILN.darkened(.24),SHALE,STEEL,NIGHT]
	for k in 8:
		var c:Color=colors[k]*rng.randf_range(.885,1.126)
		builder.quad(u[k],u[k+1],v[k+1],v[k],c,2,"",k<4,inward if k<6 else Vector3.DOWN)
	var damp:bool=sin((a.phase+.621*s)*.277)>.13 and a.ramp>.951 and a.vault<.001
	if damp:
		var a0:Vector3=u[0].lerp(u[1],.53)-Vector3.UP*.328
		var a1:Vector3=u[1].lerp(u[2],.79)
		var b0:Vector3=v[0].lerp(v[1],.53)-Vector3.UP*.328
		var b1:Vector3=v[1].lerp(v[2],.79)
		a1.y=a0.y
		b1.y=b0.y
		builder.stream(a0,a1,b0,b1,STREAM,Color("769f96"),.073,a.at,b.at)
	if a.ramp>.887 and a.vault<.03:
		if (i+s)%3==0:
			var off:Vector3=a.side*s
			var rock_scale:=Vector3(rng.randf_range(2.,4.8),rng.randf_range(4.7,13.4),rng.randf_range(2.,5.7))
			var p:Vector3=u[2]+off*(5.221+rock_scale.x)
			if Map28.START.distance_to(p)>140.:_rock(p,rock_scale,i%3)
		if (i&1)==0:
			_green(u[0]+a.side*s*.173)
		if damp or i%6==2:
			builder.beam(u[0]+Vector3.UP*.097,v[0]+Vector3.UP*.097,.239,.209,STONE,2,true)
			if damp:
				builder.beam(u[0]+Vector3.UP*.673,v[0]+Vector3.UP*.673,.083,.092,OAK,0,true)
				builder.beam(u[0],u[0]+Vector3.UP*.815,.171,.163,OAK,0,true)

func _cut(k:String,row:Dictionary) -> void:
	if not fork_cuts.has(k):fork_cuts[k]=[]
	# 路心至扇面间的平缓口由共同边界连接，逐点用同一个口部。
	fork_cuts[k].append_array(row.row)

func _fork(k:String) -> void:
	var center:Vector3=map.points[k]
	var vertices:Array=fork_cuts[k]
	vertices.sort_custom(func(a,b):return atan2(a.z-center.z,a.x-center.x)<atan2(b.z-center.z,b.x-center.x))
	var m=Mason.new(contact,center)
	for i in vertices.size():
		var a:Vector3=vertices[i]
		var b:Vector3=vertices[(i+1)%vertices.size()]
		# 当两条峡口夹角较大时补弧，留下足够的临界转身半径。
		if a.distance_to(b)>9.:
			var start:=atan2(a.z-center.z,a.x-center.x)
			var finish:=atan2(b.z-center.z,b.x-center.x)
			if finish<start:finish+=TAU
			var prev:=a
			var n:=maxi(2,ceili((finish-start)*4))
			for j in range(1,n+1):
				var ang:=lerpf(start,finish,float(j)/n)
				var dir:=Vector3(cos(ang),0,sin(ang))
				var next:Vector3=center+dir*(18.466+1.26*sin(ang*4.))
				if j==n:next=b
				m.tri(center,prev,next,DUST.lerp(STONE,.13),12,"28_fork")
				m.quad(prev,next,next+dir*3.+Vector3.UP*9.,prev+dir*3.+Vector3.UP*9.,SHALE,2,"",true,-dir)
				_rock(next+dir*5.,Vector3(4.,12.+7.*cos(ang*2.),4.),j%3)
				prev=next
		else:
			m.tri(center,a,b,DUST.lerp(STONE,.19),12,"28_fork")
	var node=m.commit(ground,bank.material,"岔口_"+k)
	_sector(node,center,26.)
	chunks.append(node)
	# 正中只留一枚磨石镶嵌纹，路口始终无硬障碍。
	var bands:=Mason.new(contact,center)
	for j in 30:
		var a:=TAU*j/30.
		var b:=TAU*(j+.948)/30.
		var u:=Vector3(sin(a),0,cos(a))
		var v:=Vector3(sin(b),0,cos(b))
		var p:=center+Vector3.UP*.018
		bands.quad(p+u*3.0,p+v*3.,p+v*3.26,p+u*3.26,GRAIN if j%3 else KILN,1)
	bands.commit(ornaments,bank.material,"磨辐_"+k,135.)

func _stop(row:Dictionary,id:String,index:int) -> void:
	var point:Vector3=row.row[0 if index%2 else 4]
	var u:Vector3=(point-row.p).normalized()
	u.y=0
	var yaw:=atan2(-u.x,-u.z)
	var signpoint:=point-u*1.056
	signpoint.y=contact.pick_floor(signpoint)
	if not signpoint.is_finite():
		signpoint=point-u*.99
	var station:=Node3D.new()
	station.name="28_路歇_"+id+"_"+str(index)
	ornaments.add_child(station)
	bank.put(station,"way",signpoint,yaw,Vector3.ONE,107.)
	contact.box(station,signpoint+Vector3.UP*1.312,Vector3(.397,2.626,.397),yaw,"28_路桩")
	var tangent:=u.cross(Vector3.UP).normalized()
	var code:int=map.camps.size()
	var article:=code%7
	var ornament:String=["k23","sheaf","barrel","brazier","broken","k22","yoke"][article]
	var side:=signpoint+tangent*1.69
	side.y=contact.pick_floor(side)
	if not side.is_finite():
		side=signpoint-tangent*1.69
		side.y=contact.pick_floor(side)
	if side.is_finite():
		var obj:MeshInstance3D=bank.put(station,ornament,side,yaw,Vector3.ONE,77.,true)
		var bounds:=obj.get_aabb()
		contact.box(station,side+bounds.get_center().rotated(Vector3.UP,yaw),bounds.size,yaw,"28_路歇")
	var order:=0
	for t in map.camps:
		if t.edge==id:order+=1
	if order==0:Trails.landmark(station,contact,bank,row,id)
	var camp:=Trails.inscription(id,order,article)
	camp.merge({"id":"28_oldoven_stop_%02d"%code,"position":signpoint,"kind":"rest","edge":id,"path":row.p,"ornament":ornament})
	map.camps.append(camp)
	_sector(station,signpoint,21.)

func _rock(position:Vector3,size:Vector3,kind:int) -> void:
	if absf(position.x)+size.length()>=2048. or absf(position.z-4096.)+size.length()>=2048.:return
	var cell=Vector2i(floori(position.x/193.),floori(position.z/193.))
	var key:=Vector3i(cell.x,kind,cell.y)
	if not cliffs.has(key):cliffs[key]=[]
	var transform:=Transform3D(Basis(Vector3.UP,rng.randf_range(-PI,PI)).scaled(size),position)
	cliffs[key].append(transform)
	if absf(position.x)<108. and absf(position.z-4096.)<108. and absf(position.y-Map28.START.y)<2.:
		contact.rock(ground,transform*bank.get_form("rock"+str(kind)).get_faces(),Map28.START.y)

func _green(p:Vector3) -> void:
	var key=Vector2i(floori(p.x/140.),floori(p.z/140.))
	if not weeds.has(key):weeds[key]=[]
	for j in range(4):
		var tr:=Transform3D(Basis(Vector3.UP,rng.randf_range(-PI,PI)).scaled(Vector3.ONE*rng.randf_range(.77,1.23)),p+Vector3(rng.randf_range(-.41,.41),-.026,rng.randf_range(-.48,.48)))
		weeds[key].append(tr)

func _flush_rocks() -> void:
	for key in cliffs:bank.cluster(ornaments,"rock"+str(key.y),cliffs[key],505.,false)
	for key in weeds:bank.cluster(ornaments,"fern",weeds[key],65.,true)

func _hub_rim() -> void:
	var m:=Mason.new(contact,Map28.START)
	for edge in 4:
		var out:=Vector3.FORWARD.rotated(Vector3.UP,edge*PI*.5)
		var tangent:=out.cross(Vector3.UP)
		for side in [-1,1]:
			var prev:Array=[]
			for i in range(17):
				var t:=6.+90.*float(i)/16.
				var toe:Vector3=Map28.START+out*96.+tangent*t*side
				var z:float=24.+8.*sin(t*.085+edge)+8.*cos(t*.197+side)
				var row:=[toe,toe+out*(3.65+1.313*sin(t*.3))+Vector3.UP*4.8,toe+out*5.067+Vector3.UP*z,toe-out*(6.+4.*sin(t*.111))+Vector3.UP*(z+12.),toe-out*(21.+5.71*cos(t*.09))+Vector3.UP*(z+20.)]
				if i>0:
					for j in 4:
						m.quad(prev[j],row[j],row[j+1],prev[j+1],Color("664d52").darkened(.078*j),2,"",j<2,-out)
				if i%3==1 and t>14.:
					var size:=Vector3(4.7+rng.randf()*3.924,z*1.15,5.12)
					_rock(toe-out*1.268,size,(edge+i)%3)
					_green(toe-out*4.757)
				prev=row
	# 大裂隙的两侧顶板。井口留天光，低处仍能仰见崖腹。
	for s in [-1,1]:
		for j in range(14):
			var z:=j*13.-89.
			var a:Vector3=Map28.START+Vector3(s*(22.+sin(j*.891)*9.),62.+cos(j*.524)*10.,z)
			var b:Vector3=Map28.START+Vector3(s*(22.+sin((j+1)*.891)*9.),62.+cos((j+1)*.524)*10.,z+13.)
			m.quad(a,b,b+Vector3(s*71.,-19.,0),a+Vector3(s*71.,-19.,0),NIGHT.lightened(.08),2,"",false,Vector3.DOWN)
			if j%3==1:_rock(a-Vector3.UP*6.,Vector3(6.,9.172,8.),j%3)
	m.commit(ground,bank.material,"麦穹")
