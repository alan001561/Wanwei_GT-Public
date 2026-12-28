extends "harbour.gd"

func _eave(center: Vector3,u: float,v: float,w: float,d: float) -> Vector3:
	return center + Vector3(w*u,2.55*pow(1-absf(v),1.66)+0.84*pow(absf(u),5)*(0.36+absf(v)),d*v)

func roof(p: Vector3,w: float,d: float) -> void:
	for signum: int in [-1,1]:
		for i in range(20):
			var u := i*0.1-1.0
			for j in range(6):
				var v := j*signum/6.0
				var v2 := (j+1)*signum/6.0
				var a := _eave(p,u,v,w,d)
				var b := _eave(p,u+0.1,v,w,d)
				var c := _eave(p,u+0.1,v2,w,d)
				var e := _eave(p,u,v2,w,d)
				quad(a,b,c,e,PINE.lerp(JADE,0.18+0.052*j+0.075*cos(i*7.9)),GLAZE)
				stave(a,e,0.072,0.085,JADE,GLAZE,5,false)
				if j==5:
					stave(e,c,0.16,0.16,PINE,GLAZE,6,i==0 or i==19)
					stave(e-Vector3.UP*0.14,c-Vector3.UP*0.14,0.048,0.048,IVORY,GLAZE,5,i==0 or i==19)
				if i==0 or i==19:
					stave(a if i==0 else b,e if i==0 else c,0.15,0.15,JADE,GLAZE)
			if signum==1:
				stave(_eave(p,u,0,w,d),_eave(p,u+0.1,0,w,d),0.21,0.21,JADE,GLAZE,7,false)
		var fin := _eave(p,signum,0,w,d)
		stave(fin,fin+Vector3(signum*0.61,0.98,0),0.23,0.025,IVORY,GLAZE)

func house(p: Vector3,pickle: bool) -> void:
	roof(p+Vector3.UP*3.95,6.4,5.25)
	for i in range(20):
		var a := p+Vector3(-5+i*0.5,0.1,-4.38)
		var b := a+Vector3.RIGHT*0.499
		quad(a,b,b+Vector3.BACK*8.38,a+Vector3.BACK*8.38,TEAK.lightened(0.05*(i%3)),TIMBER)
	var plaster := Color("e3be8c") if pickle else Color("f2dea8")
	for side: int in [-1,1]:
		var a := p+Vector3(5*side,0,-4)
		var b := a+Vector3.BACK*8
		var up := Vector3.UP*4.5
		quad(a,b,b+up,a+up,plaster)
		tri(a+up,b+up,(a+b)/2+Vector3.UP*6.62,plaster)
		var jamb := p+Vector3(1.36*side,0,-4)
		quad(a,jamb,jamb+up,a+up,plaster)
		for post in [a,b,jamb]:
			stave(post,post+up,0.175,0.135,BARK)
		var window := p+Vector3(3.18*side,1.25,-4.02)
		var du := Vector3.RIGHT*1.14
		var dv := Vector3.UP*1.65
		quad(window-du,window+du,window+du+dv,window-du+dv,Color("f7b250"),LIGHT)
		for i in range(7):
			var rail := window-du+Vector3.RIGHT*(i*0.38)-Vector3.BACK*0.055
			stave(rail,rail+dv,0.038,0.044,BARK)
		for i in range(3):
			var sill := window+dv*(i*0.5)-Vector3.BACK*0.074
			stave(sill-du,sill+du,0.07,0.07,TEAK)
		lantern(jamb+Vector3(0,2.55,-0.64),0.74,AMBER)
		for j in range(4):
			vessel(p+Vector3(3.9*side,0.1,-2.3+1.42*j),1.48 if pickle else 0.95,pickle)
	var rear := p+Vector3(-5,0,4)
	quad(rear,rear+Vector3.RIGHT*10,rear+Vector3(10,4.5,0),rear+Vector3.UP*4.5,plaster)
	for j in range(3):
		var rail := p+Vector3(-5.5,3.39+0.34*j,-4.11)
		stave(rail,rail+Vector3.RIGHT*11,0.18,0.18,BARK if j!=1 else TEAK)
	for i in range(4):
		var top := p+Vector3(-1.34+i*0.68,3.8,-4.29)
		var hem := top+Vector3(0, -1.08+sin(i)*0.15,-0.15)
		var w := Vector3.RIGHT*0.64
		quad(top,top+w,hem+w,hem,Color("ae5028") if pickle else PINE)
		stave(hem,hem+w,0.048,0.048,IVORY,CLAY)
		tri(hem+w*0.25,hem+w*0.75,hem+w*0.5+Vector3.UP*0.28,IVORY)
	if pickle:
		var flue := p+Vector3(3,5,1.5)
		stave(flue,flue+Vector3.UP*2.55,0.49,0.36,BARK,CLAY)
		for i in range(7):
			var puff := flue+Vector3(0.08*i*i,2.9+i*0.71,0.1*i)
			mass(puff,Vector3(0.33+i*0.037,0.46,0.35),Color("d9ddd1"),i,STEAM,6)

func pavilion(p: Vector3) -> void:
	for x in [-3,3]:
		for z in [-2,2]:
			var foot := p+Vector3(x,-0.38,z)
			stave(foot,foot+Vector3.UP*4.0,0.16,0.12,TEAK)
		var rail := p+Vector3(x,3,-2.5)
		stave(rail,rail+Vector3.BACK*5,0.11,0.11,TEAK)
	roof(p+Vector3.UP*3.1,3.86,2.91)

