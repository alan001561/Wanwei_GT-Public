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
var stacks := []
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
		var tone := BRICK.lerp(CHAR,0.24+0.07*(k%4))
		solid(q,Vector2(4.35,3.55),8.0)
		body.slab(foot+Vector3(0,1.49,-0.33),8.65,7.12,4.5,CHAR)
		for j in 13:
			var a := PI*j/13
			var b := PI*(j+1)/13
			body.arch(front,2.96,1.27,a,b,back,tone.lightened(0.045*(j%3)))
			trim.arch(front + Vector3.BACK*0.12,3.83,0.56,a+0.006,b-0.006,
				Vector3.FORWARD*0.48,GOLD if j == 6 else BRICK)
		# 封山墙与斜拱的起拱线共用端点，不再以固定高度的砖排托斜拱。
		for end in [Vector3.ZERO,back]:
			var a: Vector3 = front+end
			for j in 13:
				body.tri(a,a+Vector3(cos(j*PI/13),sin(j*PI/13),0)*2.96,
					a+Vector3(cos((j+1)*PI/13),sin((j+1)*PI/13),0)*2.96,tone.darkened(0.11))
			var bottom := a+Vector3.DOWN*(a.y-foot.y-1.46)
			body.quad(bottom-Vector3.RIGHT*4.23,bottom+Vector3.RIGHT*4.23,
				a+Vector3.RIGHT*4.23,a-Vector3.RIGHT*4.23,CHAR,tone)
		for s in [-1,1]:
			var a: Vector3 = front+Vector3.RIGHT*(s*4.23)
			var b := a+back
			var low_a := a-Vector3.UP*0.73
			var low_b := b-Vector3.UP*2.65
			for j in 4:
				var c := tone.darkened(0.08*(j%2))
				body.quad(low_a.lerp(a,j*0.25),low_b.lerp(b,j*0.25),
					low_b.lerp(b,(j+1)*0.25),low_a.lerp(a,(j+1)*0.25),c.darkened(0.18),c)
			# 侧投柴口、烟熏的陶圈与釉沿
			var port := foot+Vector3(4.08*s,3.85,-1.85)
			body.rod(port-Vector3.RIGHT*s,port+Vector3.RIGHT*s*0.24,0.58,CHAR,0.43,10)
			if k%2==0:
				fire.rod(port+Vector3.RIGHT*s*0.25,port+Vector3.RIGHT*s*0.29,0.29,Color("#d86732"))
		if k==0: firebox(front)
		var ridge := front+Vector3.UP*4.29
		glaze.rod(ridge+Vector3.BACK*0.36,ridge+back,0.26,ROOF,0.32,9)
		glaze.turn(ridge,PackedVector2Array([Vector2(0.37,0),Vector2(0.52,0.36),Vector2(0.25,0.71),
			Vector2(0,1.38)]),JADE,9,{2:GOLD},Vector3(0,0,0.27))
		if k==count-1 or k==2:
			var h := 12.0 if k==2 else 19.0
			var base := foot+Vector3(0,4.8,-2)
			stacks.append(base+Vector3.UP*h)
			body.turn(base,PackedVector2Array([Vector2(2.15,0),Vector2(1.63,4),Vector2(1.17,h-1),
				Vector2(1.55,h-0.85),Vector2(1.55,h),Vector2(0.97,h),Vector2(0.85,h-2)]),
				BRICK,12,{2:tone,3:GOLD,4:ROOF,5:ASH,6:CHAR})
			for i in 3:
				var y := h-2-i*1.63
				trim.rod(base+Vector3.UP*y,base+Vector3.UP*(y+0.22),1.48+i*0.09,CHAR,-1,12)
	# 第一室前架柴棚，翘瓦翼避开拱券。
	for s in [-1,1]:
		var p := start+Vector2(5.6*s,2)
		canopy(p,2.04,4.5,4.1,true)
		solid(p,Vector2(1.7,4.0),4)
		rack(p+Vector2(0,3.6))

