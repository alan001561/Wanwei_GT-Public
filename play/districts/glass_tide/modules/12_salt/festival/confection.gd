extends RefCounted

const Batch := preload("sugar_mesh.gd")
const MILK := Color("fff1cc",0.7)
const VANILLA := Color("ffcd84",0.7)
const SPONGE := Color("dc8341")
const JAM := Color("b4263e",0.8)
const COCOA := Color("703328",0.8)
const LEAF := Color("438951",0.8)
const HONEY := Color("ef851c",0.4)
const POUR := Color("fff1c3",0.3)
const PEAK := Vector3(-29,0,142)
var shell: Batch
var fine: Batch
var liquid: Batch
var obstacles: Array[Vector4] = []
var banks := PackedVector3Array()

func _init(a: Batch,b: Batch,c: Batch) -> void:
	shell = a
	fine = b
	liquid = c

func build() -> void:
	# 一座完整三层主峰；夹心和凝乳沿山背闭合，峰顶的奶油用裱花截面盘起。
	cake(PEAK,28,-3,18,SPONGE,MILK,88)
	cake(PEAK+Vector3(1,0,1),21,17.7,30,Color("e6924f"),MILK,76)
	cake(PEAK+Vector3(-0.8,0,1.5),14.5,29.8,42,Color("eea956"),MILK,68)
	_whip(PEAK+Vector3(-1,41.8,1.5),10.6,13.5)
	for i in 8:
		var dir := Vector3.RIGHT.rotated(Vector3.UP,TAU*(i+0.2)/8)
		_berry(PEAK+Vector3(-0.8,41.3,1.5)+dir*11.25,1.76+0.34*cos(i*3.7),i)
	for i in 10:
		var dir := Vector3.RIGHT.rotated(Vector3.UP,TAU*(i+0.35)/10)
		_berry(PEAK+Vector3(1,29.5,1)+dir*17.68,1.64+0.44*sin(i*4.2),i+5)
		_whip(PEAK+Vector3(1,29.7,1)+dir.rotated(Vector3.UP,0.23)*17.88,2.12,2.98)
	for i in 12:
		if i in [3,4,5]:
			continue
		var d := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/12)
		_berry(PEAK+Vector3.UP*17.55+d*24.32,2.5,i*3)
	_river()
	_cascade()
	_foothills()

func cake(p: Vector3,r: float,base: float,top: float,crumb: Color,icing: Color,n: int) -> void:
	var h := top-base
	if base < 0:
		obstacles.append(Vector4(p.x,r*1.04,p.z,top))
	var layers := [0.0,0.27,0.32,0.405,0.45,0.68,0.72,0.775,0.996]
	var scales := [1.01,1.0,0.986,1.005,1.012,0.99,0.984,0.997,0.976]
	var hues := [crumb,crumb.darkened(0.18),VANILLA,JAM,crumb.lightened(0.11),
		crumb.darkened(0.08),MILK,crumb]
	var prev := PackedVector3Array()
	var last := p
	for j in layers.size():
		var c: Vector3 = p+Vector3.UP*(base+h*layers[j])
		if j == layers.size()-1:
			c.y = top-0.18
		var ring := PackedVector3Array()
		for i in n:
			var a := TAU*i/n
			var swell := 1.0+0.017*sin(a*5+p.x)+0.011*cos(a*9+p.z)
			var ripple := (sin(a*4+base)+0.6*cos(a*7+p.z))*minf(h*0.021,0.24)
			if j == layers.size()-1:
				ripple = 0.0
			ring.append(c+Vector3(cos(a),0,sin(a))*(r*scales[j]*swell)+Vector3.UP*ripple)
		if j > 0:
			shell.skin(prev,ring,last,c,hues[j-1])
		else:
			shell.fan(ring,c,crumb.darkened(0.3),Vector3.DOWN)
		prev = ring
		last = c
	var cap := p+Vector3.UP*top
	var scale := minf(h*0.26,r*0.24)
	# 由蛋糕侧壁向外翻出圆腹滴尖，再收回成平滑的糖霜顶。
	for k in 5:
		var ring := PackedVector3Array()
		for i in n:
			var a := TAU*i/n
			var w := a*roundf(5+r*0.34)+0.78*sin(a*4+p.z)
			var drop := scale*(0.32+0.21*sin(w)+0.96*pow(0.5+0.5*cos(w+1.5),6)*(0.73+0.35*cos(a*3)))
			var radius: float = [0.942,1.005,1.036,1.015,0.93][k]
			var offset: float = [-drop*0.85,-drop-0.14,-drop*0.72,-0.15,0.0][k]
			radius += 0.015*sin(a*5+p.x)+0.009*cos(a*9+p.z)
			ring.append(cap+Vector3(cos(a)*r*radius,offset,sin(a)*r*radius))
		if k > 0:
			shell.skin(prev,ring,cap,cap,icing.darkened(0.08 if k==1 else 0.0),k==1)
		prev = ring
	shell.fan(prev,cap,icing,Vector3.UP)

