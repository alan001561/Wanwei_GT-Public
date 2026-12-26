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
	hang(hook-Vector3.UP*1.09,1.32)
	lathe(p,[4.25,.19,4.36,.52,4.53,.26,4.86,.025],JADE,TILE,8)
	host.wall(network,"Beacon",p+Vector3.UP*2.1,Vector3(.63,4.2,.63))
	host.add_lantern_light(hook-Vector3.UP*1.18)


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
