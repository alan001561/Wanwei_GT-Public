extends "joinery.gd"

const Kit := preload("joinery.gd")
const CELADON := Color("#b1d7c3")
const FISH := Color("#72b7ba")
const SHELL := Color("#f08b52")
var fine := Kit.new()


func build(host: Node3D,site: Node3D,id: int,half: float) -> void:
	var color := RED if id==1 else Color("#188185")
	for s: float in [-1.,1.]:
		var mid := (half+1.96)*.5*s
		var p := Vector3(mid,0,1.63)
		var r := (half-2.22)*.5
		_canopy(p,r,color,id)
		bar(p+Vector3(-r,-.14,0),p+Vector3(r,-.14,0),2.54,.29,ROCK,SLATE)
		bar(p+Vector3(-r,.91,0),p+Vector3(r,.91,0),1.15,.14,CEDAR)
		bar(p+Vector3(-r,.73,.47),p+Vector3(r,.73,.47),.13,.21,INK)
		for dx: float in [-1.,1.]:
			for z: float in [-.39,.39]:
				bar(p+Vector3(dx*(r-.18),0,z),p+Vector3(dx*(r-.18),.87,z),.14,.14,CEDAR)
		host.wall(site,"MarketCounter",p+Vector3.UP*.55,Vector3(2*r,1.1,1.29))
		if id==1:
			_kitchen(p,s)
		else:
			_fishmonger(p,s)
	host.batch(self,site,"SoupAndNoren" if id==1 else "FishAndBaskets")
	host.batch(fine,site,"Tableware" if id==1 else "ScalesAndNet",true)


func _canopy(p: Vector3,r: float,color: Color,id: int) -> void:
	var beam := Vector3(p.x,3.01,2.61)
	var dx := Vector3.RIGHT*(r+.12)
	var rear := Vector3(p.x,3.78,.48)
	bar(beam-dx,beam+dx,.11,.12,INK)
	bar(rear-dx,rear+dx,.185,.185,INK)
	# 内外两根抱柱板把斜撑收回墙面，弯椽贴合棚面，不再用穿布的直弦。
	for s: float in [-1.,1.]:
		var top := rear+s*dx
		bar(top-Vector3(0,2.02,.1),top-Vector3(0,-.04,.1),.16,.28,INK)
		bar(top-Vector3.UP*1.82,beam+s*dx,.103,.108,CEDAR)
		var joint := top
		for j in range(1,6):
			var next := top+Vector3(0,.78*(1-j*.2)**2-.766,2.13*j*.2)
			bar(joint,next,.09,.095,CEDAR)
			joint=next
		var pin := beam+s*dx
		fine.rod(pin-Vector3.BACK*.05,pin+Vector3.BACK*.08,.046,GOLD,BRASS,8)
	for i in 7:
		var a := p.x+(r+.12)*(2.*i/7.-1.)
		var b := p.x+(r+.12)*(2.*(i+1)/7.-1.)
		var stripe := color if i%2==0 else Color("#e3c998")
		for j in 5:
			var v := j*.2
			var left := Vector3(a,3.09+.78*(1.-v)**2,.5+2.18*v)
			var right := Vector3(b,3.09+.78*(.8-v)**2,.5+2.18*(v+.2))
			quad(left,right-Vector3.RIGHT*(b-a),right,left+Vector3.RIGHT*(b-a),stripe,BROCADE)
		for j in 4:
			var x := lerpf(a+.008,b-.008,j*.25)
			var y := lerpf(a+.008,b-.008,(j+1)*.25)
			quad(Vector3(x,3.09,2.68),Vector3(x,2.89-.12*sin(j*PI/4.),2.72),
				Vector3(y,2.89-.12*sin((j+1)*PI/4.),2.72),Vector3(y,3.09,2.68),stripe,BROCADE,id if i%2==0 else 3)
			# 每片垂帘单独展开，经纬沿布边走。米白帘不绣图样。
			uv[-4]=Vector2(j*.25,0)
			uv[-3]=Vector2(j*.25,1)
			uv[-2]=Vector2((j+1)*.25,1)
			uv[-1]=Vector2((j+1)*.25,0)


func _kitchen(p: Vector3,s: float) -> void:
	if s<0:
		var pot := p+Vector3.UP*.98
		lathe(pot,[0,.51,.19,.49,.23,.41,.29,.44],INK,SLATE,16)
		lathe(pot,[.15,.46,.21,.5,.25,.47],PAPER,LIGHT)
		lathe(pot,[.26,.29,.35,.46,.61,.5,.67,.56,.72,.53,.72,.44],Color("#435057"),BRASS,16)
		rod(pot+Vector3.UP*.66,pot+Vector3.UP*.69,.463,SHELL,GLAZE,16)
		rod(pot+Vector3(.12,.67,0),pot+Vector3(.52,1.14,-.11),.035,CORD)
		for dx: float in [-1.,1.]:
			rod(pot+Vector3(.47*dx,.58,0),pot+Vector3(.72*dx,.58,0),.081,GOLD,BRASS)
			_bowl(pot+Vector3(.98*dx,0,.19))
		for i in 7:
			var a := i*TAU/7
			var food := pot+Vector3(cos(a)*.27,.69,sin(a)*.27)
			fine.rod(food,food+Vector3.UP*.045,.068,CELADON if i%2 else GOLD,GLAZE)
	else:
		for i in 4:
			_bowl(p+Vector3((i-1.5)*.62,.98,.26))
			var jar := p+Vector3((i-1.5)*.57,.98,-.23)
			fine.lathe(jar,[0,.135,.23,.21,.37,.16,.41,.086,.47,.094],JADE if i%2 else RED,GLAZE)
			fine.rod(jar+Vector3.UP*.44,jar+Vector3.UP*.53,.091,CORD)
		for i in 6:
			var hook := p+Vector3((i-2.5)*.36,3.01,.98)
			fine.rod(hook,hook-Vector3.UP*.54,.014,CORD,LINEN,4)
			for j in 3:
				var pod := hook-Vector3.UP*(.47+j*.135)
				fine.rod(pod,pod+Vector3(.083,-.21,.04),.082,RED if i%2 else SHELL,GLAZE,7,.016)


