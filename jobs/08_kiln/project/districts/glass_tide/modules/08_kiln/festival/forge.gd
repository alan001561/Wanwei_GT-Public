extends RefCounted

const Batch := preload("batch.gd")
const COPPER := Color("#a65330")
const DARK := Color("#492a2b")
const GOLD := Color("#dda154")
const GREEN := Color("#247a73")
const WOOD := Color("#703927")
const ASH := Color("#3e464e")
const HOT := Color("#ffae47")
const JADE := Color("#6aceb1")
const LEVEL := 30.8
var metal := Batch.new()
var matte := Batch.new()
var timber := Batch.new()
var food := Batch.new()
var glow := Batch.new()
var trim := Batch.new()
var fittings := Batch.new()
var mist := Batch.new()
var soup := Batch.new()
var falls := Batch.new()
var boil := Batch.new()
var froth := Batch.new()

static func radial(a: float) -> Vector3:
	return Vector3(cos(a),0,sin(a))

func vessel() -> void:
	# 岩座、迎火风口、锤纹铜腹、青绿束带、内折厚唇。
	matte.spin(Vector3.ZERO,[[13,8],[16.6,16.8],[16.7,17.4],[15.8,18.5],[14.5,19.1],[0,19.1]],
		[ASH,DARK,ASH,Color("#536063"),DARK],36,0.045)
	metal.spin(Vector3.ZERO,[[0,18.4],[14.1,18.4],[16.4,19.2],[17,20.2],[19,21.2],
		[21,23.1],[22.7,25.9],[23.4,28.3],[23.68,28.54],[23.78,29.34],
		[23.65,29.5],[23.92,31.2],[24.64,31.48],[24.85,31.92],[24.72,32.24],
		[23.08,32.24],[22.83,31.94],[22.91,31.48],[22.2,28.3],[18,23.6],[0,21]],
		[DARK,GREEN,GOLD,DARK,COPPER.darkened(0.32),COPPER,COPPER.darkened(0.16),GOLD,
		GREEN,GOLD,COPPER,DARK,COPPER,GOLD,Color("#b8753e"),GOLD,DARK,COPPER,DARK,DARK],72)
	for side in [-1,1]:
		var ear := []
		for j in 21:
			var a := PI*j/20
			# 锅耳前弓高、后弓低；从桥口和高机位都能读出中间的空隙。
			ear.append(Vector3(side*(22.6+10.7*sin(a)-1.78*sin(a*2)),
				29.5+8.5*sin(a)+5.45*sin(a*2),7.8*cos(a)))
		metal.sweep(ear,[1.13],GOLD,12,COPPER)
		for j in [1,5,10,15,19]:
			var axis: Vector3 = (ear[j+1]-ear[j-1]).normalized()
			metal.rod(ear[j]-axis*0.45,ear[j]+axis*0.45,1.32,GREEN,10)
		for z in [-1,1]:
			metal.bead(Vector3(side*21.78,29.45,z*7.57),1.82,COPPER)
	for i in 36:
		var a := TAU*i/36
		var n := radial(a)
		var t := radial(a+PI*0.5)
		var point := n*23.74+Vector3.UP*28.94
		fittings.bead(point,0.3,GOLD,6)
		glow.rod(n*16.7+Vector3.UP*17.72-t*0.76,n*16.7+Vector3.UP*17.72+t*0.76,0.24,HOT)
		var rim := n*23.89+Vector3.UP*32.25
		trim.sweep([rim-t*1.64,rim-n*0.38,rim+t*1.64,rim+n*0.38,rim-t*1.64],
			[0.072],GOLD,5,GOLD,false)
		if i%3: continue
		var loop := []
		for j in 19:
			loop.append(n*23.51+t*1.38*cos(j*TAU/18)+Vector3.UP*(26.41+1.54*sin(j*TAU/18)))
		fittings.sweep(loop,[0.235],GOLD,7,COPPER,false)
		fittings.bead(n*23.42+Vector3.UP*27.97,0.66,GREEN)

