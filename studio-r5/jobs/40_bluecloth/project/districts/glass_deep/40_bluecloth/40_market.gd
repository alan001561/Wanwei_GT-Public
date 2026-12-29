extends RefCounted

const Paths=preload("40_paths.gd")
const Life=preload("40_life.gd")
const Weave=preload("40_mesh.gd")
const Face=preload("40_type.gd")
var ground
var shop
var root:Node3D
var trim:Node3D
var shell
var near
var rng:=RandomNumberGenerator.new()
var signfont:Font
var hearts:Array=[]
var fabrics:Array=[]
var jugs:Array=[]
var tips:Array=[]
var chores:Array=[]
var supper:Node3D
var carried_box:Node3D
var caddy:MeshInstance3D
var parcel:Node3D
var outlet:Vector3
var seam_rope:Dictionary={}
var labels:Array=[]
var bodies:Dictionary={}

func _at(title:String,p:Vector3,parent:Node3D=null) -> Node3D:
	var n:=Node3D.new()
	n.name="40_"+title
	n.position=p
	if parent==null:root.add_child(n)
	else:parent.add_child(n)
	return n

func _begin(center:Vector3) -> void:
	shell=Weave.new(shop.material,center)
	near=Weave.new(shop.material,center)

func _bake(title:String,far:=156.,short:=43.) -> void:
	shell.emit(root,title,far,6.)
	near.emit(trim,title+"_刻饰",short,4.)

func _sign(title:String,p:Vector3,yaw:float,size:float,vertical:=false,distance:=38.) -> Label3D:
	var sign:=Label3D.new()
	sign.name="40_牌_"+str(labels.size())
	sign.text="\n".join(title.split("")) if vertical else title
	sign.font=signfont
	sign.font_size=72
	sign.outline_size=6
	sign.pixel_size=size/72.
	sign.modulate=Color("f3d49a")
	sign.outline_modulate=Color("382029")
	sign.shaded=false
	sign.double_sided=false
	sign.alpha_cut=Label3D.ALPHA_CUT_DISCARD
	sign.alpha_scissor_threshold=.38
	sign.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sign.visibility_range_end=distance
	sign.visibility_range_end_margin=3.
	sign.position=p
	sign.rotation.y=yaw
	root.add_child(sign)
	labels.append(sign)
	return sign

func build(parent:Node3D,surface,objects) -> void:
	ground=surface
	shop=objects
	rng.seed=403305
	root=Node3D.new()
	root.name="40_三街八铺"
	parent.add_child(root)
	trim=_at("近景可拆",Vector3.ZERO)
	signfont=Face.font(true,true)
	for i in Paths.ROOMS.size():
		_house(i,Paths.ROOMS[i])
	_lanes()
	_canal()
	_stories()
	_workstations()
	_light_posts()
	_curtains()
	_journey()
	_arcades()
	_entrances()
	ground.close_flanks("檐面")

func _pedestal(p:Vector3,h:float,r:float,tone:="walnut",detailed:=true) -> void:
	shell.spindle(p,p+Vector3.UP*.142,r*1.55,r*1.48,"oldstone",8)
	shell.spindle(p+Vector3.UP*.142,p+Vector3.UP*.264,r*1.38,r*1.08,"ridge",8)
	shell.spindle(p+Vector3.UP*.264,p+Vector3.UP*h,r,r*.94,tone,10)
	if detailed:
		for y:float in [.27,.34,h-.19]:
			near.spindle(p+Vector3.UP*y,p+Vector3.UP*(y+.037),r*1.092,r*1.092,"copper",10)
		for a in range(0,6,2):
			var b:=p+Vector3(cos(a*PI/3.)*r,.29,sin(a*PI/3.)*r)
			near.spindle(b,b+Vector3.UP*.014,.022,.017,"brass",5)

func _wall(base:Vector3,across:Vector3,forward:Vector3,length:float,height:float,colour:String,collide:=true) -> void:
	var a:=base-across*length*.5
	var b:=base+across*length*.5
	shell.quad(a,b,b+Vector3.UP*height,a+Vector3.UP*height,colour,forward,2.18)
	if collide:ground.obstacle(base+Vector3.UP*height*.5,Vector3(absf(across.x)*length+.13,height,absf(across.z)*length+.13),0.,"隔墙")
	var cap_y:=.61+rng.randf_range(-.04,.04)
	for s:float in [-1.,1.]:
		var step:=forward*(.066*s)
		shell.quad(a+step,b+step,b+step+Vector3.UP*cap_y,a+step+Vector3.UP*cap_y,"oldstone",s*forward,1.84)
		shell.beam(a+step+Vector3.UP*cap_y,b+step+Vector3.UP*cap_y,.126,.084,"teak")
		shell.beam(a+step+Vector3.UP*3.07,b+step+Vector3.UP*3.07,.155,.19,"walnut")
		if s<0.:continue
		var courses:=maxi(1,roundi(length/.6))
		for i in courses:
			var c:=a.lerp(b,float(i)/courses)+forward*.097
			var d:=a.lerp(b,float(i+1)/courses)+forward*.097
			var hue:=rng.randf_range(.74,1.)
			near.quad(c,d,d+Vector3.UP*.18,c+Vector3.UP*.18,"bed",forward,.98,Color(hue,hue,hue,1.))
			var m:=c.lerp(d,.61)+Vector3.UP*.007
			if i%3==1:
				var lip:=d+Vector3.UP*.007
				near.quad(m,m+forward*.159,lip+forward*.32,lip,"moss",Vector3.UP,.54)

