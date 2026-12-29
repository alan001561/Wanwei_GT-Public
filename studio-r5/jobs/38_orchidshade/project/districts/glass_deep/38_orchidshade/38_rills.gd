extends RefCounted

## 母树坡。每个横断面同时决定岩阶、两条水脉和湿岸。根领由成面后的三角形反求。
const UP:=Vector3.UP
const BANK:=[-3.32,-2.27,-1.76,-1.02,-.35,.36,1.09,1.76,2.27,3.32]
const ROCK:=Color(.71,.79,.75)
var beds:=[]
var rills:=[]
var owner

func _water_x(depth:float) -> float:
	return 8.12+.053*depth+.74*sin(.147*depth)

func _level(d:float) -> float:
	return .024+.058*d+6.33*smoothstep(2.4,7.8,d)+6.78*smoothstep(20.,25.3,d)+6.16*smoothstep(37.4,43.6,d)+7.2*smoothstep(54.,60.,d)

func _row(depth:float) -> Array:
	var x_values:Array=[-76.,-69.,-62.,-55.,-49.,-42.,-36.,-30.,-24.,-18.5]
	var stream:=_water_x(depth)
	for side:int in [-1,1]:
		for offset:float in BANK:
			x_values.append(side*stream+offset)
		if side==-1:
			x_values.append_array([-3.,0.,3.])
	x_values.append_array([18.5,24.,30.,36.,42.,49.,55.,62.,69.,76.])
	var row:=[]
	for x:float in x_values:
		var near:=absf(absf(x)-stream)
		var dry:=smoothstep(1.78,5.25,near)
		var rise:=smoothstep(0.,5.,depth)
		var wave:=.016*sin(depth*1.73+x*4.)+.009*cos(.46*depth+x*3.84)
		var channel:=_level(depth)+wave*rise
		var variation:=1.48*sin(x*.148)+.97*sin(depth*.22+x*.29)
		var shore:=.48*rise+.25*sin(.35*x+depth*.67)*rise
		var y:=lerpf(channel,_level(depth+variation*rise)+shore+.21*variation*rise,dry)
		y+=smoothstep(1.78,2.26,near)*(1.-dry)*.46*rise
		row.append(Vector3(x,y,-47.-depth))
	return row

func _bed_height(x:float,z:float) -> float:
	var high:=Vector3(x,51.,z)
	var low:=Vector3(x,-4.,z)
	for tri in beds:
		if z>tri[0].z or z<tri[2].z:
			continue
		var hit=Geometry3D.segment_intersects_triangle(high,low,tri[0],tri[1],tri[2])
		if hit!=null:
			return hit.y
	return -INF

func _tree(kind:int,age:int,x:float,depth:float,rot:float,size:float):
	# 在弯道处把根系向沟外侧移开，保留两条连续的水面。
	var river:=_water_x(depth)
	if absf(absf(x)-river)<3.1:
		x=signf(x)*(river+(-3.18 if absf(x)<river else 3.18))
	var z:=-47.-depth
	var y:=_bed_height(x,z)
	if not is_finite(y):
		push_error("38_树台缺接地点 "+str(Vector2(x,z)))
		return
	owner._tree(kind,age,Vector3(x,y,z),rot,size,false)

func _dress():
	var rocks:=[]
	var grass:=[]
	for j in range(1,54):
		var d:=j*1.43
		for side:int in [-1,1]:
			var x:=side*(_water_x(d)+(2.86 if j%2 else -2.84))
			var z:=-47.-d
			var y:=_bed_height(x,z)
			if not is_finite(y):
				continue
			var p:=Vector3(x,y,z)
			var s:=.46+.15*sin(j*2.9+side)
			if j%3!=0:
				rocks.append(Transform3D(Basis(UP,j*.87).scaled(Vector3(s,.75*s,s*1.43)),p))
			if _level(d+1.)-_level(d)<.45:
				grass.append(Transform3D(Basis(UP,j*2.39).scaled(Vector3.ONE*(.75+s)),p))
	owner.f.batch("slate_1",rocks,owner.hall,214.)
	owner.f.batch("herbs_1",grass,owner.local_detail,127.)

func plant(gallery):
	owner=gallery
	var old:=_row(0.)
	for k in 54:
		var depth:float=1.5*(k+1)
		var row:=_row(depth)
		for i in range(1,row.size()):
			var a:Vector3=old[i-1]
			var b:Vector3=old[i]
			var c:Vector3=row[i]
			var d:Vector3=row[i-1]
			var channel:bool=(i>=13 and i<=17) or (i>=26 and i<=30)
			var cliff:bool=maxf(c.y-b.y,d.y-a.y)>1.16
			var color:=Color(.84,.9,.73) if not cliff else ROCK
			var mat:="gneiss" if cliff else "moss"
			if channel:
				mat="fall"
				color=Color(.93,1.,.98) if cliff else Color(.72,.91,.88)
				rills.append([a,b,c,d])
			else:
				beds.append([a,b,c])
				beds.append([a,c,d])
			owner.land.quad(mat,a,b,c,d,color,-1,depth,.38 if channel else .16)
		old=row
	# 水源从背墙露出的矿脉流出，最内端落到后岩层。
	for i in range(1,old.size()):
		var a:Vector3=old[i-1]
		var b:Vector3=old[i]
		var pa:=a+Vector3(0.,7.5+1.6*sin(.41*a.x),-7.2)
		var pb:=b+Vector3(0.,7.5+1.6*sin(.41*b.x),-7.2)
		owner.land.quad("gneiss",a,b,pb,pa,ROCK,-1,0.,.12)
		owner.land.quad("chasm",pa,pb,pb+Vector3(0.,16.,-6.),pa+Vector3(0.,16.,-6.),ROCK,-1,0.,.12)
	_tree(0,1,-3.82,62.42,.82,6.74)
	for tier in 3:
		for i in 14:
			var x:float=(i-6.5)*8.97+1.63*sin(float(i+tier))
			var d:float=12.57+tier*17.6+1.05*cos(.071*x)+sin(.82*i)*1.41
			_tree((i+3*tier)%8,(i+tier)%2+1,x,d,i*.77,1.04+.23*tier)
	_dress()
	owner.channels=rills
