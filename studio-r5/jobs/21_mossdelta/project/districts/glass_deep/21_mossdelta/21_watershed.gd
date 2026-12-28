extends RefCounted
## 渡口地形与边口。河床同剖分，水面由相同顶点计算，所有网格使用局部坐标。
const Land = preload("21_land.gd")
const Kit = preload("21_mesh.gd")
const R := Land.R
const N := Land.N
var land
var base:Node3D
var solid:ShaderMaterial
var river:ShaderMaterial
var falls:ShaderMaterial
var mist:ShaderMaterial
var slate:ShaderMaterial
var stops := {}
var ends := {}
var path_meshes := {}
var basins := []
var terrain_meshes := []
var fall_positions := []
var lanterns := []
var distant := []
var lod := false
var camera_point := Vector3.ZERO

func build(host:Node3D,ground,materials:Dictionary) -> void:
	base=host
	land=ground
	solid=materials.craft
	river=materials.river
	falls=materials.falls
	mist=materials.mist
	slate=materials.slate
	_valley()
	_streams()
	_crags()
	_falls()
	_bridges()
	for id in Land.GATES: _road(id)

func _valley() -> void:
	var ground := Kit.new()
	var base_look := Color("64856a")
	var sand := Color("dec78f")
	var shingle := Color("668581")
	var moss := Color("307e6d")
	var clay := Color("987556")
	var path := Color("be9c72")
	for z in range(-R,R+1):
		var xx := [Land.axis(0,z),Land.axis(1,z),Land.axis(2,z)]
		var ww := [Land.width(0,z),Land.width(1,z),Land.width(2,z)]
		for x in range(-R,R+1):
			var y:float = land.gv(x,z)
			var i := Land.channel(x)
			var dist:float = absf(x-xx[i])
			var water := Land.waterline(i,z,false)-y if dist<ww[i]*2.1 else -4.0
			var dx:float = land.gv(maxi(-R,x-1),z)-land.gv(mini(R,x+1),z)
			var dz:float = land.gv(x,maxi(-R,z-1))-land.gv(x,mini(R,z+1))
			var n := Vector3(dx,2.0,dz).normalized()
			var flecks:float = land.noise.get_noise_2d(x*3.25,z*3.25)
			var blot:float = land.noise.get_noise_2d(x*1.2,z*.75)
			var c := base_look.lerp(moss,clampf(.38+blot+.2*flecks,0.,1.))
			c=c.lerp(clay,.09+.45*smoothstep(.12,.53,flecks))
			c=c.lerp(shingle,smoothstep(.10,.29,1.0-n.y))
			var shore := smoothstep(-1.1,-.17,water+blot*.28)
			var gravel := shingle.lerp(sand,.28+.42*flecks)
			if i==1 and absf(z+36)<9: gravel=gravel.lerp(sand,.86)
			gravel=gravel.lerp(sand,.74*Land.ford(x,z))
			c=c.lerp(gravel,shore)
			var path_d := minf(absf(x-24.0-2.9*sin(z*.08))+maxf(0.0,z-6.0)+maxf(0.0,-z-60.0),absf(x-32)+maxf(0.0,64.0-absf(z)))
			path_d=minf(path_d,absf(z+36.0)+maxf(0.,25.-x))
			path_d = minf(path_d,Vector2(x,clampf(z,-150.,0.)+maxf(0.,z-8.)).length()*.44)
			c=c.lerp(path,.89*(1.0-smoothstep(.9,2.22,path_d+flecks*.47))*(1.0-shore))
			c*=clampf(.94+.13*blot+.07*flecks,.61,1.08)
			c.a=11./15.
			var k := ground.dot3(Vector3(x,y,z),n,c,Vector2(water,shore))
			if x>-R and z>-R: ground.cell(k-N-1,k-N,k,k-1)
	var tile := ground.mount(base,"21_洄泽冲积床",solid,true)
	terrain_meshes.append(tile)

