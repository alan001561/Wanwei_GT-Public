extends RefCounted
## 经百工页翻至驿记，依次去十二站。中途按真实视距卸载，重建场景后反向重访。
const P := "20_saffron_post_"
const ORDER := [0,1,2,10,11,5,4,9,8,7,6,3]
var t
var demo
var area
var visited := []
var proofs := {}
var badges := {}
var trip_metres := 0.0
var travel_steps := 0

func _input(key: Key=KEY_E) -> void:
	t.tap(key)

func _scene() -> bool:
	if not await t._open():
		return false
	demo = t.demo
	area = t.area
	return true

func _fingerprint(name: String) -> String:
	for idx in area._visual:
		var g: Dictionary = area.index.groups[idx]
		if g.name!=name:
			continue
		var object: MeshInstance3D = area._visual[idx]
		if not object.is_visible_in_tree() or object.mesh.surface_get_material(0)!=area._rock:
			return ""
		var attrs := object.mesh.surface_get_arrays(0)
		var h := HashingContext.new()
		h.start(HashingContext.HASH_SHA256)
		for field in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_COLOR]:
			h.update(attrs[field].to_byte_array())
		return h.finish().hex_encode()
	return ""

func _station(index: int,revisit: bool) -> bool:
	_input(KEY_B)
	_input(KEY_F)
	_input(KEY_F)
	if not t.check(demo.road_book and not demo.shop_book and demo.menu=="journal","翻到岩脉驿记"):
		return false
	for i in posmod(index-demo.post_index,12):
		_input(KEY_RIGHT)
	_input()
	var id := P+str(index)
	var site: Dictionary = area.sites[id]
	var lamp := "20_saffron_stamp_"+str(index)
	var art := "20_saffron_art_"+str(index)
	var path := [demo.feet.position]
	for q in demo.nav.path:
		if q.distance_to(path[-1])>.001:
			path.append(q)
	var initial: float = demo.feet.travelled
	if not t.check(demo.nav.target==id and demo.menu.is_empty() and path.size()>2 and path[-1].distance_to(site.stand)<.025,"香簿至驿站的行图确实连通 "+site.title):
		return false
	if not t._drive(("重访 " if revisit else "初访 ")+site.title,path):
		return false
	trip_metres += demo.feet.travelled-initial
	travel_steps += 1
	var hero := _fingerprint(art)
	if not t.check(demo.nearby.get("id","")==id and not hero.is_empty(),"走到物件前，主物可见 "+site.title):
		return false
	t.stand_count += 1
	var sound = area.sound
	for j in 90:
		sound.blend(demo.feet.position,.033)
	var want: String = ["wind","water","salt"][int(area.index.routes[site.road].theme)]
	t.check(sound.bed==want and sound.weight[sound.BEDS.find(want)]>.999,"按风廊、泉眼、盐脉选择声场 "+site.title)
	var gen: int = demo.store.generation
	var voices: int = sound.last_voice
	if not revisit:
		t.check(_fingerprint(lamp).is_empty(),"未点亮的案头 "+site.title)
		_input()
		visited.append(index)
		var mark := _fingerprint(lamp)
		t.check(not mark.is_empty() and area.snapshot().stamps==visited and demo.store.generation==gen+1,"实物点亮并留下一版 "+site.title)
		t.check(sound.last_voice==voices+1 and sound.channels["voice"+str(voices%3)].stream==sound.tracks.post,"点亮动作走驿铃声源 "+site.title)
		proofs[index] = hero
		badges[index] = mark
		gen += 1
		print("驿记 · ",site.title,"，",want,"，主物 ",hero.left(10),"，点灯 ",mark.left(10))
	else:
		t.check(hero==proofs[index] and _fingerprint(lamp)==badges[index],"重访仍保留原件及点灯 "+site.title)
	_input()
	t.check(demo.store.generation==gen and demo.hud.notice==site.body and area.snapshot().stamps==visited,"重读不重复写入 "+site.title)
	_input(KEY_L)
	t.check(_fingerprint(lamp)==badges[index] and _fingerprint(art)==proofs[index],"轻装档保留沿途手艺 "+site.title)
	_input(KEY_L)
	return true

