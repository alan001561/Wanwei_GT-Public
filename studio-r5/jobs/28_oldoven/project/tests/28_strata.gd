extends SceneTree

const Routes=preload("res://districts/glass_deep/28_oldoven/land/28_routes.gd")
const Contact=preload("res://districts/glass_deep/28_oldoven/land/28_contact.gd")
const Strata=preload("res://districts/glass_deep/28_oldoven/land/28_strata.gd")
const Gallery=preload("res://districts/glass_deep/28_oldoven/forms/28_gallery.gd")
var bad:=[]
var walk:=Contact.new()
var length:=0.

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var host:=Node3D.new()
	root.add_child(host)
	var bank:=Gallery.new()
	var routes:=Routes.new()
	var strata:=Strata.new()
	strata.build(host,routes,walk,bank)
	for id in routes.IDS:
		bad.append_array(routes.audit_boundary(id,routes.border[id]))
		for dist in [10.,12.,16.]:
			var p:=Routes.guide(id,dist)
			if walk.blocked(p):bad.append("边口受阻 "+id)
	for sec in routes.routes.values():
		var start:=length
		_follow(sec.id,sec.pts)
		print("28 地脉 ",sec.id," 长 ",snappedf(length-start,.01))
	var ground:=Routes.local(62.,0.)
	var bridge:=ground+Vector3.UP*7.22
	print("28 桥下 ",walk.pick_floor(ground)," 桥上 ",walk.pick_floor(bridge))
	_follow("桥面",strata.bridge_line)
	var reverse=strata.bridge_line.duplicate()
	reverse.reverse()
	_follow("桥面回程",reverse)
	_follow("桥下",[Routes.local(52,0),Routes.local(72,0)])
	print("28 逻辑碰撞地脉长度 ",snappedf(length,.01)," 米。区块 ",strata.chunks.size()," 路歇 ",routes.camps.size()," 触及加载地址 ",walk.cells.size())
	for msg in bad:printerr(msg)
	print("28 地形专项 · 失败 ",bad.size(),"。分段距离含复走，不计入去重主路。")
	host.free()
	quit(0 if bad.is_empty() else 1)

func _follow(id:String,path:Array) -> void:
	var p:Vector3=path[0]
	for i in range(1,path.size()):
		var target:Vector3=path[i]
		if not Contact.inside(target):
			target=target.lerp(p,.1)
		var h:=walk.pick_floor(p)
		if not is_finite(h):
			bad.append("%s 第 %d 节无面 %s"%[id,i,p])
			return
		p.y=h
		var steps:=maxi(1,ceili(p.distance_to(target)/.282))
		for j in steps:
			var d:Vector3=(target-p)/(steps-j)
			d.y=0
			var q:=walk.step_to(p,d,false)
			if q.distance_to(p+d)>.38 or Vector2(q.x-p.x-d.x,q.z-p.z-d.z).length()>.014:
				bad.append("%s 第%d节第%d步卡住 %s 向 %s 地面 %s 障碍 %s"%[id,i,j,p,target,walk.pick_floor(p+d),walk.obstacle(p+d)])
				return
			length+=p.distance_to(q)
			p=q
