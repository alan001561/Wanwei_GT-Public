extends RefCounted
## 可由宿主人形控制器驱动。各状态只产生位姿和握点，不占用宿主输入。

signal notice(text: String)
signal end_requested
signal mode_changed(mode: String)

var district
var mode:="walk"
var current: Dictionary={}
var foot:=Vector3.ZERO
var hand:=Vector3.ZERO
var origin:=Vector3.ZERO
var heading:=Vector3.FORWARD
var ratio:=0.0
var direction:=1.0
var duration:=0.0
var frozen:=false
var returning:=false
var pause_on_blur:=false
var pose:="walk"
var call_from:=0.0
var landing:=Vector3.ZERO
var diverted:=false
const TOE_CLEARANCE:=.017
const ALIGNED:=.18
var entry:=Vector3.ZERO
var approach_duration:=0.
var approach_progress:=0.

func _init(zone) -> void:
	district=zone

func busy() -> bool:
	return mode!="walk"

func hint() -> String:
	match mode:
		"zip":
			if returning:
				return "E 沿索退回" if frozen else "正在收索    X 急停"
			if frozen:
				return "E 继续滑行    X 收索退回"
			return "X 急停"
		"climb","lower":
			return "折返回起点" if returning else "X 沿索退回"
		"lift","call":
			return "吊篮靠岸中" if returning else "X 回到原处"
		"curd":return "正等豆花醒来    X 暂停点卤"
		"rest":return "听水歇脚    E 起身"
		"work":return "手边的活计    X 放下"
	return ""

func _mode(next: String) -> void:
	mode=next
	mode_changed.emit(next)

func begin(position: Vector3,can_approach:=Callable()) -> bool:
	if pause_on_blur:
		return false
	if busy():
		if mode=="zip" and frozen:
			frozen=false
			district.cue.emit("hook",foot)
			return true
		if mode=="rest":
			_finish(true)
			return true
		return false
	var row: Dictionary=district.nearest(position)
	if row.is_empty():
		return false
	var boarding: bool=row.kind=="zip" or (row.kind=="lift" and int(district.book.values.basket_low)==row.index)
	if row.kind in ["climb","lower"]:
		boarding=district.book.marked("ropes",row.index)
	if boarding and can_approach.is_valid() and not can_approach.call(row.position):
		notice.emit("前面没有安全的落脚处。绕到绳桩或绞架正前方再试。")
		return true
	current=row
	origin=position
	# 物理静置时脚底可能比三角面低几分之一毫米。沿原地面高度接入动作，取消也复用此点。
	var support: float=district.floor_height(position)
	if is_finite(support) and absf(position.y-support)<.08:
		origin.y=support+TOE_CLEARANCE
	entry=origin
	approach_duration=0.
	approach_progress=0.
	var anchor: Vector3=row.position+Vector3.UP*TOE_CLEARANCE
	if boarding and origin.distance_to(anchor)>ALIGNED:
		entry=anchor
		approach_duration=origin.distance_to(anchor)*.37
	foot=origin
	hand=origin+Vector3.UP*1.26
	heading=Vector3.FORWARD
	direction=1.
	returning=false
	pause_on_blur=false
	frozen=false
	ratio=0.
	match row.kind:
		"return":
			end_requested.emit()
			return true
		"climb","lower":
			if not district.book.marked("ropes",row.index):
				notice.emit(district.transact(row))
				return true
			landing=district.rope_landing(row.index)
			diverted=landing.distance_to(district.point(district.atlas.action_paths[row.index].end))>.12
			duration=[14.22,15.78,15.46][row.index]+(.42 if diverted else 0.)
			_mode(row.kind)
			district.cue.emit("hook",foot)
		"zip":
			duration=16.8
			district.set_slider(0.)
			_mode("zip")
			district.cue.emit("hook",foot)
		"lift":
			call_from=district.station
			if int(district.book.values.basket_low)!=row.index:
				duration=6.4
				_mode("call")
			else:
				duration=11.9
				_mode("lift")
			district.cue.emit("chime",foot)
		"rest":
			duration=1.88
			_mode("rest")
			notice.emit(district.transact(row))
		"hut":
			if row.index==5 and not district.book.values.curd:
				duration=2.86
				_mode("curd")
				district.cue.emit("splash",foot)
			elif not district.book.marked("rooms",row.index) or (row.index==0 and district.book.values.curd and not district.book.values.served):
				duration=.924
				_mode("work")
				district.cue.emit("hook",foot)
			else:
				notice.emit(district.transact(row))
		_:
			notice.emit(district.transact(row))
	return true