func _roof(center:Vector3,axis:Vector3,facing:Vector3,run:float,span:float,h:float,full:=true) -> void:
	# 双坡以三段弧梁承托，檐角在最后一段上翘。檐口另做筒瓦、滴水与望板。
	var n:=10 if full else 4
	var m:=5 if full else 3
	for s:float in [-1.,1.]:
		var rows:Array=[]
		for j in range(m+1):
			var row:=PackedVector3Array()
			var v:=float(j)/m
			for i in range(n+1):
				var u:=float(i)/n*2.-1.
				var up:float=h+(1.-v)*(1.-v*.4)*minf(2.48,span*.297)+pow(absf(u),5.)*v*v*.43
				var p:=center+axis*u*(run*.5+.39*v)+facing*s*(span*.5*v+.21*v*pow(absf(u),4.))+Vector3.UP*up
				row.append(p)
			rows.append(row)
		for j in m:
			for i in n:
				var a:Vector3=rows[j][i]
				var b:Vector3=rows[j][i+1]
				var c:Vector3=rows[j+1][i+1]
				var d:Vector3=rows[j+1][i]
				var t1:=Vector2(float(i)/n*run/1.29,float(j)/m*span/2.4)
				var t2:=Vector2(float(i+1)/n*run/1.29,float(j+1)/m*span/2.4)
				shell.quad(a,b,c,d,"roof",Vector3.UP,1.,Color.WHITE,PackedVector2Array([t1,Vector2(t2.x,t1.y),t2,Vector2(t1.x,t2.y)]))
				ground.flank(a,b,c,d)
				if i==0:shell.beam(a,d,.186,.196,"ridge")
				if i==n-1:shell.beam(b,c,.186,.196,"ridge")
				if j==m-1:
					shell.beam(d-Vector3.UP*.116,c-Vector3.UP*.116,.247,.234,"lacquer")
					if full:
						near.beam(d-Vector3.UP*.116+facing*s*.131,c-Vector3.UP*.116+facing*s*.131,.018,.026,"brass")
						var count:=maxi(1,roundi(d.distance_to(c)/.177))
						for z in count:
							var peg:=d.lerp(c,(z+.5)/count)
							near.spindle(peg-facing*s*.28,peg+facing*s*.09,.06,.068,"ridge",7)
							if (i+z)%3==0:
								near.spindle(peg+facing*s*.091,peg+facing*s*.095,.032,.023,"jade",6)
				if full and j>1 and i%2==0:near.beam(a-Vector3.UP*.14,d-Vector3.UP*.14,.094,.131,"walnut")
		if s>0.:
			shell.spindle(rows[0][0]-axis*.18,rows[0][n]+axis*.18,.139,.139,"ridge",10)
			for r:float in [-1.,1.]:
				var t:Vector3=rows[0][n if r>0 else 0]
				shell.cord(PackedVector3Array([t-axis*r*.62,t+axis*r*.08+Vector3.UP*.077,t+axis*r*.253+Vector3.UP*.448]),.105,"ridge",7)
		for edge in [0,n]:
			var apex:Vector3=rows[0][edge]
			var last:Vector3=rows[m][edge]
			var heel:=Vector3(apex.x,h-.18,apex.z)
			shell.tri(apex,last-Vector3.UP*.18,heel,"blueplaster",axis if edge else -axis,1.66)

