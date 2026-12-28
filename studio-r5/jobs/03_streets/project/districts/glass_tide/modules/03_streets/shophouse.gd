extends "joinery.gd"

const Kit := preload("joinery.gd")
const Market := preload("market.gd")
var trim := Kit.new()
var half: float
var depth: float
var eave: float
var storey: float
var serial: int
var paint: Color
var tiles: Color
var front: Color


func build(host: Node3D,site: Node3D,spec: Dictionary,shell: Dictionary) -> void:
	half = spec.width*.5
	depth = spec.depth
	eave = spec.height
	serial = int(spec.id.substr(1))
	storey = shell.get("second_floor_slab_y",eave*.58)
	paint = [Color("#dbc797"),Color("#eddbaf"),Color("#9abdb0"),Color("#d4ad83"),Color("#abc1bd")][serial%5]
	tiles = [Color("#325861"),Color("#284853"),Color("#306366"),Color("#425665")][serial%4]
	front = [JADE,RED,Color("#207b80"),Color("#b85533"),Color("#406183")][serial%5]
	_foundation(host,site,spec.entrance)
	_walls(host,site,shell)
	_galleries(shell)
	_facade(host,site,spec)
	_roof(half+1.28,depth*.5+1.32,eave,2.2+depth*.063,serial<=6)
	if serial==6:
		_armillary()
	if serial<=2:
		Market.new().build(host,site,serial,half)
	host.batch(self,site,"BentEavesAndFrame")
	host.batch(trim,site,"TileEndsAndLattice",true)


func _foundation(host: Node3D,site: Node3D,open: bool) -> void:
	var center := Vector3(0,0,-depth*.5)
	if open:
		host.solid(site,"Subfloor",Transform3D(Basis.IDENTITY,center),Vector3(half*2,.34,depth),true)
	else:
		host.wall(site,"ClosedShop",center+Vector3.UP*eave*.5,Vector3(half*2,eave,depth))
	# 地板饰面属于室内组，室外基板略低，避免同面重叠。
	bar(center-Vector3(half+.24,.20,0),center+Vector3(half+.24,-.20,0),depth+.54,.35,ROCK,SLATE)
	bar(center-Vector3(half+.2,-storey,0),center+Vector3(half+.2,storey,0),depth+.36,.20,INK)
	var water_gallery := serial in [17,18]
	if water_gallery:
		_stilts(host,site)
		return
	for s: float in [-1.,1.]:
		var rim := s*(half-.18)
		var start := Vector3(rim,-.46,0)
		var end := Vector3(rim,-.46,-depth)
		bar(start,end,.48,.43,INK)
		for i in 3:
			var foot := start.lerp(end,i*.5)
			rod(foot-Vector3.UP*(site.position.y+2),foot,.52,ROCK,SLATE,8,.39)
			lathe(foot,[-.39,.42,-.14,.61,.06,.61],Color("#778882"),SLATE,8)
		bar(Vector3(rim,-.6,0),Vector3(rim,-.6,-depth),.36,.37,CEDAR)
		bar(Vector3(rim,-1.04,0),Vector3(rim,-1.04,-depth),.35,1.35,ROCK,SLATE)
	for z in [0,-depth]:
		bar(Vector3(-half,-1,z),Vector3(half,-1,z),.39,1.28,ROCK,SLATE)


