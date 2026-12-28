extends RefCounted

# 演示层的路引。只给方向和距离，不代玩家移动，不影响存档内的制酿进度。
const PREFIX := "17_glassvine/"
const O := Vector3(-4096,-228,-4096)
const GOALS := ["顺着手中食材", "桥头长案", "琥日压坊", "月返醋楼", "归途石", "西口", "东口", "南口"]
const STAGES := ["采果","压汁","选饮","分杯"]
const PICK_NAMES := ["青露","霞转","紫蜜"]
const SEASON := ["原味","岩蜜","薄盐","泉薄荷"]
var marks:Dictionary={}
var legs:Dictionary={}
var chosen:=0
var backtrack:=""
var juice_path:=0
var basket_side:=-1

func configure(d) -> void:
	for row in d.anchors():
		marks[row.id]=row.position-O
	for id in d.PORTS:
		var path:=PackedVector3Array()
		path.append(Vector3.ZERO)
		for raw in d.layout.routes[id]:path.append(Vector3(raw[0],raw[1],raw[2]))
		legs[id]=path

func picked_at(d,index:int) -> void:
	# 左右架分别指向同侧金窗。离开果架、走过桥中线时保留这一选择。
	basket_side=1 if d.span.fruit_sites[index].x>0. else -1

func save_view() -> Dictionary:
	return {"side":basket_side,"goal":chosen,"port":backtrack,"juice":juice_path}

func _route_number(value,lo:int,hi:int) -> bool:
	# JSON 读回的编号为浮点。先排除小数、字符串和越界值，再转为整数索引。
	return (value is float or value is int) and is_finite(float(value)) and value>=lo and value<=hi and value==floorf(value)

func restore_view(d,data) -> void:
	var route:Dictionary=data if data is Dictionary else {}
	chosen=0
	juice_path=0
	backtrack=""
	basket_side=-1
	if _route_number(route.get("side"),-1,1) and route.side!=0:
		basket_side=int(route.side)
	elif d.brew.s.stage=="fruit":
		# 老档未记路引，优先找相同熟度下刚剪过的那一架。
		var last_cut:=0.
		for i in d.span.fruit_sites.size():
			if d.brew.s.picked[i]>last_cut and d.brew.GRADE_BY_RACK[i]==d.brew.s.grade:
				last_cut=d.brew.s.picked[i]
				picked_at(d,i)
	if _route_number(route.get("goal"),0,GOALS.size()-1):chosen=int(route.goal)
	if d.brew.s.stage=="juice" and _route_number(route.get("juice"),0,2):juice_path=int(route.juice)
	if route.get("port") is String and legs.has(route.port):backtrack=route.port

func cycle(d) -> String:
	if d.brew.s.stage=="juice" and backtrack=="":
		juice_path=(juice_path+1)%3
		chosen=0
		if juice_path==0:return "回木榨取新鲜果饮"
		var vat:int=2*d.brew.s.press+juice_path-1
		return ("底窖" if juice_path==1 else "上廊")+" · "+str(d.brew.CELLARS[vat])
	chosen=(chosen+1)%GOALS.size()
	backtrack=""
	return GOALS[chosen]

func turn_back(port:String) -> void:
	chosen=0
	backtrack=port

func room(p:Vector3) -> String:
	if p.length_squared()>148.*148.:
		if p.x< -100. and p.z< -30.:return "松烟栈"
		if p.z>432.:return "暖石坡"
		return "回流道" if p.x>0 else "西侧藤径"
	if p.y< -7.:
		if p.z> -29. and p.z< -15. and absf(p.x)>10. and absf(p.x)<27.:
			return "回声泉舍" if p.x<0. else "补坛窑"
		return "双峡水巷"
	if p.z< -72. and p.z> -98. and absf(p.x)>6. and absf(p.x)<30.:
		return ("琥日压坊" if p.x<0. else "月返醋楼")+(" · 上廊" if p.y>4.2 else "")
	if p.z>6. and p.z<23. and absf(p.x)>14.5 and absf(p.x)<35.5:
		return "岩蜜灶房" if p.x<0. else "晾藤织棚"
	if p.z<=-60.:return "树脂窗庭"
	if p.z< -8. and p.z> -60.:
		if absf(p.x)<6.:return "双峡藤桥"
		return "绕根坡"
	return "琥藤酿谷"

func stage_index(s:Dictionary) -> int:
	match s.stage:
		"empty":return 0
		"fruit","pressing":return 1
		"fresh","vinegar","serving":return 3
	return 2

