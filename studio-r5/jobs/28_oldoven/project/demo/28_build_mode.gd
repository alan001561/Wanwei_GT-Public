extends RefCounted

const Frame=preload("res://districts/glass_deep/28_oldoven/craft/28_joinery.gd")
const Routes=preload("res://districts/glass_deep/28_oldoven/land/28_routes.gd")
const SUGGESTED:=[Vector3(-10,-228,4082),Vector3(30,-228,4082),Vector3(-54,-228,4118)]
var district
var active:=false
var guided:=true
var snapped:=true
var upper:=false
var index:=0
var turn_index:=0
var free_angle:=0.
var reach:=2.968
var selected_pad:=0
var plan:Dictionary={}
var cursor:=Vector3.ZERO
var origin:=Vector3.ZERO
var reclaim_serial:=0
var armed:=0.
var cycle:=0
var current_target:=0
var _changed:=true
var _cache:=[]

func _init(module) -> void:
	district=module

func enter(feet:Vector3,front:Vector3,station:="") -> String:
	if not district.frame.supplied:return "先向入口的双轮谷车借材料"
	active=true
	turn_index=0
	free_angle=0.
	index=0
	upper=false
	guided=district.frame.ready_oven().is_empty()
	snapped=true
	selected_pad=0
	origin=feet+front*reach
	if station.begins_with("28_oldoven_site_"):
		var part:=int(station.trim_prefix("28_oldoven_site_"))
		if part in [0,1,2]:origin=SUGGESTED[part]
	elif Routes.site(origin)<0:
		for point in SUGGESTED:
			if point.distance_to(feet)<8.1:origin=point
	_changed=true
	update(feet,front,0.)
	return "先安木台，再砌墙、盖棚和落灶" if guided else "转向选址，滚轮挑构件"

func leave() -> void:
	active=false
	# 历史图样仍可能在上一帧的确认队列中，保留版本号以便拒绝重放。
	plan={}
	armed=0.
	selected_pad=0
	current_target=0
	district.construct.hide_preview()

func manual() -> void:
	guided=false
	selected_pad=0
	armed=0.
	cycle=0
	_changed=true

func select(offset:int) -> void:
	manual()
	index=posmod(index+offset,28)

func toggle_guide(feet:Vector3,front:Vector3) -> void:
	if guided:manual()
	else:
		guided=true
		snapped=true
		origin=feet+front*reach
		selected_pad=0
		_changed=true

func rotate() -> void:
	manual()
	if snapped or index not in Frame.BASE+Frame.FIT:turn_index=posmod(turn_index+1,4)
	else:free_angle=wrapf(free_angle+PI/12.,-PI,PI)

func mode() -> void:
	manual()
	snapped=not snapped
	free_angle=turn_index*PI*.5

func layer() -> void:
	manual()
	upper=not upper

func adjust(amount:float) -> void:
	manual()
	reach=clampf(reach+amount,1.,6.47)

func update(feet:Vector3,front:Vector3,delta:float) -> void:
	if not active:return
	armed=maxf(0.,armed-delta)
	var state:=[feet,front,district.frame.revision,cycle]
	if not _changed and state==_cache:return
	_cache=state
	_changed=false
	var frame=district.frame
	cursor=feet+front*reach
	var ground:float=district.contact.pick_floor(cursor+Vector3.UP*3.76,true)
	if is_finite(ground):cursor.y=ground+(.28 if not upper else 3.43)
	var a:=turn_index*PI*.5
	if guided:
		if Routes.site(origin,.5)<0 or feet.distance_to(origin)>9.8:origin=cursor
		plan=frame.guided(origin,feet,selected_pad)
		if plan.has("record"):
			index=plan.record.kind
			a=plan.record.yaw
	else:
		var pad:Dictionary=frame.closest_pad(cursor)
		var ref:=0
		if index not in Frame.BASE and not pad.is_empty():
			ref=pad.uid
			a+=pad.yaw
		if not snapped and index in Frame.BASE+Frame.FIT:a=free_angle
		plan=frame.plan(index,cursor,a,snapped,ref,feet)
	district.construct.show_preview(plan,cursor,index,a)
	var pick:=[]
	for r in frame.records:
		var mark:Vector3=r.at
		if r.kind in Frame.SIDE:mark+=Frame.turn(Vector3(0,0,-1.85),r.yaw)
		if mark.distance_to(cursor)<3.88 and r.at.distance_to(feet)<10.43:pick.append([mark.distance_squared_to(cursor),r.uid])
	pick.sort_custom(func(x,y):return x[0]<y[0] if x[0]!=y[0] else x[1]>y[1])
	current_target=0 if pick.is_empty() else pick[cycle%pick.size()][1]

func submit(feet:Vector3,front:Vector3) -> Dictionary:
	update(feet,front,0.)
	if not plan.get("ok",false):return Frame.fail(plan.get("message","请先选址"))
	var result:Dictionary=district.build_plan(plan,feet)
	if not result.ok:return result
	_changed=true
	if guided:
		if result.record.kind in Frame.BASE:selected_pad=result.record.uid
		if result.record.kind==18:
			leave()
			return result
	update(feet,front,0.)
	return result

func reclaim(feet:Vector3) -> Dictionary:
	if current_target<=0:return Frame.fail("靠近想回收的构件")
	if armed<=0. or current_target!=reclaim_serial:
		armed=2.
		reclaim_serial=current_target
		return Frame.fail("再按一次，回收"+Frame.NAMES[district.frame.by_id(current_target).kind])
	var answer:Dictionary=district.salvage(current_target,feet)
	armed=0.
	_changed=true
	return answer
