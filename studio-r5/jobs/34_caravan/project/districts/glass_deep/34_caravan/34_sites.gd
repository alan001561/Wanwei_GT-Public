extends RefCounted
## 行走层、物件摆放、可交互位置都使用同一座驿坪的局部坐标。
const R=preload("34_roads.gd")
const PREFIX="34_caravan/"
var stores:={}
var solids:={}
var spots:={}
var entries:=[]
var units:=[]
var stories:=[]

func _init() -> void:
	for k in R.HUB_RADIUS:
		stores[k]=[]
		solids[k]=[]
	_yard()
	_camp()
	_inns()
	_outer()

func place(key: String,asset: String,p: Vector3,yaw:=0.0,size:=1.0,detail:=false,condition:="") -> void:
	stores[key].append({"asset":asset,"p":p,"yaw":yaw,"size":size,"optional":detail,"when":condition})

func body(key: String,p: Vector3,yaw: float,width: float,depth: float,h: float,bottom:=0.0) -> void:
	var b:=Basis(Vector3.UP,yaw)
	solids[key].append({"p":p,"yaw":yaw,"x":b.x,"z":b.z,"width":width,"depth":depth,"h":h,"bottom":bottom})

func mark(key: String,code: String,p: Vector3,title: String,hint: String,verb: String,reach:=2.15) -> void:
	spots[code]={"id":PREFIX+code,"position":p,"kind":"visit","title":title,"hint":hint,
		"verb":verb,"distance":reach,"site":key}

func memory(key: String,code: String,p: Vector3,title: String,line: String) -> void:
	mark(key,code,p,title,line,"story",1.92)
	stories.append(code)

func _house(key: String,origin: Vector3,yaw: float,variant: int,tag: String) -> void:
	var basis:=Basis(Vector3.UP,yaw)
	place(key,"hall",origin,yaw)
	place(key,["roof","roof_wind","roof_earth"][variant%3],origin,yaw)
	place(key,"valance_teal" if variant%2 else "valance",origin+basis*Vector3(0,3.218,3.16),yaw)
	place(key,"name:"+tag,origin+basis*Vector3(0,3.56,3.31),yaw)
	for i in [-1,1]:
		body(key,origin+basis*Vector3(4*i,0,0),yaw,.37,6.36,3.65)
		body(key,origin+basis*Vector3(3*i,0,3),yaw,2.22,.38,3.38)
		for z in [-3,0,3]:
			body(key,origin+basis*Vector3(4*i,0,z),yaw,.52,.52,.33)
		body(key,origin+basis*Vector3(2*i,0,3),yaw,.52,.52,.33)
		place(key,"lantern",origin+basis*Vector3(2.34*i,3.55,3.84),yaw,.92)
	body(key,origin+basis*Vector3(0,0,-3),yaw,8.34,.38,3.68)
	body(key,origin,yaw,8.61,6.84,2.65,3.41)
	body(key,origin+basis*Vector3(0,0,3),yaw,4.25,.45,.42,3.04)
	entries.append({"id":tag,"site":key,"center":origin,"outside":origin+basis.z*5.85,"door":origin+basis.z*3,
		"inside":origin+basis.z*.12,"yaw":yaw})

func _awning(key: String,p: Vector3,angle: float) -> void:
	place(key,"stall",p,angle)
	var basis:=Basis(Vector3.UP,angle)
	for i in [-1,1]:
		for j in [-1,1]:
			body(key,p+basis*Vector3(2.11*i,0,1.28*j),angle,.39,.39,3.05)
	place(key,"lantern",p+basis*Vector3(-1.74,2.86,1.49),angle,.64)
	body(key,p,angle,4.85,3.22,.76,2.72)

func _prop(key: String,code: String,p: Vector3,angle:=0.0,rule:="") -> void:
	place(key,code,p,angle,1.0,false,rule)
	var dim: Array={
		"meal":[2.51,1.32,1.06],"bench":[1.73,.52,.42],"preserves":[2.72,1.19,1.31],
		"repair":[3.05,1.28,1.1],"ledger":[1.89,.97,1.0],"steamer":[1.46,1.44,1.93],
		"laundry":[2.78,.72,2.33],"wick":[.62,.62,4.12],"chest":[.89,.49,.57]
	}[code]
	body(key,p,angle,dim[0],dim[1],dim[2])