func cancel() -> void:
	if not busy() or pause_on_blur:
		return
	if mode=="zip" and not frozen:
		frozen=true
		notice.emit("收索已停。松闸后继续退回。" if returning else "滑梭已扣住。可以松闸，或逆索回到出发台。")
		district.cue.emit("hook",foot)
		return
	if returning:
		return
	if mode in ["work","curd","rest"]:
		_finish(false)
		return
	frozen=false
	returning=true
	direction=-1.
	district.cue.emit("hook",foot)

func blur() -> void:
	pause_on_blur=true
	if mode=="zip":
		frozen=true

func resume() -> void:
	pause_on_blur=false

func interrupt() -> void:
	current={}
	pose="walk"
	ratio=0.
	direction=1.
	duration=0.
	approach_duration=0.
	approach_progress=0.
	call_from=0.
	diverted=false
	returning=false
	frozen=false
	pause_on_blur=false
	_mode("walk")
	district.set_lift(float(district.book.values.basket_low))
	district.set_slider(0.)
	district.parts.filled.visible=district.book.values.water

func _board(dock: Vector3,seat: Vector3,s: float) -> Vector3:
	# 先从绞架外侧跨过立柱所在的横断面，再转向篮心。上、下篮共用同一条可逆的弧线。
	var u:=smoothstep(0.,1.,s)
	var corner:=Vector3(seat.x-.68,dock.y+.19,dock.z-.26)
	return dock.lerp(corner,u).lerp(corner.lerp(seat,u),u)

func approaching() -> bool:
	return busy() and approach_duration>0. and ratio<=0. and (direction<0. or approach_progress<1.)

