extends RefCounted

## 装饰目录按岛内 256 米寻址。展示按 32 米子格过滤，合批和逻辑状态互不依赖。
const L=preload("42_layout.gd")
const Palette=preload("42_palette.gd")
const GRID:=32.
var root:Node3D
var atelier:Palette
var book:Dictionary={}
var by_address:Dictionary={}
var seen:Dictionary={}
var live:Dictionary={}
var bell:MeshInstance3D
var features:Dictionary={}
var lamps:Array=[]
var total:=0
var last:=Vector3.INF
var detail:=false
var switches:Dictionary={}
var live_count:=0

func _init(parent:Node3D,assets:Palette) -> void:
	root=Node3D.new()
	root.name="42_可拆近景"
	parent.add_child(root)
	atelier=assets

func drop(key:String,a:Vector3,yaw:=0.,s:=1.,flag:="",up:=Vector3.UP,tilt:=0.) -> void:
	var back:=Vector3(sin(yaw),0,cos(yaw))
	var east:=up.cross(back).normalized()
	var basis:=Basis(east,up,east.cross(up)).rotated(east,tilt).scaled(Vector3.ONE*s)
	place(key,Transform3D(basis,a),flag)

func place(key:String,xform:Transform3D,flag:="") -> void:
	var a:=xform.origin
	var k:=Vector2i(floori(a.x/GRID),floori(a.z/GRID))
	if not book.has(k): book[k]=[]
	book[k].append([key,xform,flag])
	var cell:=L.cell(a)
	by_address[cell]=by_address.get(cell,0)+1
	features[key]=features.get(key,0)+1
	total+=1
	if key=="lamp": lamps.append(xform*atelier.socket("lamp","wick"))

func _band(key:String,d:float,s:float) -> int:
	# 相机附近用原件。远方先保轮廓，再剔除落在几像素内的小物。
	var far:float=147.
	var close:float=35.
	if key.begins_with("shell") or key=="bowl":
		far=46.
		close=9.5
	elif key.begins_with("stone"):
		far=103.
		close=20.
	elif key=="canopy" or key=="arch":
		far=212.
		close=46.
	elif key.begins_with("fan"):
		far=116.
		close=24.
	elif key=="lamp":
		far=184.
		close=26.
	if d>far*clampf(s,.68,1.8)*(.71 if detail else 1.): return -1
	return 1 if detail or d>close*clampf(s,.83,1.6) else 0

func refresh(a:Vector3,low:bool,state:Dictionary,force:=false) -> void:
	if not force and a.distance_squared_to(last)<36.0 and detail==low and switches==state: return
	detail=low
	switches=state.duplicate()
	last=a
	live_count=0
	if is_instance_valid(bell): bell.visible=false
	var focus:=Vector2i(floori(a.x/GRID),floori(a.z/GRID))
	var work:Dictionary={}
	var rad:=5 if low else 7
	for x in range(focus.x-rad,focus.x+rad+1):
		for z in range(focus.y-rad,focus.y+rad+1):
			var k:=Vector2i(x,z)
			if not book.has(k): continue
			for rec in book[k]:
				var flag:String=rec[2]
				if not flag.is_empty() and not state.get(flag,false): continue
				var xf:Transform3D=rec[1]
				var key:String=rec[0]
				var band:=_band(key,a.distance_to(xf.origin),xf.basis.x.length())
				if band<0: continue
				# 铃身围绕母件吊环旋转。保留独立节点，以便换档与实际挂点读回。
				if key=="bell":
					if not is_instance_valid(bell):
						bell=MeshInstance3D.new()
						bell.name="42_报汐铃身"
						bell.transform=xf
						root.add_child(bell)
					bell.mesh=atelier.model("bell",band==1)
					bell.visible=true
					seen.bell=true
					live_count+=1
					continue
				var name:=key+("_L" if band else "_H")
				if not work.has(name): work[name]=[key,band,[]]
				work[name][2].append(xf)
				live_count+=1
	for name in live.keys():
		if not work.has(name):
			live[name].queue_free()
			live.erase(name)
	for name in work:
		var group:Array=work[name]
		var items:Array=group[2]
		if not live.has(name):
			var node:=MultiMeshInstance3D.new()
			node.name="42_"+name
			var mesh:=MultiMesh.new()
			mesh.transform_format=MultiMesh.TRANSFORM_3D
			mesh.mesh=atelier.model(group[0],group[1]==1)
			node.multimesh=mesh
			node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED if group[1]==0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.extra_cull_margin=.39
			root.add_child(node)
			live[name]=node
			seen[group[0]]=true
		var mm:MultiMesh=live[name].multimesh
		if mm.instance_count!=items.size(): mm.instance_count=items.size()
		for i in items.size(): mm.set_instance_transform(i,items[i])

func lit_near(a:Vector3,qty:int) -> Array:
	var close:=[]
	for pos:Vector3 in lamps:
		var d:=a.distance_squared_to(pos)
		if d<27.*27.:
			close.append([d,pos])
	close.sort_custom(func(x,y):return x[0]<y[0])
	return close.slice(0,qty)