func _stilts(host: Node3D,site: Node3D) -> void:
	# 桩脚以海平面为准，深入海床；三榀排架各有横枋和独立斜撑。
	var level := -site.position.y
	var width := half-.42
	for row in 3:
		var z := lerpf(-.35,.35-depth,row*.5)
		var cross := Vector3(0,-.58,z)
		bar(cross-Vector3.RIGHT*(width+.68),cross+Vector3.RIGHT*(width+.68),.61,.52,INK)
		for x: float in [-width,0.,width]:
			var s := Vector3(x,level,z)
			var top := Vector3(x,-.62,z)
			rod(s-Vector3.UP*16,s+Vector3.UP*.56,.68,ROCK,SLATE,10,.53)
			lathe(s,[-.28,.6,.24,.56,.31,.63,.53,.63,.64,.44,.8,.41],Color("#396665"),SLATE,10)
			rod(s+Vector3.UP*.64,top,.39,CEDAR,WOOD,12,.32)
			host.wall(site,"PierPile",(top+s)*.5,Vector3(.98,top.y-level+.7,.98))
			for h: float in [.84,1.13,3.9,-level-1.27]:
				lathe(s+Vector3.UP*h,[-.07,.39,-.05,.419,.06,.419,.075,.39],INK,BRASS,12)
			if row!=2:
				bar(top,top+Vector3.FORWARD*(depth*.5-.35),.46,.54,CEDAR)
			if x!=0:
				var delta := Vector3.RIGHT*x
				for h: float in [1.43,4.55]:
					var p := s+Vector3.UP*h
					bar(p,p-delta,.27,.32,INK)
					bar(p,p-delta+Vector3.UP*3.02,.21,.24,CEDAR)
					bar(p-delta+Vector3.BACK*.17,p+Vector3.UP*3.02+Vector3.BACK*.17,.21,.24,CEDAR)
				if row!=2:
					var next := s+Vector3.FORWARD*(depth*.5-.35)
					bar(s+Vector3.UP*1.44,next+Vector3.UP*1.44,.26,.3,INK)
					bar(s+Vector3.UP*1.44,next+Vector3.UP*6.82,.27,.28,CEDAR)
					bar(next+Vector3.UP*1.44,s+Vector3.UP*6.82,.27,.28,CEDAR)


func _walls(host: Node3D,site: Node3D,shell: Dictionary) -> void:
	var window: Array = shell.get("window",[1,0,2.3,1.3])
	var top: float = shell.get("room_bounds_local",{}).get("eave_y",[0,storey-.4])[1]
	var sill := clampf(top*.45,1.15,2)
	var mid := float(window[1])-depth*.5
	var low := mid-float(window[2])*.5
	var high := mid+float(window[2])*.5
	var head := sill+float(window[3])
	if not shell.is_empty():
		host.wall(site,"Back",Vector3(0,eave*.5,-depth-.12),Vector3(2*half+.4,eave,.24))
		host.wall(site,"Header",Vector3(0,(eave+3.2)*.5,.125),Vector3(2.4,eave-3.2,.25))
	bar(Vector3(-half,eave*.5,-depth-.14),Vector3(half,eave*.5,-depth-.14),.24,eave,paint,LIME)
	bar(Vector3(-1.2,(eave+3.2)*.5,.14),Vector3(1.2,(eave+3.2)*.5,.14),.24,eave-3.2,paint,LIME)
	for s: float in [-1.,1.]:
		var x := (half+.14)*s
		if not shell.is_empty():
			host.wall(site,"Front",Vector3(s*(half+1.2)*.5,eave*.5,.125),Vector3(half-1.2,eave,.25))
			if s==window[0]:
				for zone in [[-depth,low,0,eave],[high,0,0,eave],[low,high,0,sill],[low,high,head,eave]]:
					host.wall(site,"Fenestration",Vector3(x,(zone[2]+zone[3])*.5,(zone[0]+zone[1])*.5),Vector3(.28,zone[3]-zone[2],zone[1]-zone[0]))
			else:
				host.wall(site,"Side",Vector3(x,eave*.5,-depth*.5),Vector3(.28,eave,depth))
		bar(Vector3(s*1.2,eave*.5,.14),Vector3(s*half,eave*.5,.14),.24,eave,paint,LIME)
		if s==window[0]:
			_side(x,-depth,low,0,eave)
			_side(x,high,0,0,eave)
			_side(x,low,high,0,sill)
			_side(x,low,high,head,eave)
			for h in [sill,head]:
				bar(Vector3(x+s*.17,h,low-.15),Vector3(x+s*.17,h,high+.15),.3,.14,CEDAR)
			for z in [low,high]:
				bar(Vector3(x+s*.17,sill,z),Vector3(x+s*.17,head,z),.14,.16,INK)
		else:
			_side(x,-depth,0,0,eave)
		for h in [.46,storey,eave-.18]:
			bar(Vector3(x+s*.11,h,.3),Vector3(x+s*.11,h,-depth-.28),.22,.21,INK)
			if s>0:
				bar(Vector3(-half-.3,h,-depth-.28),Vector3(half+.3,h,-depth-.28),.18,.21,INK)
			elif h>1:
				bar(Vector3(-half-.3,h,.33),Vector3(half+.3,h,.33),.18,.21,INK)
			else:
				_skirt()
		for z in [-depth,-depth*.77,-depth*.23,0.]:
			bar(Vector3(x+s*.14,0,z),Vector3(x+s*.14,eave,z),.18,.20,CEDAR)


