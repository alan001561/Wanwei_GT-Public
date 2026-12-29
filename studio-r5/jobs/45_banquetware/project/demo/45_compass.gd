extends RefCounted
## 演示层的行程选择。总图、转折指示和循灯用同一份实测路网。
const DEST := ["","A","B","C","D","E","F","rs","W_rest","T_rest","P_rest","N_rest","D44_45_turn","D40_45_turn","return"]
const TITLES := ["跟随菜品","听汤灶","叠笼灶","翻玉灶","照炭灶","抱瓮灶","凝露灶","环宴楼",
	"西洄渡","东洄渡","晒瓷埠","笋泉驿","西口","北口","双灯归处"]
const STATIONS := {"board":"备料案","hearth":"灶口","plate":"瓷台","table":"合席桌","return":"双灯归处"}
var nav
var service
var choice := 0
var last_tag := ""
var trail := PackedVector3Array()
var remaining := 0.
var next := Vector3.ZERO
var destination := Vector3.ZERO
var title := ""
var last := Vector3.INF
var pivot := false
var cursor := 0
var story := -1
var start_point:=Vector3.ZERO
var tail:=PackedFloat32Array()

func build(routes, meal):
	nav=routes
	service=meal

func clear():
	choice=0
	story=-1
	last_tag=""

func select(n: int):
	clear()
	choice=posmod(n,DEST.size())

func goal() -> String:
	if story>=0:
		return "story_"+str(story)
	if choice>0:
		return DEST[choice]
	var kind: String=service.NEXT[service.stage]
	if kind=="table":
		return "table_"+str(service.index)
	if kind=="return":
		return kind
	return service.kitchen().hub+"_"+kind

func first_unread():
	var first:=posmod(story+1,12)
	# 已读完时仍可逐件回看。先撤下其他目的地，避免路标和旧物同时写入旅程。
	select(0)
	for j in 12:
		var i:=posmod(first+j,12)
		if not (int(service.read_bits)&(1<<i)):
			story=i
			return
	story=first

func _route(p:Vector3,steps:PackedVector3Array):
	start_point=p
	cursor=0
	trail=steps
	if trail.is_empty():
		trail.append(destination)
	tail.resize(trail.size())
	tail[-1]=0.
	for i in range(trail.size()-2,-1,-1):
		tail[i]=tail[i+1]+trail[i].distance_to(trail[i+1])

func bend() -> float:
	if cursor+1>=trail.size():
		return 0.
	var prev:Vector3=trail[cursor-1] if cursor else start_point
	var a:=Vector2(next.x-prev.x,next.z-prev.z).normalized()
	var b:=Vector2(trail[cursor+1].x-next.x,trail[cursor+1].z-next.z).normalized()
	return a.dot(b)

func update(p: Vector3,force:=false):
	var tag := goal()
	if not force and tag==last_tag and last.distance_squared_to(p)<.025*.025:
		return
	last=p
	destination=nav.coords[tag]
	if story>=0:
		title=service.layout.stories[story].title
	elif choice:
		title=TITLES[choice]
	else:
		title=STATIONS[service.NEXT[service.stage]]
		if service.stage==service.Stage.CARRIED:
			title+=" · %d"%(service.index%4+1)
	var refresh:=tag!=last_tag or trail.is_empty() or cursor>=trail.size()
	if not refresh:
		var prev:Vector3=trail[cursor-1] if cursor else start_point
		refresh=p.distance_to(Geometry3D.get_closest_point_to_segment(p,prev,trail[cursor]))>3.11
	if force or refresh:
		_route(p,nav.path_from(p,tag))
		last_tag=tag
	while cursor+1<trail.size() and p.distance_to(trail[cursor])<.29:
		cursor+=1
	next=trail[cursor]
	# 首席保留端碗出双柱的已验转折。过线后再转到各自挂点。
	if not choice and story<0 and service.kitchen_index==0 and service.stage==service.Stage.CARRIED:
		if p.x < -2.32 and p.x>=-9.5 and p.z < -4.02 and p.z > -6.96 and absf(p.y)<.2:
			next=Vector3(-5.51,0.,-3.21)
			if trail[0]!=next:
				_route(p,PackedVector3Array([next,destination]))
		elif p.x>=-9.5 and p.z>=-4.02 and p.distance_to(destination)<13.0 and nav.clean_line(p,destination):
			next=destination
			cursor=trail.size()-1
	remaining=p.distance_to(next)+tail[cursor]
	pivot=next.distance_to(destination)>.072
