extends RefCounted

const Routes=preload("../land/28_routes.gd")
const Contact=preload("../land/28_contact.gd")
const NAMES:=["麦梁木台","页岩石基","干砌石墙","穿斗板壁","锻带木门","菱花格窗","窑砖拱门","绞绳栏","杉木撑柱","石墩柱","系梁","穿榫楼板","直跑楼梯","折返楼梯","单坡赭瓦棚","束麦人字顶","铜脊筒瓦顶","接雨天沟","陶膛面包窑","揉面长案","醒面架","手摇石磨","束口麦囤","榫卯条凳","折饼食桌","谷灯","迎客踏步","晒麦篱"]
const EXPLAIN:=["四角随坡落脚","石坪可承两层","墙承屋面与楼板","隔风木壁","近前开合，留出门轴","低窗台和格棂","无需门扇即可通行","临空护栏","立在转角承重","立在转角承重","同一边需两根柱","相对的墙或两道系梁","面向相邻楼板上行","折回上到身后楼板","背面承重，前沿自带双柱","相对两面有承重","相对两面有承重","接在已有的屋面","有墙与顶才能点火","揉面与割包","面坯在此静置","把麦粒磨成面粉","取一把麦粒","坐下歇脚","在家分享余饼","为新屋点灯","落差大的台口加阶","晒麦与晾绳"]
const COST:=[
	Vector3i(6,2,0),Vector3i(2,7,0),Vector3i(1,5,0),Vector3i(4,0,0),
	Vector3i(5,2,0),Vector3i(3,2,1),Vector3i(1,3,4),Vector3i(2,0,0),
	Vector3i(2,1,0),Vector3i(0,3,0),Vector3i(2,0,0),Vector3i(6,0,0),
	Vector3i(7,0,0),Vector3i(9,0,0),Vector3i(3,0,4),Vector3i(5,0,1),
	Vector3i(4,0,6),Vector3i(1,0,2),Vector3i(1,4,5),Vector3i(3,0,0),
	Vector3i(4,0,2),Vector3i(2,4,0),Vector3i(3,0,0),Vector3i(2,0,0),
	Vector3i(3,0,2),Vector3i(1,1,1),Vector3i(1,3,0),Vector3i(2,0,0)
]
const INITIAL:=Vector3i(184,152,86)
const SIDE:=[2,3,4,5,6,7,27]
const LOAD:=[2,3,4,5,6,10]
const TOP:=[14,15,16]
const TREAD:=[12,13]
const BASE:=[0,1]
const POSTS:=[8,9]
const FIT:=[18,19,20,21,22,23,24,25]
const SIZES:={
	18:Vector3(1.68,2.33,1.77),19:Vector3(1.47,.891,.84),20:Vector3(1.40,1.71,.92),
	21:Vector3(1.264,1.39,1.514),22:Vector3(1.165,1.45,1.165),23:Vector3(1.476,.48,.527),
	24:Vector3(1.584,1.26,.91),25:Vector3(.706,2.25,.452)
}
const NONE:=Vector3(0,-999,0)
var contact
var supplied:=false
var records:Array=[]
var uid:=1
var revision:=0

func _init(solver) -> void:
	contact=solver

static func turn(off:Vector3,a:float) -> Vector3:
	return off.rotated(Vector3.UP,a)

static func side_angle(side:int) -> float:
	return posmod(side,4)*PI*.5

static func side_vector(side:int,yaw:float) -> Vector3:
	return turn(Vector3.FORWARD,yaw+side_angle(side))

static func fail(text:String) -> Dictionary:
	return {"ok":false,"message":text}

func inventory() -> Vector3i:
	var result:=INITIAL if supplied else Vector3i.ZERO
	for r in records:result-=COST[r.kind]
	return result

func by_id(serial:int) -> Dictionary:
	for r in records:
		if r.uid==serial:return r
	return {}

func list_on(base:int,kinds:Array,side:=-1) -> Array:
	var result:=[]
	for item in records:
		if item.base==base and item.kind in kinds and (side<0 or item.side==side):result.append(item)
	return result

func on(base:int,kinds:Array,side:=-1) -> Dictionary:
	for item in records:
		if item.base==base and item.kind in kinds and (side<0 or item.side==side):return item
	return {}

func closest_pad(cursor:Vector3,limit:=3.41) -> Dictionary:
	var found:={}
	var best:=limit
	for item in records:
		if item.kind not in [0,1,11]:continue
		var d:Vector3=item.at-cursor
		d.y*=1.42
		if d.length()<best:
			found=item
			best=d.length()
	return found

