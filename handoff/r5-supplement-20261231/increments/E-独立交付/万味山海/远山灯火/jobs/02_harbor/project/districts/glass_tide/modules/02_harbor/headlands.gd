extends RefCounted
## 两条海岬夹着真正的进港水道。只在干地表层上抬，海床、水线、主路和庭院保留原样。
## 每一峰的参数为中心、横纵半径、高度、脊线斜率、脊顶宽度。
const WEST := [
	[-518., 64., 98.,128., 39.,-.18,.48], [-537., 100.,63.,84., 64.,-.12,.20],
	[-511., 129.,53.,69., 49.,-.45,.21], [-565.,-19.,53.,87.,43.,.13,.32],
	[-490.,160.,83.,61.,48.,.45,.46], [-407.,191.,116.,67.,43.,-.22,.50],
	[-351.,216.,101.,61.,52.,.34,.33], [-282.,239.,117.,78.,38.,.39,.40],
	[-246.,291.,106.,79.,59.,-.41,.36], [-159.,315.,141.,90.,76.,.22,.27],
	[-64.,326.,135.,117.,48.,.24,.54], [60.,371.,138.,73.,39.,.34,.37],
	[191.,312.,155.,105.,57.,-.16,.39], [343.,319.,177.,93.,71.,.46,.22],
	[514.,283.,148.,88.,43.,-.21,.34]
]
const NORTH := [
	[-269.,-73.,106.,64.,21.,-.17,.60], [-322.,-101.,74.,79.,39.,-.2,.39],
	[-378.,-151.,80.,101.,57.,.22,.32], [-410.,-232.,144.,105.,76.,-.37,.39],
	[-514.,-243.,104.,92.,95.,.22,.23], [-556.,-312.,86.,113.,138.,.11,.17],
	[-481.,-377.,154.,168.,103.,-.48,.41],[-418.,-402.,76.,117.,138.,-.32,.21],
	[-339.,-554.,135.,185.,171.,.29,.23], [-265.,-491.,93.,119.,143.,.41,.14],
	[-175.,-548.,147.,223.,125.,.31,.29],[-231.,-328.,144.,125.,74.,.43,.46],
	[-159.,-262.,149.,91.,49.,-.49,.54],[-54.,-367.,119.,102.,72.,-.48,.32],
	[57.,-414.,134.,142.,43.,.19,.37], [-21.,-659.,121.,162.,96.,.37,.21],
	[99.,-774.,171.,128.,69.,.29,.19]
]

static func _range_height(p:Vector2,peaks:Array)->float:
	var best:=0.
	var next:=0.
	for c:Array in peaks:
		var u:float=(p.x-c[0])/c[2]
		if absf(u)>=1.:continue
		var v:float=(p.y-c[1])/c[3]-u*c[5]
		if absf(v)>=1.:continue
		var r:=u*u+v*v
		if r>=1.:continue
		var flank:=1.-(sqrt(r+.0064)-.08)*1.08319
		var height:float=c[4]*flank*lerpf(.85,1.52,c[6])*(1.+.13*u-.14*v)
		if height>best:next=best;best=height
		elif height>next:next=height
	if best<=0.:return 0.
	return best+.22*next*next/best

static func _to_leg(p:Vector2,a:Vector2,d:Vector2)->float:
	var u:=clampf((p-a).dot(d)/d.length_squared(),0.,1.)
	return (p-a-u*d).length()

# 按到岸的米数限高。截到扇形坡脚，避免把半月湾海床的硬边放大成一堵墙。
static func _foot(p:Vector2)->float:
	var q:=(p-Vector2(-277.,64.))/Vector2(198.,62.)
	var r:=q.length()
	var bay:=(r-1.01)*r/maxf((q/Vector2(198.,62.)).length(),.001)-12.
	var rim:=(.84-((p-Vector2(215.,-240.))/Vector2(1050.,850.)).length())*840.
	var margin:=minf(bay,rim)
	if p.x< -160. and p.y<183. and p.y> -426.:
		var lane:=_to_leg(p,Vector2(-512.,-96.),Vector2(192.,128.))
		if p.x< -332.:lane=minf(lane,_to_leg(p,Vector2(-832.,-224.),Vector2(320.,128.)))
		if p.x> -500.:lane=minf(lane,_to_leg(p,Vector2(-320.,32.),Vector2(128.,32.)))
		margin=minf(margin,lane-52.)
	return maxf(0.,margin)

static func uplift(p:Vector2,s:Vector4)->float:
	if s.x<1.42 or s.y>.05 or s.z<12. or p.x< -695. or p.y< -945. or p.y>432.:return 0.
	var nw:=smoothstep(202.,280.,-p.x-p.y)*maxf(smoothstep(182.,262.,-p.x),smoothstep(179.,244.,-p.y))
	nw*=1.-smoothstep(-45.,11.,p.y)
	var sw:=maxf(smoothstep(422.,491.,-p.x),smoothstep(153.,215.,p.y))
	sw*=smoothstep(-146.,-87.,p.y)*(1.-smoothstep(387.,432.,p.y))
	if maxf(sw,nw)<.0001:return 0.
	var room:=_foot(p)
	if room<=0.:return 0.
	var mask:=smoothstep(1.42,2.6,s.x)*smoothstep(12.,26.,s.z)
	mask*=smoothstep(-695.,-637.,p.x)*smoothstep(-945.,-865.,p.y)
	var q:=p+Vector2(sin(p.y*.047+sin(p.x*.026)*.8)*6.8+sin(p.x*.17+p.y*.083)*2.05,cos(p.x*.043-p.y*.017)*7.7+sin(p.y*.14-p.x*.13)*2.6)
	var rise:=sw*_range_height(q,WEST) if sw>0. else 0.
	if nw>0.:rise=maxf(rise,nw*_range_height(q,NORTH))
	if rise==0.:return 0.
	var strata:=.051*sin(q.x*.105+q.y*.032)+.028*sin(q.x*.21-q.y*.131)+.015*cos(q.y*.31+q.x*.107)
	var crest:=rise*(1.+strata)+minf(rise,9.)*(.158*sin(q.x*.089+q.y*.154)+.086*sin(q.y*.28))
	var skirt:=room*(.81+.065*sin(p.x*.081+p.y*.036)+.054*cos(p.y*.11-p.x*.019))
	var k:=maxf(.001,minf(12.,minf(crest,skirt)*.97))
	var soft:=maxf(0.,1.-absf(crest-skirt)/k)
	return mask*(minf(crest,skirt)-.25*k*soft*soft)

static func sample(p:Vector2,s:Vector4)->Vector4:
	s.x+=uplift(p,s)
	return s
