extends RefCounted

const P = preload("19_plan.gd")
const M = preload("19_materials.gd")
const Builder = preload("19_mesh.gd")
const FOOT := Color("b68365")
const SLIP := Color("b86f4e")
const BLUE := Color("3aa9a2")
const RED := Color("b93e2c")
const IVORY := Color("e8cf99")
const Y := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
var materials: RefCounted
var inventory: Dictionary = {}

func _init(bank: RefCounted) -> void:
	materials = bank

static func dimensions(index: int) -> Vector3:
	var d: Array = P.FORMS[index]
	return Vector3(d[1],d[2],d[3])*0.001

# 母线的起点是圈足下缘。中间的停顿刻意保留，便于拉坯时看到收足和开口。
static func profile(index: int, t := 1.0) -> Array:
	var d: Array = P.FORMS[index]
	var m := dimensions(index)
	var u := smoothstep(0.18,0.93,t)
	var high := smoothstep(0.0,0.68,t)
	var lip := smoothstep(0.64,1.0,t)
	var foot := lerpf(0.050,m.z,high)
	var shoulder := lerpf(0.061,m.x*d[4],u)
	var belly := lerpf(0.048,m.x*d[5],u)
	var radius := lerpf(0.019,m.x*d[6],u)
	var h := lerpf(0.043,m.y,high)
	var w := lerpf(0.011,0.0037,lip)
	var q := minf(0.003,h*0.05)
	var floor_y := maxf(0.013,h*0.175)
	return [
		[0,0.003],[foot-0.007,0.003],[foot-0.006,0],[foot,0],[foot+0.001,0.006],
		[lerpf(foot,shoulder,0.38),h*0.16],[shoulder,h*0.275],
		[lerpf(shoulder,belly,0.62),h*0.445],[belly,h*0.62],
		[lerpf(belly,radius,0.70),h*0.845],[radius-q*0.13,h-q*1.8],
		[radius+q*lip*0.46,h-q*0.72],[radius,h],[radius-w*0.6,h+0.00028],
		[radius-w,h-0.0015],[radius-w-0.0002,h-q*1.8],
		[lerpf(belly,radius,0.70)-w,h*0.845+0.001],[belly-w,h*0.62+0.002],
		[lerpf(shoulder,belly,0.62)-w,h*0.445+0.0025],[shoulder-w*1.3,h*0.275+0.0031],
		[foot*0.75,floor_y],[foot*0.28,floor_y-0.001],[0,floor_y-0.001]]

static func _point(row: Array, a: float, h: float, petals: int, wave: float, extra := 0.0) -> Vector3:
	var t := float(row[1])/h
	var fold := wave*t*t*cos(a*petals)
	var r := (float(row[0])+extra)*(1.0+fold)
	return Vector3(cos(a)*r,row[1]+fold*0.35*r,sin(a)*r)

func bowl(index: int, glaze: int, filled := false, percent := 1.0, economy := false) -> ArrayMesh:
	var key := "%d_%d_%d_%d_%d" % [index,glaze,int(filled),roundi(percent*1000),int(economy)]
	if inventory.has(key):
		return inventory[key]
	var mesh := Builder.new(materials)
	var form: Array = P.FORMS[index]
	var dim := dimensions(index)
	var fired := glaze >= 0
	var tint := SLIP if not fired else (BLUE if glaze == 0 else RED)
	tint = tint.lerp(Color("ffeca9"),0.042 * (index%4))
	var type := M.BISQUE if not fired else (M.JADE if glaze == 0 else M.RED)
	var rings := profile(index,percent)
	var steps := 32 if economy else (72 if fired else 48)
	var petals := int(form[7])
	var wave := float(form[8])*percent
	mesh.spin(type,tint,Vector3.ZERO,rings,steps,petals,wave,tint.lightened(0.12))
	if fired:
		mesh.spin(M.BISQUE,FOOT,Vector3.ZERO,[[dim.z-0.0061,0.0029],[dim.z-0.0061,-0.00004],[dim.z+0.0001,-0.00004],[dim.z+0.0012,0.0058]],steps)
		if not economy:
			_brush(mesh,index,rings,petals,wave)
	if filled:
		var r := float(rings[16][0])-0.0006
		var level := float(rings[16][1])
		mesh.spin(M.BROTH,Color("eca549"),Vector3.ZERO,[[r,level+0.00062],[r*0.91,level],[0,level]],steps,petals,wave*0.62)
		for j in range(7):
			var theta := 2.4*j+0.3
			var c := Vector3(cos(theta)*r*0.63,level+0.001,sin(theta)*r*0.56)
			if j%2==0:
				mesh.spin(M.BISQUE,Color("ffe1a6"),c,[[0,0],[0.006,0],[0.005,0.0024],[0,0.0034]],10)
			else:
				var d := Vector3(cos(theta),0,sin(theta))
				var b := d.cross(Y)*0.0029
				mesh.quad(M.SILK,Color("789441"),c-d*0.008,c-b+Y*0.001,c+d*0.008,c+b)
	var result := mesh.build("盏_" + form[0] + "_" + str(glaze) + ("_盛汤" if filled else ""))
	if percent >= 0.999:
		inventory[key] = result
	return result

func _brush(mesh: RefCounted, index: int, rings: Array, petals: int, wave: float) -> void:
	var h := dimensions(index).y
	var motif_count := 5+index%5
	var steps := motif_count*12
	# 窑记为连绵的水波和相向的两片稻叶。以真实母线求釉上点，避免花纹穿胎。
	for j in range(steps):
		var pts: Array[Vector3] = []
		for angle in [TAU*j/steps,TAU*(j+1)/steps]:
			var off := 0.38 + 0.21*sin(motif_count*angle + index*0.81)
			for k in [off,off+0.106]:
				var r := lerpf(rings[8][0],rings[9][0],k)
				var y := lerpf(rings[8][1],rings[9][1],k)
				pts.append(_point([r,y],angle,h,petals,wave,0.0005))
		mesh.quad(M.BRONZE,IVORY,pts[0],pts[1],pts[3],pts[2])
	for j in range(motif_count):
		for side in [-1,1]:
			var a := TAU*j/motif_count+index*0.13
			var pts: Array[Vector3] = []
			for v in [Vector2(0.0,0.11),Vector2(0.022,0.65),Vector2(0.16,0.90),Vector2(0.084,0.42)]:
				var r := lerpf(rings[7][0],rings[8][0],v.y)
				var y := lerpf(rings[7][1],rings[8][1],v.y)
				pts.append(_point([r,y],a+v.x*side,h,petals,wave,0.00048))
			mesh.quad(M.BISQUE,IVORY.darkened(0.08),pts[0],pts[1],pts[2],pts[3])

func raw(t: float, form: int) -> ArrayMesh:
	if t > 0.999:
		return bowl(form,-1)
	return bowl(form,-1,false,roundf(t*38.0)/38.0)

func tray() -> ArrayMesh:
	var mesh := Builder.new(materials)
	mesh.spin(M.CEDAR,Color("76422e"),Vector3.ZERO,[[0,-0.021],[0.116,-0.021],[0.158,-0.004],
		[0.162,0.014],[0.156,0.019],[0.147,0.016],[0.138,0.002],[0.08,0.002],[0,0.002]],36)
	mesh.band(M.BRONZE,Color("af824b"),Y*0.012,0.161,0.0018,36)
	return mesh.build("托盘")