func _house(i:int,r:Array) -> void:
	var start:=Vector3(r[0],0.,r[1])
	var d:=Vector3(r[2],0.,0.)
	var z:=Vector3.BACK
	var width:float=r[3]
	var half:=width*.5
	var depth:float=r[6]
	var inside:=start+d*depth*.5
	var h:float=[4.26,4.5,4.51,4.77,4.8,4.69,4.23,4.39][i]
	var colour:="blueplaster" if i in [1,4,7] else "lime"
	var void_half:=1.84
	var yaw:float=-r[2]*PI*.5
	_begin(inside)
	for side:float in [-1.,1.]:
		var edge:=inside+z*side*half
		_wall(edge,d,z*side,depth,h,colour)
		var base:=start+z*side*(half+void_half)*.5
		_wall(base,z,-d,half-void_half,h,colour)
		var window:=base-d*.116+Vector3.UP*1.023
		shop.place(root,"window",window,yaw,64.)
		shop.place(root,"window",base+d*.086+Vector3.UP*1.023,yaw+PI,38.,true)
		for j:float in [0.,depth*.51,depth]:
			var post:=start+d*j+z*side*(half-.126)
			_pedestal(post,h,.132,"lacquer")
			ground.obstacle(post+Vector3.UP*h*.5,Vector3(.312,h,.312),0.,"檐柱")
		var door:=start+z*side*(void_half+.042)
		_pedestal(door,h,.156,"walnut")
		ground.obstacle(door+Vector3.UP*h*.5,Vector3(.375,h,.375),0.,"门柱")
		var panel:=door+d*.138
		shell.beam(panel+Vector3.UP*.11,panel+Vector3.UP*2.95,.203,.22,"lacquer")
		for y:float in [.69,2.21,2.74]:
			near.beam(panel+Vector3.UP*y-d*.148,panel+Vector3.UP*y+d*.113,.21,.047,"brass")
		for j in 3:
			var b:=door+Vector3.UP*(h-.989+j*.238)
			shell.beam(b+d*.13,b-d*(.43+.334*j),.219,.144,"teak")
			near.beam(b-d*(.23+j*.304),b-d*(.48+j*.31)+Vector3.UP*.232,.116,.109,"lacquer")
		var pole:=start+z*side*(half-.664)-d*.194
		if i in [0,4,5,7]:
			shop.place(trim,"fern",pole,yaw+side,36.)
		# 支摘窗下的木绦与单独的石质墙裙。
		near.beam(base-d*.258-z*1.19+Vector3.UP*.983,base-d*.258+z*1.19+Vector3.UP*.983,.319,.079,"walnut")
	_wall(start+d*depth,z,d,width,h,colour)
	shell.beam(start-z*(void_half+.326)+Vector3.UP*3.225,start+z*(void_half+.326)+Vector3.UP*3.225,.329,.296,"lacquer")
	ground.obstacle(start+Vector3.UP*3.461,Vector3(.345,.694,void_half*2.),0.,"门楣")
	shell.quad(start-z*void_half+Vector3.UP*3.36,start+z*void_half+Vector3.UP*3.36,start+z*void_half+Vector3.UP*h,start-z*void_half+Vector3.UP*h,colour,-d,2.)
	for j in range(5):
		var anchor:=start+Vector3.UP*(h-.345)+z*(j-2)*half*.48
		shell.beam(anchor-d*.821,anchor+d*depth,.164,.212,"walnut")
		shell.beam(anchor+d*.612-Vector3.UP*.496,anchor+d*.212,.089,.114,"teak")
	# 门内木地板露边与三道包铜门槛。通行区高差不足三厘米。
	for j in range(3):
		var center:=start+d*(.025+j*.072)+Vector3.UP*(.011+j*.004)
		near.beam(center-z*1.676,center+z*1.676,.063,.022,"brass" if j==1 else "teak")
	var plaque:=start-d*.389+Vector3.UP*(h-.59)
	shell.beam(plaque-z*1.32,plaque+z*1.32,.134,.642,"lacquer")
	for j:float in [-1.,1.]:
		var p:=plaque+Vector3.UP*j*.264-d*.073
		near.beam(p-z*1.266,p+z*1.266,.024,.024,"brass")
	_sign(r[4],plaque-d*.082,yaw,.358)
	_roof(inside,z,-d,width+.424,depth+2.71,h+.291)
	# 可见室内的储架以实际地面为基准。后墙轴线保留通道。
	var rack:=start+d*(depth-.316)-z*.765
	for off:float in [-1.886,1.886]:
		near.beam(rack+z*off,rack+z*off+Vector3.UP*2.637,.118,.103,"walnut")
	for j in 3:
		var shelf:=rack+Vector3.UP*(.37+j*.91)
		shell.beam(shelf-z*1.989,shelf+z*1.989,.54,.067,"teak")
		if j==2:continue
		for k in range(3):
			var key:String=["reel","basket","pot","bowl","reel","pot","reel","basket"][i]
			shop.place(root,key,shelf+z*(k-1)*1.186+Vector3.UP*.0335,rng.randf_range(-1.5,1.5),38.,k!=0)
	ground.obstacle(rack+Vector3.UP*1.29,Vector3(.59,2.58,4.04),0.,"储架")
	bodies[r[5]]={"center":inside,"door":start,"width":width,"depth":depth,"normal":-d}
	_bake(r[4])

func _table(p:Vector3,yaw:float,bench:=false,parent:Node3D=null) -> void:
	shop.place(parent if parent!=null else root,"stool" if bench else "table",p,yaw,51.)
	var h:=.429 if bench else .798
	var dims:Vector3=shop.library["stool" if bench else "table"].high.get_aabb().size
	ground.obstacle(p+Vector3.UP*h*.5,dims,yaw,"矮凳" if bench else "茶案")

func _lanes() -> void:
	_begin(Vector3(0,0,-19))
	for k in Paths.LANES.size():
		var lane:Array=Paths.LANES[k]
		for edge in 2:
			var x:float=lane[edge]
			var s:=1. if edge==0 else -1.
			for span in [[-64.95,-53.1],[-43.91,-28.09],[-21.91,-19.08],[-10.93,1.95],[2.1,11.95]]:
				var a:=Vector3(x+s*.367,.016,span[0])
				var b:=Vector3(x+s*.367,.016,span[1])
				if span[0]==-64.95 or span[0]>2.:continue
				# 顺檐边的窄石槽、变长修补条和暗色积砂带。
				shell.beam(a,b,.729,.024,"bed")
				near.beam(a+Vector3(s*.31,.009,0),b+Vector3(s*.31,.009,0),.073,.025,"ridge")
				var z:float=span[0]
				while z<span[1]-.06:
					var dz:=minf(rng.randf_range(.41,.98),span[1]-z)
					var start:=Vector3(x+s*.195,.036,z+.009)
					near.beam(start,start+Vector3.BACK*(dz-.016),.34,.05,"oldstone",Color.WHITE.darkened(rng.randf_range(.0,.25)))
					if dz>.5 and rng.randf()<.17:
						for i in 5:
							var grate:=start+Vector3(s*.285,.005,.051+i*.083)
							near.beam(grate,grate+Vector3.RIGHT*s*.144,.05,.021,"iron")
					z+=dz
			for j in range(32):
				var pos:=Vector3(x+s*rng.randf_range(.16,1.37),.025,rng.randf_range(-61.,9.))
				if pos.z>-28. and pos.z< -22.:continue
				var angle:=rng.randf_range(-PI,PI)
				var v:=Vector3(sin(angle),.064,cos(angle))*rng.randf_range(.039,.125)
				var w:=Vector3(v.z,.02,-v.x)*.32
				near.tri(pos-v,pos+w,pos+v,"grass",Vector3.UP,.14)
				near.tri(pos-v,pos-w,pos+v,"grass",Vector3.UP,.14,Color(.76,.74,.67))
			# 车轮和脚底磨出的断续浅痕，避开桥板和街心观景带。
			for i in 8:
				var z:float=-63.+i*8.41+rng.randf_range(-1.,1.)
				if z>-31. and z< -22.:continue
				var x0:=x+s*rng.randf_range(1.72,2.24)
				for j in 3:
					var a:=Vector3(x0+j*.071,.004,z+rng.randf_range(0.,.28))
					var b:=a+Vector3(rng.randf_range(-.038,.039),0.,rng.randf_range(.59,2.31))
					near.tri(a,b,b+Vector3.RIGHT*.026,"scuff",Vector3.UP,.78,Color(.74,.81,.86))
		# 北端各一道窄黄铜引线，保留整幅中线给人走。
		var cx:float=(lane[0]+lane[1])*.5
		for z:float in [-56.3,-14.71,4.71]:
			for side:float in [-1.,1.]:
				var p:=Vector3(cx+side*1.72,.006,z)
				near.cord(PackedVector3Array([p+Vector3.LEFT*.185,p+Vector3.FORWARD*.51,p+Vector3.RIGHT*.185,p+Vector3.BACK*.51,p+Vector3.LEFT*.185]),.011,"brass",4)
	_bake("嵌石道肩",138.,54.)

