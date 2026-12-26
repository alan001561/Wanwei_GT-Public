extends RefCounted

const Clay := preload("clay.gd")
const Ring := preload("ring.gd")
const BRICK := Color("#ad543d")
const CHAR := Color("#483638")
const WOOD := Color("#754231")
const JADE := Color("#51b7a9")
const HONEY := Color("#ffb348")
const ASH := Color("#465563")
const GOLD := Color("#e4ad62")
const ROOF := Color("#245765")

var body := Clay.new()
var glaze := Clay.new()
var trim := Clay.new()
var fire := Clay.new()
var glass := Clay.new()
var mouths := []
var solids := []

func solid(p: Vector2,half: Vector2,h: float) -> void:
	solids.append({"p":p, "half":half, "h":h})

func dragon(row: int) -> void:
	var start: Vector2 = Ring.CHAMBERS[row]
	var count := 7 if row == 0 else 5
	for k in count:
		var q := start + Ring.RISE*k
		var foot := Ring.at(q)
		var front := foot + Vector3(0,2.2,3.18)
		var back := Vector3(0,1.92,-6.95)
		var tone := BRICK.lerp(CHAR,0.16+0.07*(k%4))
		solid(q,Vector2(4.35,3.55),8.0)
		body.slab(foot+Vector3(0,1.52,-0.33),8.65,7.12,4.5,CHAR)
		for j in 13:
			var a := PI*j/13
			var b := PI*(j+1)/13
			body.arch(front,2.96,1.27,a,b,back,tone.lightened(0.045*(j%3)))
			trim.arch(front + Vector3.BACK*0.12,3.83,0.56,a+0.006,b-0.006,
				Vector3.FORWARD*0.48,GOLD if j == 6 else BRICK)
		# 砌实前后山墙，洞口前退三层，火光留在拱腹内。
		for end in [Vector3.ZERO,back]:
			for j in 12:
				body.tri(front+end,front+end+Vector3(cos(j*PI/12),sin(j*PI/12),0)*3.02,
					front+end+Vector3(cos((j+1)*PI/12),sin((j+1)*PI/12),0)*3.02, tone)
		for s in [-1,1]:
			for j in 3:
				var course := foot + Vector3(s*3.39,1.57+j*0.43,0)
				body.slab(course,1.86,7.12,0.5,tone.lightened(0.05*(j%2)))
			# 侧投柴口、烟熏的陶圈与釉沿
			var port := foot+Vector3(4.08*s,3.85,-1.85)
			body.rod(port-Vector3.RIGHT*s,port+Vector3.RIGHT*s*0.24,0.58,CHAR,0.43,10)
			fire.rod(port+Vector3.RIGHT*s*0.24,port+Vector3.RIGHT*s*0.28,0.31,HONEY)
		var door := front + Vector3(0,-0.06,0.47)
		for j in 11:
			body.arch(door,1.5,0.72,j*PI/11+0.009,(j+1)*PI/11-0.009,
				Vector3.FORWARD*0.55, GOLD if j==5 else BRICK.lightened((j%3)*0.09))
			body.arch(door-Vector3.BACK*0.14,1.05,0.49,j*PI/11,(j+1)*PI/11,
				Vector3.FORWARD*0.35,CHAR)
		for s in [-1,1]:
			for i in 4:
				body.slab(door+Vector3(1.84*s,-i*0.54,-0.27),0.76,0.64,0.56,BRICK.darkened(0.08*(i%3)))
		var hearth := door - Vector3.BACK*0.27
		body.slab(hearth+Vector3.DOWN*1.66,3.21,1.55,1.7,ASH)
		for j in 11:
			body.tri(hearth,hearth+Vector3.RIGHT.rotated(Vector3.BACK,j*PI/11)*1.1,
				hearth+Vector3.RIGHT.rotated(Vector3.BACK,(j+1)*PI/11)*1.1,CHAR.darkened(0.46))
		body.quad(hearth+Vector3(-1.49,-1.66,0),hearth+Vector3(1.49,-1.66,0),
			hearth+Vector3(1.49,0,0),hearth+Vector3(-1.49,0,0),CHAR.darkened(0.46))
		if k%2 == 0:
			var live := hearth+Vector3(0,-1.49,0.18)
			mouths.append(live)
			for j in 7:
				var t := live + Vector3((j-3)*0.326,0,0.04*cos(j))
				var h := 1.05+0.9*sin((j+1)*2.5)*0.34+0.85*(1.0-absf(j-3.0)/3.0)
				fire.turn(t,PackedVector2Array([Vector2(0.21,0),Vector2(0.26,h*0.29),
					Vector2(0.13,h*0.62),Vector2(0,h)]),HONEY,6,
					{1:Color("#fff1ac"),3:Color("#f25f35")},Vector3(sin(j)*0.15,0,0.02))
			for j in 3:
				trim.rod(live+Vector3(-1.14,0.08*j,0.25),live+Vector3(1.08,0.07*j,0.4-j*0.16),
					0.095,CHAR.lightened(j*0.04))
		var ridge := front+Vector3.UP*4.29
		glaze.rod(ridge+Vector3.BACK*0.36,ridge+back,0.26,ROOF,0.32,9)
		glaze.turn(ridge,PackedVector2Array([Vector2(0.37,0),Vector2(0.52,0.36),Vector2(0.25,0.71),
			Vector2(0,1.38)]),JADE,9,{2:GOLD},Vector3(0,0,0.27))
		if k==count-1 or k==2:
			var h := 12.0 if k==2 else 19.0
			var base := foot+Vector3(0,4.8,-2)
			body.turn(base,PackedVector2Array([Vector2(2.15,0),Vector2(1.63,4),Vector2(1.17,h-1),
				Vector2(1.55,h-0.85),Vector2(1.55,h),Vector2(0.97,h),Vector2(0.85,h-2)]),
				BRICK,12,{2:tone,3:GOLD,4:ROOF,5:ASH,6:CHAR})
			for i in 3:
				var y := h-2-i*1.63
				trim.rod(base+Vector3.UP*y,base+Vector3.UP*(y+0.22),1.48+i*0.09,CHAR,-1,12)
	# 第一室前架柴棚，翘瓦翼避开拱券。
	for s in [-1,1]:
		var p := start+Vector2(5.6*s,2)
		canopy(p,2.04,4.5,4.1)
		solid(p,Vector2(1.7,4.0),4)
		rack(p+Vector2(0,3.6))

