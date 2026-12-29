extends RefCounted

const C=preload("../core/32_chart.gd")
const M=preload("32_mesh.gd")
const PALETTES := [
	[Color("645549"),Color("695849"),Color("83ae9b"),Color("f8ae54")],
	[Color("504952"),Color("76564c"),Color("d69358"),Color("ffa468")],
	[Color("344c56"),Color("546368"),Color("68c5b0"),Color("7cdac8")],
	[Color("4b4246"),Color("65504c"),Color("cf6f46"),Color("ff9449")]
]
var root: Node3D
var mat: Material
var stone: Material
var walk
var lights := []
var chunks := []
var details := []

func build(site: Node3D, material: Material,slate: Material,nav) -> void:
	root=site
	mat=material
	stone=slate
	walk=nav
	var i:=0
	for id: String in C.PATHS:
		bore(id,i)
		i+=1

func section(pts: PackedVector3Array,i: int,route: int,last: bool,dist: float) -> Dictionary:
	var p:=pts[i]
	var f:=pts[maxi(0,i-1)].direction_to(pts[mini(i+1,pts.size()-1)])
	f.y=0.
	f=f.normalized()
	var right:=f.cross(Vector3.UP)
	var at_mouth:=i==0 or i==pts.size()-1 or (last and i>=pts.size()-3)
	var a:=dist*.011+route*1.3
	var widening:=pow(maxf(0.,sin(a*1.23+.52)),4.)
	var bed:=6.8+1.1*sin(a*.82)+1.2*cos(a*1.71)+widening*4.4
	var height:=10.+3.6*pow(sin(a*.72+.31),2.)+5.*widening+sin(a*3.)
	var x_shift:=2.1*sin(a*2.5)*(.7+widening)
	var floor_row:=PackedVector3Array()
	var rim:=PackedVector3Array()
	for j in 5:
		var x: float=C.PROFILE[j]
		if not at_mouth:
			x*=bed/6.
			if j in [1,3]:
				x+=.61*sin(a*4.+j)
		floor_row.append(p+right*x)
	for j in C.RIM.size():
		var off: Vector2=C.RIM[j]
		var t:=off.y/10.
		if not at_mouth:
			off.x=off.x*bed/6.+t*(x_shift+1.47*sin(i*.831+j*4.21))
			off.y=t*height+(1.67*sin(a*4.8+1.21*j)+.68*cos(i*1.81+j))*t
		rim.append(p+right*off.x+Vector3.UP*off.y)
	return {"floor":floor_row,"rim":rim,"f":f,"right":right,"p":p,"bed":6. if at_mouth else bed}

