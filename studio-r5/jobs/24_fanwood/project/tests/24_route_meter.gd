extends RefCounted
## 一条无向路只建一份刻度。每个折线小段单独从零起算，绝不把拐角两边的余数拼起来。
const UNIT:=0.50
const MAX_STEP:=0.20
const MAX_OFFSET:=1.0
const MAX_Y:=0.12

var cells:Dictionary={}
var ledger:=PackedStringArray()
var raw_cells:=0
var _road:=-1
var _segment:=-1
var _origin:=Vector3.ZERO
var _axis:=Vector3.ZERO
var _limit:=0.0
var _radius:=0.0
var _direction:=1
var _start:=NAN
var _end:=NAN
var _previous:=Vector3.INF

func begin(id:int,segment:int,a:Vector3,b:Vector3,forward:bool,half_width:float,usable:float) -> void:
	close()
	_road=id
	_segment=segment
	_origin=a
	_axis=a.direction_to(b)
	_limit=minf(a.distance_to(b),usable)
	_radius=minf(MAX_OFFSET,half_width-.32)
	_direction=1 if forward else -1

func _project(p:Vector3) -> float:
	var v:=p-_origin
	var s:=v.dot(_axis)
	if s<0.0 or s>_limit: return NAN
	var delta:=v-_axis*s
	if absf(delta.y)>MAX_Y or Vector2(delta.x,delta.z).length()>_radius: return NAN
	return s

func step(a:Vector3,b:Vector3) -> void:
	# 调用方先验过世界边界、脚下三角面、身位胶囊和物理步长。
	if _segment<0: return
	if _previous!=a: _flush()
	_previous=b
	var x:=_project(a)
	var y:=_project(b)
	if not is_finite(x) or not is_finite(y) or a.distance_to(b)>MAX_STEP or (y-x)*_direction<0.0:
		_flush()
		return
	if not is_finite(_start): _start=x
	_end=y

func _flush() -> void:
	if not is_finite(_start): return
	var lo:=ceili(minf(_start,_end)/UNIT)
	var hi:=floori(maxf(_start,_end)/UNIT)
	_start=NAN
	_end=NAN
	if lo>=hi: return
	# 只有一次连续、同向实走完整跨过两端的半米格才入账。保留半开区间以便脱机重算。
	ledger.append("%d,%d,%d"%[_segment,lo,hi])
	raw_cells+=hi-lo
	var flag:=1 if _direction==1 else 2
	for i in range(lo,hi):
		var key:=Vector3i(_road,_segment,i)
		cells[key]=int(cells.get(key,0))|flag

func close() -> void:
	_flush()
	_segment=-1
	_previous=Vector3.INF

func tally() -> Dictionary:
	close()
	# 四列依次为路表正向、路表反向、并集、交集，单位为半米格。
	var totals:Dictionary={}
	for key:Vector3i in cells:
		var mask:int=cells[key]
		var counts:Vector4i=totals.get(key.x,Vector4i.ZERO)
		totals[key.x]=counts+Vector4i(mask&1,(mask&2)>>1,1,int(mask==3))
	return totals