func _side(x: float,a: float,b: float,y: float,h: float) -> void:
	bar(Vector3(x,(y+h)*.5,a),Vector3(x,(y+h)*.5,b),.24,h-y,paint,LIME)

## 后巷是从栈桥看到的第一面。沿水用长窗，背街用短格栅，避开真正的通风口。
func _galleries(shell: Dictionary) -> void:
	var upper := (storey+eave)*.5
	var height := clampf((eave-storey)*.47,1.15,2.12)
	var side_open: float = shell.get("window",[1])[0]
	var gallery := serial in [17,18]
	for s: float in [-1.,1.]:
		var side := Vector3(s*(half+.32),upper,-depth*.5)
		var rear := Vector3(s*half*.48,upper,-depth-.32)
		var bay := minf(half*.69,4.65)
		_screen(rear,Vector3.RIGHT,Vector3.FORWARD,bay,height,gallery or serial%4==1)
		_screen(side,Vector3.BACK,Vector3.RIGHT*s,minf(depth*.42,5.2),height,serial%3!=2)
		if s!=side_open and serial%3!=0:
			side.y=2.08
			_screen(side,Vector3.BACK,Vector3.RIGHT*s,minf(depth*.31,3.15),1.27,false)
		if gallery or serial%2==1:
			rear.y=2.14
			_screen(rear,Vector3.RIGHT,Vector3.FORWARD,bay*.83,1.48,false)
		var pillar := Vector3(s*half*.88,0,-depth-.32)
		bar(pillar,pillar+Vector3.UP*eave,.2,.22,CEDAR)
		for h: float in [storey,eave-.34]:
			var join := pillar+Vector3.UP*h
			trim.bar(join-Vector3.UP*.67,join+Vector3.FORWARD*.73,.16,.18,CEDAR)
			trim.bar(join+Vector3.LEFT*.45+Vector3.FORWARD*.6,join+Vector3.RIGHT*.45+Vector3.FORWARD*.6,.28,.16,front)
	bar(Vector3(0,0,-depth-.32),Vector3(0,eave,-depth-.32),.22,.26,INK)
	for s: float in [-1.,1.]:
		var p := Vector3(s*(half+.36),.57,-depth*.5)
		bar(p-Vector3.BACK*depth*.5,p+Vector3.BACK*depth*.5,.16,.28,ROCK,SLATE)

func _screen(p: Vector3,d: Vector3,n: Vector3,w: float,h: float,canopy: bool) -> void:
	var x := d*w*.5
	var y := Vector3.UP*h*.5
	bar(p-x,p+x,.081,h,Color("#415651") if serial%3 else Color("#825537"),WINDOW)
	p+=n*.082
	for s: float in [-1.,1.]:
		bar(p-x+s*y,p+x+s*y,.18,.12,INK)
		bar(p+s*x-y,p+s*x+y,.13,.13,CEDAR)
		trim.bar(p-x+s*y*.67,p+x+s*y*.67,.072,.06,GOLD,BRASS)
	for i in range(-4,5):
		var q := p+x*(i*.2)
		trim.bar(q-y,q+y,.065,.083,INK)
	var ledge := p-y+n*.1
	bar(ledge-x-d*.17,ledge+x+d*.17,.42,.155,CEDAR)
	if canopy:
		for s: float in [-1.,1.]:
			var q := p+x*.8*s+y
			trim.bar(q-Vector3.UP*.21,q+n*.65+Vector3.UP*.174,.1,.105,CEDAR)
		var edge := p+y+Vector3.UP*.18+n*.68
		var back := p+y+Vector3.UP*.57-n*.14
		x+=d*.34
		quad(back-x,back+x,edge+x,edge-x,tiles,TILE)
		bar(edge-x,edge+x,.16,.12,JADE,TILE)
		trim.bar(edge-x+n*.09,edge+x+n*.09,.041,.05,GOLD,BRASS)


func _skirt() -> void:
	for s: float in [-1.,1.]:
		bar(Vector3(1.42*s,.5,.32),Vector3(half*s,.5,.32),.15,.93,INK)
		for j in 9:
			var x := s*lerpf(1.53,half-.09,j/8.)
			trim.bar(Vector3(x,.1,.42),Vector3(x,.89,.42),.07,.06,CEDAR)