func _yard() -> void:
	var k:="yard"
	var p:=R.ORIGIN
	mark(k,"return",R.BACK,"回灯石","收好带回的枣脯，或保存这趟旅程。","return",2.62)
	for signum in [-1,1]:
		var foot:=R.BACK+Vector3(signum*3.46,0,0)
		_prop(k,"wick",foot,0.0 if signum<0 else PI)
		place(k,"lantern",foot+Vector3(-signum*1.055,3.711,0),0,1.0,false,"returned" if signum==1 else "")
	place(k,"name:回灯",R.BACK+Vector3(-3.46,1.61,.17))
	# 第一眼看见半开的蒸笼、枣脯案、返程石和干净的三米中线。
	var first:=p+Vector3(-5.95,0,-7.18)
	_lookout(k,first)
	mark(k,"fruit",first+Vector3(1.34,0,.29),"枣脯案","把晒软的枣片拢进竹叶，再带回身后的双灯。","fruit",2.58)
	_prop(k,"steamer",p+Vector3(-4.61,0,-12.25),.42)
	_prop(k,"bench",p+Vector3(-6.35,0,-15.14),PI*.5)
	place(k,"chest",p+Vector3(-6.35,.397,-15.14),PI*.5)
	mark(k,"load",p+Vector3(-4.81,0,-14.6),"棉袄食箱","每副鞍架能系两箱。先让驮牛熟悉枣香。","load",2.38)
	_prop(k,"ledger",p+Vector3(5.79,0,-8.32),-PI*.5)
	mark(k,"charter",p+Vector3(4.77,0,-8.32),"押箱绢图","选一条驿道。开拔前可以重新分配食箱。","charter",2.55)
	place(k,"wick",p+Vector3(6.77,0,-10.27),PI)
	body(k,p+Vector3(6.77,0,-10.27),0,.62,.62,4.15)
	place(k,"lantern",p+Vector3(5.71,3.71,-10.27))
	for i in 3:
		units.append(p+Vector3(5.42+i*.35,0,-16.4-i*3.7))
	mark(k,"tame",units[0]+Vector3(-1.27,0,-.31),"贴近驮牛","把手里的干枣递到鼻尖，等它低头闻香。","tame",2.67)
	_house(k,p+Vector3(-13.65,0,-6.25),PI*.5,0,"晒坊")
	_prop(k,"preserves",p+Vector3(-15.34,0,-6.25),PI*.5)
	_prop(k,"laundry",p+Vector3(-13.88,0,-9.23),0)
	memory(k,"fruit_note",p+Vector3(-13.14,0,-6.25),"叶上的手印","最上面的青叶有三道拇指印。怕孩子咬到核，装箱前每片都要捏一遍。")
	_house(k,p+Vector3(13.43,0,-8.32),-PI*.5,2,"换轴铺")
	_prop(k,"repair",p+Vector3(14.93,0,-8.32),-PI*.5)
	place(k,"wheel",p+Vector3(14.28,.43,-10.36),-.12)
	place(k,"wheel",p+Vector3(14.42,.43,-10.32),-.12)
	body(k,p+Vector3(14.33,0,-10.33),0,.47,.92,.92)
	memory(k,"pin_note",p+Vector3(13.04,0,-8.32),"一短一长的楔","上坡缺半寸，入夜又涨回来。老匠把湿楔搁在火边，只给冷轴装干的。")
	_house(k,p+Vector3(-22.68,0,5.8),PI*.5,1,"留饭堂")
	_prop(k,"meal",p+Vector3(-24.37,0,5.8),PI*.5)
	place(k,"bowl",p+Vector3(-23.96,.751,5.8),PI*.5,1.,false,"delivered")
	memory(k,"chair_note",p+Vector3(-22.53,0,5.8),"靠门的空位","桌角磨得发亮。每晚最后一双筷子都摆在门边，让押箱人进屋就能坐下。")
	_prop(k,"repair",p+Vector3(9.48,0,.12),-PI*.5)
	place(k,"wheel",p+Vector3(9.41,.43,2.03),.14)
	body(k,p+Vector3(9.41,0,2.03),0,.4,.89,.9)
	memory(k,"track_note",p+Vector3(8.07,0,.72),"轮箍上的两道亮边","里轮吃力，外轮要追。拐角处两道沟总比直路深。")
	for i in 2:
		_prop(k,"laundry",p+Vector3(-9.19,0,-19.6-i*3.12),PI*.5)

func _lookout(k: String,p: Vector3) -> void:
	_awning(k,p+Vector3(-.55,0,0),PI*.5)
	_prop(k,"preserves",p,PI*.5)

func _camp() -> void:
	var k:="fair"
	var hub: Vector3=R.SITE[k]
	# 各摊朝向集心，在两条岔道外侧分出短巷。
	for i in 4:
		var a: float=[-1.03,-.48,2.58,3.12][i]
		var z:=Basis(Vector3.UP,a).z
		var p:=hub-z*14.21
		_awning(k,p,a)
		_prop(k,["preserves","laundry","repair","steamer"][i],p,a)
		if i==0: memory(k,"fair_note",p+z*1.54,"半包换一包","晚集散了，余下一半的果脯不称钱。送到风笛馆，换一囊热水。")
		if i==3: mark(k,"trade",p+z*1.56,"临香集 · 热汤","用半包果脯换一壶滚汤，替队员暖手。","heat")