func action(d,e:Dictionary) -> String:
	if e.is_empty():return ""
	var s:Dictionary=d.brew.s
	var i:int=e.index
	match e.kind:
		"pick":
			if s.stage!="empty":return ""
			if s.picked[i]>0.:return "这一枝剪过了"
			return "采一串"+PICK_NAMES[d.brew.GRADE_BY_RACK[i]]
		"press":
			if s.stage=="juice" and s.press==i:return "装鲜饮　·　用路引选醋窖"
			if s.stage=="fruit":return "压出第一碗汁"
			if s.stage=="pressing":return ""
			return "看木榨"
		"vat":
			if s.stage=="juice":return "封坛酿醋　·　"+e.title
			if s.stage=="ready" and s.vat==i:return "开坛取醋"
			return "看窖温　·　"+e.title
		"serve":return "给桥头添一杯" if s.stage in ["fresh","vinegar"] else "看看长案"
		"return":return "保存并结束本趟旅程"
		"endpoint":return "沿原路折返"
		"story":return "细看　"+e.title
		"loom":return "换一面桌旗"
		"spice":return "添"+SEASON[i]
	return e.title

func _point(at:Vector3,title:String,detail:="") -> Dictionary:
	return {"at":at,"title":title,"detail":detail}

func _road(p:Vector3,id:String,returning:bool) -> Dictionary:
	var path:PackedVector3Array=legs[id]
	var best:=INF
	var index:=0
	for i in path.size():
		var diff:=p.distance_squared_to(path[i])
		if diff<best:
			index=i
			best=diff
	var next:=clampi(index+(-2 if returning else 2),0,path.size()-1)
	var left:=p.distance_to(path[next])
	if returning:
		for j in range(next,0,-1):left+=path[j].distance_to(path[j-1])
	else:
		for j in range(next,path.size()-1):left+=path[j].distance_to(path[j+1])
	var name17:="返回桥头" if returning else str({"D16_17":"西口 · 松烟栈","D17_18":"东口 · 回流道","D17_22":"南口 · 暖石坡"}[id])
	var answer:=_point(path[next],name17,"沿路剩余" if best<144. else "先接回岩道")
	answer["remaining"]=maxf(0.,left-(0. if returning else 10.))
	return answer

func _nearest_fruit(d,p:Vector3) -> Dictionary:
	var best:=INF
	var target:=Vector3(-2.52,-.34,-12)
	var grade:=1
	for i in 12:
		if d.brew.s.picked[i]>0.:continue
		var q:Vector3=d.span.fruit_sites[i]
		var gap:=q.distance_squared_to(p)
		if gap<best:
			best=gap
			target=q
			grade=d.brew.GRADE_BY_RACK[i]
	if best==INF:return _point(Vector3(-6.2,0,-3.89),"先到长案坐坐","藤梢正在抽新芽")
	return _point(target,"藤桥采果 · "+PICK_NAMES[grade],"一结青露，二结霞转，三结紫蜜")

func _crossing(p:Vector3,north:bool,title:String) -> Dictionary:
	# 树根、藤桥和水巷在平面上相交。下层按两岸木步和坡脚引路，不能直指楼上。
	if p.z>=-8. or p.z<=-60.:return {}
	if absf(p.x)>43.9 and absf(p.x)<50.1:
		return _point(Vector3(signf(p.x)*47.,0.,-65. if north else -.3),"循根背往北岸" if north else "循根背往南岸",title)
	if p.y>=-3.2 and not (absf(p.x)>=34.99 and absf(p.x)<=41.01):return {}
	if absf(p.x)>41.01:return {}
	if p.z> -27.45 and p.z< -16.53 and absf(p.x)>10.55 and absf(p.x)<26.46:
		return _point(Vector3(signf(p.x)*18.5,-13.5,-14.4),"穿过水巷南门",title)
	var west:=Vector3(-38.,-13.5,-52.)
	var east:=Vector3(38.,-13.5,-14.36)
	var south_step:=Vector3(0,-13.5,east.z)
	var north_step:=Vector3(0,-13.5,west.z)
	if north:
		if p.x>36.8:return _point(Vector3(38.,0,-64.),"沿东坡上北岸",title)
		if p.x< -35. and p.z>west.z+1.:return _point(west,"先走到西坡底",title)
		if p.z< -37. and absf(p.x)>1.1:return _point(north_step,"沿北岸找木步",title)
		if p.z<east.z-1.02 and absf(p.x)<4.:return _point(south_step,"走水巷中间的木步",title)
		return _point(east,"从南岸找东坡",title)
	if p.x< -36.8:return _point(Vector3(-38.,0,-.3),"沿西坡回到桥头",title)
	if p.x>35. and p.z<east.z-1.02:return _point(east,"先走到东坡底",title)
	if p.z> -31. and absf(p.x)>1.1:return _point(south_step,"沿南岸找木步",title)
	if p.z>west.z+1. and absf(p.x)<4.:return _point(north_step,"过木步走到北岸",title)
	return _point(west,"在北岸找西坡",title)