func _canal() -> void:
	_begin(Vector3(0.,-2.5,-25.))
	for i in range(1,Paths.CHANNEL_X.size()):
		var a:float=Paths.CHANNEL_X[i-1]
		var b:float=Paths.CHANNEL_X[i]
		var ya:float=ground.channel_height(a)
		var yb:float=ground.channel_height(b)
		var a0:=Vector3(a,ya,-26.55)
		var b0:=Vector3(b,yb,-26.55)
		var low_a:=a0-Vector3.UP*.195
		var low_b:=b0-Vector3.UP*.195
		shell.quad(low_a,low_b,low_b+Vector3.FORWARD*1.45,low_a+Vector3.FORWARD*1.45,"water",Vector3.UP,1.43)
		shell.quad(a0,b0,low_b-Vector3.UP*.5,low_a-Vector3.UP*.5,"oldstone",Vector3.FORWARD,1.36)
		shell.beam(a0+Vector3.UP*.075,b0+Vector3.UP*.075,.191,.144,"ridge")
		var south_a:=Vector3(a,ya,-22.)
		var south_b:=Vector3(b,yb,-22.)
		if absf(a)<65.99 and absf(b)<65.99:
			shell.quad(south_a,south_b,Vector3(b,0,-22.),Vector3(a,0,-22.),"oldstone",Vector3.FORWARD,2.45)
			var a1:=Vector3(a,ya-.31,-28.)
			var b1:=Vector3(b,yb-.31,-28.)
			shell.quad(a1,b1,Vector3(b,0,-28.),Vector3(a,0,-28.),"rock",Vector3.BACK,3.16)
			shell.beam(south_a+Vector3.UP*.162,south_b+Vector3.UP*.162,.31,.248,"bed")
			var hy:=minf(0.,maxf(ya,yb)+3.)
			if hy<-.15:
				for z:float in [-22.,-28.]:
					ground.obstacle(Vector3((a+b)*.5,-2.64,z),Vector3(b-a,5.22,.18),0.,"沟岸")
		var count:=ceili((b-a)/1.26)
		for k in count:
			var base:=a0.lerp(b0,(k+.33)/count)
			var rock:=base+Vector3(0.,-.017,-.164-rng.randf()*.29)
			if k%3==1:near.spindle(rock-Vector3.UP*.266,rock+Vector3.UP*.057,.271,.153,"rock",7)
			if (k+i)%5==0:shop.place(trim,"fern",base+Vector3.BACK*.09,rng.randf_range(-1.,1.),31.,true)
			if k%7==0:
				var hood:=base+Vector3.BACK*.149
				near.spindle(hood,hood+Vector3.UP*.252,.105,.074,"oldstone",6)
				near.spindle(hood+Vector3.UP*.227,hood+Vector3.UP*.39,.071,.08,"amber",6)
				near.spindle(hood+Vector3.UP*.39,hood+Vector3.UP*.457,.142,.017,"ridge",6)
	for lane in Paths.LANES:
		var x0:float=lane[0]
		var x1:float=lane[1]
		shell.quad(Vector3(x0,-.276,-22),Vector3(x1,-.276,-22),Vector3(x1,-.276,-28),Vector3(x0,-.276,-28),"board",Vector3.DOWN,1.91)
		ground.obstacle(Vector3((x0+x1)*.5,-.157,-25.),Vector3(x1-x0,.284,6.),0.,"桥板下缘")
		for z:float in [-27.79,-25.91,-24.13,-22.21]:
			shell.beam(Vector3(x0,-.399,z),Vector3(x1,-.399,z),.35,.405,"walnut")
		for sx:float in [x0+.113,x1-.113]:
			shell.beam(Vector3(sx,-.196,-28.),Vector3(sx,-.196,-22.),.223,.381,"teak")
			for j in range(5):
				var post:=Vector3(sx,0,-28.+j*1.5)
				_pedestal(post,1.065,.095,"lacquer")
				near.spindle(post+Vector3.UP*1.065,post+Vector3.UP*1.159,.094,.027,"brass",8)
				if j<4:
					for sign_z:float in [-1.,1.]:
						var a:=post+Vector3(0.,.572+.292*sign_z,.123)
						var b:=post+Vector3(0.,.572-.292*sign_z,1.377)
						near.beam(a,b,.061,.059,"lacquer")
			for h:float in [.179,.921]:
				shell.beam(Vector3(sx,h,-28.),Vector3(sx,h,-22.),.125,.122,"lacquer")
			for z:float in [-27.82,-22.17]:
				shell.beam(Vector3(sx,-3.54,z),Vector3(sx,-.341,-25.),.248,.213,"walnut")
		for j in range(23):
			var z:float=-27.98+.266*j
			near.beam(Vector3(x0,.004,z),Vector3(x1,.004,z),.018,.008,"walnut")
			for x:float in [x0+.326,x1-.326]:
				near.spindle(Vector3(x,.006,z),Vector3(x,.012,z),.024,.019,"copper",6)
	# 在岸边可直视沟水，非桥段有压石与拴绳，既不横穿下层也不堵桥口。
	for a:float in [-21.,6.]:
		for z:float in [-28.12,-21.88]:
			var side:=Vector3.BACK if z< -25. else Vector3.FORWARD
			var start:=Vector3(a,0.,z)
			ground.obstacle(start+Vector3(7.5,.416,0.),Vector3(15.,.832,.191),0.,"拴绳岸柱")
			var lip:=start+side*.087-Vector3.UP*.115
			shell.beam(lip,lip+Vector3.RIGHT*15.,.255,.219,"oldstone")
			for i in range(7):
				var p:=Vector3(a+i*2.5,0,z)
				shell.spindle(p,p+Vector3.UP*.832,.095,.08,"ridge",7)
				near.spindle(p+Vector3.UP*.683,p+Vector3.UP*.763,.109,.108,"copper",7)
				near.spindle(p+Vector3.UP*.833,p+Vector3.UP*.875,.096,.056,"jade",7)
				if i==6:continue
				var line:=PackedVector3Array()
				for k in 7:
					var u:=k/6.
					line.append(p+Vector3(2.5*u,.728-.75*u*(1.-u),.0))
				shell.cord(line,.035,"wicker",5)
				# 岸石面上的泄水口向沟内出挑，底部与沿岸砌体咬合。
				var spout:=p+Vector3(1.25,-.137,0.)
				near.beam(spout-side*.054,spout+side*.436-Vector3.UP*.054,.251,.143,"ridge")
				var rim:=spout+side*.441-Vector3.UP*.054
				near.spindle(rim,rim+side*.008,.061,.057,"iron",8)
	_bake("暗沟与三桥",142.,46.)