func _inn(k: String,angle: float,variant: int,title: String,function: String,line: String) -> void:
	var basis:=Basis(Vector3.UP,angle)
	var p: Vector3=R.SITE[k]-basis.z*16.45
	_house(k,p,angle,variant,title)
	_prop(k,["steamer","preserves","repair","ledger"][variant],p+basis*Vector3(0,0,-1.71),angle)
	_prop(k,"bench",p+basis*Vector3(-2.986,0,.18),angle+PI*.5)
	place(k,"bowl",p+basis*Vector3(-2.986,.396,.18),angle)
	_prop(k,"chest",p+basis*Vector3(3.07,0,-.84),angle)
	mark(k,k+"_use",p+basis.z*.025,title+" · "+function,line,["heat","preserve","repair","sign"][variant],2.22)
	memory(k,k+"_note",p+basis*Vector3(2.82,0,.93),["热石上的盐花","翻面的小布签","缠草绳的轮子","风哨的孔"][variant],line)

func _inns() -> void:
	_inn("amber",.17,0,"蜜石馆","灶膛回温","陶灶边的石头析出一层白霜。趁石头还暖，塞一块在饭箱下。")
	_inn("reed",-.79,1,"芦雪馆","补一包枣","山顶落雪后，口袋布签翻到红面。守夜人隔路也认得出热食。")
	_inn("cloud",PI,2,"叠云馆","紧绳整队","给木轮裹上草绳，过湿桥时就不再打滑。旧绳挂在最靠风的木钉上。")
	_inn("whistle",2.65,3,"风笛馆","抄录灯记","最细的孔专给小风。笛声若断两次，末车就该跟上来了。")
	var k:="home"
	var p: Vector3=R.SITE[k]
	_house(k,p+Vector3(0,0,-14),0,2,"晚碗席")
	_prop(k,"meal",p+Vector3(0,0,-15.32))
	place(k,"bowl",p+Vector3(0,.751,-14.89),0,1.,false,"delivered")
	_prop(k,"bench",p+Vector3(-2.03,0,-15.31),PI*.5)
	_prop(k,"bench",p+Vector3(2.03,0,-15.31),PI*.5)
	mark(k,"deliver",p+Vector3(0,0,-13.68),"晚碗村 · 添最后一碗","把箱盖掀开。桌上每一双筷子都还等着你。","deliver",2.63)
	_house(k,p+Vector3(15,0,.5),-PI*.5,1,"归箸舍")
	_prop(k,"steamer",p+Vector3(16.52,0,.37),-PI*.5)
	memory(k,"home_note",p+Vector3(14.4,0,.37),"留给归途的热灶","最后一锅是留给回程的。碗底那颗整枣，是给牵牛人的谢礼。")
	_lookout(k,p+Vector3(-15,0,6))
	for j in 4:
		var pos:=p+Vector3(5.24+j*4.81,0,-6.34)
		_prop(k,"wick",pos,PI)
		place(k,"lantern",pos+Vector3(-1.056,3.711,0),0,1.,false,"delivered")

func _outer() -> void:
	var fixtures:=[
		["kiln",2.85,"repair","窑火熄前","车轴尾端有一圈黏土。进窑前把缝隙塞满，山里的潮气就钻不进去。"],
		["dyke",-.69,"laundry","潮尺上的绳结","最上面一结是去年的水印，晾枣人把竹架又垫高了一掌。"],
		["salt",2.07,"steamer","封口的石盐","盖沿黏着一圈碎盐。热气把它化成泥，走到北口时恰好成了一道封。"],
		["ford",.97,"ledger","水声里的路引","图角拾起的那条旧线，正好从主桥的拱底穿过去。"]
	]
	for v in fixtures:
		var k: String=v[0]
		var basis:=Basis(Vector3.UP,v[1])
		var p: Vector3=R.SITE[k]-basis.z*12.82
		_awning(k,p,v[1])
		_prop(k,v[2],p,v[1])
		memory(k,k+"_note",p+basis.z*1.69,v[3],v[4])
	for id in R.SEAMS:
		var q: Array=R.SEAMS[id]
		var point: Vector3=q[0]-q[1]*10
		mark(id,"border_"+id,point,R.TITLE[id],"关外暂歇。可以从这里循路回到回灯坪。","border",3.15)

func obstacle(p: Vector3,radius:=.37) -> bool:
	for k in solids:
		var hub: Vector3=R.SITE[k]
		if absf(p.y-hub.y)>4 or absf(p.x-hub.x)>44 or absf(p.z-hub.z)>44: continue
		for col in solids[k]:
			var rel: Vector3=p-col.p
			if rel.y+1.89<col.bottom or rel.y>=col.h+col.bottom: continue
			var dx:=maxf(absf(rel.dot(col.x))-col.width*.5,0.0)
			var dz:=maxf(absf(rel.dot(col.z))-col.depth*.5,0.0)
			if dx*dx+dz*dz<radius*radius: return true
	return false

func build_bodies(holder: Node3D,k: String) -> void:
	var group:=StaticBody3D.new()
	group.name="34_beams"
	group.collision_layer=2
	group.collision_mask=0
	holder.add_child(group)
	for col in solids[k]:
		var collider:=CollisionShape3D.new()
		var shape:=BoxShape3D.new()
		shape.size=Vector3(col.width,col.h,col.depth)
		collider.shape=shape
		collider.position=col.p+Vector3.UP*(col.bottom+col.h*.5)
		collider.rotation.y=col.yaw
		group.add_child(collider)