const SPILLS := [0.80,2.22,3.95,5.52]
const POOL_Y := [15.64,14.93,14.97,14.94]

func broth() -> void:
	# 圆周波列与逆向回旋的两股油花。低配也有分色，不靠贴图。
	for i in 72:
		var a := TAU*i/72
		var b := TAU*(i+1)/72
		var l := Vector3.UP*LEVEL
		var r := l
		for k in range(1,19):
			var radius := k*1.28
			var angle := k*0.074
			var p := radial(a+angle)*radius+Vector3.UP*(LEVEL+0.11*sin(a*5+k*1.27))
			var q := radial(b+angle)*radius+Vector3.UP*(LEVEL+0.11*sin(b*5+k*1.27))
			var tone := Color("#a32217").lerp(Color("#ea641f"),0.45+0.25*cos(k*0.91+a*4)+0.21*sin(k*0.89-a*3))
			if k==1: soup.tri(l,q,p,tone)
			else: soup.quad(l,r,q,p,tone,tone.lightened(0.05))
			l=p
			r=q
	for j in 4:
		var a: float = SPILLS[j]
		var y: float = POOL_Y[j]
		var pool := radial(a)*29+Vector3.UP*y
		matte.spin(pool,[[4.5,-5.5],[5.35,-0.5],[5.16,0.38],[4.75,0.59],[4.48,0.07]],
			[ASH,DARK,Color("#796050"),DARK],16,0.055)
		soup.spin(pool,[[4.63,0.14],[3.5,0.21],[1.1,0.45],[0,0.36]],
			[Color("#902829"),Color("#d45923"),HOT],24)
		var prev := PackedVector3Array()
		var dist := 0.0
		for v in [[20.2,30.61],[21.44,31.55],[22.72,32.53],[24.87,32.67],[26.03,31.96],
				[26.8,30.51],[27.51,28.4],[28.2,25.7],[28.67,21.8],[29.07,y+1],[29.64,y-0.1]]:
			var row := PackedVector3Array()
			for i in 15:
				var angle := a+(i-7)*0.016
				var p: Vector3 = radial(angle)*(v[0]+0.17*cos(2.8*i+j))+Vector3.UP*(v[1]+0.1*sin(1.9*i))
				row.append(p)
				if not prev.is_empty() and i==0: dist+=p.distance_to(prev[0])
				if not prev.is_empty() and i>0:
					var c := Color("#c5301d").lerp(Color("#ffb447"),0.51+0.41*sin(i*1.74+j))
					falls.quad(prev[i-1],prev[i],p,row[i-1],c,c.lightened(0.07))
					# 同一列共用弧长参数，亮纹越过锅沿后沿落差继续流淌。
					for corner in [prev[i-1],prev[i],p,row[i-1]]:
						var s := dist
						if corner==prev[i-1] or corner==prev[i]: s-=row[0].distance_to(prev[0])
						var phase := 0.11*sin(corner.x*1.6+corner.z*1.2)+j*0.39
						falls.texcoords.append(Vector2(s/5.4+phase,0.5))
			prev=row

