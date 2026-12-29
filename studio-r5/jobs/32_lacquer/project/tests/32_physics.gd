extends SceneTree

const J=preload("../districts/glass_deep/32_lacquer/core/32_journey.gd")
const B=preload("../districts/glass_deep/32_lacquer/art/32_boatwright.gd")
const C=preload("../districts/glass_deep/32_lacquer/core/32_chart.gd")
const S=preload("../districts/glass_deep/32_lacquer/shaders/32_craft.gdshader")

func _initialize() -> void:
	call_deferred("probe")

func probe() -> void:
	var j=J.new()
	var mat=ShaderMaterial.new()
	mat.shader=S
	var total:=0
	var ok:=true
	for i in 3:
		j.index=i
		j.boat.kind=i
		j.entry().stage=5
		for mode in 2:
			j.boat.fittings.fill(mode)
			j.boat.cargo=0
			var carrier=Node3D.new()
			root.add_child(carrier)
			B.outfit(carrier,mat,j.entry(),j.boat,false)
			var mesh=carrier.get_node("32_舷壳")
			var aa: AABB=mesh.get_aabb()
			var min_y := aa.position.y
			var mast=carrier.get_node("32_升降桅")
			var mast_end: float=mast.get_node("32_桅杆").get_aabb().end.y
			var error: float=absf(-min_y-j.boat.draft())
			var upper: float=mast.position.y+mast_end*.39
			total+=mesh.get_meta("lacquer32_triangles")
			print("艇 ",i," 档 ",mode," 壳体 ",aa," 吃水差 ",error," 米　收帆余量 ",C.SOFFIT-C.WATER-upper)
			ok=ok and error<.009 and upper<C.SOFFIT-C.WATER and mast_end>3.
			carrier.free()
	print("六次放样累计三角面 ",total," 通过 ",ok)
	quit(0 if ok else 1)