func _facade(host: Node3D,site: Node3D,spec: Dictionary) -> void:
	var frame := Kit.new()
	var gate := Node3D.new()
	gate.name = "DoorFrame_"+spec.id
	if spec.entrance:
		gate.add_to_group("independent_entrances")
	else:
		for j in 10:
			var x := -1.08+.24*j
			frame.bar(Vector3(x,0,.12),Vector3(x,3.2,.12),.232,.22,CEDAR.darkened(.06*(j%3)))
		for y in [.46,1.38,2.87]:
			frame.bar(Vector3(-1.2,y,.26),Vector3(1.2,y,.26),.12,.12,INK)
	site.add_child(gate)
	for s: float in [-1.,1.]:
		var jamb := s*1.32
		frame.bar(Vector3(jamb,0,.24),Vector3(jamb,3.2,.24),.24,.30,INK)
		frame.bar(Vector3(jamb,0,.39),Vector3(jamb,3.28,.39),.23,.09,CEDAR)
		frame.bar(Vector3(s*1.245,.16,.44),Vector3(s*1.245,3.2,.44),.031,.023,GOLD,BRASS)
		if spec.entrance:
			host.wall(site,"DoorPost",Vector3(jamb,1.6,.26),Vector3(.24,3.2,.34))
			_door_hardware(s)
		for x in [s*half,s*1.66]:
			var p := Vector3(x,0,.44)
			rod(p,p+Vector3.UP*eave,.175,CEDAR,WOOD,8,.142)
			lathe(p,[0,.28,.21,.28,.32,.22,.49,.25,.56,.16],ROCK,SLATE,8)
			for y in [storey,eave]:
				bar(Vector3(x,y-.68,.51),Vector3(x,y-.15,1.16),.16,.18,CEDAR)
				bar(Vector3(x-.41,y-.27,.89),Vector3(x+.41,y-.27,.89),.24,.16,front)
				bar(Vector3(x-.62,y-.09,1.01),Vector3(x+.62,y-.09,1.01),.28,.17,INK)
			trim.rod(p+Vector3.UP*.55,p+Vector3.UP*.65,.191,GOLD,BRASS)
		var window_x := s*(half+1.66)*.5
		_lattice(window_x,1.83,half-2.05,1.56)
		_lattice(window_x,(storey+eave)*.5,half-2.05,(eave-storey)*.61)
		if serial<=2:
			_shop_light(host,site,s)
		else:
			var hook := Vector3(s*(half-.32),storey-.06,1.37)
			bar(hook,hook-Vector3.BACK*1.15,.14,.17,INK)
			hang(hook-Vector3.UP*.81*.78,.78)
	frame.bar(Vector3(-1.52,3.32,0),Vector3(1.52,3.32,0),.56,.24,INK)
	for x in [-1.09,-.71,.71,1.09]:
		frame.rod(Vector3(x,3.33,.21),Vector3(x,3.33,.51),.091,GOLD,BRASS,8,.12)
	host.batch(frame,gate,"MortiseAndPins")
	_lattice(0,(storey+eave)*.5,2.8,(eave-storey)*.61)
	_sign(site,spec.name)


func _shop_light(host: Node3D,site: Node3D,s: float) -> void:
	# 从柱头斜挑到棚外，后端咬柱、下撑接横檩。灯腹最里缘仍在棚口以外。
	var tail := Vector3(half*s,storey-.16,.34)
	var heel := Vector3(half*s,storey-.16,1.18)
	var tip := Vector3((half-.51)*s,4.18,3.34)
	var head := heel.lerp(tip,1.08)
	bar(tail,heel,.21,.23,INK)
	bar(heel,head,.17,.19,INK)
	bar(heel-Vector3(0,.93,.74),heel,.155,.16,CEDAR)
	bar(heel-Vector3(0,.08,0),heel.lerp(tip,.81)-Vector3.UP*.09,.15,.09,CEDAR)
	var pin := head+Vector3.UP*.015
	trim.rod(pin-Vector3.RIGHT*.124,pin+Vector3.RIGHT*.124,.056,GOLD,BRASS,8)
	hoop(tip-Vector3.UP*.107,Vector3.UP,Vector3.BACK,.067,.014,GOLD,BRASS,10)
	var bulb := tip-Vector3.UP*(.168+1.08*.83)
	hang(bulb,1.08)
	host.add_lantern_light(site.transform*bulb)


