extends RefCounted

const T=preload("39_topology.gd")
const Mason=preload("39_masonry.gd")
var data
var lib
var root:Node3D
var chunks:Dictionary={}
var collisions:Dictionary={}
var cliff_shapes:Dictionary={}
var seams:Dictionary={}
var gate_solids:Dictionary={}
var gate_stops:Dictionary={}
var land_meshes:Dictionary={}
var details:Node3D
var _stone_count:=0
var _cornice_count:=0

func build(parent:Node3D,topology,library) -> void:
	data=topology
	lib=library
	root=Node3D.new()
	root.name="39_泉脉与岩层"
	parent.add_child(root)
	details=Node3D.new()
	details.name="39_可拆路肩"
	root.add_child(details)
	_floors()
	for trail in data.links:
		_passage(trail)
	for key in data.pads:
		_vault(key)
	for id in T.GATES:
		_terminus(id)
	_forge()

func _chunk(p:Vector3):
	var key:=T.address(p)
	if not chunks.has(key):
		chunks[key]=Mason.new(Vector3(key.x*256.-16384.+128.,-260.,key.y*256.-16384.+128.))
	return chunks[key]

func _store(target:Dictionary,a:Vector3,b:Vector3,c:Vector3,owner:=Vector3.INF) -> void:
	var cell:=T.address((a+b+c)/3. if not owner.is_finite() else owner)
	if not target.has(cell):target[cell]=PackedVector3Array()
	var points:PackedVector3Array=target[cell]
	points.append(a)
	points.append(b)
	points.append(c)

func _wall(a:Vector3,b:Vector3,c:Vector3,d:Vector3) -> void:
	_store(cliff_shapes,a,b,c)
	_store(cliff_shapes,a,c,d)

func _floors() -> void:
	var segment_index:Dictionary={}
	for face in data.triangles:
		var a:Vector3=face[0]
		var b:Vector3=face[1]
		var c:Vector3=face[2]
		var title:String=face[4]
		var mid:=(a+b+c)/3.
		var owner:=mid
		var mat:="paving"
		if data.pads.has(title):
			owner=data.pads[title].p
			if title in ["W2","E1","SE","SW"]:mat="paving_wet"
		else:
			var line:Dictionary=data.by_name[title]
			# 保持同一横断面的八片三角形在同一个物理网格内，避免地址边界沿路心切开斜坡。
			var part_i:int=segment_index.get(title,0)
			var seg:=floori(part_i/8.)
			segment_index[title]=part_i+1
			owner=(line.pts[seg]+line.pts[seg+1])*.5
			if line.style=="under":mat="paving_wet"
			if line.style=="bridge":mat="porous"
			if line.style=="rock":
				var end:Vector3=T.GATES[line.mouth][0]
				if mid.distance_to(end)<33.:mat="deep_slate_01"
			# 仅外带使用碎岩层理，路心保持连续的步石纹理。
			if mat!="deep_slate_01":
				var i:=0
				var min_d:=INF
				for idx in range(line.pts.size()):
					var d:float=line.pts[idx].distance_squared_to(mid)
					if d<min_d:
						min_d=d
						i=idx
				var profile:Dictionary=line.sections[i]
				var dx:float=(mid-profile.p).dot(profile.r)
				if absf(dx)>profile.w*.53:mat="wet" if dx>0 else "bluestone"
		_chunk(mid).floor_tri(mat,a,b,c,3.12 if mat.begins_with("paving") else 3.72)
		_store(collisions,a,c,b,owner)

func _section(line:Dictionary,section:Dictionary,idx:int) -> Array[Vector3]:
	var p:Vector3=section.p
	var side:Vector3=section.r
	var w:float=section.w
	var out:Array[Vector3]=[]
	if section.locked:
		for q in T.PROFILE:out.append(p+side*q.x+Vector3.UP*q.y)
		return out
	var s:float=section.s
	var phase:float=line.number*1.42
	var wave:float=sin(s*.058+phase)+.33*sin(s*.132+phase*.413)
	var roof:float=13.86+3.13*wave
	if line.style=="court":roof+=5.6
	if line.style=="stream":roof+=2.55
	if idx==0 or idx==line.sections.size()-1:roof=14.
	var extra:=1.885+.635*sin(s*.037+phase)
	out.assign([p-side*w,p-side*(w+extra*.37)+Vector3.UP*(roof*.59),
		p-side*(w*.735+extra*.16)+Vector3.UP*(roof*.883),
		p+side*(wave*.635)+Vector3.UP*roof,
		p+side*(w*.65+extra*.44)+Vector3.UP*(roof*.878),
		p+side*(w+extra*.3)+Vector3.UP*(roof*.497),
		p+side*w])
	return out

