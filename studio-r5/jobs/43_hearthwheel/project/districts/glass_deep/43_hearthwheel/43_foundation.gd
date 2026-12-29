extends RefCounted

## 中庭地基、持水岸、三个拱口、引水木渠和层轮。整段岸线在实走地坪之外收口。
const Road := preload("res://districts/glass_deep/43_hearthwheel/43_paths.gd")
const Batch := preload("res://districts/glass_deep/43_hearthwheel/43_batch.gd")
const O := Road.ORIGIN
const U := Vector3.UP
var piers := 0
var arches := 0
var chain := []
var lips := []
var outfalls: MeshInstance3D
var parapets := 0

func _quay(m: Batch,a: Vector3,b: Vector3,out: Vector3,walk: bool) -> void:
	var dir := a.direction_to(b)
	var count := ceili(a.distance_to(b)/2.37)
	m.quad(a,b,b-U*4.92+out*.312,a-U*4.92+out*.312,12,.68,2.78)
	for j in count:
		var p := a.lerp(b,float(j)/count)
		var q := a.lerp(b,float(j+1)/count)
		# 挑唇、错缝压脚和半浸水的梁端。
		m.prism(p-U*.122,q-U*.122,.26,.233,0)
		if j%3==0:
			m.prism(p-U*4.71+out*.292,p-U*.199+out*.053,.39,.412,1)
			m.prism(p-U*.763+out*.076,p-U*.575+out*.076,.439,.451,3)
			piers += 1
		for k in 3:
			var x := p+dir*.023+out*(.116+k*.074)-U*(.48+k*.531)
			var y := q-dir*.023+out*(.116+k*.074)-U*(.48+k*.531)
			m.prism(x,y,.19,.477,12 if (k+j)%5==0 else 0,.75+.112*cos(j*3.7+k))
		if walk:
			m.top(p-out*.84+U*.009,p-out*.237+U*.009,q-out*.237+U*.009,q-out*.84+U*.009,12,.784,1.44)

func _parapet(m: Batch,road: Road,a: Vector3,b: Vector3) -> void:
	var axis := a.direction_to(b)
	var n := ceili(a.distance_to(b)/2.354)
	var angle := atan2(axis.x,axis.z)
	road.add_obstacle((a+b)*.5+U*.56,Vector3(.224,1.145,a.distance_to(b)),angle,"驳岸栏")
	m.prism(a+U*.877,b+U*.877,.113,.137,1)
	m.prism(a+U*.347,b+U*.347,.094,.077,2)
	for j in n+1:
		var p := a.lerp(b,float(j)/n)
		m.prism(p-U*.122,p+U*1.078,.176,.168,1)
		m.prism(p+U*.739,p+U*.834,.19,.19,3)
		m.prism(p+U*1.043,p+U*1.11,.231,.239,4)
		if j<n and j%3!=0:
			var q := a.lerp(b,float(j+1)/n)
			m.prism(p+U*.361,q+U*.874,.076,.084,1)
		parapets += 1