func pot(p: Vector3, style: int, raw: bool, fine := false) -> void:
	var tint := [Color("#e5bc92"),Color("#c77c59"),Color("#f5d7a2")][style] as Color
	var enamel := tint.darkened(0.07) if raw else [JADE, Color("#206476"), Color("#aa4539")][style] as Color
	var profile := PackedVector2Array([Vector2(0.13,0),Vector2(0.13,0.052),Vector2(0.29,0.21),
		Vector2(0.255,0.34),Vector2(0.15,0.45),Vector2(0.16,0.51),Vector2(0.12,0.51),
		Vector2(0.116,0.45),Vector2(0,0.28)])
	if style == 1:
		profile = PackedVector2Array([Vector2(0.09,0),Vector2(0.1,0.044),Vector2(0.21,0.24),
			Vector2(0.175,0.42),Vector2(0.074,0.53),Vector2(0.081,0.73),Vector2(0.105,0.76),
			Vector2(0.062,0.76),Vector2(0.052,0.66),Vector2(0,0.44)])
	if style == 2:
		profile = PackedVector2Array([Vector2(0.1,0),Vector2(0.105,0.034),Vector2(0.207,0.105),
			Vector2(0.29,0.25),Vector2(0.31,0.275),Vector2(0.28,0.275),Vector2(0.17,0.13),Vector2(0,0.082)])
	var batch := trim if fine else (body if raw else glaze)
	batch.turn(p,profile,enamel,14,{1:tint.darkened(0.21),2:tint, 4:enamel.lightened(0.17),
		5:tint if raw else GOLD,profile.size()-1:enamel.darkened(0.44)})