## 柱上固定的靠环，不复制 04 门扇。两条环心线互扣，留出内侧 2.4 m 通道。
func _door_hardware(s: float) -> void:
	var base := Vector3(1.335*s,1.464,.435)
	var out := Vector3.BACK
	var eye := base+out*.09
	var dark := Color("#765039")
	var bronze := Color("#d69a54") if serial!=2 else Color("#c8a567")
	var size := 18 if serial<=2 else 10
	trim.rod(base-out*.003,base+out*.014,.102,dark,PATINA,10,.091,2)
	trim.rod(base+out*.013,base+out*.027,.082,bronze,PATINA,10,.052,2)
	trim.rod(base+out*.022,base+out*.051,.032,dark,PATINA,8,.027,2)
	trim.hoop(eye,out,Vector3.UP,.043,.011,bronze,PATINA,10,5)
	trim.hoop(eye-Vector3.UP*.103,Vector3.RIGHT,Vector3.UP,.103,.014,bronze,PATINA,size,6)
	if serial>2:
		return
	# 锤揲莲座与四枚沉钉；环底加握持套。铜皮收在柱面内。
	for i in 4:
		var t := i*PI*.5+PI*.25
		var nail := base+Vector3(cos(t)*.077,sin(t)*.077,.013)
		trim.rod(nail,nail+out*.012,.011,GOLD,BRASS,6,.007,2)
	var grip := eye-Vector3.UP*.206
	trim.rod(grip-Vector3.RIGHT*.034,grip+Vector3.RIGHT*.034,.019,dark,PATINA,8)
	for dx: float in [-.031,.031]:
		var edge := grip+Vector3.RIGHT*dx
		trim.rod(edge-Vector3.RIGHT*.004,edge+Vector3.RIGHT*.004,.021,bronze,BRASS,8)


func _lattice(x: float,y: float,w: float,h: float) -> void:
	var p := Vector3(x,y,.36)
	var dx := Vector3.RIGHT*w*.5
	var dy := Vector3.UP*h*.5
	bar(p-dx,p+dx,.12,h,Color("#a96236") if serial%3 else Color("#517877"),WINDOW)
	p.z += .112
	for s: float in [-1.,1.]:
		bar(p-dx+s*dy,p+dx+s*dy,.17,.105,INK)
		bar(p+s*dx-dy,p+s*dx+dy,.115,.15,INK)
		trim.bar(p-dx+s*dy*.63,p+dx+s*dy*.63,.045,.045,CEDAR)
	for i in range(-3,4):
		trim.bar(p-dy+dx*i*.25,p+dy+dx*i*.25,.051,.052,INK)
	for j in 4:
		var a := Vector3(cos(j*PI*.5),sin(j*PI*.5),0)
		var b := Vector3(-a.y,a.x,0)
		trim.rod(p+Vector3.BACK*.05+a*.32,p+Vector3.BACK*.05+b*.32,.034,GOLD,BRASS,4,-1,0)


func _sign(site: Node3D,title: String) -> void:
	var y := 4.08 if serial<=6 else 3.98
	var reach := 1.6 if serial<=6 else 1.31
	var p := Vector3(0,y,reach)
	bar(p-Vector3.RIGHT*1.83,p+Vector3.RIGHT*1.83,.22,.96,INK)
	bar(p+Vector3(-1.7,0,.105),p+Vector3(1.7,0,.105),.08,.8,front.darkened(.52))
	for s: float in [-1.,1.]:
		var q := p+Vector3(1.51*s,.45,0)
		bar(q,q+Vector3(0,.28,.36-reach),.11,.12,CEDAR)
		bar(p+Vector3(-1.75,.42*s,.145),p+Vector3(1.75,.42*s,.145),.052,.053,GOLD,BRASS)
		bar(p+Vector3(1.74*s,-.43,.145),p+Vector3(1.74*s,.43,.145),.046,.04,GOLD,BRASS)
		rod(p+Vector3(1.58*s,0,.14),p+Vector3(1.58*s,0,.21),.086,GOLD,BRASS,6)
	var letters := Label3D.new()
	letters.name = "CarvedShopName"
	var face := SystemFont.new()
	face.font_names = PackedStringArray(["KaiTi","STKaiti","Noto Serif CJK SC","Microsoft YaHei"])
	letters.font = face
	letters.text = title
	letters.position = p+Vector3.BACK*.164
	letters.font_size = 68
	letters.pixel_size = minf(.0087,2.85/(68.*title.length()))
	letters.modulate = Color("#ffe1a0")
	letters.outline_modulate = Color("#391f1c")
	letters.outline_size = 4
	letters.double_sided = false
	letters.visibility_range_end = 52
	site.add_child(letters)