func _bank(m: Batch,road: Road) -> void:
	for s in [-1,1]:
		var edge: Vector3 = Vector3.RIGHT*s
		var a := O+Vector3(s*19,0,0)
		_quay(m,a,a+Vector3.FORWARD*46,edge,false)
		_quay(m,O+Vector3(s*11,0,-46),O+Vector3(s*11,0,-50),edge,true)
		for z in [0,-12,-24,-36]:
			var p := O+Vector3(s*11,0,z)
			_quay(m,p,p+edge*8,Vector3.BACK,false)
			_quay(m,p+Vector3.FORWARD*10,p+edge*8+Vector3.FORWARD*10,Vector3.FORWARD,false)
		var lip := O+Vector3(s*11,0,7)
		for t in [-1,1]:
			var outward: Vector3 = Vector3.BACK*t
			var start := lip+outward*4
			_quay(m,start,start+edge*47,outward,true)
			_parapet(m,road,start+edge*1.6-outward*.18,start+edge*46.85-outward*.18)
			var u := O+Vector3(0,0,-86+3.5*t)
			_quay(m,u,u+edge*58,outward,false)
			_parapet(m,road,u-outward*.197,u+edge*57.8-outward*.197)
		var west := O+Vector3(58*s,0,0)
		var east := O+Vector3(66*s,0,0)
		_quay(m,west+Vector3.BACK*11,west+Vector3.FORWARD*109,-edge,true)
		_quay(m,east+Vector3.BACK*11,east+Vector3.FORWARD*109,edge,true)
		for pair in [[2.73,-81.81],[-90.23,-100.74]]:
			_parapet(m,road,west+Vector3.BACK*pair[0]+edge*.186,west+Vector3.BACK*pair[1]+edge*.186)
		var corner := O+Vector3(s*13,Road.RISE,-96)
		_quay(m,corner,corner+Vector3.FORWARD*20,edge,true)
		var support := corner+Vector3.FORWARD*2.612
		for j in 3:
			var foot := support+Vector3.FORWARD*j*6.170
			m.prism(foot-U*12.6,foot-U*.21,.674,.706,1)
			m.prism(foot-U*5.1,foot+Vector3.FORWARD*2.88-U*.21,.284,.301,1)
			m.prism(foot-U*6.17,foot-U*5.931,.76,.743,3)
		_quay(m,O+Vector3(3.63*s,Road.RISE,-96),corner,Vector3.BACK,false)
		_quay(m,O+Vector3(s*3.63,0,-50),O+Vector3(s*11,0,-50),Vector3.FORWARD,false)
		# 长路转角处给堤上信号灯留量，中央的横向过道保持三米以上。
		for z in [-6,-24,-51,-73,-95]:
			var v := O+Vector3(64.978*s,0,z)
			m.prism(v,v+U*3.63,.18,.17,1)
			m.prism(v+U*3.48,v+U*3.48-edge*.719,.154,.162,1)
			m.prism(v+U*2.43,v+U*3.48-edge*.59,.083,.087,1)
			m.prism(v+U*1.8,v+U*1.923,.218,.221,4)
			road.add_obstacle(v+U*1.82,Vector3(.217,3.64,.226),0,"岸灯")
			lips.append(v+U*3.411-edge*.696)
	_quay(m,O+Vector3(-11,0,12),O+Vector3(11,0,12),Vector3.BACK,true)
	_parapet(m,road,O+Vector3(-10.79,0,11.76),O+Vector3(10.79,0,11.76))
	_quay(m,O+Vector3(-5,Road.RISE,-124),O+Vector3(5,Road.RISE,-124),Vector3.FORWARD,false)
	# 湿石两侧的窄渠把渡槽余水引至外潭，路中心留石板。
	for offset in [-9.337,-8.51]:
		var p := O+Vector3(offset,.019,-13.07)
		m.prism(p,p+Vector3.FORWARD*14.79,.107,.044,0)
		for j in 47:
			var v := p+Vector3.FORWARD*(.33+j*.299)
			m.prism(v,v+Vector3.RIGHT*.372,.053,.043,3)

func _vault(m: Batch,ground) -> void:
	for id in Road.PORTS:
		var ring: Dictionary = ground.gallery.sections[id][0]
		var c: Vector3 = ring.c
		var u: Vector3 = ring.x.normalized()
		var n: Vector3 = Road.PORTS[id][1]
		var shape := PackedVector3Array()
		for knot in Road.ARCH:
			shape.append(c+u*knot.x+U*knot.y)
		for j in range(1,5):
			var p := shape[j]
			var q := shape[j+1]
			m.quad(p,q,Vector3(q.x,O.y+25.54,q.z),Vector3(p.x,O.y+25.54,p.z),0,.7,3.435)
		for j in 6:
			var a := shape[j]
			var b := shape[j+1]
			for side in [-1,1]:
				var dx: Vector3 = n*.674*side
				m.prism(a+dx,b+dx,.455,.398,1)
				m.prism(a+dx.lerp(Vector3.ZERO,.51),b+dx.lerp(Vector3.ZERO,.51),.19,.216,3)
				m.rope(a+dx,b+dx,.079,4,9)
			if j>0 and j<5:
				# 每块拱券沿法向朝岩体退，不把装饰垂进步道。
				for h in 7:
					var one := a.lerp(b,h/7.0)
					var two := a.lerp(b,(h+.95)/7.0)
					m.prism(one,two,1.86,.41,12 if h%4==2 else 0)
		for side in [-1,1]:
			var p: Vector3 = c+u*side*5.93
			m.prism(p-U*5.23,p+U*.529,.786,1.286,0)
			m.prism(p+U*2.95,p+U*3.161,.827,1.11,4)
			m.prism(p+U*6.972,p-u*side*1.76+U*6.928,.186,.163,1)
			lips.append(p-u*side*1.731+U*6.886)
			ground.rail_rows.append([p+U*3.47,Vector3(.791,7.03,1.767),atan2(n.x,n.z)])
		arches += 1
		m.quad(shape[0]-U*.035,shape[6]-U*.035,shape[6]-U*13.1,shape[0]-U*13.1,0,.618,3.54)