func rack(q: Vector2) -> void:
	var p := Ring.at(q)
	for s in [-1,1]:
		body.rod(p+Vector3(s*1.61,-0.6,0),p+Vector3(s*1.61,2.67,0),0.086,WOOD)
	for k in 3:
		var board := p+Vector3.UP*(0.49+k*0.91)
		body.slab(board,3.3,0.83,0.092,WOOD.lightened(k*0.07))
		for j in 4:
			pot(board+Vector3((j-1.5)*0.73,0,0),(k+j)%3,k<2,k==1)

func wheel(q: Vector2) -> void:
	var p := Ring.at(q)
	solid(q,Vector2(0.94,0.94),1.52)
	# 脚轮、木轴和留泥浆的面盘，未收口的大罐保留手指压痕。
	body.turn(p,PackedVector2Array([Vector2(0.44,-0.36),Vector2(0.47,0.12),Vector2(0.85,0.14),
		Vector2(0.83,0.23),Vector2(0.16,0.26),Vector2(0.13,0.77),Vector2(0.71,0.79),
		Vector2(0.76,0.93),Vector2(0.65,0.94),Vector2(0.64,0.89),Vector2(0,0.9)]),
		WOOD,18,{1:ASH,3:GOLD,7:CHAR,8:GOLD,10:BRICK})
	var clay := Color("#d39465")
	var profile := PackedVector2Array([Vector2(0.21,0),Vector2(0.26,0.11)])
	for j in 13:
		var radius := 0.25+sin(PI*j/12)*0.16+0.013*(j%2)
		profile.append(Vector2(radius,0.13+j*0.046))
	profile.append_array(PackedVector2Array([Vector2(0.27,0.71),Vector2(0.21,0.72),
		Vector2(0.2,0.66),Vector2(0.29,0.4),Vector2(0,0.29)]))
	body.turn(p+Vector3.UP*0.9,profile,clay,18,{16:clay.lightened(0.16),19:BRICK},Vector3.ZERO,0.021)
	for s in [-1,1]:
		trim.rod(p+Vector3(0.53,0.96,0.28*s),p+Vector3(0.42,0.93,0.07*s),0.036,WOOD,0.017)

func canopy(q: Vector2, w: float, depth: float, h: float) -> void:
	var p := Ring.at(q)
	for s in [-1,1]:
		for z in [-1,1]:
			var top := p+Vector3(s*w*0.74,h,z*depth*0.81)
			body.rod(top-Vector3.UP*(h+1.8),top,0.17,WOOD,0.115)
			body.rod(top-Vector3.UP*0.82,top+Vector3(-s*0.82,0,0),0.09,GOLD)
		for i in 8:
			var x := i*0.25-1.0
			var y := x+0.25
			var a := p+Vector3(w*x,h+w*(0.12+0.48*pow(1-absf(x),2)),0)
			var b := p+Vector3(w*y,h+w*(0.12+0.48*pow(1-absf(y),2)),0)
			var u := a+Vector3(0,0.51*pow(x,4),s*depth)
			var v := b+Vector3(0,0.51*pow(y,4),s*depth)
			if s < 0: body.quad(a,b,v,u,ROOF,ROOF.lightened(0.11))
			else: body.quad(b,a,u,v,ROOF,ROOF.lightened(0.11))
			glaze.rod(u,v,0.085,GOLD)
			trim.rod(u,a,0.065,JADE.darkened(0.3))
		var peak := p+Vector3(0,h+w*0.6,s*depth)
		body.rod(peak,p+Vector3.UP*(h+w*0.6),0.18,ROOF)
		glaze.rod(peak,peak+Vector3(0,0.57,s*0.49),0.21,GOLD,0.04)