func _passage(line:Dictionary) -> void:
	var prev:Array[Vector3]=[]
	var rail:bool=line.style in ["bridge","under"]
	var style:String=line.style
	var prev_s:Dictionary={}
	for i in range(line.sections.size()):
		var sc:Dictionary=line.sections[i]
		var section:=_section(line,sc,i)
		var p:Vector3=sc.p
		var side:Vector3=sc.r
		if i>0:
			var mid:Vector3=(p+prev_s.p)*.5
			var stone=_chunk(mid)
			var real_gate:bool=prev_s.locked and sc.locked
			if not rail:
				for j in range(6):
					var normal:Vector3=mid-(section[j]+section[j+1]+prev[j]+prev[j+1])*.25
					var m:String=["rock","bluestone","darkrock","rock","darkrock","wet"][j]
					if real_gate:m="deep_slate_01"
					stone.quad(m,prev[j],section[j],section[j+1],prev[j+1],normal,3.18,prev_s.s/3.18)
					_wall(prev[j],section[j],section[j+1],prev[j+1])
				if not prev_s.locked and not sc.locked:
					for s in [-1,1]:
						_sediment(stone,prev_s,sc,s,i,line.number)
			else:
				_bridge(stone,prev_s,sc,style,i)
			if not sc.locked:
				for signum in [-1,1]:
					var u:Vector3=prev_s.p+prev_s.r*signum*prev_s.w*.51
					var v:Vector3=p+side*signum*sc.w*.51
					var ua:Vector3=u+prev_s.r*signum*.161
					var vb:Vector3=v+side*signum*.161
					var up:=Vector3.UP*.022
					stone.quad("ochre" if signum==1 else "porous",u+up,v+up,vb+up,ua+up,Vector3.UP,1.2)
					stone.quad("cast",u,u+up,v+up,v,-side*signum,1.44)
					if signum>0 and style in ["stream","court","rock"]:
						_channel(stone,prev_s,sc)
			if not sc.locked and not rail and (i%5==2 or i==1):
				_ribs(stone,section,side,p,line.number+i)
		if not sc.locked and i>0 and i<line.sections.size()-1:
			var spacing:int=4 if style=="rock" else 3
			var sgn:int=1 if i%(2*spacing)==1 else -1
			if i%spacing==1 and (line.mouth=="" or p.distance_to(T.GATES[line.mouth][0])>25.):
				var base:Vector3=p+side*(sc.w-1.41)*sgn
				var y:float=data.floor_y(base)
				if is_finite(y):
					base.y=y
					_lamp(base)
			if not rail and i%3!=0 and (line.mouth=="" or p.distance_to(T.GATES[line.mouth][0])>28.):
				var foot:Vector3=p-side*(sc.w-.846)
				var floor_height:float=data.floor_y(foot)
				if is_finite(floor_height):
					foot.y=floor_height
					lib.place(details,"outcrop%d"%((i+line.number)%3),foot,i*1.87,15.,"矿脊",true)
					lib.place(details,"reeds",foot+side*.423,i*.819,13.,"灯心草",true)
		if sc.locked and (i==line.sections.size()-1 or not prev_s.get("locked",false)):
			var along:Vector3=T.GATES[line.mouth][2]
			var edge:Array=section.duplicate()
			var deck:Array=sc.across.duplicate()
			if side.dot(along)<0.:
				edge.reverse()
				deck.reverse()
			if not seams.has(line.mouth):seams[line.mouth]={}
			var kind:="end" if i==line.sections.size()-1 else "approach"
			seams[line.mouth][kind]={"floor":deck,"arch":edge,"normal":Vector3.UP,"material":"deep_slate_01","p":p}
		prev=section
		prev_s=sc