func neighbor(pad:Dictionary,side:int,upper:=false) -> Dictionary:
	var dest:Vector3=pad.at+side_vector(side,pad.yaw)*4.
	for r in records:
		if r.kind not in ([11] if upper else BASE):continue
		if absf(r.at.x-dest.x)<.055 and absf(r.at.z-dest.z)<.055 and absf(sin(2.*(r.yaw-pad.yaw)))<.01:return r
	return {}

static func intersects(a:Vector3,sa:Vector3,ya:float,b:Vector3,sb:Vector3,yb:float,gap:=-.003) -> bool:
	var ax:=turn(Vector3.RIGHT,ya)
	var az:=turn(Vector3.BACK,ya)
	var bx:=turn(Vector3.RIGHT,yb)
	var bz:=turn(Vector3.BACK,yb)
	for u in [ax,az,bx,bz]:
		var r:=.5*(sa.x*absf(ax.dot(u))+sa.z*absf(az.dot(u))+sb.x*absf(bx.dot(u))+sb.z*absf(bz.dot(u)))
		if absf((b-a).dot(u))>=r+gap:return false
	return true

func _site_clear(p:Vector3,yaw:float,span:=Vector3(4,0,4)) -> bool:
	# 保留公用路牌、边桩的真实体积，不能把它们埋进自由旋转的台面。
	var reach:=Vector3(2.98,0,2.98)
	var lo:=Contact.key(p-reach)
	var hi:=Contact.key(p+reach)
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			for o in contact.solids.get(Vector2i(x,z),[]):
				if o.top<p.y-1.56 or o.bottom>p.y+7.:continue
				if intersects(p,span,yaw,o.p,o.half*2.,o.yaw,.035):return false
	return true

func _footing(r:Dictionary,point:Vector3,angle:float,snap:bool,exact:bool) -> Dictionary:
	var p:=point
	var yaw:=angle
	var support:={}
	if snap and not exact:
		var best:=2.25
		for tile in records:
			if tile.kind not in BASE:continue
			for k in 4:
				var trial:Vector3=tile.at+side_vector(k,tile.yaw)*4.
				var d:=Vector2(trial.x-point.x,trial.z-point.z).length()
				if d<best:
					best=d
					p=trial
					yaw=tile.yaw
					support=tile
		if support.is_empty():
			p.x=snappedf(p.x+10.,4.)-10.
			p.z=snappedf(p.z-4096.+14.,4.)+4082.
			yaw=snappedf(yaw,PI*.5)
	r.at=p
	r.yaw=yaw
	var parcel:=Routes.site(p)
	if parcel<0:return fail("在三处晒场的桩线里安放，保留村路")
	var peak:float=-INF
	var legs:=[]
	for x in [-2.,0.,2.]:
		for z in [-2.,0.,2.]:
			var corner:=Vector3(p.x,-200,p.z)+turn(Vector3(x,0,z),yaw)
			if Routes.site(corner,.133)!=parcel:return fail("台角越过晒场边桩")
			var ground:float=contact.pick_floor(corner,true)
			if not is_finite(ground):return fail("台下没有可承重的地面")
			peak=maxf(peak,ground)
			if absf(x)>1. and absf(z)>1.:
				var foot:=Vector3(p.x,-200,p.z)+turn(Vector3(x*.89,0,z*.89),yaw)
				foot.y=contact.pick_floor(foot,true)
				legs.append(foot)
	for tile in records:
		if tile.kind not in BASE:continue
		if intersects(p,Vector3(4,0,4),yaw,tile.at,Vector3(4,0,4),tile.yaw):
			return fail("台基相叠，向外移一格")
	var floor_min:=peak+(.221 if r.kind==1 else .208)
	p.y=floor_min
	if not _site_clear(p,yaw):return fail("台脚会压住公用的路标或边桩")
	if exact:
		if point.y<floor_min-.005 or point.y>floor_min+.667:return fail("存档台面未接坡地")
		p.y=point.y
	elif not support.is_empty() and support.at.y>=floor_min-.005 and support.at.y-floor_min<.458:
		p.y=support.at.y
	for foot in legs:
		if p.y-foot.y>1.41:return fail("撑脚过高，请向缓坡移一步")
	r.legs=legs
	r.at=p
	return {}

func _opposite(base:int) -> Array:
	for i in 2:
		var a:=on(base,LOAD,i)
		var b:=on(base,LOAD,i+2)
		if not a.is_empty() and not b.is_empty():return [a.uid,b.uid]
	return []

