extends RefCounted
## 北庭山腹。主室是椭圆塌陷厅，支路沿片麻岩水蚀缝过渡，地下投影范围内保留实体。
const Paths=preload("40_paths.gd")
const Build=preload("40_mesh.gd")
const WHEEL:=Vector3(0.,14.31,-101.)
const MID:=Vector3(0.,0.,-23.5)
const N:=82
var works
var ground
var cavern:Node3D
var carving:Node3D
var wheel:Node3D
var waterfall:ShaderMaterial
var rng:=RandomNumberGenerator.new()
var wall_segments:=[]
var route_nodes:=[]
var ribbons:=[]
var moving:=0.
var rotation_angle:=0.
var drift:=0.
var triangles:=0
var portal_covers:={}
var fast:=false
var strata:=[]
var sight:=[]
var pages:={}
var at_page:=Vector2i(-1,-1)
var visible_pages:=0
var low_detail:=false

func build(parent:Node3D,pool,deck) -> void:
	works=pool
	ground=deck
	rng.seed=4061381
	cavern=Node3D.new()
	cavern.name="40_千绢厅与支谷"
	parent.add_child(cavern)
	carving=Node3D.new()
	carving.name="40_沿道可拆"
	cavern.add_child(carving)
	waterfall=works.variation("foam","直落水")
	waterfall.set_shader_parameter("motion",7)
	for segment:Dictionary in ground.trails:
		for i in range(1,segment.p.size()):
			var a:Vector3=segment.p[i-1]
			if a.length_squared()<230.*230.:route_nodes.append([a,segment.p[i]])
	_chamber()
	_bank()
	_great_wheel()
	_hills()
	_edges()

func _pick(key:String) -> ShaderMaterial:
	if key=="fall":return waterfall
	return works.material(key)

func _section(geo,title:String,reach:float,ornament:=false,shadow:=false) -> MeshInstance3D:
	triangles+=geo.face_count
	var m:MeshInstance3D=geo.emit(carving if ornament else cavern,title,reach,7.)
	if m!=null and not shadow:m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m

func _portal(p:Vector3,d:float) -> bool:
	for pair:Array in route_nodes:
		var a:Vector3=pair[0]
		var b:Vector3=pair[1]
		var closest:=Geometry3D.get_closest_point_to_segment(p,a,b)
		if Vector2(closest.x-p.x,closest.z-p.z).length_squared()<d*d:return true
	return false

func _outcrop(g,c:Vector3,r:float,h:float,mat:String,n:=7,lean:=Vector3.ZERO) -> void:
	# 不等侧岩柱，层间风化按同一条裂理偏移。
	var sides:=PackedVector3Array()
	var spin:=rng.randf_range(-PI,PI)
	for j in n:
		var a:=TAU*j/n+spin
		sides.append(Vector3(cos(a),0.,sin(a))*r*rng.randf_range(.72,1.17))
	var rows:Array=[]
	for k in 4:
		var row:=PackedVector3Array()
		for j in n:
			var y:float=[0.,.26,.78,1.][k]
			y+=rng.randf_range(-.04,.047) if k!=0 else 0.
			var scale_m:float=[1.,.946,.78,.41][k]
			row.append(c+Vector3.UP*y*h+sides[j]*scale_m+lean*y)
		rows.append(row)
	for k in 3:
		for j in n:
			var next:=(j+1)%n
			var a:Vector3=rows[k][j]
			var b:Vector3=rows[k][next]
			var d:Vector3=rows[k+1][j]
			var e:Vector3=rows[k+1][next]
			var out:Vector3=sides[j]+sides[next]
			var scale_uv:=minf(7.84,maxf(.88,r*.71))
			var shade:=rng.randf_range(.71,1.)
			var tint:=Color(shade,shade,shade,1.)
			g.tri(a,b,d,mat,out,scale_uv,tint)
			g.tri(b,d,e,mat,out,scale_uv,tint.darkened(.042))
			if k==2:g.tri(d,e,c+Vector3.UP*h*1.012+lean,"moss" if h<1.7 else mat,Vector3.UP,scale_uv)