func bore(id: String,index: int) -> void:
	var pts:=C.section_points(id)
	var gate:=C.GATES.has(id)
	walk.routes[id]=pts
	var colors: Array=PALETTES[index]
	var m=M.new()
	var trim=M.new()
	var seam=M.new()
	var state: Dictionary={}
	var length:=0.
	var lantern_s:=19.
	var seat_s:=78.
	var segment_start:=0
	for i in pts.size():
		if i>0:
			length+=pts[i].distance_to(pts[i-1])
		var row:=section(pts,i,index,gate,length)
		if i>0:
			var limit:=gate and i>=pts.size()-2
			var shell=seam if limit else m
			for j in 4:
				var col: Color=Color("475559") if limit else colors[1].darkened(.055*(j%3)+.05*(i%2))
				var a: Vector3=state.floor[j]
				var b: Vector3=row.floor[j]
				var c: Vector3=row.floor[j+1]
				var d: Vector3=state.floor[j+1]
				walk.patch(shell,a,b,c,d,col)
				if not limit and j in [0,3]:
					var side:=1. if j==0 else -1.
					var u:=.14 if j==0 else .86
					var p1:=a.lerp(d,u)+Vector3.UP*.006
					var p2:=b.lerp(c,u)+Vector3.UP*.006
					m.quad(p1,p2,p2+row.right*side*.19,p1+state.right*side*.19,colors[2].darkened(.32),M.SLATE)
					if index==2 or (index==0 and i%46<32):
						m.quad(p1,p2,p2+row.right*side*.047,p1+state.right*side*.047,colors[2],M.FOAM)
			for j in 6:
				var a: Vector3=state.rim[j]
				var b: Vector3=row.rim[j]
				var c: Vector3=row.rim[j+1]
				var d: Vector3=state.rim[j+1]
				var base: Color=colors[0].darkened(.06*(j%3)+.085*(i%3))
				shell.quad(a,b,c,d,base,M.ROCK)
				walk.wall(a,b,c,d)
				if not limit and j in [0,5]:
					var dir:=1. if j==0 else -1.
					var h:=.18+.09*sin(i*.76+index)
					var u:=h if j==0 else 1.-h
					var v:=u+dir*.081
					var w1: Vector3=a.lerp(d,u)+state.right*dir*.27
					var w2: Vector3=b.lerp(c,u)+row.right*dir*.27
					m.quad(w1,w2,b.lerp(c,v),a.lerp(d,v),base.lightened(.132),M.ROCK)
					m.quad(w1,w2,b.lerp(c,u-dir*.033),a.lerp(d,u-dir*.033),base.darkened(.21),M.ROCK)
			if not limit and i>1 and i<pts.size()-4:
				if length>lantern_s:
					guide(m,trim,row,colors,i,index)
					lantern_s=length+24.+6.*cos(i*2.82+index)
				if length>seat_s:
					alcove(m,trim,row,colors,i,index)
					seat_s=length+126.+23.*cos(i+index)
		if i>0 and (i%21==0 or i==pts.size()-1):
			var center:=pts[segment_start].lerp(pts[i],.5)
			var tag:="层脉_%d_%03d"%[index,i]
			if not m.vertices.is_empty():
				chunks.append([center,m.place(root,tag,mat,false),center.distance_to(pts[i])+33.])
			if not trim.vertices.is_empty():
				details.append([center,trim.place(root,tag+"_香灯",mat,false),center.distance_to(pts[i])+19.])
			m=M.new()
			trim=M.new()
			segment_start=i
		state=row
	if gate:
		seam.place(root,"deep_slate_01_"+id,stone,false)
		var rim: PackedVector3Array=state.rim.duplicate()
		var row: PackedVector3Array=state.floor.duplicate()
		if state.right.dot(C.GATES[id][2])<0:
			rim.reverse()
			row.reverse()
		var normals:=PackedVector3Array()
		for i in row.size():
			var t: int=walk.floor_faces.size()-3-3*mini(i,3)
			var ab: Vector3=walk.floor_faces[t+1]-walk.floor_faces[t]
			var ac: Vector3=walk.floor_faces[t+2]-walk.floor_faces[t]
			normals.append(ac.cross(ab).normalized())
		walk.profiles[id]={"rim":rim,"floor":row,"normal":normals,"material":stone.resource_name}
		shutter(id)

func guide(m,trim,row: Dictionary,palette: Array,i: int,route: int) -> void:
	var sign_x:=1. if ((i+route)%4)<2 else -1.
	var x: Vector3=row.right*sign_x
	var p: Vector3=row.p+x*(row.bed-1.21)
	var f: Vector3=row.f
	var lamp: Color=palette[3]
	var high:=1.22+.29*sin(i*.48)
	m.pipe(p,p+Vector3.UP*high,.153,palette[1],M.ROCK,6,.104)
	var v:=p+Vector3.UP*high
	m.lathe(v,[[0.,.21],[.13,.28],[.49,.224],[.55,.14]],lamp,M.LAMP,6)
	m.lathe(v,[[.52,.34],[.62,.31],[.76,.064]],M.DARK,M.LACQUER,6)
	var mid:=row.p as Vector3
	var tip:=mid-f*1.21+Vector3.UP*.019
	# 铜榫尖端总指向坞内，两侧料色区分支路。
	for s in [-1.,1.]:
		var a: Vector3=mid+x*s*.66+Vector3.UP*.019
		trim.quad(a,tip,tip+f*.18,a+f*.17,M.CU,M.BRASS)
	if i%2==0:
		trim.hoop(v+Vector3.UP*.27,Vector3.UP,.273,.024,M.CU,M.BRASS,8)
	lights.append([v+Vector3.UP*.24,lamp,8.6])
	walk.box(p+Vector3.UP*(high+.72)*.5,Vector3(.62,high+.72,.62))

