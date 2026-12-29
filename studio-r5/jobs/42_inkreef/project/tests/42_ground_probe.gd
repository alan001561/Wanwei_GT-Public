extends SceneTree

const L=preload("res://districts/glass_deep/42_inkreef/42_layout.gd")
const Ground=preload("res://districts/glass_deep/42_inkreef/42_ground.gd")

func _initialize() -> void:
	call_deferred("inspect")

func inspect() -> void:
	var started:=Time.get_ticks_msec()
	var layout:=L.new()
	var site:=Ground.new(layout)
	var parent:=Node3D.new()
	root.add_child(parent)
	site.mount(parent)
	var count:=0
	print("地坪面 ",site.deck.vertices.size()/3," 立面 ",site.solids.size()/3," 顶 ",site.tops.size()/3," 桶 ",site.grids.size()," 建造毫秒 ",Time.get_ticks_msec()-started)
	for r in layout.roads:
		var errs:=[]
		var max_error:=0.
		for p:Vector3 in r.pts:
			var h:=site.floor_at(p)
			max_error=maxf(max_error,absf(h-p.y))
			if h==-INF or site.blocked(p):
				errs.append(p)
		print(r.id," 路长 ",snappedf(r.length,.01)," 点 ",r.pts.size()," 高差 ",max_error," 断点 ",errs.slice(0,3))
		count+=errs.size()
	for e in layout.places.values():
		var a:Vector3=e.position
		var h:=site.floor_at(a)
		if e.kind!="pool": print(e.key," 高差 ",h-a.y," 受阻 ",site.blocked(a))
	await physics_frame
	await physics_frame
	var space:=parent.get_world_3d().direct_space_state
	for h in [-9.12,.52]:
		var a:=L.p(18,-126,h)
		print("双层 ",a," 查询 ",site.floor_at(a)," 物理 ",space.intersect_ray(PhysicsRayQueryParameters3D.create(a+Vector3.UP,a-Vector3.UP,1)).get("position"))
	parent.queue_free()
	quit(1 if count>0 else 0)
