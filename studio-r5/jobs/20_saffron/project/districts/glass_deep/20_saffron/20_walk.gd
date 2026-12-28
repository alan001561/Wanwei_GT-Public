extends RefCounted
## 按 16 米小格检索同一组三角面。独立于寻址格，负坐标使用 floor。

const CELL := 16.0
const ORIGIN := Vector3(8192,-228,-4096)
var _triangles := {}
var _blocks := {}
var gates := {"D19_20":false,"D20_25":false}

func _cell(x: float,z: float) -> Vector2i:
	return Vector2i(floori(x/CELL),floori(z/CELL))

func _index(table: Dictionary, value: Array, x: float,z: float,xx: float,zz: float) -> void:
	var lo := _cell(x-.002,z-.002)
	var hi := _cell(xx+.002,zz+.002)
	for i in range(lo.x,hi.x+1):
		for j in range(lo.y,hi.y+1):
			var k := Vector2i(i,j)
			if not table.has(k):
				table[k] = []
			table[k].append(value)

func build(index: Dictionary) -> void:
	_triangles.clear()
	_blocks.clear()
	for t in index.floors:
		var ux: float = t[3]-t[0]
		var uz: float = t[5]-t[2]
		var vx: float = t[6]-t[0]
		var vz: float = t[8]-t[2]
		var area := ux*vz-uz*vx
		if absf(area)<0.0000001:
			continue
		var entry := [t[0],t[1],t[2],vx/area,vz/area,ux/area,uz/area,t[4]-t[1],t[7]-t[1]]
		_index(_triangles,entry,minf(t[0],minf(t[3],t[6])),minf(t[2],minf(t[5],t[8])),maxf(t[0],maxf(t[3],t[6])),maxf(t[2],maxf(t[5],t[8])))
	for q in index.solids:
		var c := cos(q[7])
		var s := sin(q[7])
		var w: float = q[4]*.5
		var d: float = q[6]*.5
		var rx := absf(w*c)+absf(d*s)+.5
		var rz := absf(w*s)+absf(d*c)+.5
		_index(_blocks,[q[1],q[3],q[2]-q[5]*.5,q[2]+q[5]*.5,w,d,c,s,q[0]=="disc",q[8]],q[1]-rx,q[3]-rz,q[1]+rx,q[3]+rz)

func inside(p: Vector3) -> bool:
	return p.x>=6144.0 and p.x<10240.0 and p.z>=-6144.0 and p.z< -2048.0 and p.y>=-680.0 and p.y< -96.0

func height(p: Vector3) -> float:
	if not inside(p):
		return -INF
	var q := p-ORIGIN
	var best := -INF
	for t in _triangles.get(_cell(q.x,q.z),[]):
		var x: float = q.x-t[0]
		var z: float = q.z-t[2]
		var u: float = x*t[4]-z*t[3]
		var v: float = z*t[5]-x*t[6]
		if u < -.00018 or v < -.00018 or u+v>1.00018:
			continue
		var h: float = ORIGIN.y+t[1]+u*t[7]+v*t[8]
		# 坡脚与下层延伸台重叠。始终取一步可达的最高面，否则会黏在下面的平地。
		if h > p.y+.41:
			continue
		if h>best:
			best = h
	return best

func occupied(p: Vector3,radius: float=.32) -> bool:
	var h := height(p)
	if not is_finite(h) or p.y-h>2.2:
		return true
	var q := p-ORIGIN
	if not gates.D19_20 and q.x < -2038.0+radius and absf(q.z-160)<=6.01:
		return true
	if not gates.D20_25 and q.z > 2038.0-radius and absf(q.x+544)<=6.01:
		return true
	var foot := h-ORIGIN.y+.055
	for s in _blocks.get(_cell(q.x,q.z),[]):
		if foot>=s[3] or foot+1.715<s[2] or gates.get(s[9],false):
			continue
		var x: float = q.x-s[0]
		var z: float = q.z-s[1]
		if s[8]:
			if x*x+z*z < (s[4]+radius)*(s[4]+radius):
				return true
		else:
			var dx := maxf(absf(x*s[6]+z*s[7])-s[4],0.0)
			var dz := maxf(absf(-x*s[7]+z*s[6])-s[5],0.0)
			if dx*dx+dz*dz < radius*radius:
				return true
	return false