func _streams() -> void:
	for i in range(3):
		var m := Kit.new()
		var from_x := [-98,-24,46][i] as int
		var to_x := [-39,30,99][i] as int
		var lookup := {}
		for z in range(-R,R):
			var cx := Land.axis(i,z)
			var w := Land.width(i,z)
			var h := Land.waterline(i,z,false)
			for x in range(maxi(from_x,floori(cx-w*2.1)),mini(to_x,ceili(cx+w*2.1))):
				var lowest := minf(land.gv(x,z),land.gv(x+1,z))
				lowest=minf(lowest,minf(land.gv(x,z+1),land.gv(x+1,z+1)))
				if lowest>h+.42: continue
				var quad := PackedInt32Array()
				for p in [Vector2i(x,z),Vector2i(x+1,z),Vector2i(x+1,z+1),Vector2i(x,z+1)]:
					var index:int = p.y*1024+p.x
					if not lookup.has(index):
						var wh := Land.waterline(i,p.y,false)
						var u:float = p.x-Land.axis(i,p.y)
						var seep := Land.basin(i,p.y)*smoothstep(0,7,absf(u))
						lookup[index]=m.dot3(Vector3(p.x,wh,p.y),Vector3(0,1,.012).normalized(),Color.WHITE,Vector2(u,p.y))
						m.uv2.append(Vector2(wh-land.gv(p.x,p.y),seep))
					quad.append(lookup[index])
				m.cell(quad[0],quad[1],quad[2],quad[3])
		var water := m.mount(base,["21_青根汊","21_碧须汊","21_照苇汊"][i],river)
		water.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		water.extra_cull_margin=.5
		basins.append(water)

func _crags() -> void:
	# 层理在四壁连续；三处出泽洞口从边缘向内收拢，保留精确空隙。
	var walls := Kit.new()
	var root := Kit.new()
	var mass := Kit.tone("486562",12)
	for side in range(4):
		var outward:Vector3 = [Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK,Vector3.LEFT][side]
		var tangent := Vector3.BACK if side==0 or side==3 else Vector3.RIGHT
		var opening:float = [-36.,32.,32.,-650.][side]
		var last := []
		for offset in range(-144,145,2):
			var p:Vector3 = outward*R+tangent*offset
			var y:float = land.gv(roundi(p.x),roundi(p.z))
			var near_gate := 1.0-smoothstep(6,18,absf(offset-opening))
			var ledge := 10.0+near_gate*.7
			var h:float = 63.+18.*cos(offset*.057+side)+9.1*sin(offset*.132+side)+land.noise.get_noise_2d(p.x,p.z)*20.
			if side==1: h=maxf(h,54.)
			var ridge := sin(offset*.16+side)+.46*cos(.33*offset)
			var row := []
			for j in range(9):
				var up:float = [minf(y-6.,-6.),4.5,ledge,13.,h*.50,h*.66,h*.80,h,h+1.7][j]
				var relief:float = [0.,1.,2.,4.,6.,7.,11.,17.,22.][j]
				var v:Vector3 = p+Vector3.UP*up-outward*(relief*(1.0+.25*ridge)+.45*sin(j*3.+offset*.31))*(1.-near_gate*(1. if j<4 else .28))
				row.append(v)
				if last.is_empty() or j==0: continue
				if j<=2 and absf(float(offset-1)-opening)<6.0: continue
				var tint := Kit.tone(["455956","4b6865","4c6661","51736b","4f746f","3f665e","4c756b","354e49","324846"][j],12,.95+.10*ridge+.043*sin(j*1.77+offset*.29))
				walls.panel(last[j-1],last[j],v,row[j-1],tint,-outward)
			last=row
		if side<3:
			var origin := outward*R+tangent*opening
			for j in range(3):
				for sign_i in [-1,1]:
					var u0 := float(j)*2.
					var u1 := u0+2.
					var left:Vector3 = origin+tangent*u0*sign_i
					var right:Vector3 = origin+tangent*u1*sign_i
					walls.panel(left+Vector3.UP*(10.-u0*.25),right+Vector3.UP*(10.-u1*.25 if u1<=4. else 7.),right+Vector3.UP*10.71,left+Vector3.UP*10.71,mass,-outward)
	# 青石天幕下的水蚀穹顶，留落水背光凹龛。
	for z in range(-156,156,12):
		for x in range(-156,156,12):
			var p := []
			for q in [Vector2(x,z),Vector2(x+12,z),Vector2(x+12,z+12),Vector2(x,z+12)]:
				var height:float = 93.0-0.00157*q.length_squared()+land.noise.get_noise_2d(q.x*.44,q.y*.39)*15.0
				p.append(Vector3(q.x,maxf(50.,height),q.y))
			walls.panel(p[0],p[1],p[2],p[3],Kit.tone("355453",12,.8+.21*sin(.106*x+z*.041)),Vector3.DOWN)
	for j in range(13):
		var angle := TAU*j/13.
		var d := Vector3(cos(angle),0,sin(angle))
		var p0 := d*106.+Vector3.UP*(61.+sin(j*4.1)*9.)
		for l in range(4):
			var curve := PackedVector3Array()
			var tangent := Vector3(-d.z,0,d.x)
			for seg in range(14):
				var t := float(seg)/13.
				var offset := (sin(t*9+j)+l-1.4)*(1.+3.9*t)
				curve.append(p0+tangent*offset+Vector3.UP*(19.*(1.-t)-39.*t+4.5*sin(t*5.+l))+d*(6.7*sin(t*6.+j*.58)-29.*t))
			root.cane(curve,1.89-.24*l,Kit.tone("405d4c" if l%2 else "536050",12),8,.038)
	walls.mount(base,"21_封岩与悬穹",solid,true)
	root.mount(base,"21_石根悬萝",solid)

