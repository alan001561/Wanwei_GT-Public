extends RefCounted
## 翻过的簟、收紧的绳、添过水的瓮各有物证，随同一份 read 记录复原。
const Surf=preload("24_surface.gd")
const P=preload("24_places.gd")
const JADE:=Color("#84c28a")
const SILK:=Color("#f4d083")
const LACQUER:=Color("#dd5538")
const IVORY:=Color("#fff4d2")
const THREAD:=Color("#df9b43")
const VERBS:={
	"scar":"续绳","bridge_note":"试音","shard":"避灰","dam":"引水","char":"垫叶",
	"patch":"补线","chime":"吹箫","spill":"封筐","wax":"上蜡","vein":"展叶",
	"salt":"撇盐","return_rope":"收绳","tip":"倒挂","glow":"揭灯"
}

static func _cord(s:Surf,points:PackedVector3Array,r:float,tint:Color) -> void:
	# 用连续截面穿起绳结。以上一圈的法向量定向，过弯时不翻绳。
	var u:=Vector3.UP
	var prev:=PackedVector3Array()
	for i in points.size():
		var tangent:=(points[mini(i+1,points.size()-1)]-points[maxi(i-1,0)]).normalized()
		if absf(tangent.dot(u))>.985: u=Vector3.FORWARD
		u=u.slide(tangent).normalized()
		var v:=tangent.cross(u)
		var row:=PackedVector3Array()
		for j in 7:
			var a:=TAU*j/6.
			row.append(points[i]+(u*cos(a)+v*sin(a))*r)
			if i>0 and j>0: s.quad(prev[j-1],prev[j],row[j],row[j-1],tint)
		prev=row

static func _leaf(s:Surf,base:Vector3,tip:Vector3,spread:Vector3,c:Color) -> void:
	var prev:=base
	var old_l:=base
	var old_r:=base
	var line:=PackedVector3Array([base])
	var normal:=spread.cross(tip-base).normalized()
	for i in range(1,10):
		var f:=i/9.
		var ridge:=base.lerp(tip,f)+normal*(.048*sin(f*PI))+.028*spread*sin(5.*f)
		var fold:=pow(sin(PI*f),.72)*(.87+.12*cos(i*PI))
		var left:=ridge+(spread-normal*.034)*fold
		var right:=ridge-(spread+normal*.04)*fold
		s.quad(old_l,prev,ridge,left,c.lerp(SILK,f*.34))
		s.quad(prev,old_r,right,ridge,c.darkened(.14))
		line.append(ridge)
		prev=ridge
		old_r=right
		old_l=left
	_cord(s,line,.006,IVORY)

static func _spools(s:Surf,id:String) -> void:
	var count:=5 if id=="wax" else (2 if id=="return_rope" else 1)
	for h in count:
		var row:=PackedVector3Array()
		for i in 25:
			var a:=TAU*i/24.
			var x:=(h-(count-1)*.5)*(.08 if count==5 else .22)+.025*sin(a*2.)
			row.append(Vector3(x,.674+.356*cos(a),.356*sin(a)))
		_cord(s,row,.022,THREAD if id=="wax" else LACQUER)
		var knot:=row[6]
		for k in [-1.,1.]:
			var thread:=PackedVector3Array()
			for j in 15:
				var t:=TAU*j/14.
				thread.append(knot+Vector3(k*.047*(1.-cos(t)),.056*sin(t),.035*sin(.5*t)))
			_cord(s,thread,.012,SILK)