func _stories() -> void:
	_begin(Vector3(0.,0.,-27.))
	for i in Life.TALES.size():
		var spec:Array=Life.TALES[i]
		var p:=Vector3(spec[0],0.,spec[1])
		var prop:String=spec[4]
		var obj:=_at("来历%02d_%s"%[i+1,spec[2]],p)
		var top:=p+Vector3.UP*.429
		if prop in ["jar","fern"]:
			shop.place(obj,prop,Vector3.ZERO,.67,42.)
			if prop=="jar":ground.obstacle(p+Vector3.UP*.462,shop.library.jar.high.get_aabb().size,.67,"青瓮")
		elif prop=="mark":
			shell.spindle(p,p+Vector3.UP*1.444,.338,.217,"oldstone",8)
			for h in [.7,.88,1.124]:
				near.spindle(p+Vector3.UP*h,p+Vector3.UP*(h+.026),.291,.287,"copper",8)
			ground.obstacle(p+Vector3.UP*.72,Vector3(.67,1.44,.67),0.,"刻度")
		else:
			_table(p,0.,true)
			if prop=="paper":
				for j in 6:
					var a:=top+Vector3.UP*(.0025*j+.001)+Vector3.FORWARD*.138
					var b:=Vector3(.172,0.,.002*j)
					near.quad(a-b,a+b,a+b+Vector3.BACK*.253,a-b+Vector3.BACK*.253,"paper",Vector3.UP,.26)
				near.beam(top+Vector3(-.143,.038,.018),top+Vector3(.148,.038,.036),.037,.051,"jade")
			elif prop=="knot":
				for j in 5:
					var line:=PackedVector3Array()
					for n in range(25):
						var t:=n/24.*TAU
						line.append(top+Vector3(cos(t)*.166,.021+.036*j+.022*sin(2*t),sin(2.*t)*.107))
					near.cord(line,.018,"wicker",5)
			else:shop.place(obj,prop,Vector3.UP*.429,.44+i*.45,42.)
		var mark:=p+Vector3(.197,0.,.197)
		near.spindle(mark,mark+Vector3.UP*.517,.021,.015,"bamboo",5)
		near.beam(mark+Vector3.UP*.447-Vector3.RIGHT*.049,mark+Vector3.UP*.447+Vector3.RIGHT*.049,.023,.146,"vermilion")
	_bake("十二处故物",89.,37.)

