extends "sugar.gd"

const SLATE := Color("45605c")
const LIME := Color("a19e79")
const BANK := Color("5e775b")
const HONEY := Color("e79334")
const WHITE := Color("fff6d9")
const TARN := Vector3(-495, MILK, 9950)
var outcrops: Array[Vector4] = []

func basin() -> void:
	# Complete outer wall down past low tide. The cream sits above the shared ocean.
	var shore := PackedVector3Array()
	for i in 72:
		var t := TAU*i/72
		shore.append(Path.water_edge(t))
	for j in shore.size():
		var a := shore[j]
		var b := shore[(j+1)%shore.size()]
		var h := U*0.43
		rocks.quad(TARN+a*1.10-U*11,TARN+b*1.10-U*11,TARN+b*1.07-U*0.53,TARN+a*1.07-U*0.53,INK,SLATE)
		rocks.quad(TARN+a*1.07-U*0.53,TARN+b*1.07-U*0.53,TARN+b*1.021+h,TARN+a*1.021+h,SLATE,LIME)
		rocks.quad(TARN+a*1.021+h,TARN+b*1.021+h,TARN+b*0.986+h,TARN+a*0.986+h,MOSS,BANK)
		rocks.quad(TARN+a*0.986+h,TARN+b*0.986+h,TARN+b*0.938-U*0.1,TARN+a*0.938-U*0.1,LIME,BANK)
		soup.tri(TARN+a,TARN+b,TARN,Color("7fb49d"),Color("83b8a5"),WHITE)
		if j%2 == 0:
			crag(TARN+a*1.022+U*rng.randf_range(0.21,0.66),2.18,2.04,2.46)
	_valley()
	_flows()
	_snacks()

func crag(top: Vector3, width: float, depth: float, height: float, green := true) -> void:
	if top.y-height < 0.55 and Vector2(top.x-TARN.x,top.z-TARN.z).length()+maxf(width,depth) > 28:
		outcrops.append(Vector4(top.x,top.z,width*1.09+0.20,depth*1.09+0.20))
	var count := 11 if width > 3.0 else 8
	var phase := rng.randf_range(-PI,PI)
	var prev := PackedVector3Array()
	var profile := [Vector2(0.91,1.0),Vector2(1.01,0.58),Vector2(0.91,0.21),
		Vector2(0.79,0.074),Vector2(0.68,0.038)]
	var colors := [INK,SLATE,Color("7c7b66"),LIME,BANK if green else LIME.lightened(0.16)]
	for k in profile.size():
		var row := PackedVector3Array()
		var q: Vector2 = profile[k]
		for j in count:
			var t := phase+j*TAU/count
			var u := ring(t)*(q.x+0.092*sin(t*3.0+phase)+0.044*cos(t*2.1+k))
			var d := U*height*q.y*(0.89+0.14*sin(j*3.89+phase))
			row.append(top+Vector3(u.x*width,0,u.z*depth)-d)
		if k:
			for j in count:
				var n := (j+1)%count
				var light := 0.10+0.12*cos(j*4.0+phase)
				var c1: Color = colors[k-1]
				var c2: Color = colors[k]
				rocks.quad(prev[j],prev[n],row[n],row[j],c1.darkened(light),c2.darkened(light))
		prev = row
	for j in count:
		rocks.tri(prev[j],prev[(j+1)%count],top,colors[-1],colors[-1],MOSS if green else CREAM)

func _valley() -> void:
	# Layered stone pillars form a saddle rather than a backdrop. Back and sides
	# descend to the sea, and the taller pillars are split by the spring.
	for m: Array in [
		[-501,16.52,9925,9.3,8.1],[-510,20.4,9927.2,6.0,7.3],[-515,25.2,9929,6.1,6.8],
		[-520,17,9931,6.8,7],[-524,12.4,9936,6.1,6.2],[-522,8.1,9944,6,7.2],
		[-492.7,21.2,9925,6.7,7.6],[-487.1,26.7,9928,5.7,6.7],[-483,18.3,9927,6,7.5],
		[-475,15.1,9931,6.6,7.6],[-469.9,12.1,9937,5.8,6.8],[-468.2,6.2,9946,5.1,7],
		[-507.6,12.4,9933,3.9,4.1],[-496.7,10.3,9934,4.1,4.6],
		[-501.9,6.38,9934,6.1,5.8],[-482,9.3,9932,5.5,4.8],
		[-480,4.8,9938.4,5.1,4.6],[-478,2.45,9945,4.3,6.1],
		[-511.9,7.2,9938,5.1,5.2],[-490.4,6.9,9938.4,4.1,5.2],
		[-515,4.4,9948,5.5,6.6],[-522,5.3,9957,5.1,6.5],
		[-468.7,4.0,9956,4.4,6.7],[-468,3.63,9966.6,3.4,4.5]]:
		var p := Vector3(m[0],m[1],m[2])
		crag(p,m[3],m[4],p.y+10.0)
		# Narrow ledges catch the light and interrupt long planes on the cliffs.
		if p.y > 10.4:
			for k in 4:
				var d := ring(0.49+0.74*k)
				var ledge := p + d*Vector3(m[3],1,m[4])*0.82
				ledge.y *= 0.56+0.35*rng.randf()
				crag(ledge,1.6+rng.randf(),1.75+rng.randf(),ledge.y+5.0)