func _chamber() -> void:
	var g:=Build.new(_pick,MID)
	var rows:=[]
	for i in N:
		var a:=TAU*float(i)/N
		var s:=1.+.089*sin(3.*a+.1)+.081*cos(7.*a-.41)+.041*sin(14.*a)
		var d:=Vector3(cos(a)*115.,0.,sin(a)*(81. if sin(a)>0. else 133.))*s
		var lip:=57.+12.*cos(a*5.)+6.*sin(a*3.)
		var wall:=PackedVector3Array([
			MID+d*.79+Vector3.DOWN*16.4,
			MID+d*rng.randf_range(.91,1.02)+Vector3.UP*rng.randf_range(-2.,3.),
			MID+d*rng.randf_range(.89,1.017)+Vector3.UP*rng.randf_range(18.,24.),
			MID+d*1.046+Vector3.UP*lip*.764,
			MID+d*.89+Vector3.UP*lip,
			MID+d*.43+Vector3.UP*(lip*.42+47.),
			MID+d*.128+Vector3.UP*(83.+cos(a*4.)*3.)
		])
		rows.append(wall)
	for i in N:
		var row:PackedVector3Array=rows[i]
		var next:PackedVector3Array=rows[(i+1)%N]
		var center:=row[1].lerp(next[1],.5)
		var clear:=_portal(center,21.) or _portal(row[1],16.)
		var inward:=(MID-center).normalized()
		for k in range(6):
			if k<2 and clear:continue
			var mat:String=["basalt","rock","basalt","rock","rock","basalt"][k]
			var normal:=inward-Vector3.UP*float(k)*.24
			var u:=Color.WHITE.darkened(.148+.102*sin(9.1*i+k))
			g.tri(row[k],next[k],row[k+1],mat,normal,6.6,u)
			g.tri(next[k],row[k+1],next[k+1],mat,normal,6.1,u.lightened(.079))
			if k<3:ground.flank(next[k],row[k],row[k+1],next[k+1])
			if k==2 or k==4:
				var a:=row[k]+inward*2.3-Vector3.UP*.84
				var b:=next[k]+inward*2.3-Vector3.UP*.84
				g.quad(row[k],next[k],b,a,"limestone",Vector3.DOWN,4.6,u)
		g.tri(row[6],next[6],MID+Vector3.UP*89.,"rock",Vector3.DOWN,8.4)
		g.tri(row[0],next[0],MID+Vector3.DOWN*17.6,"basalt",Vector3.UP,9.1)
		if not clear and i%2==0:
			var p:=row[1]+inward*rng.randf_range(4.,11.)
			p.y=-14.
			_outcrop(g,p,rng.randf_range(4.9,10.),rng.randf_range(25.,55.),"rock" if i%4==0 else "basalt",7,inward*4.11)
		if i%4==1:
			var p:=row[5]
			g.spindle(p,p+Vector3.DOWN*rng.randf_range(7.,22.),rng.randf_range(1.4,4.8),.125,"limestone",6)
	_section(g,"地海岩穹",0.)
	ground.close_flanks("厅壁")

func _retaining(g,a:Vector3,b:Vector3,outward:Vector3,rail:bool,plants:=true) -> void:
	var mid:=(a+b)*.5
	var t:=(b-a).normalized()
	var len_m:=a.distance_to(b)
	var count:=maxi(1,ceili(len_m/2.62))
	var low:=Vector3.DOWN*15.4
	g.quad(a,b,b+low+outward*1.7,a+low+outward*1.7,"oldstone",outward,3.17)
	g.beam(a-Vector3.UP*.147,b-Vector3.UP*.147,.35,.284,"ridge")
	if rail:
		ground.obstacle(mid+Vector3.UP*.491,Vector3(absf(t.x)*len_m+.147,.982,absf(t.z)*len_m+.147),0.,"石岸")
	for i in count:
		var p:=a.lerp(b,float(i)/count)
		var q:=a.lerp(b,float(i+1)/count)
		g.beam(p,p+low+outward*1.64,.414,.435,"bed")
		if rail:
			g.spindle(p,p+Vector3.UP*.98,.128,.115,"ridge",7)
			g.spindle(p+Vector3.UP*.984,p+Vector3.UP*1.085,.143,.036,"jade",7)
			g.beam(p+Vector3.UP*.823,q+Vector3.UP*.823,.126,.136,"walnut")
			g.beam(p+Vector3.UP*.356,q+Vector3.UP*.356,.092,.096,"lacquer")
		if plants and i%4==1:
			var dock:=p.lerp(q,.71)-outward*.263
			works.place(carving,"fern",dock,rng.randf_range(-PI,PI),37.)
		if plants and i%3==0:
			var stone:=p+outward*2.28-Vector3.UP*9.91
			_outcrop(g,stone,2.14,rng.randf_range(7.5,12.),"rock",6,outward*.596)

