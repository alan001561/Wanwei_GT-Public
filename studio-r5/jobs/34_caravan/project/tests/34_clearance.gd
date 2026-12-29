extends SceneTree
const R=preload("res://districts/glass_deep/34_caravan/34_roads.gd")
const Sites=preload("res://districts/glass_deep/34_caravan/34_sites.gd")
var issues:=0

func _initialize() -> void:
	var n:=R.new()
	var places:=Sites.new()
	for k in n.edges:
		var edge: Dictionary=n.edges[k]
		for lane in [-1.8,0.,1.8]:
			for d in 176:
				var p:=R.sample(edge,d*.25,lane)
				var q:=R.sample(edge,edge.length-d*.25,lane)
				if places.obstacle(p,.81) or places.obstacle(q,.81):
					print("占道 ",k," ",lane," ",p if places.obstacle(p,.81) else q)
					issues+=1
					break
	for code in places.spots:
		var spot: Dictionary=places.spots[code]
		if places.obstacle(spot.position,.49):
			print("操作点占用 ",code," ",spot.position)
			issues+=1
	for house in places.entries:
		for i in 121:
			var p: Vector3=house.outside.lerp(house.inside,float(i)/120)
			if places.obstacle(p,.77):
				print("进门受阻 ",house.id," ",p)
				issues+=1
				break
	print("柱网与车道 ",issues," 异常，门洞 ",places.entries.size(),"，地点 ",places.spots.size(),"，物证 ",places.stories.size())
	quit(1 if issues else 0)