## 由同一条举折线取四坡、檐椽和垂脊，u 横跨坡面，v 从脊到檐。
func _tile(side: int,u: float,v: float,w: float,d: float,h: float,rise: float) -> Vector3:
	var reach := w*(.62+.38*v)
	var run := d*maxf(.002,v)
	var a := u if side<2 else (1.0 if side==2 else -1.0)
	var b := u if side>=2 else (1.0 if side==0 else -1.0)
	var curl := pow(absf(a*b),4.)*(.14+.63*v*v)
	return Vector3(a*reach,h+.18+rise*pow(1.-v,1.68)+curl,b*run-depth*.5)


func _roof(w: float,d: float,h: float,rise: float,hero: bool) -> void:
	# 檐下封板沿四边落在大梁上，角部随举折抬起，避免墙头透天。
	for s: float in [-1.,1.]:
		for j in 8:
			var a := j*.25-1.
			var b := a+.25
			var x := half+.19
			var z := depth*.5+.19
			var mid := Vector3(0,0,-depth*.5)
			var foot := mid+Vector3(x*a,h-.12,z*s)
			var end := mid+Vector3(x*b,h-.12,z*s)
			var lift_a := Vector3.UP*(.54+.35*pow(a,4))
			var lift_b := Vector3.UP*(.54+.35*pow(b,4))
			quad(foot,end,end+lift_b,foot+lift_a,INK)
			foot = mid+Vector3(x*s,h-.12,z*a)
			end = mid+Vector3(x*s,h-.12,z*b)
			quad(foot,end,end+lift_b,foot+lift_a,CEDAR.darkened(.35))
			if hero:
				trim.bar(mid+Vector3(x*a,h,z*s),mid+Vector3(w*a,h+.066+.67*pow(a,4),d*s),.125,.16,CEDAR)
				trim.bar(mid+Vector3(x*s,h,z*a),mid+Vector3(w*s,h+.066+.67*pow(a,4),d*a),.125,.16,CEDAR)
	var folds := 6 if hero else 4
	for side in 4:
		var panels := 12 if hero else 6
		var outward: Vector3 = [Vector3.BACK,Vector3.FORWARD,Vector3.RIGHT,Vector3.LEFT][side]
		for i in panels:
			var u := 2.*i/panels-1
			var next := 2.*(i+1)/panels-1
			for j in folds:
				var a := _tile(side,u,float(j)/folds,w,d,h,rise)
				var b := _tile(side,next,float(j)/folds,w,d,h,rise)
				var c := _tile(side,next,(j+1.)/folds,w,d,h,rise)
				var e := _tile(side,u,(j+1.)/folds,w,d,h,rise)
				var glaze := tiles.lightened(.024*((i+2*j+serial)%4))
				if side in [0,3]:
					quad(a,e,c,b,glaze,TILE)
				else:
					quad(a,b,c,e,glaze,TILE)
				if j==folds-1:
					bar(e-Vector3.UP*.11,c-Vector3.UP*.11,.17,.24,INK)
					bar(e-Vector3.UP*.19+outward*.09,c-Vector3.UP*.19+outward*.09,.028,.047,GOLD,BRASS)
				if side<2 and i==0:
					for x: float in [-1.,1.]:
						var p := _tile(side,x,float(j)/folds,w,d,h,rise)
						var q := _tile(side,x,(j+1.)/folds,w,d,h,rise)
						rod(p+Vector3.UP*.09,q+Vector3.UP*.09,.149,JADE,TILE,6,-1,2 if j==folds-1 else 0)
						trim.rod(p+Vector3.UP*.24,q+Vector3.UP*.24,.045,GOLD,BRASS,5,-1,2 if j==folds-1 else 0)
		if not hero and side>1:
			continue
		var rows := 30 if hero else 14
		for k in range(1,rows):
			var u := 2.*k/rows-1.
			var tip := _tile(side,u,1.,w,d,h,rise)
			if hero:
				_rib(side,u,w,d,h,rise,folds)
			trim.rod(tip,tip+outward*.17,.12,JADE,TILE,8,-1,2)
			if hero:
				trim.rod(tip+outward*.17,tip+outward*.19,.062,GOLD,BRASS,6,-1,2)
				trim.rod(tip-Vector3.UP*.07,tip-Vector3.UP*.32,.092,JADE,TILE,5,.018)
	_ridge(w,h+rise+.18)