func _bank() -> void:
	var g:=Build.new(_pick,MID)
	# 坪、北街、侧岸的收口位置与可走三角形逐一对应。
	for pair in [[-34.,-32.04],[-22.97,34.]]:
		_retaining(g,Vector3(pair[0],0.,11.98),Vector3(pair[1],0.,11.98),Vector3.BACK,true)
	for pair in [[-34.,23.61],[31.39,34.]]:
		_retaining(g,Vector3(pair[0],0.,-64.98),Vector3(pair[1],0.,-64.98),Vector3.FORWARD,true)
	for sign_x:float in [-1.,1.]:
		var x:=sign_x*33.97
		var signv:=Vector3.RIGHT*sign_x
		for span in [[-64.98,-63.33],[-54.67,-46.32],[-31.57,-28.12],[-21.94,-19.13],[1.16,11.98]]:
			if sign_x>0. and span[0]==-64.98:continue
			_retaining(g,Vector3(x,0.,span[0]),Vector3(x,0.,span[1]),signv,true)
		if sign_x>0.:
			_retaining(g,Vector3(x,0.,-64.98),Vector3(x,0.,-54.62),signv,true)
		_retaining(g,Vector3(66.*sign_x,0.,-26.54),Vector3(66.*sign_x,0.,-11.03),signv,true)
		_retaining(g,Vector3(x,0.,-11.),Vector3(65.91*sign_x,0.,-11.),Vector3.BACK,true)
		_retaining(g,Vector3(x,0.,-19.),Vector3(58.88*sign_x,0.,-19.),Vector3.FORWARD,true)
		# 台基外侧留出水蚀纹路，压住独立外铺和沟口。
		for row in Paths.ROOMS:
			if row[0]*sign_x<=0.:continue
			var d:Vector3=Vector3.RIGHT*row[2]
			var base:=Vector3(row[0],0.,row[1])
			var back:=base+d*float(row[6])
			var half:Vector3=Vector3.BACK*row[3]*.5
			_retaining(g,back-half,back+half,d,false,false)
			_retaining(g,base-half,back-half,Vector3.FORWARD,false,false)
			_retaining(g,base+half,back+half,Vector3.BACK,false,false)
		for k in range(4):
			var p:=Vector3((46.+3.82*k)*sign_x,-9.72,1.34+k*3.62)
			_outcrop(g,p,4.38+k*.39,12.11+k*2.54,"basalt" if k%2 else "rock",7,signv*1.63)
		for k in range(7):
			var p:=Vector3((43.+k*3.42)*sign_x,-13.,-39.-k*1.46)
			_outcrop(g,p,3.31,15.5+4.83*sin(1.12*k),"rock")
	_section(g,"水蚀岸台",224.,false,true)

func _radial(r:float,a:float,z:float) -> Vector3:
	return Vector3(r*cos(a),r*sin(a),z)

