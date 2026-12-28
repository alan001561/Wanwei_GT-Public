extends "verify.gd"

const Director = preload("res://19_demo/19_replay.gd")
const Sight = preload("19_sight.gd")
const PHASES := [0,0,0,0,2,7,10,11,0,10,10,10]
var combinations := 0

func _rehearse() -> void:
	var stage := Director.new()
	var zone = guest.district
	guest.transient_run = true
	stage.setup(guest)
	var camera: Camera3D = guest.eye
	var rect := root.get_visible_rect()
	var probe := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.055
	probe.shape = sphere
	probe.collision_mask = 3
	var face_ray := Sight.new(zone)
	var shots := []
	var jade_frame := Transform3D.IDENTITY
	for i in range(Director.LABELS.size()):
		if not expect(stage.prepare(i),"实景状态 "+Director.LABELS[i]):
			return
		var pose := camera.transform
		var position := camera.unproject_position(stage.subject)
		expect(not camera.is_position_behind(stage.subject) and position.distance_to(rect.get_center())<0.8,"目标中心 "+str(i))
		expect(zone.batch.phase==PHASES[i],"工序实拍位置 "+str(i))
		probe.transform = Transform3D(Basis.IDENTITY,camera.global_position)
		var results := camera.get_world_3d().direct_space_state.intersect_shape(probe,1)
		expect(results.is_empty(),"镜位没有入墙 "+str(i))
		var visual := {}
		if i in [4,6,7,8,9,10]:
			var ignore: Node3D = zone.workpiece
			if i==8:
				ignore = zone.home_lamp.hanger
			if i==10:
				ignore = zone.banks.boat
			visual = face_ray.trace(camera.global_position,stage.subject,ignore)
			expect(visual.is_empty(),"实景前景遮挡 "+str(i)+" "+str(visual.get("name","")))
		if i==3:
			expect(guest.distance<1.02 and guest.distance>0.92,"从急转扫描复现最短一处镜距")
		if i==4:
			expect(zone.batch.elapsed==1137 and zone.workpiece.visible,"手轮中段")
		if i==5:
			expect(zone.batch.elapsed==2899 and zone.workpiece.visible,"保温临界")
		if i==6:
			jade_frame = camera.transform
			expect(zone.carry.visible and zone.batch.glaze==0,"青釉在托")
		if i==7:
			expect(zone.broth_wisp.is_visible_in_tree() and zone.carry.visible,"盛汤有汽")
		if i==8:
			expect(zone.home_lamp.item==0 and zone.home_lamp.hanger.visible,"归灯回礼")
		if i==9:
			expect(zone.carry.visible and zone.batch.glaze==1 and camera.transform==jade_frame,"同一器形同机位红釉对照")
		for k in range(4):
			stage.light(k)
			expect(camera.transform==pose and zone.low==(k>=2) and is_equal_approx(zone.night,float(k%2)),"原机位换明暗和档位")
			combinations += 1
		shots.append(pose)
		print("  ",Director.LABELS[i]," · 机位 ",pose.origin,"，目标 ",stage.subject,"，阶段 ",zone.batch.phase,"，遮挡 ",visual)
	expect(shots.size()==12 and combinations==48 and guest.store.generation==0,"十二机位四档，无试玩册")
	expect(await stage.produce(guest,"--19-capture")==2,"无窗口不能输出实拍")
	expect(await stage.produce(guest,"--19-bench")==2,"无窗口不能冒充性能长测")
	expect(not await stage._contact() and stage.album=="" and stage.notes.is_empty(),"未接掌心不生成图像")
	print("无窗口演练 · 几何和状态 ",combinations," 组。未调用图像读回，未计 GPU 帧时，未接入人物。")

func _run() -> void:
	if DisplayServer.get_name()!="headless":
		quit(2)
		return
	scene = load(DemoPath)
	key = str(Time.get_unix_time_from_system()*1000.0 as int)+str(OS.get_process_id()%10000)
	if await boot():
		await _rehearse()
	await close_guest()
	print("排期脚本演练 · 核验 ",checks," 项 · 失败 ",issues.size()," · ",issues)
	if issues.is_empty() and combinations==48:
		print("19_REPLAY_OK")
		quit(0)
	else:
		quit(1)