func lamp(p: Vector3, warning := false) -> void:
	body.rod(p-Vector3.UP*0.33,p+Vector3.UP*2.77,0.13,WOOD,0.078)
	var cap := p+Vector3.UP*2.73
	body.rod(cap-Vector3.RIGHT*0.49,cap+Vector3.RIGHT*0.49,0.085,GOLD)
	for s in [-1,1] if warning else [1]:
		var bulb := cap+Vector3(s*0.37,-0.79,0)
		fire.turn(bulb,PackedVector2Array([Vector2(0.13,0),Vector2(0.29,0.18),Vector2(0.27,0.5),
			Vector2(0.13,0.72)]),HONEY if warning else JADE,8,{1:WOOD,3:GOLD})
		glaze.rod(bulb,bulb-Vector3.UP*0.32,0.035,BRICK,0.086)

func town() -> void:
	for row in 2: dragon(row)
	wheel(Vector2(83,-97))
	for i in 6:
		var q := Vector2(-146+i*14,-163-i*13) if i<3 else Vector2(79+i*15,-143+i*7)
		var base := Ring.at(q)
		solid(q,Vector2(5.4,4.5),8.5)
		body.slab(base+Vector3.UP,11,9,4,ASH)
		body.slab(base+Vector3.UP*5.7,9,7,4.8,Color("#d2a479"))
		if i%3==0:
			body.slab(base+Vector3.UP*9.8,7.3,6,4.25,WOOD)
			canopy(q,4.8,4.5,9.4)
		canopy(q,6.65,5.75,5.3)
		for j in 5:
			var x := (j-2)*1.58
			var p := base+Vector3(x,2.0,3.55)
			if j==2: body.slab(p+Vector3.UP*2.09,1.59,0.28,3.28,WOOD)
			else:
				fire.quad(p-Vector3.RIGHT*0.62,p+Vector3.RIGHT*0.62,p+Vector3(0.62,1.4,0),
					p+Vector3(-0.62,1.4,0),HONEY,GOLD)
				for dx in [-0.62,0,0.62]:
					trim.rod(p+Vector3(dx,0,0),p+Vector3(dx,1.44,0),0.049,WOOD)
		lamp(base+Vector3(3.9,1,4))
	# 古道上的敞廊，净空和侧柱各自计入通行测试。
	for i in 3:
		var q := Vector2(-200, -15+i*10)
		canopy(q,8,5.1,5)
		for s in [-1,1]:
			for z in [-4.05,4.05]:
				solid(q+Vector2(s*5.92,z),Vector2(0.22,0.22),5)
	# 分饭灶与粗陶汤钵
	var stove := Ring.at(Vector2(91,-95))
	solid(Vector2(91,-95),Vector2(1.1,1.1),1.35)
	body.turn(stove,PackedVector2Array([Vector2(1.1,-0.5),Vector2(0.88,0.63),Vector2(0.73,0.8)]),CHAR)
	fire.rod(stove+Vector3.UP*0.8,stove+Vector3.UP*1.03,0.62,HONEY,0.59)
	glaze.turn(stove,PackedVector2Array([Vector2(0.43,0.94),Vector2(0.76,1.31),Vector2(0.78,1.39),
		Vector2(0.69,1.39),Vector2(0,1.27)]),ROOF,16,{2:GOLD,4:Color("#fff1cd")})
	for q in [Vector2(-140,114),Vector2(-95,138),Vector2(-30,146)]:
		var p := Ring.at(q)
		solid(q,Vector2(6,6),7)
		body.slab(p+Vector3.UP*0.8,12,12,7,WOOD)
		for j in 12:
			glass.arch(p+Vector3(0,1,6),5.91,0.08,j*PI/12,(j+1)*PI/12,Vector3.FORWARD*12,JADE)
			for d in [-5,0,5]:
				trim.arch(p+Vector3(0,1,d),5.96,0.16,j*PI/12,(j+1)*PI/12,Vector3.FORWARD*0.2,ROOF)
		for i in 28:
			var leaf := p+Vector3((i%7)-3,0.8,floorf(i/7.0)*2-3)
			for s in [-1,1]:
				trim.tri(leaf,leaf+Vector3(s*0.83,0.74,-0.32),leaf+Vector3(0,0.5,0.53),Color("#95bc55"))