func _furnish(r:Dictionary,platform:Dictionary,cursor:Vector3,snap:bool,exact:bool) -> Dictionary:
	var relative:=turn(cursor-platform.at,-platform.yaw)
	relative.y=0.
	var slots:=[Vector3(-.84,0,-.811),Vector3(.839,0,-.811),Vector3(.836,0,.872),Vector3(-.83,0,.872)]
	if snap and not exact:
		slots.sort_custom(func(x,y):return relative.distance_squared_to(x)<relative.distance_squared_to(y)-.001)
	else:slots=[relative]
	var size:Vector3=SIZES[r.kind]
	var offset:Vector3=specs(r)[0][0]
	for trial in slots:
		var candidate:Vector3=platform.at+turn(trial,platform.yaw)
		var delta:float=r.yaw-platform.yaw
		var middle:Vector3=trial+turn(offset,delta)
		var w:float=.5*(size.x*absf(cos(delta))+size.z*absf(sin(delta)))
		var d:float=.5*(size.z*absf(cos(delta))+size.x*absf(sin(delta)))
		if absf(middle.x)+w>1.715 or absf(middle.z)+d>1.719:continue
		var collision:=false
		for other in list_on(platform.uid,FIT):
			var origin:Vector3=other.at+turn(specs(other)[0][0],other.yaw)
			if intersects(candidate+turn(offset,r.yaw),size,r.yaw,origin,SIZES[other.kind],other.yaw,.047):collision=true
		if not collision:
			r.at=candidate
			return {}
	return fail("器物会挤到墙脚或邻件，请换角落")

func _attachment(r:Dictionary,pad:Dictionary,cursor:Vector3,angle:float,snap:bool,exact:bool) -> Dictionary:
	var k:int=r.kind
	var side:=posmod(roundi((angle-pad.yaw)/(PI*.5)),4)
	r.at=pad.at
	r.yaw=pad.yaw+side_angle(side)
	r.side=side
	r.base=pad.uid
	r.need=[pad.uid]
	var overhead:=on(pad.uid,[11,14,15,16])
	var stair:=on(pad.uid,TREAD)
	if k in SIDE:
		if not on(pad.uid,SIDE+[10],side).is_empty():return fail("这一边已有构件")
		if k not in [4,6] and not on(pad.uid,[26],(side+2)%4).is_empty():return fail("踏步前须保留入口")
		var nearby:=neighbor(pad,side,pad.kind==11)
		if not nearby.is_empty():
			var face:=posmod(side+2+roundi((pad.yaw-nearby.yaw)/(PI*.5)),4)
			if not on(nearby.uid,SIDE,face).is_empty():return fail("共墙另一侧已有构件")
			if k in [4,6] and absf(nearby.at.y-pad.at.y)>.324:return fail("门下需要相近的落脚面")
		if not on(pad.uid,POSTS,side).is_empty() or not on(pad.uid,POSTS,(side+1)%4).is_empty():
			return fail("柱脚占着墙端，可在柱间架系梁")
		if not stair.is_empty() and posmod(stair.side-side,2)==0:return fail("给阶梯起落口留路")
		for other in records:
			if other.kind in TREAD and other.landing==pad.uid and other.exit_side==side:return fail("给楼梯出口留路")
	elif k in POSTS:
		if not on(pad.uid,POSTS,side).is_empty():return fail("转角已有柱子")
		if not on(pad.uid,SIDE,side).is_empty() or not on(pad.uid,SIDE,posmod(side-1,4)).is_empty():
			return fail("转角已由墙体承重")
		r.at+=turn(Vector3(1.834,0,-1.834),r.yaw)
	elif k==10:
		if not on(pad.uid,LOAD,side).is_empty():return fail("此处已有承重")
		var left:=on(pad.uid,POSTS,side)
		var right:=on(pad.uid,POSTS,(side+1)%4)
		if left.is_empty() or right.is_empty():return fail("系梁两端各要一根柱")
		r.need.append_array([left.uid,right.uid])
	elif k==11 or k in TOP:
		if not overhead.is_empty():return fail("上方已经封顶")
		if not stair.is_empty():return fail("此格是楼梯井，需保持挑空")
		if k==11 and pad.kind==11:return fail("楼面只能架到第二层")
		if k==14:
			var behind:=on(pad.uid,LOAD,side)
			if behind.is_empty():return fail("棚后需要一面墙或一道系梁")
			r.need.append(behind.uid)
		else:
			var loads:=_opposite(pad.uid)
			if loads.is_empty():return fail("须由两面相对的墙或系梁跨接")
			r.need.append_array(loads)
		if k==11:
			r.at.y+=3.2
			r.yaw=pad.yaw
			r.joist=by_id(r.need[1]).yaw-pad.yaw
			r.side=0
	elif k in TREAD:
		if pad.kind==11 or not stair.is_empty() or not overhead.is_empty():return fail("楼梯需要一格挑空底台")
		if not list_on(pad.uid,FIT).is_empty():return fail("先腾出完整的楼梯井")
		var high_side:=side if k==12 else (side+2)%4
		var upper:=neighbor(pad,high_side,true)
		if upper.is_empty():return fail("梯顶需接相邻楼板，转动方向再试")
		if absf(upper.at.y-pad.at.y-3.2)>.139:return fail("两台高差过大，请在同一坡向接台")
		var exit_side:=posmod(high_side+2+roundi((pad.yaw-upper.yaw)/(PI*.5)),4)
		if not on(upper.uid,SIDE,exit_side).is_empty():return fail("梯顶被上层墙脚堵住")
		for s in [side,(side+2)%4]:
			if not on(pad.uid,SIDE,s).is_empty():return fail("楼梯井两端都需留空")
		r.landing=upper.uid
		r.exit_side=exit_side
		r.need.append(upper.uid)
	elif k==17:
		if overhead.is_empty() or overhead.kind not in TOP:return fail("先盖屋面再接雨")
		if not on(pad.uid,[17]).is_empty():return fail("这片屋面已接雨")
		r.yaw=overhead.yaw
		r.side=overhead.side
		r.need.append(overhead.uid)
	elif k==26:
		if pad.kind==11:return fail("踏步须落在地面")
		var edge:=(side+2)%4
		if not on(pad.uid,[26],side).is_empty() or not neighbor(pad,edge).is_empty():return fail("台口已接地")
		if not on(pad.uid,[2,3,5,7,27],edge).is_empty():return fail("请将踏步对准开口")
		var foot:Vector3=r.at+turn(Vector3(0,0,2.91),r.yaw)
		if Routes.site(foot,.67)<0:return fail("入口阶不能伸出地界")
		var depth:float=r.at.y-contact.pick_floor(foot,true)
		if depth<.213:return fail("此处可直接走上，请在坡低的一面设阶")
		r.factor=clampf(depth/.664,.346,1.403)
	elif k in FIT:
		if not stair.is_empty():return fail("楼梯间要留出回身处")
		if not snap:r.yaw=angle
		return _furnish(r,pad,cursor,snap,exact)
	else:return fail("未登记的构件")
	return {}