func _great_wheel() -> void:
	wheel=Node3D.new()
	wheel.name="40_天轮引瀑"
	wheel.position=WHEEL
	cavern.add_child(wheel)
	var moving_geo:=Build.new(_pick)
	var g:=Build.new(_pick,WHEEL)
	for z:float in [-1.947,1.947]:
		for i in 48:
			var a:=TAU*i/48.
			var b:=TAU*(i+1)/48.
			for r:float in [17.91,15.66,4.288]:
				moving_geo.beam(_radial(r,a,z),_radial(r,b,z),.57,.61,"lacquer" if r>17. else "teak")
			moving_geo.beam(_radial(15.77,a,z),_radial(17.936,b,z),.251,.283,"walnut")
			if i%3==0:
				moving_geo.beam(_radial(1.06,a,z),_radial(17.95,a,z),.624,.585,"teak")
				moving_geo.beam(_radial(4.08,a,z),_radial(15.67,a+PI*.124,z),.264,.234,"walnut")
				var hub:=_radial(15.66,a,z)
				var offset:=Vector3.BACK*signf(z)
				moving_geo.spindle(hub+offset*.196,hub+offset*.48,.457,.387,"copper",8)
				moving_geo.spindle(hub+offset*.471,hub+offset*.59,.24,.224,"amber",8)
			if z>0.:
				moving_geo.beam(_radial(18.314,a,-2.27),_radial(18.314,a,2.27),1.387,.194,"board",Color.WHITE,a+PI*.5)
				moving_geo.beam(_radial(18.83,a+.026,-2.33),_radial(18.83,a+.026,2.33),.38,.332,"brass",Color.WHITE,a)
				moving_geo.beam(_radial(16.89,a,-2.23),_radial(16.89,a,2.23),.275,.256,"walnut")
		moving_geo.spindle(Vector3(0.,0.,z-.46),Vector3(0.,0.,z+.46),2.13,2.13,"lacquer",24)
	moving_geo.spindle(Vector3(0.,0.,-3.923),Vector3(0.,0.,4.639),1.31,1.31,"brass",24)
	triangles+=moving_geo.face_count
	moving_geo.emit(wheel,"四十八叶",385.,15.)
	for z:float in [-4.228,3.776]:
		var center:=WHEEL+Vector3.BACK*z
		for side:float in [-1.,1.]:
			var foot:=center+Vector3(9.71*side,-24.72,0.)
			g.beam(foot,center+Vector3(0.,1.31,0.),1.346,1.32,"walnut")
			g.beam(center+Vector3(5.66*side,-12.18,0.),center+Vector3(0.,-8.,.034),.567,.628,"lacquer")
			g.spindle(foot-Vector3.UP*3.,foot+Vector3.UP*8.21,3.097,2.17,"oldstone",8)
		g.beam(center+Vector3(-5.39,-8.31,0.),center+Vector3(5.39,-8.31,0.),.778,.614,"teak")
		g.spindle(center-Vector3.BACK*.48,center+Vector3.BACK*.48,1.63,1.61,"jade",16)
	# 上游水由西侧悬渠落在轮缘。水面和旁瀑分层铺开，背面为裂岩。
	for k in 11:
		var x:float=-18.47+.286*k
		var z:float=-103.317+.481*k
		var top:=Vector3(x,45.1+sin(k)*.112,z)
		var low:=Vector3(x-.79,-4.01,z+.218)
		for i in 7:
			var a:=top.lerp(low,i/7.)+Vector3.LEFT*(.184*sin(i*1.13+k))
			var b:=top.lerp(low,(i+1.)/7.)+Vector3.LEFT*(.184*sin((i+1)*1.13+k))
			g.quad(a,a+Vector3(.294,0.,.423),b+Vector3(.294,0.,.423),b,"fall",Vector3.RIGHT,2.9)
	var sluice:=Vector3(-17.97,44.86,-101.65)
	g.beam(sluice+Vector3.LEFT*57.,sluice,5.19,1.668,"oldstone")
	for s:float in [-1.,1.]:
		var a:=sluice+Vector3(0.,1.22,s*2.468)
		g.beam(a+Vector3.LEFT*59.,a,.612,1.702,"ridge")
		g.beam(a+Vector3.LEFT*59.+Vector3.UP*.915,a+Vector3.UP*.915,.724,.196,"brass")
	for x:float in [-34.8,-47.31,-58.09,-69.184]:
		var foot:=Vector3(x,-12.,sluice.z)
		g.spindle(foot,Vector3(x,44.71,sluice.z),3.623,1.817,"oldstone",8)
		for s:float in [-1.,1.]:
			g.beam(Vector3(x,37.14,sluice.z),Vector3(x+6.52*s,44.267,sluice.z),1.58,1.35,"oldstone")
	for i in 23:
		var a:float=i*TAU/23.
		var b:float=(i+1)*TAU/23.
		var center:=Vector3(0.,-3.81,-100.)
		var p:=center+Vector3(37.57*cos(a),0.,27.28*sin(a))
		var q:=center+Vector3(37.57*cos(b),0.,27.28*sin(b))
		g.tri(center,p,q,"water",Vector3.UP,3.1)
		g.quad(p,q,q+Vector3.DOWN*15.,p+Vector3.DOWN*15.,"basalt",Vector3.UP,6.4)
		if i%2==0 and not _portal(p,10.):_outcrop(g,p+Vector3.DOWN*11.77,4.14,14.748,"rock",6)
	# 织造架悬在远岸，布幅是有褶、有厚边的连续网格，不占用交互伞帘编号。
	for row in 2:
		var x0:=39.41+row*12.
		var z0:=-99.32-row*8.3
		var top:=34.21+row*6.46
		var pole:=Vector3(x0,top,z0)
		g.beam(pole+Vector3.LEFT*6.3,pole+Vector3.RIGHT*6.3,.512,.66,"teak")
		for s:float in [-1.,1.]:
			g.spindle(Vector3(x0+s*5.54,-7.,z0),pole+Vector3.RIGHT*s*5.54,.556,.422,"lacquer",8)
		for i in 5:
			var p0:=pole+Vector3.LEFT*5.18+Vector3.RIGHT*i*2.173
			var mat:String=["indigo","batik","plum","canvas","emerald"][(i+row*2)%5]
			var len_m:=19.+8.54*absf(cos(i*2.1+row))
			for j in 11:
				var y0:=j/11.
				var y1:=(j+1.)/11.
				for u in 6:
					var a:=p0+Vector3(.287*u,-y0*len_m,.156*sin(2.*u)+sin(7.11*y0+i)*y0)
					var d:=p0+Vector3(.287*u,-y1*len_m,.156*sin(2.*u)+sin(7.11*y1+i)*y1)
					var span:=Vector3(.287,0.,.156*(sin(2.*(u+1))-sin(2.*u)))
					g.quad(a,a+span,d+span,d,mat,Vector3.BACK,2.11)
					if u==0:g.beam(a,d,.045,.046,"goldthread")
	_section(g,"天瀑染架与轮座",391.)

