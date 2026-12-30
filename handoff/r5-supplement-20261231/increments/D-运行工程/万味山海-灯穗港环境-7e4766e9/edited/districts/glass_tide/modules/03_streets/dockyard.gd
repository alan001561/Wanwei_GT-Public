extends "joinery.gd"

## 固定石木栈桥；西端中间六米给船梯，东西轴线无横栏。
func build(host: Node3D,network: Node3D) -> void:
	var deck := Vector3(-89.5,1.25,64)
	var plaza := Vector3(-66,2.4,64)
	host.solid(network,"DockDeck",Transform3D(Basis.IDENTITY,deck),Vector3(13,.52,16),true)
	host.solid(network,"StonePlaza",Transform3D(Basis.IDENTITY,plaza),Vector3(12,.5,16),true)
	quad(Vector3(-96,1.25,72),Vector3(-83,1.25,72),Vector3(-83,1.25,56),Vector3(-96,1.25,56),Color("#b9804f"),DECK,16)
	quad(Vector3(-72,2.4,72),Vector3(-60,2.4,72),Vector3(-60,2.4,56),Vector3(-72,2.4,56),Color("#719091"),PAVING,16)
	for x in [-95.7,-92.5,-89.5,-86.5,-83.3]:
		bar(Vector3(x,.96,56),Vector3(x,.96,72),.38,.48,INK)
		for z in [56.5,71.5]:
			var p := Vector3(x,1.25,z)
			rod(p-Vector3.UP*6,p,.31,INK,WOOD,10,.245)
			rod(p-Vector3.UP*.81,p-Vector3.UP*.62,.295,JADE,BRASS)
			bar(p-Vector3.UP*1.55,p+Vector3(1.7 if x< -89 else -1.7,-.25,0),.17,.17,CEDAR)
	for z: float in [56.3,71.7]:
		_rail(host,network,Vector3(-95.7,1.25,z),Vector3(-83.3,1.25,z))
		_rail(host,network,Vector3(-83.3,1.25,z),Vector3(-83.3,1.25,64+signf(z-64)*3.92))
		bar(Vector3(-72,1.88,z),Vector3(-60,1.88,z),.56,1,ROCK,SLATE)
		for x in [-95.2,-90.6,-85.5]:
			var p := Vector3(x,1.25,64+signf(z-64)*6.15)
			lathe(p,[0,.43,.17,.43,.22,.28,.84,.24,.9,.36,1.02,.36,1.09,.02],INK,WOOD)
			for j in 4:
				rod(p+Vector3.UP*(.27+.088*j),p+Vector3.UP*(.35+.088*j),.32,CORD,LINEN,12)
			rod(p+Vector3(-.56,.74,0),p+Vector3(.56,.74,0),.083,GOLD,BRASS)
			host.wall(network,"Mooring",p+Vector3.UP*.53,Vector3(.78,1.1,.75))
	for side: float in [-1.,1.]:
		var off := Vector3.BACK*side*3.88
		_rail(host,network,Vector3(-83,1.25,64)+off,Vector3(-72,2.4,64)+off)
		_beacon(host,network,Vector3(-94,1.25,64+side*4.3),side)
		_beacon(host,network,Vector3(-71.5,2.4,64+side*4.3),side)
	# 余缆盘在南侧系船柱内缘，整盘留在六米登船净宽之外。
	_spare_warp(Vector3(-94.96,1.25,67.69))
	_gallery(host,network)
	host.batch(self,network,"MooringTimbersAndStone")