func _lamp(p:Vector3) -> void:
	lib.place(root,"pier",p,0.,22.,"路标座")
	lib.place(root,"lantern",p+lib.hook("pier","Lamp"),0.,31.,"归灯")
	lib.lamp(root,p+Vector3.UP*1.216,Color("ffc67a"),6.82,2.78,.47)
	data.solid(p,Vector3(.799,1.589,.799),0.,"归灯","",true)

func _sediment(b,a:Dictionary,c:Dictionary,s:int,idx:int,k:int) -> void:
	var dir:Vector3= -c.r*s
	var m:Vector3=a.p+a.r*a.w*s
	var n:Vector3=c.p+c.r*c.w*s
	for j in 3:
		var ya:=.33+j*1.28+.35*sin(a.s*.114+k+j*1.612)
		var yb:=.33+j*1.28+.35*sin(c.s*.114+k+j*1.612)
		var thickness:=.194+.11*j+.089*(1+cos(idx*.413+j))
		var start:=m+Vector3.UP*ya
		var end:=n+Vector3.UP*yb
		var out_a:Vector3=start-a.r*s*(.361+.211*sin(a.s*.211+j))
		var out_b:Vector3=end-c.r*s*(.361+.211*sin(c.s*.211+j))
		var top:=Vector3.UP*thickness
		var mat:String=["wet","porous","rock","ochre","darkrock"][(idx/7+j+k)%5]
		b.quad(mat,out_a,out_b,out_b+top,out_a+top,dir,2.84)
		b.quad(mat,out_a+top,out_b+top,end+top-dir*1.12,start+top-dir*1.12,Vector3.UP,2.39)
		b.quad("darkrock",out_a,out_b,end-dir*1.12,start-dir*1.12,Vector3.DOWN,2.81)

func _channel(b,a:Dictionary,c:Dictionary) -> void:
	var u:Vector3=a.p+a.r*(a.w-.821)
	var v:Vector3=c.p+c.r*(c.w-.821)
	var up:=Vector3.UP
	for x in [0.,.521]:
		var k:Vector3=u+a.r*x
		var l:Vector3=v+c.r*x
		b.quad("wet",k,k+up*.123,l+up*.123,l,-a.r,1.2)
		b.quad("tufa",k+up*.123,k+a.r*.09+up*.123,l+c.r*.09+up*.123,l+up*.123,up,1.64)
	b.quad("lake",u+a.r*.092+up*.08,v+c.r*.092+up*.08,v+c.r*.52+up*.08,u+a.r*.52+up*.08,up,.96)

func _ribs(b,points:Array,side:Vector3,p:Vector3,k:int) -> void:
	var dir:=side.cross(Vector3.UP)
	for j in range(6):
		var a:Vector3=points[j]
		var c:Vector3=points[j+1]
		var inward:Vector3=(p-(a+c)*.5).normalized()
		var u:=a+inward*.175
		var v:=c+inward*.175
		b.rod("porous" if k%3==0 else "bluestone",u,v,.246,7)
		if j==2 or j==3:b.rod("oxidized",u+inward*.202,v+inward*.202,.065,6)
		if j in [0,5]:
			var foot:Vector3=a if j==0 else c
			b.rod("wet",foot+inward*.166,foot+inward*.175+Vector3.UP*.745,.506,8,.421)
			b.rod("ochre",foot+inward*.173+Vector3.UP*.68,foot+inward*.173+Vector3.UP*.789,.465,8)
	if k%2==0:
		b.rod("cast",points[3]+dir*.017,points[3]+Vector3.DOWN*.738,.028,5)
		lib.place(root,"lantern",points[3]+Vector3.DOWN*1.371,.0,25.,"拱心")

