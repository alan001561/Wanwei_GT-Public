extends RefCounted

const Mason=preload("28_mason.gd")
const TRAILS:={
	"W0":["白线下坡","村里赶早的车先到这里。认准石上的白线，顺着它就能找到西边的盐岩。",0],
	"W1":["卤泉三叠","泉水一退，凹槽里就结一层白花。窑匠取了够揉一炉的分量，剩下的等下一车人。",0],
	"W2":["盐脊背阴","落到最深处，手背先觉出凉。看见绳栏就该掉头，回家一路都是上坡。",0],
	"E0":["旧陶券","两边的砖色不同。最初只烧了半座券，另一半是隔年三家窑合起来续的。",1],
	"E1":["双耳陶涧","风一钻进砖缝便有了高低声。赶车人听着回声调慢脚步，等身后的空篓追上。",1],
	"E2":["火印弯","沿路最后一处赭印。旧时送去的每只新罐，都要在这座拱下互相碰一碰口。",1],
	"N0":["初筛风口","布角翻起来的时候，村里的大轮就要转快了。逆风走，能闻到还没碾开的麦香。",2],
	"N1":["低帆谷","短帆只挡扬起的麦壳，给风留了一道口。取下来的壳又能烧暖一夜的醒面室。",2],
	"N2":["麦芒窄隘","旧绳每短一寸，窄隘里就多出一段回家的路。前头的绳栏是这一程最北的停脚处。",2],
	"S0":["滴水檐","水槽一侧微微低下去，让漏下的泉水落到石缝里的蕨根旁。",3],
	"S1":["青渠回弯","挑水人把空桶靠在顺手的一面，走回来的时候，另一只手要给热汤腾地方。",3],
	"S2":["风槽尾","低处水痕泛青，上面的石头已经干了。要回村就沿着水痕逆风走。",3],
	"NE":["换绳台","北路带来的旧帆在这里拆开。长绳留给东边的陶车，短绳扎麦。",2],
	"ES":["引汤槽","烧热的陶罐先在水声旁歇一歇。沿着弯道走，能从旧陶道接回南边。",3],
	"SW":["咸水坡","这里的青苔只生在半边。落雨后能尝出水味变了，汤铺的木桶也就收起来了。",0],
	"WN":["石匠的拱","西边开石，北边借风。砖拱把两路车辙合在一起，穿过去仍能接回村口。",1],
	"ridge":["天梁复道","下方谷地被岩褶收住，头顶只剩斜拉的绳索。走过梁背能从北隘接回东路。",4]
}
const NOTES:=[
	"长凳两端都被坐亮了。","红绳扎成活结，方便过路人添一把麦。","缸口的苔痕朝着来路。","炭钵里的微火够暖一双手。",
	"换下的轮圈靠着路牌，仍能听见风从辐条间穿过。","麦囤留着浅浅一层新谷。","扁担横过来放，桶里的水不容易洒。"
]
const OAK=Color("77432c")
const EDGE=Color("d5934e")
const TILE=Color("aa4d2e")
const VERDIGRIS=Color("427779")
const ROCK=Color("6c5660")

static func inscription(id:String,n:int,article:int) -> Dictionary:
	var trail:Array=TRAILS[id]
	return {"title":trail[0]+" · "+["初歇","二亭","三亭","四亭","五亭","六亭"][mini(n,5)],
		"body":NOTES[article]+" "+trail[1]}

static func landmark(station:Node3D,contact,bank,row:Dictionary,id:String) -> void:
	var p:Vector3=row.p
	var across:Vector3=row.side
	var along:=Vector3.UP.cross(across)
	var m:=Mason.new(contact,p)
	match TRAILS[id][2]:
		0:_salt(m,p,across,along,row)
		1:_arch(m,p,across,along,row.half)
		2:_sails(m,p,across,along,row.half,false)
		3:_supply(m,p,across,along,row.half)
		4:_sails(m,p,across,along,row.half,true)
	m.commit(station,bank.material,"行迹_"+id,182.)