func _crossing(s:Dictionary,i:int,t:float) -> bool:
	# 只在确实有支线汇入的一侧留口，另一侧不切断沿岸。
	var key:String=s.id
	var p:Vector3=s.p[i]
	if (p-Vector3.ZERO).length()<68. and key in ["w0","s0","gallery"]:return true
	for point in [Vector3(-628,-15,-136),Vector3(-1310,-47,166),Vector3(-596,-23,1250)]:
		if p.distance_to(point)<22.2:return true
	if key in ["s1","w2"] and s.p.size()-1-i<2:return true
	return false

func _rock_face(path:Dictionary,i:int,side:float) -> PackedVector3Array:
	var p:Vector3=path.p[i]
	var edge:Vector3=path.left[i] if side<0. else path.right[i]
	var away:Vector3=(edge-p).normalized()
	if path.id in ["w2","s1"] and i>=path.p.size()-2:
		# 入口前两段逐渐收束，最后一圈与内侧深度 16 米处的拱石共用轮廓。
		var gate:="D39_40" if path.id=="w2" else "D40_45"
		var profile:Array=ground.profiles[gate][2].arch
		var low_side:bool=away.dot(Paths.GATES[gate][2])<0.
		var toe:Vector3=profile[0 if low_side else 6]
		var corner:Vector3=profile[1 if low_side else 5]
		var rise:Vector3=profile[2 if low_side else 4]
		if i==path.p.size()-1:
			return PackedVector3Array([toe+Vector3.DOWN*8.69,toe,toe.lerp(corner,.5),corner,rise,profile[3]])
		var foot:=edge+away*1.31
		return PackedVector3Array([foot+Vector3.DOWN*8.69,foot,foot+away*.56+Vector3.UP*4.61,
			foot+away*.27+Vector3.UP*8.514,p+away*4.813+Vector3.UP*11.66,p+Vector3.UP*13.82])
	var seed:float=path.theme*2.408+side*1.62
	var ridge:=sin(p.x*.037+p.z*.018+seed)*.67+.33*cos(p.x*.085-p.z*.046)
	var reach:float=12.3+4.08*ridge+5.48*sin(.0081*p.x+.005*p.z+seed)
	var rt:=absf(sin(.033*p.x-.016*p.z))
	var roof:=16.+rt*8.6+6.51*ridge
	var wide:bool=path.theme in [3,4] or reach>14.4
	var a:=edge+away*(1.7+rt*1.8)
	var b:=edge+away*(5.3+3.47*ridge)+Vector3.UP*(3.47+rt*1.66)
	if wide:
		a+=away*8.+Vector3.DOWN*5.62
		b+=away*5.3
	var c:=edge+away*maxf(2.14,reach*.82)+Vector3.UP*(roof*.81)
	var d:=edge+away*maxf(.25,reach*.31)+Vector3.UP*roof
	var e:=p+Vector3.UP*(26.9+6.*sin(p.x*.016-p.z*.0076+path.theme))
	return PackedVector3Array([a+Vector3.DOWN*9.34,a+Vector3.UP*(.37+.613*ridge),b,c,d,e])

func _hang_light(g,p:Vector3,along:Vector3,side:Vector3,theme:int) -> void:
	var h:=2.24 if theme in [0,4,5] else 1.37
	g.spindle(p,p+Vector3.UP*.41,.236,.165,"oldstone",6)
	g.spindle(p+Vector3.UP*.31,p+Vector3.UP*h,.11,.087,"walnut",6)
	var center:=p+Vector3.UP*h
	var tint:="mistgem" if theme in [1,5] else "amber"
	g.spindle(center,center+Vector3.UP*.447,.206,.239,tint,6)
	g.spindle(center+Vector3.UP*.447,center+Vector3.UP*.691,.357,.078,"ridge",6)
	if theme in [0,3,4]:
		g.beam(center-along*.452,center+along*.451,.153,.13,"teak")
		g.beam(center+side*.133,center+side*.121+Vector3.UP*.48,.063,.065,"walnut")