static func mount(parent:MeshInstance3D,id:String,materials:Dictionary) -> Node3D:
	var group:=Node3D.new()
	group.name="24_手迹_"+id
	parent.add_child(group)
	var s:=Surf.new()
	match str(P.STOPS[id][2]):
		"spool": _spools(s,id)
		"pot":
			var water:=Surf.new()
			var level:=.772 if id=="dam" else .712
			for i in 22:
				var a:=TAU*i/22.
				var b:=TAU*(i+1)/22.
				water.tri(Vector3.UP*level,Vector3(.156*cos(a),level,.156*sin(a)),Vector3(.156*cos(b),level,.156*sin(b)),Color.WHITE,true)
			water.mount(group,"24_瓮水",materials.river,0,42.)
			if id=="shard":
				# 裂缝上的三段锔金，沿瓮腹收口。
				for j in 3:
					var a:=(j-1)*1.84
					var row:=PackedVector3Array()
					for p:Vector2 in [Vector2(.38,.26),Vector2(.386,.37),Vector2(.37,.51),Vector2(.258,.63)]:
						a+=.13 if row.size()%2 else -.19
						row.append(Vector3(p.x*sin(a),p.y,p.x*cos(a)))
					_cord(s,row,.016,SILK)
			elif id=="dam":
				for j in 4:
					var line:=PackedVector3Array()
					for i in 12:
						var f:=i/11.
						line.append(Vector3(.03*j-.045,.818-.81*f*f,.129+.51*f))
					_cord(s,line,.018,Color("#8fdcc8"))
			else:
				for j in 13:
					var a:=TAU*j/13.
					var mid:=Vector3(.204*cos(a),.821,.204*sin(a))
					_cord(s,PackedVector3Array([mid-Vector3.UP*.023,mid+Vector3.UP*(.013+.02*sin(j))]),.021,IVORY)
		"basket":
			for j in 7:
				var a:=TAU*j/7.
				var d:=Vector3(cos(a),0,sin(a))
				var base:=Vector3.UP*(.556 if id=="spill" else .429)
				_leaf(s,base-d*.19,base+d*.407+Vector3.UP*.018,d.cross(Vector3.UP)*.195,JADE if id=="char" else SILK)
		"dryer":
			if id=="patch":
				for j in 11:
					var x:=-1.25+j*.041
					_cord(s,PackedVector3Array([Vector3(x,1.45,.24),Vector3(x+.06,1.39,.27),Vector3(x+.093,1.45,.24)]),.011,IVORY if j%2 else LACQUER)
			else:
				for j in (3 if id=="tip" else 4):
					var x:=-.99+.67*j
					var stem:=Vector3(x,1.73,.241)
					var end:=Vector3(x+.062*cos(j),.84+.05*j,.3)
					_leaf(s,stem,end,Vector3.RIGHT*.232,JADE)
					if id=="tip": _leaf(s,end+Vector3.UP*.28,end,Vector3.RIGHT*.12,IVORY)
		"chimes":
			for i in 5:
				var head:=Vector3((i-2)*.379,.56+i*.162,.03)
				var foot:=head+Vector3(.11,-.21,.118)
				_leaf(s,head,foot,Vector3.RIGHT*.059,LACQUER if id=="chime" else JADE)
			if id=="bridge_note":
				_cord(s,PackedVector3Array([Vector3(.96,2.7,0),Vector3(.94,1.53,.026),Vector3(1.04,1.44,.031)]),.014,SILK)
		"beacon":
			for j in 13:
				var x:=Vector3(.48,.95+.04*j,0)+Vector3(cos(j*2.4),0,sin(j*2.4))*(.26+.017*j)
				_cord(s,PackedVector3Array([x,x+Vector3.UP*.042]),.023,Color("#fff493"))
	s.mount(group,"24_手工_"+id,materials.lumen if id=="glow" else materials.wood,0,59.)
	group.visible=false
	return group

static func single_bun(pair:Mesh) -> ArrayMesh:
	# 母件是一双同拓扑扇耳饼和釉盘。留席时沿索引面拆出其中一只，母件不改。
	var arr:=pair.surface_get_arrays(0)
	var src:PackedInt32Array=arr[Mesh.ARRAY_INDEX]
	var tag:PackedVector2Array=arr[Mesh.ARRAY_TEX_UV2]
	var tris:=PackedInt32Array()
	for i in range(0,src.size(),3):
		if roundi(tag[src[i]].x) not in [2,6]: break
		tris.append_array(src.slice(i,i+3))
	var count:=tris.size()
	tris.append_array(src.slice(count,count+(src.size()-count)/2))
	arr[Mesh.ARRAY_INDEX]=tris
	var dish:=ArrayMesh.new()
	dish.resource_name="24_留席一只"
	dish.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	return dish