func rock(q: Vector2, radius: float, h: float) -> void:
	var p := Ring.at(q)
	var moss := Color("#72b397") if sin(q.x)>0.25 else ASH.lightened(0.19)
	body.turn(p,PackedVector2Array([Vector2(radius*1.07,-maxf(2,h)),Vector2(radius,h*0.54),
		Vector2(radius*0.89,h*0.96),Vector2(radius*0.77,h),Vector2(0,h)]),
		ASH.darkened(0.12+0.1*cos(q.y)),6,{1:Color("#263741"),3:ASH,4:moss},Vector3(0.07,0,0.03),0.09)
	solid(q,Vector2.ONE*radius,h)

func flow_point(i: int, lane: float, lift := 0.0) -> Vector3:
	var center := 46.0+sin(i*0.42)*6
	var width := 3.7+0.61*sin(i)
	var q := Vector2(center+lane*width,-151+i*2.61)
	return Ring.at(q,0.16+0.13*(1.0-absf(lane))+lift)

func valley() -> void:
	for i in 86:
		var p := Vector2.from_angle(TAU*i/86)*(158+6*sin(i*2.4))
		if p.y < -36 or (p.y>0 and absf(p.x+0.21*p.y)<65): continue
		rock(p,7.4,8.2+5.2*sin(i*2.34))
	for i in 21:
		var q := Vector2(46+sin(i*0.42)*6,-151+i*2.61)
		for s in [-1,1]:
			rock(q+Vector2(s*(5.2+sin(i)),0),1.8,2.6+1.74*sin(i*1.38+s))
			var lip := flow_point(i,s)
			var end := flow_point(i+1,s)
			body.quad(lip,end,end-Vector3.UP*0.75,lip-Vector3.UP*0.75,ASH,CHAR)
		# 熔流两侧逐顶点贴坡；湿亮凝壳夹着少量未冷却的橙红裂纹。
		for j in 8:
			var a := j*0.25-1.0
			var b := a+0.25
			var crust := glaze if j in [1,5,6] else body
			var tone := ASH.lerp(CHAR,0.35+0.29*cos(i*1.46+j*0.63))
			crust.quad(flow_point(i,a),flow_point(i+1,a),flow_point(i+1,b),flow_point(i,b),
				tone,tone.lightened(0.09))
		for j in 3:
			var v := flow_point(i,sin(i+j)*0.1+(j-1)*0.34,0.055)
			var t := flow_point(i+1,sin(i+j+1)*0.1+(j-1)*0.34,0.055)
			var r := Vector3.RIGHT*(0.08+0.04*cos(i))
			var batch := fire if i<10 and j==1 else glaze
			batch.quad(v-r,t-r,t+r,v+r,HONEY if batch==fire else ROOF,BRICK if batch==fire else ASH)
	for i in 29:
		var p := Vector2.from_angle(0.4+i*0.16)*(35+3*sin(i*1.6))
		rock(p,3.3,3.8+sin(i*0.94)*2.1)
	for i in 28:
		var a := Vector2.from_angle(3.26+i*0.063)
		var b := a.rotated(0.065)
		var v := Ring.at(a*19,0.14)
		var t := Ring.at(b*19,0.14)
		fire.quad(v,t,t+Vector3(b.x,0,b.y)*0.61,v+Vector3(a.x,0,a.y)*0.61,
			Color("#ed847b"),HONEY)