static func _salt(m,p:Vector3,u:Vector3,v:Vector3,row:Dictionary) -> void:
	# 从两岸晶层长出的斜柱，根脚埋进原石，六棱切面各自吃光。
	for side in [-1,1]:
		for j in 7:
			var h:=2.75+6.14*(.5+.5*sin(j*2.416+side*1.543+row.phase))
			var base:Vector3=p+u*side*(row.half+.96+.48*cos(j*1.85))+v*(j-3)*.84-Vector3.UP*1.17
			var tilt:Vector3=-u*side*(.112*h)+v*(.48*sin(j))
			var peak:=base+Vector3.UP*h+tilt
			var r:=.428+.193*cos(j*2.853)
			for f in 6:
				var a:=TAU*f/6.
				var b:=TAU*(f+1)/6.
				var normal:=u*cos(a)+v*sin(a)
				var x:=normal*r
				var y:Vector3=(u*cos(b)+v*sin(b))*r
				var a0:=base+x
				var b0:=base+y
				var a1:=peak+x*.84
				var b1:=peak+y*.84
				var tint:=Color("b6846d").lerp(Color("f6e8c5"),.44+.223*sin(j+f*2.))
				m.quad(a0,b0,b1,a1,tint,2,"",false,normal)
				m.tri(a1,b1,peak+Vector3.UP*(r*1.53)+tilt*.16,tint.lightened(.159),10,"",false,normal+Vector3.UP)
				var s:=.76+.032*sin(j*2.)
				m.quad(a0.lerp(a1,s)+x*.024,b0.lerp(b1,s)+y*.024,b0.lerp(b1,s+.037)+y*.024,a0.lerp(a1,s+.037)+x*.024,Color("fff1c1"),2,"",false,normal)

static func _arch(m,p:Vector3,u:Vector3,v:Vector3,half:float) -> void:
	var r:=half+.351
	for side in [-1,1]:
		var foot:Vector3=p+u*side*(r+.413)
		for j in 9:
			var a:=foot+Vector3.UP*(j*.465-.561)
			m.beam(a,a+Vector3.UP*.458,1.168 if j<3 else .949,1.156,TILE if j%3 else ROCK,1)
		m.beam(foot+Vector3.UP*3.508,foot+Vector3.UP*3.759,1.276,1.38,EDGE,1)
	var c:=p+Vector3.UP*3.721
	for i in 23:
		var start:float=PI*(i+.019)/23.
		var end:float=PI*(i+.981)/23.
		var a:=u*cos(start)+Vector3.UP*.67*sin(start)
		var b:=u*cos(end)+Vector3.UP*.67*sin(end)
		var depth:=v*(.53 if i!=11 else .721)
		var x:=c+a*r
		var y:=c+b*r
		var z:=c+b*(r+1.02)
		var w:=c+a*(r+1.02)
		var clay:=TILE.lerp(EDGE,.185+.167*sin(i*2.3))
		if i==11:clay=VERDIGRIS
		for s in [-1,1]:
			var d:Vector3=depth*s
			m.quad(x+d,y+d,z+d,w+d,clay,1,"",false,d)
			m.beam(x+d,y+d,.118,.124,EDGE,1)
		m.quad(x-depth,y-depth,y+depth,x+depth,clay.darkened(.21),1,"",true,-a)
		m.quad(w-depth,z-depth,z+depth,w+depth,clay,1,"",false,a)
		m.quad(w-depth,x-depth,x+depth,w+depth,clay.darkened(.09),1,"",false,w-z)

