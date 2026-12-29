extends RefCounted

const M=preload("32_mesh.gd")
const B=preload("32_boatwright.gd")
var lifts := []
var fixtures := []
var lamps := []
var wheel: Node3D
var detail: Node3D

func build(site: Node3D,mat: Material,nav) -> void:
	var stand=M.new()
	var crown=M.new()
	var lace=M.new()
	var copper=M.new()
	# 库脊斜对归灯，船骨向北偏西；两道悬弧由岩肩受力。
	var pose:=Transform3D(Basis(Vector3.UP,.78),Vector3(0,12.5,-46.))
	crown.pose=pose
	lace.pose=pose
	var profile:=[Vector2(0.,-.64),Vector2(.42,-.38),Vector2(.76,.39),Vector2(.951,1.66),Vector2(1.,2.95),Vector2(.96,3.57)]
	for side in [-1.,1.]:
		var prev:=PackedVector3Array()
		var rim:=PackedVector3Array()
		for i in 33:
			var t:=i/16.-1.
			var w:=4.72*pow(maxf(0.,1.-absf(t)*absf(t)),.63)+.17
			var h:=3.26*pow(absf(t),3.)
			var row:=PackedVector3Array()
			for u: Vector2 in profile:
				row.append(Vector3(u.x*w*side,h+u.y,t*14.82))
			if i>0:
				for j in range(5):
					var col: Color=[M.DARK,M.RED.darkened(.26),M.RED,M.CARMINE,M.DARK][j]
					if j<2 or i in [1,2,3,4,5,27,28,29,30,31,32] or j==4:
						crown.quad(prev[j],row[j],row[j+1],prev[j+1],col,M.LACQUER,Vector2(i*.92,j*.8))
					if j in [1,3,4]:
						lace.pipe(prev[j],row[j],.049,M.CU,M.BRASS,6,-1.,false)
			if i%2==0:
				crown.cord(row,.155,M.TUNG,M.WOOD,8)
				var foot: Vector3=row[3]
				lace.pipe(foot,foot+Vector3.RIGHT*.253*side,.141,M.GILT,M.BRASS,9,.103)
				if i%4==0:
					var anchor:=row[5]+Vector3.UP*.24
					var roof:=Vector3(anchor.x*1.97,13.2,anchor.z)
					crown.line_sag(anchor,roof,.43,.084,M.TUNG,M.ROPE,8)
					lace.hoop(anchor,Vector3.RIGHT,.29,.071,M.GILT,M.BRASS,12)
					if i in [4,12,20,28]:
						var lamp:=foot+Vector3(side*.24,-2.7,0)
						crown.pipe(lamp,foot,.032,M.GILT,M.BRASS,5)
						crown.lathe(lamp,[[0.,.15],[.28,.42],[.84,.45],[1.13,.12]],M.HONEY,M.LAMP)
						lace.hoop(lamp+Vector3.UP*.27,Vector3.UP,.43,.034,M.CU,M.BRASS,14)
						lamps.append([pose*lamp,M.HONEY,9.8])
			prev=row
			rim.append(row[5]+Vector3.UP*.12)
		crown.cord(rim,.205,M.RED,M.LACQUER,8)
	for z in [-14.82,-11.12,-7.41,-3.70,0.,3.70,7.41,11.12,14.82]:
		crown.beam(Vector3(-10.52,13.2,z),Vector3(10.52,13.2,z),.31,.39,M.OAK)
	for x in [-9.52,0.,9.52]:
		crown.beam(Vector3(x,13.59,-15.6),Vector3(x,13.59,15.6),.44,.54,M.DARK)
		for z in [-14.1,0.,14.1]:
			var a:=Vector3(x,13.65,z)
			crown.pipe(a,a+Vector3.UP*26.,.119,M.DARK,M.ROPE,7)
	# 入坞先看见的同心轮：双层轮辐与铜叶都在实际轴上旋转。
	wheel=Node3D.new()
	wheel.name="32_天衡绞轮"
	site.add_child(wheel)
	wheel.position=Vector3(0,20.8,-67.2)
	var rotor=M.new()
	for r in [1.6,5.62,6.19,7.14]:
		rotor.hoop(Vector3.ZERO,Vector3.BACK,r,.156 if r>6 else .092,M.CU if r<7 else M.RED,M.BRASS if r<7 else M.LACQUER,52)
	rotor.pipe(Vector3.FORWARD*.61,Vector3.BACK*.65,.92,M.RED,M.LACQUER,16)
	for i in 24:
		var a:=TAU*i/24.
		var d:=Vector3(cos(a),sin(a),0)
		var t:=Vector3(-sin(a),cos(a),0)
		rotor.beam(d*.73,d*7.08,.158,.174,M.TUNG,M.WOOD,.09,Vector3.BACK)
		rotor.tri(d*1.6,d*5.7+t*.69,d*4.95-t*.04,M.HONEY if i%3==1 else M.RED,M.LAMP if i%3==1 else M.LACQUER)
		rotor.pipe(d*6.1,d*6.1+Vector3.BACK*.274,.151,M.HONEY,M.LAMP,9)
	rotor.place(wheel,"铜叶",mat,false)
	for s in [-1.,1.]:
		var foot:=Vector3(s*8.5,20.8,-69.)
		stand.beam(foot-Vector3.RIGHT*8.5*s,foot,.85,.86,M.OAK)
		stand.beam(foot,Vector3(s*54.,29.,-69.),.95,1.19,M.DARK)
		stand.beam(foot+Vector3.RIGHT*9.*s,Vector3(s*52.,14.,-69.),.55,.94,M.OAK)
		stand.pipe(foot,foot+Vector3.UP*29.,.132,M.OAK,M.ROPE)
	stand.pipe(Vector3(0,20.8,-69.),Vector3(0,20.8,-67.),.59,M.CU,M.BRASS)
	# 让焦点移向高处仍能辨识坞壁开槽的承重榫与矩形斜撑。
	for s in [-1.,1.]:
		for bay in 5:
			var z: float=-37.-bay*23.5
			var h: float=6.35+cos(bay*.96+s)*1.33
			var back:=Vector3(s*54.,h,z)
			var mouth:=Vector3(s*43.5,h,z)
			for k in [-7.,7.]:
				var p: Vector3=back+Vector3.BACK*k
				var q: Vector3=mouth+Vector3.BACK*k
				stand.beam(p+Vector3.UP*17.,p-Vector3.UP*h,.76,.76,M.DARK)
				stand.beam(p+Vector3.DOWN*4.17,q,.54,.82,M.OAK)
				stand.beam(p,q,.69,.69,M.RED,M.LACQUER)
				stand.pipe(q,q+Vector3.UP*19.,.119,M.OAK,M.ROPE)
				nav.box(Vector3(p.x,h*.5,p.z),Vector3(.84,h,.84))
				for y in [.36,6.26,11.1]:
					copper.hoop(p+Vector3.UP*y,Vector3.UP,.49,.046,M.CU,M.BRASS,8)
			for floor in 3:
				var p:=mouth+Vector3.UP*5.2*floor
				var q:=back+Vector3.UP*5.2*floor
				stand.beam(p-Vector3.BACK*7.7,p+Vector3.BACK*7.7,.48,.5,M.RED,M.LACQUER)
				for j in range(-3,4):
					stand.beam(p+Vector3.BACK*j*2.18,q+Vector3.BACK*j*2.18,.35,.42,M.TUNG)
				var socket:=p.lerp(q,.47)+Vector3.UP*.72
				if s<0 and bay==0:
					lifts.append(socket)
				elif ((floor+bay+(1 if s>0 else 0))%3)==0:
					var saved=B.shell((floor+bay)%3,(bay+1)%3,false,true,1)
					var hull: MeshInstance3D=saved.place(site,"岩龛舟_%d_%d_%d"%[s,bay,floor],mat,false)
					hull.position=socket
					fixtures.append(hull)
				else:
					for j in 5:
						var offset:=Vector3(s*(j-2)*.59,0,-3.19+sin(j*1.41))
						stand.pipe(socket+offset,socket+offset+Vector3.BACK*(6.1+sin(j*2.37)),.27,M.OAK.lightened(.028*j),M.WOOD,7)
				if floor==0:
					var lit: Vector3=p-Vector3.RIGHT*s*.33+Vector3.DOWN*1.06
					stand.pipe(p,lit,.043,M.CU,M.BRASS)
					stand.lathe(lit,[[0.,.16],[.13,.26],[.64,.32],[.96,.14]],M.HONEY,M.LAMP,9)
					lamps.append([lit,M.HONEY,10.5])
	stand.place(site,"岩龛托架",mat)
	crown.place(site,"悬舟脊",mat)
	detail=Node3D.new()
	detail.name="32_铜铆与束缆"
	site.add_child(detail)
	lace.place(detail,"铆纹",mat,false)
	copper.place(detail,"抱柱",mat,false)