func _workstations() -> void:
	for j in Paths.ROOMS.size():
		var r:Array=Paths.ROOMS[j]
		var p:=Vector3(r[0]+r[2]*(r[6]-1.18),0.,r[1]+2.37)
		_begin(p)
		var changed:=_at("铺务_"+r[5],p)
		chores.append(changed)
		var alt:String=["reel","reel","bowl","pot","reel","bowl","basket","reel"][j]
		_table(p,PI*.5)
		shop.place(root,["reel","pot","basket","bowl","basket","pot","reel","basket"][j],p+Vector3(0.,.798,-.394),.71,38.)
		shop.place(changed,alt,Vector3(0.,.798,.387),1.79,38.)
		if j in [0,4]:
			for k:float in [-.67,.67]:
				var e:=p+Vector3(0.,.798,k)
				shell.spindle(e,e+Vector3.UP*1.25,.047,.044,"teak",6)
			for n in 8:
				var e:=p+Vector3(0.,1.288+n*.071,-.67)
				near.cord(PackedVector3Array([e,e+Vector3(0.,-.073,.62),e+Vector3.BACK*1.34]),.009,"indigo" if n%2 else "goldthread",4)
		elif j==5:
			var kiln:=p+Vector3(-1.157,0.,1.73)
			shell.spindle(kiln,kiln+Vector3.UP*.887,.621,.557,"oldstone",12)
			shell.spindle(kiln+Vector3.UP*.887,kiln+Vector3.UP*1.217,.569,.236,"purple",12)
			near.spindle(kiln+Vector3.UP*1.218,kiln+Vector3.UP*1.229,.23,.218,"amber",12)
			ground.obstacle(kiln+Vector3.UP*.621,Vector3(1.215,1.24,1.215),0.,"瓷窑")
		changed.visible=false
		_bake("铺务"+str(j),61.,35.)

func _light_posts() -> void:
	_begin(Vector3(0.,0.,-29.))
	for i in Life.STOPS.size():
		var spec:Array=Life.STOPS[i]
		var hook:=Vector3(spec[0],spec[3],spec[1])
		var side:=Vector3.RIGHT*float(spec[2])
		var foot:=Vector3(hook.x,0.,hook.z)+side*.957
		_pedestal(foot,spec[3]+.378,.096,"lacquer" if i%3==0 else "walnut")
		ground.obstacle(foot+Vector3.UP*1.892,Vector3(.248,3.81,.248),0.,"灯柱")
		shell.beam(hook-side*.247+Vector3.UP*.132,hook+side*1.238+Vector3.UP*.132,.127,.122,"teak")
		shell.beam(hook+side*.436+Vector3.UP*.074,hook+side*.951-Vector3.UP*.486,.086,.082,"walnut")
		shell.spindle(hook,hook+Vector3.UP*.125,.018,.018,"brass",6)
		near.spindle(hook+side*.957+Vector3.UP*.378,hook+side*.957+Vector3.UP*.53,.147,.025,"ridge",7)
		near.cord(PackedVector3Array([hook-side*.174+Vector3.UP*.134,hook-side*.194+Vector3.UP*.015,hook-side*.126-Vector3.UP*.118]),.012,"vermilion",5)
		var fin:=foot+Vector3.UP*1.456-side*.132
		near.beam(fin-Vector3.UP*.157,fin+Vector3.UP*.157,.134,.071,"brass")
		near.spindle(fin-side*.046,fin-side*.109,.042,.061,"jade",8)
		var key:="lamp%02d"%(i+1)
		var inst:MeshInstance3D=shop.place(root,key,hook,PI*.12*spec[2],136.)
		var hot:=OmniLight3D.new()
		hot.name="40_烛照%02d"%(i+1)
		hot.position=shop.library[key].hooks["焰心"]
		hot.light_color=Color(shop.library[key].traits.colour)
		hot.light_energy=0.
		hot.omni_range=5.88
		hot.omni_attenuation=1.27
		hot.shadow_enabled=false
		hot.light_specular=.38
		hot.visible=false
		inst.add_child(hot)
		hearts.append({"fixture":inst,"light":hot,"base":hook,"energy":float(shop.library[key].traits.energy),"phase":rng.randf()*TAU})
	_bake("灯梁与铜钮",151.,47.)

func _curtains() -> void:
	_begin(Vector3(0.,0.,-22.))
	for i in Life.FABRICS.size():
		var r:Array=Life.FABRICS[i]
		var p:=Vector3(r[0],r[1],r[2])
		var id:="cloth%02d"%(i+1)
		var yaw:=float(r[3])*PI*.5
		var s:=Vector3.RIGHT*float(r[3])
		var item:MeshInstance3D=shop.place(root,id,p,yaw,92.)
		fabrics.append(item)
		if i==1:
			var base:=Vector3(p.x,0.,p.z)
			shell.spindle(base,base+Vector3.UP*.443,.221,.185,"jade",12)
			shell.spindle(base+Vector3.UP*.428,base+Vector3.UP*.489,.192,.202,"copper",12)
			ground.obstacle(base+Vector3.UP*.228,Vector3(.43,.491,.43),0.,"伞托")
			continue
		var width:float=shop.library[id].traits.width
		for side:float in [-1.,1.]:
			var end:=p+Vector3.BACK*side*(width*.5+.075)
			shell.beam(end-s*.56,end+s*.086,.147,.136,"walnut")
			shell.beam(end-s*.406-Vector3.UP*.417,end,.092,.091,"teak")
			if i==2:
				var base:=Vector3(end.x,0.,end.z)
				_pedestal(base,end.y+.026,.086)
				ground.obstacle(base+Vector3.UP*end.y*.5,Vector3(.181,end.y,.181),0.,"篷榫")
		if i in [2,4,5,7]:
			var lip:Vector3=shop.library[id].hooks["吐水"]
			var tip:=p+lip.rotated(Vector3.UP,yaw)
			var jar:=Vector3(tip.x,0.,tip.z)+s*.061
			if i==2:outlet=tip
			shop.place(root,"jar",jar,yaw,56.)
			ground.obstacle(jar+Vector3.UP*.462,shop.library.jar.high.get_aabb().size,yaw,"接雨瓮")
			var liquid:=Weave.new(shop.material)
			liquid.spindle(Vector3.ZERO,Vector3.UP*.009,.377,.377,"water",28)
			var plane:=liquid.emit(root,"瓮面%02d"%i,51.)
			plane.position=jar+Vector3.UP*.642
			jugs.append(plane)
			tips.append({"i":i,"base":p,"yaw":yaw,"lip":lip,"jar":jar,"plane":plane})
	_bake("横撑与接雨",103.,42.)