func firebox(front: Vector3) -> void:
	# 从后到前：炭黑炉膛、炭床、火舌、耐火内圈、刻缝拱券。
	var hearth := front+Vector3(0,-0.06,0.13)
	var door := hearth+Vector3.BACK*0.43
	var soot := Color("#281d24")
	var live := hearth+Vector3(0,-1.49,0.15)
	mouths.append(live)
	body.quad(hearth+Vector3(-1.54,-1.66,0),hearth+Vector3(1.54,-1.66,0),
		hearth+Vector3(1.54,0,0),hearth+Vector3(-1.54,0,0),Color("#843029"),soot)
	for j in 13:
		var a := j*PI/13
		var b := (j+1)*PI/13
		body.tri(hearth,hearth+Vector3(cos(a),sin(a),0)*1.22,
			hearth+Vector3(cos(b),sin(b),0)*1.22,soot)
		body.arch(door,1.55,0.7,a+0.008,b-0.008,Vector3.FORWARD*0.59,
			GOLD.darkened(0.16) if j==6 else BRICK.darkened(0.055*(j%3)))
		body.arch(door+Vector3.FORWARD*0.19,1.2,0.35,a,b,Vector3.FORWARD*0.37,
			CHAR.lerp(soot,sin(a)*0.84))
		trim.arch(hearth+Vector3.FORWARD*0.06,2.25,0.69,a+0.009,b-0.009,Vector3.FORWARD*0.12,
			BRICK.darkened(0.22+0.12*sin(j*4.4)))
	for s in [-1,1]:
		for i in 4:
			body.slab(door+Vector3(1.9*s,-i*0.54,-0.29),0.7,0.58,0.536,BRICK.darkened(0.09*(i%3)))
		body.slab(door+Vector3(1.37*s,0,-0.37),0.34,0.34,1.74,CHAR)
	body.slab(hearth+Vector3(0,-1.63,0.1),3.12,0.94,1.95,ASH.darkened(0.23))
	for i in 6:
		var p := live+Vector3((i-2.5)*0.46,-0.12,0.24)
		trim.slab(p,0.445,0.33,0.29,CHAR.lerp(BRICK,0.36+0.17*sin(i)))
	for i in 9:
		var c := live+Vector3((i-4)*0.24,-0.055,0.2+0.025*cos(i))
		fire.turn(c,PackedVector2Array([Vector2(0.15,-0.08),Vector2(0.135,0.045),Vector2(0,0.087)]),
			Color("#a13728"),5,{2:Color("#e76a2e")})
	# 后焰留在常驻色批次，视距外一样读得出开窑。各层只在投影上相交。
	for j in 5:
		var h: float = [0.99,1.76,2.21,1.39,0.83][j]
		tongue(fire,live+Vector3((j-2)*0.419,0,-0.08+j*0.022),h,0.27,
			0.16*cos(j*2.31),Color("#f57d32"),Color("#bc3826"))
	for j in 3:
		var log_pos := live+Vector3((j-1)*0.68,-0.018,0.285)
		trim.rod(log_pos-Vector3(0.31,0,0),log_pos+Vector3(0.31,0.045*cos(j),0.035),
			0.062,soot,0.049)

func tongue(batch: Clay,p: Vector3,h: float,r: float,bend: float,root: Color,tip: Color) -> void:
	var last := p+Vector3.DOWN*0.055
	var w := Vector3.RIGHT*r*0.77
	var shade := root
	for k in 5:
		var u := (k+1)*0.2
		var c := p+Vector3(bend*(sin(5*u)+u*1.85),u*h,0)
		var next := Vector3.RIGHT*r*(1.0-u*u)*(1.1+0.18*sin(6*u))
		var color := root.lerp(tip,u*u)
		if k==4: batch.tri(last-w,last+w,c,tip)
		else: batch.quad(last-w,last+w,c+next,c-next,shade,color)
		last = c
		w = next
		shade = color

func pot(p: Vector3, style: int, raw: bool, hide_far := false) -> void:
	var tint := [Color("#b67149"),Color("#94543b"),Color("#c98b5b")][style] as Color
	var enamel := tint if raw else [Color("#42978b"),Color("#185262"),Color("#933931")][style] as Color
	var wall := 0.047 if raw else 0.016
	var profile := PackedVector2Array([Vector2(0.13,0),Vector2(0.13,0.052),Vector2(0.29,0.21),
		Vector2(0.255,0.34),Vector2(0.15,0.45),Vector2(0.166,0.51),Vector2(0.166-wall,0.51),
		Vector2(0.116,0.45),Vector2(0,0.28)])
	if style == 1:
		profile = PackedVector2Array([Vector2(0.09,0),Vector2(0.1,0.044),Vector2(0.21,0.24),
			Vector2(0.175,0.42),Vector2(0.074,0.53),Vector2(0.081,0.73),Vector2(0.105,0.76),
			Vector2(0.105-wall,0.76),Vector2(0.052,0.66),Vector2(0,0.44)])
	if style == 2:
		profile = PackedVector2Array([Vector2(0.1,0),Vector2(0.105,0.034),Vector2(0.207,0.105),
			Vector2(0.29,0.25),Vector2(0.31,0.275),Vector2(0.31-wall,0.275),Vector2(0.17,0.13),Vector2(0,0.082)])
	var batch := trim if hide_far else (body if raw else glaze)
	var lip: int = [6,7,5][style]
	var rings := {1:tint.darkened(0.32),2:tint if raw else enamel.darkened(0.18),
		lip-1:enamel.lightened(0.09 if raw else 0.24),lip:tint.lightened(0.08) if raw else GOLD.darkened(0.1),
		profile.size()-1:enamel.darkened(0.48)}
	batch.turn(p,profile,enamel,10 if raw else 16,rings,Vector3.ZERO,0.035 if raw else 0.0,not raw)