func _flows() -> void:
	# Each fourth component is the half-width of the stream at that station.
	_rill([
		Vector4(-501,16.69,9924.5,2.90),Vector4(-501,16.68,9929,3.82),
		Vector4(-501,16.52,9931.7,3.7),Vector4(-501.2,15.96,9932.7,3.64),
		Vector4(-501.35,14.7,9933.48,3.54),Vector4(-501.45,11.84,9934.43,3.28),
		Vector4(-501.79,7.26,9935.19,3.47),Vector4(-502,6.78,9936.58,3.98),
		Vector4(-502,6.67,9938.55,4.20),Vector4(-502,6.10,9939.76,4.13),
		Vector4(-502,4.53,9940.6,4.01),Vector4(-502,1.48,9941.65,4.26),
		Vector4(-502,1.21,9942.62,4.55),Vector4(-502,0.89,9945.65,5.29)
	],X,false)
	_rill([
		Vector4(-481.2,9.47,9931,1.89),Vector4(-481.3,9.39,9935,1.83),
		Vector4(-481.5,8.46,9936.7,1.77),Vector4(-481.4,5.13,9937.93,1.96),
		Vector4(-481,5.10,9940.1,2.10),Vector4(-480.5,4.78,9942.16,2.19),
		Vector4(-480.2,3.76,9942.97,2.13),Vector4(-479.8,2.82,9943.55,2.23),
		Vector4(-479.8,2.61,9949,2.32),Vector4(-479.88,2.04,9950.99,2.14),
		Vector4(-479.64,1.35,9952.8,2.06),Vector4(-479.82,1.22,9956.9,2.13),
		Vector4(-481.24,1.13,9960.72,2.21),Vector4(-484.72,0.85,9964.30,3.91)
	],X,true)
	_rill([
		Vector4(-468.04,3.81,9966,1.62),Vector4(-470.1,3.71,9966,1.51),
		Vector4(-471.94,2.59,9966.5,1.42),Vector4(-473.26,2.19,9966.94,1.73),
		Vector4(-476.68,2.04,9967.12,1.91),Vector4(-477.84,1.76,9967.06,1.87),
		Vector4(-478.33,1.30,9967.07,1.95),Vector4(-479.75,1.12,9967.26,2.19),
		Vector4(-483.5,0.95,9967.6,2.52)
	],Z,true)
	for p: Vector3 in [Vector3(-502,1.21,9943),Vector3(-501.9,6.78,9936.57),
			Vector3(-479.57,1.28,9953.3),Vector3(-479.25,1.17,9967.14)]:
		var radius := 3.57 if p.x < -500 else 1.45
		for j in 21:
			var d := X if p.z < 9966 else Z
			var a := p + d*radius*rng.randf_range(-0.99,0.99)+U.cross(d)*rng.randf_range(-0.32,0.25)
			var r := rng.randf_range(0.12,0.56)
			foam.lathe(a,[Vector2(1.27,-0.09),Vector2(0.76,r*0.56),Vector2(0,r)],
				[Color("91c8ae"),WHITE,Color.WHITE],6,Vector3(r,0.85,r))
		_mist(p,radius,4.32 if radius>2 else 1.6)
	_mist(Path.TEA+Z*4.36+U*1.48,0.42,1.09)

func _mist(p: Vector3, radius: float, height: float) -> void:
	for i in (5 if radius>1.0 else 2):
		var phase := i*2.4+p.z*0.07
		var foot := p+ring(phase)*radius*0.62
		var start := vapour.positions.size()
		for k in 9:
			var t := k/8.0
			var a := foot+U*t*height+ring(phase+t*4.8)*t*radius*0.24
			for j in 7:
				var dir := ring(j*TAU/6)
				var v := a+dir*radius*(0.11+0.39*t)
				vapour.point(v,dir,Color(1.0,0.96,0.81,clampf(height/4.0,0.0,1.0)),Vector2(j/6.0,t))
		vapour.grid(start,6,8)