func _rail(host: Node3D,network: Node3D,a: Vector3,b: Vector3) -> void:
	var count := ceili(a.distance_to(b)/2.45)
	var dir := (b-a).normalized()
	var side := dir.cross(Vector3.UP).normalized()
	var basis := Basis(dir,side.cross(dir),side)
	host.solid(network,"Railing",Transform3D(basis,(a+b)*.5+Vector3.UP*.56),Vector3(a.distance_to(b),1.18,.19))
	bar(a+Vector3.UP,b+Vector3.UP,.15,.12,CEDAR)
	bar(a+Vector3.UP*1.064,b+Vector3.UP*1.064,.11,.017,GOLD,BRASS)
	for i in count+1:
		var p := a.lerp(b,float(i)/count)
		rod(p-Vector3.UP*.15,p+Vector3.UP*1.19,.116,INK)
		lathe(p,[1.12,.15,1.2,.15,1.29,.035],GOLD,BRASS,8)
		if i==count:
			break
		for j in 4:
			var q := p+(b-a)*j/(4.*count)+Vector3.UP*(.69-.18*sin(PI*j/4.))
			var r := p+(b-a)*(j+1)/(4.*count)+Vector3.UP*(.69-.18*sin(PI*(j+1)/4.))
			rod(q,r,.043,CORD,LINEN,5)


func _beacon(host: Node3D,network: Node3D,p: Vector3,side: float) -> void:
	var hook := p+Vector3(0,4,-side*.83)
	lathe(p,[0,.47,.25,.47,.38,.36,.78,.31,.88,.38,.96,.18],ROCK,SLATE,8)
	rod(p+Vector3.UP*.91,p+Vector3.UP*4.35,.19,CEDAR,WOOD,10,.125)
	bar(hook,p+Vector3(0,4,side*.54),.18,.19,INK)
	bar(p+Vector3.UP*3.26,hook+Vector3.BACK*side*.18,.12,.13,CEDAR)
	_tide_lamp(hook-Vector3.UP*1.09,1.32)
	lathe(p,[4.25,.19,4.34,.5,4.37,.54,4.39,.5,4.43,.38,4.53,.26,4.72,.09,4.86,.025],JADE,TILE,16)
	lathe(p,[4.345,.507,4.364,.545,4.378,.539],GOLD,BRASS,16)
	for y in [.92,1.08,3.84,4.18]:
		var r:=.197 if y<2. else .139
		lathe(p,[y,r,y+.02,r+.011,y+.048,r+.011,y+.058,r],GOLD,BRASS,16)
	host.wall(network,"Beacon",p+Vector3.UP*2.1,Vector3(.63,4.2,.63))
	host.add_lantern_light(hook-Vector3.UP*1.18)


func _tide_lamp(p:Vector3,k:float) -> void:
	# 椭圆纸腹，十六根竹篾成瓣。首末经线共用法线，各自保存 0/1 纹理坐标。
	const N:=64
	const BANDS:=20
	var stride:=BANDS+1
	var base:=points.size()
	for i in N+1:
		var a:=TAU*float(i)/N
		var radial:=Vector3(cos(a),0,sin(a))
		var seam:=cos(16.*a)
		for j in stride:
			var b:=lerpf(-1.03,1.03,float(j)/BANDS)
			var h:=.491*sin(b)
			var r:=(.355-.004*seam)*cos(b)
			var n:=(radial*cos(b)+Vector3.UP*.72*sin(b)).normalized()
			points.append(p+k*(radial*r+Vector3.UP*h))
			normals.append(n)
			colors.append(PAPER)
			uv.append(Vector2(float(i)/N,h))
			craft.append(Vector2(BEACON,0))
			if i<N and j<BANDS:
				var at:=base+i*stride+j
				indices.append_array([at,at+stride+1,at+1,at,at+stride,at+stride+1])
	rod(p+Vector3.UP*.824*k,p+Vector3.UP*.46*k,.018*k,INK,LINEN,8)
	for sign_y:float in [-1.,1.]:
		var axis:=Vector3.UP*sign_y*k
		rod(p+axis*.40,p+axis*.488,.213*k,RED,WOOD,32,.179*k)
		for rim:Vector2 in [Vector2(.399,.214),Vector2(.428,.211),Vector2(.482,.19)]:
			rod(p+axis*rim.x,p+axis*(rim.x+.011),rim.y*k,GOLD,BRASS,32)
		for j in 16:
			var offset:=Vector3.RIGHT.rotated(Vector3.UP,j*TAU/16.)*.196*k
			rod(p+axis*.44+offset,p+axis*.454+offset,.008*k,GOLD,BRASS,5)
	for i in 16:
		var axis:=Vector3.RIGHT.rotated(Vector3.UP,i*TAU/16.)
		var tail:=p-Vector3.UP*.405*k
		var end:=p-Vector3.UP*(.813+.017*sin(i*3.1))*k
		rod(tail+axis*.031*k,end+axis*.077*k,.008*k,RED.lerp(INK,.13*(i%3)),LINEN,5,.014*k)
	rod(p-Vector3.UP*.48*k,p-Vector3.UP*.82*k,.033*k,RED,LINEN,12,.06*k)
	lathe(p,[-.61*k,.053*k,-.578*k,.066*k,-.544*k,.049*k,-.53*k,.055*k],GOLD,BRASS,24)
	lathe(p,[-.547*k,.041*k,-.518*k,.059*k,-.484*k,.029*k],JADE,GLAZE,20)


