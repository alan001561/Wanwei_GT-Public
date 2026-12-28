extends "kiln.gd"

const Shore := preload("shore.gd")

# 和 make_land 同顶点、同对角线。水线覆盖层只读取地面，不写入高度、材质状态或碰撞。
static func at(x: int,z: int) -> Vector3:
	return Vector3(x,Shore.mm(x,z)*0.001,z)

static func bed(q: Vector2) -> float:
	var x := floori(q.x/2.0)*2
	var z := floori(q.y/2.0)*2
	var u := (q.x-x)*0.5
	var v := (q.y-z)*0.5
	var b := at(x+2,z).y
	var c := at(x,z+2).y
	if u+v <= 1.0:
		return at(x,z).y*(1-u-v)+b*u+c*v
	return at(x+2,z+2).y*(u+v-1)+b*(1-v)+c*(1-u)

func strand(a: Vector3,b: Vector3,c: Vector3) -> void:
	if minf(minf(a.y,b.y),c.y)>0.46 or maxf(maxf(a.y,b.y),c.y)<-1.67:
		return
	tri(a,b,c,Color("d5f5d7"),LACE)

static func build(coast: Node3D,detail: RefCounted,mat: Material) -> void:
	var water := new()
	var bank := new()
	bank.surface = detail.surface
	for z in range(-204,-70,2):
		for x in range(-114,114,2):
			var a := at(x,z)
			var b := at(x+2,z)
			var c := at(x,z+2)
			var d := at(x+2,z+2)
			water.strand(a,b,c)
			water.strand(c,b,d)
			if abs(x) < 14 or a.y < 0.46 or a.y > 1.98:
				continue
			# 向内侧缓坡聚成簇，两岬外侧砾石较多；不在登陆路径上复制整排。
			var seed_m := sin(0.11*x+0.037*z)+cos(0.18*z-0.07*x)
			if seed_m>0.81 and a.y>0.74 and abs(x)<68:
				bank.rush(a,seed_m+x*z)
			elif seed_m < -0.95 and a.y<1.08 and (x+z)%4==0:
				bank.shingle(a,x+2.1*z)
	var sheet := water.finish(coast,"TidalLace",mat)
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.extra_cull_margin = 2.5

func rush(p: Vector3,seed_m: float) -> void:
	for i in range(9):
		var t := seed_m+i*2.4
		var ray := Vector3(cos(t),0,sin(t))
		var width := ray.cross(Vector3.UP)*(0.043+0.016*sin(t*4.3))
		var stem := p+ray*(0.13+i*0.037)
		stem.y = bed(Vector2(stem.x,stem.z))-0.04
		var h := (0.65+0.31*sin(i*0.75+seed_m))*(1.46-0.079*i)
		var mid := stem+(Vector3.UP*0.62+ray*0.11)*h
		var tip := stem+(Vector3.UP*0.87+ray*0.49+Vector3.RIGHT*0.20)*h
		var light := Color("809751").lerp(Color("e5c672"),0.45+0.4*sin(t))
		point(stem-width,Color("335f4b"),RUSH,0)
		point(stem+width,Color("466c48"),RUSH,0)
		point(mid+width,light,RUSH,0.35)
		point(stem-width,Color("335f4b"),RUSH,0)
		point(mid+width,light,RUSH,0.35)
		point(mid-width,light.darkened(0.14),RUSH,0.35)
		point(mid-width,light.darkened(0.14),RUSH,0.35)
		point(mid+width,light,RUSH,0.35)
		point(tip,light.lightened(0.22),RUSH,1)

func shingle(p: Vector3,seed_m: float) -> void:
	for i in range(3):
		var t := seed_m+2.4*i
		var q := p+Vector3(0.6*cos(t),0,0.43*sin(t))
		q.y = bed(Vector2(q.x,q.z))-0.026
		var r := 0.42-0.11*i
		mass(q,Vector3(r,r*0.41,r*(0.65+0.29*sin(t))),Color("5c7775").lerp(
			Color("cfba90"),0.46+0.41*sin(2.45*t)),t,CLAY,5)
