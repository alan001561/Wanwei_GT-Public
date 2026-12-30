extends SceneTree
const Watch=preload("res://districts/glass_tide/modules/03_streets/tidewatch.gd")
const Surface=preload("res://districts/glass_tide/modules/13_sailing/shaders/ocean_depth.gdshader")
class SeaMock extends Node3D:
	var _material:=ShaderMaterial.new()
func _initialize()->void:
	var watch:=Watch.new();var sea:=SeaMock.new()
	watch.ocean=sea;sea._material.shader=Surface;watch.lens.shader=watch.LENS;watch.halo.shader=watch.HALO;watch.beam.shader=watch.BEAM
	watch._optics();watch._rotate_light();watch.weather(1.,false)
	var cameras:={"gate":Vector3(-66.,4.06,64.),"deck":Vector3(-91.,2.91,64.),"pass":Vector3(-156.,6.1,58.),"shore":Vector3(-126.,2.7,52.)}
	var worst:=0.;var repeats:=0;var fail:=false;var error:=0.
	for tag in cameras:
		watch.elapsed=0.;watch._rotate_light()
		var first:=watch.bearing;var peak:=-1.;var max_frame:=-1;var early:=-1.;var glint:=-1.;var direct:=0
		var dir:Vector3=(cameras[tag]-watch.LIGHT).normalized()
		for i in 1080:
			var a:Vector2=watch.lens.get_shader_parameter("direction");var b:Vector2=watch.halo.get_shader_parameter("direction");var c:Vector2=sea._material.get_shader_parameter("watch_direction")
			var ray:=watch.shaft.basis.x.normalized();var d:=Vector2(ray.x,ray.z).normalized()
			worst=maxf(worst,maxf(maxf(a.distance_to(b),a.distance_to(c)),a.distance_to(d)))
			var k:=Vector2(dir.x,dir.z).dot(a)
			if k>0.:direct+=1
			var glow:=pow(maxf(0.,k),21.)
			if glow>peak:peak=glow;max_frame=i
			if i<240:early=maxf(early,glow)
			if i==0:glint=glow
			watch._process(1./60.)
		var closure:=first.distance_to(watch.bearing);error=maxf(error,closure)
		if peak<.22 or early>1.e-5 or closure>1.e-5:fail=true
		print(tag," peak_frame=",max_frame," seconds=",max_frame/60.," first_240_max=",early," peak=",peak," front=",direct)
		repeats+=1
	watch.detail(true,cameras.gate)
	if watch.shaft.visible or not watch.glow.visible or watch.lamp.visible:fail=true
	watch.detail(false,cameras.gate)
	if not watch.shaft.visible or not watch.glow.visible or not watch.lamp.visible:fail=true
	print("ANGLE_VECTOR_ERROR=",worst," CLOSURE=",error," STEPS=",1080*repeats)
	if worst>1.e-5:fail=true
	watch.free();sea.free()
	print("LIGHT TEST FAIL" if fail else "LIGHT TEST PASS");quit(1 if fail else 0)