func _audio() -> void:
	var sound = area.sound
	var offset := 0
	var tracks := {}
	var loops := 0
	var length := 0
	var ledger: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(area.BASE+"20_saffron_sound.json"))
	var pack = preload("res://districts/glass_deep/20_saffron/20_stream.gd").new()
	if not t.check(pack.open("sound"),"全部声轨卷组校验"):
		return
	for key in ledger:
		var spec: Dictionary = ledger[key]
		var wav: AudioStreamWAV = sound.tracks[key]
		var encoded: PackedByteArray = wav.data
		t.check(spec.offset==offset and pack.bytes(offset,int(spec.size))==encoded and encoded.size()==int(spec.size),"资源索引、引擎和实际采样完全一致 "+key)
		t.check(not wav.stereo and wav.format==AudioStreamWAV.FORMAT_16_BITS and wav.mix_rate==24000,"单声道 24 kHz 有符号 16 位 "+key)
		var digest := HashingContext.new()
		digest.start(HashingContext.HASH_SHA256)
		digest.update(encoded)
		var unique := digest.finish().hex_encode()
		t.check(not tracks.has(unique),"声轨无重复 "+key)
		tracks[unique] = key
		if spec.loop:
			loops += 1
			t.check(wav.loop_mode==AudioStreamWAV.LOOP_FORWARD and wav.loop_begin==0 and wav.loop_end*2==encoded.size() and sound.channels[key].stream==wav,"常驻循环与播放器映射 "+key)
		else:
			t.check(wav.loop_mode==AudioStreamWAV.LOOP_DISABLED,"动作不可循环 "+key)
		offset += int(spec.size)
		length += encoded.size()/2
	t.check(offset==pack.length and loops==5 and tracks.size()==17,"17 轨全量覆盖，5 条循环")
	sound.blend(area.ORIGIN,.04)
	for sample in [[0,0,0],[0,-10,18],[0,9,-27],[-948,-36,165]]:
		for j in 90:
			sound.blend(area.island(sample),.033)
			var weights: Vector4 = sound.weight
			if not is_equal_approx(weights.dot(Vector4.ONE),1.0) or weights[weights.min_axis_index()]<-.00001:
				t.check(false,"交叉渐变权重守恒")
				break
		if sample[0]==0:
			t.check(sound.bed==("water" if sample[1]<0 else "market"),"同城三层声场 "+str(sample))
	_input(KEY_T)
	var start: int = sound.last_voice
	for key in ["story","post","harvest","trade","cancel","ready","foot"]:
		sound.cue(key)
	for channel in sound.channels.values():
		t.check(channel.volume_db<=-90,"静音覆盖 "+channel.name)
	t.check(sound.last_voice==start and sound.muted,"静音不积压动作音")
	_input(KEY_T)
	t.check(not sound.muted and sound.channels.song.volume_db> -90,"解除静音恢复音乐")
	print("声景 · 单声道 24000 Hz，",length," 个样本，",offset," 字节，",tracks.size()," 条不同 PCM，",loops," 条循环。检查 ",sound.channels.size()," 播放器的路由与静音，未外放")

func run(runner) -> bool:
	t = runner
	demo = t.demo
	area = t.area
	_audio()
	var legacy: Dictionary = area.snapshot()
	var copy := legacy.duplicate(true)
	copy.erase("stamps")
	var old: Dictionary = demo.store.decode(demo.store.encode(copy,57))
	if not t.check(not old.has("error") and old.state==legacy and area.restore(copy) and area.snapshot()==legacy,"旧版走访档补空驿记，其余账本逐字段相等"):
		return false
	for j in ORDER:
		if not _station(j,false):
			return false
		await t.process_frame
	var after: Dictionary = area.snapshot()
	var duplicate := after.duplicate(true)
	duplicate.stamps[6] = duplicate.stamps[4]
	t.check(not area.restore(duplicate) and "stamps[6]" in area.error and area.snapshot()==after,"驿记重号定位到第七条，不覆盖实物")
	if not await _scene():
		return false
	t.check(area.snapshot()==after and area.snapshot().stamps.size()==12,"重启从双槽恢复十二驿")
	for index in ORDER:
		t.check(_fingerprint("20_saffron_stamp_"+str(index)).is_empty(),"回到市内后远处驿灯卸载 "+str(index))
	var reverse := ORDER.duplicate()
	reverse.reverse()
	for j in reverse:
		if not _station(j,true):
			return false
		await t.process_frame
	demo.nav.set_mode(1)
	demo.refresh()
	if not t._guide_walk("十二驿重走归灯"):
		return false
	_input()
	_input()
	if not t.check(demo.menu=="finished","驿记带回归灯") or not await _scene():
		return false
	var old_food := after.duplicate(true)
	old_food.stamps = []
	old_food.serial -= 12
	t.check(area.snapshot()==after and old_food==legacy and area.active_tags().has("indigo"),"点驿灯仅改变驿记和操作票号，香囊与染坊保持一致")
	print("驿路 · ",travel_steps," 次实键选站、实际进站与实物复核，往返 %.3f 米（不计入去重里程），第 %d 版恢复。旧档兼容与驿记重号故障已验" % [trip_metres,demo.store.generation])
	return true
