extends SceneTree

const Chart=preload("../districts/glass_deep/32_lacquer/core/32_chart.gd")
const Walk=preload("../districts/glass_deep/32_lacquer/core/32_walk.gd")
const Keel=preload("../districts/glass_deep/32_lacquer/core/32_keel.gd")

func _initialize() -> void:
	var total := 0.
	for id: String in Chart.PATHS:
		var list := Chart.section_points(id)
		var length := 0.
		for i in range(1,list.size()):
			length+=list[i].distance_to(list[i-1])
		total+=length
		print(id," 中线设计长 ",length," 米")
	print("合计中线设计长 ",total," 米。尚不作为步行里程。")
	var boat=Keel.new()
	var walk=Walk.new()
	print("空场步面 ",walk.at_floor(Vector3.ZERO),"　初始下水点 ",boat.pos)
	boat.moored=-1
	boat.cargo=boat.capacity()
	var count := 0
	while count<1600 and boat.pos.y > -136:
		boat.integrate(1./60.,1.,0.,false)
		count+=1
	print("满载 ",boat.pos," 船底 ",boat.draft()," 接触 ",boat.last_contact)
	quit(0 if count<1600 else 1)