func _falls() -> void:
	var wet_mesh := Kit.new()
	var spray := Kit.new()
	for i in range(3):
		var z:float = [-131.,-133.,-132.][i]
		var cx := Land.axis(i,z)
		var h := Land.waterline(i,z,false)
		var height:float = [34.,48.,39.][i]
		var width:float = [8.4,12.4,7.8][i]
		fall_positions.append(Vector3(cx,h,z))
		for strip in range(3):
			var first := wet_mesh.points.size()
			for j in range(25):
				var t := float(j)/24.
				for l in range(13):
					var u := float(l)/12.
					var x := cx+(u-.5)*width*(.62+.41*t)+.15*sin(l*8+j*.42)+(strip-1)*width*.26
					var y := h+height*(1.-t*t)-.46
					var k := lerpf(-146.,z,t)+.41*cos(u*17.+j*.4)+.44*strip
					var p := Vector3(x,y,k)
					var a := wet_mesh.dot3(p,Vector3.BACK,Color.WHITE,Vector2(u*width,t*t*height))
					wet_mesh.uv2.append(Vector2(0,u))
					if j>0 and l>0: wet_mesh.cell(a-14,a-13,a,a-1)
			assert(first<wet_mesh.points.size())
		for j in range(12):
			var center := Vector3(cx+sin(j*1.81)*7.6,h+1.6+5.5*absf(sin(j*.656)),z+3.1+cos(j*3.)*4.)
			var tangent := Vector3.RIGHT*(6.9+3.9*sin(j*.81))
			var rise := Vector3.UP*(3.1+1.44*cos(j))
			spray.panel(center-tangent-rise,center+tangent-rise,center+tangent+rise,center-tangent+rise,Color("bfe1d3"),Vector3.BACK,true)
	var falling := wet_mesh.mount(base,"21_雾后三落",falls)
	falling.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var vapor := spray.mount(base,"21_瀑脚岚",mist)
	vapor.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _bridges() -> void:
	var timber := Kit.tone("795138",0)
	var dark := Kit.tone("553927",0)
	var rope := Kit.tone("d3a45b",1)
	for k in range(land.bridges.size()):
		var b:Dictionary = land.bridges[k]
		var deck := Kit.new()
		var railing := Kit.new()
		var ip := []
		for j in range(b.strip.size()-1):
			var a:Vector3 = b.strip[j]
			var d:Vector3 = b.strip[j+1]
			var transverse:Vector3 = Vector3.BACK*b.half
			for l in range(4):
				var p := a.lerp(d,l*.25)
				var q := a.lerp(d,(l+1)*.25)
				var plank := Kit.tone("a57249",0, .88+.12*sin(j*1.24+l*1.27))
				deck.panel(p-transverse,p+transverse,q+transverse,q-transverse,plank,Vector3.UP)
				deck.panel(p-transverse-Vector3.UP*.16,q-transverse-Vector3.UP*.16,q+transverse-Vector3.UP*.16,p+transverse-Vector3.UP*.16,dark,Vector3.DOWN)
				for sign_i in [-1,1]:
					var rim:Vector3 = transverse*sign_i
					deck.panel(p+rim,q+rim,q+rim-Vector3.UP*.16,p+rim-Vector3.UP*.16,timber,rim)
				railing.cane([p-transverse+Vector3.UP*.002,p+transverse+Vector3.UP*.002],.006,dark,4)
			if j%4==0:
				# 跨中落在整数桩距时，两根通底桩分列河心两侧，给桥下留通行净宽。
				if absf(a.x-b.mid)<.1:
					ip.append(j-2)
					ip.append(j+2)
				else: ip.append(j)
		ip.append(b.strip.size()-1)
		for sign_i in [-1,1]:
			var posts := PackedVector3Array()
			for j in ip:
				var p:Vector3 = b.strip[j]+Vector3.BACK*((b.half-.17)*sign_i)
				var h:float = land.grid(p.x,p.z)
				var head := p+Vector3.UP*1.06
				posts.append(head)
				railing.beam(Vector3(p.x,minf(p.y-.24,h-.21),p.z),head,.175,.175,timber,.30)
				land.obstacle(Vector3(p.x,(h+head.y)*.5,p.z),Vector3(.095,(head.y-h)*.5,.095))
				for y in [.69,.74,.81]:
					var t:Vector3 = p+Vector3.UP*y
					var line := PackedVector3Array()
					for s in range(9): line.append(t+Vector3(cos(s*PI*.25),0,sin(s*PI*.25))*.113)
					railing.cane(line,.017,rope,5)
				if (j==0 or j==ip[-1]) and sign_i==1: lanterns.append(head)
			for j in range(1,posts.size()):
				var a := posts[j-1]
				var d := posts[j]
				var p := a.lerp(d,.5)
				railing.beam(a-.16*Vector3.UP,d-.16*Vector3.UP,.125,.115,timber)
				railing.cane([a-.48*Vector3.UP,p-.67*Vector3.UP,d-.48*Vector3.UP],.032,rope,6)
				land.obstacle(p-Vector3.UP*.49,Vector3((d.x-a.x)/2.,.49,.075))
		deck.mount(base,"21_湿栈_%d"%k,solid,true)
		railing.mount(base,"21_穿榫桥桩_%d"%k,solid,true)

