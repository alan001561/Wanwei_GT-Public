extends "confection.gd"

const Dough := preload("confection.gd")

## 酥皮卷边挑出木窗。六条屋脊高翘，檐下另做深色底面。
func _eave(p: Vector3, r: float, angle: float, drop: float) -> Vector3:
	var corner := pow(.5+.5*cos(6*angle), 3.)
	var pleat := .5+.5*cos(18*angle)
	var reach := r*(.28+.72*drop)*(1.+.11*corner+.016*pleat)
	var lift := r*(.47*pow(1.-drop,2.)+.21*corner*drop*drop+.026*pleat)
	return p+Vector3(cos(angle)*reach, lift, sin(angle)*reach)

func roof(p: Vector3, r: float, tint: Color, trim: Dough) -> void:
	for i in 48:
		var a := i*TAU/48
		var b := (i+1)*TAU/48
		for j in 4:
			var inner := j*.25
			quad(_eave(p,r,a,inner),_eave(p,r,b,inner),_eave(p,r,b,inner+.25),
				_eave(p,r,a,inner+.25),tint,CRUST)
		var u := _eave(p,r,a,1.)
		var v := _eave(p,r,b,1.)
		var lip := Vector3.UP*r*.072
		var bevel := Vector3.UP*r*.125
		quad(v,u,u-lip,v-lip,FLOUR,CRUST)
		quad(v-lip,u-lip,u-bevel,v-bevel,CEDAR)
		quad(v-bevel,u-bevel,p+(u-p)*.5-bevel,p+(v-p)*.5-bevel,INK)
		if i%8 == 0:
			var crest := PackedVector3Array()
			for j in 9:
				crest.append(_eave(p,r,a,j*.125))
			trim.strand(crest,.076,GOLD,BRASS)
			trim.puff(u,Vector3.ONE*.139,GOLD,BRASS,8,5)
			trim.rod(u-bevel,u-bevel-Vector3.UP*.48,.021,CORD,LINEN,5)
			trim.lantern(u-bevel-Vector3.UP*.76,.28,JAM)

func tower(p: Vector3, levels: int, variant: int, trim: Dough) -> void:
	lathe(p, [-1.5,2.06, .5,2.06, .66,2.21, .8,2.08],JADE,GLAZE)
	for j in levels:
		var floor_p := p+Vector3.UP*(.68+j*3.54)
		var r := 2.04-j*.15
		var paint := RED if variant%2 else JADE
		lathe(floor_p,[0,r, 1.26,r, 1.4,r+.09, 1.52,r],paint,WOOD)
		lathe(floor_p,[1.52,r, 2.83,r, 2.9,r*.86, 3.6,r*.85],PAPER,LIGHT)
		for i in 16:
			var a := TAU*i/16
			var leg := floor_p + Vector3(cos(a),0,sin(a))*r
			rod(leg, leg+Vector3.UP*3.01, .103 if i%2==0 else .058, INK, WOOD, 6)
		roof(floor_p+Vector3.UP*2.96,r*1.53,HONEY if j%2 else Color("#dd6928"),trim)
	var cap := p+Vector3.UP*(.68+levels*3.54)
	lathe(cap,[0,1.25, .35,1.64, 1.04,1.65, 1.22,1.46],HONEY,CRUST,24)
	lathe(cap,[.61,1.67, .77,1.67],PLUM,GLAZE,24)
	for j in 12:
		var a := TAU*j/12.
		var q := cap+Vector3(cos(a)*1.38,1.13,sin(a)*1.38)
		puff(q,Vector3(.42,.31,.42),FLOUR,RICE)
		if j%2 == 0:
			puff(q+Vector3.UP*.3,Vector3.ONE*.24,JAM,GLAZE)
	var fruit := cap+Vector3.UP*2.12
	if variant%2 == 0:
		puff(fruit,Vector3(1.21,1.1,1.21),Color("#ff8021"),GLAZE,24,14,8)
		rod(fruit+Vector3.UP*.98,fruit+Vector3(.18,1.6,0),.097,INK)
		for side: float in [-1.,1.]:
			var stem := fruit+Vector3.UP*1.23
			var tip := stem+Vector3(.51,.69,.88*side)
			var leaf := (stem+tip)*.5
			quad(stem,leaf+Vector3(.35,.14,0),tip,leaf-Vector3(.35,.12,0),MINT,GLAZE)
	else:
		puff(fruit,Vector3(1.18,1.09,1.18),FLOUR,LAMP,24,12,8)
		lathe(fruit,[.96,.4, 1.23,.48, 1.4,.2, 1.96,.028],GOLD,BRASS)

