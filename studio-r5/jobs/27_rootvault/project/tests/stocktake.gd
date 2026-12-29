extends SceneTree
## 只计在场景树有效实例中观察到的资源名，不把预载、重复摆放当作新增资产。
const Module := preload("res://districts/glass_deep/27_rootvault/module.tscn")
const G := preload("res://districts/glass_deep/27_rootvault/logic/27_ground.gd")
const S := preload("res://demo/27_soundscape.gd")
var zone
var observed:={}
var total:=0
var errors:=0
var releases:=[]

func _initialize() -> void:
	run.call_deferred()

func seen(r: Resource,why: String) -> void:
	if not r:return
	var path:=r.resource_path.get_file().get_basename()
	if not path.begins_with("27_"):
		errors+=1
		return
	if not observed.has(path):observed[path]=why

func read_scene(why: String) -> void:
	for n in zone.art.find_children("*","GeometryInstance3D",true,false):
		if not n.is_visible_in_tree() or n.is_queued_for_deletion():continue
		if not n.material_override is ShaderMaterial:errors+=1
		if n is MeshInstance3D:seen(n.mesh,why)
		if n is MultiMeshInstance3D:seen(n.multimesh.mesh,why)

func check_release() -> void:
	# 混音线程的进度不跟场景帧同步。依次复现留茶立即退出、密集脚步、静音后退出。
	for i in 12:
		var audio:=S.new()
		root.add_child(audio)
		for j in i%4:await process_frame
		if i%3==1:
			for j in 21:audio.step(j%2==1)
		audio.play("share")
		if i%3==2:audio.silence(true)
		var probes: Array[WeakRef]=[]
		for player in audio.players:
			if player.has_stream_playback():
				probes.append(weakref(player.get_stream_playback()))
		var ok:=await audio.drain()
		var remaining:=0
		for probe in probes:
			if probe.get_ref()!=null:remaining+=1
		if not ok or remaining!=0 or probes.size()<3 or not audio.players.is_empty():errors+=1
		audio.silence(false)
		releases.append([i,probes.size(),audio.mix_wait_ms,remaining])
		audio.queue_free()
		await process_frame
	print("声场连续开关　轮次、播放实例、等待毫秒、剩余实例 ",releases)

func run() -> void:
	zone=Module.instantiate()
	root.add_child(zone)
	zone.suspended=true
	var audio:=S.new()
	root.add_child(audio)
	await physics_frame
	read_scene("入口")
	for i in 2:seen(audio.players[i].stream,"演示层独立循环")
	for sound in audio.CLIPS.slice(2):
		audio.play(sound)
		var voice: AudioStreamPlayer=audio.players[2+posmod(audio.cursor-1,7)]
		if voice.playing:seen(voice.stream,"动作音路播放请求")
	for site in zone.geometry.sites:
		var p:=G.vec(site.access)+G.ORIGIN
		zone.set_focus(p)
		read_scene(site.id)
		if site.has("segment") or site.kind=="gate":await process_frame
	# 路段弯折之间的远近切换
	for path in zone.geometry.paths:
		for i in range(0,path.line.size(),23):
			zone.set_focus(G.ORIGIN+G.vec(path.line[i]))
			read_scene(path.id)
		await process_frame
	zone.set_focus(G.ORIGIN)
	var farm=zone.garden
	for i in 12:
		zone.restore(farm.initial())
		var m: Dictionary=zone.lookup["27_rootvault.stock.%02d"%i]
		var bed: Dictionary=zone.lookup["27_rootvault.plot.00"]
		var p:=G.vec(bed.access)+G.ORIGIN
		zone.interact_27(m.id,"pick",G.vec(m.access)+G.ORIGIN)
		zone.interact_27(bed.id,"plant",p)
		zone.interact_27(bed.id,"soil",p)
		zone.interact_27(bed.id,"water",p)
		zone.interact_27(bed.id,"border",p)
		read_scene("种粒落土 %02d"%i)
		await create_timer(.403).timeout
		read_scene("播种 %02d"%i)
		zone.interact_27(bed.id,"border",p)
		farm.advance(12.)
		zone.refresh()
		read_scene("展叶 %02d"%i)
		if i==0:
			zone.interact_27(bed.id,"lift",p)
			read_scene("带土托根")
			await create_timer(.41).timeout
			zone.interact_27(bed.id,"plant",p)
			await create_timer(.41).timeout
		for k in 3:
			farm.advance(55.)
			zone.refresh()
			read_scene("成株 %02d"%i)
			var r: Dictionary=zone.interact_27(bed.id,"reap",p)
			if not r.ok:errors+=1
		read_scene("干叶 %02d"%i)
		zone.set_focus(G.ORIGIN+Vector3(0,0,49))
		read_scene("远观 %02d"%i)
		zone.set_focus(G.ORIGIN)
		await process_frame
	for id in ["27_rootvault.brew.01","27_rootvault.share.01"]:
		var item: Dictionary=zone.lookup[id]
		var result: Dictionary=zone.interact_27(id,"use",G.ORIGIN+G.vec(item.access))
		if not result.ok:errors+=1
		read_scene(id)
	zone.set_low_detail(true)
	read_scene("轻量布景")
	var missing:=[]
	for file in DirAccess.get_files_at(zone.BASE+"art"):
		if not file.ends_with(".res"):continue
		total+=1
		if not observed.has(file.get_basename()):missing.append(file)
	await audio.drain()
	audio.queue_free()
	await process_frame
	await check_release()
	var meta:={"observed":observed,"native_resource_count":total,"missing":missing,"failures":errors,
		"release_columns":["cycle","playbacks","wait_ms","remaining"],"releases":releases}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.27_test"))
	var out:=FileAccess.open("res://.27_test/27_stocktake.json",FileAccess.WRITE)
	out.store_string(JSON.stringify(meta,"\t"))
	out.close()
	print("已挂接网格和声音　",observed.size()," / ",total,"　未观察到 ",missing,"　材质、交互或混音异常 ",errors)
	zone.queue_free()
	await process_frame
	await process_frame
	quit(0 if not errors and missing.is_empty() else 1)