func _whip(p: Vector3,r: float,h: float) -> void:
	var n := 70 if r>5 else 28
	var sides := 12 if r>5 else 8
	var prev := PackedVector3Array()
	var last := p
	for i in range(n+1):
		var f := float(i)/n
		var a := TAU*(2.51*f+0.17)
		var v := Vector3(cos(a),0,sin(a))
		var tip := smoothstep(0.81,1.0,f)
		var center := p+v*r*0.61*pow(1.0-f,1.26)+Vector3(0.14*r*tip,h*(0.10+0.73*f+0.17*tip),0)
		var width := r*(0.42-0.21*f)*(1.0-0.94*tip)
		var ring := PackedVector3Array()
		for j in sides:
			var t := TAU*j/sides
			var fold := 1.0+0.115*cos(0.5*sides*t)
			ring.append(center+(v*cos(t)+Vector3.UP*sin(t))*width*fold)
		if i:
			shell.skin(prev,ring,last,center,MILK.lerp(VANILLA,0.11+0.11*cos(a)))
		else:
			shell.fan(ring,center,MILK,v.cross(Vector3.UP)*-1)
		prev = ring
		last = center
	shell.fan(prev,last,MILK,Vector3.UP)

func _berry(p: Vector3,r: float,phase: int) -> void:
	var prev := PackedVector3Array()
	var last := p
	var heights := [0.0,0.35,0.96,1.5,1.82,2.02,2.10]
	var widths := [0.15,0.49,0.91,1.0,0.91,0.61,0.18]
	var red := Color("ce1936",0.6).lerp(Color("ff5146",0.6),0.5+0.42*sin(phase*5.7))
	var lean := Vector3(0.18*sin(phase),0,0.18*cos(phase))
	for j in heights.size():
		var center: Vector3 = p+(Vector3.UP+lean)*heights[j]*r
		var ring := shell.loop(center,widths[j]*r,10 if r<2.1 else 12)
		if j:
			shell.skin(prev,ring,last,center,red.darkened(0.19-0.03*j))
		if j in [2,3,4]:
			for k in 9:
				var side := Vector3.RIGHT.rotated(Vector3.UP,TAU*(k+0.5*(j%2))/9)
				var seed: Vector3 = center+side*widths[j]*r
				var u := side.cross(Vector3.UP)*0.051*r
				var v := Vector3.UP*0.085*r
				fine.face(seed+u,seed+v,seed-u,seed-v,Color("ffca6b",0.8),side)
		prev = ring
		last = center
	shell.fan(prev,last,LEAF,Vector3.UP)
	for i in 6:
		var dir := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/6+phase)
		var w := dir.cross(Vector3.UP)*r*0.29
		var c := last+dir*0.39*r
		var tip := last+(dir*0.87+Vector3.UP*(0.09+0.17*cos(i*3.1)))*r
		shell.face(last,c+w,tip,c-w,LEAF.lightened((i%3)*0.06),Vector3.UP)
	shell.rod(last,last+Vector3(0.19,0.35,0)*r,0.11*r,0.062*r,LEAF,5)

static func _channel(z: float) -> Vector3:
	var x := -43.0-8.0*sin((z-91)*0.142)+2.2*cos((z-83)*0.16)
	var w := 6.25+0.82*sin(0.28*z)+1.9*smoothstep(106,115,z)
	return Vector3(x,4.4+(z-71)*0.036,w)

static func in_river(q: Vector2) -> bool:
	if q.y < 71 or q.y > 116:
		return false
	var c := _channel(q.y)
	return absf(q.x-c.x) < c.z+1.67

func _river() -> void:
	# UV.y 是从瀑潭向下游累计的米数，流纹不会在弯道反转。
	var dist := 0.0
	for i in range(116,71,-1):
		var a := _channel(i)
		var b := _channel(i-1)
		var u := Vector3(a.x,a.y,i)
		var v := Vector3(b.x,b.y,i-1)
		var run := dist+u.distance_to(v)
		liquid.face(u-Vector3.RIGHT*a.z,u+Vector3.RIGHT*a.z,v+Vector3.RIGHT*b.z,v-Vector3.RIGHT*b.z,HONEY,Vector3.UP,
			Vector2(-1,dist),Vector2(1,dist),Vector2(1,run),Vector2(-1,run))
		for s: float in [-1,1]:
			var p := u+Vector3.RIGHT*s*a.z
			var q := v+Vector3.RIGHT*s*b.z
			var lip := Vector3(0.48*s,0.23,0)
			var rim := Vector3(1.37*s,0.13,0)
			shell.face(p,p+lip,q+lip,q,MILK,Vector3.UP)
			shell.face(p+lip,p+rim,q+rim,q+lip,VANILLA,Vector3.UP)
			shell.face(p+rim,p+rim-Vector3.UP*0.54,q+rim-Vector3.UP*0.54,q+rim,MILK,Vector3.RIGHT*s)
			shell.face(p+rim-Vector3.UP*0.54,p+rim-Vector3.UP*9,q+rim-Vector3.UP*9,q+rim-Vector3.UP*0.54,SPONGE,Vector3.RIGHT*s)
			_bank(p+rim,q+rim)
		dist = run
	for z: float in [71,116]:
		var c := _channel(z)
		var p := Vector3(c.x,c.y,z)
		var span := Vector3.RIGHT*(c.z+1.37)
		shell.face(p-span,p+span,p+span-Vector3.UP*8,p-span-Vector3.UP*8,COCOA,Vector3.BACK*(z-90))
		_bank(p-span,p+span)