func simmer() -> void:
	# 两组共用汤面原点的涌浪，分相位伸缩；泡冠以下没入汤中。
	for i in 17:
		var a := i*2.4
		var p := radial(a)*(2.0+sqrt(i)*3.06)
		var size := 0.72+0.51*cos(i*5.35)
		if i in [0,4,10]: size=1.85
		var wave := boil if i%2 else froth
		wave.spin(p,[[size*1.58,-0.27],[size*1.22,size*0.09],[size*0.76,size*0.23],
			[size*0.52,size*0.47],[size*0.34,size*0.61],[0,size*0.7]],
			[Color("#b42414"),Color("#f35d17"),Color("#d23e19"),Color("#ff8b29"),HOT],12,0.18)
		for k in 2:
			var arc := []
			for j in 9:
				var angle := a+k*PI+j*0.27
				arc.append(p+radial(angle)*size*(0.95+0.042*j)+Vector3.UP*(0.12+size*0.08))
			wave.sweep(arc,[0.018,0.05,0.089,0.11,0.09,0.063,0.045,0.032,0.014],HOT,4,Color("#e75923"))
		if size<0.78: continue
		for j in 5:
			var n := radial(a+j*1.26)
			var d := Vector3.UP*(0.87+0.34*sin(a+j*1.7))
			wave.sweep([p+n*size*0.36,p+(n*0.41+d*0.43)*size,p+(n*0.55+d*0.7)*size],
				[0.23*size,0.09*size,0.019*size],Color("#e84913"),5,HOT)
			wave.bead(p+(n*0.69+d)*size,0.109*size,HOT,5)
	for k in 4:
		var pool := radial(SPILLS[k])*29+Vector3.UP*float(POOL_Y[k])
		for i in 13:
			var n := radial(i*TAU/13)
			var root := pool+n*2.26
			var crest := root+n*0.4+Vector3.UP*(1.36+0.57*cos(i*3.06+k))
			trim.sweep([root,root+Vector3.UP*0.72,crest],[0.45,0.25,0.046],Color("#e96723"),5,HOT)
			trim.bead(crest+n*0.23+Vector3.UP*0.34,0.125,Color("#ffcb75"),5)

func vapour() -> void:
	# 渐隐的弯曲空心蒸汽柱；截面沿高度漂移，不用面向镜头的平面。
	for i in 13:
		var p := radial(3.04+i*0.42)*(15.0+3.4*sin(i*1.95))+Vector3.UP*(LEVEL-0.47)
		if i<4: p=radial(SPILLS[i])*29+Vector3.UP*float(POOL_Y[i])
		var height := (6.4 if i<4 else 9.6)+2.55*sin(i*2.3)
		var before := PackedVector3Array()
		var clear := Color("#ffdaaa",0.0)
		var tint := clear
		for j in 10:
			var u := j/9.0
			var center := p+Vector3(2.7*u*u+sin(u*7.6+i)*u,height*u,cos(u*6+i)*1.23*u)
			var tone := clear.lerp(Color("#fff5dc",0.126),sin(PI*pow(u,0.65)))
			var ring := PackedVector3Array()
			for k in 8:
				ring.append(center+radial(k*PI/4+0.21*u)*(0.52+2.08*u+0.37*sin(j*1.23+k*1.55+i)))
			if j>0:
				for k in 8: mist.quad(before[k],before[k-1],ring[k-1],ring[k],tint,tone)
			tint=tone
			before=ring

func post(p: Vector3,lantern: bool) -> void:
	matte.rod(p-Vector3.UP*0.38,p+Vector3.UP*1.27,0.16,WOOD)
	fittings.rod(p+Vector3.UP*1.09,p+Vector3.UP*1.21,0.188,GOLD)
	if not lantern:
		trim.bead(p+Vector3.UP*1.32,0.17,GREEN,6)
		return
	fittings.spin(p,[[0.21,1.19],[0.13,1.38],[0.245,1.43],[0.22,1.49]],
		[GREEN,COPPER,GOLD],8)
	glow.spin(p,[[0.17,1.47],[0.305,1.61],[0.312,1.94],[0.17,2.08]],
		[Color("#ea6923"),Color("#ffbd58"),Color("#ed7e27")],8)
	metal.spin(p,[[0.22,2.04],[0.43,2.1],[0.25,2.15],[0.08,2.32],[0,2.43]],
		[GOLD,GREEN,GREEN,GOLD],8)
	for j in 4:
		var n := radial(j*PI/2)
		trim.sweep([p+n*0.17+Vector3.UP*1.47,p+n*0.305+Vector3.UP*1.61,
			p+n*0.312+Vector3.UP*1.94,p+n*0.17+Vector3.UP*2.08],[0.018],COPPER,4)