static func specs(r:Dictionary) -> Array:
	# 局部中心、真实外包络、附加偏航、是否为行走面。
	var a:=[]
	match r.kind:
		0,1,11:
			var h:=.214 if r.kind==1 else .204
			a.append([Vector3(0,-h*.5,0),Vector3(4,h,4),0.,true])
			if r.kind==11:
				for x in [-1.28,0.,1.28]:
					a.append([turn(Vector3(x,-.289,0),r.joist),Vector3(.176,.178,3.666),r.joist,false])
		2,3,5:
			a.append([Vector3(0,1.6,-1.85),Vector3(4,3.2,.3),0.,false])
			if r.kind==5:
				for h in [1.,2.85]:a.append([Vector3(0,h,-1.85),Vector3(2.696,.129,.392),0.,false])
		4,6:
			for x in [-1.494,1.494]:a.append([Vector3(x,1.6,-1.85),Vector3(1.012,3.2,.328),0.,false])
			a.append([Vector3(0,2.865,-1.85),Vector3(2,.67,.319),0.,false])
			if r.kind==4:
				var angle:=PI*.5 if r.open else 0.
				a.append([Vector3(-.98,1.256,-1.85)+turn(Vector3(.98,0,.014),angle),Vector3(1.96,2.465,.187),angle,false])
		7,27:
			var h:=1.11 if r.kind==7 else 1.836
			a.append([Vector3(0,h*.5,-1.85),Vector3(3.97,h,.227),0.,false])
		8,9:
			a.append([Vector3(0,1.498,0),Vector3(.326,2.998,.326),0.,false])
		10:
			a.append([Vector3(0,2.995,-1.85),Vector3(4,.192,.248),0.,false])
		12,13:
			var split:bool=r.kind==13
			for i in 16:
				var x:=(-.88 if i<8 else .88) if split else 0.
				var z:=((1.8-(i+.5)*.35) if i<8 else -1+(i-7.5)*.35) if split else 2-(i+.5)*.25
				a.append([Vector3(x,.2*(i+1)-.1,z),Vector3(1.6,.2,.35 if split else .25),0.,true])
				for side in [-1,1]:
					if split and absf(x+side*.704)<.3 and z<-.706:continue
					a.append([Vector3(x+side*.704,.2*i+.456,z),Vector3(.1,.965,.358 if split else .257),0.,false])
			if split:
				a.append([Vector3(0,1.517,-1.5),Vector3(3.36,.166,1.),0.,true])
				a.append([Vector3(.88,3.136,1.9),Vector3(1.6,.128,.2),0.,true])
				for x in [-1.52,1.52]:a.append([Vector3(x,.73,-1.84),Vector3(.148,1.46,.152),0.,false])
			else:
				a.append([Vector3(0,-.087,2.247),Vector3(1.653,.174,.494),0.,true])
		14:
			for side in [-1,1]:a.append([Vector3(side*1.846,1.43,1.854),Vector3(.208,2.86,.213),0.,false])
			for i in 8:
				a.append([Vector3(0,3.326-i*.049,(i-3.5)*.569),Vector3(4.367,.431,.57),0.,false])
		15,16:
			var ridge:=4.55 if r.kind==15 else 4.278
			for i in 10:
				a.append([Vector3((i-4.5)*.461,lerpf(ridge+.203,3.162,absf(i-4.5)/5.),0),Vector3(.464,.447,4.69),0.,false])
			for z in [-1.843,0.,1.843]:a.append([Vector3(0,3.183,z),Vector3(4.19,.191,.169),0.,false])
		17:
			a.append([Vector3(1.833,1.61,2.324),Vector3(.216,2.56,.219),0.,false])
		25:
			a.append([Vector3(.148,1.122,0),SIZES[25],0.,false])
		26:
			for i in 3:
				a.append([Vector3(0,(-.18*(i+1)-.083)*r.factor,2.181+i*.364),Vector3(2.021,.166*r.factor,.364),0.,true])
		_:
			if SIZES.has(r.kind):
				var d:Vector3=SIZES[r.kind]
				var offset:float={18:.042,21:.126}.get(r.kind,0.)
				a.append([Vector3(0,d.y*.5,offset),d,0.,false])
	return a