func _door(p:Vector3,wing:float,goal:Dictionary) -> Dictionary:
	var across:=_crossing(p,true,goal.title)
	if not across.is_empty():return across
	if p.z> -60. and p.z< -7. and absf(p.x)<7.:
		return _point(Vector3(0,0,-65.),"先过藤桥",goal.title)
	if p.z>=-7. and absf(p.x)>2.55:
		return _point(Vector3(0,0,-5.),"回到桥面",goal.title)
	if p.z>=-7.:return _point(Vector3(0,0,-65.),"先过藤桥",goal.title)
	if p.z>=-72. and (p.z> -67. or absf(p.x-18.*wing)>3.32):
		return _point(Vector3(wing*18.,0,-69.3),"朝金窗下的拱门走",goal.title)
	if p.z>=-72. and goal.at.y>4.:return _point(Vector3(wing*18.,0,-73.4),"先进南门",goal.title)
	var u:=p.x*wing
	if goal.at.y>4.:
		if p.y<4.9 or (u>25. and p.z> -94.74):
			if u<24.82 and p.z< -73.81:return _point(Vector3(wing*18.,0,-73.36),"先回南门内侧","在墙边找木坡")
			if u<26.18:return _point(Vector3(wing*27.,0,-73.36),"从门边的坡道上楼",goal.title)
			return _point(Vector3(wing*27.,5.2,-95.42),"沿窖坡走到上廊",goal.title)
		if u>18.18:return _point(Vector3(wing*16.25,5.2,-95.08),"沿上廊过窗边",goal.title)
	elif goal.at.z< -86. and p.y<1.:
		if u<22.27 and p.z> -85.:return _point(Vector3(22.92*wing,0,-79.64),"先绕过木榨",goal.title)
		if p.z> -87.3:return _point(Vector3(22.92*wing,0,-88.4),"沿柱外侧向后墙走",goal.title)
	return goal

func _home(p:Vector3,goal:Dictionary) -> Dictionary:
	var u:=absf(p.x)
	var s:=signf(p.x)
	var across:=_crossing(p,false,goal.title)
	if not across.is_empty():return across
	if p.z< -72. and u<30. and (p.y>4. or (u>25.2 and p.z< -73.83)):
		if u<24.8 and p.z> -94.67:return _point(Vector3(21.9*s,5.2,-95.23),"沿上廊找下坡","先走到窗边")
		if u<26.12 and p.z<= -94.53:return _point(Vector3(27.*s,5.2,-95.23),"穿过上廊转角","靠近外墙的木坡")
		return _point(Vector3(27.*s,0,-73.31),"走下木坡",goal.title)
	if p.z< -72. and absf(p.x)>6. and absf(p.x)<30.:
		if p.z< -75.4 and u>20.83:return _point(Vector3(s*22.94,0,-74.3),"绕过木榨",goal.title)
		if u>20.6:return _point(Vector3(s*18.,0,-73.45),"沿墙找到南门",goal.title)
		return _point(Vector3(signf(p.x)*18.,0,-69.),"穿过酿室南门",goal.title)
	if p.z<=-60. and absf(p.x)>2.5:return _point(Vector3(0,0,-64.),"回到藤桥北岸",goal.title)
	if p.z< -8.:return _point(Vector3(0,0,-5.),"沿藤桥回南岸",goal.title)
	if u>10.5 and p.z<1. and p.z>=-8.:return _point(Vector3(s*6.,0,.65),"沿台地绕过旧物",goal.title)
	return goal

func waypoint(d,p:Vector3) -> Dictionary:
	var s:Dictionary=d.brew.s
	if backtrack!="" and p.length()<13.:backtrack=""
	if backtrack!="":return _road(p,backtrack,true)
	if chosen>4:return _road(p,["D16_17","D17_18","D17_22"][chosen-5],false)
	if chosen==4:return _home(p,_point(marks[PREFIX+"return"],"归途石","在此保存并结束"))
	if chosen==1:return _home(p,_point(marks[PREFIX+"feast"],"桥头长案"))
	var wing:=float(basket_side)
	if chosen in [2,3] or s.stage in ["fruit","pressing","juice"]:
		if s.press!=-1:wing=-1. if s.press==0 else 1.
		if chosen in [2,3]:wing=-1. if chosen==2 else 1.
		var id17:="press_0" if wing<0 else "press_1"
		var point:=_point(marks[PREFIX+id17],"琥日压坊" if wing<0. else "月返醋楼","带一串果去压汁")
		if s.stage=="juice":
			if juice_path>0:
				var v:int=s.press*2+juice_path-1
				return _door(p,wing,_point(marks[PREFIX+"vat_"+str(v)],d.brew.CELLARS[v],"在瓮旁封坛，路引可换去处"))
			point.title="木榨边装鲜饮"
			point.detail="按路引键选底窖或上廊酿醋"
		return _door(p,wing,point)
	if s.stage in ["sealing","rest","ready"]:
		wing=-1. if s.vat<2 else 1.
		var label:String=d.brew.CELLARS[s.vat]
		return _door(p,wing,_point(marks[PREFIX+"vat_"+str(s.vat)],label,"开坛带回桥头" if s.stage=="ready" else "可以先去逛逛"))
	if s.stage in ["fresh","vinegar","serving"]:
		return _home(p,_point(marks[PREFIX+"feast"],"回长案分杯","长案在南桥头西侧"))
	if s.served>0 and p.z> -7.:
		return _point(marks[PREFIX+"return"],"到归途石存退","也可再摘一串，随意走走")
	return _nearest_fruit(d,p)