func _chute(g: Batch,water: Batch,points: PackedVector3Array) -> void:
	var last := Vector3.ZERO
	for j in points.size()-1:
		var a := O+points[j]
		var b := O+points[j+1]
		var t := b-a
		var right := t.cross(U)
		if right.length()<.74:
			water.quad(a-last*.687,a+last*.687,b+last*.618,b-last*.618,2,1.0,1.29)
			continue
		right = right.normalized()
		if j>0 and not last.is_zero_approx():
			water.top(a-last*.67,a+last*.67,a+right*.67,a-right*.67,0)
		water.top(a-right*.669,b-right*.669,b+right*.669,a+right*.669,0,1.0,1.61)
		g.prism(a-U*.32,b-U*.32,1.679,.163,2)
		for side in [-1,1]:
			var d: Vector3 = right*side*.738
			g.prism(a+d,b+d,.153,.792,1)
			g.prism(a+d+U*.37,b+d+U*.37,.184,.087,4)
		var n := ceili(a.distance_to(b)/4.49)
		if j==points.size()-2:
			# 末跨从岩厅挑柱与渡槽现有立柱两端支承，中央让出磨坊出入口。
			n = 1
		for k in n:
			var middle := a.lerp(b,float(k)/n)-U*.466
			g.prism(middle-right*1.327,middle+right*1.327,.273,.181,1)
			for side in [-1,1]:
				var foot: Vector3 = middle+right*side*.96
				g.prism(Vector3(foot.x,O.y-5.23,foot.z),foot,.298,.293,1)
				g.prism(foot-U*2.67,foot+t.normalized()*1.73,.14,.146,2)
		last = right

func _cascade(w,g: Batch) -> void:
	var water := Batch.new(O)
	# 后岩滴水，经两级旁轮落入入口高槽。通轴在水面以下仍有岩榫落脚。
	for row in [[Vector3(-34,11.81,-75),2.32],[Vector3(-19,6.55,-58),1.771]]:
		var axis: Vector3 = O+row[0]
		var scale := float(row[1])
		var wheel: MeshInstance3D = w._put("paddle",axis,0.0,false)
		wheel.scale = Vector3.ONE*scale
		chain.append(wheel)
		for side in [-1,1]:
			var top: Vector3 = axis+Vector3.BACK*side*scale*.989
			var bottom := Vector3(top.x,O.y-5.18,top.z)
			g.prism(bottom,top,.811,.812,1)
			g.prism(bottom+Vector3.RIGHT*3.55,top,.471,.42,1)
			g.prism(bottom+Vector3.LEFT*3.55,top,.471,.42,1)
			g.prism(top-U*1.91,top-U*1.52,.97,.99,4)
			g.rope(axis,top+Vector3.BACK*side*.71,.261,3,14)
	_chute(g,water,PackedVector3Array([Vector3(-51,21.9,-78),Vector3(-39.41,19.07,-75),Vector3(-39.41,12.16,-75),
		Vector3(-39.41,11.72,-72),Vector3(-23.11,11.53,-61),Vector3(-23.11,11.51,-58),Vector3(-23.11,6.96,-58),
		Vector3(-23.11,6.92,-54),Vector3(-8.91,6.71,-53),Vector3(-8.91,6.57,-27.58)]))
	for z in [-48.0,-44.31,-33.77]:
		var deck := O+Vector3(-8.91,6.57+.14*(-z-27.58)/25.42,z)
		g.prism(deck+Vector3(-1.26,-.471,0),deck+Vector3(1.26,-.471,0),.286,.176,1)
		for s in [-1,1]:
			var pad := deck+Vector3(.96*s,-.47,0)
			var low := Vector3(pad.x,O.y,pad.z)
			g.prism(low,pad,.268,.272,1)
			w.road.add_obstacle(low.lerp(pad,.5),Vector3(.268,pad.y-O.y,.272),0,"上游槽脚")
	outfalls = water.finish(w.art.water,"43_双轮落水与挑渠")
	outfalls.visibility_range_end = 258
	w.host.add_child(outfalls)

func make_footing(host: Node3D,road: Road,art,ground) -> void:
	var m := Batch.new(O)
	_bank(m,road)
	var first: int = ground.rail_rows.size()
	_vault(m,ground)
	for j in range(first,ground.rail_rows.size()):
		var row: Array = ground.rail_rows[j]
		road.add_obstacle(row[0],row[1],row[2],"入厅拱脚")
	# 岩床在外潭之下闭合。沿外缘朝上翻卷，封住两岸与水面间的缝隙。
	var middle := O+Vector3(0,-6.67,-57)
	for j in 64:
		var a := TAU*j/64.0
		var b := TAU*(j+1)/64.0
		var l := Vector3(98*cos(a),1.44*sin(3*a),110*sin(a))
		var r := Vector3(98*cos(b),1.44*sin(3*b),110*sin(b))
		m.top(middle+l*.31,middle+l,middle+r,middle+r*.31,12,.59,3.622)
		m.top(middle,middle+l*.31,middle+r*.31,middle,0,.54,4.11)
	var quay := m.finish(art.surface,"43_分层岸基与券口")
	quay.visibility_range_end = 329
	host.add_child(quay)

func make_detail(w) -> void:
	var g := Batch.new(O)
	for tip in lips:
		w._put("lantern",tip,0.0,false)
		w._lamp(tip-U*.61,5.56,1.37)
	_cascade(w,g)
	var brace := g.finish(w.art.surface,"43_斜撑与双轮承台")
	brace.visibility_range_end = 297
	w.host.add_child(brace)

func sync(state: Dictionary) -> void:
	chain[0].rotation.z = float(state.phase[0])*.5
	chain[1].rotation.z = float(state.phase[1])*.75