func well(p: Vector3) -> void:
	turn(p,[Vector2(0.91,0),Vector2(0.89,0.7),Vector2(0.98,0.8),Vector2(0.66,0.85),
		Vector2(0.65,0.28),Vector2(0.0,0.28)],[Color("6f847a"),PINE,JADE,INK,MINT])
	for s: int in [-1,1]:
		var foot := p+Vector3.RIGHT*s*0.8
		stave(foot,foot+Vector3.UP*2.6,0.11,0.1,BARK)
	stave(p+Vector3(-1.1,2.42,0),p+Vector3(1.1,2.42,0),0.14,0.14,TEAK)
	stave(p+Vector3.UP*2.42,p+Vector3.UP*0.62,0.034,0.034,IVORY)

func fruit(p: Vector3) -> void:
	turn(p,[Vector2(0.01,-0.155),Vector2(0.12,-0.11),Vector2(0.17,0.01),Vector2(0.13,0.11),
		Vector2(0.04,0.146),Vector2(0.01,0.18)],[Color("cc531e"),Color("f67815"),AMBER,Color("ffcb47"),PINE],CLAY,8)

func citrus(p: Vector3,seed_id: int,fine) -> void:
	var fork := p+Vector3(0.24*sin(seed_id),1.78,0.19*cos(seed_id))
	stave(p-Vector3.UP*0.24,fork,0.33,0.188,BARK)
	if seed_id<3:
		var branch := Vector3(p.x,Shore.height(p.x,p.z-1)+1.94,p.z-1)
		stave(fork,branch,0.099,0.029,TEAK)
	for k in range(5):
		var a := k*2.39+seed_id*1.62
		var d := Vector3(cos(a),0,sin(a))
		var end := fork+d*(1.62-0.21*k)+Vector3.UP*(0.81+k*0.39)
		var elbow := fork.lerp(end,0.58)-Vector3.UP*0.26
		stave(fork,elbow,0.14,0.1,BARK)
		stave(elbow,end,0.1,0.03,TEAK)
		mass(end+Vector3.UP*0.53,Vector3(1.35,0.89,1.24),Color("38744c").lerp(Color("9aba39"),k*0.18),a,LEAF,7)
		var tip := end+d*0.71-Vector3.UP*0.22
		stave(end,tip,0.041,0.022,BARK)
		fruit(tip-Vector3.UP*0.155)
		for i in range(7):
			var u := Vector3(cos(a+i),0.4*sin(i),sin(a+i))
			var leaf := end+u*0.99+Vector3.UP*0.28
			var crossbar := u.cross(Vector3.UP)*0.18
			fine.tri(leaf-crossbar,leaf+u*0.67,leaf+crossbar,Color("94bc47"),LEAF)

func shell(p: Vector3) -> void:
	for i in range(12):
		var a := i*0.19-1.14
		var q := p+Vector3.UP*0.13
		var tip := q+Vector3(sin(a),-0.1,cos(a))*0.44
		var edge := q+Vector3(sin(a+0.19),-0.1,cos(a+0.19))*0.44
		tri(q,tip,edge,IVORY if i%2 else MINT,GLAZE)
		stave(q,tip,0.012,0.027,IVORY,GLAZE,5)

func grove(p: Vector3,i: int) -> void:
	var size := 1.07+0.34*sin(i*0.67)
	var fork := p+Vector3(sin(i),3.7*size,cos(i))
	stave(p-Vector3.UP*0.47,fork,0.4,0.18,BARK)
	for k in range(3):
		var b := fork+Vector3(2.1*cos(i+k*2.4),k*1.4,1.69*sin(i+k*2.4))*size
		stave(fork-Vector3.UP*0.84,b,0.17,0.06,TEAK)
		mass(b,Vector3(2.84,1.76,2.63)*size,Color("30634c").lerp(Color("7da441"),k*0.36),i+k,LEAF,6)

func market() -> void:
	for j in range(7):
		var p := Vector3(-15.4+j*1.25,2.42,-63.3)
		if j==3 or j==4: continue
		vessel(p,1.05+0.26*sin(j),j%2==0)
	for j in range(3):
		var p := Vector3(14.4+j*1.48,2.42,-64)
		turn(p,[Vector2(0.51,0),Vector2(0.6,0.42),Vector2(0.51,0.46),Vector2(0.45,0.24)],[TEAK,IVORY,BARK],TIMBER,13)
		mass(p+Vector3.UP*0.31,Vector3(0.53,0.34,0.48),Color("fff8db"),j)
	for i in range(18):
		var p := Vector3(3.4+sin(i)*0.64,2.42,-71+i*0.3)
		tri(p,p+Vector3(0.11,0.08,0.14),p+Vector3(-0.14,0,0.22),JADE if i%2 else IVORY,GLAZE)
	for i in range(3):
		vessel(Vector3(8+i*1.15,1.61,-121.6),1.26)

func firewood(p: Vector3) -> void:
	for i in range(8):
		var d := Vector3(cos(i*PI/4),0,sin(i*PI/4))
		stave(p+d*0.63,p+Vector3.UP*0.36,0.095,0.074,BARK)
		mass(p+d*0.81,Vector3(0.27,0.16,0.22),Color("616871"),i,CLAY,6)

func flame(p: Vector3) -> void:
	for i in range(5):
		var q := p+Vector3(0.26*cos(i*1.25),0.25,0.26*sin(i*1.25))
		stave(q,q+Vector3(0.09,0.74+0.23*cos(i*3.0),0),0.22,0.019,AMBER if i%2 else IVORY,LIGHT)