func _hills() -> void:
	for s:Dictionary in ground.trails:
		var path:PackedVector3Array=s.p
		var flanks:=[[],[]]
		for i in path.size():
			flanks[0].append(_rock_face(s,i,-1.))
			flanks[1].append(_rock_face(s,i,1.))
		var run:=0.
		var post_gap:=0.
		var next_site:float=82.+s.theme*7.3
		var major:=0
		var g
		var fine
		var prev_center:=Vector3.ZERO
		for i in range(1,path.size()):
			if (i-1)%10==0:
				prev_center=path[i-1]
				g=Build.new(_pick,prev_center)
				fine=Build.new(_pick,prev_center)
			var d:float=path[i-1].distance_to(path[i])
			run+=d
			post_gap+=d
			var tangent:Vector3=(path[i]-path[i-1]).normalized()
			var mid:Vector3=(path[i-1]+path[i])*.5
			var signflip:float=-1. if (int(run/137.)+int(s.theme))%2==1 else 1.
			for j in 2:
				var sign_side:float=2.*j-1.
				var a:Vector3=s.left[i-1] if j==0 else s.right[i-1]
				var b:Vector3=s.left[i] if j==0 else s.right[i]
				var outward:Vector3=((a+b)*.5-mid).normalized()
				var portal:=_crossing(s,i,sign_side) or _crossing(s,i-1,sign_side)
				var near_stop:bool=s.id in ["w2","s1"] and i>path.size()-3
				var bank1:PackedVector3Array=flanks[j][i-1]
				var bank2:PackedVector3Array=flanks[j][i]
				var natural:bool=s.theme in [0,2,5] and sin(run*.0243+s.theme)>-.32
				var plank:bool=s.theme==4 or (s.theme==1 and sin(path[i].x*.0093+path[i].z*.007)>.44)
				g.quad(a,b,b+Vector3.DOWN*8.69,a+Vector3.DOWN*8.69,"board" if plank else "oldstone",outward,3.38)
				if not near_stop and not portal:
					var curb_a:=a+outward*.151
					var curb_b:=b+outward*.151
					g.beam(curb_a,curb_b,.421,.285,"teak" if plank else "ridge")
					# 落差沿路变化，沟水与岩脊在真实高度下方延伸。
					var fall_a:=.487 if s.theme in [1,4] else 1.68+.741*sin(a.x*.02)
					var fall_b:=.487 if s.theme in [1,4] else 1.68+.741*sin(b.x*.02)
					var stream_a:=a-Vector3.UP*fall_a
					var stream_b:=b-Vector3.UP*fall_b
					var mat:="water" if (j==1 or s.theme in [1,4]) else "basalt"
					g.quad(stream_a,stream_b,stream_b+outward*15.,stream_a+outward*15.,mat,Vector3.UP,3.66)
					if not natural or plank or sign_side==signflip:
						ground.flank(curb_a,curb_b,curb_b+Vector3.UP*.96,curb_a+Vector3.UP*.96)
						var count:=maxi(1,ceili(d/6.3))
						for ri in count:
							var r0:=curb_a.lerp(curb_b,float(ri)/count)
							var r1:=curb_a.lerp(curb_b,float(ri+1)/count)
							g.spindle(r0,r0+Vector3.UP*.955,.119,.087,"walnut" if plank else "oldstone",5)
							if s.theme in [1,3,4]:
								var middle:=r0.lerp(r1,.5)+Vector3.UP*.568
								g.beam(r0+Vector3.UP*.824,middle,.056,.056,"wicker")
								g.beam(middle,r1+Vector3.UP*.824,.056,.056,"wicker")
							else:
								g.beam(r0+Vector3.UP*.88,r1+Vector3.UP*.88,.127,.126,"lacquer")
							if ri==0:
								fine.spindle(r0+Vector3.UP*.948,r0+Vector3.UP*1.047,.127,.089,"brass",6)
								fine.beam(r0+Vector3.UP*.21,r1+Vector3.UP*.21,.072,.062,"teak")
					if natural and d>4.32 and i%2==0:
						var rock:=a.lerp(b,.36)+outward*2.61+Vector3.DOWN*2.6
						_outcrop(fine,rock,1.73,rng.randf_range(2.67,4.53),"rock",5,outward*.22)
						works.place(carving,"fern",a.lerp(b,.57)+outward*.065+Vector3.UP*.134,rng.randf_range(0.,PI),44.,true)
					if d>4. and (i+j)%6==1:
						fine.beam(curb_a+outward*.05,curb_a+outward*.05+Vector3.DOWN*4.97,.383,.411,"teak" if plank else "rock")
					if post_gap>42. and signflip==sign_side:
						_hang_light(g,a.lerp(b,.73)+outward*.121,tangent,outward,s.theme)
						post_gap=0.
				if near_stop or mid.distance_to(MID)>=102. or s.id not in ["s0","w0","gallery"]:
					for k in range(5):
						if portal and not near_stop and k<3:continue
						var v0:=bank1[k]
						var v1:=bank1[k+1]
						var w0:=bank2[k]
						var w1:=bank2[k+1]
						var normal:=-outward-Vector3.UP*maxf(0.,(k-1.5)*.67)
						var material:String=["basalt","rock","rock","basalt","rock"][k]
						var shade:=Color.WHITE.darkened(.132+.121*cos(run*.147+k*.616))
						var sz:=4.18+.62*float(k)
						g.tri(v0,w0,w1,material,normal,sz,shade)
						g.tri(v0,v1,w1,material,normal,sz,shade.darkened(.07))
						ground.flank(v0,w0,w1,v1)
			if run>=next_site and not _crossing(s,i,1.) and i<path.size()-3 and mid.length()>90.:
				var side:Vector3=Paths.offset_line(path,i)
				_landmark(g,fine,path[i],side,tangent,s,major)
				next_site+=186.+rng.randf_range(-29.,69.)
				major+=1
			if i%10==0 or i==path.size()-1:
				var label:String=s.id+"_岩道"+str(i)
				ground.close_flanks(label)
				var stone:=_section(g,label,374.,false,false)
				var deco:=_section(fine,label+"_近",74.,true,false)
				var page:=Paths.address(Paths.ORIGIN+(path[i]+prev_center)*.5)
				if not pages.has(page):pages[page]=[]
				pages[page].append([stone,deco])

