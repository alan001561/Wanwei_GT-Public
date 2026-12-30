extends RefCounted
## 八口灶。手艺动作可无限重试，手动对位不依赖反应速度。
const GOLD:=Color("f8cc83")
const JADE:=Color("7adcc3")
const CREAM:=Color("fff2d7")
const RED:=Color("ed794f")
const INK:=Color("092931")
const SOFT:=Color("83b4b6")
var rec:Dictionary
var kind:String
var step:=0
var cursor:=0
var lump:=Vector2i.ZERO
var taken:Array[int]=[]
var timer:=0.
var manual:=false
var blink:=0.
var hint:=""
var flash:=0.
var accept_count:=0
const LINEAR:=["cut","fire","press","pound"]
const CIRCLE:=["pleat","moon","mould","lotus","petal","scoop","roast"]
const STEPS:={"pleat":"捏褶","mould":"压花","moon":"合模","order":"递上","fire":"看锅","cut":"落面","fill":"合掌","scoop":"铲饭","roast":"翻面","pound":"落杵","petal":"拢花","press":"压一道","lotus":"灌米"}


func begin(row:Dictionary) -> void:
	rec=row
	kind=row.kind
	step=0
	cursor=0
	manual=false
	timer=0.
	taken.clear()
	blink=0.
	flash=0.
	hint=""
	accept_count=0
	if kind=="fill":
		lump=Vector2i(rec.answer[0][0],rec.answer[0][1])

func tick(dt:float) -> void:
	blink=maxf(0.,blink-dt)
	flash=maxf(0.,flash-dt)
	if kind in ["cut","pound"] and not manual:
		timer+=dt
		cursor=roundi(4.-4.*cos(timer*2.04))

func at_target() -> bool:
	if kind=="fill":
		return lump==Vector2i.ZERO
	return cursor==int(rec.answer[step])

func move(x:int,y:int) -> void:
	var turn:=x if x!=0 else y
	if turn==0:return
	hint=""
	blink=0.
	match kind:
		"fill":lump=(lump+Vector2i(x,y)).clamp(Vector2i(-2,-2),Vector2i(2,2))
		"cut","fire","press","pound":
			manual=true
			cursor=clampi(cursor+(x if x!=0 else -y),0,8)
		"order":
			cursor=posmod(cursor+turn,3)
			while cursor in taken and taken.size()<3:
				cursor=posmod(cursor+turn,3)
		_:cursor=posmod(cursor+turn,8)

func confirm() -> bool:
	if not at_target():
		blink=1.42
		match kind:
			"order":hint="这一步先试试“%s”。"%rec.items[int(rec.answer[step])]
			"fill":hint="把馅心移到正中央，还能再捏一次。"
			"cut","pound":hint="别着急。按方向键可停下金梭，慢慢对准。"
			"press":hint="顺着面坯移动，先对准小金框。"
			"fire":hint="火太旺，往左收一点。" if cursor>int(rec.answer[step]) else "还差一点，往右添火。"
			_:hint="让青色指针和金星重合。"
		return false
	if kind in ["order","lotus","scoop"]:taken.append(cursor)
	step+=1
	accept_count+=1
	hint=""
	blink=0.
	flash=.38
	if step==rec.answer.size():return true
	if kind=="order":
		move(1,0)
	elif kind=="fill":
		lump=Vector2i(rec.answer[step][0],rec.answer[step][1])
	elif kind in ["cut","pound"] and not manual:
		timer=PI/2.04 if step==1 else 0.
	return false

func control_text() -> String:
	match kind:
		"fill":return "点金圈或按方向键移馅心   E 合掌"
		"pound":return "E 落杵   ← → 停住微调"
		"press":return "← → 移动筷尖   E 压一道"
		"cut":return "E 落面   ← → 停住微调"
		"fire":return "← → 调火   E 看锅"
		"order":return "← → 选一步   E 递上"
		"pleat":return "← → 移动指尖   E 捏褶"
		_:return "← → 转动   E "+str(verb())

func verb() -> String:
	return STEPS[kind]

func pointer(p:Vector2) -> bool:
	if kind=="order" and absf(p.y)<61:
		var ix:=roundi(p.x/129.)+1
		if ix>=0 and ix<3 and ix not in taken:
			cursor=ix
			return true
	if kind in CIRCLE and p.length()<104 and p.length()>18:
		cursor=posmod(roundi(Vector2.UP.angle_to(p)*8./TAU),8)
		return false
	if kind in LINEAR and absf(p.x)<181 and absf(p.y)<49:
		manual=true
		cursor=clampi(roundi((p.x+155.)/38.75),0,8)
	if kind=="fill" and absf(p.x)<90 and absf(p.y)<90:
		lump=Vector2i(roundi(p.x/26.),roundi(p.y/26.)).clamp(Vector2i(-2,-2),Vector2i(2,2))
	return false