func _bridge(b,a:Dictionary,c:Dictionary,kind:String,idx:int) -> void:
	var up:=Vector3.UP
	var depth:=1.261 if kind=="bridge" else .627
	for s in [-1,1]:
		var u:Vector3=a.p+a.r*a.w*s
		var v:Vector3=c.p+c.r*c.w*s
		b.quad("bluestone",u,v,v-up*depth,u-up*depth,a.r*s,2.83)
		b.rod("timber",u+up*.879,v+up*.879,.082,7)
		b.rod("timber",u+up*.367,v+up*.367,.053,6)
		b.rod("cast",u,v,.126,7)
		_wall(u,v,v+up*1.14,u+up*1.14)
		var steps:=maxi(1,ceili(u.distance_to(v)/2.9))
		for j in steps:
			var f:=u.lerp(v,float(j)/steps)
			b.rod("porous",f,f+up*1.079,.118,7,.098)
			b.rod("rubbed",f+up*.969,f+up*1.131,.137,7,.073)
		if kind=="bridge" and absf(v.z-T.BASE.z+130.)>16. and idx%2==0:
			b.rod("rock",v-up*37.,v-up*.401,1.88,8,.741)
			b.rod("tufa",v-up*2.7,v-up*1.177,.878,8,1.387)
		if kind=="under" and idx%3==0:
			b.rod("wet",v-up*20.,v-up*.438,1.48,7,.58)
	b.quad("darkrock",a.a-up*depth,c.a-up*depth,c.b-up*depth,a.b-up*depth,Vector3.DOWN,3.1)

func _vault(key:String) -> void:
	var deck:Dictionary=data.pads[key]
	var c:Vector3=deck.p
	var h:Vector2=deck.half
	var stone=_chunk(c)
	var high:float=37. if key=="H" else 26.+float(key.unicode_at(0)%5)
	for side in [Vector3.BACK,Vector3.RIGHT,Vector3.FORWARD,Vector3.LEFT]:
		var along:Vector3=Vector3.RIGHT if absf(side.z)>.5 else Vector3.BACK
		var edge:float=h.y if absf(side.z)>.5 else h.x
		var extent:float=h.x if absf(side.z)>.5 else h.y
		var origin:Vector3=c+side*edge
		var stops:Array[float]=[-extent,extent]
		var opening:=INF
		for port in deck.ports:
			var point:Vector3=port
			if absf((point-origin).dot(side))<.002:
				opening=(point-origin).dot(along)
				stops.append(opening-6.)
				stops.append(opening+6.)
		stops.sort()
		for i in range(1,stops.size()):
			var lo:float=stops[i-1]
			var hi:float=stops[i]
			var is_path:=absf((lo+hi)*.5-opening)<.1
			var n:=maxi(3,ceili((hi-lo)/3.9))
			for k in range(n):
				var aa:=lerpf(lo,hi,float(k)/n)
				var bb:=lerpf(lo,hi,float(k+1)/n)
				var left:=_wall_line(origin+along*aa,c,side,high,is_path,aa,extent)
				var right:=_wall_line(origin+along*bb,c,side,high,is_path,bb,extent)
				for j in range(left.size()-1):
					var material:String=["wet","rock","porous","rock","bluestone","darkrock","rock","darkrock","bluestone","darkrock"][j]
					if j<6 and is_path:continue
					var l:Vector3=left[j]
					var r:Vector3=right[j]
					var u:Vector3=right[j+1]
					var v:Vector3=left[j+1]
					var nrm:Vector3= -side if j<6 else (Vector3.DOWN-side*.568).normalized()
					stone.quad(material,l,r,u,v,nrm,3.42,left[j].y*.13)
					if j<4:_wall(l,r,u,v)
				if not is_path and k%2==0:
					var o:Vector3=(left[0]+right[0])*.5
					var tall:float=4.626+2.429*sin(o.x*.189+o.z*.083)
					stone.rod("bluestone",o-side*.534,o-side*.298+Vector3.UP*tall,1.681,7,.896)
					stone.rod("porous",o-side*.489+Vector3.UP*(tall-.388),o-side*.298+Vector3.UP*tall,1.022,8,.819)
					data.solid(o-side*.534,Vector3(3.36,tall,3.36),0.,"岩柱","",true)
					lib.place(details,"reeds",o-side*2.116,o.z,16.,"泉蕨",true)
				if not is_path and k%3==1:
					var apex:Vector3=left[7]
					stone.rod("wet",apex,apex+Vector3.DOWN*(2.7+1.411*sin(apex.x)),.49,6,.059)
		if is_finite(opening):
			var mid:=origin+along*opening
			for s in [-1,1]:
				var foot:Vector3=mid+along*s*6.
				var rim:Vector3=mid+along*s*4.58+Vector3.UP*11.83
				stone.rod("rock",foot,foot+Vector3.UP*9.24,.763,8,.932)
				stone.rod("bluestone",foot+Vector3.UP*8.36,rim,1.,8,1.45)
				stone.rod("rock",rim,mid+Vector3.UP*14.31,1.49,7,1.039)
				data.solid(foot,Vector3(1.64,8.31,1.64),0.,"巷口岩肩","",true)
				# 穹顶内缘和通廊端面的差异用楔形层岩填实，避免抬头见缝。
				var c1:Vector3=mid+along*s*6.+Vector3.UP*14.4
				var c2:Vector3=mid+Vector3.UP*14.4
				stone.quad("darkrock",foot+Vector3.UP*8.82,rim,c2,c1,-side,3.27)
	# 远处另有第二层封岩，留出偏心天井，光线从上层竖井透入。
	for j in 30:
		var a:=TAU*j/30.
		var b:=TAU*(j+1)/30.
		var u:=Vector3(sin(a),0,cos(a))
		var v:=Vector3(sin(b),0,cos(b))
		var start:=c+Vector3.UP*(high-3.)
		var top:=c+Vector3(2.97,high+15.3,-4.622)
		stone.quad("darkrock",start+u*19.,start+v*19.,top+v*11.,top+u*11.,-u+Vector3.DOWN,5.58)