func _hits_actor(r:Dictionary,player:Vector3) -> bool:
	if player==NONE:return false
	for spec in specs(r):
		var block:=Contact.Barrier.new(r.at+turn(spec[0],r.yaw),spec[1],r.yaw+spec[2],"")
		if block.hits(player,Contact.RADIUS,Contact.HEIGHT):return true
	return false

func _door_clear(doorway:Dictionary) -> bool:
	# 门向外开。用九个中间姿态检查邻台上的家具和楼梯，重进仍按同一扇区判断。
	var hinge:Vector3=doorway.at+turn(Vector3(-.98,0,-1.85),doorway.yaw)
	for r in records:
		if r.kind not in FIT+TREAD+POSTS or r.base==doorway.base:continue
		if absf(r.at.y-doorway.at.y)>2.66 or r.at.distance_squared_to(hinge)>29.2:continue
		for spec in specs(r):
			var p:Vector3=r.at+turn(spec[0],r.yaw)
			if p.y-spec[1].y*.5>hinge.y+2.5 or p.y+spec[1].y*.5<hinge.y+.01:continue
			for j in 9:
				var a:float=doorway.yaw+j*PI/16.
				if intersects(hinge+turn(Vector3(.98,0,.014),a),Vector3(1.96,0,.19),a,p,spec[1],r.yaw+spec[2],.036):return false
	return true

func _lanes(tile:Dictionary) -> Array:
	# 9×9 个胶囊中心位于净空内。先查家具是否把人隔在角落，再求各边可以进出的列。
	var lanes:=[511,511,511,511]
	for s in 4:
		var wall:=on(tile.uid,SIDE,s)
		if not wall.is_empty():lanes[s]=56 if wall.kind in [4,6] else 0
	var stair:=on(tile.uid,TREAD)
	if not stair.is_empty():
		var low_side:int=(stair.side+2)%4
		lanes=[0,0,0,0]
		lanes[low_side]=16 if stair.kind==12 else 128
		return lanes
	var objects:=list_on(tile.uid,FIT)
	if objects.is_empty():return lanes
	var bars:=[]
	for r in objects:
		var box:Array=specs(r)[0]
		var local:=turn(r.at+turn(box[0],r.yaw)-tile.at,-tile.yaw)
		bars.append(Contact.Barrier.new(local,box[1],r.yaw-tile.yaw,""))
	var free:={}
	for i in 9:
		for j in 9:
			var p:=Vector3((i-4)*.332,0,(j-4)*.332)
			var clear:=true
			for bar in bars:
				if bar.hits(p,.327,Contact.HEIGHT):
					clear=false
					break
			if clear:free[Vector2i(i,j)]=true
			else:
				if j==0:lanes[0]&=~(1<<i)
				if i==0:lanes[1]&=~(1<<j)
				if j==8:lanes[2]&=~(1<<(8-i))
				if i==8:lanes[3]&=~(1<<(8-j))
	if free.is_empty():return []
	var stack:=[free.keys()[0]]
	free.erase(stack[0])
	while not stack.is_empty():
		var pos:Vector2i=stack.pop_back()
		for step in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
			var next:Vector2i=pos+step
			if free.erase(next):stack.append(next)
	if not free.is_empty():return []
	for s in 4:
		if lanes[s]==0 and not on(tile.uid,[4,6],s).is_empty():return []
	for r in records:
		if r.kind not in TREAD or r.landing!=tile.uid:continue
		var entrance:Vector3=r.at+turn(Vector3(.88 if r.kind==13 else 0.,3.2,2.68 if r.kind==13 else -2.68),r.yaw)
		var local:=turn(entrance-tile.at,-tile.yaw)
		for bar in bars:
			if bar.hits(local,.344,Contact.HEIGHT):return []
	return lanes