func _road(id:String) -> void:
	var rings:Array = land.roads[id]
	var last := []
	var floor_part := Kit.new()
	var edges := Kit.new()
	var veins := Kit.new()
	var trail := []
	var signs := []
	for j in range(rings.size()):
		var r:Dictionary = rings[j]
		var rim := []
		var t:float = r.t
		for c in Land.PROFILE:
			var h:float = r.h*c.y*.1
			var h2:float = h*(1.+t*.084*sin(.121*r.d+c.x*.51)) if h>0 else 0.
			var p:Vector3 = r.p+r.s*r.w*(c.x/6.)+Vector3.UP*h2
			rim.append(p)
		if j==rings.size()-1: ends[id]=rim.duplicate()
		if j==0:
			last=rim
			continue
		# 末段地坪分四片，边界的五个验收点都有独立的真实顶点。
		var final_plane:bool = r.d>=rings[-1].d-16.1
		var cuts := 4 if final_plane else 1
		for l in range(cuts):
			var u := float(l)/cuts
			var v := float(l+1)/cuts
			var c := Kit.tone("657875",12,1. if final_plane else .95+.06*sin(r.d*.216))
			floor_part.panel(last[0].lerp(last[-1],u),last[0].lerp(last[-1],v),rim[0].lerp(rim[-1],v),rim[0].lerp(rim[-1],u),c,Vector3.UP)
		for l in range(6):
			var tint := Kit.tone(["39595b","486763","385452","354b52","496966","526962"][l],12,.986+t*.12*cos(l*2.+j*.63))
			edges.panel(last[l],last[l+1],rim[l+1],rim[l],tint,r.p-rim[l])
		if not final_plane:
			var prev:Dictionary = rings[j-1]
			for side in [-1.,1.]:
				var x:Vector3 = prev.p+prev.s*side*(prev.w-.88)+Vector3.UP*.02
				var y:Vector3 = r.p+r.s*side*(r.w-.88)+Vector3.UP*.02
				var blue := Kit.tone("56a895" if id!="D21_26" else "c29756",10,.62+.15*sin(.27*r.d))
				veins.cane([x,y],.038+.026*sin(.18*r.d),blue,5)
				if j%9==0 and j<rings.size()-8 and (side>0)==(j%18==0):
					signs.append(y)
					veins.beam(y-.16*Vector3.UP,y+1.66*Vector3.UP,.154,.154,Kit.tone("734f37",0))
					veins.beam(y+1.58*Vector3.UP-r.s*.09*side,y+1.58*Vector3.UP-r.s*.81*side,.088,.117,Kit.tone("855735",0))
					lanterns.append(y+.73*Vector3.UP-r.s*.66*side)
		last=rim
		if j%22==0 or j==rings.size()-1:
			var part := Node3D.new()
			part.name="21_%s_%d"%[id,j]
			base.add_child(part)
			var tile := floor_part.mount(part,"21_接应石坪",slate,true)
			trail.append(tile)
			edges.mount(part,"21_蚀拱",solid,true)
			if not veins.points.is_empty(): veins.mount(part,"21_路荧",solid)
			distant.append([part,rings[maxi(j-11,0)].p])
			floor_part=Kit.new()
			edges=Kit.new()
			veins=Kit.new()
	path_meshes[id]=trail
	var group := Node3D.new()
	group.name="21_收缆_"+id
	base.add_child(group)
	var p:Vector3 = land.landing[id]
	var s:Vector3 = rings[-1].s
	var barrier := Kit.new()
	for sign_i in [-1,1]:
		var a:Vector3 = p+s*sign_i*5.41
		barrier.beam(a,a+Vector3.UP*2.4,.19,.19,Kit.tone("845636",0),.24)
	for l in [0.,.42]:
		var rope := PackedVector3Array()
		for j in range(19): rope.append(p+s*float(j-9)*.603+Vector3.UP*(.68+.42*pow((j-9.)/9.,2.)+l))
		barrier.cane(rope,.043,Kit.tone("dbb376",1),7)
	for k in range(-4,5):
		var a := p+s*k+Vector3.UP*(1.10+.42*pow(k/5.42,2.))
		barrier.panel(a-.11*s,a+.11*s,a+.074*s-Vector3.UP*.46,a-.089*s-Vector3.UP*.47,Kit.tone("cd5934" if k%2==0 else "d9a849",7))
	barrier.mount(group,"21_归程绳",solid)
	var stop := StaticBody3D.new()
	stop.name="21_界内保护"
	stop.position=p+Vector3.UP*3.5
	group.add_child(stop)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size=Vector3(12.,7.,.10) if id!="D21_22" else Vector3(.10,7.,12.)
	col.shape=box
	stop.add_child(col)
	stops[id]=[group,stop]

func open_gate(id:String,enabled:bool) -> void:
	if not stops.has(id): return
	stops[id][0].visible=not enabled
	stops[id][1].collision_layer=0 if enabled else 1
	stops[id][1].collision_mask=0 if enabled else 1

func focus(p:Vector3,low:bool,force:bool=false) -> void:
	if not force and lod==low and camera_point.distance_squared_to(p)<36.: return
	lod=low
	camera_point=p
	var limit := 232. if low else 371.
	for b in distant: b[0].visible=p.distance_squared_to(b[1])<limit*limit