## 筒瓦下半埋在屋面。三段弧面共用前后截线，不为每一折重复封底。
func _rib(side: int,u: float,w: float,d: float,h: float,rise: float,folds: int) -> void:
	var first := _tile(side,u,0.,w,d,h,rise)
	var tip := _tile(side,u,1.,w,d,h,rise)
	var across := Vector3.UP.cross(tip-first).normalized()*.081
	var lift := Vector3.UP*.074
	var p := first
	for j in folds:
		var q := _tile(side,u,(j+1.)/folds,w,d,h,rise)
		var a := -across*.47+lift
		var b := across*.47+lift
		trim.quad(p-across,q-across,q+a,p+a,tiles.lightened(.09),TILE)
		trim.quad(p+a,q+a,q+b,p+b,tiles.lightened(.16),TILE)
		trim.quad(p+b,q+b,q+across,p+across,tiles.lightened(.09),TILE)
		p=q


func _ridge(w: float,y: float) -> void:
	var crest := Vector3(0,y,-depth*.5)
	var dx := Vector3.RIGHT*w*.62
	rod(crest-dx,crest+dx,.22,JADE,TILE)
	rod(crest-dx+Vector3.UP*.216,crest+dx+Vector3.UP*.216,.058,GOLD,BRASS,6)
	for s: float in [-1.,1.]:
		var p := crest+dx*s
		for i in 4:
			var q := p+Vector3(s*(.26-.055*i),.1+.092*i,0)
			rod(p,q,.235-.045*i,tiles.lightened(.13),TILE,7,.19-.045*i)
			p = q
		rod(p,p+Vector3(-.2*s,.2,0),.101,GOLD,BRASS,6,.015)
		for z in [1.22,-depth-1.22]:
			var tip := Vector3(w*s,y-2.2-depth*.063+.72,z)
			rod(tip,tip+Vector3(.36*s,.39,0),.148,JADE,TILE,6,.062)
			if serial<=6:
				trim.rod(tip,tip-Vector3.UP*.62,.024,GOLD,BRASS,5)
				trim.lathe(tip,[-.93,.152,-.84,.12,-.69,.077,-.62,.022],GOLD,BRASS,8)
	if serial in [1,4,6,11,20,48]:
		for side: float in [-1.,1.]:
			var x := side*(half+.24)
			for i in 5:
				var p := Vector3(x,storey+.57,-depth+i*depth*.25)
				var end := p+Vector3(side*.98,-.52,0)
				bar(p,end,.21,.17,INK)
				bar(p-Vector3.UP*.92,end-Vector3(side*.17,.05,0),.16,.15,CEDAR)
				if i<4:
					var next := Vector3.BACK*depth*.25
					bar(end,end+next,.21,.16,INK)
					var out := Vector3.RIGHT*side*.15
					if side<0:
						quad(p+next,p,end+out,end+out+next,tiles,TILE)
					else:
						quad(p,p+next,end+out+next,end+out,tiles,TILE)
		for i in 12:
			var a := 2.*i/12.-1.
			var b := 2.*(i+1)/12.-1.
			var p := Vector3(a*(half+1.25),storey+.35+.42*pow(a,4),1.38)
			var q := Vector3(b*(half+1.25),storey+.35+.42*pow(b,4),1.38)
			bar(p,q,.24,.2,INK)
			quad(p,q,Vector3(q.x,storey+1.01,.28),Vector3(p.x,storey+1.01,.28),tiles,TILE)


func _armillary() -> void:
	var p := Vector3(0,eave+5.4,-depth*.5)
	rod(p-Vector3.UP*2.4,p+Vector3.UP*2.5,.13,GOLD,BRASS)
	lathe(p,[-.6,.12,-.4,.46,0,.58,.4,.46,.6,.12],PAPER,LIGHT)
	for angle in [0.,1.08,2.16]:
		var ring := Basis(Vector3.UP,angle)*Basis(Vector3.RIGHT,.37)
		for j in 32:
			var a := TAU*j/32.
			var b := TAU*(j+1)/32.
			rod(p+ring*Vector3(cos(a),sin(a),0)*1.92,p+ring*Vector3(cos(b),sin(b),0)*1.92,.067,GOLD,BRASS,6)