static func _across(mask:int) -> int:
	var output:=0
	for i in 9:
		if mask&(1<<i):output|=1<<(8-i)
	return output

func _entry_clear(step:Dictionary) -> bool:
	# 三块迎客踏板从台边伸向地面。接新台时也要查已落地的踏板。
	var center:Vector3=step.at+turn(Vector3(0,0,2.545),step.yaw)
	var size:=Vector3(2.021,0,1.092)
	if not _site_clear(center,step.yaw,size):return false
	for x in [-1.011,1.011]:
		for z in [-.546,.546]:
			if Routes.site(center+turn(Vector3(x,0,z),step.yaw),.02)<0:return false
	for part in records:
		if part.uid==step.base or part.uid==step.uid:continue
		if part.kind in BASE:
			if intersects(center,size,step.yaw,part.at,Vector3(4,0,4),part.yaw):return false
		elif part.kind==26 and part.uid<step.uid:
			var other:Vector3=part.at+turn(Vector3(0,0,2.545),part.yaw)
			if intersects(center,size,step.yaw,other,size,part.yaw):return false
	return true

func loft_return(actor:Vector3,lanes:Dictionary={}) -> bool:
	# 二层临空边不是出口。只要求脚下楼板连到一部楼梯，允许人在地面时先架楼板再安梯。
	if actor==NONE:return true
	var todo:=[]
	var seen:={}
	for tile in records:
		if tile.kind!=11 or absf(actor.y-tile.at.y)>.031:continue
		var offset:=turn(actor-tile.at,-tile.yaw)
		if absf(offset.x)<=2.001 and absf(offset.z)<=2.001:
			todo.append(tile)
			seen[tile.uid]=true
	if todo.is_empty():return true
	for tile in records:
		if tile.kind==11 and not lanes.has(tile.uid):lanes[tile.uid]=_lanes(tile)
	while not todo.is_empty():
		var tile:Dictionary=todo.pop_back()
		var here:Array=lanes[tile.uid]
		if here.is_empty():continue
		for stair in records:
			if stair.kind in TREAD and stair.landing==tile.uid and here[stair.exit_side]!=0:return true
		for s in 4:
			if here[s]==0:continue
			var other:=neighbor(tile,s,true)
			if other.is_empty() or seen.has(other.uid) or absf(other.at.y-tile.at.y)>Contact.STEP:continue
			var there:Array=lanes[other.uid]
			var back:=posmod(s+2+roundi((tile.yaw-other.yaw)/(PI*.5)),4)
			if there.is_empty() or (here[s]&_across(there[back]))==0:continue
			todo.append(other)
			seen[other.uid]=true
	return false

func _escape(actor:=NONE) -> bool:
	# 各台可行列必须正对，所有地面台基须能沿连通开口退到外侧。
	var exits:={}
	var chain:={}
	var lanes:={}
	for tile in records:
		if tile.kind==4 and not _door_clear(tile):return false
		if tile.kind==26 and not _entry_clear(tile):return false
		if tile.kind not in [0,1,11]:continue
		var allowed:=_lanes(tile)
		if allowed.is_empty() or allowed.max()==0:return false
		lanes[tile.uid]=allowed
	if not loft_return(actor,lanes):return false
	for tile in records:
		if tile.kind not in BASE:continue
		chain[tile.uid]=[]
		for s in 4:
			var mask:int=lanes[tile.uid][s]
			if mask==0:continue
			var other:=neighbor(tile,s)
			if other.is_empty():
				var has_steps:=not on(tile.uid,[26],(s+2)%4).is_empty()
				for j in [4,3,5,2,6,1,7,0,8]:
					if (mask&(1<<j))==0 or has_steps and abs(j-4)>2:continue
					var p:Vector3=tile.at+turn(Vector3((j-4)*.332,0,-2.413),tile.yaw+side_angle(s))
					var h:float=contact.pick_floor(p,true)
					if not is_finite(h) or tile.at.y-h>Contact.STEP and not has_steps:continue
					var clear:=true
					for other_pad in records:
						if other_pad.kind not in BASE or other_pad.uid==tile.uid:continue
						if intersects(p,Vector3(.79,0,.79),0.,other_pad.at,Vector3(4,0,4),other_pad.yaw):
							clear=false
							break
					if clear:
						exits[tile.uid]=true
						break
			else:
				var back_side:=posmod(s+2+roundi((tile.yaw-other.yaw)/(PI*.5)),4)
				if (mask&_across(lanes[other.uid][back_side]))==0:continue
				if absf(other.at.y-tile.at.y)<=Contact.STEP:chain[tile.uid].append(other.uid)
	var changed:=true
	while changed:
		changed=false
		for serial in chain:
			if exits.has(serial):continue
			for other in chain[serial]:
				if exits.has(other):
					exits[serial]=true
					changed=true
					break
	return exits.size()==chain.size()