func _gallery(host: Node3D,network: Node3D) -> void:
	for s: float in [-1.,1.]:
		var p := Vector3(148,32,-97+s*1.94)
		_rail(host,network,p+Vector3.RIGHT*2.8,p+Vector3.RIGHT*11)
		for i in 4:
			var post := p+Vector3.RIGHT*(2.8+2.72*i)
			rod(post,post+Vector3.UP*4.2,.125,CEDAR)
			hang(post+Vector3(0,3.25,-s*.44),.72)
		for i in 5:
			var a := Vector3(149,36.82,-97)+Vector3(0,-.78*sin(i*.29),s*i*.56)
			var b := Vector3(149,36.82,-97)+Vector3(0,-.78*sin((i+1)*.29),s*(i+1)*.56)
			quad(a,b,b+Vector3.RIGHT*11,a+Vector3.RIGHT*11,JADE,TILE)
		bar(Vector3(149,36,-97+s*1.94),Vector3(160,36,-97+s*1.94),.22,.26,INK)
		bar(Vector3(149,36,-97+s*.44),Vector3(160,36,-97+s*.44),.16,.18,CEDAR)
	rod(Vector3(148.6,36.83,-97),Vector3(160.4,36.83,-97),.14,GOLD,BRASS)


# 四圈扁椭圆盘绳，最后顺着木铺面接回系船柱。截面的最低点与甲板相切。
func _spare_warp(center:Vector3) -> void:
	const STEPS:=112
	const SIDES:=6
	const R:=.030
	var line:=PackedVector3Array()
	for i in STEPS+1:
		var t:=float(i)/STEPS
		var a:=TAU*4.*t
		var r:=.152+.282*t
		line.append(center+Vector3(1.10*r*cos(a),R,.895*r*sin(a)))
	var start:=line[STEPS]
	var last:=Vector3(-94.89,1.25+R,69.83)
	for i in range(1,14):
		var t:=i/13.
		line.append(start.lerp(last,t)+Vector3(-.035*sin(PI*t),0.,0.))
	var base:=points.size()
	var along:=0.
	for i in line.size():
		var dir:Vector3=(line[mini(i+1,line.size()-1)]-line[maxi(i-1,0)]).normalized()
		var cross_axis:=dir.cross(Vector3.UP).normalized()
		if i>0: along+=line[i-1].distance_to(line[i])
		for j in SIDES:
			var a:=TAU*j/SIDES
			var radial:=Vector3.UP*cos(a)+cross_axis*sin(a)
			points.append(line[i]+radial*R)
			normals.append(radial)
			colors.append(CORD.lerp(INK,.18+.095*sin(along*57.+a*2.)))
			uv.append(Vector2(along,R*a))
			craft.append(Vector2(LINEN,0))
			if i>0:
				var prev:=base+(i-1)*SIDES
				var left:=prev+j
				var right:=prev+(j+1)%SIDES
				indices.append_array([left,right,left+SIDES,right,right+SIDES,left+SIDES])