func _landmark(g,fine,p:Vector3,side:Vector3,tangent:Vector3,data:Dictionary,index:int) -> void:
	var left:Vector3=p-side*(data.width*.5+.31)
	var right:Vector3=p+side*(data.width*.5+.31)
	var variant:int=(index+data.theme)%5
	if variant in [0,2]:
		var h:=5.754 if variant==0 else 7.167
		for q in [left,right]:
			g.spindle(q-Vector3.UP*2.28,q+Vector3.UP*.41,.597,.483,"oldstone",8)
			g.spindle(q+Vector3.UP*.411,q+Vector3.UP*h,.237,.19,"lacquer" if variant==0 else "ridge",8)
			g.beam(q+Vector3.UP*(h-1.48),q+(p-q)*.31+Vector3.UP*(h-.19),.27,.245,"teak")
		g.beam(left-side*.638+Vector3.UP*h,right+side*.638+Vector3.UP*h,.57,.46,"teak")
		var edge:=Vector3.UP*(h+.468)
		for sign_t:float in [-1.,1.]:
			var shift:=tangent*sign_t*1.612-Vector3.UP*.507
			g.quad(left-side*.71+edge,right+side*.71+edge,right+side*.984+edge+shift,left-side*.984+edge+shift,"roof",Vector3.UP,1.91)
		for n in range(-2,3):
			var peg:=p+Vector3.UP*(h-.36)+side*n*1.281
			var low:=peg-Vector3.UP*(.387+.214*cos(n))
			g.spindle(peg,low,.177,.218,"amber" if n%2==0 else "mistgem",6)
			fine.spindle(low,low-Vector3.UP*.286,.037,.046,"vermilion",5)
	else:
		var p0:=left if variant==1 else right
		var outside:Vector3=(p0-p).normalized()
		var top:=3.78+variant*.737
		var mark:=p0+outside*.641
		g.spindle(mark+Vector3.DOWN*3.5,mark+Vector3.UP*top,.646,.38,"oldstone",7)
		g.spindle(mark+Vector3.UP*top,mark+Vector3.UP*(top+.78),.386,.328,"mistgem" if variant==1 else "amber",7)
		g.spindle(mark+Vector3.UP*(top+.78),mark+Vector3.UP*(top+1.21),.77,.08,"ridge",7)
		for j in 4:
			var a:=mark+Vector3.UP*(.57+j*.576)
			fine.spindle(a,a+Vector3.UP*.067,.653-j*.037,.638-j*.037,"copper",7)
		if variant in [3,4]:
			for offset in [-1.,1.]:
				var post:Vector3=mark+tangent*offset*2.274
				var pivot:=post+Vector3.UP*2.898
				g.spindle(post+Vector3.DOWN*1.804,pivot,.135,.115,"bamboo",6)
				g.beam(pivot,mark+Vector3.UP*3.48,.117,.117,"bamboo")
				g.quad(pivot,pivot+outside*2.88-Vector3.UP*.77,mark+outside*2.88+Vector3.UP*2.61,mark+Vector3.UP*3.48,"canvas" if variant==3 else "batik",Vector3.UP,1.61)
	sight.append({"id":data.id,"ordinal":index,"p":p,"kind":variant})