func draw(ui,c:Vector2) -> void:
	var ink:=RED if blink>0. else (JADE if at_target() else CREAM)
	var glow:=1.+sin(flash/.38*PI)*.09
	for i in rec.answer.size():
		var interval:=minf(47.,184./rec.answer.size())
		var p:=c+Vector2((2*i-rec.answer.size()+1)*interval,-118.)
		ui.draw_line(p-Vector2(interval*.79,0),p+Vector2(interval*.79,0),JADE if i<step else Color("416165"),4.5,true)
		if step==i:ui.draw_circle(p,4.1,GOLD,true,-1,true)
	match kind:
		"order":
			for j in 3:
				var p:=c+Vector2((j-1)*129,0)
				var hi:=cursor==j
				var col:=JADE if j in taken else (GOLD if hi else SOFT)
				ui.box(Rect2(p-Vector2(59,56),Vector2(118,112)),Color("24565a") if hi else Color("112f36"),col,1.8 if hi else .75,10)
				if j in taken:
					ui.center(p+Vector2(0,-5),["一","二","三"][taken.find(j)],29,col,true)
				else:
					ui.food_icon(p+Vector2(0,-15),str(rec.items[j]),col)
				ui.center(p+Vector2(0,33),str(rec.items[j]),17,col)
			ui.center(c+Vector2(0,95),"  /  ".join(taken.map(func(n):return rec.items[n])) if not taken.is_empty() else "从这一席的第一步开始",16,JADE)
		"fill":
			ui.draw_circle(c,83.,Color("c6d7bf"),true,-1,true)
			ui.draw_arc(c,77.,0,TAU,64,CREAM,2.,true)
			for i in range(-2,3):
				for j in range(-2,3):ui.draw_circle(c+Vector2(i*26,j*26),1.85,Color("688c7b"),true,-1,true)
			ui.draw_circle(c,20.,Color("856334"),true,-1,true)
			ui.draw_circle(c,18.,GOLD,true,-1,true)
			var p:=c+Vector2(lump)*26.
			var filling:Color={"tangyuan":Color("352929"),"hetao":Color("975129")}.get(rec.id,Color("ba5034"))
			ui.draw_circle(p,15.*glow,filling,true,-1,true)
			for j in 8:ui.draw_circle(p+Vector2.UP.rotated(j*2.4)*(3+j),2.,Color("f89a78"),true,-1,true)
		"fire","cut","press","pound":
			var target:=int(rec.answer[step])
			var pos:=c+Vector2((cursor-4)*38.75,0)
			if kind=="fire":
				var origin:=c+Vector2(0,-44.)
				for j in 9:
					var h:=9.+(cursor+1)*4.3*absf(cos(j*2.17+ui.clock*4.))
					var a:=origin+Vector2((j-4)*7,0)
					ui.draw_colored_polygon(PackedVector2Array([a-Vector2(8,0),a-Vector2(3.7,h),a+Vector2(7,0)]),RED if j%2==0 else GOLD)
				ui.draw_arc(origin,37.,.2,PI-.2,34,Color("935331"),8.,true)
			elif kind=="press":
				for i in [-1.,1.]:
					ui.box(Rect2(c+Vector2(-147,-81+i*12),Vector2(294,22)),Color("e7a956"),GOLD,1.,10)
				for i in step:ui.draw_line(c+Vector2((int(rec.answer[i])-4)*38.75,-94),c+Vector2((int(rec.answer[i])-4)*38.75,-46),Color("c37b40"),7.,true)
				ui.draw_line(pos+Vector2(11,-105),pos+Vector2(0,-47),JADE,4.,true)
			elif kind=="pound":
				var mortar:=c+Vector2(0,-67)
				ui.draw_arc(mortar,35.,0,PI,30,Color("a69172"),10.,true)
				for j in 11:ui.draw_circle(mortar+Vector2(cos(j*2.)*19.,5.+sin(j*2.3)*11.),9.,CREAM,true,-1,true)
				ui.draw_line(mortar+Vector2(19,-39),mortar+Vector2(0,6.-absf(cursor-target)*4.),GOLD,9.,true)
			else:
				for i in 3:
					var a:=c+Vector2((i-1)*70.,-60.)
					ui.draw_colored_polygon(PackedVector2Array([a+Vector2(-27,11),a+Vector2(-4,-6),a+Vector2(27,-11),a+Vector2(7,4)]),JADE if i<step else Color("ba976a"))
			ui.draw_line(c-Vector2(156,0),c+Vector2(156,0),SOFT,4.,true)
			for j in 9:
				var v:=c+Vector2((j-4)*38.75,0)
				if j==target:
					ui.box(Rect2(v-Vector2(18,15),Vector2(36,30)),Color("397365"),GOLD,1.8,7)
				ui.draw_line(v-Vector2(0,7),v+Vector2(0,7),GOLD if j==target else SOFT,2.,true)
			ui.diamond(pos,10.*glow,GOLD if not at_target() else CREAM)
			ui.center(c+Vector2(-145,41),"文火" if kind=="fire" else "轻",15,SOFT)
			ui.center(c+Vector2(145,41),"旺火" if kind=="fire" else "重",15,SOFT)
			var short_line:String="可慢慢调整" if manual else "听面叶落水的声音"
			if kind=="fire":short_line=rec.get("stages",["催开","慢煨","温在灶边"])[step]
			if kind=="press":short_line=["压中央","先左边","再右边"][step]
			if kind=="pound":short_line="等搭档收手" if not at_target() else "可以落杵了"
			ui.center(c+Vector2(0,88),short_line,20,ink,true)
		_:
			var target:=int(rec.answer[step])
			ui.draw_circle(c,76.,Color("704129"),true,-1,true)
			ui.draw_arc(c,76.,0,TAU,68,GOLD,2.5,true)
			ui.draw_arc(c,68.,0,TAU,68,Color("f7b76c"),1.5,true)
			for i in 8:
				var u:=Vector2.UP.rotated(tau_angle(i))
				var p:=c+u*77.
				ui.draw_line(c+u*68.,p,Color("e8ae64"),1.,true)
				if kind=="lotus":
					if i==0:ui.draw_circle(c,61.,Color("e8aa83"),true,-1,true)
					ui.draw_circle(c+u*41.,10.,CREAM if i in taken else Color("893723"),true,-1,true)
				elif kind=="scoop":
					for j in range(7):
						var grain:Vector2=c+u.rotated((j%3-1)*.176)*(16.+j*7.)
						ui.draw_line(grain-u*3.4,grain+u*3.4,GOLD if j%2==1 else CREAM,4.2,true)
					if i in taken:ui.draw_arc(c,63.,tau_angle(i)-PI*.56,tau_angle(i)-PI*.42,10,JADE,5.,true)
				elif kind=="petal":
					if i==0:
						for j in 5:
							var a:=Vector2.UP.rotated(j*TAU/5.)
							ui.draw_circle(c+a*37.,22.,Color("f4ad95") if j<step else Color("b57265"),true,-1,true)
							ui.draw_line(c+a*23.,c+a*48.,Color("a95646"),2.,true)
				elif kind=="roast":
					if i==0:
						var points:=PackedVector2Array()
						for j in 32:points.append(c+Vector2(32*cos(j*TAU/32.),59*sin(j*TAU/32.)).rotated(tau_angle(cursor)))
						ui.draw_colored_polygon(points,Color("c26346"))
						for j in 9:ui.draw_circle(c+Vector2(14.*sin(2.1*j),10.*(j-4)).rotated(tau_angle(cursor)),2.85,GOLD,true,-1,true)
				elif kind=="pleat":
					var q:=c+u*22.
					ui.draw_circle(q,23*glow,CREAM,true,-1,true)
					var pts:=PackedVector2Array([q+u*25.,q+u.rotated(.72)*11.,c+u.rotated(.79)*10.])
					ui.draw_polyline(pts,Color("b78452"),2.5,true)
				else:
					var v:=u.rotated(tau_angle(cursor)*.13)
					var curve:=PackedVector2Array()
					for j in range(25):
						var t:=j*TAU/24.
						curve.append(c+v*(31+22*cos(t))+v.orthogonal()*9*sin(t))
					ui.draw_colored_polygon(curve,Color("f3b656" if kind=="moon" else "f5e5b9"))
				if i==target:ui.diamond(c+u*95.,9.,GOLD)
			ui.draw_circle(c,11.,Color("de8246"),true,-1,true)
			var tip:=Vector2.UP.rotated(tau_angle(cursor))
			ui.draw_line(c+tip*42.,c+tip*81.,JADE,4.,true)
			ui.draw_circle(c+tip*65.,8.,JADE,true,-1,true)
			if at_target():ui.draw_arc(c,81.,0,TAU,64,JADE,2.,true)

func tau_angle(j:int) -> float:
	return (j%8)*TAU/8.