func gateway(walk) -> void:
	var p: Vector3 = walk.spine[1]
	var side: Vector3 = (walk.right[1]-p).normalized()
	var along := side.cross(Vector3.UP)
	for s in [-1,1]:
		var foot: Vector3 = p+side*s*2.5
		matte.rod(foot-Vector3.UP*0.44,foot+Vector3.UP*4.58,0.221,WOOD,8)
		for y in [0.18,3.68,4.29]:
			metal.rod(foot+Vector3.UP*y,foot+Vector3.UP*(y+0.18),0.265,GOLD,8)
		matte.rod(foot+Vector3.UP*3.09,foot-side*s*1.1+Vector3.UP*4.08,0.14,WOOD)
		var lamp: Vector3 = foot-side*s*0.66+Vector3.UP*2.98
		var profile:=[[.093,0.0],[.141,.037],[.226,.132],[.253,.244],[.255,.36],
			[.241,.476],[.205,.56],[.148,.644],[.11,.67]]
		glow.spin(lamp,profile,[Color("#d65927"),Color("#ff9442"),HOT,
			Color("#ffdb89"),Color("#ffdc91"),HOT,Color("#ff9442"),Color("#d65927")],24)
		for i in 12:
			var rib:=[]
			for pt in profile:
				rib.append(lamp+radial(i*PI/6)*(pt[0]+.002)+Vector3.UP*pt[1])
			trim.sweep(rib,[.005],COPPER,4)
		for y in [0.,.64]:
			metal.spin(lamp+Vector3.UP*y,[[.1,-.022],[.133,-.011],[.13,.028],[.107,.044]],
				[GOLD,GREEN,GOLD],16)
		metal.rod(lamp+Vector3.UP*0.63,lamp+Vector3.UP*1.12,0.042,GOLD)
		trim.rod(lamp-Vector3.UP*0.23,lamp,0.045,Color("#ce3725"))
	var crown := p+Vector3.UP*4.18
	matte.rod(crown-side*3.13,crown+side*3.13,0.22,WOOD,8)
	metal.rod(crown-side*3.44+Vector3.UP*0.32,crown+side*3.44+Vector3.UP*0.32,0.097,GOLD)
	for s in [-1,1]:
		var prev := PackedVector3Array()
		for i in range(-8,9):
			var bend := pow(absf(i/8.0),4)
			var top := crown+side*i*0.43+Vector3.UP*(1.21+0.23*bend)
			var row := PackedVector3Array([top,top+along*s*0.43+Vector3.UP*(-0.49+0.13*bend),
				top+along*s*0.98+Vector3.UP*(-0.71+0.36*bend)])
			if i>-8:
				for j in 2: metal.quad(prev[j],prev[j+1],row[j+1],row[j],GREEN,GREEN.lightened(0.07))
				metal.rod(prev[2],row[2],0.059,GOLD,5)
			trim.sweep(Array(row),[0.062],Color("#2e625d"),5,JADE)
			prev=row