func _edges() -> void:
	# 远边连续封岩。唯一切口为西、南各十二米，按冻结多边形补齐洞口上方。
	var base_y:=Paths.MINIMUM.y-Paths.ORIGIN.y
	var top_y:=Paths.MAXIMUM.y-Paths.ORIGIN.y-.004
	for direction:Vector3 in [Vector3.LEFT,Vector3.BACK,Vector3.RIGHT,Vector3.FORWARD]:
		var gate:="D39_40" if direction==Vector3.LEFT else "D40_45" if direction==Vector3.BACK else ""
		var axis:=Vector3.BACK if absf(direction.x)>.5 else Vector3.RIGHT
		var edge:=direction*2048.
		var spans:=[[-2048.,2048.]]
		if not gate.is_empty():
			var center:Vector3=Paths.GATES[gate][0]
			var u:=center.dot(axis)
			spans=[[-2048.,u-6.],[u+6.,2048.]]
			var arch:Array=ground.profiles[gate][0].arch
			var crown:=Build.new(_pick,center)
			for i in range(1,5):
				var a:Vector3=arch[i]
				var b:Vector3=arch[i+1]
				var c:=Vector3(b.x,top_y,b.z)
				var d:=Vector3(a.x,top_y,a.z)
				crown.quad(a,b,c,d,"rock",-direction,5.86)
				ground.flank(a,b,c,d)
			var heel:Vector3=arch[0]
			var lip:Vector3=arch[6]
			var deep_a:=Vector3(heel.x,base_y,heel.z)
			var deep_b:=Vector3(lip.x,base_y,lip.z)
			crown.quad(deep_a,deep_b,lip,heel,"basalt",-direction,5.86)
			ground.flank(deep_a,deep_b,lip,heel)
			var cover:=Build.new(_pick,center)
			for i in range(1,5):
				var a:Vector3=arch[i]
				var b:Vector3=arch[i+1]
				cover.quad(a,b,Vector3(b.x,center.y,b.z),Vector3(a.x,center.y,a.z),"basalt",-direction,3.23)
			portal_covers[gate]=_section(cover,gate+"_独立远幕",211.)
			_section(crown,gate+"_冠岩",385.)
		var g:=Build.new(_pick,edge)
		for span in spans:
			var n:=maxi(1,ceili((span[1]-span[0])/92.))
			for k in n:
				var a:Vector3=edge+axis*lerpf(span[0],span[1],float(k)/n)
				var b:Vector3=edge+axis*lerpf(span[0],span[1],float(k+1)/n)
				g.quad(a+Vector3.UP*base_y,b+Vector3.UP*base_y,b+Vector3.UP*top_y,a+Vector3.UP*top_y,"rock",-direction,8.64)
				ground.flank(a+Vector3.UP*base_y,b+Vector3.UP*base_y,b+Vector3.UP*top_y,a+Vector3.UP*top_y)
				wall_segments.append([a,b])
		_section(g,"封边"+str(wall_segments.size()),2700.)
		ground.close_flanks("外围封岩"+str(wall_segments.size()))

func set_focus(p:Vector3,low:bool,force:=false) -> void:
	var page:=Paths.address(p+Paths.ORIGIN)
	if not force and low==low_detail and page==at_page:return
	at_page=page
	low_detail=low
	visible_pages=0
	carving.visible=not low
	for index:Vector2i in pages:
		var delta:Vector2i=(index-page).abs()
		var active:=maxi(delta.x,delta.y)<=(1 if low else 2)
		if active:visible_pages+=1
		for pair:Array in pages[index]:
			if pair[0]!=null:pair[0].visible=active
			if pair[1]!=null:pair[1].visible=active and not low

func animate(position:Vector3,dt:float,rain:float) -> void:
	if position.distance_squared_to(WHEEL)>430.*430.:return
	rotation_angle=fposmod(rotation_angle+dt*(.043+.029*rain),TAU)
	wheel.rotation.z=rotation_angle