func _prepare(kind:int,point:Vector3,angle:float,snap:bool,pad_id:int,actor:Vector3,exact:=false) -> Dictionary:
	if kind<0 or kind>=28 or not point.is_finite() or not is_finite(angle):return fail("图样或位置无效")
	if not supplied:return fail("先在入口的双轮谷车取材料")
	if records.size()>=112:return fail("工坊梁架已满，先回收闲置构件")
	var remain:Vector3i=inventory()-COST[kind]
	if mini(remain.x,mini(remain.y,remain.z))<0:return fail("余料不足，可拆取闲置构件")
	var r:={"uid":uid,"kind":kind,"at":point,"yaw":angle,"side":0,"base":0,"need":[],"open":false,"snap":snap}
	var err:={}
	if kind in BASE:
		err=_footing(r,point,angle,snap,exact)
	else:
		var pad:=by_id(pad_id) if pad_id else closest_pad(point)
		if pad.is_empty() or pad.kind not in [0,1,11]:return fail("先对准木台、石基或楼板")
		err=_attachment(r,pad,point,angle,snap,exact)
	if not err.is_empty():
		err["record"]=r
		return err
	if actor!=NONE:
		if r.at.distance_to(actor)>10.5:return fail("靠近想搭建的位置")
		if _hits_actor(r,actor):return fail("退半步，给自己留出站位")
	# 旧踏步可能已经回收，新出口则排在后面。还原过程中只验支撑和料账，
	# 在所有实存构件就位后，统一检查退路。现场施工仍逐次校验。
	if not exact:
		records.append(r)
		var safe:=_escape(actor)
		records.pop_back()
		if not safe:return fail("给门扇和楼梯留空，至少留一条出路")
	return {"ok":true,"message":"安放"+NAMES[kind],"record":r,"rev":revision}

func plan(kind:int,point:Vector3,angle:float,snap:bool,pad_id:=0,actor:=NONE) -> Dictionary:
	var reply:=_prepare(kind,point,angle,snap,pad_id,actor)
	reply["request"]=[kind,point,angle,snap,pad_id]
	return reply

func commit(preview:Dictionary,actor:=NONE) -> Dictionary:
	if not (preview.get("ok") is bool and preview.ok):return fail(str(preview.get("message","图样已收起，请重新选址")))
	if not number(preview.get("rev")) or preview.rev!=revision:return fail("图样已更新，本次没有重复扣料")
	var args=preview.get("request",[])
	if not args is Array or args.size()!=5:return fail("图样不完整")
	if not args[0] is int or not args[1] is Vector3 or not number(args[2]) or not args[3] is bool or not args[4] is int:return fail("图样字段不合法")
	var check:=_prepare(args[0],args[1],args[2],args[3],args[4],actor)
	if not check.ok:return check
	records.append(check.record)
	uid+=1
	revision+=1
	return check

func shelter(oven:Dictionary) -> bool:
	return not on(oven.base,TOP+[11]).is_empty() and not list_on(oven.base,LOAD).is_empty()

func ready_oven() -> Dictionary:
	for r in records:
		if r.kind==18 and shelter(r):return r
	return {}

func _approach_angle(pad:Dictionary) -> float:
	# 前檐朝向实测可达的一边。平缓面优先沿台基正向，陡坡选高侧，避免跨高坎。
	var best:=INF
	var angle:float=pad.yaw
	for turn_id in [0,2,1,3]:
		var trial:float=pad.yaw+side_angle(turn_id)
		var highest:=0.
		for x in [-.516,0.,.516]:
			for z in [2.01,2.414]:
				var p:Vector3=pad.at+turn(Vector3(x,0.,z),trial)
				var h:float=contact.pick_floor(p,true)
				if not is_finite(h):
					highest=INF
					continue
				highest=maxf(highest,pad.at.y-h)
		if highest<best:
			best=highest
			angle=trial
		if turn_id==0 and best<Contact.STEP-.016:break
	return angle