## 从蒸笼到糯米山，近看可见两层箍、盖沿与不同馅色。
func steamer(p: Vector3, r: float, filling: Color, stacked: int) -> void:
	for layer in stacked:
		var q := p+Vector3.UP*r*.58*layer
		lathe(q,[0,r*.91, .09*r,r, .55*r,r, .62*r,r*.96, .62*r,r*.87, .34*r,r*.87],
			Color("#e7a04d"), WOOD, 14)
		for height: float in [.16,.47]:
			lathe(q,[height*r,1.012*r,(height+.044)*r,1.012*r],CEDAR,WOOD,14)
	rod(p+Vector3.UP*r*(.58*stacked-.24),p+Vector3.UP*r*(.58*stacked-.2),r*.94,CORD,WOOD,12)
	for j in 10:
		var a := TAU*j/(7. if j<7 else 3.)
		var d := .62 if j<7 else .29
		var q := p+r*Vector3(cos(a)*d,.58*stacked+(.01 if j<7 else .37),sin(a)*d)
		puff(q,Vector3(.28,.25,.28)*r,filling,GLAZE if filling==JAM else RICE,8,5)

func pennant(p: Vector3, facing: float, dye: Color) -> void:
	var reach := Vector3.BACK*facing
	rod(p,p+reach*1.42,.061,INK)
	rod(p-Vector3.UP*.58,p+reach*.65,.047,GOLD,BRASS)
	var mid := p+reach*.86
	for j in 6:
		var u := (j-3)*.15
		var v := u+.15
		var a := mid+reach*u
		var b := mid+reach*v
		var c := a+Vector3(.05*cos(13*u),-2.06+u*u*1.84,0)
		var d := b+Vector3(.05*cos(13*v),-2.06+v*v*1.84,0)
		quad(a,b,d,c,dye,LINEN)
		quad(c,d,d-Vector3.UP*.081,c-Vector3.UP*.081,GOLD,BRASS)
	for j in 3:
		puff(mid-Vector3.UP*(.53+j*.43),Vector3(.115,.2,.21),[FLOUR,HONEY,JAM][j],LAMP)

func _awning(p: Vector3, facing: float, u: float, t: float) -> Vector3:
	var lift := .49*pow(absf(u), 4.)+.095*cos(PI*u*5)
	return p+Vector3(2.42*u,3.21+lift+1.12*(1.-t)**2,facing*(-1.12+2.69*t))

func stall(p: Vector3, variant: int) -> void:
	var facing := 1. if p.z < 64.0 else -1.
	var front := Vector3.BACK*facing
	var dx := Vector3.RIGHT*2.15
	var dye := JADE if variant%2 else PLUM
	var bread := HONEY if variant%2 else Color("#e6782b")
	bar(p-dx,p+dx,1.76,1.95,INK)
	bar(p-dx+Vector3.UP*.99,p+dx+Vector3.UP*.99,1.98,.14,CEDAR)
	bar(p-dx+front*.895+Vector3.UP*.77,p+dx+front*.895+Vector3.UP*.77,.05,.21,dye,LINEN)
	for side: float in [-1.,1.]:
		for z: float in [-.74,.76]:
			var pole := p+Vector3.RIGHT*side*2.+front*z
			rod(pole,pole+Vector3.UP*(4.96 if z<0 else 3.71),.115,RED)
			rod(pole+Vector3.UP*2.88,pole+Vector3.UP*2.99,.146,GOLD,BRASS)
			if z<0 and side<0:
				pennant(pole+Vector3.UP*4.89,facing,dye)
		var lamp := p+Vector3.RIGHT*side*1.83+front*1.28
		rod(lamp+Vector3.UP*3.36,lamp+Vector3.UP*2.65,.025,CORD)
		lantern(lamp+Vector3.UP*2.48,.348,FLOUR if side<0 else JAM)
	var crown := p-front*.9+Vector3.UP*4.24
	bar(crown-dx,crown+dx,.3,.32,INK)
	for i in 30:
		var a := (i-15)/15.
		var b := (i-14)/15.
		for j in 4:
			var t := j*.25
			quad(_awning(p,facing,a,t),_awning(p,facing,a,t+.25),_awning(p,facing,b,t+.25),
				_awning(p,facing,b,t),bread,CRUST)
			if i==0 or i==29:
				var side := a if i==0 else b
				var start := _awning(p,facing,side,t)
				var end := _awning(p,facing,side,t+.25)
				var seam := Vector3.UP*.32
				quad(start,end,end-seam,start-seam,FLOUR,CRUST)
		var u := _awning(p,facing,a,1.)
		var v := _awning(p,facing,b,1.)
		var l := u-Vector3.UP*(.28+.087*cos(PI*a*5))
		var r := v-Vector3.UP*(.28+.087*cos(PI*b*5))
		quad(u,v,r,l,FLOUR,CRUST)
		quad(l,r,r-Vector3.UP*.1,l-Vector3.UP*.1,dye,LINEN)
		var rear_a := _awning(p,facing,a,0.)
		var rear_b := _awning(p,facing,b,0.)
		var seam := Vector3.UP*.32
		quad(rear_a,rear_b,rear_b-seam,rear_a-seam,CEDAR)
		quad(l,r,rear_b-seam,rear_a-seam,CEDAR)
	steamer(p+Vector3.UP*1.06,.56,[FLOUR,JAM,HONEY][variant%3],2)
	for side: float in [-1.,1.]:
		var q := p+Vector3.RIGHT*side*1.19
		steamer(q+Vector3.UP*1.06,.486,JAM if side>0 else FLOUR,1 if side>0 else 3)