func boardwalk(walk) -> void:
	gateway(walk)
	var seal: Vector3 = walk.spine[-2]+Vector3.UP*0.012
	for i in 8:
		var n := radial(i*PI/4)
		var t := n.cross(Vector3.UP)
		var middle := seal+n*0.72
		metal.quad(seal+n*0.16,middle+t*0.218,seal+n*1.22,middle-t*0.218,GREEN,GOLD)
		glow.quad(seal+n*1.24,seal+n*1.32+t*0.055,seal+n*1.395,seal+n*1.32-t*0.055,JADE)
	for i in 32:
		var n := radial(i*PI/16)
		var t := radial((i+1)*PI/16)
		metal.quad(seal+n*1.47,seal+t*1.47,seal+t*1.54,seal+n*1.54,GOLD)
	for i in range(1,walk.spine.size()):
		var count := ceili(walk.spine[i-1].distance_to(walk.spine[i])/0.59)
		for strip in [[walk.left,walk.spine],[walk.spine,walk.right]]:
			var u: Vector3 = strip[0][i-1]
			var v: Vector3 = strip[1][i-1]
			var w: Vector3 = strip[1][i]
			var s: Vector3 = strip[0][i]
			# 沿碰撞对角线 u-w 切板，拐角的四个端点不强求共面。
			for j in count:
				var first:=timber.points.size()
				var tint := Color("#a3613d").lightened(0.045*(1+sin(i*1.65+j*5)))
				var start := float(j)/count
				for end in [(j+0.93)/count,(j+1.0)/count]:
					var a := u.lerp(s,start)
					var b := u.lerp(w,start)
					var c := v.lerp(w,start)
					var d := u.lerp(s,end)
					var e := u.lerp(w,end)
					var f := v.lerp(w,end)
					if j==0 and start==0: timber.tri(a,e,d,tint)
					else: timber.quad(a,b,e,d,tint,tint.darkened(0.08))
					if end==1: timber.tri(b,c,e,tint)
					else: timber.quad(b,c,f,e,tint,tint.darkened(0.08))
					tint=DARK
					start=end
				var t:float=(j+.5)/count
				var center:Vector3=walk.spine[i-1].lerp(walk.spine[i],t)
				var across:Vector3=(walk.right[i-1].lerp(walk.right[i],t)-center).normalized()
				var phase:=Vector2(fposmod(i*.451+j*.721,1.),fposmod(i*.631+j*.357,1.))
				for k in range(first,timber.points.size()):
					var local:Vector3=timber.points[k]-center
					timber.texcoords.append(phase+Vector2(local.dot(across),local.dot(across.cross(Vector3.UP)))*.35)
			var off := Vector3.DOWN*0.51
			matte.quad(u+off,s+off,w+off,v+off,DARK)
		if i>=2:
			var l: Vector3 = walk.left[i]
			var r: Vector3 = walk.right[i]
			matte.rod(l-Vector3.UP*0.44,r-Vector3.UP*0.44,0.32,WOOD,8)
			if i<walk.spine.size()-1:
				for p in [l,r]:
					var foot: Vector3 = Vector3(p.x,10.0,p.z)
					matte.rod(foot,p,0.41,WOOD,8)
					metal.rod(p-Vector3.UP*1.04,p-Vector3.UP*0.49,0.49,GREEN,8)
					matte.rod(p-Vector3.UP*3.6,p.lerp(walk.spine[i],0.91)-Vector3.UP*0.49,0.22,WOOD)
					matte.rod(p-Vector3.UP*4.6,p.lerp(walk.spine[i-1],0.41)-Vector3.UP*0.54,0.21,WOOD)
	for edge in [walk.left,walk.right]:
		for i in range(1,edge.size()):
			var a: Vector3 = edge[i-1]
			var b: Vector3 = edge[i]
			matte.quad(a,b,b-Vector3.UP*0.51,a-Vector3.UP*0.51,WOOD,DARK)
			if i>=2:
				matte.rod(a+Vector3.UP*1.04,b+Vector3.UP*1.04,0.106,WOOD)
				metal.rod(a+Vector3.UP*0.54,b+Vector3.UP*0.54,0.065,GREEN)
				var posts := ceili(a.distance_to(b)/3.25)
				for k in posts:
					if k>0 or i!=2: post(a.lerp(b,float(k)/posts),k==0 and i!=11)
	var end_l: Vector3 = walk.left[-1]
	var end_r: Vector3 = walk.right[-1]
	matte.quad(end_r,end_l,end_l-Vector3.UP*0.51,end_r-Vector3.UP*0.51,WOOD)
	for j in 4: post(end_l.lerp(end_r,j/3.0),j==0 or j==3)
	for y in [0.42,0.79]:
		matte.rod(end_l+Vector3.UP*y,end_r+Vector3.UP*y,0.082,WOOD)
