extends SceneTree
const Roads=preload("res://districts/glass_deep/34_caravan/34_roads.gd")
func _initialize() -> void:
	var road:=Roads.new()
	var length:=0.0
	var seen:={}
	var crossings:={}
	for k in road.edges:
		var edge: Dictionary=road.edges[k]
		var steep:=0.0
		var max_flex:=0.0
		length+=edge.length
		for j in range(1,edge.path.size()):
			var p: Vector3=edge.path[j]
			var v: Vector3=p-edge.path[j-1]
			var slope:=absf(v.y)/Roads.xz(v).length()
			steep=maxf(steep,slope)
			max_flex=maxf(max_flex,rad_to_deg(edge.dir[j].angle_to(edge.dir[j-1])))
			var b:=Roads.bin_at(p)
			for x in range(b.x-1,b.x+2):
				for y in range(b.y-1,b.y+2):
					for o in seen.get(Vector2i(x,y),[]):
						if o[0]==k: continue
						var r:=Roads.xz(p).distance_to(Roads.xz(o[1]))
						if r>=13: continue
						var other: Dictionary=road.edges[o[0]]
						if edge.a in [other.a,other.b] and Roads.radial(p,edge.a)<Roads.HUB_RADIUS[edge.a]+6: continue
						if edge.b in [other.a,other.b] and Roads.radial(p,edge.b)<Roads.HUB_RADIUS[edge.b]+6: continue
						var tag: String=o[0]+"/"+k
						if r<crossings.get(tag,[INF])[0]:
							crossings[tag]=[r,p,o[1],absf(p.y-o[1].y)]
			if not seen.has(b): seen[b]=[]
			seen[b].append([k,p])
		print("%-10s %7.2f m  最大纵坡 %5.2f%%  相邻转角 %5.2f°"%[k,edge.length,steep*100,max_flex])
	print("中心线合计 %.2f m，未扣共用地坪"%length)
	print("离开驿坪后的交会 ",crossings)
	for i in 4:
		print(Roads.ROUTES[i]," %.2f m"%road.plans[i].length)
	for gate in Roads.SEAMS:
		print(gate," 最短 %.2f m"%road.shortest("yard",gate).length)
	quit()