func update(dt: float) -> Vector3:
	if not busy() or pause_on_blur or frozen:
		return foot
	if approaching():
		# 手还没握住承重件时，先走到握位。反向收索到零后，按同一路径退回初始脚点。
		approach_progress=clampf(approach_progress+direction*dt/approach_duration,0.,1.)
		pose="walk"
		heading=direction*(entry-origin).normalized()
		foot=origin.lerp(entry,smoothstep(0.,1.,approach_progress))
		hand=foot+Vector3.UP*1.26
		district.travel_pose.emit(pose,ratio,foot,hand)
		if direction<0. and approach_progress<=0.:
			_finish(false)
		return foot
	ratio=clampf(ratio+direction*dt/duration,0.,1.)
	var place: Dictionary=district.atlas
	match mode:
		"climb","lower":
			var route: Dictionary=place.action_paths[current.index]
			var u:=ratio if mode=="climb" else 1.-ratio
			var lo: Vector3=district.point(route.start)+Vector3.UP*TOE_CLEARANCE if mode=="lower" else entry
			var hi: Vector3=landing+Vector3.UP*TOE_CLEARANCE if mode=="climb" else entry
			var t:=clampf((u-.053)/.854,0.,1.)
			var part: Vector3=district.path_point(route.knots,t)+Vector3.UP*TOE_CLEARANCE
			heading=Vector3.FORWARD
			if u<=.053:
				pose="grip"
				foot=lo.lerp(part,smoothstep(0.,.053,u))
			elif u<.907:
				pose="climb"
				foot=part+Vector3(.069*sin(t*TAU*33.),.046*sin(t*TAU*66.),0)
			else:
				pose="vault"
				var f:=clampf((u-.907)/.093,0.,1.)
				if diverted:
					# 先蹬上双桩之间的岩沿，留够肩宽，再从长凳侧面转入平台。
					var through: Vector3=district.point(route.head)+Vector3.FORWARD*.891
					var side:=Vector3(landing.x,through.y,through.z)
					foot=part.lerp(through,smoothstep(.137,.513,f))
					foot=foot.lerp(side,smoothstep(.477,.793,f))
					foot=foot.lerp(hi,smoothstep(.758,1.,f))
					foot.y=lerpf(part.y,hi.y,smoothstep(0.,.277,f))+.192*sin(PI*clampf(f/.501,0.,1.))
				else:
					var lift:=smoothstep(0.,.49,f)
					var sweep:=smoothstep(.321,1.,f)
					foot=part.lerp(hi,sweep)
					foot.y=lerpf(part.y,hi.y,lift)+.218*sin(PI*f)
			hand=district.path_point(route.cable,clampf(t+.002,0,1))
		"zip":
			pose="zip"
			var t:=smoothstep(.056,.944,ratio)
			district.set_slider(t)
			hand=district.path_point(place.zip.line,t)-Vector3.UP*.443
			# 出梭首先蹬离石沿、屈膝前摆，待脚跟越过岩唇后再垂落。握点始终在梭车横杆。
			var launch: Vector3=district.point(place.zip.base)
			var forward: Vector3=(district.point(place.zip.head)-launch)*Vector3(1.,0.,1.)
			var push:=1.-smoothstep(.94,3.23,forward.length()*t)
			var ride:=hand-Vector3.UP*1.75+(forward.normalized()*.84+Vector3.UP*.32)*push
			if ratio<.056:
				foot=entry.lerp(ride,smoothstep(0.,.056,ratio))
			elif ratio>.944:
				foot=ride.lerp(district.point(place.zip.end)+Vector3.UP*TOE_CLEARANCE,smoothstep(.944,1.,ratio))
			else:
				foot=ride
			heading=Vector3.BACK
		"lift","call":
			var t:=smoothstep(.087,.913,ratio)
			var level:=lerpf(call_from,1.-call_from,t)
			district.set_lift(level)
			district.parts.filled.visible=district.book.values.water or (mode=="lift" and current.index==0 and ratio>.091)
			var seat: Vector3=district.point(place.hoist.high).lerp(district.point(place.hoist.low),level)+Vector3.UP*.187
			if mode=="lift":
				pose="lift"
				var out: Vector3=district.point(place.hoist.end if current.index==0 else place.hoist.start)+Vector3.UP*TOE_CLEARANCE
				foot=_board(entry,seat,ratio/.087) if ratio<.087 else _board(out,seat,(1.-ratio)/.087)
				hand=seat+Vector3(.431,1.152,.431)
			else:
				pose="crank"
				hand=district.parts.wheel.position+district.SHIFT+Vector3(.738,.37*cos(ratio*22.),.37*sin(ratio*22.))
		"curd","work":
			pose="curd" if mode=="curd" else "work"
			var hut: Dictionary=place.huts[current.index]
			heading=Basis(Vector3.UP,deg_to_rad(float(hut.angle)))*Vector3.FORWARD
			var base: Vector3=origin+heading*.641+Vector3.UP*1.029
			hand=base+Vector3(.155*cos(TAU*ratio*3.),.168*sin(PI*ratio),.142*sin(TAU*ratio*3.))
		"rest":
			pose="rest"
			hand=origin+Vector3.UP*.659
	district.travel_pose.emit(pose,ratio,foot,hand)
	if direction>0 and ratio>=1.:
		_finish(true)
	elif direction<0 and ratio<=0. and approach_duration<=0.:
		foot=origin
		_finish(false)
	return foot

func _finish(ok: bool) -> void:
	if ok:
		match mode:
			"lift","curd","work":notice.emit(district.transact(current))
			"call":
				district.book.values.basket_low=(current.index==1)
				district.set_lift(float(current.index))
				district.cue.emit("chime",foot)
				notice.emit("吊篮已靠岸。再握绞盘即可随篮出发。")
			"zip":
				notice.emit("抵达梭尾。往东沿归渡，吊篮在瀑脚等你。")
				district.cue.emit("hook",foot)
			"climb","lower":
				district.cue.emit("hook",foot)
				notice.emit("蹬上岩台，绳子留在了石桩上。")
	else:
		district.set_lift(float(district.book.values.basket_low))
		district.parts.filled.visible=district.book.values.water
		district.set_slider(0.)
		notice.emit("已稳稳站回原处。")
	pose="walk"
	returning=false
	frozen=false
	_mode("walk")