func rack(q: Vector2) -> void:
	var p := Ring.at(q)
	for x in [-1.65,0.0,1.65]:
		p.y = maxf(p.y,Ring.height(q+Vector2(x,-0.42)))
	for s in [-1,1]:
		body.rod(Ring.at(q+Vector2(s*1.61,0),-0.16),p+Vector3(s*1.61,2.67,0),0.086,WOOD)
	for k in 3:
		var board := p+Vector3.UP*(0.49+k*0.91)
		body.slab(board,3.3,0.83,0.092,WOOD.lightened(k*0.07))
		for j in 4:
			pot(board+Vector3((j-1.5)*0.73,0,0),(k+j)%3,k<2,k==1)

func wheel(q: Vector2) -> void:
	var p := Ring.at(q)
	solid(q,Vector2(0.94,0.94),1.52)
	# 脚轮、木轴和留泥浆的面盘，未收口的大罐保留手指压痕。
	body.turn(p,PackedVector2Array([Vector2(0.56,-0.44),Vector2(0.54,0.12),Vector2(0.85,0.14),
		Vector2(0.83,0.23),Vector2(0.26,0.26),Vector2(0.23,0.77),Vector2(0.71,0.79),
		Vector2(0.76,0.93),Vector2(0.65,0.94),Vector2(0.64,0.89),Vector2(0,0.9)]),
		WOOD,18,{1:ASH,3:GOLD.darkened(0.26),5:Color("#b36b38"),7:CHAR,8:GOLD.darkened(0.25),10:BRICK})
	for s in [-1,1]:
		body.rod(p+Vector3(s*0.17,0.41,0),p+Vector3(s*0.55,0.78,0),0.068,WOOD,0.092)
	var clay := Color("#a55c39")
	var profile := PackedVector2Array([Vector2(0.21,0),Vector2(0.26,0.11)])
	for j in 13:
		var radius := 0.25+sin(PI*j/12)*0.16+0.013*(j%2)
		profile.append(Vector2(radius,0.13+j*0.046))
	profile.append_array(PackedVector2Array([Vector2(0.27,0.71),Vector2(0.21,0.72),
		Vector2(0.2,0.66),Vector2(0.29,0.4),Vector2(0,0.29)]))
	body.turn(p+Vector3.UP*0.9,profile,clay,18,{16:clay.lightened(0.16),19:BRICK},Vector3.ZERO,0.021)
	for s in [-1,1]:
		trim.rod(p+Vector3(0.53,0.96,0.28*s),p+Vector3(0.42,0.93,0.07*s),0.036,WOOD,0.017)

func canopy(q: Vector2, w: float, depth: float, h: float, kiln := false) -> void:
	var p := Ring.at(q)
	for s in [-1,1]:
		for z in [-1,1]:
			var top := p+Vector3(s*w*(0.51 if kiln else 0.74),h+(0.53 if kiln else 0.0),
				z*depth*(0.59 if kiln else 0.81))
			var foot := Ring.at(Vector2(top.x,top.z),-0.22) if kiln else top-Vector3.UP*(h+1.8)
			body.rod(foot,top,0.17,WOOD,0.115)
			body.rod(top-Vector3.UP*0.82,top+Vector3(-s*0.82,0,0),0.09,GOLD)
			if kiln and s==1:
				body.rod(top+Vector3.RIGHT*0.42,top-Vector3.RIGHT*(w*1.02+0.42),0.114,WOOD)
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
	fire.rod(stove+Vector3.UP*0.8,stove+Vector3.UP*0.94,0.55,Color("#cc5728"),0.41)
	glaze.turn(stove,PackedVector2Array([Vector2(0.43,0.94),Vector2(0.76,1.31),Vector2(0.78,1.39),
		Vector2(0.69,1.39),Vector2(0,1.27)]),ROOF,16,{2:GOLD.darkened(0.21),4:Color("#bd8548")})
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

