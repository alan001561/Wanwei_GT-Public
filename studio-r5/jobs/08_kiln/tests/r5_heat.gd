extends SceneTree

# 测炉床空间运动和灯能量，不读取空后端像素。旧、新两套源件使用同一组探针。
const Scene := preload("res://districts/glass_tide/modules/08_kiln/module.tscn")
const Ring := preload("res://districts/glass_tide/modules/08_kiln/ring.gd")
const Views := preload("r5_views.gd")
var kiln = Scene.instantiate()
var errors := 0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	root.add_child(kiln)
	kiln.set_process(false)
	kiln.set_focus(Ring.ORIGIN+Ring.EYE)
	await physics_frame
	var old: bool = kiln._local.has_node("FlameHearts")
	var pivots := PackedVector3Array()
	var meshes: Array[MeshInstance3D] = []
	for i in 2:
		pivots.append(kiln._lights[i].position-Vector3(0,0.84,0.74))
		meshes.append(kiln._local.get_node("FlameHearts" if old else "FlameHearts"+str(i)))
	for rate in [30,60]:
		for night in [0.0,1.0]:
			kiln._clock=0
			kiln.set_night(night)
			var mean := 0.0
			var low := INF
			var high := -INF
			var drift := 0.0
			var px := 0.0
			var animation := 0.0
			var chunk := roundi(rate*0.2)
			for frame in 14*rate:
				kiln._process(1.0/rate)
				mean+=kiln._lights[0].light_energy/chunk
				if (frame+1)%chunk==0:
					low=minf(low,mean)
					high=maxf(high,mean)
					mean=0
				for i in 2:
					var pivot := pivots[i]
					var heart := meshes[i]
					var p := heart.transform*(pivot-heart.position)
					drift=maxf(drift,p.distance_to(pivot))
					px=maxf(px,Views.pixel(p,"kiln").distance_to(Views.pixel(pivot,"kiln")))
					animation=maxf(animation,absf(heart.basis.y.y-1.0))
			print(rate,"Hz 夜色=",night," 14秒/200ms分段灯能量峰谷差=",high-low,
				" 炉床支点最大位移米=",drift," 320x180投影漂移=",px," 火舌纵向最大变化=",animation)
			if not old and (drift>0.00001 or high-low>0.00001 or animation<0.03 or animation>0.09):
				errors+=1
	print("R5_HEAT_COMPLETE revision=",("before" if old else "after")," errors=",errors)
	quit(0 if errors==0 else 1)