func _rill(stations: Array, side: Vector3, amber: bool) -> void:
	var origin := streams.positions.size()
	var length := 0.0
	var prior := Vector3.ZERO
	var row := PackedVector3Array()
	var spans := 14 if amber else 24
	for k in stations.size():
		var t: Vector4 = stations[k]
		var a := Vector3(t.x,t.y,t.z)
		var target: Vector4 = stations[mini(k+1,stations.size()-1)]
		var next := Vector3(target.x,target.y,target.z)
		if k:
			length += prior.distance_to(a)
		var tangent := (next-(prior if k else a)).normalized()
		var normal := tangent.cross(side).normalized()
		var fresh := PackedVector3Array()
		for j in spans+1:
			var x := float(j)/spans
			var w := (2*x-1.0)*t.w
			var h := sin(x*43.98)*0.061+0.022*cos(j*7+k*1.81)
			var p := a+side*w+normal*h
			var c := HONEY if amber else Color("badad0")
			c = c.lerp(WHITE,0.16+0.47*absf(tangent.y)+0.12*sin(x*15.0))
			if k >= stations.size()-2:
				p += tangent*(0.58*cos(x*13.0)+0.32*sin(x*4.0))
				c = c.lerp(WHITE,0.62 if k == stations.size()-1 else 0.19)
			streams.point(p,(normal+side*0.11*sin(x*48)).normalized(),c,Vector2(x*t.w*2.0,length))
			fresh.append(p)
		if k:
			for j in [0,spans]:
				var u: Vector3 = row[j]
				var v: Vector3 = fresh[j]
				var base := Vector3(v.x,0.08,v.z)
				var prev := Vector3(u.x,0.08,u.z)
				rocks.quad(u,v,base,prev,LIME,INK)
				if v.y > MILK+0.40:
					var outward := side*(1.0 if j else -1.0)
					var p := (u+v)*0.5+outward*0.82
					p.y = maxf(u.y,v.y)+0.28
					var span := Vector2(u.x-v.x,u.z-v.z).length()*0.65+0.6
					crag(p,1.39 if side==X else span,span if side==X else 1.39,p.y+1.3)
		else:
			var end := fresh[spans]
			rocks.quad(fresh[0],end,end-U*t.y,fresh[0]-U*t.y,BANK,INK)
		prior = a
		row = fresh
	streams.grid(origin,spans,stations.size()-1)

func _snacks() -> void:
	# Eddies are deliberately left open. Cluster the ingredients at bends,
	# against the bases of the arch and beside the landing.
	for site: Vector4 in [
		Vector4(-496,2.13,9969.83,1.13),Vector4(-489.23,2.32,9971.76,1.43),
		Vector4(-482.14,1.95,9970.90,1.63),Vector4(-475.3,2.05,9963.21,1.37),
		Vector4(-485.9,1.65,9960.97,1.25),Vector4(-494.51,1.64,9960.59,1.24),
		Vector4(-500.34,1.67,9964.3,1.43),Vector4(-509.9,2.16,9962.68,2.0),
		Vector4(-509.68,2.12,9950.65,2.63),Vector4(-503.80,2.02,9947.72,1.37),
		Vector4(-513.75,2.73,9954.58,1.92),Vector4(-512.66,3.03,9971.64,2.88),
		Vector4(-496.16,2.12,9945.34,1.68),Vector4(-487.60,2.66,9944.15,2.5),
		Vector4(-472.16,3.08,9951.04,2.22),Vector4(-470.09,2.54,9970.3,1.44),
		Vector4(-478.47,1.88,9984.15,1.18),Vector4(-466.48,1.98,9983.1,1.24)]:
		var p := Vector3(site.x,site.y,site.z)
		var r := site.w
		var phase := rng.randf_range(-PI,PI)
		var d := ring(phase)
		crag(p,r*1.44,r*1.22,p.y+2.0)
		snow(p-d*r*0.29-U*0.06,r*0.78,phase)
		morsel(p+d*r*0.68+U*r*0.205,r*0.34,phase+1.51,true,0.18)
		morsel(p+d*r*0.44+U.cross(d)*r*0.52+U*r*0.13,r*0.22,phase,false)
		if p.z < 9980 and p.y < 2.7:
			_eddy(p,Vector2(1.45,1.25)*r,phase)
	for fruit: Vector4 in [
			Vector4(-492.91,1.14,9968.86,0.49),Vector4(-492.1,1.11,9969.19,0.26),
			Vector4(-493.48,1.12,9969.48,-0.32),Vector4(-499.10,1.18,9961.7,-0.53),
			Vector4(-498.35,1.10,9961.07,0.25),Vector4(-501.92,1.16,9964.18,0.37),
			Vector4(-486.58,1.19,9965.51,0.42),Vector4(-487.1,1.10,9966.34,-0.31),
			Vector4(-500.67,1.19,9947.83,0.54),Vector4(-499.77,1.20,9947.22,-0.48)]:
		var pos := Vector3(fruit.x,fruit.y,fruit.z)
		var size := absf(fruit.w)
		morsel(pos,size,fruit.x*0.7,fruit.w<0,0.63)
		_eddy(pos,Vector2(1.18,1.15)*size,fruit.x)

func _eddy(p: Vector3, size: Vector2, phase: float) -> void:
	# Broken concentric wakes, not decals or extra draw surfaces.
	for k in 3:
		var c := Vector3(p.x,MILK+0.018+0.008*k,p.z)
		var step := 0.15+0.023*k
		var shade := Color("668f81") if k==0 else Color("f5deab")
		var previous := c
		var lip := c
		for j in 15:
			var t := phase+2.39*k+j*step
			var dir := ring(t)
			var edge := c+dir*(Vector3(size.x,0,size.y)+Vector3.ONE*(0.14*k+0.025*sin(7.0*t)))
			var rim := edge+dir*(0.075+0.026*k)*sin(PI*j/14)
			if j:
				foam.quad(previous,edge,rim,lip,shade,WHITE)
			previous = edge
			lip = rim