func _bank(a: Vector3,b: Vector3) -> void:
	var drop := Vector3.DOWN*9.0
	banks.append_array(PackedVector3Array([a,b,b+drop,a,b+drop,a+drop]))

func _cascade() -> void:
	var path := PackedVector3Array([Vector3(-38,18.13,123),Vector3(-40.6,18.32,118),
		Vector3(-42,18.09,116.5),Vector3(-42.6,17.45,115.74),Vector3(-43,16.2,115.1),
		Vector3(-43.7,13.8,114.6),Vector3(-44.2,10.1,114.2),Vector3(-44.8,5.84,113.1)])
	var side := Vector3(0.9,0,-0.436).normalized()
	var away := Vector3(-side.z,0,side.x)*-1
	var last := PackedVector3Array()
	var distance := 0.0
	for i in path.size():
		var section := PackedVector3Array()
		var run := 0.0 if i == 0 else path[i].distance_to(path[i-1])
		var width := 4.2+0.57*cos(i*0.84)
		for j in 19:
			var u := (j-9)/9.0
			var ripple := 0.19*sin(j*2.14+0.17*i)+0.11*cos(j*1.4)
			var pos := path[i]+side*width*u+away*(ripple-0.44*u*u)
			section.append(pos)
			if i == 0 or j == 0:
				continue
			var t := (j-10)/9.0
			liquid.face(last[j-1],last[j],pos,section[j-1],POUR,Vector3.UP if i<4 else away,
				Vector2(t,distance),Vector2(u,distance),Vector2(u,distance+run),Vector2(t,distance+run))
		last = section
		distance += run
	for i in 15:
		var p := path[-1]+side*(i-7)*0.61+away*(1+sin(i*4.5))
		var r := 0.43+0.29*(1+cos(i*2.17))
		liquid.rod(p-Vector3.UP*0.18,p+Vector3.UP*r*0.68,r,r*0.72,Color("fff5d7",0.2),8)
		liquid.rod(p+Vector3.UP*r*0.68,p+Vector3.UP*r*0.94,r*0.72,r*0.19,Color("fff5d7",0.2),8)

func _foothills() -> void:
	# 近岸和河尾做成餐盘般的台地，两侧的瑞卷从桥上可望见螺旋切面。
	for row in [[-71,126,13,13],[-67,158,16,22],[18,145,18,26],[51,129,13,22],
			[-68,82,6.7,8.7],[-39,70,6.8,5.1],[-34,106,4.2,7.9],[-7,116,6,10]]:
		var p := Vector3(row[0],0,row[1])
		var r: float = row[2]
		var y: float = row[3]
		cake(p,r,-4,y,SPONGE.lightened(0.06),COCOA if r == 16 else MILK,40)
		if r == 13 or r == 18:
			_roll(p+Vector3.UP*(y+0.39*r),r*0.55)
		else:
			_whip(p+Vector3.UP*y,r*0.57,r*0.73)
		for i in 4:
			var d := Vector3.RIGHT.rotated(Vector3.UP,TAU*(i+0.25)/4.0)
			_berry(p+Vector3.UP*(y-0.055*r)+d*r*0.72,minf(2.85,r*0.20),i+int(r))

func _roll(p: Vector3,r: float) -> void:
	var axis := Vector3(0.32,0,0.948).normalized()
	var side := Vector3.UP.cross(axis)
	var span := axis*r*0.71
	shell.rod(p-span,p+span,r,r,SPONGE,36)
	for sign_side: float in [-1,1]:
		var center := p+span*sign_side
		var dir := axis*sign_side
		var start := center+dir*0.025
		shell.rod(center,start,0.917*r,0.905*r,VANILLA,36)
		for j in 66:
			var a := TAU*2.27*j/66
			var b := TAU*2.27*(j+1)/66
			var u := side*cos(a)+Vector3.UP*sin(a)
			var v := side*cos(b)+Vector3.UP*sin(b)
			var da := 0.045+0.697*j/66
			var db := 0.045+0.697*(j+1)/66
			var q := start+dir*0.03
			shell.face(q+u*da*r,q+v*db*r,q+v*(db+0.086)*r,q+u*(da+0.086)*r,JAM,dir)
			shell.face(q+u*(da+0.086)*r,q+v*(db+0.086)*r,q+v*(db+0.167)*r,q+u*(da+0.167)*r,MILK,dir)
	_whip(p+Vector3.UP*r*0.94,r*0.52,r*0.56)