func _journey() -> void:
	_begin(Vector3.ZERO)
	_table(Life.FOOD,PI*.5)
	caddy=shop.place(root,"caddy",Life.FOOD+Vector3.UP*.798,.48,52.)
	shop.place(root,"basket",Life.FOOD+Vector3(0.,.798,-.552),PI*.42,42.)
	shop.place(root,"pot",Life.FOOD+Vector3(0.,.798,.594),-.468,41.)
	for off:float in [-1.,1.]:
		var p:=Life.FOOD+Vector3(-.35,0.,off*1.012)
		_pedestal(p,3.432,.081,"bamboo")
		ground.obstacle(p+Vector3.UP*1.74,Vector3(.193,3.46,.193),0.,"摊柱")
	var ridge:=Life.FOOD+Vector3(-.346,3.288,0.)
	shell.beam(ridge-Vector3.BACK*1.27,ridge+Vector3.BACK*1.27,.138,.147,"walnut")
	var hood:=ridge+Vector3(1.324,-.452,0.)
	shell.quad(ridge-Vector3.BACK*1.344,ridge+Vector3.BACK*1.344,hood+Vector3.BACK*1.344,hood-Vector3.BACK*1.344,"batik",Vector3.UP,1.13)
	ground.flank(ridge-Vector3.BACK*1.344,ridge+Vector3.BACK*1.344,hood+Vector3.BACK*1.344,hood-Vector3.BACK*1.344)
	near.beam(hood-Vector3.BACK*1.344,hood+Vector3.BACK*1.344,.044,.055,"goldthread")
	var pennant:=Life.FOOD+Vector3(-.19,2.352,.971)
	near.beam(pennant-Vector3.UP*.684,pennant+Vector3.UP*.684,.419,.055,"lacquer")
	near.beam(pennant+Vector3(-.155,.716,.041),pennant+Vector3(.046,.716,.041),.098,.086,"walnut")
	near.spindle(pennant+Vector3.UP*.65,pennant+Vector3.UP*.73,.023,.019,"brass",7)
	_sign("桂藕汤",pennant+Vector3.RIGHT*.215,PI*.5,.244,true)
	_table(Life.TEA,PI*.5)
	for z:float in [-1.355,1.355]:
		_table(Life.TEA+Vector3.BACK*z,.0,true)
	shop.place(root,"pot",Life.TEA+Vector3(.176,.798,0.),.41,43.)
	supper=_at("同席",Life.TEA)
	for s:float in [-1.,1.]:
		shop.place(supper,"bowl",Vector3(0.,.798,s*.489),PI if s<0 else .0,51.)
	supper.visible=false
	_table(Life.POST,PI*.5)
	shop.place(root,"pot",Life.POST+Vector3(0.,.798,.642),-.487,41.)
	parcel=_at("留给迟归的人",Life.POST)
	shop.place(parcel,"bowl",Vector3(0.,.798,-.448),PI,58.)
	shop.place(parcel,"caddy",Vector3(0.,.798,.084),PI*.72,58.)
	parcel.visible=false
	# 东街留出一把撑开的伞所需的弧面，架脚均在层高为零的石板上。
	for s:float in [-1.,1.]:
		var post:=Life.RACK+Vector3.BACK*1.448*s
		_pedestal(post,2.93,.114,"bamboo")
		ground.obstacle(post+Vector3.UP*1.502,Vector3(.29,3.01,.29),0.,"晾伞架")
		shell.beam(post+Vector3.UP*.149-Vector3.RIGHT*.449,post+Vector3.UP*.149+Vector3.RIGHT*.449,.126,.144,"teak")
	shell.beam(Life.RACK+Vector3(0.,2.757,-1.671),Life.RACK+Vector3(0.,2.757,1.671),.163,.14,"bamboo")
	shell.cord(PackedVector3Array([Life.RACK+Vector3.UP*2.745,Life.RACK+Vector3.UP*2.416,Life.RACK+Vector3(.054,2.337,.019)]),.015,"copper")
	var board:=Life.RACK+Vector3(.096,1.945,1.458)
	shell.beam(board-Vector3.UP*.494,board+Vector3.UP*.494,.293,.261,"walnut")
	_sign("晾伞",board+Vector3.RIGHT*.159,PI*.5,.243,true)
	_bake("提食与还席",93.,39.)