func _wall_line(p:Vector3,c:Vector3,side:Vector3,high:float,_opening:bool,k:float,extent:float) -> Array[Vector3]:
	var length_factor:=1.-pow(absf(k)/extent,4.)
	var r:=length_factor*(.55*sin(p.x*.67+p.z*.281)+.32*cos(p.x*.317-p.z*.47))
	var result:Array[Vector3]=[p,p+side*r*.32+Vector3.UP*(.54+.19*r),
		p+side*(.316*r-.15*length_factor)+Vector3.UP*(.782+.217*r),
		p+side*(.62*r-.118*length_factor)+Vector3.UP*(.973+.23*r),
		p+side*(.83*r+.68*length_factor)+Vector3.UP*(5.317+1.434*r),
		p+side*(1.384*r-.119*length_factor)+Vector3.UP*(9.686+2.063*r),
		p+Vector3.UP*14.22]
	var delta:=p-c
	for item in [[.916,.64],[.732,.816],[.587,.937],[.438,1.]]:
		result.append(c+delta*(item[0]+.046*r)+Vector3.UP*(high*item[1]+1.95*r))
	return result

func _terminus(id:String) -> void:
	var g:Array=T.GATES[id]
	var p:Vector3=g[0]-g[1]*10.
	var side:Vector3=g[2]
	var yaw:=atan2(-g[1].x,-g[1].z)
	var end:=Node3D.new()
	end.name="39_旅途终点_"+id
	root.add_child(end)
	end.position=p
	end.rotation.y=yaw
	var b=Mason.new()
	for j in [-1,1]:
		var x:float=j*4.948
		b.rod("bluestone",Vector3(x,0,0),Vector3(x,.49,0),.353,8,.269)
		b.rod("cast",Vector3(x,.43,0),Vector3(x,2.296,0),.168,10,.129)
		b.rod("rubbed",Vector3(x,2.21,0),Vector3(x,2.368,0),.251,10,.211)
		lib.place(end,"lantern",Vector3(x,2.362,0),.0,41.,"渡灯")
		for k in 10:
			var u:float=k/10.
			var v:float=(k+1)/10.
			b.rod("plait",Vector3(x*u,1.12+.44*u*u,0),Vector3(x*v,1.12+.44*v*v,0),.046,6)
	b.slab("lacquer",Vector3(0,.905,0),Vector3(3.13,.69,.133),0.,.046)
	b.slab("gilt",Vector3(0,1.525,.006),Vector3(3.08,.04,.141),0.,.009)
	b.finish(end,lib,"绳界_"+id,120.)
	lib.sign_text(end,Vector3(0,1.249,.081),0.,"本程至此 · 循灯回宫",.244,47.)
	data.solid(p+g[1]*.27,Vector3(12.,2.478,.54),yaw,"界绳",id)
	gate_stops[id]=end