func guided(cursor:Vector3,actor:=NONE,preferred:=0) -> Dictionary:
	var pad:=by_id(preferred)
	if pad.is_empty():
		for tile in records:
			if tile.kind in BASE and tile.at.distance_to(cursor)<6.43:pad=tile
	if pad.is_empty():return plan(0,cursor,0.,true,0,actor)
	var wall:=on(pad.uid,LOAD)
	if wall.is_empty():return plan(2,pad.at,_approach_angle(pad),true,pad.uid,actor)
	if on(pad.uid,TOP+[11]).is_empty():return plan(14,pad.at,wall.yaw,true,pad.uid,actor)
	if on(pad.uid,[18]).is_empty():
		return plan(18,pad.at+turn(Vector3(-.841,0,-.805),wall.yaw),wall.yaw,true,pad.uid,actor)
	return fail("这间烤房已经有灶，收起图样去磨麦吧")

func remove(serial:int,actor:=NONE,protected_oven:=0) -> Dictionary:
	var r:=by_id(serial)
	if r.is_empty():return fail("这一件已收回，无重复返料")
	for child in records:
		if serial in child.need:return fail("先卸下承在这里的"+NAMES[child.kind])
	if protected_oven>0:
		var oven:=by_id(protected_oven)
		if not oven.is_empty() and (r.uid==protected_oven or r.base==oven.base and r.kind in TOP+LOAD+[11]):
			return fail("炉火未歇，先取出面包")
	if actor!=NONE:
		if actor.distance_to(r.at)>10.5:return fail("靠近后再拆")
		if r.kind in BASE+[11,12,13,26]:
			var local:=turn(actor-r.at,-r.yaw)
			if absf(local.x)<2.37 and absf(local.z)<(3.39 if r.kind==26 else 2.37) and local.y>=-.654:return fail("先离开支撑面再拆")
			if r.kind in TREAD and actor.y-r.at.y>1.95:return fail("请先回到地面")
	var idx:=records.find(r)
	records.remove_at(idx)
	if not _escape(actor):
		records.insert(idx,r)
		return fail("这会截断回村的路")
	revision+=1
	return {"ok":true,"message":"收回"+NAMES[r.kind]+"，材料已归箩","record":r}

func door(serial:int,actor:=NONE) -> Dictionary:
	var r:=by_id(serial)
	if r.is_empty() or r.kind!=4:return fail("这里没有门轴")
	var hinge:Vector3=r.at+turn(Vector3(-.98,0,-1.85),r.yaw)
	if actor!=NONE:
		if actor.distance_to(hinge)>3.98:return fail("请靠近门环")
		for i in range(9):
			var theta:float=r.yaw+PI*.5*i/8.
			var leaf:=Contact.Barrier.new(hinge+turn(Vector3(.98,1.256,.012),theta),Vector3(1.96,2.464,.185),theta,"")
			if leaf.hits(actor,Contact.RADIUS,Contact.HEIGHT):return fail("门扇要向外开，请站到门旁")
	r.open=not r.open
	revision+=1
	return {"ok":true,"message":"拉开木门" if r.open else "合上木门","record":r}

func pack_state() -> Dictionary:
	var items:=[]
	for r in records:
		items.append([r.uid,r.kind,r.at.x,r.at.y,r.at.z,r.yaw,r.snap,r.base,r.open])
	return {"supplied":supplied,"next":uid,"items":items}

func decode(input:Variant) -> String:
	if not input is Dictionary:return "frame 类型"
	for key in ["supplied","next","items"]:
		if not input.has(key):return "frame."+key+" 缺失"
	if not input.supplied is bool or not input.items is Array or input.items.size()>112:return "frame 材料或构件数"
	if not number(input.next) or input.next!=int(input.next) or input.next<1 or input.next>10000000:return "frame.next"
	supplied=input.supplied
	for i in input.items.size():
		var a=input.items[i]
		var path:="frame.items[%d] "%i
		if not a is Array or a.size()!=9:return path+"长度"
		for col in [0,1,2,3,4,5,7]:
			if not number(a[col]) or absf(a[col])>10000000:return path+"[%d] 数值"%col
		if not a[6] is bool or not a[8] is bool or a[0]<uid or a[0]>=input.next:return path+"编号或开关"
		if int(a[0])!=a[0] or int(a[1])!=a[1] or int(a[7])!=a[7] or (a[8] and a[1]!=4):return path+"枚举或门态"
		uid=int(a[0])
		var p:=Vector3(a[2],a[3],a[4])
		var result:=_prepare(int(a[1]),p,a[5],a[6],int(a[7]),NONE,true)
		if not result.ok:return path+result.message
		var r=result.record
		if r.base!=a[7] or r.at.distance_to(p)>.003:return path+"支撑或位置"
		r.open=a[8]
		records.append(r)
		uid+=1
	if not _escape():return "frame.items 门扇、楼梯或退路被截断"
	uid=int(input.next)
	revision+=1
	return ""

static func number(x:Variant) -> bool:
	return (x is float or x is int) and is_finite(x)