func display(p: Vector3, variant: int) -> void:
	var front := Vector3.BACK*(1. if p.z < 64. else -1.)
	for side: float in [-1.,1.]:
		var q := p+Vector3.RIGHT*side*1.19
		hawthorn(q+Vector3.UP*3.24+front*1.06,3+variant%2,.12,variant)
	for j in 5:
		var bun := p+front*.76+Vector3((j-2)*.72,1.23,0)
		lathe(bun,[-.17,.134,-.046,.265,.01,.28,.038,.253],MINT if variant%2==0 else FLOUR,GLAZE)
		match variant:
			1: # 蜜果签
				var tip := bun+Vector3(.11,.58,.0)
				rod(bun-Vector3.UP*.1,tip,.013,CORD,WOOD,5)
				for k in 3:
					puff(bun.lerp(tip,.31*k+.1),Vector3.ONE*.1,[JAM,HONEY,PLUM][(j+k)%3],GLAZE)
			2: # 绞糖酥圈
				var twist := PackedVector3Array()
				for k in 25:
					var t := TAU*k/24.
					twist.append(bun+Vector3(.155*cos(t),.07+.032*sin(6*t),.155*sin(t)))
				strand(twist,.078,HONEY,CRUST)
			3: # 桃花汤圆
				rod(bun-Vector3.UP*.041,bun+Vector3.UP*.009,.248,HONEY,GLAZE)
				for k in 3:
					var t := TAU*k/3.
					puff(bun+Vector3(.119*cos(t),.046,.119*sin(t)),Vector3.ONE*.107,
						FLOUR if k else Color("#ff9082"),RICE)
			_:
				puff(bun+Vector3.UP*.06,Vector3(.228,.18,.228),HONEY if j%2 else FLOUR,CRUST,16,7,7)

func bowl(p: Vector3) -> void:
	lathe(p,[-1.42,.83, .24,.83, .37,1.15, .52,1.12, .6,.82],INK,WOOD,24)
	lathe(p,[.55,.73, .62,.71, .72,.8, .94,1.16, 1.31,1.38, 1.46,1.4, 1.51,1.33,
		1.34,1.29],MINT,GLAZE,32)
	lathe(p,[1.39,1.412, 1.47,1.414, 1.51,1.368],GOLD,BRASS,32)
	rod(p+Vector3.UP*1.21,p+Vector3.UP*1.36,1.307,Color("#f09237"),GLAZE,32)
	for i in 13:
		var a := TAU*i/(9. if i<9 else 4.)
		var d := .94 if i<9 else .425
		var q := p+Vector3(cos(a)*d,1.44 if i<9 else 1.72,sin(a)*d)
		puff(q,Vector3.ONE*.323,FLOUR if i%3 else Color("#ff9082"),RICE,14,8)
	puff(p+Vector3.UP*2.018,Vector3.ONE*.41,FLOUR,LAMP,20,12)
	rod(p+Vector3(.62,1.32,-.37),p+Vector3(1.65,3.22,-.65),.064,CEDAR,WOOD,8,.095)
	for i in 12:
		var a := i*TAU/12
		puff(p+Vector3(cos(a)*1.241,1.093,sin(a)*1.241),Vector3.ONE*.093,GOLD,BRASS)