func _bowl(p: Vector3) -> void:
	fine.lathe(p,[0,.105,.041,.088,.12,.19,.19,.21,.2,.18,.15,.16],CELADON,GLAZE)
	fine.rod(p+Vector3.UP*.14,p+Vector3.UP*.16,.166,SHELL,GLAZE)
	for i in 2:
		fine.rod(p+Vector3(-.22,.21,-.11+i*.04),p+Vector3(.25,.21,.06+i*.04),.012,INK,WOOD,5)


func _fishmonger(p: Vector3,s: float) -> void:
	for x: float in [-1.21,0.,1.21]:
		var basket := p+Vector3(x,.98,0)
		lathe(basket,[0,.39,.07,.46,.25,.52,.3,.54,.33,.51,.31,.47,.13,.42],CORD,LINEN)
		rod(basket+Vector3.UP*.134,basket+Vector3.UP*.17,.439,Color("#438395"),GLAZE,12)
		for i in 16:
			var a := TAU*i/16.
			var out := Vector3(cos(a),0,sin(a))
			fine.rod(basket+out*.405,basket+out*.547+Vector3.UP*.31,.019,INK,WOOD,4)
		for j in 3:
			_fish(basket+Vector3(0,.29+.025*(j%2),.206*(j-1)),FISH if j!=1 else SHELL)
	if s>0:
		_net(p)
	else:
		_balance(p)


func _fish(p: Vector3,color: Color) -> void:
	rod(p-Vector3.RIGHT*.29,p+Vector3.RIGHT*.09,.027,color,GLAZE,7,.117)
	rod(p+Vector3.RIGHT*.09,p+Vector3.RIGHT*.34,.117,CELADON,GLAZE,7,.031)
	for s: float in [-1.,1.]:
		fine.rod(p-Vector3.RIGHT*.24,p+Vector3(-.39,.11*s,0),.021,color,GLAZE,5,.049)
		fine.rod(p+Vector3(.21,.036,.07*s),p+Vector3(.21,.036,.095*s),.026,INK,GLAZE,6)
		fine.rod(p+Vector3(-.04,0,.074*s),p+Vector3(.045,.14,.06*s),.043,JADE,GLAZE,5,.015)


func _net(p: Vector3) -> void:
	var top := p+Vector3(0,2.73,-.34)
	bar(top-Vector3.RIGHT*1.72,top+Vector3.RIGHT*1.72,.08,.08,INK)
	for s: float in [-1.,1.]:
		var end := top+Vector3.RIGHT*(1.57*s)
		rod(end,end+Vector3(0,1.05,-.81),.028,CORD,LINEN,6)
		rod(end,end+Vector3(0,.28,1.32),.018,CORD,LINEN,5)
		hoop(end,Vector3.UP,Vector3.BACK,.063,.016,GOLD,BRASS,8,4)
	for i in 16:
		var x0 := (i-7.5)*.209
		var tie := top+Vector3.RIGHT*x0
		fine.rod(tie,tie-Vector3.UP*(.055+.13*cos(.91*x0)),.015,CORD,LINEN,4,-1,0)
		for j in 5:
			for s: float in [-1.,1.]:
				var x := (i-7.5)*.209
				var end := x+s*.1045
				if j%2:
					var swap := x
					x = end
					end = swap
				var a := Vector3(x,-.19*j-.055-.13*cos(.91*x),.042*j)
				var b := Vector3(end,-.19*(j+1)-.055-.13*cos(.91*end),.042*(j+1))
				fine.rod(top+a,top+b,.013,CORD,LINEN,4,-1,0)
	for i in 5:
		var hook := top+Vector3.RIGHT*(i-2)*.68
		rod(hook,hook-Vector3.UP*.21,.024,CORD,LINEN,5)
		lathe(hook,[-.29,.018,-.23,.09,-.15,.09,-.09,.018],PAPER if i%2 else SHELL,GLAZE,7)


func _balance(p: Vector3) -> void:
	var pivot := p+Vector3(0,2.42,.13)
	var rear := Vector3(p.x,3.78,.48)
	var end := Vector3(p.x,3.01,2.61)
	var hanger := Vector3(p.x,3.045,pivot.z)
	bar(rear,hanger,.115,.13,INK)
	bar(hanger,end,.115,.13,INK)
	rod(pivot,hanger,.024,CORD,LINEN,5)
	hoop(pivot,Vector3.UP,Vector3.BACK,.061,.013,GOLD,BRASS,10,4)
	rod(pivot-Vector3.RIGHT*1.13,pivot+Vector3.RIGHT*1.13,.043,CEDAR)
	for s: float in [-1.,1.]:
		var hook := pivot+Vector3.RIGHT*s
		var pan := hook-Vector3.UP*.69
		for j in 3:
			var a := TAU*j/3
			rod(hook,pan+Vector3(cos(a)*.32,0,sin(a)*.32),.014,GOLD,BRASS,4,-1,0)
		lathe(pan,[-.14,.014,-.085,.21,0,.34,.022,.32,-.094,.015],GOLD,BRASS)