func _arcades() -> void:
	# 同一屋脊背后的小作坊有闭门的板铺与临沟挑台，避免从巷内望穿房身。
	for side:float in [-1.,1.]:
		for z:float in [-5.,-36.]:
			var p:=Vector3(21.*side,0.,z)
			var q:=Vector3.LEFT*side
			var h:=4.27 if z> -10 else 4.564
			var l:=10.6 if z> -10 else 13.86
			_begin(p)
			_wall(p,Vector3.BACK,-q,l,h,"blueplaster")
			for sign_z:float in [-1.,1.]:
				var corner:=p+Vector3.BACK*(l*.5-.1)*sign_z
				_wall(corner+q*3.925,q,Vector3.BACK*sign_z,7.85,h,"lime")
				_pedestal(corner,h+.115,.14)
				var window:=p-q*.16+Vector3(0.,.882,sign_z*l*.283)
				shop.place(root,"window",window,side*PI*.5,73.,true)
			for k in 12:
				var a:=p+Vector3.BACK*(k-5.5)*.19-q*.122
				shell.beam(a,a+Vector3.UP*2.776,.177,.115,"teak" if k%4==0 else "walnut")
				if k in [5,6]:
					var n:=a-q*.098+Vector3.UP*1.135
					near.spindle(n,n-q*.04,.065,.041,"brass",8)
			_roof(p+q*3.806,Vector3.BACK,-q,l,9.28,h+.077,false)
			_bake("背铺"+str(int(side))+"_"+str(int(-z)),126.,43.)
	# 雨坪南侧和北侧牌坊让回望时的街名与空间轮廓对应。
	for i in 3:
		var lane:Array=Paths.LANES[i]
		var x:float=(lane[0]+lane[1])*.5
		var p:=Vector3(x,0.,-56.22)
		_begin(p)
		for side:float in [-1.,1.]:
			var leg:=p+Vector3.RIGHT*4.09*side
			_pedestal(leg,6.274,.215,"lacquer")
			ground.obstacle(leg+Vector3.UP*3.155,Vector3(.58,6.31,.58),0.,"坊柱")
			shell.beam(leg+Vector3.UP*3.868,leg+Vector3(-1.79*side,5.41,0.),.154,.217,"teak")
		for h in [4.96,5.76,6.16]:
			shell.beam(p+Vector3(-5.08,h,0.),p+Vector3(5.08,h,0.),.376,.248,"lacquer")
		_roof(p,Vector3.RIGHT,Vector3.BACK,10.169,3.786,6.495,false)
		shell.beam(p+Vector3(-1.47,5.4,.263),p+Vector3(1.47,5.4,.263),.147,.898,"blueplaster")
		_sign(Paths.STREETS[i],p+Vector3(0.,5.448,.35),0.,.482,false,86.)
		_bake("过街牌坊"+str(i),191.,47.)
	_begin(Vector3(0.,0.,9.))
	for side:float in [-1.,1.]:
		var foot:=Vector3(4.63*side,0.,9.9)
		_pedestal(foot,4.71,.181,"lacquer")
		ground.obstacle(foot+Vector3.UP*2.35,Vector3(.421,4.75,.421),0.,"坪亭")
	shell.beam(Vector3(-5.19,4.563,9.9),Vector3(5.19,4.563,9.9),.273,.334,"teak")
	_roof(Vector3(0.,0.,9.9),Vector3.RIGHT,Vector3.BACK,10.966,6.01,4.831)
	var post:=Vector3(-2.346,0.,9.074)
	_pedestal(post,2.71,.148,"walnut")
	ground.obstacle(post+Vector3.UP*1.353,Vector3(.385,2.71,.385),0.,"归程木牌")
	shell.beam(post+Vector3.UP*.67,post+Vector3.UP*2.47,.519,.407,"teak")
	_sign("避雨坪",post+Vector3(0.,1.566,-.233),PI,.302,true)
	_bake("归亭",97.,38.)

func _entrances() -> void:
	for gate:String in Paths.GATES:
		var g:Array=Paths.GATES[gate]
		var p:Vector3=g[0]-g[1]*10.
		var s:Vector3=g[2]
		_begin(p)
		for side:float in [-1.,1.]:
			var post:=p+s*4.89*side
			_pedestal(post,3.168,.171,"walnut")
			shell.spindle(post+Vector3.UP*3.16,post+Vector3.UP*3.65,.241,.193,"amber",8)
			shell.spindle(post+Vector3.UP*3.65,post+Vector3.UP*3.871,.326,.058,"ridge",8)
		var beacon:MeshInstance3D=shell.emit(root,gate+"_止步",162.,6.)
		var bands:MeshInstance3D=near.emit(trim,gate+"_止步细节",43.,4.)
		var knot:=_at(gate+"_可解",p)
		var rope:=Weave.new(shop.material)
		for h in [.67,1.311]:
			var line:=PackedVector3Array()
			for i in range(13):
				var u:=i/6.-1.
				line.append(s*4.89*u+Vector3.UP*(h-.269*(1.-u*u)))
			rope.cord(line,.036,"wicker",7)
		for i in range(-5,6):
			rope.beam(s*i*.86+Vector3.UP*.411,s*i*.86+Vector3.UP*1.37,.114,.174,"lacquer")
		rope.beam(-s*1.373+Vector3.UP*1.458,s*1.373+Vector3.UP*1.458,.148,.534,"teak")
		rope.emit(knot,gate+"_拦绳",165.)
		var plate:=_sign("此行至此",p+Vector3.UP*1.464-g[1]*.088,PI*.5 if gate=="D39_40" else PI,.308)
		seam_rope[gate]=[knot,plate,beacon,bands]