const FLOW_STEP := 2.61
const FLOW_DIV := 4
const FLOW_RADIUS := 2.36

func flow_center(i: int) -> Vector2:
	return Vector2(46+sin(i*0.42)*6,-151+i*FLOW_STEP)

func flow_width(center: Vector2, side: float) -> float:
	var width := 3.65
	# 为相邻分段整段留净空，包括六棱岩柱的收分、倾斜和不规则半径。
	for i in 21:
		var bank := flow_center(i)+Vector2(side*(5.2+sin(i)),0)
		var dz := maxf(0,absf(bank.y-center.y)-FLOW_STEP/FLOW_DIV)
		if dz<FLOW_RADIUS:
			width = minf(width,(bank.x-center.x)*side-sqrt(FLOW_RADIUS*FLOW_RADIUS-dz*dz))
	return width

func flow_row(k: int) -> PackedVector3Array:
	var i := floori(float(k)/FLOW_DIV)
	var q := flow_center(i).lerp(flow_center(i+1),float(k%FLOW_DIV)/FLOW_DIV)
	var left := flow_width(q,-1)
	var right := flow_width(q,1)
	var bend := 0.061*sin(k*0.72)
	var seam := 0.38+0.083*sin(k*0.38)+0.031*cos(k*1.96)
	var heat := 0.031+0.078*pow(0.5+0.5*cos(k*0.58),2)*(1.0-k/(21.0*FLOW_DIV))
	var lanes := [-1.0,-0.81,-0.56,-seam-0.026,-seam+0.026,-0.19,bend-heat,bend,bend+heat,
		0.19,seam-0.026,seam+0.026,0.56,0.81,1.0]
	var row := PackedVector3Array()
	for j in lanes.size():
		var u: float = lanes[j]
		var ripple := 0.029*cos(0.71*k+4*u*u)+0.016*sin(j*1.6+k*0.53)
		var lift := 0.146+0.064*(1.0-absf(u))+ripple
		if j in [3,4,6,7,8,10,11]: lift -= 0.044
		if j in [2,5,9,12]: lift += 0.047
		row.append(Ring.at(q+Vector2(u*(left if u<0 else right),0),lift))
	return row

func build_flow() -> void:
	var prev := flow_row(0)
	var down := Vector3.DOWN*0.46
	var count := 21*FLOW_DIV
	for k in count:
		var row := flow_row(k+1)
		var cooling := smoothstep(0.09,0.93,float(k)/count)
		for j in range(row.size()-1):
			var batch := glaze if j in [1,4,9,12] else body
			var tone := Color("#263842").lerp(CHAR,0.4+0.3*cos(k*0.45+j*0.66))
			var top := tone.lightened(0.064 if batch==glaze else 0.027)
			if j in [3,6,7,10]:
				var center := j==6 or j==7
				var heat := (1.0-cooling)*(0.78+0.19*sin(k*0.52+0.9*j))
				if not center: heat *= 0.5+0.38*sin(k*0.89+j)
				tone = Color("#322931").lerp(Color("#cb4226"),heat)
				top = Color("#483036").lerp(Color("#f69539"),heat)
				if heat>0.21: batch = fire
				if j==7:
					var inner := top
					top = tone
					tone = inner
			batch.quad(prev[j],row[j],row[j+1],prev[j+1],tone,top)
			if k==0: body.quad(prev[j],prev[j+1],prev[j+1]+down,prev[j]+down,CHAR)
			if k==count-1: body.quad(row[j+1],row[j],row[j]+down,row[j+1]+down,ASH)
		body.quad(prev[-1],row[-1],row[-1]+down,prev[-1]+down,CHAR,ASH)
		body.quad(row[0],prev[0],prev[0]+down,row[0]+down,CHAR,ASH)
		prev = row

func valley() -> void:
	for i in 86:
		var p := Vector2.from_angle(TAU*i/86)*(158+6*sin(i*2.4))
		if p.y < -36 or (p.y>0 and absf(p.x+0.21*p.y)<65): continue
		rock(p,7.4,8.2+5.2*sin(i*2.34))
	for i in 21:
		var q := flow_center(i)
		for s in [-1,1]:
			rock(q+Vector2(s*(5.2+sin(i)),0),1.8,2.6+1.74*sin(i*1.38+s))
	build_flow()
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