func _forge() -> void:
	for key in chunks:
		var b=chunks[key]
		land_meshes[key]=b.finish(root,lib,"岩廊_%02d_%02d"%[key.x,key.y],457.)
		_stone_count+=b.tri_count
	for store in [collisions,cliff_shapes]:
		var deck:bool=is_same(store,collisions)
		for key in store:
			var arr:PackedVector3Array=store[key]
			if arr.size()==0:continue
			var center:Vector3=arr[0]
			var inner:=PackedVector3Array()
			for pt in arr:inner.append(pt-center)
			var mesh:=ConcavePolygonShape3D.new()
			mesh.backface_collision=true
			mesh.set_faces(inner)
			var body:=StaticBody3D.new()
			body.name="39_%s_%02d_%02d"%["路面" if deck else "封岩",key.x,key.y]
			body.position=center
			body.collision_layer=1 if deck else 2
			body.collision_mask=0
			var part:=CollisionShape3D.new()
			part.name="39_同剖面"
			part.shape=mesh
			body.add_child(part)
			root.add_child(body)

func install_solids() -> void:
	var groups:Dictionary={}
	for entry in data.obstacles:
		var index:String=str(T.address(entry.at)) if entry.gate=="" else entry.gate
		if not groups.has(index):
			var node:=StaticBody3D.new()
			node.name="39_阻挡_"+index
			node.position=entry.at
			node.collision_layer=2
			node.collision_mask=0
			root.add_child(node)
			groups[index]=node
			if entry.gate!="":gate_solids[entry.gate]=node
		var g:StaticBody3D=groups[index]
		var shape:=CollisionShape3D.new()
		shape.name="39_"+entry.key+"_"+str(g.get_child_count())
		if entry.round:
			var cyl:=CylinderShape3D.new()
			cyl.radius=entry.size.x*.5
			cyl.height=entry.size.y
			shape.shape=cyl
		else:
			var box:=BoxShape3D.new()
			box.size=entry.size
			shape.shape=box
		shape.position=entry.at-g.position+Vector3.UP*entry.size.y*.5
		shape.rotation.y=entry.turn
		g.add_child(shape)

func set_gate(id:String,enabled:bool) -> void:
	if not gate_stops.has(id):return
	gate_stops[id].visible=not enabled
	gate_solids[id].collision_layer=0 if enabled else 2

func check_seams(observed:Dictionary={}) -> Array[String]:
	var issues:Array[String]=[]
	var active:Dictionary=seams if observed.is_empty() else observed
	for id in T.GATES:
		var reference:Array=T.GATES[id]
		for s in ["end","approach"]:
			var origin:Vector3=reference[0]-reference[1]*(16. if s=="approach" else 0.)
			var sample:Dictionary=active.get(id,{}).get(s,{})
			if sample.is_empty():
				issues.append(id+"."+s+" 缺剖面")
				continue
			for key in ["floor","arch"]:
				var count:int=5 if key=="floor" else 7
				if sample.get(key,[]).size()!=count:
					issues.append(id+"."+s+"."+key+" 点数异常")
					continue
				for k in range(count):
					var uv:Vector2=Vector2(T.OFFSETS[k],0) if key=="floor" else T.PROFILE[k]
					var expect:Vector3=origin+reference[2]*uv.x+Vector3.UP*uv.y
					var actual:Vector3=sample[key][k]
					var diff:=actual-expect
					if diff.length()>.0002:
						issues.append("%s.%s.%s[%d] 偏差毫米 (%.5f,%.5f,%.5f)"%[id,s,key,k,diff.x*1000.,diff.y*1000.,diff.z*1000.])
			if sample.normal!=Vector3.UP:issues.append(id+"."+s+" 法线异常")
			if sample.material!="deep_slate_01":issues.append(id+"."+s+" 材质异常")
	return issues