func alcove(m,trim,row: Dictionary,pal: Array,i: int,route: int) -> void:
	var x: Vector3=row.right*(-1 if i%2==0 else 1)
	var f: Vector3=row.f
	var y:=Vector3.UP
	var p: Vector3=row.p+x*(row.bed-1.49)
	var angle:=atan2(f.x,f.z)
	var k:=(i+route)%4
	if k==0 or k==3:
		var h:=4.3+2.4*absf(sin(i*.4))
		for t in [-1.,1.]:
			var base: Vector3=p+f*t*1.93
			m.beam(base,base+y*h,.31,.37,M.DARK,M.WOOD,.17)
			m.beam(base+y*2.4,base+y*h-f*t*1.92,.14,.21,M.OAK)
			trim.hoop(base+y*.38,y,.237,.044,M.CU,M.BRASS,8)
		m.beam(p-f*2.44+y*h,p+f*2.44+y*h,.29,.22,M.OAK)
		if k==0:
			m.line_sag(p-f*1.9+y*(h-.29),p+f*1.9+y*(h-.29),.74,.067,M.TUNG)
			for j in 4:
				trim.hoop(p+y*(h-1.28)+f*(j-1.5)*.54,x,.35,.051,M.OAK,M.ROPE,10)
		else:
			for j in 5:
				var a:=p+y*(.18+j*.292)
				m.pipe(a-f*1.78,a+f*1.77,.14,M.OAK.lightened(j*.044),M.WOOD,7)
		walk.box(p+y*h*.5,Vector3(.67,h,4.24),angle)
	elif k==1:
		for j in 5:
			var base:=p+f*(j-2.)*.64
			var h:=1.9+1.52*cos(i*1.55+j)
			m.pipe(base,base+y*h+x*.24,.48,pal[2].darkened(.26),M.ROCK,6,.072)
			trim.pipe(base+y*h+x*.24,base+y*(h+.19)+x*.27,.072,pal[2],M.FOAM,6,.012)
		walk.box(p+y*1.4,Vector3(.98,2.8,3.59),angle)
	else:
		m.beam(p-f*1.84+y*.5,p+f*1.84+y*.5,.58,.14,M.TUNG)
		for sign_z in [-1.,1.]:
			var base: Vector3=p+f*sign_z*1.45
			m.beam(base,base+y*.44,.35,.4,pal[0],M.ROCK)
		trim.lathe(p+y*.57,[[0.,.21],[.08,.24],[.43,.28],[.58,.14],[.65,.16]],M.TEAL,M.CLAY)
		walk.box(p+y*.38,Vector3(.62,.76,3.68),angle)

func shutter(id: String) -> void:
	var entry: Array=C.GATES[id]
	var p: Vector3=entry[0]-entry[1]*10.
	var x: Vector3=entry[2]
	var out: Vector3=entry[1]
	var group:=Node3D.new()
	group.name="32_旅程端_"+id
	root.add_child(group)
	var m=M.new()
	for i in 24:
		var u:=-5.75+i*.5
		var a:=p+x*u
		var h:=10.-absf(u)*.25-maxf(0.,absf(u)-4.)*.75
		m.beam(a,a+Vector3.UP*h,.497,.29,M.DARK if i%3==1 else M.OAK,M.WOOD,.047,-out)
	for y in [1.,3.5,6.54]:
		m.beam(p-x*6.-out*.19+Vector3.UP*y,p+x*6.-out*.19+Vector3.UP*y,.19,.22,M.RED,M.LACQUER)
	m.hoop(p-out*.42+Vector3.UP*2.38,out,.94,.08,M.CU,M.BRASS,24)
	for t in [-1.,1.]:
		var base: Vector3=p-out*.56+x*3.4*t
		m.lathe(base,[[1.05,.16],[1.24,.32],[1.84,.32],[2.02,.16]],M.HONEY,M.LAMP)
		m.pipe(base+Vector3.UP*2.,base+Vector3.UP*3.5,.043,M.CU,M.BRASS)
	m.place(group,id+"_闸帘",mat)
	var solid=M.new()
	solid.beam(p-x*6.,p+x*6.,.5,7.,M.DARK,M.WOOD,0.)
	var body=M.solid(group,"闸栓",solid.vertices,2)
	body.position.y=3.5
	walk.gates[id]=group

func focus(p: Vector3,low: bool) -> void:
	for item: Array in chunks:
		item[1].visible=p.distance_to(item[0])<item[2]+(150. if low else 265.)
	for item: Array in details:
		item[1].visible=p.distance_to(item[0])<item[2]+(47. if low else 117.)