static func _sails(m,p:Vector3,u:Vector3,v:Vector3,half:float,ridge:bool) -> void:
	var r:=half+.82
	for s in [-1,1]:
		var base:Vector3=p+u*s*r
		m.beam(base-Vector3.UP*.7,base+Vector3.UP*9.04,.407,.372,OAK,0)
		m.beam(base+Vector3.UP*5.583,base-u*s*2.71+Vector3.UP*8.274,.208,.223,EDGE,0)
		for h in [1.32,5.53,8.31]:
			m.beam(base+Vector3.UP*(h-.111),base+Vector3.UP*(h+.111),.518,.511,VERDIGRIS,4)
	var last:=Vector3.ZERO
	var n:=14
	for i in range(n+1):
		var t:=float(i)/n
		var loc:=p+u*r*(t*2.-1.)+Vector3.UP*(8.317-sin(t*PI)*1.109)
		if i>0:
			m.beam(last,loc,.068,.075,EDGE,3)
			if ridge:
				m.beam(last-Vector3.UP*1.34,loc-Vector3.UP*1.34,.133,.14,OAK,0)
				m.beam(last,loc-Vector3.UP*1.34,.074,.073,EDGE,0)
				m.beam(last-Vector3.UP*1.34,loc,.074,.073,OAK,0)
			if (i%3!=1 and not ridge) or (ridge and i%4==0):
				var a:=last.lerp(loc,.088)
				var b:=last.lerp(loc,.912)
				var tail:=1.17+.407*sin(i*1.413)+(1.19 if ridge else 0.)
				for j in 6:
					var t0:=j/6.
					var t1:=(j+1)/6.
					var a0:Vector3=a+v*.29*sin(t0*2.631)-Vector3.UP*tail*t0
					var b0:Vector3=b+v*.31*sin(t0*2.737)-Vector3.UP*tail*t0
					var a1:Vector3=a+v*.29*sin(t1*2.631)-Vector3.UP*tail*t1
					var b1:Vector3=b+v*.31*sin(t1*2.737)-Vector3.UP*tail*t1
					var cloth:Color=Color("efc16e") if j in [0,4] else (VERDIGRIS if i%2 else TILE)
					var first:int=m.positions.size()
					m.quad(a0,b0,b1,a1,cloth,3,"",false,v)
					for k in range(first,m.positions.size()):
						var y:float=m.positions[k].y+m.origin.y
						m.kinds[k]=Vector2(3,clampf(((a.y+b.y)*.5-y)/tail,0.,1.))
		last=loc

static func _supply(m,p:Vector3,u:Vector3,v:Vector3,half:float) -> void:
	var span:=half+1.083
	for side in [-1,1]:
		var foot:Vector3=p+u*side*span
		m.beam(foot-Vector3.UP,foot+Vector3.UP*6.762,.77,.817,ROCK,2)
		for s in [-1,1]:
			m.beam(foot+Vector3.UP*3.18+v*.417*s,foot+Vector3.UP*6.462-u*side*3.292+v*.417*s,.277,.302,OAK,0)
	var start:=p-u*(span+2.7)+Vector3.UP*7.212
	var end:=p+u*(span+.466)+Vector3.UP*6.733
	m.beam(start,end,1.411,.454,OAK,0,true)
	for s in [-1,1]:
		var offset:Vector3=Vector3.UP*.394+v*s*.616
		m.beam(start+offset,end+offset,.196,.518,VERDIGRIS,10)
	var a:=start+Vector3.UP*.448
	var b:=end+Vector3.UP*.448
	m.quad(a-v*.55,b-v*.55,b+v*.55,a+v*.55,Color("509692"),9)
	for i in 18:
		var f:=i/18.
		var q:Vector3=b+u*.686*sqrt(f)-Vector3.UP*7.69*f
		var r:Vector3=b+u*.686*sqrt(f+1./18.)-Vector3.UP*7.69*(f+1./18.)
		var w:=v*(.477-.217*f)
		m.quad(q-w,q+w,r+w,r-w,Color("539598"),9,"",false,-u)
		m.quad(q-w-u*.008,q-w*.82-u*.008,r-w*.82-u*.008,r-w-u*.008,Color("cbd9bc"),9,"",false,-u)
